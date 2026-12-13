import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/database/app_database.dart';
import '../../../core/media/image_storage.dart';
import '../domain/recipe_models.dart';

const maxCookLogPhotos = 6;

class RecipeRepository {
  RecipeRepository(this._db, this._images, {Uuid? uuid})
    : _uuid = uuid ?? const Uuid();

  final AppDatabase _db;
  final ImageStorage _images;
  final Uuid _uuid;

  Stream<List<RecipeSummary>> watchSummaries() {
    return (_db.select(_db.recipes)
          ..orderBy([(row) => OrderingTerm.desc(row.updatedAt)]))
        .watch()
        .asyncMap((_) => loadSummaries());
  }

  Stream<List<TagRow>> watchTags() {
    return (_db.select(_db.tags)..orderBy([
          (row) => OrderingTerm.asc(row.groupKey),
          (row) => OrderingTerm.asc(row.sortOrder),
          (row) => OrderingTerm.asc(row.name),
        ]))
        .watch();
  }

  Stream<RecipeDetail?> watchRecipe(String id) {
    return (_db.select(
      _db.recipes,
    )..where((row) => row.id.equals(id))).watch().asyncMap((rows) async {
      if (rows.isEmpty) return null;
      return loadRecipe(id);
    });
  }

  Stream<List<CookLogListItem>> watchCookLogs() {
    return (_db.select(_db.cookLogs)
          ..orderBy([(row) => OrderingTerm.desc(row.cookedOn)]))
        .watch()
        .asyncMap((_) => loadCookLogs());
  }

  Future<List<RecipeSummary>> loadSummaries() async {
    final recipes = await (_db.select(
      _db.recipes,
    )..orderBy([(row) => OrderingTerm.desc(row.updatedAt)])).get();
    if (recipes.isEmpty) return const [];
    final ids = recipes.map((row) => row.id).toList();
    final ingredients =
        await (_db.select(_db.ingredients)
              ..where((row) => row.recipeId.isIn(ids))
              ..orderBy([(row) => OrderingTerm.asc(row.sortOrder)]))
            .get();
    final links = await (_db.select(
      _db.recipeTags,
    )..where((row) => row.recipeId.isIn(ids))).get();
    final tags = await _db.select(_db.tags).get();
    final tagsById = {for (final tag in tags) tag.id: tag};
    final ingredientsByRecipe = <String, List<String>>{};
    for (final row in ingredients) {
      ingredientsByRecipe.putIfAbsent(row.recipeId, () => []).add(row.name);
    }
    final tagsByRecipe = <String, List<TagRow>>{};
    for (final link in links) {
      final tag = tagsById[link.tagId];
      if (tag == null) continue;
      tagsByRecipe.putIfAbsent(link.recipeId, () => []).add(tag);
    }
    final labelRows = await (_db.select(
      _db.recipeLabels,
    )..orderBy([(row) => OrderingTerm.asc(row.sortOrder)])).get();
    final labelsByRecipe = <String, List<String>>{};
    for (final row in labelRows) {
      labelsByRecipe.putIfAbsent(row.recipeId, () => []).add(row.name);
    }
    final logs = await _db.select(_db.cookLogs).get();
    final cookCounts = <String, int>{};
    final lastCooked = <String, String>{};
    for (final log in logs) {
      cookCounts[log.recipeId] = (cookCounts[log.recipeId] ?? 0) + 1;
      final current = lastCooked[log.recipeId];
      if (current == null || log.cookedOn.compareTo(current) > 0) {
        lastCooked[log.recipeId] = log.cookedOn;
      }
    }
    return [
      for (final recipe in recipes)
        RecipeSummary(
          id: recipe.id,
          name: recipe.name,
          coverPath: recipe.coverPath,
          servings: recipe.servings,
          durationMinutes: recipe.durationMinutes,
          difficulty: recipe.difficulty,
          taste: recipe.taste,
          category: recipe.category,
          wantToCook: recipe.wantToCook,
          cookOften: recipe.cookOften,
          hasCooked: recipe.hasCooked,
          tags: tagsByRecipe[recipe.id] ?? const [],
          labels: labelsByRecipe[recipe.id] ?? const [],
          ingredientNames: ingredientsByRecipe[recipe.id] ?? const [],
          cookCount: cookCounts[recipe.id] ?? 0,
          lastCookedOn: lastCooked[recipe.id],
          updatedAt: recipe.updatedAt,
        ),
    ];
  }

