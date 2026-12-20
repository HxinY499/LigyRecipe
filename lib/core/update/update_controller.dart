import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'update_service.dart';

final updateServiceProvider = Provider<UpdateService>((ref) {
  final service = UpdateService();
  ref.onDispose(service.dispose);
  return service;
});

/// 更新流程的阶段。
enum UpdatePhase {
  /// 没有可用更新，或还没检查完。界面不额外提示。
  idle,

  /// 发现新版本，等用户决定。
  available,

  /// 正在下载。
  downloading,

  /// 下载完成，正在校验 SHA-256。
  verifying,

  /// 已就绪，等待系统安装器。
  readyToInstall,

  /// 出错了。
  failed,
}

@immutable
class UpdateState {
  const UpdateState({
    this.phase = UpdatePhase.idle,
    this.info,
    this.progress,
    this.message,
    this.autoPrompt = false,
  });

  final UpdatePhase phase;
  final UpdateInfo? info;
  final DownloadProgress? progress;
  final String? message;

  /// 由启动自动检查带出来的「有更新」。
  /// 为 true 时才弹全局浮层。设置页自己点「检查更新」时不再叠一层。
  final bool autoPrompt;

  bool get isBusy =>
      phase == UpdatePhase.downloading || phase == UpdatePhase.verifying;

  UpdateState copyWith({
    UpdatePhase? phase,
    UpdateInfo? info,
    DownloadProgress? progress,
    String? message,
    bool? autoPrompt,
    bool clearMessage = false,
    bool clearProgress = false,
  }) {
    return UpdateState(
      phase: phase ?? this.phase,
      info: info ?? this.info,
      progress: clearProgress ? null : (progress ?? this.progress),
      message: clearMessage ? null : (message ?? this.message),
      autoPrompt: autoPrompt ?? this.autoPrompt,
    );
  }
}

/// 手动检查要给用户看的一句话，以及它是不是一次失败。
@immutable
class ManualCheckOutcome {
  const ManualCheckOutcome._(this.message, {this.failed = false});

  const ManualCheckOutcome._silent() : message = '', failed = false;

  final String message;
  final bool failed;

  bool get isSilent => message.isEmpty;
}

class UpdateController extends StateNotifier<UpdateState> {
  UpdateController(this._service) : super(const UpdateState());

  final UpdateService _service;
  bool _checked = false;
  bool _cancelRequested = false;

  /// 启动时调用一次。失败不提示。
  Future<void> checkOnLaunch() async {
    if (_checked) return;
    _checked = true;

    unawaited(_service.cleanupOldApks());

    final result = await _service.checkForUpdate();
    if (result is! UpdateAvailable || !mounted) return;
    if (state.phase != UpdatePhase.idle) return;

    state = UpdateState(
      phase: UpdatePhase.available,
      info: result.info,
      autoPrompt: true,
    );
  }

  /// 设置页手动检查。不理会「忽略此版本」，失败要说出来。
  Future<ManualCheckOutcome> checkManually() async {
    _checked = true;
    final result = await _service.checkForUpdate(respectIgnore: false);
    if (!mounted) return const ManualCheckOutcome._silent();

    switch (result) {
      case UpdateAvailable(:final info):
        state = UpdateState(phase: UpdatePhase.available, info: info);
        return ManualCheckOutcome._('发现新版本 v${info.version}');
      case UpdateUpToDate(:final current):
        return ManualCheckOutcome._('当前已是最新版本 (v$current)');
      case UpdateCheckFailed(:final reason):
        return ManualCheckOutcome._(_failureMessage(reason), failed: true);
    }
  }

  String _failureMessage(UpdateFailure reason) {
    return switch (reason) {
      UpdateFailure.network => '检查更新失败，请确认网络后重试',
      UpdateFailure.manifest => '更新服务暂时不可用，请稍后再试',
      UpdateFailure.localVersion => '读不到当前版本号，无法检查更新',
    };
  }

  /// 用户点了「忽略此版本」。
  Future<void> ignoreCurrent() async {
    final info = state.info;
    if (info == null) return;
    await _service.ignoreVersion(info.version);
    if (!mounted) return;
    state = const UpdateState();
  }

  /// 立刻收起提示，忽略记录在后台写入。
  void ignoreVersionAndDismiss() {
    unawaited(ignoreCurrent());
  }

  /// 收起提示，不写入忽略。下次启动还会提示。
  void dismiss() {
    if (state.isBusy) return;
    state = const UpdateState();
  }

  void cancelDownload() {
    if (!state.isBusy) return;
    _cancelRequested = true;
  }

  /// 下载并拉起安装。下载失败后阶段回到可再次点击的失败态。
  Future<void> downloadAndInstall([UpdateInfo? explicit]) async {
    final info = explicit ?? state.info;
    if (info == null || state.isBusy) return;

    if (!await _service.canInstallPackages()) {
      if (!mounted) return;
      state = state.copyWith(
        phase: UpdatePhase.failed,
        info: info,
        message: '需要允许「安装未知应用」才能更新',
      );
      await _service.openInstallPermissionSettings();
      return;
    }

    _cancelRequested = false;
    state = state.copyWith(
      phase: UpdatePhase.downloading,
      info: info,
      progress: DownloadProgress(
        received: 0,
        total: info.apkSize,
        stage: DownloadStage.downloading,
      ),
      clearMessage: true,
    );

    try {
      final file = await _service.downloadApk(
        info,
        onProgress: _onProgress,
        cancelled: () => _cancelRequested,
      );
      if (!mounted) return;

      state = state.copyWith(
        phase: UpdatePhase.readyToInstall,
        message: '正在打开安装程序',
      );
      await _service.installApk(file);
      unawaited(_service.cleanupOldApks(keepName: info.apkName));
    } on UpdateCancelledException {
      if (!mounted) return;
      state = UpdateState(phase: UpdatePhase.available, info: info);
    } catch (error) {
      if (!mounted) return;
      state = state.copyWith(
        phase: UpdatePhase.failed,
        info: info,
        message: _friendlyError(error),
        clearProgress: true,
      );
    }
  }

  /// 按 1% 或阶段变化节流，避免每个数据块都重建界面。
  void _onProgress(DownloadProgress progress) {
    if (!mounted) return;
    final previous = state.progress;
    final changedStage = previous?.stage != progress.stage;
    if (!changedStage && previous != null) {
      final before = ((previous.fraction ?? 0) * 100).floor();
      final now = ((progress.fraction ?? 0) * 100).floor();
      if (before == now) return;
    }
    state = state.copyWith(
      phase: progress.stage == DownloadStage.verifying
          ? UpdatePhase.verifying
          : UpdatePhase.downloading,
      progress: progress,
    );
  }

  String _friendlyError(Object error) {
    final text = error.toString();
    if (text.contains('校验失败')) return '安装包校验失败，请稍后重试';
    if (error is TimeoutException) return '网络超时，请稍后重试';
    return '更新失败，请稍后重试';
  }
}

final updateControllerProvider =
    StateNotifierProvider<UpdateController, UpdateState>((ref) {
      return UpdateController(ref.watch(updateServiceProvider));
    });
