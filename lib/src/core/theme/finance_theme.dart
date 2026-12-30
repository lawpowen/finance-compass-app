import 'package:flutter/material.dart';

import '../settings/app_theme_style.dart';

class FinanceThemePalette {
  const FinanceThemePalette({
    required this.seed,
    required this.background,
    required this.backgroundTop,
    required this.backgroundBottom,
    required this.surface,
    required this.surfaceAlt,
    required this.border,
    required this.cardTint,
    required this.cardBorderStrong,
    required this.textPrimary,
    required this.textMuted,
    required this.gradient,
    required this.income,
    required this.expense,
    this.warning = const Color(0xFFB45309),
    this.primaryAction,
    this.cardSurface,
    this.cardBlurSigma = 0,
    this.cardShadowColor,
    this.dockBlurSigma = 10,
    this.dockSurfaceAlpha = 0.86,
    this.dockShadowColor,
    this.donutColors,
    this.donutSeparatorColor,
    this.backgroundMiddle,
    this.glassHighlightColor,
    this.selectedSurface,
    Color? accent,
    this.monochrome = false,
  }) : accent = accent ?? seed;

  final Color seed;
  final Color background;
  final Color backgroundTop;
  final Color backgroundBottom;
  final Color surface;
  final Color surfaceAlt;
  final Color border;
  final Color cardTint;
  final Color cardBorderStrong;
  final Color textPrimary;
  final Color textMuted;
  final List<Color> gradient;
  final Color income;
  final Color expense;
  final Color warning;
  final Color? primaryAction;
  final Color? cardSurface;
  final double cardBlurSigma;
  final Color? cardShadowColor;
  final double dockBlurSigma;
  final double dockSurfaceAlpha;
  final Color? dockShadowColor;
  final List<Color>? donutColors;
  final Color? donutSeparatorColor;
  final Color? backgroundMiddle;
  final Color? glassHighlightColor;
  final Color? selectedSurface;
  final Color accent;
  final bool monochrome;

  Color get resolvedPrimaryAction =>
      primaryAction ?? (monochrome ? seed : expense);

  Color get resolvedCardSurface =>
      cardSurface ?? (monochrome ? surface : cardTint.withValues(alpha: .76));

  List<Color> get backgroundGradientColors => [
        backgroundTop,
        backgroundMiddle ?? background,
        backgroundBottom,
      ];

  FinanceThemePalette copyWith({
    Color? backgroundMiddle,
    Color? glassHighlightColor,
    Color? selectedSurface,
    Color? accent,
  }) =>
      FinanceThemePalette(
        seed: seed,
        background: background,
        backgroundTop: backgroundTop,
        backgroundBottom: backgroundBottom,
        surface: surface,
        surfaceAlt: surfaceAlt,
        border: border,
        cardTint: cardTint,
        cardBorderStrong: cardBorderStrong,
        textPrimary: textPrimary,
        textMuted: textMuted,
        gradient: gradient,
        income: income,
        expense: expense,
        warning: warning,
        primaryAction: primaryAction,
        cardSurface: cardSurface,
        cardBlurSigma: cardBlurSigma,
        cardShadowColor: cardShadowColor,
        dockBlurSigma: dockBlurSigma,
        dockSurfaceAlpha: dockSurfaceAlpha,
        dockShadowColor: dockShadowColor,
        donutColors: donutColors,
        donutSeparatorColor: donutSeparatorColor,
        backgroundMiddle: backgroundMiddle ?? this.backgroundMiddle,
        glassHighlightColor: glassHighlightColor ?? this.glassHighlightColor,
        selectedSurface: selectedSurface ?? this.selectedSurface,
        accent: accent ?? this.accent,
        monochrome: monochrome,
      );

  // Keep each palette's surfaces and foregrounds together during a theme change.
  FinanceThemePalette lerp(FinanceThemePalette other, double t) =>
      t < .5 ? this : other;
}

@immutable
class FinanceThemeTokens extends ThemeExtension<FinanceThemeTokens> {
  const FinanceThemeTokens({required this.palette});

  final FinanceThemePalette palette;

  @override
  FinanceThemeTokens copyWith({FinanceThemePalette? palette}) =>
      FinanceThemeTokens(palette: palette ?? this.palette);

  @override
  FinanceThemeTokens lerp(
    covariant ThemeExtension<FinanceThemeTokens>? other,
    double t,
  ) {
    if (other is! FinanceThemeTokens) return this;
    final resolved = palette.lerp(other.palette, t);
    return identical(resolved, palette) ? this : other;
  }
}

FinanceThemePalette financePaletteOf(BuildContext context) =>
    Theme.of(context).extension<FinanceThemeTokens>()?.palette ??
    paletteForStyle(
      Theme.of(context).brightness == Brightness.dark
          ? AppThemeStyle.abyss
          : AppThemeStyle.tide,
    );

Color financeForegroundOn(Color background) {
  final luminance = background.computeLuminance();
  final contrastWithBlack = (luminance + .05) / .05;
  final contrastWithWhite = 1.05 / (luminance + .05);
  return contrastWithBlack >= contrastWithWhite ? Colors.black : Colors.white;
}

