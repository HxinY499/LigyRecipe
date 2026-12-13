import 'package:flutter/services.dart';

import 'source_launcher.dart';

/// 接收其他 App 分享过来的文本。桌面没有这条通道，调用会安静结束。
class IncomingShare {
  IncomingShare({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel(platformChannelName);

  final MethodChannel _channel;
  var _started = false;

  Future<void> start(void Function(String text) onShare) async {
    if (_started) return;
    _started = true;
    _channel.setMethodCallHandler((call) async {
      if (call.method != 'onShare') return;
      final text = call.arguments;
      if (text is String && text.trim().isNotEmpty) onShare(text);
    });
    try {
      final initial = await _channel.invokeMethod<String>('getInitialShare');
      if (initial != null && initial.trim().isNotEmpty) onShare(initial);
    } on MissingPluginException {
      return;
    } on PlatformException {
      return;
    }
  }
}
