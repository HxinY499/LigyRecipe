import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../theme/app_accent.dart';
import '../theme/app_radius.dart';
import 'appearance_config.dart';

/// 整套外观配置的落盘 key。
const appearancePrefsKey = 'appearance_config';

/// 第一版把没改过的强调色写成 `blue`。这个标记记下「已经把那份默认值换成陶土」，
/// 之后用户再选蓝会留下。
const _warmAccentMigratedKey = 'appearance_warm_accent_migrated';

/// 合并之前每一项各占一个 key 的旧格式。
///
/// 只在新 key 不存在时读一次（首次升级），读完把整套写进新 key 并**删掉**旧 key。
/// 留着旧 key 会让同一个偏好在盘上有两份，下一个改这块的人必然要问
/// 「到底哪份是准的」；而删掉的代价只是「装回旧版本会看到默认外观」，
/// 账单数据一个字节都不受影响。
const _legacyThemeMode = 'app_theme_mode';
const _legacyAccent = 'app_accent';
const _legacyCorner = 'app_corner_style';
const _legacyImageStyle = 'transaction_image_style';
const _legacyBackdropBlur = 'backdrop_blur_sigma';
const _legacyPickerLayout = 'category_picker_layout';
const _legacyMoneyGrouped = 'money_grouped';

/// 全部外观偏好的唯一持有者。
///
/// ## 读盘发生在 `runApp` 之前
///
/// 与旧的九个 controller 不同，这里**不**做「先给默认值、异步读盘再覆盖」。
/// `main.dart` 会先 await 一次读盘，把结果通过 [seeded] 注入，所以第一帧
/// 就是终态。代价是启动多等一次 SharedPreferences 初始化（与已有的
/// `ImageStorage.warmUp()` 同量级），换掉的是「锁定深色 + 紧凑 + 悬浮底栏
/// 的用户看到版式分几帧重排」。
///
/// 没有注入种子时（测试、以及万一读盘失败）退回异步读盘，行为与旧版一致，
/// 用 [ready] 可以等它读完。
class AppearanceController extends Notifier<AppearanceConfig> {
  AppearanceController() : _seed = null;

  /// 用已经读好的配置构造，跳过异步读盘。见 `main.dart`。
  AppearanceController.seeded(AppearanceConfig seed) : _seed = seed;

  final AppearanceConfig? _seed;

  final Completer<void> _ready = Completer<void>();

  /// 读盘完成。注入种子时立刻完成。
  Future<void> get ready => _ready.future;

  @override
  AppearanceConfig build() {
    final seed = _seed;
    if (seed != null) {
      if (!_ready.isCompleted) _ready.complete();
      return seed;
    }
    _load();
    return AppearanceConfig.initial;
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final loaded = await loadAppearanceConfig(prefs);
      if (loaded != state) state = loaded;
    } finally {
      if (!_ready.isCompleted) _ready.complete();
    }
  }
}

/// 从偏好里读出整套外观，必要时做一次旧格式迁移。
///
/// 独立成顶层函数是为了 `main.dart` 能在 `runApp` 之前直接调用它，
/// 不必先建一个 ProviderContainer。
Future<AppearanceConfig> loadAppearanceConfig(SharedPreferences prefs) async {
  final raw = prefs.getString(appearancePrefsKey);
  if (raw != null) {
    final decoded = AppearanceConfig.decode(raw);
    return _migrateWarmAccent(prefs, decoded);
  }
  final migrated = _migrateLegacy(prefs);
  await prefs.setString(appearancePrefsKey, migrated.encode());
  await prefs.setBool(_warmAccentMigratedKey, true);
  await _clearLegacy(prefs);
  return migrated;
}

/// 只在第一次读到旧默认蓝时换成陶土，并记下已经迁过。
Future<AppearanceConfig> _migrateWarmAccent(
  SharedPreferences prefs,
  AppearanceConfig config,
) async {
  if (prefs.getBool(_warmAccentMigratedKey) == true) return config;
  final next = config.accent == const AccentChoice.preset(AppAccent.blue)
      ? config.copyWith(accent: AccentChoice.initial)
      : config;
  if (next != config) {
    await prefs.setString(appearancePrefsKey, next.encode());
  }
  await prefs.setBool(_warmAccentMigratedKey, true);
  return next;
}

/// 把旧的七个 key 拼成一套配置。缺哪个就用哪个的默认值——
/// 老用户没设过的项本来就该是默认。
AppearanceConfig _migrateLegacy(SharedPreferences prefs) {
  final blur = prefs.getDouble(_legacyBackdropBlur);
  return AppearanceConfig(
    themeMode: AppThemeMode.decode(prefs.getString(_legacyThemeMode)),
    accent: AccentChoice.decode(prefs.getString(_legacyAccent)),
    corner: AppCornerStyle.decode(prefs.getString(_legacyCorner)),
    transactionImageStyle: TransactionImageStyle.decode(
      prefs.getString(_legacyImageStyle),
    ),
    backdropBlur: blur == null
        ? kBackdropBlurDefault
        : blur.clamp(kBackdropBlurMin, kBackdropBlurMax).toDouble(),
    categoryPickerLayout: CategoryPickerLayout.decode(
      prefs.getString(_legacyPickerLayout),
    ),
    moneyGrouped: prefs.getBool(_legacyMoneyGrouped) ?? true,
  );
}

Future<void> _clearLegacy(SharedPreferences prefs) async {
  for (final key in const [
    _legacyThemeMode,
    _legacyAccent,
    _legacyCorner,
    _legacyImageStyle,
    _legacyBackdropBlur,
    _legacyPickerLayout,
    _legacyMoneyGrouped,
  ]) {
    await prefs.remove(key);
  }
}

final appearanceProvider =
    NotifierProvider<AppearanceController, AppearanceConfig>(
      AppearanceController.new,
    );

/// ── 单项选择器 ────────────────────────────────────────────────
///
/// 每一项一个 `Provider`，而不是让页面直接 watch 整个 [appearanceProvider]。
/// Riverpod 的 `Provider` 会用 `==` 比较结果，值没变就不通知——所以改一个
/// 圆角档位不会让明细页那几十行账单跟着重建。这比合并之前的九个
/// `NotifierProvider` 粒度更细，不是更粗。
///
/// 名字与合并之前保持一致，调用点的 `ref.watch(...)` 不用改；
/// 只有写入方从 `xxxProvider.notifier` 换成 [appearanceProvider]`.notifier`。
final navBarStyleProvider = Provider<NavBarStyle>(
  (ref) => ref.watch(appearanceProvider).navBarStyle,
);
