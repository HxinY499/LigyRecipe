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
import 'package:ligy_recipe/features/recipe/application/recipe_repository.dart';
import 'package:ligy_recipe/features/recipe/domain/recipe_models.dart';
import 'package:ligy_recipe/features/recipe/presentation/recipe_detail_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory root;
  late AppDatabase database;

  setUp(() {
    root = Directory.systemTemp.createTempSync('ligy_recipe_widget');
    database = AppDatabase.forTesting(NativeDatabase.memory());
  });

  tearDown(() async {
    await database.close();
    if (root.existsSync()) root.deleteSync(recursive: true);
  });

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

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(database),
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

    expect(find.text('番茄炒蛋'), findsOneWidget);
    expect(find.text('做过 1 次'), findsOneWidget);
    await tester.ensureVisible(find.text('番茄炒蛋'));
    await tester.pump();
    await tester.tap(find.text('番茄炒蛋'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    Future<void> show(String text) async {
      final finder = find.text(text);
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
    expect(find.text('小红书'), findsOneWidget);
    await show('番茄多放了一个');
    expect(find.text('番茄多放了一个'), findsOneWidget);
    expect(find.text('特别好吃'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
  });
}
