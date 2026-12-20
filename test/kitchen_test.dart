import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ligy_recipe/core/backup/recipe_backup.dart';
import 'package:ligy_recipe/core/database/app_database.dart';
import 'package:ligy_recipe/core/media/image_storage.dart';
import 'package:ligy_recipe/features/recipe/application/kitchen_timers.dart';
import 'package:ligy_recipe/features/recipe/application/recipe_repository.dart';
import 'package:ligy_recipe/features/recipe/domain/recipe_models.dart';
import 'package:ligy_recipe/features/recipe/domain/servings.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory root;
  late AppDatabase db;
  late RecipeRepository repo;
  late ImageStorage storage;
  late RecipeBackup backup;
  late File file;

  setUp(() {
    root = Directory.systemTemp.createTempSync('ligy_kitchen');
    storage = ImageStorage.atRoot(root.path);
    db = AppDatabase.forTesting(NativeDatabase.memory());
    repo = RecipeRepository(db, storage);
    file = File('${root.path}/copy.ligy');
    backup = RecipeBackup(db, storage);
  });
  tearDown(() async {
    await db.close();
    root.deleteSync(recursive: true);
  });

  test(
    'upgrade a v4 database with actual missing columns and no category table',
    () async {
      final file = File('${root.path}/v4.sqlite');
      await db.close();
      db = AppDatabase.forTesting(NativeDatabase(file));
      final id = await RecipeRepository(
        db,
        storage,
      ).saveRecipe(RecipeDraft(name: '白菜', category: 'vegetable'));
      await db.customStatement('DROP TABLE dish_categories');
      await db.customStatement('ALTER TABLE recipes DROP COLUMN favorite');
      await db.customStatement('ALTER TABLE recipes DROP COLUMN pinned');
      await db.customStatement('PRAGMA user_version = 4');
      await db.close();
      db = AppDatabase.forTesting(NativeDatabase(file));
      repo = RecipeRepository(db, storage);
      final dish = (await repo.loadRecipe(id))!.recipe;
      expect(dish.category, 'vegetable');
      expect(dish.favorite, isFalse);
      expect(dish.pinned, isFalse);
      expect((await repo.watchCategories().first).map((e) => e.name), [
        '荤菜',
        '素菜',
        '面食',
        '甜品',
        '其他',
      ]);
    },
  );

  test('recipe backup restores every table and three photo roles', () async {
    Future<String> image(String path, String bytes) async {
      final f = await storage.resolve(path);
      await f.parent.create(recursive: true);
      await f.writeAsString(bytes);
      return path;
    }

    final category = await repo.saveCategory('焖炖');
    final id = await repo.saveRecipe(
      RecipeDraft(
        id: 'dish',
        name: '焖排骨',
        category: category,
        labels: ['小火'],
        tagIds: ['trait-quick'],
        garnishes: ['葱花'],
        coverPath: await image('media/dish/main.jpg', 'cover'),
        ingredients: [IngredientDraft(name: '排骨', amount: '1斤')],
        steps: [
          StepDraft(
            instruction: '焖',
            imagePath: await image('media/dish/step.jpg', 'step'),
            timerMinutes: 30,
          ),
        ],
        sources: const [
          SourceDraft(
            platform: 'other',
            title: '参考资料',
            shareUrl: 'https://example.com/a',
            pageUrl: 'https://example.com/b',
          ),
        ],
      ),
    );
    await repo.setStatus(id, pinned: true, favorite: true);
    await repo.addCookLog(
      recipeId: id,
      logId: 'log',
      cookedOn: DateTime(2026, 3, 1),
      tastiness: 4,
      changes: '多放了一勺醋',
      photoPaths: [await image('media/log/photo.jpg', 'log')],
    );
    final result = await backup.exportTo(file);
    expect(result.images, 3);
    expect((await backup.inspect(file)).recipes, 1);
    await repo.deleteRecipe(id);
    await repo.deleteCategory(category);
    final other = await repo.saveRecipe(
      RecipeDraft(
        id: 'old',
        name: '白菜',
        coverPath: await image('media/old/old.jpg', 'old'),
      ),
    );
    final refreshed = repo.watchSummaries().firstWhere(
      (s) => s.length == 1 && s.single.id == id,
    );
    await backup.restore(file);
    expect(
      (await refreshed.timeout(const Duration(seconds: 3))).single.favorite,
      isTrue,
    );
    expect(await repo.loadRecipe(other), isNull);
    expect(
      await (await storage.resolve('media/old/old.jpg')).exists(),
      isFalse,
    );
    final detail = (await repo.loadRecipe(id))!;
    expect(detail.recipe.category, category);
    expect(detail.recipe.pinned, isTrue);
    expect(detail.tags.single.id, 'trait-quick');
    expect(detail.sources.single.title, '参考资料');
    expect(detail.labels, ['小火']);
    expect(detail.garnishes, ['葱花']);
    expect(detail.ingredients.single.amount, '1斤');
    expect(detail.logs.single.log.changes, '多放了一勺醋');
    expect(detail.steps.single.timerMinutes, 30);
    expect(
      await (await storage.resolve(detail.recipe.coverPath!)).readAsString(),
      'cover',
    );
    expect(
      await (await storage.resolve(
        detail.steps.single.imagePath!,
      )).readAsString(),
      'step',
    );
    expect(
      await (await storage.resolve(
        detail.logs.single.photos.single.imagePath,
      )).readAsString(),
      'log',
    );
    await backup.restore(file);
    expect((await repo.loadSummaries()).length, 1);
  });

  test(
    'file corruption, truncation and missing photos cannot silently replace data',
    () async {
      final id = await repo.saveRecipe(RecipeDraft(name: '丸子汤'));
      await backup.exportTo(file);
      final bytes = await file.readAsBytes();
      bytes[20] ^= 1;
      await file.writeAsBytes(bytes);
      await expectLater(backup.restore(file), throwsFormatException);
      await file.writeAsBytes(bytes.take(9).toList());
      await expectLater(backup.restore(file), throwsFormatException);
      expect((await repo.loadRecipe(id))!.recipe.name, '丸子汤');
      await repo.saveRecipe(
        RecipeDraft(id: 'b', name: '面条', coverPath: 'media/b/nonexistent.jpg'),
      );
      await expectLater(backup.exportTo(file), throwsFormatException);
    },
  );

  test(
    'restore rolls back a failed write and removes only newly staged photos',
    () async {
      final photo = await storage.resolve('media/a/one.jpg');
      await photo.parent.create(recursive: true);
      await photo.writeAsString('photo');
      await repo.saveRecipe(
        RecipeDraft(id: 'a', name: '鸡蛋', coverPath: 'media/a/one.jpg'),
      );
      await backup.exportTo(file);
      await repo.saveRecipe(
        RecipeDraft(id: 'a', name: '番茄', coverPath: 'media/a/one.jpg'),
      );
      await db.customStatement(
        "CREATE TRIGGER fail BEFORE INSERT ON recipes BEGIN SELECT RAISE(ABORT,'test'); END;",
      );
      await expectLater(backup.restore(file), throwsA(anything));
      expect((await repo.loadRecipe('a'))!.recipe.name, '番茄');
      expect(await photo.readAsString(), 'photo');
      expect(await photo.parent.list().length, 1);
    },
  );

  test(
    'category identity survives rename, reorder and falls back after delete',
    () async {
      final id = await repo.saveCategory(' 早餐 ');
      final dish = await repo.saveRecipe(RecipeDraft(category: id, name: '包子'));
      await repo.saveCategory('早点', id: id);
      final rows = await repo.watchCategories().first;
      await repo.reorderCategories(rows.reversed.map((r) => r.id).toList());
      expect((await repo.watchCategories().first).first.name, '早点');
      await expectLater(repo.saveCategory('早点'), throwsFormatException);
      expect((await repo.loadRecipe(dish))!.recipe.category, id);
      await repo.deleteCategory(id);
      expect((await repo.loadRecipe(dish))!.recipe.category, 'other');
      await expectLater(repo.deleteCategory('other'), throwsFormatException);
    },
  );

  test(
    'sorting respects pins, missing durations and independent favorites',
    () async {
      final a = await repo.saveRecipe(
        RecipeDraft(name: '苹果', durationMinutes: 0, taste: 3),
      );
      final b = await repo.saveRecipe(
        RecipeDraft(name: '面', durationMinutes: 12, taste: 1),
      );
      final c = await repo.saveRecipe(
        RecipeDraft(name: '汤', durationMinutes: 5, taste: 2),
      );
      await repo.setStatus(b, pinned: true);
      await repo.setStatus(a, favorite: true);
      await repo.saveRecipe(
        RecipeDraft.fromDetail((await repo.loadRecipe(a))!),
      );
      final rows = await repo.loadSummaries();
      expect(RecipeSort.duration.apply(rows).map((e) => e.id), [b, c, a]);
      expect(RecipeSort.taste.apply(rows).map((e) => e.id), [b, a, c]);
      for (final mode in RecipeSort.values) {
        expect(mode.apply(rows).first.id, b);
      }
      expect(
        rows
            .where(
              (r) => recipeMatches(
                r,
                const RecipeFilter(status: RecipeStatusFilter.favorite),
              ),
            )
            .single
            .id,
        a,
      );
    },
  );

  test(
    'parallel timers use real deadlines, resume after restart, reset and pause independently',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      var now = DateTime(2026);
      final first = KitchenTimers(clock: () => now, prefs: prefs);
      final a = first.start('a', '鸡蛋', 1);
      final b = first.start('b', '面条', 2);
      now = now.add(const Duration(seconds: 15));
      first.tick();
      first.pause(b);
      expect(a.remaining, 45);
      expect(b.remaining, 105);
      first.dispose();
      now = now.add(const Duration(seconds: 46));
      final next = KitchenTimers(clock: () => now, prefs: prefs);
      addTearDown(next.dispose);
      expect(next.lookup('a')!.finished, isTrue);
      final saved = next.lookup('b')!;
      expect(saved.display, '01:45');
      next.resume(saved);
      now = now.add(const Duration(seconds: 10));
      next.tick();
      expect(saved.remaining, 95);
      next.pause(saved, reset: true);
      expect(saved.remaining, 120);
      next.remove(saved);
      expect(next.items.length, 1);
    },
  );

  test('scales simple quantities and preserves imprecise instructions', () {
    expect(scaledAmount('500 克', 2, 4), '1000 克');
    expect(scaledAmount('半勺', 2, 4), '1勺');
    expect(scaledAmount('1/2杯', 2, 3), '0.75杯');
    expect(scaledAmount('两颗', 2, 1), '1颗');
    for (final value in ['少许', '适量', '3到4片', '一勺半', '1/0勺', '1包（约100克）']) {
      expect(scaledAmount(value, 2, 3), value);
    }
  });
}
