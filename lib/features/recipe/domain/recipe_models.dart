import '../../../core/database/app_database.dart';

export '../../../core/database/default_categories.dart';

const difficultyStarCount = 5;

const defaultDifficultyStars = 3;

int difficultyStars(int value) {
  if (value < 1) return 1;
  if (value > difficultyStarCount) return difficultyStarCount;
  return value;
}

int tasteStars(int value) {
  if (value < 1) return 1;
  if (value > tasteStarCount) return tasteStarCount;
  return value;
}

const commonGarnishes = ['蒜泥', '葱花', '小米辣', '大葱'];

const presetLabels = ['腌制', '高压锅'];

const tasteStarCount = 3;

const defaultTasteStars = 2;

const tastinessLabels = {1: '不太好吃', 2: '一般', 3: '还行', 4: '好吃', 5: '特别好吃'};

String tastinessLabel(int value) => tastinessLabels[value] ?? '$value';

enum RecipeStatusFilter { want, often, cooked, favorite }

enum RecipeSort {
  count('做过最多'),
  newest('最近添加'),
  recent('最近做过'),
  taste('美味优先'),
  duration('耗时最短');

  const RecipeSort(this.label);
  final String label;

  List<RecipeSummary> apply(Iterable<RecipeSummary> rows) {
    int time(RecipeSummary r) =>
        r.durationMinutes > 0 ? r.durationMinutes : 0x7fffffff;
    return rows.toList()..sort((a, b) {
      if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
      final byKey = switch (this) {
        count => compareByCookCount(a, b),
        newest => b.createdAt.compareTo(a.createdAt),
        recent => (b.lastCookedOn ?? '').compareTo(a.lastCookedOn ?? ''),
        taste => b.taste.compareTo(a.taste),
        duration => time(a).compareTo(time(b)),
      };
      return byKey != 0 ? byKey : compareByCookCount(a, b);
    });
  }
}

class RecipeFilter {
  const RecipeFilter({this.query = '', this.status, this.tagId, this.category});

  final String query;
  final RecipeStatusFilter? status;
  final String? tagId;
  final String? category;

  RecipeFilter copyWith({
    String? query,
    RecipeStatusFilter? status,
    String? tagId,
    String? category,
    bool clearStatus = false,
    bool clearTag = false,
    bool clearCategory = false,
  }) {
    return RecipeFilter(
      query: query ?? this.query,
      status: clearStatus ? null : (status ?? this.status),
      tagId: clearTag ? null : (tagId ?? this.tagId),
      category: clearCategory ? null : (category ?? this.category),
    );
  }
}

class RecipeSummary {
  const RecipeSummary({
    required this.id,
    required this.name,
    required this.coverPath,
    required this.servings,
    required this.durationMinutes,
    required this.difficulty,
    required this.taste,
    required this.category,
    required this.wantToCook,
    required this.cookOften,
    required this.hasCooked,
    required this.tags,
    required this.labels,
    required this.ingredientNames,
    required this.cookCount,
    this.lastCookedOn,
    this.lastChanges = '',
    required this.updatedAt,
    this.favorite = false,
    this.pinned = false,
    this.createdAt = 0,
  });

  final String id;
  final String name;
  final String? coverPath;
  final int servings;
  final int durationMinutes;
  final int difficulty;
  final int taste;
  final String category;
  final bool wantToCook;
  final bool cookOften;
  final bool hasCooked;
  final List<TagRow> tags;
  final List<String> labels;
  final List<String> ingredientNames;

  /// 做菜记录条数。
  final int cookCount;

  /// 最近一次做菜的日期，`yyyy-MM-dd`。没有记录时为空。
  final String? lastCookedOn;
  final String lastChanges;
  final int updatedAt;
  final int createdAt;
  final bool favorite;
  final bool pinned;
}

/// 做过次数高的在前。次数相同，最近一次做菜日期更近的在前。还相同，按菜名排序。
/// 一次都没做过的次数是 0，排在做过的菜后面。
int compareByCookCount(RecipeSummary a, RecipeSummary b) {
  final byCount = b.cookCount.compareTo(a.cookCount);
  if (byCount != 0) return byCount;
  final byDate = (b.lastCookedOn ?? '').compareTo(a.lastCookedOn ?? '');
  if (byDate != 0) return byDate;
  return a.name.compareTo(b.name);
}

List<RecipeSummary> sortByCookCount(List<RecipeSummary> rows) {
  return [...rows]..sort(compareByCookCount);
}

bool recipeMatches(RecipeSummary summary, RecipeFilter filter) {
  switch (filter.status) {
    case RecipeStatusFilter.favorite:
      if (!summary.favorite) return false;
    case RecipeStatusFilter.want:
      if (!summary.wantToCook) return false;
    case RecipeStatusFilter.often:
      if (!summary.cookOften) return false;
    case RecipeStatusFilter.cooked:
      if (!summary.hasCooked) return false;
    case null:
      break;
  }
  if (filter.category != null && summary.category != filter.category) {
    return false;
  }
  if (filter.tagId != null &&
      !summary.tags.any((tag) => tag.id == filter.tagId)) {
    return false;
  }
  final query = filter.query.trim().toLowerCase();
  if (query.isEmpty) return true;
  final haystack = [
    summary.name,
    ...summary.ingredientNames,
  ].join(' ').toLowerCase();
  return haystack.contains(query);
}