  Future<RecipeDetail?> loadRecipe(String id) async {
    final recipe = await (_db.select(
      _db.recipes,
    )..where((row) => row.id.equals(id))).getSingleOrNull();
    if (recipe == null) return null;
    final ingredients =
        await (_db.select(_db.ingredients)
              ..where((row) => row.recipeId.equals(id))
              ..orderBy([(row) => OrderingTerm.asc(row.sortOrder)]))
            .get();
    final garnishes =
        await (_db.select(_db.recipeGarnishes)
              ..where((row) => row.recipeId.equals(id))
              ..orderBy([(row) => OrderingTerm.asc(row.sortOrder)]))
            .get();
    final labels =
        await (_db.select(_db.recipeLabels)
              ..where((row) => row.recipeId.equals(id))
              ..orderBy([(row) => OrderingTerm.asc(row.sortOrder)]))
            .get();
    final steps =
        await (_db.select(_db.steps)
              ..where((row) => row.recipeId.equals(id))
              ..orderBy([(row) => OrderingTerm.asc(row.sortOrder)]))
            .get();
    final links = await (_db.select(
      _db.recipeTags,
    )..where((row) => row.recipeId.equals(id))).get();
    final tagIds = links.map((row) => row.tagId).toList();
    final tags = tagIds.isEmpty
        ? <TagRow>[]
        : await (_db.select(
            _db.tags,
          )..where((row) => row.id.isIn(tagIds))).get();
    final sources =
        await (_db.select(_db.recipeSources)
              ..where((row) => row.recipeId.equals(id))
              ..orderBy([(row) => OrderingTerm.asc(row.createdAt)]))
            .get();
    final logs =
        await (_db.select(_db.cookLogs)
              ..where((row) => row.recipeId.equals(id))
              ..orderBy([(row) => OrderingTerm.desc(row.cookedOn)]))
            .get();
    final logIds = logs.map((row) => row.id).toList();
    final photos = logIds.isEmpty
        ? <CookLogPhotoRow>[]
        : await (_db.select(_db.cookLogPhotos)
                ..where((row) => row.cookLogId.isIn(logIds))
                ..orderBy([(row) => OrderingTerm.asc(row.sortOrder)]))
              .get();
    final photosByLog = <String, List<CookLogPhotoRow>>{};
    for (final photo in photos) {
      photosByLog.putIfAbsent(photo.cookLogId, () => []).add(photo);
    }
    return RecipeDetail(
      recipe: recipe,
      ingredients: ingredients,
      steps: steps,
      tags: tags,
      labels: [for (final row in labels) row.name],
      garnishes: [for (final row in garnishes) row.name],
      sources: sources,
      logs: [
        for (final log in logs)
          CookLogView(log: log, photos: photosByLog[log.id] ?? const []),
      ],
    );
  }

  Future<List<CookLogListItem>> loadCookLogs() async {
    final logs =
        await (_db.select(_db.cookLogs)..orderBy([
              (row) => OrderingTerm.desc(row.cookedOn),
              (row) => OrderingTerm.desc(row.createdAt),
            ]))
            .get();
    if (logs.isEmpty) return const [];
    final recipes = await _db.select(_db.recipes).get();
    final names = {for (final recipe in recipes) recipe.id: recipe.name};
    final covers = {for (final recipe in recipes) recipe.id: recipe.coverPath};
    final photos = await (_db.select(
      _db.cookLogPhotos,
    )..where((row) => row.cookLogId.isIn(logs.map((log) => log.id)))).get();
    final counts = <String, int>{};
    for (final photo in photos) {
      counts[photo.cookLogId] = (counts[photo.cookLogId] ?? 0) + 1;
    }
    return [
      for (final log in logs)
        CookLogListItem(
          id: log.id,
          recipeId: log.recipeId,
          recipeName: names[log.recipeId] ?? '已删除的菜',
          cookedOn: dateFromDayKey(log.cookedOn),
          tastiness: log.tastiness,
          changes: log.changes,
          photoCount: counts[log.id] ?? 0,
          coverPath: covers[log.recipeId],
        ),
    ];
  }

