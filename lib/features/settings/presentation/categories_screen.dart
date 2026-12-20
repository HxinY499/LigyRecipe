import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/database/app_database.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/app_widgets.dart';
import '../../../shared/widgets/journal.dart';

Future<String?> editCategory(
  BuildContext context,
  WidgetRef ref, [
  CategoryRow? row,
]) async {
  final repo = ref.read(recipeRepositoryProvider);
  var name = row?.name ?? '';
  String? error;
  var busy = false;
  return showDialog<String>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, update) {
        Future<void> submit() async {
          if (busy) return;
          update(() => busy = true);
          try {
            final id = await repo.saveCategory(name, id: row?.id);
            if (context.mounted) Navigator.pop(context, id);
          } catch (e) {
            if (context.mounted) {
              update(() {
                busy = false;
                error = e is FormatException ? e.message : '保存失败，请重试';
              });
            }
          }
        }

        return AlertDialog(
          backgroundColor: context.colors.surface,
          title: JournalHeading(row == null ? '新建分类' : '重命名分类', size: 22),
          content: TextFormField(
            initialValue: name,
            autofocus: true,
            maxLength: 16,
            decoration: InputDecoration(
              hintText: '例如 砂锅菜',
              errorText: error,
              errorMaxLines: 3,
            ),
            onChanged: (v) => name = v,
            onFieldSubmitted: (_) => submit(),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: busy ? null : submit,
              child: const Text('保存'),
            ),
          ],
        );
      },
    ),
  );
}

class CategoriesScreen extends ConsumerWidget {
  const CategoriesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.watch(recipeRepositoryProvider);
    final counts = <String, int>{};
    for (final dish
        in ref.watch(recipeSummariesProvider).valueOrNull ?? const []) {
      counts.update(dish.category, (n) => n + 1, ifAbsent: () => 1);
    }
    return AppTopBar(
      title: '分类管理',
      actions: [
        AppHeaderAction(
          icon: Icons.add,
          tooltip: '新建分类',
          onTap: () => editCategory(context, ref),
        ),
      ],
      body: ref
          .watch(categoriesProvider)
          .when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Center(child: Text('分类没有载入\n$e')),
            data: (list) => ReorderableListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 48),
              buildDefaultDragHandles: false,
              itemCount: list.length,
              header: Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Text(
                  '拖动左侧手柄调整首页顺序。「其他」用于接收移出的菜谱。',
                  style: TextStyle(color: context.colors.muted, height: 1.5),
                ),
              ),
              onReorderItem: (from, to) async {
                final ids = list.map((r) => r.id).toList();
                ids.insert(to, ids.removeAt(from));
                try {
                  await repo.reorderCategories(ids);
                } catch (_) {
                  if (context.mounted) {
                    showAppToast(context, message: '排序失败，请重试');
                  }
                }
              },
              itemBuilder: (context, i) {
                final row = list[i];
                final count = counts[row.id] ?? 0;
                return Column(
                  key: ValueKey(row.id),
                  children: [
                    Row(
                      children: [
                        ReorderableDragStartListener(
                          index: i,
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(6, 18, 14, 18),
                            child: Icon(
                              Icons.drag_indicator_rounded,
                              color: context.colors.muted,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            row.name,
                            style: TextStyle(
                              fontSize: 17,
                              color: context.colors.ink,
                            ),
                          ),
                        ),
                        Text(
                          '$count 道',
                          style: TextStyle(
                            fontSize: 13,
                            color: context.colors.muted,
                          ),
                        ),
                        if (row.id != 'other') ...[
                          IconButton(
                            tooltip: '重命名${row.name}',
                            onPressed: () => editCategory(context, ref, row),
                            icon: const Icon(Icons.edit_outlined, size: 19),
                          ),
                          IconButton(
                            tooltip: '删除${row.name}',
                            icon: const Icon(Icons.delete_outline, size: 20),
                            onPressed: () async {
                              if (!await showAppConfirmDialog(
                                    context,
                                    message:
                                        '删除「${row.name}」？\n其中的 $count 道菜将移到「其他」。',
                                    confirmLabel: '删除分类',
                                  ) ||
                                  !context.mounted) {
                                return;
                              }
                              await repo.deleteCategory(row.id);
                              if (!context.mounted) return;
                              final filter = ref.read(recipeFilterProvider);
                              if (filter.category == row.id) {
                                ref.read(recipeFilterProvider.notifier).state =
                                    filter.copyWith(clearCategory: true);
                              }
                            },
                          ),
                        ] else
                          const SizedBox(width: 12),
                      ],
                    ),
                    const JournalDivider(),
                  ],
                );
              },
              footer: Padding(
                padding: const EdgeInsets.only(top: 22),
                child: AppButton(
                  prefix: const Icon(Icons.add),
                  onPress: () => editCategory(context, ref),
                  child: const Text('新建分类'),
                ),
              ),
            ),
          ),
    );
  }
}
