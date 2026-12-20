import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/platform/source_launcher.dart';

const _platform = MethodChannel(platformChannelName);
const _key = 'kitchenTimers';
final kitchenTimersProvider = ChangeNotifierProvider<KitchenTimers>(
  (ref) => KitchenTimers(),
);

Future<T?> _invoke<T>(String name, Object args) async {
  try {
    return await _platform.invokeMethod<T>(name, args);
  } on PlatformException {
    return null;
  } on MissingPluginException {
    return null;
  }
}

Future<void> keepKitchenAwake(bool enabled) =>
    _invoke<void>('keepAwake', enabled);

class KitchenTimer {
  KitchenTimer(
    this.id,
    this.stepId,
    this.title,
    this.minutes,
    this.remaining,
    this.deadline,
  );
  final int id;
  final String stepId;
  final String title;
  final int minutes;
  int remaining;
  int? deadline;
  bool get running => deadline != null;
  bool get finished => remaining == 0;
  String get display =>
      '${(remaining ~/ 60).toString().padLeft(2, '0')}:${(remaining % 60).toString().padLeft(2, '0')}';
  List<Object?> toJson() => [id, stepId, title, minutes, remaining, deadline];
}

// 倒计时按截止时刻计算，页面卸载及应用切到后台不改变到点时间。
class KitchenTimers extends ChangeNotifier with WidgetsBindingObserver {
  KitchenTimers({SharedPreferences? prefs, DateTime Function()? clock})
    : _prefs = prefs,
      _clock = clock ?? DateTime.now {
    WidgetsBinding.instance.addObserver(this);
    final saved = prefs?.getString(_key);
    if (saved == null) return;
    // 异常的临时计时记录不应影响整本菜谱的打开。
    try {
      final records = jsonDecode(saved);
      if (records is! List) return;
      for (final record in records) {
        if (record case [
          int id,
          String step,
          String title,
          int minutes,
          int remaining,
          int? due,
        ] when minutes > 0 && remaining >= 0) {
          _items.add(KitchenTimer(id, step, title, minutes, remaining, due));
        }
      }
    } on FormatException {
      return;
    }
    _sync();
    _ensureTicker();
  }

  final SharedPreferences? _prefs;
  final DateTime Function() _clock;
  final _items = <KitchenTimer>[];
  List<KitchenTimer> get items => List.unmodifiable(_items);
  Timer? _ticker;
  bool _disposed = false;
  bool approximate = false;
  int get _now => _clock().millisecondsSinceEpoch;

  KitchenTimer? lookup(String key) =>
      _items.where((i) => i.stepId == key).firstOrNull;

  KitchenTimer start(String key, String title, int minutes) {
    final existing = lookup(key);
    if (existing != null) {
      if (!existing.running) resume(existing);
      return existing;
    }
    var id = _now & 0x7fffffff;
    while (_items.any((i) => i.id == id)) {
      id = (id + 1) & 0x7fffffff;
    }
    final item = KitchenTimer(id, key, title, minutes, minutes * 60, null);
    _items.add(item);
    resume(item);
    return item;
  }

  void _ensureTicker() {
    if (_items.any((t) => t.running)) {
      _ticker ??= Timer.periodic(const Duration(seconds: 1), (_) => tick());
    } else {
      _ticker?.cancel();
      _ticker = null;
    }
  }

  void tick() {
    var changed = false;
    var completed = false;
    for (final item in _items.where((i) => i.running)) {
      final left = ((item.deadline! - _now) / 1000).ceil().clamp(
        0,
        item.minutes * 60,
      );
      if (left != item.remaining) changed = true;
      item.remaining = left;
      if (left == 0) {
        item.deadline = null;
        completed = true;
        unawaited(_alert(item.id));
      }
    }
    if (completed) {
      _changed();
    } else if (changed) {
      notifyListeners();
    }
  }

  Future<void> _alert(int id) async {
    await _invoke<void>('fire', id);
    if (defaultTargetPlatform != TargetPlatform.android) {
      await SystemSound.play(SystemSoundType.alert);
      await HapticFeedback.heavyImpact();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _sync();
  }

  // 从系统闹钟授权页返回后，重新安排仍在运行的提醒。
  void _sync() {
    tick();
    for (final item in _items.where((t) => t.running)) {
      unawaited(_schedule(item, requestPermission: false));
    }
  }

  Future<void> _schedule(
    KitchenTimer item, {
    bool requestPermission = true,
  }) async {
    final exact = await _invoke<bool>('schedule', {
      'id': item.id,
      'title': item.title,
      'requestPermission': requestPermission,
      'due': item.deadline,
    });
    if (!_disposed && exact != null && approximate == exact) {
      approximate = !exact;
      notifyListeners();
    }
  }

  Future<void> alarmSettings() => _invoke<void>('alarmSettings', true);

  void resume(KitchenTimer item) {
    if (item.finished) item.remaining = item.minutes * 60;
    item.deadline = _now + item.remaining * 1000;
    unawaited(_schedule(item));
    _changed();
  }

  void pause(KitchenTimer item, {bool reset = false}) {
    item.deadline = null;
    if (reset) item.remaining = item.minutes * 60;
    unawaited(_invoke<void>('cancel', item.id));
    _changed();
  }

  void remove(KitchenTimer item) {
    _items.remove(item);
    unawaited(_invoke<void>('cancel', item.id));
    _changed();
  }

  void _changed() {
    _ensureTicker();
    _prefs?.setString(_key, jsonEncode(_items));
    notifyListeners();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _disposed = true;
    _ticker?.cancel();
    super.dispose();
  }
}