  Future<String> saveRecipe(RecipeDraft draft) async {
    final name = draft.name.trim();
    if (name.isEmpty) {
      throw ArgumentError('菜名不能为空');
    }
    final now = DateTime.now().millisecondsSinceEpoch;
    final id = draft.id ?? _uuid.v4();
    final servings = draft.servings < 1 ? 1 : draft.servings;
    final difficulty = difficultyStars(draft.difficulty);
    final taste = tasteStars(draft.taste);
    final category = RecipeCategory.fromValue(draft.category).value;
    final duration = draft.durationMinutes < 0 ? 0 : draft.durationMinutes;
    await _db.transaction(() async {
      final existing = await (_db.select(
        _db.recipes,
      )..where((row) => row.id.equals(id))).getSingleOrNull();
      if (existing == null) {
        await _db
            .into(_db.recipes)
            .insert(
              RecipesCompanion.insert(
                id: id,
                name: name,
                coverPath: Value(draft.coverPath),
                servings: Value(servings),
                durationMinutes: Value(duration),
                difficulty: Value(difficulty),
                category: Value(category),
                taste: Value(taste),
                wantToCook: Value(draft.wantToCook),
                cookOften: Value(draft.cookOften),
                hasCooked: Value(draft.hasCooked),
                createdAt: now,
                updatedAt: now,
              ),
            );
        for (final source in draft.sources) {
          await _insertSource(id, source, now);
        }
      } else {
        final previousCover = existing.coverPath;
        if (previousCover != null && previousCover != draft.coverPath) {
          await _images.deleteFile(previousCover);
        }
        await (_db.update(
          _db.recipes,
        )..where((row) => row.id.equals(id))).write(
          RecipesCompanion(
            name: Value(name),
            coverPath: Value(draft.coverPath),
            servings: Value(servings),
            durationMinutes: Value(duration),
            difficulty: Value(difficulty),
            category: Value(category),
            taste: Value(taste),
            wantToCook: Value(draft.wantToCook),
            cookOften: Value(draft.cookOften),
            hasCooked: Value(draft.hasCooked),
            updatedAt: Value(now),
          ),
        );
      }
      await _replaceIngredients(id, draft.ingredients);
      await _replaceSteps(id, draft.steps);
      await _replaceGarnishes(id, draft.garnishes);
      await _replaceLabels(id, draft.labels);
      await _replaceTags(id, draft.tagIds);
    });
    return id;
  }

  Future<void> deleteRecipe(String id) async {
    final detail = await loadRecipe(id);
    await (_db.delete(_db.recipes)..where((row) => row.id.equals(id))).go();
    if (detail == null) return;
    await _images.deleteTransactionDirectory(id);
    for (final log in detail.logs) {
      await _images.deleteTransactionDirectory(log.log.id);
    }
  }

  Future<void> setStatus(
    String id, {
    bool? wantToCook,
    bool? cookOften,
    bool? hasCooked,
  }) async {
    await (_db.update(_db.recipes)..where((row) => row.id.equals(id))).write(
      RecipesCompanion(
        wantToCook: wantToCook == null
            ? const Value.absent()
            : Value(wantToCook),
        cookOften: cookOften == null ? const Value.absent() : Value(cookOften),
        hasCooked: hasCooked == null ? const Value.absent() : Value(hasCooked),
        updatedAt: Value(DateTime.now().millisecondsSinceEpoch),
      ),
    );
  }

