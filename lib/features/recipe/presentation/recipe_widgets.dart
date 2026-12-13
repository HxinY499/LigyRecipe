import 'package:flutter/material.dart';
import 'package:forui/forui.dart';

import '../../../core/media/image_storage.dart';
import '../../../core/source/source_link.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/local_image.dart';
import '../domain/recipe_models.dart';

const dishNameFont = 'ZCOOLKuaiLe';

const dishCardBorder = Color(0xFFE6E1DC);

const logoRose = Color(0xFFE23D6B);

const logoRoseSoft = Color(0xFFF09BB3);

class CookCrown extends StatelessWidget {
  const CookCrown({super.key, required this.rank});

  final int rank;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '做过次数第 $rank 名',
      child: SizedBox(
        width: 42,
        height: 38,
        child: CustomPaint(
          painter: _CrownPainter(metal: _crownMetal(rank)),
          child: Align(
            alignment: const Alignment(0, 0.62),
            child: Text(
              '$rank',
              style: TextStyle(
                color: _crownMetal(rank).numeral,
                fontSize: 12,
                fontWeight: FontWeight.w800,
                height: 1,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CrownMetal {
  const _CrownMetal({
    required this.light,
    required this.mid,
    required this.dark,
    required this.numeral,
  });

  final Color light;
  final Color mid;
  final Color dark;
  final Color numeral;
}

_CrownMetal _crownMetal(int rank) {
  return switch (rank) {
    1 => const _CrownMetal(
      light: Color(0xFFFFF3C4),
      mid: Color(0xFFE2B340),
      dark: Color(0xFF8C6412),
      numeral: Color(0xFF3A2A08),
    ),
    2 => const _CrownMetal(
      light: Color(0xFFF7F8FA),
      mid: Color(0xFFC5CCD4),
      dark: Color(0xFF6E7782),
      numeral: Color(0xFF242A30),
    ),
    _ => const _CrownMetal(
      light: Color(0xFFF6D2B0),
      mid: Color(0xFFC4844A),
      dark: Color(0xFF7A4520),
      numeral: Color(0xFFFFF8F2),
    ),
  };
}

class _CrownPainter extends CustomPainter {
  const _CrownPainter({required this.metal});

  final _CrownMetal metal;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final crown = Path()
      ..moveTo(1.5, h - 2)
      ..lineTo(1.5, h * 0.62)
      ..quadraticBezierTo(w * 0.08, h * 0.18, w * 0.22, h * 0.40)
      ..quadraticBezierTo(w * 0.32, h * 0.54, w * 0.38, h * 0.52)
      ..quadraticBezierTo(w * 0.44, h * 0.16, w * 0.50, h * 0.06)
      ..quadraticBezierTo(w * 0.56, h * 0.16, w * 0.62, h * 0.52)
      ..quadraticBezierTo(w * 0.68, h * 0.54, w * 0.78, h * 0.40)
      ..quadraticBezierTo(w * 0.92, h * 0.18, w - 1.5, h * 0.62)
      ..lineTo(w - 1.5, h - 2)
      ..close();
    canvas.drawShadow(crown, const Color(0x66000000), 1.5, false);
    canvas.drawPath(crown, Paint()..color = Colors.white);
    canvas.drawPath(
      crown,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [metal.light, metal.mid, metal.dark],
          stops: const [0, 0.45, 1],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      crown,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..strokeJoin = StrokeJoin.round,
    );
    final jewel = Paint()..color = metal.light;
    canvas.drawCircle(Offset(w * 0.22, h * 0.38), 1.7, jewel);
    canvas.drawCircle(Offset(w * 0.50, h * 0.08), 1.8, jewel);
    canvas.drawCircle(Offset(w * 0.78, h * 0.38), 1.7, jewel);
  }

  @override
  bool shouldRepaint(covariant _CrownPainter oldDelegate) =>
      oldDelegate.metal != metal;
}

class SectionHeading extends StatelessWidget {
  const SectionHeading(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 28, bottom: 12),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w700,
          height: 1.2,
          color: context.colors.ink,
        ),
      ),
    );
  }
}

class PlatformBadge extends StatelessWidget {
  const PlatformBadge({super.key, required this.platform});

  final String platform;

  @override
  Widget build(BuildContext context) {
    final kind = SourcePlatform.fromKey(platform);
    final color = switch (kind) {
      SourcePlatform.bilibili => const Color(0xFF00A1D6),
      SourcePlatform.xiaohongshu => const Color(0xFFFF2442),
      SourcePlatform.other => context.colors.muted,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: context.radii.chipAll,
      ),
      child: Text(
        kind.label,
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

String recipeMetaLine({required int cookCount, required int durationMinutes}) {
  return '做过 $cookCount 次 · ${formatRecipeDuration(durationMinutes)}';
}

class RecipeMeta extends StatelessWidget {
  const RecipeMeta({
    super.key,
    required this.cookCount,
    required this.durationMinutes,
    this.fontSize = 13,
  });

  final int cookCount;
  final int durationMinutes;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Flexible(
          child: Text(
            recipeMetaLine(
              cookCount: cookCount,
              durationMinutes: durationMinutes,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: fontSize, color: context.colors.muted),
          ),
        ),
      ],
    );
  }
}

class DifficultyStars extends StatelessWidget {
  const DifficultyStars({
    super.key,
    required this.value,
    this.onChanged,
    this.size = 16,
    this.starCount = difficultyStarCount,
    this.caption = '难度',
  });

