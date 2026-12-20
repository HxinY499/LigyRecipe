import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_version.dart';

/// 安装包在缓存目录下的子目录名。
///
/// 与 `update_provider_paths.xml` 里 FileProvider 的声明对应。
const kUpdateCacheDirName = 'updates';

/// 线上可用的新版本。
class UpdateInfo {
  const UpdateInfo({
    required this.version,
    required this.tagName,
    required this.apkUrl,
    required this.apkName,
    required this.apkSize,
    this.sha256,
    this.releaseNotes,
  });

  final AppVersion version;
  final String tagName;
  final String apkUrl;
  final String apkName;
  final int apkSize;

  /// latest.json 里的 SHA-256 十六进制摘要。下载后用来验完整性。
  final String? sha256;
  final String? releaseNotes;
}

/// 一次更新检查的结论。
///
/// 「没查到」和「没有新版本」必须分开。启动检查可以把两者都当成不打扰；
/// 设置页里用户点的是「有没有新版本」，查不到不能回答成已是最新。
sealed class UpdateCheckResult {
  const UpdateCheckResult();
}

/// 线上有更新，且这次检查没有把它当成已忽略。
final class UpdateAvailable extends UpdateCheckResult {
  const UpdateAvailable(this.info);

  final UpdateInfo info;
}

/// 比较过了，本机就是最新。
///
/// 启动检查把「用户忽略过的新版本」也归到这里。手动检查传
/// `respectIgnore: false`，不会走那一支。
final class UpdateUpToDate extends UpdateCheckResult {
  const UpdateUpToDate(this.current);

  final AppVersion current;
}

/// 没查出结论。不等于没有新版本。
final class UpdateCheckFailed extends UpdateCheckResult {
  const UpdateCheckFailed(this.reason);

  final UpdateFailure reason;
}

/// 检查失败的原因。网络问题可以重试，另外两种只能等清单或安装信息修好。
enum UpdateFailure {
  /// 请求发不出去、连不上或超时。
  network,

  /// 服务器答了，但状态码不是 200，或清单内容不认识。
  manifest,

  /// 读不到本机版本号，没法比较。
  localVersion,
}

class _ManifestException implements Exception {
  const _ManifestException(this.detail);

  final String detail;

  @override
  String toString() => '清单不可用：$detail';
}

/// 下载阶段。
enum DownloadStage { downloading, verifying, done }

/// 下载进度快照。
class DownloadProgress {
  const DownloadProgress({
    required this.received,
    required this.total,
    required this.stage,
  });

  final int received;
  final int total;
  final DownloadStage stage;

  /// total 为 0 时返回 null，界面显示不确定进度，而不是 0%。
  double? get fraction {
    if (total <= 0) return null;
    return (received / total).clamp(0.0, 1.0).toDouble();
  }
}

/// 下载被用户取消。
class UpdateCancelledException implements Exception {
  const UpdateCancelledException();

  @override
  String toString() => '下载已取消';
}

/// OSS 上固定的更新清单地址。应用只硬编码这一条，安装包地址以清单为准。
///
/// 与记账、健康档案共用桶 `ligy-tally-releases`，菜谱放在 `recipe/` 下。
/// 这条地址发出去之后不能再改，否则已经装上的版本会查不到更新。
const kUpdateManifestUrl =
    'https://ligy-tally-releases.oss-cn-hangzhou.aliyuncs.com/recipe/latest.json';

