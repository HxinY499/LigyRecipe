import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:forui/forui.dart';

import '../../../core/media/image_storage.dart';
import '../../../core/source/source_link.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/journal.dart';
import '../../../shared/widgets/local_image.dart';
import '../domain/recipe_models.dart';

class SectionHeading extends StatelessWidget {
  const SectionHeading(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 28, bottom: 12),
      child: JournalHeading(text),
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

/// 详情页教程来源的实心平台图标：22×22，圆角 6。
class PlatformIcon extends StatelessWidget {
  const PlatformIcon({super.key, required this.platform});

  final String platform;

  static const size = 22.0;
  static const radius = 6.0;

  @override
  Widget build(BuildContext context) {
    final kind = SourcePlatform.fromKey(platform);
    final background = switch (kind) {
      SourcePlatform.xiaohongshu => const Color(0xFFFF2442),
      SourcePlatform.bilibili => const Color(0xFFFB7299),
      SourcePlatform.other => context.colors.muted,
    };
    final Widget glyph = switch (kind) {
      SourcePlatform.xiaohongshu => SvgPicture.asset(
        'assets/icons/xiaohongshu.svg',
        width: 17,
        height: 17,
        colorFilter: const ColorFilter.mode(Colors.white, BlendMode.srcIn),
      ),
      SourcePlatform.bilibili => SvgPicture.asset(
        'assets/icons/bilibili.svg',
        width: 13,
        height: 13,
        colorFilter: const ColorFilter.mode(Colors.white, BlendMode.srcIn),
      ),
      SourcePlatform.other => const Icon(
        FLucideIcons.link,
        size: 12,
        color: Colors.white,
      ),
    };
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(radius),
      ),
      child: glyph,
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
    this.alignTo,
  });

  final int value;
  final ValueChanged<int>? onChanged;
  final double size;
  final int starCount;
  final String caption;

  /// 编辑时和另一行星级共用的格数。
  /// 美味程度传 5，三颗星就落在简易程度前三颗的位置上。
  final int? alignTo;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final stars = value < 1 ? 0 : (value > starCount ? starCount : value);
    final columns = onChanged == null || alignTo == null || alignTo! < starCount
        ? starCount
        : alignTo!;
    final slotted = onChanged != null;
    final icons = Row(
      mainAxisSize: slotted ? MainAxisSize.max : MainAxisSize.min,
      children: [
        for (var star = 1; star <= columns; star++)
          if (star <= starCount)
            _Star(
              filled: star <= stars,
              size: onChanged == null ? size : 28,
              color: star <= stars ? colors.primary : colors.faint,
              onTap: onChanged == null ? null : () => onChanged!(star),
              expand: slotted,
              label: '$star 星',
            )
          else
            const Expanded(child: SizedBox.shrink()),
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
              alignTo: onChanged == null ? null : difficultyStarCount,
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
    this.expand = false,
  });

  final bool filled;
  final double size;
  final Color color;
  final String label;
  final VoidCallback? onTap;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final icon = Icon(
      filled ? Icons.star_rounded : Icons.star_outline_rounded,
      size: size,
      color: color,
    );
    if (!expand) {
      return Padding(padding: const EdgeInsets.only(right: 4), child: icon);
    }
    return Expanded(
      child: Semantics(
        button: onTap != null,
        selected: filled,
        label: label,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: icon,
            ),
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
        : colors.surface;
    final foreground = selected
        ? (strong ? colors.onAction : colors.primary)
        : (strong ? colors.ink : colors.muted);
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: background,
        shape: RoundedRectangleBorder(
          borderRadius: context.radii.chipAll,
          side: BorderSide(color: selected ? colors.primary : colors.line),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: context.radii.chipAll,
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: strong ? 12 : 10,
              vertical: 8,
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
    final mark = title.characters.first;
    return ColoredBox(
      color: colors.primarySoft,
      child: FractionallySizedBox(
        widthFactor: .62,
        heightFactor: .62,
        child: FittedBox(
          child: Text(
            mark,
            style: TextStyle(
              fontFamily: journalFont,
              color: colors.primary,
              height: 1,
            ),
          ),
        ),
      ),
    );
  }
}

/// Shared layout for a recipe and for one dated entry in the cooking log.
class JournalEntry extends StatelessWidget {
  const JournalEntry({
    super.key,
    required this.index,
    required this.name,
    required this.artwork,
    required this.metadata,
    required this.note,
    required this.onTap,
    this.onLongPress,
  });

  final int index;
  final String name;
  final Widget artwork;
  final Widget metadata;
  final String note;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Column(
      children: [
        InkWell(
          onTap: onTap,
          onLongPress: onLongPress,
          borderRadius: context.radii.blockAll,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final width = (constraints.maxWidth * .31).clamp(78.0, 122.0);
              return Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: 17,
                  horizontal: 5,
                ),
                child: Row(
                  children: [
                    SizedBox(
                      width: width,
                      child: JournalPhoto(
                        index: index,
                        child: AspectRatio(aspectRatio: 1, child: artwork),
                      ),
                    ),
                    SizedBox(width: width < 95 ? 14 : 19),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          DefaultTextStyle(
                            style: TextStyle(
                              color: colors.primary,
                              fontSize: 13,
                              height: 1.35,
                              fontWeight: FontWeight.w500,
                            ),
                            child: metadata,
                          ),
                          const SizedBox(height: 5),
                          Text(
                            name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: colors.ink,
                              fontFamily: journalFont,
                              fontSize: 23,
                              height: 1.2,
                            ),
                          ),
                          if (note.isNotEmpty) ...[
                            const SizedBox(height: 5),
                            Text(
                              note,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: colors.muted,
                                fontSize: 14,
                                height: 1.55,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        const JournalDivider(),
      ],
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
              fontSize: 22,
              fontFamily: journalFont,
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