  final int value;
  final ValueChanged<int>? onChanged;
  final double size;
  final int starCount;
  final String caption;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final stars = value < 1 ? 0 : (value > starCount ? starCount : value);
    final icons = Row(
      mainAxisSize: onChanged == null ? MainAxisSize.min : MainAxisSize.max,
      children: [
        for (var star = 1; star <= starCount; star++)
          _Star(
            filled: star <= stars,
            size: onChanged == null ? size : 28,
            color: star <= stars ? colors.primary : colors.faint,
            onTap: onChanged == null ? null : () => onChanged!(star),
            label: '$star 星',
          ),
      ],
    );
    if (onChanged != null) return icons;
    return Semantics(
      label: '$caption $stars 星',
      child: ExcludeSemantics(child: icons),
    );
  }
}

class LabeledStars extends StatelessWidget {
  const LabeledStars({
    super.key,
    required this.caption,
    required this.value,
    required this.starCount,
    this.onChanged,
    this.starSize = 18,
  });

  final String caption;
  final int value;
  final int starCount;
  final ValueChanged<int>? onChanged;
  final double starSize;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Row(
        children: [
          SizedBox(
            width: 72,
            child: Text(
              caption,
              style: TextStyle(fontSize: 14, color: context.colors.muted),
            ),
          ),
          Expanded(
            child: DifficultyStars(
              value: value,
              starCount: starCount,
              caption: caption,
              size: starSize,
              onChanged: onChanged,
            ),
          ),
        ],
      ),
    );
  }
}

class _Star extends StatelessWidget {
  const _Star({
    required this.filled,
    required this.size,
    required this.color,
    required this.label,
    this.onTap,
  });

  final bool filled;
  final double size;
  final Color color;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final icon = Icon(
      filled ? Icons.star_rounded : Icons.star_outline_rounded,
      size: size,
      color: color,
    );
    if (onTap == null) return icon;
    return Expanded(
      child: Semantics(
        button: true,
        selected: filled,
        label: label,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: icon,
          ),
        ),
      ),
    );
  }
}

class FilterChipButton extends StatelessWidget {
  const FilterChipButton({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.strong = false,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  /// 选中时铺实心主色。列表的状态筛选用这一档。
  /// 其余选中态只用浅底，避免一屏里同时出现很多实心色块。
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final background = selected
        ? (strong ? colors.primary : colors.primarySoft)
        : (strong ? colors.fill : Colors.transparent);
    final foreground = selected
        ? (strong ? colors.onAction : colors.primary)
        : (strong ? colors.ink : colors.muted);
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Material(
        color: background,
        borderRadius: context.radii.chipAll,
        child: InkWell(
          onTap: onTap,
          borderRadius: context.radii.chipAll,
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: strong ? 12 : 10,
              vertical: strong ? 7 : 6,
            ),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: foreground,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 没有成品图时的封面：暖色块加大字，而不是一枚小图标。
class DishArtwork extends StatelessWidget {
  const DishArtwork({
    super.key,
    required this.name,
    this.storage,
    this.imagePath,
  });

  final String name;
  final ImageStorage? storage;
  final String? imagePath;

  @override
  Widget build(BuildContext context) {
    final path = imagePath;
    final store = storage;
    if (path != null && store != null) {
      return LocalImage(storage: store, relativePath: path);
    }
    final colors = context.colors;
    final title = name.trim().isEmpty ? '菜' : name.trim();
    final mark = title.substring(0, 1);
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.lerp(colors.primarySoft, colors.surface, 0.2)!,
            Color.lerp(
              colors.primary,
              colors.canvasBase,
              colors.isDark ? 0.42 : 0.76,
            )!,
          ],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Align(
            alignment: Alignment.bottomRight,
            child: Padding(
              padding: const EdgeInsets.only(right: 8, bottom: 4),
              child: Text(
                mark,
                style: TextStyle(
                  fontSize: 88,
                  height: 1,
                  fontWeight: FontWeight.w700,
                  color: colors.ink.withValues(
                    alpha: colors.isDark ? 0.14 : 0.07,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 次级操作：一行字，不铺满宽度，也不占实心色。
class QuietAction extends StatelessWidget {
  const QuietAction({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.color,
  });

  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final ink = color ?? context.colors.ink;
    return InkWell(
      onTap: onTap,
      borderRadius: context.radii.chipAll,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 16, color: ink),
              const SizedBox(width: 4),
            ],
            Text(
              label,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class EmptyHint extends StatelessWidget {
  const EmptyHint({super.key, required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
      child: Column(
        children: [
          Icon(FLucideIcons.utensils, size: 36, color: colors.inactive),
          const SizedBox(height: 12),
          Text(
            title,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: colors.ink,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: colors.muted),
          ),
        ],
      ),
    );
  }
}
