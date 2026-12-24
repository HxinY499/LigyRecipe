import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ligy_recipe/app/app.dart';
import 'package:ligy_recipe/app/providers.dart';
import 'package:ligy_recipe/core/appearance/appearance.dart';
import 'package:ligy_recipe/core/database/app_database.dart';
import 'package:ligy_recipe/core/media/image_storage.dart';
import 'package:ligy_recipe/features/recipe/application/kitchen_timers.dart';
import 'package:ligy_recipe/features/recipe/application/recipe_repository.dart';
import 'package:ligy_recipe/features/recipe/domain/recipe_models.dart';
import 'package:ligy_recipe/features/recipe/presentation/recipe_widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory root;
  late AppDatabase database;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    root = Directory.systemTemp.createTempSync('ligy_recipe_ui');
    database = AppDatabase.forTesting(NativeDatabase.memory());
  });

  tearDown(() async {
    await database.close();
    if (root.existsSync()) root.deleteSync(recursive: true);
  });

  Future<void> openApp(WidgetTester tester) async {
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
        ],
        child: const LigyRecipeApp(),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
  }

  Future<void> disposeApp(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
  }

  Future<void> showOnDetail(WidgetTester tester, String text) async {
    final finder = find.text(text);
    for (var i = 0; finder.evaluate().isEmpty && i < 8; i++) {
      await tester.drag(find.text('菜品'), const Offset(0, -400));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
  }

  testWidgets('new recipe defaults to the meat category', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 740);
    addTearDown(tester.view.reset);
    await openApp(tester);
    await tester.tap(find.text('记下第一道菜'));
    await tester.pumpAndSettle();
    final meat = tester.widget<FilterChipButton>(
      find.widgetWithText(FilterChipButton, '荤菜'),
    );
    expect(meat.selected, isTrue);
    await disposeApp(tester);
  });

  testWidgets(
    'detail page hides servings, empty sources and cooking by default',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 740);
      addTearDown(tester.view.reset);
      final repo = RecipeRepository(database, ImageStorage.atRoot(root.path));
      await repo.saveRecipe(
        RecipeDraft(
          name: '炒青菜',
          servings: 3,
          ingredients: [IngredientDraft(name: '青菜', amount: '1 把')],
          steps: [StepDraft(instruction: '热锅快炒')],
        ),
      );
      await openApp(tester);
      await tester.tap(find.text('炒青菜'));
      await tester.pumpAndSettle();

      expect(find.text('3 人份'), findsNothing);
      expect(find.text('开始做菜'), findsNothing);
      expect(find.text('教程来源'), findsNothing);
      expect(find.text('还没有外部链接'), findsNothing);

      final heart = tester.widget<Icon>(
        find.descendant(of: find.byTooltip('收藏'), matching: find.byType(Icon)),
      );
      expect(heart.icon, Icons.favorite_outline);
      expect(heart.color, const Color(0xFFE53935));

      await tester.tap(find.byTooltip('收藏'));
      await tester.pumpAndSettle();
      final filled = tester.widget<Icon>(
        find.descendant(
          of: find.byTooltip('取消收藏'),
          matching: find.byType(Icon),
        ),
      );
      expect(filled.icon, Icons.favorite);
      expect(filled.color, const Color(0xFFE53935));
      await disposeApp(tester);
    },
  );

  testWidgets('detail page shows sources when the recipe has them', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 740);
    addTearDown(tester.view.reset);
    final repo = RecipeRepository(database, ImageStorage.atRoot(root.path));
    final id = await repo.saveRecipe(RecipeDraft(name: '红烧肉'));
    await repo.addSource(
      recipeId: id,
      source: const SourceDraft(
        platform: 'bilibili',
        title: '红烧肉教程',
        shareUrl: 'https://b23.tv/demo',
        pageUrl: 'https://www.bilibili.com/video/BV1xx411c7mD',
      ),
    );
    await openApp(tester);
    await tester.tap(find.text('红烧肉'));
    await tester.pumpAndSettle();
    await showOnDetail(tester, '教程来源');
    expect(find.text('教程来源'), findsOneWidget);
    expect(find.text('红烧肉教程'), findsOneWidget);
    expect(find.text('添加来源'), findsNothing);
    expect(find.textContaining('https://'), findsNothing);
    expect(find.byTooltip('删除来源'), findsNothing);
    expect(find.byType(PlatformIcon), findsOneWidget);
    await disposeApp(tester);
  });

  testWidgets(
    'editor shows source inputs and timer label without optional hint',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 740);
      addTearDown(tester.view.reset);
      final repo = RecipeRepository(database, ImageStorage.atRoot(root.path));
      await repo.saveRecipe(
        RecipeDraft(
          name: '蒸鱼',
          steps: [StepDraft(instruction: '上锅蒸')],
        ),
      );
      await openApp(tester);
      await tester.tap(find.text('蒸鱼'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('编辑'));
      await tester.pumpAndSettle();

      for (var i = 0; find.text('教程来源').evaluate().isEmpty && i < 12; i++) {
        await tester.drag(find.byType(ListView).last, const Offset(0, -280));
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(find.text('教程来源'), findsOneWidget);
      expect(find.text('添加来源'), findsOneWidget);
      expect(find.text('计时'), findsWidgets);
      expect(find.text('计时（可不填）'), findsNothing);
      await disposeApp(tester);
    },
  );

  testWidgets('settings toggle reveals the start cooking button', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 740);
    addTearDown(tester.view.reset);
    final repo = RecipeRepository(database, ImageStorage.atRoot(root.path));
    await repo.saveRecipe(
      RecipeDraft(
        name: '炖排骨',
        steps: [StepDraft(instruction: '焯水')],
      ),
    );
    await openApp(tester);
    await tester.tap(find.text('设置'));
    await tester.pumpAndSettle();
    expect(find.text('开始做菜'), findsOneWidget);
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(
      (await SharedPreferences.getInstance()).getBool(showCookingModePrefsKey),
      isTrue,
    );

    await tester.tap(find.text('菜谱'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('炖排骨'));
    await tester.pumpAndSettle();
    expect(find.text('开始做菜'), findsOneWidget);
    await disposeApp(tester);
  });

  testWidgets('journal cards show labels and hide cook log notes', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 740);
    addTearDown(tester.view.reset);
    final repo = RecipeRepository(database, ImageStorage.atRoot(root.path));
    final id = await repo.saveRecipe(
      RecipeDraft(name: '腌萝卜', labels: const ['腌制', '小菜']),
    );
    await repo.addCookLog(
      recipeId: id,
      cookedOn: DateTime(2026, 12, 1),
      tastiness: 4,
      changes: '这次少放了盐',
      photoPaths: const [],
    );
    await openApp(tester);
    expect(find.text('腌萝卜'), findsOneWidget);
    expect(find.text('腌制 · 小菜'), findsOneWidget);
    expect(find.text('这次少放了盐'), findsNothing);
    expect(find.text('做过 1 次'), findsNothing);
    expect(find.text('还没做过'), findsNothing);
    await disposeApp(tester);
  });
}
