import 'package:flutter/material.dart';
import 'package:forui/forui.dart';

import '../../../core/source/source_link.dart';
import '../../../core/theme/app_theme.dart';
import '../domain/recipe_models.dart';

class SectionHeading extends StatelessWidget {
  const SectionHeading(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 8),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w700,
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

class StatusText extends StatelessWidget {
  const StatusText({
    super.key,
    required this.wantToCook,
    required this.cookOften,
    required this.hasCooked,
  });

  final bool wantToCook;
  final bool cookOften;
  final bool hasCooked;

  @override
  Widget build(BuildContext context) {
    final parts = <String>[
      if (wantToCook) '想做',
      if (cookOften) '常做',
      if (hasCooked) '做过',
    ];
    return Text(
      parts.isEmpty ? '未标记' : parts.join(' · '),
      style: TextStyle(fontSize: 12, color: context.colors.primary),
    );
  }
}

String recipeMetaLine({
  required int servings,
  required int durationMinutes,
  required int difficulty,
}) {
  final level = RecipeDifficulty.fromValue(difficulty).label;
  return '$servings 人份 · ${formatRecipeDuration(durationMinutes)} · $level';
}

class FilterChipButton extends StatelessWidget {
  const FilterChipButton({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Material(
        color: selected ? colors.primary : colors.fill,
        borderRadius: context.radii.chipAll,
        child: InkWell(
          onTap: onTap,
          borderRadius: context.radii.chipAll,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: selected ? colors.onAction : colors.ink,
              ),
            ),
          ),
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
