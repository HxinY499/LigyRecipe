import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/database/app_database.dart';
import '../core/media/image_storage.dart';
import '../core/platform/source_launcher.dart';
import '../core/source/source_link.dart';
import '../features/recipe/application/recipe_repository.dart';
import '../features/recipe/domain/recipe_models.dart';

final databaseProvider = Provider<AppDatabase>((ref) {
  final database = AppDatabase();
  ref.onDispose(database.close);
  return database;
});

final imageStorageProvider = Provider<ImageStorage>((ref) => ImageStorage());

final recipeRepositoryProvider = Provider<RecipeRepository>((ref) {
  return RecipeRepository(
    ref.watch(databaseProvider),
    ref.watch(imageStorageProvider),
  );
});

final sourceLinkResolverProvider = Provider<SourceLinkResolver>(
  (ref) => SourceLinkResolver(),
);

final sourceLauncherProvider = Provider<SourceLauncher>(
  (ref) => launcherForPlatform(),
);

final recipeSummariesProvider = StreamProvider<List<RecipeSummary>>((ref) {
  return ref.watch(recipeRepositoryProvider).watchSummaries();
});

final tagsProvider = StreamProvider<List<TagRow>>((ref) {
  return ref.watch(recipeRepositoryProvider).watchTags();
});

final cookLogsProvider = StreamProvider<List<CookLogListItem>>((ref) {
  return ref.watch(recipeRepositoryProvider).watchCookLogs();
});

final recipeDetailProvider = StreamProvider.family<RecipeDetail?, String>((
  ref,
  id,
) {
  return ref.watch(recipeRepositoryProvider).watchRecipe(id);
});

final recipeFilterProvider = StateProvider<RecipeFilter>(
  (ref) => const RecipeFilter(),
);

final categoriesProvider = StreamProvider<List<CategoryRow>>(
  (ref) => ref.watch(recipeRepositoryProvider).watchCategories(),
);

final recipeSortProvider = StateProvider<RecipeSort>((ref) => RecipeSort.count);

/// 菜品详情页是否显示「开始做菜」。默认关闭，由设置页开关写入。
const showCookingModePrefsKey = 'showCookingMode';

final showCookingModeProvider = StateProvider<bool>((ref) => false);
