class TagSeed {
  const TagSeed(this.id, this.groupKey, this.name, this.sortOrder);

  final String id;
  final String groupKey;
  final String name;
  final int sortOrder;
}

const tagGroupCuisine = 'cuisine';
const tagGroupDiet = 'diet';
const tagGroupMeal = 'meal';
const tagGroupTrait = 'trait';

const tagGroupOrder = [
  tagGroupCuisine,
  tagGroupDiet,
  tagGroupMeal,
  tagGroupTrait,
];

String tagGroupLabel(String groupKey) => switch (groupKey) {
  tagGroupCuisine => '菜系',
  tagGroupDiet => '荤素',
  tagGroupMeal => '餐次',
  tagGroupTrait => '特点',
  _ => '其他',
};

const defaultTagSeeds = [
  TagSeed('cuisine-sichuan', tagGroupCuisine, '川菜', 0),
  TagSeed('cuisine-cantonese', tagGroupCuisine, '粤菜', 1),
  TagSeed('cuisine-shandong', tagGroupCuisine, '鲁菜', 2),
  TagSeed('cuisine-jiangsu', tagGroupCuisine, '苏菜', 3),
  TagSeed('cuisine-zhejiang', tagGroupCuisine, '浙菜', 4),
  TagSeed('cuisine-fujian', tagGroupCuisine, '闽菜', 5),
  TagSeed('cuisine-hunan', tagGroupCuisine, '湘菜', 6),
  TagSeed('cuisine-anhui', tagGroupCuisine, '徽菜', 7),
  TagSeed('cuisine-home', tagGroupCuisine, '家常', 8),
  TagSeed('cuisine-western', tagGroupCuisine, '西餐', 9),
  TagSeed('diet-meat', tagGroupDiet, '荤', 0),
  TagSeed('diet-veg', tagGroupDiet, '素', 1),
  TagSeed('diet-mixed', tagGroupDiet, '荤素搭配', 2),
  TagSeed('meal-breakfast', tagGroupMeal, '早餐', 0),
  TagSeed('meal-lunch', tagGroupMeal, '午餐', 1),
  TagSeed('meal-dinner', tagGroupMeal, '晚餐', 2),
  TagSeed('meal-snack', tagGroupMeal, '加餐', 3),
  TagSeed('trait-quick', tagGroupTrait, '快手菜', 0),
  TagSeed('trait-soup', tagGroupTrait, '汤羹', 1),
  TagSeed('trait-cold', tagGroupTrait, '凉菜', 2),
  TagSeed('trait-staple', tagGroupTrait, '主食', 3),
  TagSeed('trait-dessert', tagGroupTrait, '甜品', 4),
];
