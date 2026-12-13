import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';

import '../../../app/providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/app_widgets.dart';
import '../domain/recipe_models.dart';
import 'recipe_detail_screen.dart';
import 'recipe_widgets.dart';

class RecipeListScreen extends ConsumerStatefulWidget {
  const RecipeListScreen({super.key});

  @override
  ConsumerState<RecipeListScreen> createState() => _RecipeListScreenState();
}

class _RecipeListScreenState extends ConsumerState<RecipeListScreen> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final filter = ref.watch(recipeFilterProvider);
    final bottom = MediaQuery.paddingOf(context).bottom + 128;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _CategoryRail(
          selected: filter.category,
          onSelect: (value) {
            final clear = filter.category == value;
            ref.read(recipeFilterProvider.notifier).state = filter.copyWith(
              category: value,
              clearCategory: clear,
            );
          },
        ),
        Expanded(
          child: AppPageHeader(
            title: '菜谱',
            slivers: [
              SliverPadding(
                padding: EdgeInsets.fromLTRB(12, 4, 16, bottom),
                sliver: SliverList.list(children: _listChildren(context)),
              ),
            ],
          ),
        ),
      ],
    );
  }

  List<Widget> _listChildren(BuildContext context) {
    final summaries = ref.watch(recipeSummariesProvider);
    final filter = ref.watch(recipeFilterProvider);
    return [
      summaries.maybeWhen(
        data: (rows) {
          final count = rows.where((row) => recipeMatches(row, filter)).length;
          return Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Text(
              '$count 道',
              style: TextStyle(fontSize: 14, color: context.colors.muted),
            ),
          );
        },
        orElse: () => const SizedBox(height: 4),
      ),
      AppTextField(
        controller: _search,
        hint: '搜索菜名或食材',
        onChange: (value) {
          final current = ref.read(recipeFilterProvider);
          ref.read(recipeFilterProvider.notifier).state = current.copyWith(
            query: value,
          );
        },
      ),
      const SizedBox(height: 20),
      ...summaries.when(
        data: (rows) {
          final visible = rows
              .where((row) => recipeMatches(row, filter))
              .toList();
          if (visible.isEmpty) {
            final searching = filter.query.trim().isNotEmpty;
            return [
              EmptyHint(
                title: rows.isEmpty
                    ? '还没有菜谱'
                    : filter.category != null && !searching
                    ? '这一类还没有菜'
                    : '没有符合的菜',
                subtitle: rows.isEmpty
                    ? '点下方「新菜」记下第一道。'
                    : filter.category != null && !searching
                    ? '换一个分类，或在编辑页改这道菜的分类。'
                    : '换个菜名或食材再试试。',
              ),
            ];
          }
          final ranks = cookCrownRanks(rows);
          return [
            for (final row in visible) ...[
              _RecipeCard(summary: row, rank: ranks[row.id]),
              const SizedBox(height: 16),
            ],
          ];
        },
        loading: () => const [
          Padding(
            padding: EdgeInsets.only(top: 48),
            child: Center(child: CircularProgressIndicator()),
          ),
        ],
        error: (error, _) => [EmptyHint(title: '菜谱没有载入', subtitle: '$error')],
      ),
    ];
  }
}

class _CategoryRail extends StatelessWidget {
  const _CategoryRail({required this.selected, required this.onSelect});

  final String? selected;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final top = MediaQuery.paddingOf(context).top + 28;
    final rail = Color.lerp(
      colors.canvasBase,
      colors.ink,
      colors.isDark ? 0.12 : 0.045,
    )!;
    return ColoredBox(
      color: rail,
      child: SizedBox(
        width: 74,
        child: ListView(
          padding: EdgeInsets.only(top: top, bottom: 24),
          children: [
            for (final category in RecipeCategory.values)
              _CategoryItem(
                label: category.label,
                icon: _categoryIcon(category),
                selected: selected == category.value,
                onTap: () => onSelect(category.value),
              ),
          ],
        ),
      ),
    );
  }
}

IconData _categoryIcon(RecipeCategory category) {
  return switch (category) {
    RecipeCategory.meat => FLucideIcons.drumstick,
    RecipeCategory.vegetable => FLucideIcons.leafyGreen,
    RecipeCategory.noodle => FLucideIcons.wheat,
    RecipeCategory.dessert => FLucideIcons.cake,
    RecipeCategory.other => FLucideIcons.ellipsis,
  };
}

class _CategoryItem extends StatelessWidget {
  const _CategoryItem({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final tone = selected ? logoRose : logoRoseSoft;
    return Material(
      color: selected ? colors.canvasBase : Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            children: [
              Icon(icon, size: selected ? 22 : 20, color: tone),
              const SizedBox(height: 4),
              Text(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11,
                  height: 1.1,
                  fontWeight: FontWeight.w700,
                  color: Colors.black,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RecipeCard extends ConsumerWidget {
  const _RecipeCard({required this.summary, this.rank});

  final RecipeSummary summary;
  final int? rank;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final storage = ref.watch(imageStorageProvider);
    final cover = summary.coverPath;
    return Material(
      color: Colors.transparent,
      shape: context.radii.cardShape(
        side: const BorderSide(color: dishCardBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => RecipeDetailScreen(recipeId: summary.id),
            ),
          );
        },
        child: Stack(
          children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: context.radii.blockAll,
                    child: SizedBox(
                      width: 84,
                      height: 84,
                      child: DishArtwork(
                        name: summary.name,
                        storage: storage,
                        imagePath: cover,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          summary.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: dishNameFont,
                            fontSize: 22,
                            height: 1.25,
                            color: colors.ink,
                          ),
                        ),
                        const SizedBox(height: 8),
                        DifficultyStars(
                          value: summary.difficulty,
                          size: 16,
                          caption: '简易程度',
                        ),
                        if (summary.labels.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text(
                            summary.labels.join(' · '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 13, color: colors.muted),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (rank != null)
              Positioned(left: 4, top: 4, child: CookCrown(rank: rank!)),
          ],
        ),
      ),
    );
  }
}
