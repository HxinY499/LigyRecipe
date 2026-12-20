import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/app_widgets.dart';
import '../../../shared/widgets/chef_cat.dart';
import '../../../shared/widgets/journal.dart';
import '../../../shared/widgets/local_image.dart';
import '../application/kitchen_timers.dart';
import '../domain/recipe_models.dart';
import '../domain/servings.dart';
import 'cook_log_editor_screen.dart';
import 'step_timer_dialog.dart';

class CookingScreen extends ConsumerStatefulWidget {
  const CookingScreen({super.key, required this.detail});
  final RecipeDetail detail;
  @override
  ConsumerState<CookingScreen> createState() => _CookingScreenState();
}

class _CookingScreenState extends ConsumerState<CookingScreen> {
  RecipeDetail get dish => widget.detail;
  late final _prep = dish.ingredients.isNotEmpty || dish.garnishes.isNotEmpty;
  int get _offset => _prep ? 1 : 0;
  int get _count => dish.steps.length + _offset;
  late int _servings = dish.recipe.servings;
  final _checked = <int>{};
  final _pages = PageController();
  int _page = 0;
  bool _awake = true;

  @override
  void initState() {
    super.initState();
    keepKitchenAwake(true);
  }

  @override
  void dispose() {
    _pages.dispose();
    keepKitchenAwake(false);
    super.dispose();
  }

  void _go(int page) => _pages.animateToPage(
    page,
    duration: const Duration(milliseconds: 260),
    curve: Curves.easeOutCubic,
  );

