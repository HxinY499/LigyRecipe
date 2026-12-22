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
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory root;
  late AppDatabase database;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    root = Directory.systemTemp.createTempSync('ligy_recipe_keyboard');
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

  const screen = Size(360, 740);
  const keyboard = 320.0;

  Future<void> showKeyboard(WidgetTester tester) async {
    tester.view.viewInsets = FakeViewPadding(
      bottom: keyboard * tester.view.devicePixelRatio,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
  }

  double visibleBottom(WidgetTester tester) =>
      tester.view.physicalSize.height / tester.view.devicePixelRatio - keyboard;

  Finder fieldWithText(String text) => find.byWidgetPredicate(
    (widget) => widget is EditableText && widget.controller.text == text,
  );

  Future<void> reveal(WidgetTester tester, Finder finder) async {
    for (var i = 0; finder.evaluate().isEmpty && i < 16; i++) {
      await tester.drag(find.byType(ListView).last, const Offset(0, -280));
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(finder, findsOneWidget);
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
  }

  void expectAboveKeyboard(WidgetTester tester, Finder finder) {
    expect(finder, findsOneWidget);
    final rect = tester.getRect(finder);
    expect(
      rect.bottom,
      lessThanOrEqualTo(visibleBottom(tester) + 0.5),
      reason: '输入框底部 ${rect.bottom} 应位于键盘上方 ${visibleBottom(tester)}',
    );
    expect(rect.top, greaterThanOrEqualTo(0));
  }

  Future<void> disposeApp(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
  }

  testWidgets(
    'recipe editor keeps the focused last step field above the keyboard',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = screen;
      addTearDown(tester.view.reset);

      final repo = RecipeRepository(database, ImageStorage.atRoot(root.path));
      await repo.saveRecipe(
        RecipeDraft(
          name: '黄焖鸡',
          ingredients: [
            IngredientDraft(name: '鸡腿', amount: '4 个'),
            IngredientDraft(name: '土豆', amount: '2 个'),
          ],
          steps: [
            StepDraft(instruction: '鸡腿焯水', timerMinutes: 3),
            StepDraft(instruction: '转移到高压锅', timerMinutes: 20),
            StepDraft(instruction: '黄萝卜胡萝卜切成条，洋葱半个切成丝'),
            StepDraft(instruction: '收汁出锅'),
          ],
        ),
      );

      await openApp(tester);
      await tester.tap(find.text('黄焖鸡'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('编辑'));
      await tester.pumpAndSettle();
      expect(find.text('编辑菜品'), findsOneWidget);

      final lastStep = fieldWithText('收汁出锅');
      await reveal(tester, lastStep);
      await tester.tap(lastStep);
      await tester.pump();
      await showKeyboard(tester);
      expectAboveKeyboard(tester, lastStep);

      const continued = '收汁出锅\n再焖两分钟\n撒上葱花\n装盘即可';
      await tester.enterText(lastStep, continued);
      await tester.pumpAndSettle();
      expectAboveKeyboard(tester, fieldWithText(continued));

      await disposeApp(tester);
    },
  );

  testWidgets(
    'recipe editor can scroll a newly added step field above the keyboard',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = screen;
      addTearDown(tester.view.reset);

      final repo = RecipeRepository(database, ImageStorage.atRoot(root.path));
      await repo.saveRecipe(
        RecipeDraft(
          name: '青菜',
          steps: [StepDraft(instruction: '洗净')],
        ),
      );

      await openApp(tester);
      await tester.tap(find.text('青菜'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('编辑'));
      await tester.pumpAndSettle();

      await reveal(tester, find.text('添加步骤'));
      await tester.tap(find.text('添加步骤'));
      await tester.pumpAndSettle();
      final added = find.byWidgetPredicate(
        (widget) =>
            widget is EditableText &&
            widget.controller.text.isEmpty &&
            widget.maxLines != 1,
      );
      await reveal(tester, added.last);
      await tester.tap(added.last);
      await tester.pump();
      await showKeyboard(tester);
      expectAboveKeyboard(tester, added.last);

      await disposeApp(tester);
    },
  );

  testWidgets('cook log editor keeps the note field above the keyboard', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = screen;
    addTearDown(tester.view.reset);

    final repo = RecipeRepository(database, ImageStorage.atRoot(root.path));
    await repo.saveRecipe(RecipeDraft(name: '豆腐'));

    await openApp(tester);
    await tester.tap(find.text('豆腐'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('记一次'));
    await tester.pumpAndSettle();

    final note = find.byType(EditableText);
    await tester.tap(note);
    await tester.pump();
    await showKeyboard(tester);
    await tester.enterText(note, '少盐\n多炖十分钟\n出锅前再尝一次');
    await tester.pumpAndSettle();
    expectAboveKeyboard(tester, note);

    await disposeApp(tester);
  });
}
