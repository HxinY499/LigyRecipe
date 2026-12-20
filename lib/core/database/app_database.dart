import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import 'default_categories.dart';
import 'default_tags.dart';

part 'app_database.g.dart';

@DataClassName('CategoryRow')
class DishCategories extends Table {
  TextColumn get id => text()();
  TextColumn get name => text().unique()();
  IntColumn get sortOrder => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('RecipeRow')
class Recipes extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get coverPath => text().nullable()();
  IntColumn get servings => integer().withDefault(const Constant(2))();
  IntColumn get durationMinutes => integer().withDefault(const Constant(0))();
  IntColumn get difficulty => integer().withDefault(const Constant(3))();
  TextColumn get category => text().withDefault(const Constant('other'))();
  IntColumn get taste => integer().withDefault(const Constant(2))();
  BoolColumn get favorite => boolean().withDefault(const Constant(false))();
  BoolColumn get pinned => boolean().withDefault(const Constant(false))();
  BoolColumn get wantToCook => boolean().withDefault(const Constant(false))();
  BoolColumn get cookOften => boolean().withDefault(const Constant(false))();
  BoolColumn get hasCooked => boolean().withDefault(const Constant(false))();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('GarnishRow')
class RecipeGarnishes extends Table {
  TextColumn get id => text()();
  TextColumn get recipeId =>
      text().references(Recipes, #id, onDelete: KeyAction.cascade)();
  TextColumn get name => text()();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('RecipeLabelRow')
class RecipeLabels extends Table {
  TextColumn get id => text()();
  TextColumn get recipeId =>
      text().references(Recipes, #id, onDelete: KeyAction.cascade)();
  TextColumn get name => text()();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('IngredientRow')
class Ingredients extends Table {
  TextColumn get id => text()();
  TextColumn get recipeId =>
      text().references(Recipes, #id, onDelete: KeyAction.cascade)();
  TextColumn get name => text()();
  TextColumn get amount => text().withDefault(const Constant(''))();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('StepRow')
class Steps extends Table {
  TextColumn get id => text()();
  TextColumn get recipeId =>
      text().references(Recipes, #id, onDelete: KeyAction.cascade)();
  TextColumn get instruction => text()();
  TextColumn get imagePath => text().nullable()();
  IntColumn get timerMinutes => integer().nullable()();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('TagRow')
class Tags extends Table {
  TextColumn get id => text()();
  TextColumn get groupKey => text()();
  TextColumn get name => text()();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
  BoolColumn get isPreset => boolean().withDefault(const Constant(false))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('RecipeTagRow')
class RecipeTags extends Table {
  TextColumn get recipeId =>
      text().references(Recipes, #id, onDelete: KeyAction.cascade)();
  TextColumn get tagId =>
      text().references(Tags, #id, onDelete: KeyAction.cascade)();

  @override
  Set<Column<Object>> get primaryKey => {recipeId, tagId};
}

@DataClassName('CookLogRow')
class CookLogs extends Table {
  TextColumn get id => text()();
  TextColumn get recipeId =>
      text().references(Recipes, #id, onDelete: KeyAction.cascade)();
  TextColumn get cookedOn => text()();
  IntColumn get tastiness => integer()();
  TextColumn get changes => text().withDefault(const Constant(''))();
  IntColumn get createdAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('CookLogPhotoRow')
class CookLogPhotos extends Table {
  TextColumn get id => text()();
  TextColumn get cookLogId =>
      text().references(CookLogs, #id, onDelete: KeyAction.cascade)();
  TextColumn get imagePath => text()();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('RecipeSourceRow')
class RecipeSources extends Table {
  TextColumn get id => text()();
  TextColumn get recipeId =>
      text().references(Recipes, #id, onDelete: KeyAction.cascade)();
  TextColumn get platform => text()();
  TextColumn get title => text()();
  TextColumn get shareUrl => text()();
  TextColumn get pageUrl => text()();
  IntColumn get createdAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DriftDatabase(
  tables: [
    DishCategories,
    Recipes,
    RecipeGarnishes,
    RecipeLabels,
    Ingredients,
    Steps,
    Tags,
    RecipeTags,
    CookLogs,
    CookLogPhotos,
    RecipeSources,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(driftDatabase(name: 'ligy_recipe'));

  AppDatabase.forTesting(super.executor);

  @override
  int get schemaVersion => 5;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (migrator) async {
      await migrator.createAll();
      await _seedTags();
      await _seedCategories();
    },
    onUpgrade: (migrator, from, to) async {
      if (from < 2) {
        await customStatement('''
          UPDATE recipes SET difficulty = CASE
            WHEN difficulty = 0 THEN 1
            WHEN difficulty = 1 THEN 3
            WHEN difficulty = 2 THEN 5
            WHEN difficulty < 1 THEN 1
            WHEN difficulty > 5 THEN 5
            ELSE difficulty
          END
        ''');
      }
      if (from < 3) {
        final existing = await customSelect(
          "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'recipe_garnishes'",
        ).get();
        if (existing.isEmpty) {
          await migrator.createTable(recipeGarnishes);
        }
      }
      if (from < 4) {
        final columns = await customSelect('PRAGMA table_info(recipes)').get();
        final names = columns.map((row) => row.read<String>('name')).toSet();
        if (!names.contains('category')) {
          await migrator.addColumn(recipes, recipes.category);
        }
        if (!names.contains('taste')) {
          await migrator.addColumn(recipes, recipes.taste);
        }
        final labelTable = await customSelect(
          "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'recipe_labels'",
        ).get();
        if (labelTable.isEmpty) {
          await migrator.createTable(recipeLabels);
        }
        await customStatement('''
          UPDATE recipes SET category = 'meat'
          WHERE name IN ('青椒肉丝', '番茄炒蛋')
        ''');
        await customStatement('''
          INSERT INTO recipe_labels (id, recipe_id, name, sort_order)
          SELECT 'label-' || id, id, '腌制', 0 FROM recipes
          WHERE name = '青椒肉丝'
          AND NOT EXISTS (
            SELECT 1 FROM recipe_labels
            WHERE recipe_id = recipes.id AND name = '腌制'
          )
        ''');
      }
      if (from < 5) {
        await migrator.createTable(dishCategories);
        if ((await (select(dishCategories)..limit(1)).get()).isEmpty) {
          await _seedCategories();
        }
        final columns = await customSelect('PRAGMA table_info(recipes)').get();
        final names = columns.map((row) => row.read<String>('name')).toSet();
        if (!names.contains('favorite')) {
          await migrator.addColumn(recipes, recipes.favorite);
        }
        if (!names.contains('pinned')) {
          await migrator.addColumn(recipes, recipes.pinned);
        }
      }
    },
    beforeOpen: (_) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );

  Future<void> _seedCategories() async {
    await batch((batch) {
      for (final category in RecipeCategory.values) {
        batch.insert(
          dishCategories,
          DishCategoriesCompanion.insert(
            id: category.value,
            name: category.label,
            sortOrder: category.index,
          ),
        );
      }
    });
  }

  Future<void> _seedTags() async {
    await batch((batch) {
      for (final seed in defaultTagSeeds) {
        batch.insert(
          tags,
          TagsCompanion.insert(
            id: seed.id,
            groupKey: seed.groupKey,
            name: seed.name,
            sortOrder: Value(seed.sortOrder),
            isPreset: const Value(true),
          ),
        );
      }
    });
  }
}
