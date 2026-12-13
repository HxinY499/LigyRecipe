import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ligy_recipe/core/database/app_database.dart';
import 'package:ligy_recipe/core/media/image_storage.dart';
import 'package:ligy_recipe/features/recipe/application/recipe_repository.dart';
import 'package:ligy_recipe/features/recipe/domain/recipe_models.dart';

void main() {
  late Directory root;
  late AppDatabase database;
  late RecipeRepository repository;

  setUp(() {
    root = Directory.systemTemp.createTempSync('ligy_recipe_test');
    database = AppDatabase.forTesting(NativeDatabase.memory());
    repository = RecipeRepository(database, ImageStorage.atRoot(root.path));
  });

  tearDown(() async {
    await database.close();
    if (root.existsSync()) root.deleteSync(recursive: true);
  });

  test('saves a recipe and finds it by name or ingredient', () async {
    final id = await repository.saveRecipe(
      RecipeDraft(
        name: '番茄炒蛋',
        servings: 2,
        durationMinutes: 15,
        difficulty: RecipeDifficulty.easy.value,
        wantToCook: true,
        tagIds: const ['cuisine-home', 'trait-quick', 'diet-mixed'],
        ingredients: [
          IngredientDraft(name: '鸡蛋', amount: '3 个'),
          IngredientDraft(name: '番茄', amount: '2 个'),
        ],
        steps: [
          StepDraft(instruction: '鸡蛋炒散', timerMinutes: 2),
          StepDraft(instruction: '倒入番茄炖一下', timerMinutes: 5),
        ],
      ),
    );

    final summaries = await repository.loadSummaries();
    final egg = summaries.where(recipeMatchesEgg).toList();
    expect(egg, hasLength(1));
    expect(egg.single.id, id);
    expect(egg.single.wantToCook, isTrue);
    expect(egg.single.tags.map((tag) => tag.name), containsAll(['家常', '快手菜']));

    final byName = summaries
        .where((row) => recipeMatches(row, const RecipeFilter(query: '番茄炒蛋')))
        .toList();
    expect(byName, hasLength(1));

    final missed = summaries
        .where((row) => recipeMatches(row, const RecipeFilter(query: '排骨')))
        .toList();
    expect(missed, isEmpty);

    final wanted = summaries
        .where(
          (row) => recipeMatches(
            row,
            const RecipeFilter(status: RecipeStatusFilter.want),
          ),
        )
        .toList();
    expect(wanted, hasLength(1));

    final detail = await repository.loadRecipe(id);
    expect(detail!.ingredients.map((row) => row.amount), ['3 个', '2 个']);
    expect(detail.steps.map((row) => row.timerMinutes), [2, 5]);
  });

  test('cook log marks the dish as cooked and keeps the change note', () async {
    final id = await repository.saveRecipe(RecipeDraft(name: '青椒肉丝'));
    await repository.addCookLog(
      recipeId: id,
      cookedOn: DateTime(2026, 12, 13),
      tastiness: 4,
      changes: '肉丝多腌了五分钟',
      photoPaths: const [],
    );

    final detail = await repository.loadRecipe(id);
    expect(detail!.recipe.hasCooked, isTrue);
    expect(detail.logs.single.log.changes, '肉丝多腌了五分钟');
    expect(detail.logs.single.log.tastiness, 4);
    expect(detail.logs.single.log.cookedOn, '2026-12-13');

    final logs = await repository.loadCookLogs();
    expect(logs.single.recipeName, '青椒肉丝');
  });

  test('stores the shared url and the resolved page url', () async {
    final id = await repository.saveRecipe(RecipeDraft(name: '红烧肉'));
    await repository.addSource(
      recipeId: id,
      source: const SourceDraft(
        platform: 'bilibili',
        title: '红烧肉教程',
        shareUrl: 'https://b23.tv/AbCd12',
        pageUrl: 'https://www.bilibili.com/video/BV1xx411c7mD',
      ),
    );

    final detail = await repository.loadRecipe(id);
    final source = detail!.sources.single;
    expect(source.platform, 'bilibili');
    expect(source.shareUrl, 'https://b23.tv/AbCd12');
    expect(source.pageUrl, 'https://www.bilibili.com/video/BV1xx411c7mD');
  });

  test('deletes a recipe and its steps', () async {
    final id = await repository.saveRecipe(
      RecipeDraft(
        name: '临时菜',
        steps: [StepDraft(instruction: '先备菜')],
      ),
    );
    await repository.deleteRecipe(id);
    expect(await repository.loadRecipe(id), isNull);
    expect(await repository.loadSummaries(), isEmpty);
  });
}

bool recipeMatchesEgg(RecipeSummary row) =>
    recipeMatches(row, const RecipeFilter(query: '鸡蛋'));