FinanceThemePalette paletteForStyle(AppThemeStyle style) {
  const incomeColor = Color(0xFF356046);
  const expenseColor = Color(0xFFA13E48);

  switch (style) {
    case AppThemeStyle.monochrome:
      return const FinanceThemePalette(
        seed: Color(0xFF151515),
        background: Color(0xFFF7F7F4),
        backgroundTop: Color(0xFFF9F9F6),
        backgroundBottom: Color(0xFFF4F4F0),
        surface: Color(0xFFFFFFFF),
        surfaceAlt: Color(0xFFEFEEEA),
        border: Color(0xFFE0DFDA),
        cardTint: Color(0xFFFFFFFF),
        cardBorderStrong: Color(0xFFAEADA7),
        textPrimary: Color(0xFF141413),
        textMuted: Color(0xFF5A5A56),
        gradient: [Color(0xFFCDCDCD), Color(0xFFF3F3F3)],
        income: Color(0xFF1E6B47),
        expense: Color(0xFFB83227),
        warning: Color(0xFF94540F),
        primaryAction: Color(0xFF151515),
        cardSurface: Color(0xFFFFFFFF),
        cardShadowColor: Color(0x0A000000),
        dockSurfaceAlpha: 0.92,
        dockShadowColor: Color(0x17000000),
        donutColors: [
          Color(0xFFDCDCDC),
          Color(0xFFAAAAAA),
          Color(0xFF777777),
          Color(0xFF363636),
        ],
        donutSeparatorColor: Color(0xFFFFFFFF),
        monochrome: true,
      );
    case AppThemeStyle.dopamine:
      const accent = Color(0xFFBCB3EF);
      return const FinanceThemePalette(
        seed: Color(0xFF156E66),
        background: Color(0xFFFAF8F3),
        backgroundTop: Color(0xFFFAF8F3),
        backgroundBottom: Color(0xFFF2F7F5),
        surface: Color(0xFFFFFFFF),
        cardSurface: Color(0xFFFFFFFF),
        surfaceAlt: Color(0xFFEEF8F5),
        border: Color(0xFFD5E5E0),
        cardTint: Color(0xFFF5F2FC),
        cardBorderStrong: Color(0xFFA6C8BF),
        selectedSurface: Color(0xFFEAE4FA),
        textPrimary: Color(0xFF172C30),
        textMuted: Color(0xFF4C6066),
        gradient: [accent, Color(0xFFF5F2FC)],
        primaryAction: Color(0xFFF4AD79),
        income: Color(0xFF116B58),
        expense: Color(0xFFC93B2B),
        warning: Color(0xFF9A570C),
        accent: accent,
        donutColors: [
          Color(0xFF63D4C0),
          Color(0xFFF4AD79),
          accent,
          Color(0xFF78929A),
          Color(0xFF4CA89A),
        ],
        donutSeparatorColor: Color(0xFFFFFFFF),
        cardBlurSigma: 0,
        cardShadowColor: Color(0x14172C30),
        dockBlurSigma: 10,
        dockSurfaceAlpha: 0.94,
        dockShadowColor: Color(0x16172C30),
      );
    case AppThemeStyle.liquidGlass:
      const accent = Color(0xFF2B7A8C);
      return const FinanceThemePalette(
        seed: Color(0xFF175896),
        background: Color(0xFFE9EFF4),
        backgroundTop: Color(0xFFE4ECF3),
        backgroundMiddle: Color(0xFFEEF2F6),
        backgroundBottom: Color(0xFFE5ECEE),
        surface: Color(0xFFF9FBFD),
        cardSurface: Color(0xB8FFFFFF),
        surfaceAlt: Color(0xFFF1F5F8),
        border: Color(0xFFD5E0E8),
        cardTint: Color(0xFFF5F8FB),
        cardBorderStrong: Color(0xFFB3C5D4),
        selectedSurface: Color(0xFFDCE9F5),
        glassHighlightColor: Color(0xF0FFFFFF),
        textPrimary: Color(0xFF101D29),
        textMuted: Color(0xFF4B5D6D),
        gradient: [accent, Color(0xFFEAF1F7)],
        primaryAction: Color(0xFF175896),
        income: Color(0xFF146B4F),
        expense: Color(0xFFB83232),
        warning: Color(0xFF9A5A0A),
        accent: accent,
        donutColors: [
          Color(0xFF175896),
          accent,
          Color(0xFF4F759B),
          Color(0xFF6B8596),
          Color(0xFF8AA4B5),
        ],
        donutSeparatorColor: Color(0xFFF9FBFD),
        cardBlurSigma: 16,
        cardShadowColor: Color(0x140E2235),
        dockBlurSigma: 22,
        dockSurfaceAlpha: 0.62,
        dockShadowColor: Color(0x1E0E2235),
      );
    case AppThemeStyle.brushedTitanium:
      const accent = Color(0xFF4F6B82);
      return const FinanceThemePalette(
        seed: Color(0xFF1B5E9E),
        background: Color(0xFFE0E4E9),
        backgroundTop: Color(0xFFE5E9EE),
        backgroundMiddle: Color(0xFFDFE4EA),
        backgroundBottom: Color(0xFFD7DDE4),
        surface: Color(0xFFF5F7F9),
        cardSurface: Color(0xFFF5F7F9),
        surfaceAlt: Color(0xFFE9EDF2),
        border: Color(0xFFC9D1DB),
        cardTint: Color(0xFFEDF1F5),
        cardBorderStrong: Color(0xFFA7B3C2),
        selectedSurface: Color(0xFFD9E5F2),
        textPrimary: Color(0xFF17202B),
        textMuted: Color(0xFF526071),
        gradient: [Color(0xFF1B5E9E), Color(0xFFE9EDF2)],
        primaryAction: Color(0xFF1B5E9E),
        income: Color(0xFF176B52),
        expense: Color(0xFFB53737),
        warning: Color(0xFF9A5B0E),
        accent: accent,
        donutColors: [
          Color(0xFF1B5E9E),
          Color(0xFF4F6B82),
          Color(0xFF6B8194),
          Color(0xFF3E4C59),
          Color(0xFF8C9EAE),
        ],
        donutSeparatorColor: Color(0xFFF5F7F9),
        cardBlurSigma: 0,
        cardShadowColor: Color(0x1417202B),
        dockBlurSigma: 12,
        dockSurfaceAlpha: 0.94,
        dockShadowColor: Color(0x1A17202B),
      );
    case AppThemeStyle.warmEditorial:
      const accent = Color(0xFF9A6848);
      return const FinanceThemePalette(
        seed: Color(0xFFA84222),
        background: Color(0xFFF3EEE5),
        backgroundTop: Color(0xFFF6F1E9),
        backgroundMiddle: Color(0xFFF2ECE2),
        backgroundBottom: Color(0xFFECE4D8),
        surface: Color(0xFFFCF9F4),
        cardSurface: Color(0xFFFCF9F4),
        surfaceAlt: Color(0xFFEFE8DC),
        border: Color(0xFFDDD4C5),
        cardTint: Color(0xFFF6F0E6),
        cardBorderStrong: Color(0xFFC1B49F),
        selectedSurface: Color(0xFFF3DFD5),
        textPrimary: Color(0xFF241F1B),
        textMuted: Color(0xFF63594F),
        gradient: [Color(0xFFA84222), Color(0xFFF3ECE2)],
        primaryAction: Color(0xFF241F1B),
        income: Color(0xFF266246),
        expense: Color(0xFFA63623),
        warning: Color(0xFF8E520D),
        accent: accent,
        donutColors: [
          Color(0xFFC45B38),
          Color(0xFF241F1B),
          Color(0xFF7D6B5D),
          Color(0xFFB59A7C),
          Color(0xFF4B6B58),
        ],
        donutSeparatorColor: Color(0xFFFCF9F4),
        cardBlurSigma: 0,
        cardShadowColor: Color(0x12241F1B),
        dockBlurSigma: 10,
        dockSurfaceAlpha: 0.95,
        dockShadowColor: Color(0x18241F1B),
      );
    case AppThemeStyle.swissFintech:
      const accent = Color(0xFF1F7A7A);
      return const FinanceThemePalette(
        seed: Color(0xFF16508A),
        background: Color(0xFFF3F6FA),
        backgroundTop: Color(0xFFF7F9FC),
        backgroundMiddle: Color(0xFFF3F6FA),
        backgroundBottom: Color(0xFFECF1F7),
        surface: Color(0xFFFFFFFF),
        cardSurface: Color(0xFFFFFFFF),
        surfaceAlt: Color(0xFFEDF2F7),
        border: Color(0xFFD6E0EC),
        cardTint: Color(0xFFF4F8FB),
        cardBorderStrong: Color(0xFFAEBFD4),
        selectedSurface: Color(0xFFDCEAF7),
        textPrimary: Color(0xFF101D2C),
        textMuted: Color(0xFF4C6075),
        gradient: [accent, Color(0xFFEDF3F9)],
        primaryAction: Color(0xFF16508A),
        income: Color(0xFF157363),
        expense: Color(0xFFC03939),
        warning: Color(0xFF9C5D0C),
        accent: accent,
        donutColors: [
          Color(0xFF16508A),
          accent,
          Color(0xFF4A7AA8),
          Color(0xFF6B8E9B),
          Color(0xFF92ACC0),
        ],
        donutSeparatorColor: Color(0xFFFFFFFF),
        cardBlurSigma: 0,
        cardShadowColor: Color(0x12101D2C),
        dockBlurSigma: 10,
        dockSurfaceAlpha: 0.95,
        dockShadowColor: Color(0x17101D2C),
      );
    case AppThemeStyle.obsidian:
      return const FinanceThemePalette(
        seed: Color(0xFFE4E7EC),
        background: Color(0xFF0E1013),
        backgroundTop: Color(0xFF111418),
        backgroundBottom: Color(0xFF0B0D10),
        surface: Color(0xFF171A20),
        cardSurface: Color(0xFF171A20),
        surfaceAlt: Color(0xFF21262E),
        border: Color(0xFF2B313B),
        cardTint: Color(0xFF171A20),
        cardBorderStrong: Color(0xFF47505E),
        selectedSurface: Color(0xFF272D36),
        textPrimary: Color(0xFFE8EAEE),
        textMuted: Color(0xFF9EA6B2),
        gradient: [Color(0xFF2E333C), Color(0xFF171A20)],
        income: Color(0xFF56C994),
        expense: Color(0xFFF27D74),
        warning: Color(0xFFE8B04A),
        primaryAction: Color(0xFFE4E7EC),
        cardShadowColor: Color(0x38000000),
        dockSurfaceAlpha: 0.94,
        dockShadowColor: Color(0x4D000000),
        donutColors: [
          Color(0xFF4A4A4A),
          Color(0xFF707070),
          Color(0xFF9E9E9E),
          Color(0xFFD6D6D6),
        ],
        donutSeparatorColor: Color(0xFF171A20),
        monochrome: true,
      );
    case AppThemeStyle.midnightGlass:
      const accent = Color(0xFF56B4C4);
      return const FinanceThemePalette(
        seed: Color(0xFF6BAEE8),
        background: Color(0xFF0C1118),
        backgroundTop: Color(0xFF0B1017),
        backgroundMiddle: Color(0xFF101721),
        backgroundBottom: Color(0xFF0C1219),
        surface: Color(0xFF151E2A),
        cardSurface: Color(0xA616202D),
        surfaceAlt: Color(0xFF1B2736),
        border: Color(0xFF29384B),
        cardTint: Color(0xFF172230),
        cardBorderStrong: Color(0xFF3D526B),
        selectedSurface: Color(0xFF21344A),
        glassHighlightColor: Color(0x66DCE8F5),
        textPrimary: Color(0xFFECF2F8),
        textMuted: Color(0xFF97AABF),
        gradient: [accent, Color(0xFF172230)],
        primaryAction: Color(0xFF5EA4E2),
        income: Color(0xFF52C99A),
        expense: Color(0xFFE87A7A),
        warning: Color(0xFFE8B258),
        accent: accent,
        donutColors: [
          Color(0xFF5EA4E2),
          accent,
          Color(0xFF7B98B8),
          Color(0xFF5E7994),
          Color(0xFF8CB4CF),
        ],
        donutSeparatorColor: Color(0xFF151E2A),
        cardBlurSigma: 16,
        cardShadowColor: Color(0x3D02050A),
        dockBlurSigma: 22,
        dockSurfaceAlpha: 0.64,
        dockShadowColor: Color(0x4702050A),
      );
    case AppThemeStyle.swissObsidian:
      const accent = Color(0xFFD4B475);
      return const FinanceThemePalette(
        seed: accent,
        background: Color(0xFF101318),
        backgroundTop: Color(0xFF13171D),
        backgroundMiddle: Color(0xFF101318),
        backgroundBottom: Color(0xFF0C0F13),
        surface: Color(0xFF181D25),
        cardSurface: Color(0xFF181D25),
        surfaceAlt: Color(0xFF212833),
        border: Color(0xFF2D3542),
        cardTint: Color(0xFF1B2029),
        cardBorderStrong: Color(0xFF4A5464),
        selectedSurface: Color(0xFF2B271F),
        textPrimary: Color(0xFFF2EFE9),
        textMuted: Color(0xFF9EA4B0),
        gradient: [accent, Color(0xFF181D25)],
        primaryAction: accent,
        income: Color(0xFF56C28F),
        expense: Color(0xFFE87870),
        warning: Color(0xFFE5B158),
        accent: accent,
        donutColors: [
          accent,
          Color(0xFF8A95A5),
          Color(0xFF6B8E7E),
          Color(0xFF5B6573),
          Color(0xFFB39459),
        ],
        donutSeparatorColor: Color(0xFF181D25),
        cardBlurSigma: 0,
        cardShadowColor: Color(0x38000000),
        dockBlurSigma: 12,
        dockSurfaceAlpha: 0.94,
        dockShadowColor: Color(0x4D000000),
      );
    case AppThemeStyle.deepEmerald:
      const accent = Color(0xFFD9C89E);
      return const FinanceThemePalette(
        seed: Color(0xFF7CD4B2),
        background: Color(0xFF092A25),
        backgroundTop: Color(0xFF0C342E),
        backgroundMiddle: Color(0xFF0A2D27),
        backgroundBottom: Color(0xFF07221E),
        surface: Color(0xFF0F3831),
        cardSurface: Color(0xFF0F3831),
        surfaceAlt: Color(0xFF13423A),
        border: Color(0xFF225C52),
        cardTint: Color(0xFF113E36),
        cardBorderStrong: Color(0xFF397D71),
        selectedSurface: Color(0xFF1A574D),
        textPrimary: Color(0xFFF5F1E6),
        textMuted: Color(0xFFACC7C0),
        gradient: [accent, Color(0xFF0F3831)],
        primaryAction: Color(0xFFF1E8D2),
        income: Color(0xFF72D9AE),
        expense: Color(0xFFFFA08A),
        warning: Color(0xFFF2C16B),
        accent: accent,
        donutColors: [
          Color(0xFFF1E8D2),
          Color(0xFF72D9AE),
          accent,
          Color(0xFF4CA894),
          Color(0xFF8FB8AC),
        ],
        donutSeparatorColor: Color(0xFF0F3831),
        cardBlurSigma: 0,
        cardShadowColor: Color(0x38031210),
        dockBlurSigma: 12,
        dockSurfaceAlpha: 0.94,
        dockShadowColor: Color(0x4D031210),
      );
    case AppThemeStyle.mintedNavy:
      const accent = Color(0xFFCFA15A);
      return const FinanceThemePalette(
        seed: accent,
        background: Color(0xFF121C2A),
        backgroundTop: Color(0xFF162233),
        backgroundMiddle: Color(0xFF121C2A),
        backgroundBottom: Color(0xFF0E1622),
        surface: Color(0xFF1A2739),
        cardSurface: Color(0xFF1A2739),
        surfaceAlt: Color(0xFF203045),
        border: Color(0xFF2E415B),
        cardTint: Color(0xFF1E2D41),
        cardBorderStrong: Color(0xFF4A6282),
        selectedSurface: Color(0xFF2A3B52),
        textPrimary: Color(0xFFEEF1F5),
        textMuted: Color(0xFFA6B7CC),
        gradient: [accent, Color(0xFF1A2739)],
        primaryAction: accent,
        income: Color(0xFF63CEA8),
        expense: Color(0xFFF49292),
        warning: Color(0xFFEDB862),
        accent: accent,
        donutColors: [
          accent,
          Color(0xFF7FA3C7),
          Color(0xFF5DC8A2),
          Color(0xFF5E7796),
          Color(0xFFB8C4D2),
        ],
        donutSeparatorColor: Color(0xFF1A2739),
        cardBlurSigma: 0,
        cardShadowColor: Color(0x3D040912),
        dockBlurSigma: 12,
        dockSurfaceAlpha: 0.94,
        dockShadowColor: Color(0x4D040912),
      );
    case AppThemeStyle.warmNight:
      const accent = Color(0xFFD98E73);
      return const FinanceThemePalette(
        seed: Color(0xFFE5AB62),
        background: Color(0xFF14110F),
        backgroundTop: Color(0xFF171311),
        backgroundBottom: Color(0xFF110E0C),
        surface: Color(0xFF1E1916),
        cardSurface: Color(0xFF1E1916),
        surfaceAlt: Color(0xFF28221E),
        border: Color(0xFF382F29),
        cardTint: Color(0xFF241E1A),
        cardBorderStrong: Color(0xFF5A4C42),
        selectedSurface: Color(0xFF332B24),
        textPrimary: Color(0xFFF0E7DC),
        textMuted: Color(0xFFB8AA9B),
        gradient: [Color(0xFFE5AB62), Color(0xFF241E1A)],
        primaryAction: Color(0xFFE5AB62),
        income: Color(0xFF72C994),
        expense: Color(0xFFEB8475),
        warning: Color(0xFFF0B95B),
        accent: accent,
        donutColors: [
          Color(0xFFE5AB62),
          Color(0xFF72C994),
          accent,
          Color(0xFFA69888),
          Color(0xFFC8A679),
        ],
        donutSeparatorColor: Color(0xFF1E1916),
        cardBlurSigma: 0,
        cardShadowColor: Color(0x3D000000),
        dockBlurSigma: 10,
        dockSurfaceAlpha: 0.94,
        dockShadowColor: Color(0x52000000),
      );
    case AppThemeStyle.neonNight:
      const accent = Color(0xFFC5B8FF);
      return const FinanceThemePalette(
        seed: Color(0xFF5CE0C8),
        background: Color(0xFF120F1C),
        backgroundTop: Color(0xFF141020),
        backgroundBottom: Color(0xFF0E131D),
        surface: Color(0xFF1B1729),
        cardSurface: Color(0xFF1B1729),
        surfaceAlt: Color(0xFF252038),
        border: Color(0xFF342E4C),
        cardTint: Color(0xFF211C31),
        cardBorderStrong: Color(0xFF554A7B),
        selectedSurface: Color(0xFF2F2848),
        textPrimary: Color(0xFFF2EFFA),
        textMuted: Color(0xFFAEA7C7),
        gradient: [accent, Color(0xFF211C31)],
        primaryAction: Color(0xFFF5B27D),
        income: Color(0xFF5CE0C8),
        expense: Color(0xFFF5829D),
        warning: Color(0xFFF5B964),
        accent: accent,
        donutColors: [
          Color(0xFF5CE0C8),
          Color(0xFFF5B27D),
          accent,
          Color(0xFF83A4B3),
          Color(0xFFF5829D),
        ],
        donutSeparatorColor: Color(0xFF1B1729),
        cardBlurSigma: 0,
        cardShadowColor: Color(0x4005030B),
        dockBlurSigma: 10,
        dockSurfaceAlpha: 0.94,
        dockShadowColor: Color(0x5205030B),
      );
    case AppThemeStyle.tide:
      return const FinanceThemePalette(
        seed: Color(0xFF4C7269),
        background: Color(0xFFF6F8FA),
        backgroundTop: Color(0xFFFAFBFC),
        backgroundBottom: Color(0xFFF1F4F7),
        surface: Color(0xFFFCFDFE),
        surfaceAlt: Color(0xFFEEF2F6),
        border: Color(0xFFE2E7ED),
        cardTint: Color(0xFFEFF5F3),
        cardBorderStrong: Color(0xFFB8D4CE),
        textPrimary: Color(0xFF3D6058),
        textMuted: Color(0xFF5C6770),
        gradient: [Color(0xFFA8D5CC), Color(0xFFE2EDE9)],
        income: incomeColor,
        expense: expenseColor,
      );
    case AppThemeStyle.ocean:
      return const FinanceThemePalette(
        seed: Color(0xFF397388),
        background: Color(0xFFF3F7FA),
        backgroundTop: Color(0xFFF8FBFD),
        backgroundBottom: Color(0xFFEAF0F5),
        surface: Color(0xFFFBFCFE),
        surfaceAlt: Color(0xFFE8EFF5),
        border: Color(0xFFD8E2EA),
        cardTint: Color(0xFFEAF3F8),
        cardBorderStrong: Color(0xFFA3C9DA),
        textPrimary: Color(0xFF3A6A7E),
        textMuted: Color(0xFF536976),
        gradient: [Color(0xFF7BB8D4), Color(0xFFD0E6F0)],
        income: incomeColor,
        expense: expenseColor,
      );
    case AppThemeStyle.sky:
      return const FinanceThemePalette(
        seed: Color(0xFF48688F),
        background: Color(0xFFF4F6FB),
        backgroundTop: Color(0xFFFAFBFE),
        backgroundBottom: Color(0xFFECF0F8),
        surface: Color(0xFFFCFDFF),
        surfaceAlt: Color(0xFFEDF1F9),
        border: Color(0xFFDAE2EF),
        cardTint: Color(0xFFECF1FC),
        cardBorderStrong: Color(0xFFB0C6E4),
        textPrimary: Color(0xFF446387),
        textMuted: Color(0xFF55647B),
        gradient: [Color(0xFF9FC4F0), Color(0xFFDAE6F8)],
        income: incomeColor,
        expense: expenseColor,
      );
    case AppThemeStyle.ember:
      return const FinanceThemePalette(
        seed: Color(0xFF915B3E),
        background: Color(0xFFF8F6F5),
        backgroundTop: Color(0xFFFCFAF9),
        backgroundBottom: Color(0xFFF3EEEB),
        surface: Color(0xFFFEFDFC),
        surfaceAlt: Color(0xFFF5EDE6),
        border: Color(0xFFEBE0D9),
        cardTint: Color(0xFFF8EDE5),
        cardBorderStrong: Color(0xFFDDBAA0),
        textPrimary: Color(0xFF7A5E48),
        textMuted: Color(0xFF6F594B),
        gradient: [Color(0xFFF0D0BA), Color(0xFFF8EBE0)],
        income: incomeColor,
        expense: expenseColor,
      );
    case AppThemeStyle.forest:
      return const FinanceThemePalette(
        seed: Color(0xFF546D47),
        background: Color(0xFFF5F7F3),
        backgroundTop: Color(0xFFFAFBF8),
        backgroundBottom: Color(0xFFEFF3EB),
        surface: Color(0xFFFDFFFC),
        surfaceAlt: Color(0xFFEFF3E9),
        border: Color(0xFFDFE5DA),
        cardTint: Color(0xFFEFF5EA),
        cardBorderStrong: Color(0xFFB8CBAD),
        textPrimary: Color(0xFF4D6643),
        textMuted: Color(0xFF59664E),
        gradient: [Color(0xFFC0D4B2), Color(0xFFE4ECD9)],
        income: incomeColor,
        expense: expenseColor,
      );
    case AppThemeStyle.dune:
      return const FinanceThemePalette(
        seed: Color(0xFF885A32),
        background: Color(0xFFFAF5EF),
        backgroundTop: Color(0xFFFDFAF6),
        backgroundBottom: Color(0xFFF4E8DB),
        surface: Color(0xFFFFFDF9),
        surfaceAlt: Color(0xFFF5EADD),
        border: Color(0xFFEDE0D2),
        cardTint: Color(0xFFF8ECE0),
        cardBorderStrong: Color(0xFFDABB96),
        textPrimary: Color(0xFF7A5C3E),
        textMuted: Color(0xFF705844),
        gradient: [Color(0xFFE8C8A0), Color(0xFFF5E8D6)],
        income: incomeColor,
        expense: expenseColor,
      );
    case AppThemeStyle.aurora:
      return const FinanceThemePalette(
        seed: Color(0xFF6656A2),
        background: Color(0xFFF5F3FA),
        backgroundTop: Color(0xFFFAF9FE),
        backgroundBottom: Color(0xFFEEEAF6),
        surface: Color(0xFFFEFDFF),
        surfaceAlt: Color(0xFFF0EDF9),
        border: Color(0xFFE0DDF2),
        cardTint: Color(0xFFF0EDFC),
        cardBorderStrong: Color(0xFFBEB4E4),
        textPrimary: Color(0xFF5C5098),
        textMuted: Color(0xFF675C7B),
        gradient: [Color(0xFFA89EED), Color(0xFFD4CFFF)],
        income: incomeColor,
        expense: expenseColor,
      );
    case AppThemeStyle.night:
      return const FinanceThemePalette(
        seed: Color(0xFF7197D1),
        background: Color(0xFF0A0A0A),
        backgroundTop: Color(0xFF101418),
        backgroundBottom: Color(0xFF080808),
        surface: Color(0xFF1A1F2E),
        surfaceAlt: Color(0xFF141820),
        border: Color(0xFF2A2F3E),
        cardTint: Color(0xFF141820),
        cardBorderStrong: Color(0xFF2A2F3E),
        textPrimary: Color(0xFFE8E8E8),
        textMuted: Color(0xFFA0A0A0),
        gradient: [Color(0x4D4A6FA5), Color(0x1A4A6FA5)],
        income: Color(0xFF7BC89A),
        expense: Color(0xFFE8AAAA),
        warning: Color(0xFFE8A838),
      );
    case AppThemeStyle.abyss:
      return const FinanceThemePalette(
        seed: Color(0xFF58D4C4),
        background: Color(0xFF011720),
        backgroundTop: Color(0xFF00131B),
        backgroundBottom: Color(0xFF001B25),
        surface: Color(0xFF06232C),
        surfaceAlt: Color(0xFF0B2B34),
        border: Color(0xFF284149),
        cardTint: Color(0xFF06232C),
        cardBorderStrong: Color(0xFF36545C),
        textPrimary: Color(0xFFF1F3F2),
        textMuted: Color(0xFFA4AAAD),
        gradient: [Color(0x3058D4C4), Color(0x0658D4C4)],
        income: Color(0xFF58D4C4),
        expense: Color(0xFFFF7417),
        warning: Color(0xFFE8A838),
      );
    case AppThemeStyle.graphite:
      return const FinanceThemePalette(
        seed: Color(0xFFA5A5A5),
        background: Color(0xFF1A1A1A),
        backgroundTop: Color(0xFF202020),
        backgroundBottom: Color(0xFF161616),
        surface: Color(0xFF2A2A2A),
        surfaceAlt: Color(0xFF242424),
        border: Color(0xFF383838),
        cardTint: Color(0xFF242424),
        cardBorderStrong: Color(0xFF383838),
        textPrimary: Color(0xFFE0E0E0),
        textMuted: Color(0xFFA0A0A0),
        gradient: [Color(0x4D888888), Color(0x1A888888)],
        income: Color(0xFF7BC89A),
        expense: Color(0xFFE8AAAA),
        warning: Color(0xFFE8A838),
      );
    case AppThemeStyle.darkGreen:
      return const FinanceThemePalette(
        seed: Color(0xFF6CAC90),
        background: Color(0xFF0D1210),
        backgroundTop: Color(0xFF121816),
        backgroundBottom: Color(0xFF0A0E0C),
        surface: Color(0xFF1A2420),
        surfaceAlt: Color(0xFF151C18),
        border: Color(0xFF2A3830),
        cardTint: Color(0xFF151C18),
        cardBorderStrong: Color(0xFF2A3830),
        textPrimary: Color(0xFFE0E8E4),
        textMuted: Color(0xFFA0A8A4),
        gradient: [Color(0x4D4A8B6E), Color(0x1A4A8B6E)],
        income: Color(0xFF7BC89A),
        expense: Color(0xFFE8AAAA),
        warning: Color(0xFFE8A838),
      );
    case AppThemeStyle.darkWood:
      return const FinanceThemePalette(
        seed: Color(0xFFBB9574),
        background: Color(0xFF141010),
        backgroundTop: Color(0xFF1A1614),
        backgroundBottom: Color(0xFF100E0C),
        surface: Color(0xFF241E1A),
        surfaceAlt: Color(0xFF1E1814),
        border: Color(0xFF382E28),
        cardTint: Color(0xFF1E1814),
        cardBorderStrong: Color(0xFF382E28),
        textPrimary: Color(0xFFE8E0D8),
        textMuted: Color(0xFFA8A098),
        gradient: [Color(0x4DA08060), Color(0x1AA08060)],
        income: Color(0xFF7BC89A),
        expense: Color(0xFFE8AAAA),
        warning: Color(0xFFE8A838),
      );
  }
}