  Future<TagRow> createTag({
    required String groupKey,
    required String name,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('标签名不能为空');
    }
    final existing =
        await (_db.select(_db.tags)..where(
              (row) => row.groupKey.equals(groupKey) & row.name.equals(trimmed),
            ))
            .getSingleOrNull();
    if (existing != null) return existing;
    final id = _uuid.v4();
    final maxSort = _db.tags.sortOrder.max();
    final query = _db.selectOnly(_db.tags)..addColumns([maxSort]);
    query.where(_db.tags.groupKey.equals(groupKey));
    final current = (await query.getSingle()).read(maxSort) ?? 0;
    await _db
        .into(_db.tags)
        .insert(
          TagsCompanion.insert(
            id: id,
            groupKey: groupKey,
            name: trimmed,
            sortOrder: Value(current + 1),
            isPreset: const Value(false),
          ),
        );
    return (_db.select(
      _db.tags,
    )..where((row) => row.id.equals(id))).getSingle();
  }

  Future<bool> deleteTag(String id) async {
    final tag = await (_db.select(
      _db.tags,
    )..where((row) => row.id.equals(id))).getSingleOrNull();
    if (tag == null || tag.isPreset) return false;
    await (_db.delete(_db.tags)..where((row) => row.id.equals(id))).go();
    return true;
  }