/// 解析 OSS 上的 `latest.json`。字段不对或校验值格式错误时返回 null。
UpdateInfo? parseUpdateManifest(String source) {
  Object? decoded;
  try {
    decoded = jsonDecode(source);
  } on FormatException {
    return null;
  }
  if (decoded is! Map) return null;
  final body = Map<String, dynamic>.from(decoded);

  final version = AppVersion.tryParse(body['tag_name'] as String?);
  if (version == null) return null;

  final apkUrl = body['apk_url'] as String?;
  if (apkUrl == null || apkUrl.isEmpty) return null;
  final uri = Uri.tryParse(apkUrl);
  if (uri == null || uri.scheme != 'https') return null;

  final apkName = body['apk_name'] as String? ?? 'LigyRecipe-$version.apk';
  if (!apkName.endsWith('.apk')) return null;

  String? sha256;
  final rawSha = body['sha256'] as String?;
  if (rawSha != null && rawSha.trim().isNotEmpty) {
    final hex = rawSha.trim().toLowerCase();
    if (!RegExp(r'^[0-9a-f]{64}$').hasMatch(hex)) return null;
    sha256 = hex;
  }

  return UpdateInfo(
    version: version,
    tagName: body['tag_name'] as String? ?? 'v$version',
    apkUrl: apkUrl,
    apkName: apkName,
    apkSize: (body['apk_size'] as num?)?.toInt() ?? 0,
    sha256: sha256,
    releaseNotes: body['body'] as String?,
  );
}

/// 应用内更新。
///
/// 更新源是 [kUpdateManifestUrl]。下载完成后按清单里的 SHA-256 校验，
/// 安装交给系统安装器。
class UpdateService {
  UpdateService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  static const _channel = MethodChannel('com.ligy.ligy_recipe/app_update');

  /// 用户选择「忽略」的版本。只影响启动提示。
  static const _prefsIgnoredVersion = 'update.ignored_version';

  /// 读取当前安装的版本号。桌面调试没有这条通道时返回 null。
  Future<AppVersion?> currentVersion() async {
    try {
      final info = await _channel.invokeMapMethod<String, Object?>(
        'getVersionInfo',
      );
      return AppVersion.tryParse(info?['versionName'] as String?);
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  /// 查询是否有比当前安装更新的版本。
  ///
  /// 本方法不抛异常。网络和解析失败都收成 [UpdateCheckFailed]。
  ///
  /// [respectIgnore] 只给启动自动检查用。忽略的意思是这个版本别再弹启动提示，
  /// 设置页手动检查必须传 false。
  Future<UpdateCheckResult> checkForUpdate({bool respectIgnore = true}) async {
    final current = await currentVersion();
    if (current == null) {
      return const UpdateCheckFailed(UpdateFailure.localVersion);
    }

    final UpdateInfo latest;
    try {
      latest = await _fetchLatestRelease();
    } on _ManifestException {
      return const UpdateCheckFailed(UpdateFailure.manifest);
    } catch (_) {
      return const UpdateCheckFailed(UpdateFailure.network);
    }

    if (!latest.version.isNewerThan(current)) return UpdateUpToDate(current);

    if (respectIgnore) {
      final prefs = await SharedPreferences.getInstance();
      final ignored = prefs.getString(_prefsIgnoredVersion);
      if (ignored != null && ignored == latest.version.toString()) {
        return UpdateUpToDate(current);
      }
    }

    return UpdateAvailable(latest);
  }

  Future<UpdateInfo> _fetchLatestRelease() async {
    final response = await _client
        .get(Uri.parse(kUpdateManifestUrl))
        .timeout(const Duration(seconds: 12));

    if (response.statusCode != 200) {
      throw _ManifestException('HTTP ${response.statusCode}');
    }
    final info = parseUpdateManifest(utf8.decode(response.bodyBytes));
    if (info == null) throw const _ManifestException('内容不是认识的清单格式');
    return info;
  }

  /// 记住用户忽略的版本。只影响启动自动提示。
  Future<void> ignoreVersion(AppVersion version) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsIgnoredVersion, version.toString());
  }

