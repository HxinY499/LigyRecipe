import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ligy_recipe/app/app.dart';
import 'package:ligy_recipe/app/providers.dart';
import 'package:ligy_recipe/core/appearance/appearance.dart';
import 'package:ligy_recipe/core/database/app_database.dart';
import 'package:ligy_recipe/core/media/image_storage.dart';
import 'package:ligy_recipe/features/recipe/application/recipe_repository.dart';
import 'package:ligy_recipe/features/recipe/application/kitchen_timers.dart';
import 'package:ligy_recipe/features/recipe/domain/recipe_models.dart';
import 'package:ligy_recipe/features/recipe/presentation/recipe_detail_screen.dart';
import 'package:ligy_recipe/features/recipe/presentation/recipe_widgets.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory root;
  late AppDatabase database;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    root = Directory.systemTemp.createTempSync('ligy_recipe_widget');
    database = AppDatabase.forTesting(NativeDatabase.memory());
  });

  tearDown(() async {
    await database.close();
    if (root.existsSync()) root.deleteSync(recursive: true);
  });

  Future<void> openApp(
    WidgetTester tester, {
    bool showCookingMode = false,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(database),
          kitchenTimersProvider.overrideWith(
            (ref) => KitchenTimers(clock: tester.binding.clock.now),
          ),
          imageStorageProvider.overrideWithValue(
            ImageStorage.atRoot(root.path),
          ),
          appearanceProvider.overrideWith(
            () => AppearanceController.seeded(AppearanceConfig.initial),
          ),
          showCookingModeProvider.overrideWith((ref) => showCookingMode),
        ],
        child: const LigyRecipeApp(),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
  }

  testWidgets(
    'journal supports categories, ingredient search and clearing filters on a small screen',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 640);
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      final repo = RecipeRepository(database, ImageStorage.atRoot(root.path));
      await repo.saveRecipe(
        RecipeDraft(
          name: '油焖笋',
          category: 'vegetable',
          ingredients: [IngredientDraft(name: '春笋', amount: '1 根')],
        ),
      );
      await repo.saveRecipe(RecipeDraft(name: '红烧肉', category: 'meat'));
      await openApp(tester);
      expect(find.text('里格小厨'), findsOneWidget);
      expect(find.text('油焖笋'), findsOneWidget);
      expect(find.text('红烧肉'), findsOneWidget);
      await tester.tap(find.text('荤菜'));
      await tester.pumpAndSettle();
      expect(find.text('油焖笋'), findsNothing);
      await tester.tap(find.byTooltip('搜索'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(EditableText), '春笋');
      await tester.pumpAndSettle();
      expect(find.text('没有符合的菜'), findsOneWidget);
      await tester.tap(find.text('全部'));
      await tester.pumpAndSettle();
      expect(find.text('油焖笋'), findsOneWidget);
      expect(find.text('红烧肉'), findsNothing);
      await tester.tap(find.byTooltip('关闭搜索'));
      await tester.pumpAndSettle();
      expect(find.text('红烧肉'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 1));
    },
  );

  testWidgets(
    'empty journal creates a recipe and records the first cooking note',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 740);
      addTearDown(tester.view.reset);
      await openApp(tester);
      await tester.tap(find.text('记下第一道菜'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(EditableText).first, '凉拌黄瓜');
      await tester.tap(find.byTooltip('保存'));
      await tester.pumpAndSettle();
      expect(find.text('凉拌黄瓜'), findsOneWidget);
      expect(find.text('还没做过'), findsNothing);
      await tester.tap(find.text('凉拌黄瓜'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('记一次'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(EditableText), '下次少放一勺醋');
      await tester.tap(find.byTooltip('保存'));
      await tester.pumpAndSettle();
      expect(find.text('下次少放一勺醋'), findsOneWidget);
      expect(find.text('做过 1 次 · 耗时未填'), findsOneWidget);
      await tester.tap(find.byTooltip('返回'));
      await tester.pumpAndSettle();
      expect(find.text('凉拌黄瓜'), findsOneWidget);
      expect(find.text('下次少放一勺醋'), findsNothing);
      expect(find.text('做过 1 次'), findsNothing);
      await tester.tap(find.text('记录'));
      await tester.pumpAndSettle();
      expect(find.text('下厨记录'), findsOneWidget);
      expect(find.text('下次少放一勺醋'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 1));
    },
  );

  testWidgets('list opens a recipe with ingredients, steps and a source', (
    tester,
  ) async {
    final repository = RecipeRepository(
      database,
      ImageStorage.atRoot(root.path),
    );
    final id = await repository.saveRecipe(
      RecipeDraft(
        name: '番茄炒蛋',
        servings: 2,
        durationMinutes: 15,
        difficulty: 1,
        wantToCook: true,
        labels: const ['家常'],
        ingredients: [
          IngredientDraft(name: '鸡蛋', amount: '3 个'),
          IngredientDraft(name: '番茄', amount: '2 个'),
        ],
        steps: [StepDraft(instruction: '先把鸡蛋炒散', timerMinutes: 2)],
      ),
    );
    await repository.addSource(
      recipeId: id,
      source: const SourceDraft(
        platform: 'xiaohongshu',
        title: '家常番茄炒蛋',
        shareUrl: 'http://xhslink.com/a/demo',
        pageUrl: 'https://www.xiaohongshu.com/explore/64ab12cd34ef5678901234ab',
      ),
    );
    await repository.addCookLog(
      recipeId: id,
      cookedOn: DateTime(2026, 12, 1),
      tastiness: 5,
      changes: '番茄多放了一个',
      photoPaths: const [],
    );

    await openApp(tester);

    expect(find.text('番茄炒蛋'), findsOneWidget);
    expect(find.text('家常'), findsOneWidget);
    expect(find.text('做过 1 次'), findsNothing);
    expect(find.text('番茄多放了一个'), findsNothing);
    await tester.ensureVisible(find.text('番茄炒蛋'));
    await tester.pump();
    await tester.tap(find.text('番茄炒蛋'));
    await tester.pump();
    await tester.pumpAndSettle();

    Future<void> show(String text) async {
      final finder = find.descendant(
        of: find.byType(RecipeDetailScreen),
        matching: find.text(text),
      );
      for (var i = 0; finder.evaluate().isEmpty && i < 8; i++) {
        await tester.drag(
          find.byType(RecipeDetailScreen),
          const Offset(0, -400),
        );
        await tester.pump(const Duration(milliseconds: 50));
      }
      await tester.ensureVisible(finder);
    }

    await show('做过 1 次 · 15 分钟');
    expect(find.text('做过 1 次 · 15 分钟'), findsOneWidget);
    expect(find.text('2 人份'), findsNothing);
    expect(find.text('开始做菜'), findsNothing);
    expect(find.text('想做'), findsNothing);
    expect(find.text('常做'), findsNothing);
    expect(find.text('做过'), findsNothing);
    await show('食材');
    expect(find.text('食材'), findsOneWidget);
    expect(find.text('鸡蛋'), findsOneWidget);
    expect(find.text('3 个'), findsOneWidget);
    await show('先把鸡蛋炒散');
    expect(find.text('先把鸡蛋炒散'), findsOneWidget);
    await show('计时 2 分钟');
    expect(find.text('计时 2 分钟'), findsOneWidget);
    await show('家常番茄炒蛋');
    expect(find.text('家常番茄炒蛋'), findsOneWidget);
    expect(find.byType(PlatformIcon), findsOneWidget);
    expect(find.text('小红书'), findsNothing);
    expect(
      find.text('https://www.xiaohongshu.com/explore/64ab12cd34ef5678901234ab'),
      findsNothing,
    );
    await show('番茄多放了一个');
    expect(
      find.descendant(
        of: find.byType(RecipeDetailScreen),
        matching: find.text('番茄多放了一个'),
      ),
      findsOneWidget,
    );
    expect(find.text('特别好吃'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
  });

  testWidgets(
    'preparation, steps and timer survive swiping and finish in the log editor',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 640);
      addTearDown(tester.view.reset);
      final repo = RecipeRepository(database, ImageStorage.atRoot(root.path));
      await repo.saveRecipe(
        RecipeDraft(
          name: '炖肉',
          ingredients: [IngredientDraft(name: '五花肉', amount: '500 克')],
          steps: [
            StepDraft(instruction: '焯水', timerMinutes: 1),
            StepDraft(instruction: '焖煮'),
          ],
        ),
      );
      await openApp(tester, showCookingMode: true);
      Future<void> tap(String text) async {
        await tester.tap(find.text(text).last);
        await tester.pumpAndSettle();
      }

      await tap('炖肉');
      await tap('开始做菜');
      await tester.tap(find.byTooltip('增加人数'));
      await tester.pumpAndSettle();
      expect(find.text('750 克'), findsOneWidget);
      await tap('五花肉');
      expect(find.text('已备 1 / 1'), findsOneWidget);
      await tap('备好了，开始做');
      await tap('计时 1 分钟');
      await tap('开始计时 1 分钟');
      await tap('收起');
      await tester.drag(find.text('焯水').last, const Offset(-295, 0));
      await tester.pumpAndSettle();
      expect(find.text('添加计时'), findsOneWidget);
      await tester.pump(const Duration(seconds: 61));
      await tester.pump();
      expect(find.textContaining('时间到 ·'), findsOneWidget);
      await tester.tap(find.byTooltip('知道了'));
      await tester.pumpAndSettle();
      await tap('上一步');
      await tap('备菜');
      expect(find.text('已备 1 / 1'), findsOneWidget);
      await tap('备好了，开始做');
      await tap('下一步');
      await tap('做好了，记一次');
      expect(find.text('保存记录'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 1));
    },
  );

  testWidgets('favorites, pinning and ordering from the journal', (
    tester,
  ) async {
    final repo = RecipeRepository(database, ImageStorage.atRoot(root.path));
    final id = await repo.saveRecipe(
      RecipeDraft(name: '白菜', durationMinutes: 30),
    );
    await repo.saveRecipe(RecipeDraft(name: '豆腐', durationMinutes: 10));
    await openApp(tester);
    await tester.tap(find.byTooltip('菜谱排序'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('耗时最短'));
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.text('豆腐')).dy,
      lessThan(tester.getTopLeft(find.text('白菜')).dy),
    );
    await tester.longPress(find.text('白菜'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('置顶'));
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.text('白菜')).dy,
      lessThan(tester.getTopLeft(find.text('豆腐')).dy),
    );
    await tester.tap(find.text('白菜'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('收藏'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('返回'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('只看收藏'));
    await tester.pumpAndSettle();
    expect(find.text('豆腐'), findsNothing);
    expect(find.text('白菜'), findsOneWidget);
    expect((await repo.loadRecipe(id))!.recipe.favorite, isTrue);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
  });
}
