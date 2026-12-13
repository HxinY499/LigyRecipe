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
              return SliverList.separated(
                itemCount: rows.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, index) => _LogCard(item: rows[index]),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _LogCard extends StatelessWidget {
  const _LogCard({required this.item});

  final CookLogListItem item;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Material(
      color: colors.surface,
      shape: context.radii.cardShape(),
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
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${formatDay(item.cookedOn)} ${formatWeekday(item.cookedOn)}',
                style: TextStyle(fontSize: 12, color: colors.muted),
              ),
              const SizedBox(height: 4),
              Text(
                item.recipeName,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: colors.ink,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                tastinessLabel(item.tastiness),
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: colors.primary,
                ),
              ),
              if (item.changes.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  item.changes,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.4,
                    color: colors.ink,
                  ),
                ),
              ],
              if (item.photoCount > 0) ...[
                const SizedBox(height: 6),
                Text(
                  '${item.photoCount} 张照片',
                  style: TextStyle(fontSize: 12, color: colors.muted),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
