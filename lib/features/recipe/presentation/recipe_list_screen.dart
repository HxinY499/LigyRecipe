import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/database/app_database.dart';
import '../../../core/database/default_tags.dart';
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
    final summaries = ref.watch(recipeSummariesProvider);
    final tags = ref.watch(tagsProvider);
    final filter = ref.watch(recipeFilterProvider);
    final bottom = MediaQuery.paddingOf(context).bottom + 128;
    return AppPageHeader(
      title: '菜谱',
      slivers: [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(16, 4, 16, bottom),
          sliver: SliverList.list(
            children: [
              summaries.maybeWhen(
                data: (rows) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Text(
                      '${rows.length} 道',
                      style: TextStyle(
                        fontSize: 14,
                        color: context.colors.muted,
                      ),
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
                  ref.read(recipeFilterProvider.notifier).state = current
                      .copyWith(query: value);
                },
              ),
              const SizedBox(height: 16),
              tags.maybeWhen(
                data: (rows) => _TagFilters(tags: rows, filter: filter),
                orElse: () => const SizedBox.shrink(),
              ),
              const SizedBox(height: 20),
              ...summaries.when(
                data: (rows) {
                  final visible = rows
                      .where((row) => recipeMatches(row, filter))
                      .toList();
                  if (visible.isEmpty) {
                    return [
                      EmptyHint(
                        title: rows.isEmpty ? '还没有菜谱' : '没有符合的菜',
                        subtitle: rows.isEmpty
                            ? '点下方「新菜」记下第一道。'
                            : '换个菜名、食材或标签再试试。',
                      ),
                    ];
                  }
                  return [
                    for (final row in visible) ...[
                      _RecipeCard(summary: row),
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
                error: (error, _) => [
                  EmptyHint(title: '菜谱没有载入', subtitle: '$error'),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _TagFilters extends ConsumerWidget {
  const _TagFilters({required this.tags, required this.filter});

  final List<TagRow> tags;
  final RecipeFilter filter;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final group in tagGroupOrder) ...[
            for (final tag in tags.where((row) => row.groupKey == group))
              FilterChipButton(
                label: tag.name,
                selected: filter.tagId == tag.id,
                onTap: () {
                  final clear = filter.tagId == tag.id;
                  ref.read(recipeFilterProvider.notifier).state = filter
                      .copyWith(tagId: tag.id, clearTag: clear);
                },
              ),
          ],
        ],
      ),
    );
  }
}

class _RecipeCard extends ConsumerWidget {
  const _RecipeCard({required this.summary});

  final RecipeSummary summary;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final storage = ref.watch(imageStorageProvider);
    final cover = summary.coverPath;
    return Material(
      color: colors.surface,
      shape: context.radii.cardShape(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => RecipeDetailScreen(recipeId: summary.id),
            ),
          );
        },
        child: Padding(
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
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        height: 1.2,
                        color: colors.ink,
                      ),
                    ),
                    const SizedBox(height: 8),
                    DifficultyStars(value: summary.difficulty, size: 18),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