class CookLogView {
  const CookLogView({required this.log, required this.photos});

  final CookLogRow log;
  final List<CookLogPhotoRow> photos;
}

class RecipeDetail {
  const RecipeDetail({
    required this.recipe,
    required this.ingredients,
    required this.steps,
    required this.tags,
    required this.labels,
    required this.garnishes,
    required this.sources,
    required this.logs,
  });

  final RecipeRow recipe;
  final List<IngredientRow> ingredients;
  final List<StepRow> steps;
  final List<TagRow> tags;
  final List<String> labels;
  final List<String> garnishes;
  final List<RecipeSourceRow> sources;
  final List<CookLogView> logs;
}

class IngredientDraft {
  IngredientDraft({this.id, this.name = '', this.amount = ''});

  String? id;
  String name;
  String amount;
}

class StepDraft {
  StepDraft({
    this.id,
    this.instruction = '',
    this.imagePath,
    this.timerMinutes,
  });

  String? id;
  String instruction;
  String? imagePath;
  int? timerMinutes;
}

class SourceDraft {
  const SourceDraft({
    required this.platform,
    required this.title,
    required this.shareUrl,
    required this.pageUrl,
  });

  final String platform;
  final String title;
  final String shareUrl;
  final String pageUrl;
}

class RecipeDraft {
  RecipeDraft({
    this.id,
    this.name = '',
    this.coverPath,
    this.servings = 2,
    this.durationMinutes = 0,
    this.difficulty = defaultDifficultyStars,
    this.taste = defaultTasteStars,
    this.category = 'meat',
    this.wantToCook = false,
    this.cookOften = false,
    this.hasCooked = false,
    List<String>? tagIds,
    List<String>? labels,
    List<String>? garnishes,
    List<IngredientDraft>? ingredients,
    List<StepDraft>? steps,
    List<SourceDraft>? sources,
  }) : tagIds = tagIds ?? <String>[],
       labels = labels ?? <String>[],
       garnishes = garnishes ?? <String>[],
       ingredients = ingredients ?? <IngredientDraft>[],
       steps = steps ?? <StepDraft>[],
       sources = sources ?? <SourceDraft>[];

  final String? id;
  String name;
  String? coverPath;
  int servings;
  int durationMinutes;
  int difficulty;
  int taste;
  String category;
  bool wantToCook;
  bool cookOften;
  bool hasCooked;
  final List<String> tagIds;
  final List<String> labels;
  final List<String> garnishes;
  final List<IngredientDraft> ingredients;
  final List<StepDraft> steps;
  final List<SourceDraft> sources;

  factory RecipeDraft.fromDetail(RecipeDetail detail) {
    final recipe = detail.recipe;
    return RecipeDraft(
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
      tagIds: detail.tags.map((tag) => tag.id).toList(),
      labels: List.of(detail.labels),
      garnishes: List.of(detail.garnishes),
      ingredients: [
        for (final row in detail.ingredients)
          IngredientDraft(id: row.id, name: row.name, amount: row.amount),
      ],
      steps: [
        for (final row in detail.steps)
          StepDraft(
            id: row.id,
            instruction: row.instruction,
            imagePath: row.imagePath,
            timerMinutes: row.timerMinutes,
          ),
      ],
      sources: [
        for (final row in detail.sources)
          SourceDraft(
            platform: row.platform,
            title: row.title,
            shareUrl: row.shareUrl,
            pageUrl: row.pageUrl,
          ),
      ],
    );
  }
}

class CookLogListItem {
  const CookLogListItem({
    required this.id,
    required this.recipeId,
    required this.recipeName,
    required this.cookedOn,
    required this.tastiness,
    required this.changes,
    required this.photoCount,
    this.coverPath,
  });

  final String id;
  final String recipeId;
  final String recipeName;
  final DateTime cookedOn;
  final int tastiness;
  final String changes;
  final int photoCount;
  final String? coverPath;
}

String dayKey(DateTime value) {
  final year = value.year.toString().padLeft(4, '0');
  final month = value.month.toString().padLeft(2, '0');
  final day = value.day.toString().padLeft(2, '0');
  return '$year-$month-$day';
}

DateTime dateFromDayKey(String value) => DateTime.parse(value);

String formatRecipeDuration(int minutes) {
  if (minutes <= 0) return '耗时未填';
  if (minutes < 60) return '$minutes 分钟';
  final hours = minutes ~/ 60;
  final rest = minutes % 60;
  if (rest == 0) return '$hours 小时';
  return '$hours 小时 $rest 分钟';
}
