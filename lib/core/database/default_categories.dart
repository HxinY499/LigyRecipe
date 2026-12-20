enum RecipeCategory {
  meat('meat', '荤菜'),
  vegetable('vegetable', '素菜'),
  noodle('noodle', '面食'),
  dessert('dessert', '甜品'),
  other('other', '其他');

  const RecipeCategory(this.value, this.label);

  final String value;
  final String label;

  static RecipeCategory fromValue(String? value) =>
      RecipeCategory.values.where((item) => item.value == value).firstOrNull ??
      RecipeCategory.other;
}
