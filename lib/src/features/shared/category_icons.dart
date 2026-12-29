import 'package:flutter/material.dart';

import '../../core/models/category.dart';

const categoryIconChoices = <String, IconData>{
  'restaurant': Icons.restaurant_outlined,
  'transport': Icons.directions_bus_outlined,
  'shopping': Icons.shopping_bag_outlined,
  'home': Icons.home_outlined,
  'salary': Icons.work_outline_rounded,
  'investment': Icons.trending_up_rounded,
  'transfer': Icons.swap_horiz_rounded,
  'other': Icons.category_outlined,
};

// The original seed categories predate stored icon keys.
const _seedIconKeys = {
  'cat_food': 'restaurant',
  'cat_transport': 'transport',
  'cat_shopping': 'shopping',
  'cat_housing': 'home',
  'cat_salary': 'salary',
  'cat_invest': 'investment',
  'cat_transfer': 'transfer',
};

IconData categoryIcon(Category? category) {
  final explicit =
      categoryIconChoices[category?.iconKey ?? _seedIconKeys[category?.id]];
  if (explicit != null) return explicit;
  final name = category?.name.trim().toLowerCase() ?? '';
  if (name.isEmpty) return Icons.category_outlined;
  if (_matchesAny(name, const ['餐', '饭', '食', '吃', '外卖', 'food', 'dining', 'meal', 'lunch', 'dinner'])) {
    return Icons.restaurant_outlined;
  }
  if (_matchesAny(name, const ['咖', '茶', '饮', '奶', '酒', 'coffee', 'drink', 'cafe', 'tea'])) {
    return Icons.local_cafe_outlined;
  }
  if (_matchesAny(name, const ['交', '车', '铁', '油', '打车', '出', 'grab', 'uber', 'transport', 'car', 'fuel', 'commute'])) {
    return Icons.directions_bus_outlined;
  }
  if (_matchesAny(name, const ['购', '衣', '鞋', '包', '美妆', 'shop', 'cloth'])) {
    return Icons.shopping_bag_outlined;
  }
  if (_matchesAny(name, const ['日用', '超市', '百货', '生活', 'daily', 'grocer'])) {
    return Icons.shopping_cart_outlined;
  }
  if (_matchesAny(name, const ['房', '租', '水电', '住', '物业', '网费', 'home', 'rent', 'hous', 'utilit'])) {
    return Icons.home_outlined;
  }
  if (_matchesAny(name, const ['运', '健身', '球', '跑', 'sport', 'gym', 'fit'])) {
    return Icons.fitness_center_rounded;
  }
  if (_matchesAny(name, const ['医', '药', '健', '护', 'care', 'health', 'med'])) {
    return Icons.medical_services_outlined;
  }
  if (_matchesAny(name, const ['娱', '影', '游', '乐', '玩', 'fun', 'movie', 'game', 'entertain'])) {
    return Icons.movie_outlined;
  }
  if (_matchesAny(name, const ['保', 'insur'])) {
    return Icons.shield_outlined;
  }
  if (_matchesAny(name, const ['礼', '人情', '家', '父母', '红', 'gift', 'family'])) {
    return Icons.card_giftcard_outlined;
  }
  if (_matchesAny(name, const ['工资', '薪', '奖', '兼职', 'salary', 'bonus', 'wage'])) {
    return Icons.work_outline_rounded;
  }
  if (_matchesAny(name, const ['投资', '理财', '股', '基金', '利息', 'invest', 'dividend'])) {
    return Icons.trending_up_rounded;
  }
  if (_matchesAny(name, const ['转', '还', 'loan', 'transfer'])) {
    return Icons.swap_horiz_rounded;
  }
  return Icons.category_outlined;
}

bool _matchesAny(String source, List<String> keywords) {
  for (final keyword in keywords) {
    if (source.contains(keyword)) return true;
  }
  return false;
}
