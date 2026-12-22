import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app.dart';
import 'app/providers.dart';
import 'features/recipe/domain/recipe_models.dart';
import 'features/recipe/application/kitchen_timers.dart';
import 'core/appearance/appearance.dart';
import 'core/media/image_storage.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final warmUp = ImageStorage.warmUp();
  SharedPreferences? prefs;
  AppearanceConfig? appearance;
  try {
    prefs = await SharedPreferences.getInstance();
    appearance = await loadAppearanceConfig(prefs);
  } on Exception {
    // 偏好不可用时仍可使用本地菜谱。
  }
  await warmUp;
  final sort = prefs?.getString('recipeSort');
  final showCookingMode = prefs?.getBool(showCookingModePrefsKey) ?? false;
  runApp(
    ProviderScope(
      overrides: [
        kitchenTimersProvider.overrideWith(
          (ref) => KitchenTimers(prefs: prefs),
        ),
        recipeSortProvider.overrideWith(
          (ref) =>
              RecipeSort.values.where((v) => v.name == sort).firstOrNull ??
              RecipeSort.count,
        ),
        showCookingModeProvider.overrideWith((ref) => showCookingMode),
        if (appearance case final config?)
          appearanceProvider.overrideWith(
            () => AppearanceController.seeded(config),
          ),
      ],
      child: const LigyRecipeApp(),
    ),
  );
}
