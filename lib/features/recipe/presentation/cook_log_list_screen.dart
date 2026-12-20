import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/utils/ledger_date.dart';
import '../../../shared/widgets/app_widgets.dart';
import '../../../shared/widgets/journal.dart';
import '../../../shared/widgets/chef_cat.dart';
import '../domain/recipe_models.dart';
import 'recipe_detail_screen.dart';
import 'recipe_widgets.dart';

class CookLogListScreen extends ConsumerWidget {
  const CookLogListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final logs = ref.watch(cookLogsProvider);
    final storage = ref.watch(imageStorageProvider);
    final bottom = MediaQuery.paddingOf(context).bottom + 24;
    return AppPageHeader(
      title: '下厨记录',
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
                  child: Column(
                    children: [
                      ChefCat(pose: JellyPose.sleep, size: 120),
                      EmptyHint(
                        title: '还没有做菜记录',
                        subtitle: '在菜品页点「记一次」，记下日期、照片和这次改了什么。',
                      ),
                    ],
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
                          bottom: 4,
                        ),
                        child: JournalHeading(
                          '${rows[index].cookedOn.year}年${rows[index].cookedOn.month}月',
                          size: 20,
                        ),
                      ),
                    JournalEntry(
                      index: index,
                      name: rows[index].recipeName,
                      artwork: DishArtwork(
                        name: rows[index].recipeName,
                        storage: storage,
                        imagePath: rows[index].coverPath,
                      ),
                      metadata: Text(
                        '${formatDay(rows[index].cookedOn)} ${formatWeekday(rows[index].cookedOn)} · ${tastinessLabel(rows[index].tastiness)}',
                      ),
                      note: rows[index].changes,
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => RecipeDetailScreen(
                            recipeId: rows[index].recipeId,
                          ),
                        ),
                      ),
                    ),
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
