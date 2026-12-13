import 'dart:io';

import 'package:flutter/services.dart';

import '../source/source_link.dart';

enum SourceOpenOutcome { app, browser, failed }

class SourceOpenRequest {
  const SourceOpenRequest({
    required this.platform,
    required this.appUrl,
    required this.pageUrl,
    required this.shareUrl,
  });

  final String platform;
  final String? appUrl;
  final String pageUrl;
  final String shareUrl;

  factory SourceOpenRequest.fromRow({
    required String platform,
    required String shareUrl,
    required String pageUrl,
  }) {
    final kind = SourcePlatform.fromKey(platform);
    final page = Uri.tryParse(pageUrl);
    return SourceOpenRequest(
      platform: kind.key,
      appUrl: page == null ? null : buildAppUrl(kind, page),
      pageUrl: pageUrl,
      shareUrl: shareUrl,
    );
  }
}

abstract class SourceLauncher {
  Future<SourceOpenOutcome> launch(SourceOpenRequest request);
}

const platformChannelName = 'com.ligy.ligy_recipe/platform';

class AndroidSourceLauncher implements SourceLauncher {
  const AndroidSourceLauncher();

  static const _channel = MethodChannel(platformChannelName);

  @override
  Future<SourceOpenOutcome> launch(SourceOpenRequest request) async {
    try {
      final value = await _channel.invokeMethod<String>('openSource', {
        'platform': request.platform,
        'appUrl': request.appUrl,
        'pageUrl': request.pageUrl.isNotEmpty
            ? request.pageUrl
            : request.shareUrl,
      });
      return switch (value) {
        'app' => SourceOpenOutcome.app,
        'browser' => SourceOpenOutcome.browser,
        _ => SourceOpenOutcome.failed,
      };
    } on PlatformException {
      return SourceOpenOutcome.failed;
    } on MissingPluginException {
      return SourceOpenOutcome.failed;
    }
  }
}

class DesktopSourceLauncher implements SourceLauncher {
  const DesktopSourceLauncher();

  @override
  Future<SourceOpenOutcome> launch(SourceOpenRequest request) async {
    final url = request.pageUrl.isNotEmpty ? request.pageUrl : request.shareUrl;
    try {
      final result = await Process.run('xdg-open', [url]);
      if (result.exitCode == 0) return SourceOpenOutcome.browser;
      return SourceOpenOutcome.failed;
    } on ProcessException {
      return SourceOpenOutcome.failed;
    }
  }
}

SourceLauncher launcherForPlatform() {
  if (Platform.isAndroid) return const AndroidSourceLauncher();
  return const DesktopSourceLauncher();
}
