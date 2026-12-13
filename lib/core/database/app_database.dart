import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import 'default_tags.dart';

part 'app_database.g.dart';

@DataClassName('RecipeRow')
class Recipes extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get coverPath => text().nullable()();
  IntColumn get servings => integer().withDefault(const Constant(2))();
  IntColumn get durationMinutes => integer().withDefault(const Constant(0))();
  IntColumn get difficulty => integer().withDefault(const Constant(3))();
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
    Recipes,
    RecipeGarnishes,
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
  int get schemaVersion => 3;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (migrator) async {
      await migrator.createAll();
      await _seedTags();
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
    },
    beforeOpen: (_) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );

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
