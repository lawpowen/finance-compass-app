import 'package:flutter/material.dart';

import '../../core/models/category.dart';

const categoryIconChoices = <String, IconData>{
  'restaurant': Icons.restaurant_outlined,
  'coffee': Icons.local_cafe_outlined,
  'groceries': Icons.shopping_cart_outlined,
  'shopping': Icons.shopping_bag_outlined,
  'clothing': Icons.checkroom_outlined,
  'transport': Icons.directions_bus_outlined,
  'car': Icons.directions_car_outlined,
  'travel': Icons.flight_takeoff_rounded,
  'home': Icons.home_outlined,
  'utilities': Icons.bolt_outlined,
  'phone': Icons.smartphone_outlined,
  'sport': Icons.fitness_center_rounded,
  'medical': Icons.medical_services_outlined,
  'personal_care': Icons.spa_outlined,
  'entertainment': Icons.movie_outlined,
  'gaming': Icons.sports_esports_outlined,
  'education': Icons.school_outlined,
  'pets': Icons.pets_outlined,
  'family': Icons.family_restroom_outlined,
  'gift': Icons.card_giftcard_outlined,
  'insurance': Icons.shield_outlined,
  'subscriptions': Icons.subscriptions_outlined,
  'tax': Icons.receipt_long_outlined,
  'salary': Icons.work_outline_rounded,
  'bonus': Icons.stars_outlined,
  'investment': Icons.trending_up_rounded,
  'transfer': Icons.swap_horiz_rounded,
  'other': Icons.category_outlined,
};

const categoryIconLabels = <String, String>{
  'restaurant': '餐饮',
  'coffee': '饮品',
  'groceries': '日用',
  'shopping': '购物',
  'clothing': '服饰',
  'transport': '交通',
  'car': '汽车',
  'travel': '旅行',
  'home': '住房',
  'utilities': '水电',
  'phone': '数码',
  'sport': '运动',
  'medical': '医疗',
  'personal_care': '护理',
  'entertainment': '娱乐',
  'gaming': '游戏',
  'education': '学习',
  'pets': '宠物',
  'family': '家庭',
  'gift': '礼金',
  'insurance': '保险',
  'subscriptions': '订阅',
  'tax': '税费',
  'salary': '薪资',
  'bonus': '奖金',
  'investment': '投资',
  'transfer': '转账',
  'other': '其他',
};

String categoryIconLabel(String key) => categoryIconLabels[key] ?? '其他';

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