  void _finish() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => CookLogEditorScreen(recipeId: dish.recipe.id),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final last = _page == _count - 1;
    return AppTopBar(
      title: '做菜模式',
      actions: [
        if (_prep && _page > 0)
          AppHeaderAction(
            icon: Icons.checklist,
            tooltip: '查看备菜',
            onTap: () => _go(0),
          ),
        AppHeaderAction(
          icon: _awake ? Icons.light_mode : Icons.light_mode_outlined,
          tooltip: _awake ? '关闭屏幕常亮' : '开启屏幕常亮',
          onTap: () {
            setState(() => _awake = !_awake);
            keepKitchenAwake(_awake);
            showAppToast(context, message: _awake ? '屏幕已保持常亮' : '已恢复系统息屏设置');
          },
        ),
      ],
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 8,
                ),
                child: LinearProgressIndicator(
                  value: (_page + 1) / _count,
                  backgroundColor: colors.lineSoft,
                  color: colors.primary,
                  borderRadius: BorderRadius.circular(8),
                  minHeight: 5,
                ),
              ),
              Expanded(
                child: PageView.builder(
                  controller: _pages,
                  itemCount: _count,
                  onPageChanged: (index) => setState(() => _page = index),
                  itemBuilder: (context, index) =>
                      index < _offset ? _ingredients() : _step(index - _offset),
                ),
              ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 4, 18, 14),
                  child: Column(
                    children: [
                      const TimerStrip(),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          if (_page > 0) ...[
                            Expanded(
                              child: AppButton(
                                onPress: () => _go(_page - 1),
                                variant: AppButtonVariant.secondary,
                                child: Text(_prep && _page == 1 ? '备菜' : '上一步'),
                              ),
                            ),
                            const SizedBox(width: 10),
                          ],
                          Expanded(
                            flex: 2,
                            child: AppButton(
                              onPress: last ? _finish : () => _go(_page + 1),
                              child: Text(
                                last
                                    ? '做好了，记一次'
                                    : _page < _offset
                                    ? '备好了，开始做'
                                    : '下一步',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _heading(String title) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                dish.recipe.name,
                style: TextStyle(fontSize: 16, color: context.colors.muted),
              ),
              const SizedBox(height: 8),
              JournalHeading(title, size: 29),
            ],
          ),
        ),
        const ChefCat(pose: JellyPose.apron, size: 86),
      ],
    );
  }

  Widget _ingredients() {
    final colors = context.colors;
    final total = dish.ingredients.length + dish.garnishes.length;
    return ListView(
      key: const PageStorageKey('prep'),
      padding: const EdgeInsets.fromLTRB(20, 6, 20, 20),
      children: [
        _heading('准备食材'),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: Text(
                '已备 ${_checked.length} / $total',
                style: TextStyle(
                  color: colors.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            IconButton(
              tooltip: '减少人数',
              onPressed: _servings <= 1
                  ? null
                  : () => setState(() => _servings--),
              icon: const Icon(Icons.remove_circle_outline),
            ),
            Text(
              '$_servings 人份',
              style: TextStyle(fontSize: 18, color: colors.ink),
            ),
            IconButton(
              tooltip: '增加人数',
              onPressed: _servings >= 999
                  ? null
                  : () => setState(() => _servings++),
              icon: const Icon(Icons.add_circle_outline),
            ),
          ],
        ),
        if (_servings != dish.recipe.servings)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              '原方 ${dish.recipe.servings} 人份。仅换算明确用量，做法和其余用量保留原文。',
              style: TextStyle(color: colors.muted, fontSize: 13),
            ),
          ),
        const JournalDivider(),
        for (var i = 0; i < dish.ingredients.length; i++)
          _row(
            i,
            dish.ingredients[i].name,
            scaledAmount(
              dish.ingredients[i].amount,
              dish.recipe.servings,
              _servings,
            ),
          ),
        if (dish.garnishes.isNotEmpty) ...[
          const SizedBox(height: 18),
          const JournalHeading('小料', size: 20),
          for (var i = 0; i < dish.garnishes.length; i++)
            _row(dish.ingredients.length + i, dish.garnishes[i], ''),
        ],
      ],
    );
  }

  Widget _row(int index, String name, String amount) {
    final done = _checked.contains(index);
    final colors = context.colors;
    return Column(
      children: [
        CheckboxListTile(
          value: done,
          onChanged: (v) => setState(() {
            if (done) {
              _checked.remove(index);
            } else {
              _checked.add(index);
            }
          }),
          activeColor: colors.action,
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          title: Row(
            children: [
              Expanded(
                child: Text(
                  name,
                  style: TextStyle(
                    decoration: done ? TextDecoration.lineThrough : null,
                    fontSize: 20,
                    color: done ? colors.muted : colors.ink,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: Text(
                    amount,
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      color: done ? colors.muted : colors.primary,
                      fontSize: 18,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const JournalDivider(),
      ],
    );
  }

  Widget _step(int index) {
    final step = dish.steps[index];
    final minutes = step.timerMinutes;
    final colors = context.colors;
    return ListView(
      key: PageStorageKey(step.id),
      padding: const EdgeInsets.fromLTRB(20, 6, 20, 22),
      children: [
        _heading('第 ${index + 1} / ${dish.steps.length} 步'),
        const SizedBox(height: 18),
        if (step.imagePath != null) ...[
          JournalPhoto(
            large: true,
            child: AspectRatio(
              aspectRatio: 1.7,
              child: LocalImage(
                storage: ref.watch(imageStorageProvider),
                relativePath: step.imagePath!,
              ),
            ),
          ),
          const SizedBox(height: 22),
        ],
        Text(
          step.instruction,
          style: TextStyle(
            fontSize: 26,
            height: 1.65,
            color: colors.ink,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 26),
        AppButton(
          variant: AppButtonVariant.secondary,
          prefix: const Icon(Icons.timer_outlined),
          onPress: () => showStepTimer(
            context,
            minutes: minutes ?? 5,
            title: '${dish.recipe.name} · 第 ${index + 1} 步',
            stepId: step.id,
          ),
          child: Text(minutes == null ? '添加计时' : '计时 $minutes 分钟'),
        ),
      ],
    );
  }
}
