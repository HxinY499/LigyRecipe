import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app.dart';
import 'core/appearance/appearance.dart';
import 'core/media/image_storage.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final warmUp = ImageStorage.warmUp();
  final appearance = await _loadAppearance();
  await warmUp;
  runApp(
    ProviderScope(
      overrides: [
        if (appearance != null)
          appearanceProvider.overrideWith(
            () => AppearanceController.seeded(appearance),
          ),
      ],
      child: const LigyRecipeApp(),
    ),
  );
}

Future<AppearanceConfig?> _loadAppearance() async {
  try {
    return await loadAppearanceConfig(await SharedPreferences.getInstance());
  } on Exception {
    return null;
  }
}
