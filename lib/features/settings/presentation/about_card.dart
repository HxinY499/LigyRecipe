import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';

import '../../../core/branding/app_brand.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/update/update_controller.dart';
import '../../../core/update/update_progress.dart';
import '../../../shared/widgets/app_widgets.dart';
import 'settings_widgets.dart';

/// 关于卡片：应用名、当前版本，以及检查更新。
///
/// 版本号优先读安装包里的 versionName。读不到时用打包时写下的 [kAppVersion]。
class AboutCard extends ConsumerStatefulWidget {
  const AboutCard({super.key});

  @override
  ConsumerState<AboutCard> createState() => _AboutCardState();
}

class _AboutCardState extends ConsumerState<AboutCard> {
  String _versionText = '正在读取版本…';
  String? _status;
  bool _checking = false;

  @override
  void initState() {
    super.initState();
    _loadVersion();
  }

  Future<void> _loadVersion() async {
    final version = await ref.read(updateServiceProvider).currentVersion();
    if (!mounted) return;
    setState(() {
      _versionText = '版本 ${version?.toString() ?? kAppVersion}';
    });
  }

  Future<void> _checkUpdate() async {
    setState(() {
      _checking = true;
      _status = '正在检查…';
    });
    final outcome = await ref
        .read(updateControllerProvider.notifier)
        .checkManually();
    if (!mounted) return;
    setState(() {
      _checking = false;
      if (!outcome.isSilent) _status = outcome.message;
    });
    if (outcome.isSilent) return;
    showAppToast(
      context,
      message: outcome.message,
      level: outcome.failed ? AppToastLevel.error : AppToastLevel.info,
    );
  }

  @override
  Widget build(BuildContext context) {
    final updateState = ref.watch(updateControllerProvider);
    final updateInfo = updateState.info;
    final failed = updateState.phase == UpdatePhase.failed;
    final offeringUpdate =
        updateInfo != null && updateState.phase != UpdatePhase.idle;
    final busy = _checking || updateState.isBusy;
    final downloading = updateState.isBusy;

    ref.listen<UpdateState>(updateControllerProvider, (previous, next) {
      final message = next.message;
      if (next.phase == UpdatePhase.failed &&
          message != null &&
          message != _status) {
        setState(() => _status = message);
      }
    });

    final String? subtitle;
    if (downloading) {
      subtitle = updateDownloadLabel(updateState);
    } else if (_checking) {
      subtitle = '正在检查…';
    } else if (failed && updateState.message != null) {
      subtitle = updateState.message;
    } else if (offeringUpdate && updateInfo.apkSize > 0) {
      subtitle =
          '安装包 ${(updateInfo.apkSize / 1024 / 1024).toStringAsFixed(0)}MB';
    } else if (!offeringUpdate) {
      subtitle = _status;
    } else {
      subtitle = null;
    }

    final Widget? trailing;
    if (downloading) {
      trailing = SizedBox(
        width: 48,
        child: UpdateDownloadTrack(
          fraction: updateState.phase == UpdatePhase.verifying
              ? null
              : updateState.progress?.fraction,
          height: 6,
        ),
      );
    } else if (_checking) {
      trailing = const RowSpinner();
    } else {
      trailing = null;
    }

    final retrying = failed && offeringUpdate;
    return SettingsCard(
      children: [
        SettingsItem(
          icon: FLucideIcons.bookOpen,
          title: kAppDisplayName,
          subtitle: _versionText,
          trailing: offeringUpdate && !failed ? const _NewMark() : null,
        ),
        SettingsItem(
          icon: offeringUpdate
              ? FLucideIcons.cloudDownload
              : FLucideIcons.refreshCw,
          title: retrying
              ? '重试更新'
              : offeringUpdate
              ? '更新到 v${updateInfo.version}'
              : '检查更新',
          subtitle: subtitle,
          accent: offeringUpdate,
          trailing: trailing,
          showChevron: !busy,
          onTap: busy
              ? null
              : offeringUpdate
              ? () => ref
                    .read(updateControllerProvider.notifier)
                    .downloadAndInstall()
              : _checkUpdate,
        ),
      ],
    );
  }
}

class _NewMark extends StatelessWidget {
  const _NewMark();

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: colors.primarySoft,
        borderRadius: context.radii.chipAll,
      ),
      child: Text(
        '新版本',
        style: TextStyle(
          color: colors.action,
          fontSize: 12,
          height: 1.2,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
