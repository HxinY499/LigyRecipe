import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';
import 'package:ligy_recipe/core/appearance/appearance.dart';
import 'package:ligy_recipe/core/theme/app_theme.dart';
import 'package:ligy_recipe/core/update/app_version.dart';
import 'package:ligy_recipe/core/update/update_available_sheet.dart';
import 'package:ligy_recipe/core/update/update_controller.dart';
import 'package:ligy_recipe/core/update/update_progress.dart';
import 'package:ligy_recipe/core/update/update_service.dart';
import 'package:ligy_recipe/features/settings/presentation/about_card.dart';

Widget _host(Widget home, {UpdateService? service}) {
  const config = AppearanceConfig.initial;
  return ProviderScope(
    overrides: [
      if (service != null) updateServiceProvider.overrideWithValue(service),
    ],
    child: MaterialApp(
      locale: const Locale('zh', 'CN'),
      supportedLocales: const [Locale('zh', 'CN')],
      localizationsDelegates: const [
        FLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: buildMaterialTheme(Brightness.light, config),
      builder: (context, child) => FTheme(
        data: foruiThemeFor(Brightness.light, config),
        child: FToaster(child: child!),
      ),
      home: home,
    ),
  );
}

UpdateInfo _info({String? notes, int size = 57 * 1024 * 1024}) {
  return UpdateInfo(
    version: const AppVersion(1, 2, 0),
    tagName: 'v1.2.0',
    apkUrl: 'https://ligy-tally-releases.oss-cn-hangzhou.aliyuncs.com/a.apk',
    apkName: 'LigyRecipe-1.2.0.apk',
    apkSize: size,
    releaseNotes: notes,
  );
}

class _HangingUpdateService extends UpdateService {
  @override
  Future<AppVersion?> currentVersion() async => const AppVersion(1, 1, 0);

  @override
  Future<bool> canInstallPackages() async => true;

  @override
  Future<void> cleanupOldApks({String? keepName}) async {}

  @override
  Future<File> downloadApk(
    UpdateInfo info, {
    required void Function(DownloadProgress) onProgress,
    bool Function()? cancelled,
  }) {
    return Completer<File>().future;
  }
}

class _NetworkFailureService extends UpdateService {
  @override
  Future<AppVersion?> currentVersion() async => const AppVersion(1, 1, 0);

  @override
  Future<UpdateCheckResult> checkForUpdate({bool respectIgnore = true}) async {
    return const UpdateCheckFailed(UpdateFailure.network);
  }
}

class _OfferUpdateService extends UpdateService {
  @override
  Future<AppVersion?> currentVersion() async => const AppVersion(1, 1, 0);

  @override
  Future<bool> canInstallPackages() async => true;

  @override
  Future<void> cleanupOldApks({String? keepName}) async {}

  @override
  Future<UpdateCheckResult> checkForUpdate({bool respectIgnore = true}) async {
    return UpdateAvailable(
      _info(notes: '## 更新内容\n\n- 一条说明', size: 12 * 1024 * 1024),
    );
  }

  @override
  Future<File> downloadApk(
    UpdateInfo info, {
    required void Function(DownloadProgress) onProgress,
    bool Function()? cancelled,
  }) {
    return Completer<File>().future;
  }
}

void main() {
  testWidgets('浮层展示版本、体积和更新条目', (tester) async {
    await tester.pumpWidget(
      _host(
        Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () {
                  showUpdateAvailableSheet(
                    context,
                    _info(
                      notes: '''
## 更新内容

- 功能 步骤可以单独计时
- 分类可以拖动排序
''',
                    ),
                  );
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('发现新版本'), findsOneWidget);
    expect(find.text('v1.2.0 · 57MB'), findsOneWidget);
    expect(find.text('步骤可以单独计时'), findsOneWidget);
    expect(find.text('功能 步骤可以单独计时'), findsNothing);
    expect(find.text('分类可以拖动排序'), findsOneWidget);
    expect(find.byIcon(FLucideIcons.sparkles), findsOneWidget);
    expect(find.text('忽略'), findsOneWidget);
    expect(find.text('更新'), findsOneWidget);
  });

  testWidgets('点更新后浮层不关，按钮换成进度和取消', (tester) async {
    final service = _HangingUpdateService();
    addTearDown(service.dispose);
    await tester.pumpWidget(
      _host(
        Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () {
                  showUpdateAvailableSheet(
                    context,
                    _info(notes: '## 更新内容\n\n- 一条说明'),
                  );
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
        service: service,
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('更新'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('发现新版本'), findsOneWidget);
    expect(find.text('更新'), findsNothing);
    expect(find.text('取消'), findsOneWidget);
    expect(find.text('0 / 57 MB'), findsOneWidget);
    await tester.pumpAndSettle();
  });

  testWidgets('点忽略返回 ignore', (tester) async {
    UpdateSheetAction? action;
    await tester.pumpWidget(
      _host(
        Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () async {
                  action = await showUpdateAvailableSheet(
                    context,
                    _info(notes: '## 更新内容\n\n- 一条说明'),
                  );
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('忽略'));
    await tester.pumpAndSettle();
    expect(action, UpdateSheetAction.ignore);
  });

  testWidgets('设置页检查失败时把原因留在这一行', (tester) async {
    final service = _NetworkFailureService();
    addTearDown(service.dispose);
    await tester.pumpWidget(
      _host(const Scaffold(body: AboutCard()), service: service),
    );
    await tester.pumpAndSettle();

    expect(find.text('检查更新'), findsOneWidget);
    expect(find.text('版本 1.1.0'), findsOneWidget);

    await tester.tap(find.text('检查更新'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('检查更新失败，请确认网络后重试'), findsWidgets);
    await tester.pumpAndSettle();
  });

  testWidgets('设置页发现新版本后可以点进去下载', (tester) async {
    final service = _OfferUpdateService();
    addTearDown(service.dispose);
    await tester.pumpWidget(
      _host(const Scaffold(body: AboutCard()), service: service),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('检查更新'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('发现新版本 v1.2.0'), findsWidgets);
    expect(find.text('更新到 v1.2.0'), findsOneWidget);
    expect(find.text('新版本'), findsOneWidget);
    expect(find.text('安装包 12MB'), findsOneWidget);

    await tester.tap(find.text('更新到 v1.2.0'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('0 / 12 MB'), findsOneWidget);
    await tester.pumpAndSettle();
  });

  test('进度文案有体积时写兆字节，校验中换短句', () {
    const info = UpdateInfo(
      version: AppVersion(1, 2, 0),
      tagName: 'v1.2.0',
      apkUrl: 'https://example.com/a.apk',
      apkName: 'a.apk',
      apkSize: 25 * 1024 * 1024,
    );
    expect(
      updateDownloadLabel(
        UpdateState(
          phase: UpdatePhase.downloading,
          info: info,
          progress: const DownloadProgress(
            received: 12 * 1024 * 1024,
            total: 25 * 1024 * 1024,
            stage: DownloadStage.downloading,
          ),
        ),
      ),
      '12 / 25 MB',
    );
    expect(
      updateDownloadChipLabel(
        const UpdateState(
          phase: UpdatePhase.verifying,
          info: info,
          progress: DownloadProgress(
            received: 25 * 1024 * 1024,
            total: 25 * 1024 * 1024,
            stage: DownloadStage.verifying,
          ),
        ),
      ),
      '正在校验',
    );
  });
}
