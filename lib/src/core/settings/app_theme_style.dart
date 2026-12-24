enum AppThemeStyle {
  tide,
  ocean,
  sky,
  ember,
  forest,
  dune,
  aurora,
  night,
  abyss,
  graphite,
  darkGreen,
  darkWood,
  monochrome,
  dopamine,
  liquidGlass,
  obsidian,
  midnightGlass,
  warmNight,
  neonNight;

  static const List<AppThemeStyle> selectableStyles = [
    AppThemeStyle.monochrome,
    AppThemeStyle.dopamine,
    AppThemeStyle.liquidGlass,
    AppThemeStyle.obsidian,
    AppThemeStyle.midnightGlass,
    AppThemeStyle.warmNight,
    AppThemeStyle.neonNight,
  ];

  static AppThemeStyle normalize(String? raw) => selectableStyles.firstWhere(
        (style) => style.name == raw,
        orElse: () => AppThemeStyle.monochrome,
      );

  bool get isDark => switch (this) {
        night ||
        abyss ||
        graphite ||
        darkGreen ||
        darkWood ||
        obsidian ||
        midnightGlass ||
        warmNight ||
        neonNight =>
          true,
        tide ||
        ocean ||
        sky ||
        ember ||
        forest ||
        dune ||
        aurora ||
        monochrome ||
        dopamine ||
        liquidGlass =>
          false,
      };

  String get label => switch (this) {
        tide => '潮汐',
        ocean => '海洋',
        sky => '晴空',
        ember => '余烬',
        forest => '森林',
        dune => '沙丘',
        aurora => '极光',
        night => '夜色',
        abyss => '墨绿',
        graphite => '石墨',
        darkGreen => '深林',
        darkWood => '沉木',
        monochrome => '黑白极简',
        dopamine => '多巴胺',
        liquidGlass => '苹果液态玻璃',
        obsidian => '暗夜极简',
        midnightGlass => '暗夜液态玻璃',
        warmNight => '暖夜护眼',
        neonNight => '暗夜多巴胺',
      };

  String get description => switch (this) {
        monochrome => '暖白纸面与克制语义墨色，灰阶圆环专注数字',
        dopamine => '薄荷、杏橙与薰衣草撞色，高辨识明快卡片',
        liquidGlass => '冰蓝清透质感与玻璃胶囊，柔和通透高可读',
        obsidian => '深炭墨底与低刺眼护眼语义色，灰阶圆环专注夜间阅读',
        midnightGlass => '深海午夜极光与暗色磨砂晶体质感，夜间通透不刺眼',
        warmNight => '低蓝光暖棕炭底搭配柔和琥珀与象牙文字，久看不累眼',
        neonNight => '深靛紫夜幕搭配柔亮糖果撞色，夜间也有明快活力',
        _ => '已归档主题（自动回退至黑白极简）',
      };
}
