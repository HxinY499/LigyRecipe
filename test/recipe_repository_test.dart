import 'dart:io';

import 'package:drift/drift.dart' hide isNull;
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
        difficulty: 1,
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

  test(
    'journal uses the latest cooking date and each log’s own first photo',
    () async {
      final id = await repository.saveRecipe(
        RecipeDraft(name: '鱼香茄子', coverPath: 'cover.jpg'),
      );
      final latest = await repository.addCookLog(
        recipeId: id,
        cookedOn: DateTime(2026, 12, 10),
        tastiness: 5,
        changes: '少放糖',
        photoPaths: const ['first.jpg', 'second.jpg'],
      );
      await repository.addCookLog(
        recipeId: id,
        cookedOn: DateTime(2026, 12, 2),
        tastiness: 3,
        changes: '有点甜',
        photoPaths: const [],
      );
      final summary = (await repository.loadSummaries()).single;
      expect(summary.cookCount, 2);
      expect(summary.lastCookedOn, '2026-12-10');
      expect(summary.lastChanges, '少放糖');
      final logs = await repository.loadCookLogs();
      expect(logs.first.coverPath, 'first.jpg');
      expect(logs.last.coverPath, 'cover.jpg');
      await repository.deleteCookLog(latest);
      expect((await repository.loadSummaries()).single.lastChanges, '有点甜');
    },
  );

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

  test('saves the four common garnishes and keeps ingredients', () async {
    final id = await repository.saveRecipe(
      RecipeDraft(
        name: '番茄炒蛋',
        servings: 2,
        ingredients: [IngredientDraft(name: '鸡蛋', amount: '3 个')],
        garnishes: const ['大葱', '蒜泥', '葱花', '小米辣', '蒜泥'],
      ),
    );
    final detail = await repository.loadRecipe(id);
    expect(detail!.garnishes, ['蒜泥', '葱花', '小米辣', '大葱']);
    expect(detail.ingredients.single.name, '鸡蛋');
    expect(detail.recipe.servings, 2);
  });

  test(
    'saves a step without a timer and keeps category, taste and labels',
    () async {
      final id = await repository.saveRecipe(
        RecipeDraft(
          name: '凉面',
          category: RecipeCategory.noodle.value,
          taste: 3,
          labels: const ['高压锅', '腌制', '自制'],
          steps: [StepDraft(instruction: '拌匀')],
        ),
      );
      final detail = await repository.loadRecipe(id);
      expect(detail!.steps.single.timerMinutes, isNull);
      expect(detail.recipe.category, 'noodle');
      expect(detail.recipe.taste, 3);
      expect(detail.labels, ['腌制', '高压锅', '自制']);
      expect(detail.recipe.servings, 2);
    },
  );

  test(
    'lists dishes by cook count, then latest cook date, then name',
    () async {
      Future<String> dish(String name) {
        return repository.saveRecipe(RecipeDraft(name: name));
      }

      Future<void> cook(String id, String day) {
        return repository.addCookLog(
          recipeId: id,
          cookedOn: DateTime.parse(day),
          tastiness: 3,
          changes: '',
          photoPaths: const [],
        );
      }

      final first = await dish('红烧肉');
      final second = await dish('青椒肉丝榜');
      final third = await dish('番茄炒蛋榜');
      final fourth = await dish('凉菜');
      final none = await dish('还没做过');
      await cook(first, '2026-01-01');
      await cook(first, '2026-02-01');
      await cook(first, '2026-03-01');
      await cook(second, '2026-01-02');
      await cook(second, '2026-06-01');
      await cook(third, '2026-01-03');
      await cook(third, '2026-04-01');
      await cook(fourth, '2026-05-01');

      expect(
        sortByCookCount(await repository.loadSummaries()).map((row) => row.id),
        [first, second, third, fourth, none],
      );
    },
  );

  test('new recipes default to the meat category', () async {
    final id = await repository.saveRecipe(RecipeDraft(name: '新菜'));
    expect((await repository.loadRecipe(id))!.recipe.category, 'meat');
  });

  test('updating a recipe keeps sources from the draft', () async {
    final id = await repository.saveRecipe(
      RecipeDraft(
        name: '红烧肉',
        sources: const [
          SourceDraft(
            platform: 'other',
            title: '旧来源',
            shareUrl: 'https://example.com/a',
            pageUrl: 'https://example.com/a',
          ),
        ],
      ),
    );
    await repository.saveRecipe(
      RecipeDraft(
        id: id,
        name: '红烧肉',
        sources: const [
          SourceDraft(
            platform: 'bilibili',
            title: '新来源',
            shareUrl: 'https://b23.tv/demo',
            pageUrl: 'https://www.bilibili.com/video/BV1xx411c7mD',
          ),
        ],
      ),
    );
    final detail = await repository.loadRecipe(id);
    expect(detail!.sources.single.title, '新来源');
  });

  test('stores one to five stars and keeps servings', () async {
    final id = await repository.saveRecipe(
      RecipeDraft(name: '红烧肉', servings: 4, difficulty: 4),
    );
    final saved = await repository.loadRecipe(id);
    expect(saved!.recipe.servings, 4);
    expect(saved.recipe.difficulty, 4);

    final low = await repository.saveRecipe(
      RecipeDraft(name: '凉菜', servings: 2, difficulty: 0),
    );
    final high = await repository.saveRecipe(
      RecipeDraft(name: '宴席', difficulty: 9),
    );
    expect((await repository.loadRecipe(low))!.recipe.difficulty, 1);
    expect((await repository.loadRecipe(low))!.recipe.servings, 2);
    expect((await repository.loadRecipe(high))!.recipe.difficulty, 5);
  });

  test('opening an old database maps difficulty and keeps servings', () async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final file = File('${root.path}/old.sqlite');
    final first = AppDatabase.forTesting(NativeDatabase(file));
    await first.customStatement('PRAGMA user_version = 1');
    Future<void> insert(String id, String name, int servings, int difficulty) {
      return first
          .into(first.recipes)
          .insert(
            RecipesCompanion.insert(
              id: id,
              name: name,
              servings: Value(servings),
              durationMinutes: const Value(15),
              difficulty: Value(difficulty),
              createdAt: 1,
              updatedAt: 1,
            ),
          );
    }

    await insert('easy', '番茄炒蛋', 2, 0);
    await insert('medium', '青椒肉丝', 2, 1);
    await insert('hard', '红烧肉', 4, 2);
    await first.close();

    final second = AppDatabase.forTesting(NativeDatabase(file));
    final rows = await second.select(second.recipes).get();
    final byName = {for (final row in rows) row.name: row};
    expect(byName['番茄炒蛋']!.difficulty, 1);
    expect(byName['番茄炒蛋']!.servings, 2);
    expect(byName['青椒肉丝']!.difficulty, 3);
    expect(byName['青椒肉丝']!.servings, 2);
    expect(byName['红烧肉']!.difficulty, 5);
    expect(byName['红烧肉']!.servings, 4);
    expect(byName['红烧肉']!.durationMinutes, 15);
    await second.close();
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
