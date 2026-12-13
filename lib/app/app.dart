import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';

import '../core/appearance/appearance.dart';
import '../core/branding/app_brand.dart';
import '../core/media/image_storage.dart';
import '../core/theme/app_theme.dart';
import '../shared/widgets/paper_backdrop.dart';
import 'home_shell.dart';

class LigyRecipeApp extends ConsumerWidget {
  const LigyRecipeApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final config = ref.watch(appearanceProvider);
    return MaterialApp(
      title: kAppDisplayName,
      debugShowCheckedModeBanner: false,
      theme: buildMaterialTheme(Brightness.light, config),
      darkTheme: buildMaterialTheme(Brightness.dark, config),
      themeMode: config.themeMode.materialMode,
      locale: const Locale('zh', 'CN'),
      supportedLocales: const [Locale('zh', 'CN')],
      localizationsDelegates: const [
        FLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) => _ThemedShell(config: config, child: child!),
      home: const HomeShell(),
    );
  }
}

class _ThemedShell extends StatelessWidget {
  const _ThemedShell({required this.config, required this.child});

  final AppearanceConfig config;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final media = MediaQuery.of(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: colors.systemOverlayStyle,
      child: MediaQuery(
        data: media.copyWith(
          textScaler: _DensityTextScaler(
            media.textScaler,
            config.density.textScale,
          ),
        ),
        child: FTheme(
          data: foruiThemeFor(colors.brightness, config),
          child: FToaster(
            child: Stack(
              fit: StackFit.expand,
              children: [const PaperBackdrop(), _withWallpaper(colors, child)],
            ),
          ),
        ),
      ),
    );
  }

  Widget _withWallpaper(AppColors colors, Widget child) {
    if (!config.hasWallpaper) return child;
    final path = ImageStorage.resolveSyncPath(kWallpaperRelativePath);
    if (path == null) return child;
    return Stack(
      fit: StackFit.expand,
      children: [
        _WallpaperLayer(
          path: path,
          wallpaper: config.wallpaper,
          scrim: colors.canvasBase,
        ),
        child,
      ],
    );
  }
}

class _WallpaperLayer extends StatelessWidget {
  const _WallpaperLayer({
    required this.path,
    required this.wallpaper,
    required this.scrim,
  });

  final String path;
  final WallpaperConfig wallpaper;
  final Color scrim;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: Stack(
        fit: StackFit.expand,
        children: [
          ImageFiltered(
            enabled: wallpaper.blur > 0,
            imageFilter: ui.ImageFilter.blur(
              sigmaX: wallpaper.blur,
              sigmaY: wallpaper.blur,
            ),
            child: Image(
              key: ValueKey(wallpaper.stamp),
              image: FileImage(File(path)),
              fit: BoxFit.cover,
              errorBuilder: (context, error, stack) => const SizedBox.shrink(),
            ),
          ),
          ColoredBox(color: scrim.withValues(alpha: 1 - wallpaper.opacity)),
        ],
      ),
    );
  }
}

class _DensityTextScaler extends TextScaler {
  const _DensityTextScaler(this.base, this.factor);

  final TextScaler base;
  final double factor;

  @override
  double scale(double fontSize) => base.scale(fontSize * factor);

  @override
  // ignore: deprecated_member_use
  double get textScaleFactor => base.textScaleFactor * factor;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is _DensityTextScaler &&
          other.base == base &&
          other.factor == factor);

  @override
  int get hashCode => Object.hash(base, factor);
}