  /// 下载 APK 并校验完整性，返回本地文件。
  ///
  /// [onProgress] 会被频繁调用。 [cancelled] 返回 true 时中止并留下可清理的半包。
  Future<File> downloadApk(
    UpdateInfo info, {
    required void Function(DownloadProgress) onProgress,
    bool Function()? cancelled,
  }) async {
    final dir = await _updateDir();
    final target = File(p.join(dir.path, info.apkName));
    final part = File('${target.path}.part');

    if (await target.exists()) {
      final expected = _expectedSha256(info);
      if (expected == null || await _verify(target, expected)) {
        onProgress(
          DownloadProgress(
            received: await target.length(),
            total: await target.length(),
            stage: DownloadStage.done,
          ),
        );
        return target;
      }
      await target.delete();
    }

    if (await part.exists()) await part.delete();

    final request = http.Request('GET', Uri.parse(info.apkUrl));
    final response = await _client
        .send(request)
        .timeout(const Duration(seconds: 30));
    if (response.statusCode != 200) {
      throw HttpException('下载失败：HTTP ${response.statusCode}');
    }

    final total = response.contentLength ?? info.apkSize;
    var received = 0;
    final sink = part.openWrite();

    try {
      await for (final chunk in response.stream) {
        if (cancelled?.call() ?? false) {
          throw const UpdateCancelledException();
        }
        sink.add(chunk);
        received += chunk.length;
        onProgress(
          DownloadProgress(
            received: received,
            total: total,
            stage: DownloadStage.downloading,
          ),
        );
      }
      await sink.flush();
    } finally {
      await sink.close();
    }

    onProgress(
      DownloadProgress(
        received: received,
        total: total,
        stage: DownloadStage.verifying,
      ),
    );
    final expected = _expectedSha256(info);
    if (expected != null && !await _verify(part, expected)) {
      await part.delete();
      throw const FileSystemException('安装包校验失败，可能下载已损坏');
    }

    if (await target.exists()) await target.delete();
    await part.rename(target.path);

    onProgress(
      DownloadProgress(
        received: received,
        total: total,
        stage: DownloadStage.done,
      ),
    );
    return target;
  }

  /// 清单里带了合法 SHA-256 就必须用；没有则跳过校验。
  String? _expectedSha256(UpdateInfo info) => info.sha256;

  Future<bool> _verify(File file, String expectedSha256) async {
    final digest = await file.openRead().transform(sha256).first;
    return digest.toString().toLowerCase() == expectedSha256;
  }

  /// 缓存目录下的 updates/，与 FileProvider 的路径声明对应。
  Future<Directory> _updateDir() async {
    final cache = await getTemporaryDirectory();
    final dir = Directory(p.join(cache.path, kUpdateCacheDirName));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  /// Android 8+ 需要「安装未知应用」授权才能拉起安装器。
  Future<bool> canInstallPackages() async {
    try {
      return await _channel.invokeMethod<bool>('canInstallPackages') ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  /// 跳到系统的「安装未知应用」设置页。
  Future<void> openInstallPermissionSettings() async {
    try {
      await _channel.invokeMethod<void>('openInstallPermissionSettings');
    } on PlatformException {
      // 设置页打不开时，用户仍可自己去系统设置里打开。
    } on MissingPluginException {
      // 非 Android 没有这页。
    }
  }

  /// 交给系统安装器。用户在系统界面确认后才会安装。
  Future<void> installApk(File apk) async {
    await _channel.invokeMethod<void>('installApk', {'path': apk.path});
  }

  /// 清掉历史安装包和半包。 [keepName] 指定的包留下，避免刚下好的包被清掉。
  Future<void> cleanupOldApks({String? keepName}) async {
    try {
      final dir = await _updateDir();
      await for (final entity in dir.list()) {
        if (entity is! File) continue;
        final name = p.basename(entity.path);
        if (keepName != null && name == keepName) continue;
        if (name.endsWith('.apk') || name.endsWith('.part')) {
          await entity.delete();
        }
      }
    } catch (_) {
      // 清理失败不影响检查和下载。
    }
  }

  void dispose() => _client.close();
}
