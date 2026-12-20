import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ligy_recipe/core/update/app_version.dart';
import 'package:ligy_recipe/core/update/update_controller.dart';
import 'package:ligy_recipe/core/update/update_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('com.ligy.ligy_recipe/app_update');

  void mockNativeVersion(String? versionName) {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          if (call.method != 'getVersionInfo') return null;
          if (versionName == null) return null;
          return <String, Object?>{'versionName': versionName};
        });
  }

  String manifest({required String tag}) => jsonEncode({
    'tag_name': tag,
    'body': '## 更新内容\n\n- 步骤可以单独计时',
    'apk_name': 'LigyRecipe-${tag.substring(1)}.apk',
    'apk_url':
        'https://ligy-tally-releases.oss-cn-hangzhou.aliyuncs.com/recipe/LigyRecipe-${tag.substring(1)}.apk',
    'apk_size': 24516200,
    'sha256': 'a' * 64,
  });

  http.Response ok(String body) => http.Response.bytes(utf8.encode(body), 200);

  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() => mockNativeVersion(null));

  group('checkForUpdate', () {
    test('线上更新时给 UpdateAvailable', () async {
      mockNativeVersion('1.1.0');
      final service = UpdateService(
        client: MockClient((_) async => ok(manifest(tag: 'v1.2.0'))),
      );
      addTearDown(service.dispose);

      final result = await service.checkForUpdate();
      expect(result, isA<UpdateAvailable>());
      expect(
        (result as UpdateAvailable).info.version,
        const AppVersion(1, 2, 0),
      );
    });

    test('本机已是最新时给 UpdateUpToDate，并带上本机版本号', () async {
      mockNativeVersion('1.2.0');
      final service = UpdateService(
        client: MockClient((_) async => ok(manifest(tag: 'v1.2.0'))),
      );
      addTearDown(service.dispose);

      final result = await service.checkForUpdate();
      expect(result, isA<UpdateUpToDate>());
      expect((result as UpdateUpToDate).current, const AppVersion(1, 2, 0));
    });

    test('连不上时给 network 失败', () async {
      mockNativeVersion('1.1.0');
      final service = UpdateService(
        client: MockClient((_) => throw const SocketExceptionStub()),
      );
      addTearDown(service.dispose);

      final result = await service.checkForUpdate();
      expect(result, isA<UpdateCheckFailed>());
      expect((result as UpdateCheckFailed).reason, UpdateFailure.network);
    });

    test('超时时给 network 失败', () async {
      mockNativeVersion('1.1.0');
      final service = UpdateService(
        client: MockClient((_) => throw TimeoutException('timeout')),
      );
      addTearDown(service.dispose);

      final result = await service.checkForUpdate();
      expect((result as UpdateCheckFailed).reason, UpdateFailure.network);
    });

    test('服务器答了但不是 200，归到 manifest', () async {
      mockNativeVersion('1.1.0');
      final service = UpdateService(
        client: MockClient((_) async => http.Response('nope', 403)),
      );
      addTearDown(service.dispose);

      final result = await service.checkForUpdate();
      expect((result as UpdateCheckFailed).reason, UpdateFailure.manifest);
    });

    test('清单格式不认识，也归到 manifest', () async {
      mockNativeVersion('1.1.0');
      final service = UpdateService(
        client: MockClient((_) async => ok('{"foo":1}')),
      );
      addTearDown(service.dispose);

      final result = await service.checkForUpdate();
      expect((result as UpdateCheckFailed).reason, UpdateFailure.manifest);
    });

    test('读不到本机版本号时给 localVersion 失败', () async {
      mockNativeVersion(null);
      final service = UpdateService(
        client: MockClient((_) async => ok(manifest(tag: 'v1.2.0'))),
      );
      addTearDown(service.dispose);

      final result = await service.checkForUpdate();
      expect((result as UpdateCheckFailed).reason, UpdateFailure.localVersion);
    });

    test('被忽略的版本对启动检查等价于已是最新，手动检查照样看得到', () async {
      mockNativeVersion('1.1.0');
      final service = UpdateService(
        client: MockClient((_) async => ok(manifest(tag: 'v1.2.0'))),
      );
      addTearDown(service.dispose);
      await service.ignoreVersion(const AppVersion(1, 2, 0));

      expect(await service.checkForUpdate(), isA<UpdateUpToDate>());
      expect(
        await service.checkForUpdate(respectIgnore: false),
        isA<UpdateAvailable>(),
      );
    });
  });

  group('手动检查的提示文案', () {
    Future<ManualCheckOutcome> check(http.Client client) async {
      final service = UpdateService(client: client);
      addTearDown(service.dispose);
      final controller = UpdateController(service);
      addTearDown(controller.dispose);
      return controller.checkManually();
    }

    test('查不到时说的是失败，且不带版本号', () async {
      mockNativeVersion('1.1.0');
      final outcome = await check(
        MockClient((_) => throw const SocketExceptionStub()),
      );

      expect(outcome.failed, isTrue);
      expect(outcome.message, contains('失败'));
      expect(outcome.message, isNot(contains('最新')));
      expect(outcome.message, isNot(contains('1.1.0')));
    });

    test('真的已是最新时不算失败，且带上版本号', () async {
      mockNativeVersion('1.2.0');
      final outcome = await check(
        MockClient((_) async => ok(manifest(tag: 'v1.2.0'))),
      );

      expect(outcome.failed, isFalse);
      expect(outcome.message, '当前已是最新版本 (v1.2.0)');
    });

    test('发现新版本时报出版本号', () async {
      mockNativeVersion('1.1.0');
      final outcome = await check(
        MockClient((_) async => ok(manifest(tag: 'v1.2.0'))),
      );

      expect(outcome.failed, isFalse);
      expect(outcome.message, '发现新版本 v1.2.0');
    });

    test('三种失败原因给的是三句不同的话', () async {
      mockNativeVersion('1.1.0');
      final network = await check(
        MockClient((_) => throw const SocketExceptionStub()),
      );
      final serverSide = await check(
        MockClient((_) async => http.Response('nope', 403)),
      );
      mockNativeVersion(null);
      final localVersion = await check(
        MockClient((_) async => ok(manifest(tag: 'v1.2.0'))),
      );

      final messages = {
        network.message,
        serverSide.message,
        localVersion.message,
      };
      expect(messages, hasLength(3));
      for (final outcome in [network, serverSide, localVersion]) {
        expect(outcome.failed, isTrue);
      }
    });
  });
}

class SocketExceptionStub implements Exception {
  const SocketExceptionStub();

  @override
  String toString() => '连不上';
}