String suggestedCategoryIconKey(Category? category) {
  final stored = category?.iconKey ?? _seedIconKeys[category?.id];
  if (stored != null && categoryIconChoices.containsKey(stored)) {
    return stored;
  }
  final name = category?.name.trim().toLowerCase() ?? '';
  if (name.isEmpty) return 'other';
  if (_matchesAny(name, const [
    '餐',
    '饭',
    '食',
    '吃',
    '外卖',
    '美食',
    'food',
    'dining',
    'meal',
    'lunch',
    'dinner',
  ])) {
    return 'restaurant';
  }
  if (_matchesAny(name, const [
    '咖',
    '茶',
    '饮',
    '奶',
    '酒',
    '甜品',
    'coffee',
    'drink',
    'cafe',
    'tea',
  ])) {
    return 'coffee';
  }
  if (_matchesAny(name, const [
    '日用',
    '超市',
    '百货',
    '生鲜',
    '生活',
    'daily',
    'grocer',
  ])) {
    return 'groceries';
  }
  if (_matchesAny(name, const [
    '衣',
    '鞋',
    '包',
    '穿搭',
    '服饰',
    'cloth',
    'fashion',
    'apparel',
  ])) {
    return 'clothing';
  }
  if (_matchesAny(name, const [
    '护理',
    '护肤',
    '理发',
    '美容',
    '美妆',
    '个护',
    'personal care',
    'spa',
    'beauty',
    'salon',
  ])) {
    return 'personal_care';
  }
  if (_matchesAny(name, const ['购', 'shop', 'mall', 'amazon', 'shopee'])) {
    return 'shopping';
  }
  if (_matchesAny(name, const [
    '油',
    '车贷',
    '泊车',
    '停车',
    '高速',
    '保养',
    '汽车',
    'car',
    'fuel',
    'parking',
    'toll',
  ])) {
    return 'car';
  }
  if (_matchesAny(name, const [
    '旅',
    '机票',
    '酒店',
    '度假',
    'travel',
    'flight',
    'hotel',
    'trip',
  ])) {
    return 'travel';
  }
  if (_matchesAny(name, const [
    '交',
    '铁',
    '公交',
    '打车',
    '通勤',
    '出行',
    'grab',
    'uber',
    'transport',
    'commute',
  ])) {
    return 'transport';
  }
  if (_matchesAny(name, const [
    '水电',
    '电费',
    '水费',
    '燃气',
    '宽带',
    '煤气',
    'utilit',
    'electric',
    'water',
  ])) {
    return 'utilities';
  }
  if (_matchesAny(name, const [
    '话费',
    '手机',
    '数码',
    '电子',
    '电脑',
    'phone',
    'mobile',
    'tech',
    'gadget',
  ])) {
    return 'phone';
  }
  if (_matchesAny(name, const [
    '房',
    '租',
    '住',
    '物业',
    '家居',
    'home',
    'rent',
    'hous',
  ])) {
    return 'home';
  }
  if (_matchesAny(name, const [
    '运',
    '健身',
    '球',
    '跑',
    '游泳',
    'sport',
    'gym',
    'fit',
  ])) {
    return 'sport';
  }
  if (_matchesAny(name, const [
    '医',
    '药',
    '健',
    '诊',
    '牙',
    'health',
    'med',
    'clinic',
    'hospital',
  ])) {
    return 'medical';
  }
  if (_matchesAny(name, const [
    '游戏',
    '电玩',
    'steam',
    'game',
    'gaming',
  ])) {
    return 'gaming';
  }
  if (_matchesAny(name, const [
    '娱',
    '影',
    '乐',
    '玩',
    '演出',
    'fun',
    'movie',
    'entertain',
  ])) {
    return 'entertainment';
  }
  if (_matchesAny(name, const [
    '学',
    '书',
    '课',
    '教育',
    '培训',
    'edu',
    'book',
    'course',
    'tuition',
  ])) {
    return 'education';
  }
  if (_matchesAny(name, const ['宠', '猫', '狗', 'pet', 'vet'])) {
    return 'pets';
  }
  if (_matchesAny(name, const [
    '家',
    '父母',
    '孝敬',
    '孩子',
    '育儿',
    'family',
    'parent',
    'kid',
  ])) {
    return 'family';
  }
  if (_matchesAny(name, const [
    '礼',
    '人情',
    '红',
    '生日',
    '聚会',
    'gift',
    'birthday',
    'social',
  ])) {
    return 'gift';
  }
  if (_matchesAny(name, const ['保', 'insur'])) {
    return 'insurance';
  }
  if (_matchesAny(name, const [
    '订阅',
    '会员',
    '云',
    'sub',
    'member',
    'netflix',
    'spotify',
  ])) {
    return 'subscriptions';
  }
  if (_matchesAny(name, const ['税', '费', '罚', 'tax', 'fee'])) {
    return 'tax';
  }
  if (_matchesAny(name, const [
    '奖',
    '副业',
    '兼职',
    '外快',
    'bonus',
    'freelance',
    'side',
  ])) {
    return 'bonus';
  }
  if (_matchesAny(name, const ['工资', '薪', 'salary', 'wage', 'payroll'])) {
    return 'salary';
  }
  if (_matchesAny(name, const [
    '投资',
    '理财',
    '股',
    '基金',
    '利息',
    '分红',
    'invest',
    'dividend',
    'stock',
  ])) {
    return 'investment';
  }
  if (_matchesAny(name, const ['转', '还', 'loan', 'transfer'])) {
    return 'transfer';
  }
  return 'other';
}

IconData categoryIcon(Category? category) =>
    categoryIconChoices[suggestedCategoryIconKey(category)] ??
    Icons.category_outlined;

bool _matchesAny(String source, List<String> keywords) {
  for (final keyword in keywords) {
    if (source.contains(keyword)) return true;
  }
  return false;
}