ThemeData buildFinanceTheme(AppThemeStyle style, {Locale? locale}) {
  final deviceLocale =
      locale ?? WidgetsBinding.instance.platformDispatcher.locale;
  final language = deviceLocale.languageCode;
  final script = deviceLocale.scriptCode;
  final isChinese = language == 'zh' || language == 'yue';
  final prefersTraditional = isChinese &&
      (script == 'Hant' ||
          (script == null &&
              (language == 'yue' ||
                  const {'TW', 'HK', 'MO'}
                      .contains(deviceLocale.countryCode))));
  final fontFamily = prefersTraditional ? 'MiSans TC' : 'MiSans';
  final fontFallback =
      prefersTraditional ? const ['MiSans'] : const ['MiSans TC'];
  final palette = paletteForStyle(style);
  final isDark = style.isDark;
  final generatedScheme = ColorScheme.fromSeed(
    seedColor: palette.seed,
    brightness: isDark ? Brightness.dark : Brightness.light,
    dynamicSchemeVariant: palette.monochrome
        ? DynamicSchemeVariant.monochrome
        : DynamicSchemeVariant.tonalSpot,
  );
  final colorScheme = generatedScheme.copyWith(
    primary: palette.seed,
    onPrimary: financeForegroundOn(palette.seed),
    secondary: palette.income,
    onSecondary: financeForegroundOn(palette.income),
    tertiary: palette.expense,
    onTertiary: financeForegroundOn(palette.expense),
    surface: palette.surface,
    onSurface: palette.textPrimary,
    outline: palette.border,
    outlineVariant: palette.border.withValues(alpha: .6),
  );
  // Liquid Glass chrome: near-opaque ice sheets (no blur over the modal
  // barrier, so text stays crisp) framed by a white specular rim.
  final glass = palette.glassHighlightColor != null;
  final glassSheetSurface = palette.surface.withValues(alpha: .96);
  final glassRim = BorderSide(
    color: Colors.white.withValues(alpha: isDark ? .20 : .85),
  );

  return ThemeData(
    useMaterial3: true,
    fontFamily: fontFamily,
    fontFamilyFallback: fontFallback,
    colorScheme: colorScheme,
    extensions: [FinanceThemeTokens(palette: palette)],
    scaffoldBackgroundColor: palette.background,
    textTheme: TextTheme(
      headlineSmall: TextStyle(
        fontSize: 24,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.4,
        color: palette.textPrimary,
      ),
      titleLarge: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.15,
        color: palette.textPrimary,
      ),
      titleMedium: TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w500,
        letterSpacing: 0,
        color: palette.textPrimary,
      ),
      titleSmall: TextStyle(
        fontSize: 13.5,
        fontWeight: FontWeight.w500,
        color: palette.textPrimary,
      ),
      bodyMedium: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w400,
        height: 1.4,
        color: palette.textPrimary,
      ),
      bodySmall: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w400,
        height: 1.35,
        color: palette.textMuted,
      ),
      labelLarge: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w500,
        letterSpacing: 0.1,
        color: palette.textMuted,
      ),
      labelSmall: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w500,
        color: palette.textMuted,
      ),
    ),
    cardTheme: CardThemeData(
      color: palette.cardTint,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: palette.cardTint,
          width: 0.5,
        ),
      ),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      foregroundColor: palette.textPrimary,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      centerTitle: false,
      titleTextStyle: TextStyle(
        fontFamily: fontFamily,
        fontFamilyFallback: fontFallback,
        color: palette.textPrimary,
        fontSize: 21,
        fontWeight: FontWeight.w700,
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: glass ? glassSheetSurface : palette.surface,
      modalBackgroundColor: glass ? glassSheetSurface : palette.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        side: glass ? glassRim : BorderSide.none,
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: glass ? glassSheetSurface : palette.surface,
      surfaceTintColor: Colors.transparent,
      shadowColor: glass ? palette.cardShadowColor : null,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: glass ? glassRim : BorderSide.none,
      ),
    ),
    dividerTheme: DividerThemeData(
      color: palette.border.withValues(alpha: 0.55),
      thickness: 0.6,
      space: 1,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: glass
          ? (isDark
              ? palette.surfaceAlt.withValues(alpha: 0.72)
              : Colors.white.withValues(alpha: 0.68))
          : palette.surfaceAlt.withValues(alpha: 0.6),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: palette.border, width: 0.8),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: palette.border, width: 0.8),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: palette.seed, width: 1.2),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: palette.resolvedPrimaryAction,
        foregroundColor: financeForegroundOn(palette.resolvedPrimaryAction),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: glass
              ? BorderSide(color: Colors.white.withValues(alpha: .22))
              : BorderSide.none,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        elevation: 0,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: palette.textPrimary,
        side: BorderSide(color: palette.border),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        backgroundColor: Colors.transparent,
        foregroundColor: palette.textPrimary,
        shape: const CircleBorder(),
        side: BorderSide.none,
      ),
    ),
    listTileTheme: ListTileThemeData(
      contentPadding: EdgeInsets.zero,
      iconColor: palette.textMuted,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: palette.surface.withValues(alpha: 0.92),
      indicatorColor: Colors.transparent,
      height: 72,
      elevation: 0,
      shadowColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      labelTextStyle: WidgetStateProperty.resolveWith((states) => TextStyle(
            fontFamily: fontFamily,
            fontFamilyFallback: fontFallback,
            color: states.contains(WidgetState.selected)
                ? palette.seed
                : palette.textMuted,
            fontSize: 11,
            fontWeight: FontWeight.w500,
          )),
      iconTheme: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return IconThemeData(
          color: selected ? palette.seed : palette.textMuted,
          size: 24,
        );
      }),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: isDark
          ? palette.surfaceAlt.withValues(alpha: 0.95)
          : palette.textPrimary.withValues(alpha: 0.88),
      contentTextStyle: TextStyle(
        fontFamily: fontFamily,
        fontFamilyFallback: fontFallback,
        color: isDark ? palette.textPrimary : Colors.white,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
  );
}
