import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/database/app_database.dart';
import 'step_timer_dialog.dart';

import '../../../app/providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/app_widgets.dart';
import '../../../shared/widgets/chef_cat.dart';
import '../../../shared/widgets/journal.dart';
import '../domain/recipe_models.dart';
import 'recipe_detail_screen.dart';
import 'recipe_editor_screen.dart';
import 'recipe_widgets.dart';

class RecipeListScreen extends ConsumerStatefulWidget {
  const RecipeListScreen({super.key});

  @override
  ConsumerState<RecipeListScreen> createState() => _RecipeListScreenState();
}

class _RecipeListScreenState extends ConsumerState<RecipeListScreen> {
  late final _search = TextEditingController(
    text: ref.read(recipeFilterProvider).query,
  );
  late bool _searching = _search.text.isNotEmpty;
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    _search.dispose();
    super.dispose();
  }

  void _filter(RecipeFilter filter) {
    ref.read(recipeFilterProvider.notifier).state = filter;
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _closeSearch({bool resetCategory = false}) {
    _search.clear();
    _filter(
      resetCategory
          ? const RecipeFilter()
          : ref.read(recipeFilterProvider).copyWith(query: ''),
    );
    setState(() => _searching = false);
  }

  Future<void> _newRecipe() async {
    final id = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const RecipeEditorScreen()),
    );
    if (mounted && id != null) {
      _closeSearch(resetCategory: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final filter = ref.watch(recipeFilterProvider);
    final summaries = ref.watch(recipeSummariesProvider);
    final bottom = MediaQuery.paddingOf(context).bottom + 20;
    return SafeArea(
      bottom: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              children: [
                _header(context),
                Row(
                  children: [
                    Expanded(
                      child: _CategoryTabs(
                        items:
                            ref.watch(categoriesProvider).valueOrNull ??
                            const [],
                        selected: filter.category,
                        onSelect: (value) => _filter(
                          filter.copyWith(
                            category: value,
                            clearCategory:
                                value == null || filter.category == value,
                          ),
                        ),
                      ),
                    ),
                    IconButton(
                      icon: Icon(
                        filter.status == RecipeStatusFilter.favorite
                            ? Icons.favorite
                            : Icons.favorite_outline,
                        color: filter.status == RecipeStatusFilter.favorite
                            ? context.colors.primary
                            : context.colors.muted,
                        size: 21,
                      ),
                      tooltip: filter.status == RecipeStatusFilter.favorite
                          ? '取消仅看收藏'
                          : '只看收藏',
                      onPressed: () => _filter(
                        filter.copyWith(
                          status: RecipeStatusFilter.favorite,
                          clearStatus:
                              filter.status == RecipeStatusFilter.favorite,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: Icon(
                        Icons.sort_rounded,
                        color: context.colors.muted,
                      ),
                      tooltip: '菜谱排序',
                      onPressed: _chooseSort,
                    ),
                  ],
                ),
                const TimerStrip(),
                Expanded(
                  child: CustomScrollView(
                    controller: _scroll,
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    slivers: [
                      SliverPadding(
                        padding: EdgeInsets.only(top: 6, bottom: bottom),
                        sliver: summaries.when(
                          loading: () => const SliverFillRemaining(
                            hasScrollBody: false,
                            child: Center(child: CircularProgressIndicator()),
                          ),
                          error: (error, _) => SliverToBoxAdapter(
                            child: EmptyHint(
                              title: '菜谱没有载入',
                              subtitle: '$error',
                            ),
                          ),
                          data: (rows) => _results(rows, filter),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _chooseSort() async {
    final sort = ref.read(recipeSortProvider);
    final next = await showModalBottomSheet<RecipeSort>(
      context: context,
      backgroundColor: context.colors.surface,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const JournalHeading('菜谱排序', size: 23),
              const SizedBox(height: 10),
              for (final item in RecipeSort.values)
                ListTile(
                  title: Text(item.label),
                  selected: item == sort,
                  trailing: item == sort
                      ? const Icon(Icons.check_rounded)
                      : null,
                  onTap: () => Navigator.pop(ctx, item),
                ),
              Padding(
                padding: const EdgeInsets.all(14),
                child: Text(
                  '置顶的菜谱始终排在前面',
                  style: TextStyle(color: ctx.colors.muted),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || next == null) return;
    ref.read(recipeSortProvider.notifier).state = next;
    if (_scroll.hasClients) _scroll.jumpTo(0);
    try {
      await (await SharedPreferences.getInstance()).setString(
        'recipeSort',
        next.name,
      );
    } on Exception {
      if (mounted) showAppToast(context, message: '本次已排序，暂时无法保存排序偏好');
    }
  }

  Future<void> _quickActions(RecipeSummary dish) async {
    final repo = ref.read(recipeRepositoryProvider);
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: context.colors.surface,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(
                dish.favorite ? Icons.favorite : Icons.favorite_border,
              ),
              title: Text(dish.favorite ? '取消收藏' : '收藏'),
              onTap: () {
                repo.setStatus(dish.id, favorite: !dish.favorite);
                Navigator.pop(ctx);
              },
            ),
            ListTile(
              leading: Icon(
                dish.pinned ? Icons.push_pin : Icons.push_pin_outlined,
              ),
              title: Text(dish.pinned ? '取消置顶' : '置顶'),
              onTap: () {
                repo.setStatus(dish.id, pinned: !dish.pinned);
                Navigator.pop(ctx);
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _header(BuildContext context) {
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsets.only(top: 10, bottom: 6),
      child: Row(
        children: [
          if (_searching) ...[
            Expanded(
              child: AppTextField(
                controller: _search,
                autofocus: true,
                hint: '搜索菜名或食材',
                onChange: (query) => _filter(
                  ref.read(recipeFilterProvider).copyWith(query: query),
                ),
              ),
            ),
            AppHeaderAction(
              icon: FLucideIcons.x,
              tooltip: '关闭搜索',
              onTap: _closeSearch,
            ),
          ] else ...[
            const Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    children: [
                      ChefCat(),
                      SizedBox(width: 6),
                      JournalHeading('里格小厨', size: 32),
                    ],
                  ),
                ),
              ),
            ),
            AppHeaderAction(
              icon: FLucideIcons.search,
              tooltip: '搜索',
              onTap: () => setState(() => _searching = true),
            ),
          ],
          Tooltip(
            message: '新菜',
            child: InkResponse(
              onTap: _newRecipe,
              radius: 23,
              child: SizedBox.square(
                dimension: 46,
                child: Center(
                  child: CircleAvatar(
                    radius: 18,
                    backgroundColor: colors.action,
                    child: Icon(
                      FLucideIcons.plus,
                      size: 23,
                      color: colors.onAction,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _results(List<RecipeSummary> rows, RecipeFilter filter) {
    final sort = ref.watch(recipeSortProvider);
    final visible = sort.apply(
      rows.where((row) => recipeMatches(row, filter)).toList(),
    );
    if (visible.isEmpty) {
      return SliverFillRemaining(
        hasScrollBody: false,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (rows.isEmpty) ...[
                const ChefCat(size: 132, pose: JellyPose.sleep),
                const SizedBox(height: 24),
                const JournalHeading('还没有菜谱', size: 24),
                const SizedBox(height: 10),
                Text(
                  '从最拿手的一道菜，开始这本下厨手帐。',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: context.colors.muted, fontSize: 14),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: 184,
                  child: AppButton(
                    onPress: _newRecipe,
                    prefix: const Icon(FLucideIcons.plus),
                    child: const Text('记下第一道菜'),
                  ),
                ),
              ] else ...[
                EmptyHint(
                  title: filter.query.trim().isNotEmpty
                      ? '没有符合的菜'
                      : filter.status == RecipeStatusFilter.favorite
                      ? '没有符合的收藏'
                      : '这一类还没有菜',
                  subtitle: filter.status == RecipeStatusFilter.favorite
                      ? '长按菜谱，点爱心就能收藏。'
                      : '换个分类，或试试其他菜名和食材。',
                ),
                TextButton(
                  onPressed: () => _closeSearch(resetCategory: true),
                  child: const Text('查看全部菜谱'),
                ),
              ],
            ],
          ),
        ),
      );
    }
    final storage = ref.watch(imageStorageProvider);
    return SliverList.builder(
      itemCount: visible.length,
      itemBuilder: (context, index) {
        final dish = visible[index];
        final day = DateTime.tryParse(dish.lastCookedOn ?? '');
        final fallback = [
          if (dish.durationMinutes > 0)
            formatRecipeDuration(dish.durationMinutes),
          ...dish.labels,
          if (dish.labels.isEmpty) ...dish.ingredientNames.take(3),
        ].join(' · ');
        return JournalEntry(
          key: ValueKey(dish.id),
          index: index,
          name: dish.name,
          artwork: DishArtwork(
            name: dish.name,
            storage: storage,
            imagePath: dish.coverPath,
          ),
          metadata: Wrap(
            children: [
              if (dish.pinned)
                Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: Icon(
                    Icons.push_pin,
                    size: 15,
                    color: context.colors.primary,
                    semanticLabel: '已置顶',
                  ),
                ),
              if (dish.favorite)
                Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: Icon(
                    Icons.favorite,
                    size: 15,
                    color: context.colors.primary,
                    semanticLabel: '已收藏',
                  ),
                ),
              if (sort == RecipeSort.taste) Text('美味 ${dish.taste}/3 · '),
              if (sort == RecipeSort.duration)
                Text('${formatRecipeDuration(dish.durationMinutes)} · '),
              if (sort == RecipeSort.newest)
                Text('${_added(dish.createdAt)}添加 · '),
              if ((sort == RecipeSort.recent || sort == RecipeSort.count) &&
                  day != null)
                Text('${day.month}月${day.day}日 · '),
              Text(dish.cookCount == 0 ? '还没做过' : '做过 ${dish.cookCount} 次'),
            ],
          ),
          note: dish.lastChanges.isEmpty ? fallback : dish.lastChanges,
          onLongPress: () => _quickActions(dish),
          onTap: () {
            FocusScope.of(context).unfocus();
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => RecipeDetailScreen(recipeId: dish.id),
              ),
            );
          },
        );
      },
    );
  }
}

String _added(int timestamp) {
  final date = DateTime.fromMillisecondsSinceEpoch(timestamp);
  return '${date.month}月${date.day}日';
}

class _CategoryTabs extends StatelessWidget {
  final List<CategoryRow> items;
  const _CategoryTabs({
    required this.items,
    required this.selected,
    required this.onSelect,
  });

  final String? selected;
  final ValueChanged<String?> onSelect;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return LayoutBuilder(
      builder: (context, constraints) {
        final categories = [null, ...items];
        final width = (constraints.maxWidth / categories.length).clamp(
          MediaQuery.textScalerOf(context).scale(14) * 2 + 12,
          double.infinity,
        );
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final item in categories)
                Semantics(
                  button: true,
                  selected: selected == item?.id,
                  child: InkWell(
                    borderRadius: context.radii.blockAll,
                    onTap: () => onSelect(item?.id),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7),
                      constraints: BoxConstraints(
                        minWidth: width,
                        minHeight: 46,
                      ),
                      alignment: Alignment.center,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const SizedBox(height: 8),
                          Text(
                            item?.name ?? '全部',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: selected == item?.id
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: selected == item?.id
                                  ? colors.primary
                                  : colors.muted,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Transform.rotate(
                            angle: -.08,
                            child: Container(
                              width: 31,
                              height: 3,
                              decoration: BoxDecoration(
                                color: selected == item?.id
                                    ? colors.primary
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(3),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
