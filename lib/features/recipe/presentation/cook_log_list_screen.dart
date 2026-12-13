import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/ledger_date.dart';
import '../../../shared/widgets/app_widgets.dart';
import '../domain/recipe_models.dart';
import 'recipe_detail_screen.dart';
import 'recipe_widgets.dart';

class CookLogListScreen extends ConsumerWidget {
  const CookLogListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final logs = ref.watch(cookLogsProvider);
    final bottom = MediaQuery.paddingOf(context).bottom + 24;
    return AppPageHeader(
      title: '记录',
      slivers: [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(16, 4, 16, bottom),
          sliver: logs.when(
            loading: () => const SliverFillRemaining(
              hasScrollBody: false,
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (error, _) => SliverToBoxAdapter(
              child: EmptyHint(title: '记录没有载入', subtitle: '$error'),
            ),
            data: (rows) {
              if (rows.isEmpty) {
                return const SliverToBoxAdapter(
                  child: EmptyHint(
                    title: '还没有做菜记录',
                    subtitle: '在菜品页点「记一次」，记下日期、照片和这次改了什么。',
                  ),
                );
              }
              return SliverList.list(
                children: [
                  for (var index = 0; index < rows.length; index++) ...[
                    if (index == 0 ||
                        rows[index].cookedOn.year !=
                            rows[index - 1].cookedOn.year ||
                        rows[index].cookedOn.month !=
                            rows[index - 1].cookedOn.month)
                      Padding(
                        padding: EdgeInsets.only(
                          top: index == 0 ? 4 : 20,
                          bottom: 12,
                        ),
                        child: Text(
                          '${rows[index].cookedOn.year}年${rows[index].cookedOn.month}月',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: context.colors.muted,
                          ),
                        ),
                      ),
                    _LogCard(item: rows[index]),
                    const SizedBox(height: 12),
                  ],
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

class _LogCard extends ConsumerWidget {
  const _LogCard({required this.item});

  final CookLogListItem item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final storage = ref.watch(imageStorageProvider);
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
              builder: (_) => RecipeDetailScreen(recipeId: item.recipeId),
            ),
          );
        },
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: context.radii.blockAll,
                child: SizedBox(
                  width: 88,
                  height: 88,
                  child: DishArtwork(
                    name: item.recipeName,
                    storage: storage,
                    imagePath: item.coverPath,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${formatDay(item.cookedOn)} ${formatWeekday(item.cookedOn)}',
                      style: TextStyle(fontSize: 13, color: colors.muted),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      item.recipeName,
                      style: TextStyle(
                        fontFamily: dishNameFont,
                        fontSize: 22,
                        height: 1.25,
                        color: colors.ink,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      tastinessLabel(item.tastiness),
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: colors.ink,
                      ),
                    ),
                    if (item.changes.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        item.changes,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15,
                          height: 1.45,
                          color: colors.muted,
                        ),
                      ),
                    ],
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
