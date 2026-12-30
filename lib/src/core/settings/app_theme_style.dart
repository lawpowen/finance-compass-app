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
  brushedTitanium,
  warmEditorial,
  swissFintech,
  obsidian,
  midnightGlass,
  swissObsidian,
  deepEmerald,
  mintedNavy,
  warmNight,
  neonNight;

  static const List<AppThemeStyle> selectableStyles = [
    AppThemeStyle.monochrome,
    AppThemeStyle.dopamine,
    AppThemeStyle.liquidGlass,
    AppThemeStyle.brushedTitanium,
    AppThemeStyle.warmEditorial,
    AppThemeStyle.swissFintech,
    AppThemeStyle.obsidian,
    AppThemeStyle.midnightGlass,
    AppThemeStyle.swissObsidian,
    AppThemeStyle.deepEmerald,
    AppThemeStyle.mintedNavy,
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
        swissObsidian ||
        deepEmerald ||
        mintedNavy ||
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
        liquidGlass ||
        brushedTitanium ||
        warmEditorial ||
        swissFintech =>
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
        liquidGlass => '矿石液态玻璃',
        brushedTitanium => '钛金属仪表',
        warmEditorial => '暖陶纸感',
        swissFintech => '极简金融',
        obsidian => '暗夜极简',
        midnightGlass => '暗夜液态玻璃',
        swissObsidian => '瑞士黑金',
        deepEmerald => '翡翠深青',
        mintedNavy => '深海铸币',
        warmNight => '暖夜护眼',
        neonNight => '暗夜多巴胺',
      };

  String get description => switch (this) {
        monochrome => '暖白纸面与克制语义墨色，灰阶圆环专注数字',
        dopamine => '薄荷、杏橙与薰衣草撞色，高辨识明快卡片',
        liquidGlass => '矿石日光清透磨砂与钢蓝重点，柔和通透高可读',
        brushedTitanium => '冷银拉丝钛金属面板配钴钢蓝指针，苹果工业质感',
        warmEditorial => '亚麻米白纸感底面与暖陶橘强调色，温润克制账本风',
        swissFintech => '极净冷白背景与钢蓝/青灰双色图表，利落现代金融风',
        obsidian => '深炭墨底与低刺眼护眼语义色，灰阶圆环专注夜间阅读',
        midnightGlass => '暗夜石墨磨砂玻璃与冰蓝高光，夜间通透不刺眼',
        swissObsidian => '哑光曜石黑表盘搭配香槟金强调色，瑞士腕表私行质感',
        deepEmerald => '深松绿缎面底色配暖象牙白数字，沉稳复利财富氛围',
        mintedNavy => '深海藏蓝底面配暖银文字与铜金点缀，经典铸币徽章格调',
        warmNight => '低蓝光暖棕炭底搭配柔和琥珀与象牙文字，久看不累眼',
        neonNight => '深靛紫夜幕搭配柔亮糖果撞色，夜间也有明快活力',
        _ => '已归档主题（自动回退至黑白极简）',
      };

  /// Bundled 128px app icon preview paired with this theme style.
  String? get themeIconAsset => switch (this) {
        liquidGlass => 'assets/icons/themes/liquidGlass.png',
        brushedTitanium => 'assets/icons/themes/brushedTitanium.png',
        warmEditorial => 'assets/icons/themes/warmEditorial.png',
        swissFintech => 'assets/icons/themes/swissFintech.png',
        midnightGlass => 'assets/icons/themes/midnightGlass.png',
        swissObsidian => 'assets/icons/themes/swissObsidian.png',
        deepEmerald => 'assets/icons/themes/deepEmerald.png',
        mintedNavy => 'assets/icons/themes/mintedNavy.png',
        _ => null,
      };

  /// Relative Web favicon path updated dynamically when switching themes.
  String get webFaviconPath => switch (this) {
        liquidGlass => 'icons/themes/liquidGlass.png',
        brushedTitanium => 'icons/themes/brushedTitanium.png',
        warmEditorial => 'icons/themes/warmEditorial.png',
        swissFintech => 'icons/themes/swissFintech.png',
        midnightGlass => 'icons/themes/midnightGlass.png',
        swissObsidian => 'icons/themes/swissObsidian.png',
        deepEmerald => 'icons/themes/deepEmerald.png',
        mintedNavy => 'icons/themes/mintedNavy.png',
        _ => 'favicon.png',
      };
}