  Future<void> addSource({
    required String recipeId,
    required SourceDraft source,
  }) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    await _db.transaction(() async {
      await _insertSource(recipeId, source, now);
      await _touch(recipeId, now);
    });
  }

  Future<void> deleteSource(String id) async {
    final source = await (_db.select(
      _db.recipeSources,
    )..where((row) => row.id.equals(id))).getSingleOrNull();
    if (source == null) return;
    await _db.transaction(() async {
      await (_db.delete(
        _db.recipeSources,
      )..where((row) => row.id.equals(id))).go();
      await _touch(source.recipeId, DateTime.now().millisecondsSinceEpoch);
    });
  }

  Future<String> addCookLog({
    String? logId,
    required String recipeId,
    required DateTime cookedOn,
    required int tastiness,
    required String changes,
    required List<String> photoPaths,
  }) async {
    final id = logId ?? _uuid.v4();
    final now = DateTime.now().millisecondsSinceEpoch;
    final score = tastiness.clamp(1, 5);
    final photos = photoPaths.take(maxCookLogPhotos).toList();
    await _db.transaction(() async {
      await _db
          .into(_db.cookLogs)
          .insert(
            CookLogsCompanion.insert(
              id: id,
              recipeId: recipeId,
              cookedOn: dayKey(cookedOn),
              tastiness: score,
              changes: Value(changes.trim()),
              createdAt: now,
            ),
          );
      var order = 0;
      for (final path in photos) {
        await _db
            .into(_db.cookLogPhotos)
            .insert(
              CookLogPhotosCompanion.insert(
                id: _uuid.v4(),
                cookLogId: id,
                imagePath: path,
                sortOrder: Value(order),
              ),
            );
        order++;
      }
      await (_db.update(
        _db.recipes,
      )..where((row) => row.id.equals(recipeId))).write(
        RecipesCompanion(hasCooked: const Value(true), updatedAt: Value(now)),
      );
    });
    return id;
  }

  Future<void> deleteCookLog(String id) async {
    final log = await (_db.select(
      _db.cookLogs,
    )..where((row) => row.id.equals(id))).getSingleOrNull();
    if (log == null) return;
    await _db.transaction(() async {
      await (_db.delete(_db.cookLogs)..where((row) => row.id.equals(id))).go();
      await _touch(log.recipeId, DateTime.now().millisecondsSinceEpoch);
    });
    await _images.deleteTransactionDirectory(id);
  }

  Future<void> _insertSource(
    String recipeId,
    SourceDraft source,
    int now,
  ) async {
    final title = source.title.trim();
    if (title.isEmpty) {
      throw ArgumentError('来源标题不能为空');
    }
    if (source.shareUrl.trim().isEmpty || source.pageUrl.trim().isEmpty) {
      throw ArgumentError('来源链接不能为空');
    }
    await _db
        .into(_db.recipeSources)
        .insert(
          RecipeSourcesCompanion.insert(
            id: _uuid.v4(),
            recipeId: recipeId,
            platform: source.platform,
            title: title,
            shareUrl: source.shareUrl.trim(),
            pageUrl: source.pageUrl.trim(),
            createdAt: now,
          ),
        );
  }

  Future<void> _replaceIngredients(
    String recipeId,
    List<IngredientDraft> ingredients,
  ) async {
    await (_db.delete(
      _db.ingredients,
    )..where((row) => row.recipeId.equals(recipeId))).go();
    var order = 0;
    for (final item in ingredients) {
      final name = item.name.trim();
      if (name.isEmpty) continue;
      await _db
          .into(_db.ingredients)
          .insert(
            IngredientsCompanion.insert(
              id: item.id ?? _uuid.v4(),
              recipeId: recipeId,
              name: name,
              amount: Value(item.amount.trim()),
              sortOrder: Value(order),
            ),
          );
      order++;
    }
  }

  Future<void> _replaceSteps(String recipeId, List<StepDraft> steps) async {
    final existing = await (_db.select(
      _db.steps,
    )..where((row) => row.recipeId.equals(recipeId))).get();
    final keep = steps
        .map((step) => step.imagePath)
        .whereType<String>()
        .toSet();
    for (final row in existing) {
      final path = row.imagePath;
      if (path != null && !keep.contains(path)) {
        await _images.deleteFile(path);
      }
    }
    await (_db.delete(
      _db.steps,
    )..where((row) => row.recipeId.equals(recipeId))).go();
    var order = 0;
    for (final step in steps) {
      final instruction = step.instruction.trim();
      if (instruction.isEmpty) continue;
      final minutes = step.timerMinutes;
      await _db
          .into(_db.steps)
          .insert(
            StepsCompanion.insert(
              id: step.id ?? _uuid.v4(),
              recipeId: recipeId,
              instruction: instruction,
              imagePath: Value(step.imagePath),
              timerMinutes: Value(
                minutes != null && minutes > 0 ? minutes : null,
              ),
              sortOrder: Value(order),
            ),
          );
      order++;
    }
  }

  Future<void> _replaceGarnishes(String recipeId, List<String> names) async {
    await (_db.delete(
      _db.recipeGarnishes,
    )..where((row) => row.recipeId.equals(recipeId))).go();
    final seen = <String>{};
    final ordered = <String>[
      for (final name in commonGarnishes)
        if (names.any((item) => item.trim() == name)) name,
      for (final name in names.map((item) => item.trim()))
        if (name.isNotEmpty && !commonGarnishes.contains(name)) name,
    ];
    var order = 0;
    for (final name in ordered) {
      if (!seen.add(name)) continue;
      await _db
          .into(_db.recipeGarnishes)
          .insert(
            RecipeGarnishesCompanion.insert(
              id: _uuid.v4(),
              recipeId: recipeId,
              name: name,
              sortOrder: Value(order),
            ),
          );
      order++;
    }
  }

  Future<void> _replaceLabels(String recipeId, List<String> names) async {
    await (_db.delete(
      _db.recipeLabels,
    )..where((row) => row.recipeId.equals(recipeId))).go();
    final seen = <String>{};
    final ordered = <String>[
      for (final name in presetLabels)
        if (names.any((item) => item.trim() == name)) name,
      for (final name in names.map((item) => item.trim()))
        if (name.isNotEmpty && !presetLabels.contains(name)) name,
    ];
    var order = 0;
    for (final name in ordered) {
      if (!seen.add(name)) continue;
      await _db
          .into(_db.recipeLabels)
          .insert(
            RecipeLabelsCompanion.insert(
              id: _uuid.v4(),
              recipeId: recipeId,
              name: name,
              sortOrder: Value(order),
            ),
          );
      order++;
    }
  }

  Future<void> _replaceTags(String recipeId, List<String> tagIds) async {
    await (_db.delete(
      _db.recipeTags,
    )..where((row) => row.recipeId.equals(recipeId))).go();
    final unique = tagIds.toSet();
    for (final tagId in unique) {
      await _db
          .into(_db.recipeTags)
          .insert(RecipeTagsCompanion.insert(recipeId: recipeId, tagId: tagId));
    }
  }

  Future<void> _touch(String recipeId, int now) {
    return (_db.update(_db.recipes)..where((row) => row.id.equals(recipeId)))
        .write(RecipesCompanion(updatedAt: Value(now)));
  }
}
