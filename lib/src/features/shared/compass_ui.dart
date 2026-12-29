import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/foundation.dart' show listEquals, visibleForTesting;
import 'package:flutter/material.dart';

import '../../core/platform/web_renderer_stub.dart'
    if (dart.library.js_interop) '../../core/platform/web_renderer_web.dart';
import '../../core/theme/finance_colors.dart';
import '../../core/theme/finance_theme.dart';
import '../../core/utils/currency_formatter.dart'
    show activeBaseCurrencyCode, moneyDisplayParts;

/// Allows tests to simulate CanvasKit's software fallback.
@visibleForTesting
bool? debugOverrideCompassCpuSoftwareWeb;

/// Keep blur and shadow costs in step with the renderer used for this page.
bool get compassIsCpuSoftwareWeb =>
    debugOverrideCompassCpuSoftwareWeb ?? isSoftwareRenderer;

const compassPagePadding = EdgeInsets.fromLTRB(20, 16, 20, 28);
const compassDesktopPagePadding = EdgeInsets.fromLTRB(28, 24, 28, 32);
const compassDesktopMinWidth = 960.0;
const compassSubpageMaxWidth = 840.0;
const compassCardRadius = 18.0;
const compassGlassCardRadius = 24.0;
const compassCompactCardRadius = 16.0;
const compassControlRadius = 12.0;
const compassPillRadius = 999.0;
const compassHairline = Divider(height: 1, thickness: .7);
const compassTabularFigures = [FontFeature.tabularFigures()];

/// Scrolling cards sit on the ambient gradient. On narrow layouts only the
/// floating dock needs to sample the content passing beneath it.
bool compassUsesCardBackdropBlur(BuildContext context, double sigma) =>
    sigma > 0 &&
    !compassIsCpuSoftwareWeb &&
    MediaQuery.sizeOf(context).width >= compassDesktopMinWidth;

EdgeInsets compassScrollPadding(BuildContext context, EdgeInsets padding) =>
    padding.copyWith(
      bottom: padding.bottom + MediaQuery.paddingOf(context).bottom,
    );
bool _compassUseCurrencyCode = true;
bool _compassUseEuropeanSeparators = false;

void setCompassMoneyStyle({
  required bool useCurrencyCode,
  required bool useEuropeanSeparators,
}) {
  _compassUseCurrencyCode = useCurrencyCode;
  _compassUseEuropeanSeparators = useEuropeanSeparators;
}

final _compassThousandsSeparator = RegExp(r'\B(?=(\d{3})+(?!\d))');

String compassMoney(
  double value, {
  String? currency,
  int decimals = 2,
  bool showCurrency = true,
  bool showPositiveSign = false,
}) {
  final display = moneyDisplayParts(value, decimals: decimals);
  final sign = display.sign < 0
      ? '-'
      : showPositiveSign && display.sign > 0
          ? '+'
          : '';
  final parts = display.magnitude.split('.');
  final grouped = parts.first.replaceAllMapped(
    _compassThousandsSeparator,
    (_) => _compassUseEuropeanSeparators ? ' ' : ',',
  );
  final decimalMark = _compassUseEuropeanSeparators ? ',' : '.';
  final fraction = decimals == 0 ? '' : '$decimalMark${parts.last}';
  if (!showCurrency) return '$sign$grouped$fraction';
  final displayCurrency = currency ?? activeBaseCurrencyCode;
  final prefix = _compassUseCurrencyCode
      ? displayCurrency
      : switch (displayCurrency.toUpperCase()) {
          'MYR' => 'RM',
          'USD' => 'US\$',
          'CNY' => 'RMB',
          'TWD' => 'NT\$',
          _ => displayCurrency,
        };
  return '${sign.isEmpty ? '' : '$sign '}$prefix $grouped$fraction';
}

class CompassBackdropLayer extends StatelessWidget {
  const CompassBackdropLayer({super.key, this.child});

  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final palette = financePaletteOf(context);
    final decoration = BoxDecoration(
      gradient: LinearGradient(
        colors: palette.backgroundGradientColors,
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      ),
    );
    if (palette.glassHighlightColor == null) {
      return DecoratedBox(
        decoration: decoration,
        child: child ?? const SizedBox.expand(),
      );
    }
    final isDark = palette.background.computeLuminance() < .2;
    // The ambient blooms are static: isolate the scrolling page content in its
    // own layer so content repaints never re-rasterize the aurora picture.
    return DecoratedBox(
      decoration: decoration,
      child: CustomPaint(
        painter: _LiquidGlassAmbientPainter(isDark: isDark),
        isComplex: true,
        child: child == null
            ? const SizedBox.expand()
            : RepaintBoundary(child: child),
      ),
    );
  }
}

class _LiquidGlassAmbientPainter extends CustomPainter {
  const _LiquidGlassAmbientPainter({this.isDark = false});

  final bool isDark;

  /// Sculpted iOS-inspired liquid light orbs + silk waves so translucent glass
  /// cards visibly reveal flowing color and depth underneath.
  static const _lightBlooms = <({double dx, double dy, double r, Color color})>[
    (dx: .08, dy: .05, r: .64, color: Color(0x9E3C9DFF)),
    (dx: .94, dy: .16, r: .54, color: Color(0x8A8982FF)),
    (dx: .14, dy: .54, r: .56, color: Color(0x8824D2DA)),
    (dx: .88, dy: .78, r: .58, color: Color(0x7A4FA8FF)),
    (dx: .52, dy: .34, r: .38, color: Color(0x70FFFFFF)),
    (dx: .76, dy: .46, r: .34, color: Color(0x4EFFB8E6)),
  ];

  static const _darkBlooms = <({double dx, double dy, double r, Color color})>[
    (dx: .10, dy: .06, r: .62, color: Color(0x701B76FF)),
    (dx: .92, dy: .18, r: .54, color: Color(0x666444E8)),
    (dx: .16, dy: .58, r: .56, color: Color(0x6010B8CC)),
    (dx: .86, dy: .84, r: .58, color: Color(0x542E6DF6)),
    (dx: .54, dy: .34, r: .34, color: Color(0x289AD4FF)),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final extent = math.max(size.width, size.height);
    for (final bloom in (isDark ? _darkBlooms : _lightBlooms)) {
      final center = Offset(size.width * bloom.dx, size.height * bloom.dy);
      final radius = extent * bloom.r;
      final rect = Rect.fromCircle(center: center, radius: radius);
      final c = bloom.color;
      // Eased (gaussian-like) falloff hides 8-bit banding through the blur.
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..shader = RadialGradient(
            colors: [
              c,
              c.withValues(alpha: c.a * .66),
              c.withValues(alpha: c.a * .26),
              c.withValues(alpha: c.a * .07),
              c.withValues(alpha: 0),
            ],
            stops: const [0.0, 0.34, 0.64, 0.86, 1.0],
          ).createShader(rect),
      );
    }

    // Flowing curved silk light ribbons (pure vector paths, soft blur) that
    // sweep diagonally behind cards to make glass translucency immediately vivid.
    final ribbonBlur = MaskFilter.blur(BlurStyle.normal, extent * .055);
    final upperRibbon = Path()
      ..moveTo(-size.width * .12, size.height * .26)
      ..cubicTo(
        size.width * .28,
        size.height * .08,
        size.width * .62,
        size.height * .40,
        size.width * 1.12,
        size.height * .18,
      );
    canvas.drawPath(
      upperRibbon,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = extent * .11
        ..strokeCap = StrokeCap.round
        ..maskFilter = ribbonBlur
        ..shader = LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: isDark
              ? const [
                  Color(0x001E7BFF),
                  Color(0x4A2EA8FF),
                  Color(0x3D8A6BFF),
                  Color(0x0018C4D8),
                ]
              : const [
                  Color(0x00FFFFFF),
                  Color(0x66FFFFFF),
                  Color(0x5264C4FF),
                  Color(0x00A79BFF),
                ],
          stops: const [0.0, 0.32, 0.72, 1.0],
        ).createShader(Offset.zero & size),
    );

    final lowerRibbon = Path()
      ..moveTo(-size.width * .08, size.height * .76)
      ..cubicTo(
        size.width * .32,
        size.height * .56,
        size.width * .72,
        size.height * .88,
        size.width * 1.10,
        size.height * .64,
      );
    canvas.drawPath(
      lowerRibbon,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = extent * .10
        ..strokeCap = StrokeCap.round
        ..maskFilter = ribbonBlur
        ..shader = LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: isDark
              ? const [
                  Color(0x0010B8CC),
                  Color(0x4018D0DC),
                  Color(0x364A7DFF),
                  Color(0x006444E8),
                ]
              : const [
                  Color(0x004AD6DE),
                  Color(0x5246D4DE),
                  Color(0x58FFFFFF),
                  Color(0x0072A8FF),
                ],
          stops: const [0.0, 0.34, 0.68, 1.0],
        ).createShader(Offset.zero & size),
    );
  }

  @override
  bool shouldRepaint(_LiquidGlassAmbientPainter oldDelegate) =>
      isDark != oldDelegate.isDark;
}

class CompassBackground extends StatelessWidget {
  const CompassBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => CompassBackdropLayer(child: child);
}

/// Paints a crisp directional outer shadow that strictly excludes the exact
/// `(0, 0)` card interior via even-odd clipping so translucent glass never
/// gets muddied by its own shadow or smeared at the top edge.
Widget compassGlassOuterShadow({
  required BorderRadius borderRadius,
  required Color? shadowColor,
  required Widget child,
  double blurRadius = 14,
  Offset offset = const Offset(0, 5),
}) {
  if (shadowColor == null || compassIsCpuSoftwareWeb) return child;
  return CustomPaint(
    painter: _GlassOuterShadowPainter(
      borderRadius: borderRadius,
      shadowColor: shadowColor,
      blurRadius: blurRadius,
      offset: offset,
    ),
    child: child,
  );
}

class _GlassOuterShadowPainter extends CustomPainter {
  const _GlassOuterShadowPainter({
    required this.borderRadius,
    required this.shadowColor,
    required this.blurRadius,
    required this.offset,
  });

  final BorderRadius borderRadius;
  final Color shadowColor;
  final double blurRadius;
  final Offset offset;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = Offset.zero & size;
    final cardRRect = borderRadius.toRRect(rect);
    final pad = blurRadius * 2 + offset.distance + 6;
    final clipPath = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(rect.inflate(pad))
      ..addRRect(cardRRect);
    canvas.save();
    canvas.clipPath(clipPath);
    canvas.drawRRect(
      cardRRect.shift(offset),
      Paint()
        ..color = shadowColor
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, blurRadius * 0.5),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_GlassOuterShadowPainter oldDelegate) =>
      borderRadius != oldDelegate.borderRadius ||
      shadowColor != oldDelegate.shadowColor ||
      blurRadius != oldDelegate.blurRadius ||
      offset != oldDelegate.offset;
}

/// Paints a glass rim without adding layout padding or a gesture layer.
///
/// [intensity] scales the interior sheen/caustics (0..1); use a lower value on
/// saturated fills (buttons) so white-on-colour labels keep their contrast.
Widget compassGlassHighlight({
  required Color? color,
  required BorderRadius borderRadius,
  required Widget child,
  double intensity = 1,
}) {
  if (color == null || compassIsCpuSoftwareWeb) return child;
  return CustomPaint(
    foregroundPainter: _CompassGlassHighlightPainter(
      color,
      borderRadius,
      intensity.clamp(0.0, 1.0).toDouble(),
    ),
    child: child,
  );
}

class _CompassGlassHighlightPainter extends CustomPainter {
  const _CompassGlassHighlightPainter(
    this.color,
    this.borderRadius, [
    this.intensity = 1,
  ]);

  final Color color;
  final BorderRadius borderRadius;
  final double intensity;

  Color _light(double alpha) =>
      color.withValues(alpha: (color.a * alpha).clamp(0.0, 1.0));

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 4 || size.height <= 4) return;
    final k = intensity;
    final bounds = Offset.zero & size;
    final rrect = borderRadius.toRRect(bounds);
    final isDarkRim = color.a < 0.72;

    canvas.save();
    canvas.clipRRect(rrect);

    // 1. Seamless diagonal volumetric light wash across the full glass face
    // (no abrupt horizontal top strip on tall cards).
    canvas.drawRect(
      bounds,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            _light((isDarkRim ? .11 : .18) * k),
            _light(0),
            _light(0),
            _light((isDarkRim ? .07 : .10) * k),
          ],
          stops: const [0.0, 0.34, 0.72, 1.0],
        ).createShader(bounds),
    );

    // 2. Opposite-corner internal lens refraction bounce (Apple Liquid Glass
    // focuses light through the curved body onto the far bottom-right bevel).
    final causticRadius = math.max(size.width, size.height) * .48;
    final causticCenter = Offset(size.width * .92, size.height * .98);
    canvas.drawCircle(
      causticCenter,
      causticRadius,
      Paint()
        ..shader = RadialGradient(
          colors: [
            _light((isDarkRim ? .14 : .20) * k),
            _light((isDarkRim ? .04 : .06) * k),
            _light(0),
          ],
          stops: const [0.0, 0.45, 1.0],
        ).createShader(
          Rect.fromCircle(center: causticCenter, radius: causticRadius),
        ),
    );

    // 3. Delicate inner chromatic dispersion edge (subliminal prism refraction:
    // cool glacial cyan near top-left, pearlescent iris near bottom-right).
    final prismBounds = bounds.deflate(1.4);
    canvas.drawRRect(
      borderRadius.toRRect(prismBounds),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            const Color(0xFF9EEBFF)
                .withValues(alpha: (isDarkRim ? .20 : .26) * k),
            Colors.transparent,
            Colors.transparent,
            const Color(0xFFD5C8FF)
                .withValues(alpha: (isDarkRim ? .18 : .22) * k),
          ],
          stops: const [0.0, 0.28, 0.72, 1.0],
        ).createShader(prismBounds),
    );

    // 4. Subtle bottom inner glass-thickness edge in light mode.
    if (!isDarkRim) {
      final floorRect = Rect.fromLTWH(0, size.height - 6, size.width, 6);
      canvas.drawRect(
        floorRect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.bottomCenter,
            end: Alignment.topCenter,
            colors: [
              const Color(0xFF0A3054).withValues(alpha: .06 * k),
              Colors.transparent,
            ],
          ).createShader(floorRect),
      );
    }

    canvas.restore();

    // 5. Signature iOS 26 dual-peak diagonal Fresnel specular rim:
    // razor-sharp bright catchlights at top-left & bottom-right corners with
    // quiet translucent mid-edges so the panel reads as curved crystal lens.
    final rimK = .55 + .45 * k;
    final outerBounds = bounds.deflate(0.6);
    canvas.drawRRect(
      borderRadius.toRRect(outerBounds),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.25
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            _light(1.0 * rimK),
            _light(0.36 * rimK),
            _light(0.11 * rimK),
            _light(0.14 * rimK),
            _light(0.42 * rimK),
            _light(0.86 * rimK),
          ],
          stops: const [0.0, 0.16, 0.44, 0.58, 0.84, 1.0],
        ).createShader(outerBounds),
    );
  }

  @override
  bool shouldRepaint(_CompassGlassHighlightPainter oldDelegate) =>
      color != oldDelegate.color ||
      borderRadius != oldDelegate.borderRadius ||
      intensity != oldDelegate.intensity;
}

class CompassPageHeader extends StatelessWidget {
  const CompassPageHeader({
    super.key,
    required this.title,
    this.actions = const [],
    this.subtitle,
    this.leading,
    this.centered = false,
  });

  final String title;
  final String? subtitle;
  final Widget? leading;
  final List<Widget> actions;
  final bool centered;

  @override
  Widget build(BuildContext context) {
    final titleWidget = Column(
      crossAxisAlignment:
          centered ? CrossAxisAlignment.center : CrossAxisAlignment.start,
      children: [
        Text(title, style: Theme.of(context).textTheme.headlineSmall),
        if (subtitle != null) ...[
          const SizedBox(height: 4),
          Text(subtitle!, style: Theme.of(context).textTheme.bodySmall),
        ],
      ],
    );
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 46),
      child: Row(
        crossAxisAlignment: subtitle == null
            ? CrossAxisAlignment.center
            : CrossAxisAlignment.start,
        children: [
          if (leading != null) ...[leading!, const SizedBox(width: 10)],
          if (centered) const Spacer(),
          if (centered) titleWidget else Expanded(child: titleWidget),
          if (centered) const Spacer(),
          ...actions,
        ],
      ),
    );
  }
}

/// Uniform 38x38 circular top-bar action button so header actions across
/// Dashboard, Accounts, and Reports share identical size, alignment, and glass
/// finish.
class CompassHeaderIconButton extends StatelessWidget {
  const CompassHeaderIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.iconSize = 20,
    this.semanticLabel,
    this.badgeDot = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final double iconSize;
  final String? semanticLabel;
  final bool badgeDot;

  @override
  Widget build(BuildContext context) {
    final palette = financePaletteOf(context);
    final isLiquidGlass = palette.glassHighlightColor != null;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final radius = BorderRadius.circular(999);
    final button = Stack(
      clipBehavior: Clip.none,
      children: [
        IconButton(
          tooltip: tooltip,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints.tightFor(width: 38, height: 38),
          onPressed: onPressed,
          icon: Icon(
            icon,
            size: iconSize,
            color: palette.textPrimary,
            semanticLabel: semanticLabel,
          ),
        ),
        if (badgeDot)
          Positioned(
            right: 8,
            top: 8,
            child: IgnorePointer(
              child: Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: palette.expense,
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ),
      ],
    );
    final circle = DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: isLiquidGlass
            ? Colors.white.withValues(alpha: isDark ? .12 : .56)
            : palette.surfaceAlt.withValues(alpha: .72),
        border: isLiquidGlass && !compassIsCpuSoftwareWeb
            ? null
            : Border.all(color: palette.border.withValues(alpha: .85)),
      ),
      child: SizedBox(width: 38, height: 38, child: Center(child: button)),
    );
    if (!isLiquidGlass) return circle;
    return compassGlassOuterShadow(
      borderRadius: radius,
      shadowColor: (palette.cardShadowColor ?? Colors.black12)
          .withValues(alpha: isDark ? .36 : .14),
      blurRadius: 10,
      offset: const Offset(0, 3),
      child: compassGlassHighlight(
        color: palette.glassHighlightColor,
        borderRadius: radius,
        intensity: .9,
        child: circle,
      ),
    );
  }
}

class CompassBackButton extends StatelessWidget {
  const CompassBackButton({super.key, this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
        visualDensity: VisualDensity.compact,
        style: IconButton.styleFrom(
          backgroundColor: Colors.transparent,
          side: BorderSide.none,
          padding: EdgeInsets.zero,
        ),
        onPressed: onPressed ?? () => Navigator.maybePop(context),
        icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 22),
      );
}

class CompassCard extends StatelessWidget {
  const CompassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.color,
    this.borderColor,
    this.radius = compassCardRadius,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;
  final Color? borderColor;
  final double radius;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = financePaletteOf(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cpuSoftware = compassIsCpuSoftwareWeb;
    final isLiquidGlass = palette.glassHighlightColor != null;
    final effectiveRadius = isLiquidGlass && radius == compassCardRadius
        ? compassGlassCardRadius
        : radius;
    final borderRadius = BorderRadius.circular(effectiveRadius);
    final usesBackdropBlur =
        compassUsesCardBackdropBlur(context, palette.cardBlurSigma);
    final inner = Padding(
      padding: padding,
      child: child,
    );
    final interactiveInner = onTap == null
        ? Material(
            type: MaterialType.transparency,
            borderRadius: borderRadius,
            clipBehavior: Clip.antiAlias,
            child: inner,
          )
        : Material(
            color: Colors.transparent,
            borderRadius: borderRadius,
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              borderRadius: borderRadius,
              onTap: onTap,
              child: inner,
            ),
          );
    final cardShadows = [
      if (!isLiquidGlass)
        if (palette.cardShadowColor case final shadow?)
          BoxShadow(
            color: shadow,
            blurRadius: cpuSoftware ? 0 : 10,
            offset: Offset(0, cpuSoftware ? 1 : 2),
          ),
    ];
    final glassShadowColor = isLiquidGlass && !cpuSoftware
        ? palette.cardShadowColor?.withValues(
            alpha: isDark ? .44 : .16,
          )
        : null;
    final card = DecoratedBox(
      decoration: BoxDecoration(
        color: isLiquidGlass && color == null
            ? null
            : (color ?? palette.resolvedCardSurface),
        gradient: isLiquidGlass && color == null
            ? LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: isDark
                    ? (cpuSoftware
                        ? [
                            palette.surfaceAlt.withValues(alpha: .92),
                            palette.surface.withValues(alpha: .88),
                            palette.cardTint.withValues(alpha: .90),
                          ]
                        : [
                            const Color(0xFF1D3554).withValues(alpha: .46),
                            const Color(0xFF0E1F36).withValues(alpha: .36),
                            const Color(0xFF162C47).withValues(alpha: .44),
                          ])
                    : (cpuSoftware
                        ? [
                            Colors.white.withValues(alpha: .88),
                            const Color(0xFFF3F9FF).withValues(alpha: .84),
                            Colors.white.withValues(alpha: .86),
                          ]
                        : [
                            Colors.white.withValues(alpha: .60),
                            const Color(0xFFF4FAFF).withValues(alpha: .44),
                            Colors.white.withValues(alpha: .54),
                          ]),
              )
            : null,
        borderRadius: borderRadius,
        border: isLiquidGlass && borderColor == null && !cpuSoftware
            ? null
            : Border.all(
                color: borderColor ??
                    (isLiquidGlass
                        ? Colors.white.withValues(alpha: isDark ? .20 : .78)
                        : palette.border),
                width: isLiquidGlass || palette.monochrome ? 1.0 : .8,
              ),
        boxShadow: usesBackdropBlur ? const [] : cardShadows,
      ),
      child: interactiveInner,
    );
    final highlightedCard = compassGlassHighlight(
      color: palette.glassHighlightColor,
      borderRadius: borderRadius,
      child: card,
    );
    if (usesBackdropBlur) {
      final blurred = ClipRRect(
        borderRadius: borderRadius,
        child: BackdropFilter(
          filter: ImageFilter.blur(
            sigmaX: palette.cardBlurSigma,
            sigmaY: palette.cardBlurSigma,
            tileMode: TileMode.clamp,
          ),
          child: highlightedCard,
        ),
      );
      if (glassShadowColor != null) {
        return compassGlassOuterShadow(
          borderRadius: borderRadius,
          shadowColor: glassShadowColor,
          blurRadius: 16,
          offset: const Offset(0, 6),
          child: blurred,
        );
      }
      return DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: borderRadius,
          boxShadow: cardShadows,
        ),
        child: blurred,
      );
    }
    if (glassShadowColor != null) {
      return compassGlassOuterShadow(
        borderRadius: borderRadius,
        shadowColor: glassShadowColor,
        blurRadius: 14,
        offset: const Offset(0, 5),
        child: highlightedCard,
      );
    }
    return highlightedCard;
  }
}

class CompassSectionTitle extends StatelessWidget {
  const CompassSectionTitle(this.title, {super.key, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ),
          if (trailing != null) trailing!,
        ],
      );
}

/// A compact, focusable way to read supplemental guidance on any device.
class CompassHelpButton extends StatelessWidget {
  const CompassHelpButton({
    super.key,
    required this.title,
    required this.message,
  });

  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    final palette = financePaletteOf(context);
    return IconButton(
      tooltip: '查看$title说明',
      icon: const Icon(Icons.help_outline_rounded, size: 16),
      style: IconButton.styleFrom(
        foregroundColor: palette.textMuted,
        backgroundColor: Colors.transparent,
        padding: EdgeInsets.zero,
        minimumSize: const Size.square(48),
        side: BorderSide.none,
      ),
      onPressed: () => showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          constraints: const BoxConstraints(maxWidth: 480),
          title: Text(title),
          content: Text(message),
          scrollable: true,
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('知道了'),
            ),
          ],
        ),
      ),
    );
  }
}

class CompassHelpHeading extends StatelessWidget {
  const CompassHelpHeading({
    super.key,
    required this.title,
    required this.label,
    required this.message,
  });

  final Widget title;
  final String label;
  final String message;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(child: title),
          CompassHelpButton(title: label, message: message),
        ],
      );
}

class CompassSectionLabel extends StatelessWidget {
  const CompassSectionLabel(this.text, {super.key, this.color});

  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final palette = financePaletteOf(context);
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 7),
      child: Text(
        text,
        style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: color ?? palette.seed,
              fontSize: 15,
              fontWeight: FontWeight.w500,
            ),
      ),
    );
  }
}

class CompassIconBadge extends StatelessWidget {
  const CompassIconBadge({
    super.key,
    required this.icon,
    this.color,
    this.size = 46,
    this.outlined = false,
  });

  final IconData icon;
  final Color? color;
  final double size;
  final bool outlined;

  @override
  Widget build(BuildContext context) {
    final resolvedColor = color ?? financePaletteOf(context).seed;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: outlined
            ? Colors.transparent
            : resolvedColor.withValues(alpha: .16),
        shape: BoxShape.circle,
        border: outlined
            ? Border.all(
                color: resolvedColor.withValues(alpha: .72),
                width: 1,
              )
            : null,
      ),
      alignment: Alignment.center,
      child: Icon(icon, color: resolvedColor, size: size * .52),
    );
  }
}

class CompassActionBubble extends StatelessWidget {
  const CompassActionBubble({
    super.key,
    required this.icon,
    required this.onPressed,
    this.color,
    this.foregroundColor,
    this.borderColor,
    this.heroTag,
    this.size = 56,
    this.elevation = 6,
  });

  final IconData icon;
  final VoidCallback? onPressed;
  final Color? color;
  final Color? foregroundColor;
  final Color? borderColor;
  final Object? heroTag;
  final double size;
  final double elevation;

  @override
  Widget build(BuildContext context) {
    final palette = financePaletteOf(context);
    final resolvedColor = color ?? palette.seed;
    final resolvedForeground =
        foregroundColor ?? financeForegroundOn(resolvedColor);
    final glass = palette.glassHighlightColor != null;
    final fab = FloatingActionButton(
      heroTag: heroTag,
      onPressed: onPressed,
      backgroundColor: resolvedColor,
      foregroundColor: resolvedForeground,
      elevation: glass ? 0 : elevation,
      highlightElevation: glass ? 0 : null,
      shape: glass
          ? CircleBorder(
              side: BorderSide(
                color: borderColor ??
                    Colors.white.withValues(
                      alpha: Theme.of(context).brightness == Brightness.dark
                          ? .26
                          : .7,
                    ),
              ),
            )
          : borderColor == null
              ? const CircleBorder()
              : CircleBorder(side: BorderSide(color: borderColor!)),
      child: Icon(icon, size: size * .48),
    );
    return SizedBox(
      width: size,
      height: size,
      child: glass
          ? DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: compassIsCpuSoftwareWeb || elevation <= 0
                    ? const []
                    : [
                        BoxShadow(
                          color: resolvedColor.withValues(alpha: .32),
                          blurRadius: 18,
                          spreadRadius: -3,
                          offset: const Offset(0, 7),
                        ),
                      ],
              ),
              child: compassGlassHighlight(
                color: palette.glassHighlightColor,
                borderRadius: BorderRadius.circular(size / 2),
                intensity: .7,
                child: fab,
              ),
            )
          : fab,
    );
  }
}

class CompassSettingsRow extends StatelessWidget {
  const CompassSettingsRow({
    super.key,
    required this.icon,
    required this.title,
    this.onTap,
    this.subtitle,
    this.value,
    this.color,
    this.trailing,
    this.iconSize = 25,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final String? value;
  final Color? color;
  final VoidCallback? onTap;
  final Widget? trailing;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).textTheme.bodySmall?.color;
    final resolvedColor = color ?? financePaletteOf(context).seed;
    final content = Padding(
      padding: const EdgeInsets.symmetric(vertical: 13),
      child: Row(
        children: [
          SizedBox(
            width: 38,
            child: Icon(icon, color: resolvedColor, size: iconSize),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Theme.of(context).textTheme.titleMedium),
                if (subtitle != null) ...[
                  const SizedBox(height: 4),
                  Text(subtitle!, style: Theme.of(context).textTheme.bodySmall),
                ],
              ],
            ),
          ),
          if (value != null) ...[
            const SizedBox(width: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 116),
              child: Text(
                value!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.right,
                style: TextStyle(color: muted, fontSize: 13),
              ),
            ),
          ],
          if (trailing != null) trailing!,
          if (onTap != null) ...[
            const SizedBox(width: 5),
            Icon(Icons.chevron_right_rounded, color: muted, size: 24),
          ],
        ],
      ),
    );
    if (onTap == null) return content;
    return InkWell(onTap: onTap, child: content);
  }
}

class CompassSegmentedControl extends StatelessWidget {
  const CompassSegmentedControl({
    super.key,
    required this.labels,
    required this.selectedIndex,
    required this.onChanged,
  });

  final List<String> labels;
  final int selectedIndex;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final palette = financePaletteOf(context);
    return Container(
      height: 44,
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: palette.border),
      ),
      child: Row(
        children: List.generate(labels.length, (index) {
          final selected = index == selectedIndex;
          return Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(22),
              onTap: () => onChanged(index),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: selected
                      ? palette.selectedSurface ??
                          palette.seed.withValues(alpha: .22)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(22),
                  border: selected
                      ? Border.all(
                          color: palette.seed.withValues(alpha: .32),
                        )
                      : null,
                ),
                child: Text(
                  labels[index],
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        color:
                            selected ? palette.textPrimary : palette.textMuted,
                      ),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}

class CompassPrimaryButton extends StatelessWidget {
  const CompassPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.outlined = false,
    this.color,
    this.height = 54,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool outlined;
  final Color? color;
  final double height;

  @override
  Widget build(BuildContext context) {
    final palette = financePaletteOf(context);
    final resolvedColor = color ?? palette.resolvedPrimaryAction;
    final outlineColor =
        color ?? (palette.primaryAction == null ? resolvedColor : palette.seed);
    final child = Row(
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[Icon(icon, size: 20), const SizedBox(width: 8)],
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final darkForeground = financeForegroundOn(resolvedColor) == Colors.black;
    final isLiquidGlass = palette.glassHighlightColor != null;
    final glossy = !outlined && isLiquidGlass && onPressed != null;
    final glassOutlined = outlined && isLiquidGlass && onPressed != null;
    final radius = BorderRadius.circular(isLiquidGlass ? height / 2 : 12);
    final button = outlined
        ? OutlinedButton(
            onPressed: onPressed,
            style: OutlinedButton.styleFrom(
              foregroundColor:
                  glassOutlined ? palette.textPrimary : outlineColor,
              backgroundColor: Colors.transparent,
              side: glassOutlined
                  ? BorderSide.none
                  : BorderSide(color: outlineColor),
              shape: RoundedRectangleBorder(borderRadius: radius),
            ),
            child: child,
          )
        : FilledButton(
            onPressed: onPressed,
            style: FilledButton.styleFrom(
              // Glossy mode paints the liquid fill underneath, so the
              // button itself only contributes ink, focus and semantics.
              backgroundColor: glossy ? Colors.transparent : resolvedColor,
              foregroundColor: financeForegroundOn(resolvedColor),
              shadowColor: glossy ? Colors.transparent : null,
              elevation: glossy ? 0 : null,
              shape: RoundedRectangleBorder(borderRadius: radius),
            ),
            child: child,
          );
    return SizedBox(
      height: height,
      width: double.infinity,
      child: glossy
          ? DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: radius,
                // Apple tinted Liquid Glass capsule: luminous top catchlight,
                // saturated refractive body, subtle lighter bottom bounce.
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: isDark || darkForeground
                      ? [
                          Color.lerp(resolvedColor, Colors.white, .20)!,
                          resolvedColor,
                          Color.lerp(resolvedColor, palette.accent, .18)!,
                        ]
                      : [
                          Color.lerp(resolvedColor, Colors.white, .16)!,
                          resolvedColor,
                          Color.lerp(resolvedColor, const Color(0xFF0052B4), .14)!,
                        ],
                  stops: const [0.0, 0.52, 1.0],
                ),
                boxShadow: compassIsCpuSoftwareWeb
                    ? const []
                    : [
                        BoxShadow(
                          color: resolvedColor.withValues(alpha: .36),
                          blurRadius: 18,
                          spreadRadius: -4,
                          offset: const Offset(0, 7),
                        ),
                      ],
              ),
              child: compassGlassHighlight(
                color: palette.glassHighlightColor,
                borderRadius: radius,
                intensity: .42,
                child: button,
              ),
            )
          : glassOutlined
              ? compassGlassOuterShadow(
                  borderRadius: radius,
                  shadowColor: (palette.cardShadowColor ?? Colors.black12)
                      .withValues(alpha: isDark ? .30 : .10),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: radius,
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: isDark
                            ? [
                                Colors.white.withValues(alpha: .14),
                                Colors.white.withValues(alpha: .07),
                              ]
                            : [
                                Colors.white.withValues(alpha: .64),
                                Colors.white.withValues(alpha: .40),
                              ],
                      ),
                    ),
                    child: compassGlassHighlight(
                      color: palette.glassHighlightColor,
                      borderRadius: radius,
                      intensity: .85,
                      child: button,
                    ),
                  ),
                )
              : button,
    );
  }
}

class CompassStatusBadge extends StatelessWidget {
  const CompassStatusBadge({
    super.key,
    required this.label,
    required this.color,
    this.icon,
    this.inverted = false,
  });

  final String label;
  final Color color;
  final IconData? icon;
  final bool inverted;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final foreground = inverted ? financeForegroundOn(color) : color;
    final palette = financePaletteOf(context);
    // Liquid Glass: frosted capsule with a faint tint and specular lip.
    final frosted = !inverted && palette.glassHighlightColor != null;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color:
            frosted ? null : (inverted ? color : color.withValues(alpha: .11)),
        gradient: frosted
            ? LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: isDark
                    ? [
                        Color.alphaBlend(
                          color.withValues(alpha: .14),
                          palette.surfaceAlt.withValues(alpha: .88),
                        ),
                        Color.alphaBlend(
                          color.withValues(alpha: .18),
                          palette.surface.withValues(alpha: .78),
                        ),
                      ]
                    : [
                        Color.alphaBlend(
                          color.withValues(alpha: .07),
                          Colors.white.withValues(alpha: .82),
                        ),
                        Color.alphaBlend(
                          color.withValues(alpha: .13),
                          Colors.white.withValues(alpha: .58),
                        ),
                      ],
              )
            : null,
        borderRadius: BorderRadius.circular(999),
        border: inverted
            ? null
            : Border.all(
                color: frosted
                    ? Color.alphaBlend(
                        color.withValues(alpha: .18),
                        Colors.white.withValues(alpha: isDark ? .20 : .86),
                      )
                    : color.withValues(alpha: .28),
                width: .7,
              ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: foreground),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: foreground,
                fontSize: 11,
                fontWeight: FontWeight.w600,
                height: 1.15,
                fontFeatures: compassTabularFigures,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class CompassDualProgressBar extends StatelessWidget {
  const CompassDualProgressBar({
    super.key,
    required this.actualRatio,
    this.plannedRatio = 0,
    this.alertThreshold = 0.8,
    this.height = 6,
    this.actualColor,
    this.plannedColor,
    this.trackColor,
    this.semanticsLabel,
  });

  final double actualRatio;
  final double plannedRatio;
  final double alertThreshold;
  final double height;
  final Color? actualColor;
  final Color? plannedColor;
  final Color? trackColor;
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    final palette = financePaletteOf(context);
    final safeActual =
        actualRatio.isFinite ? actualRatio.clamp(0.0, 1.0).toDouble() : 0.0;
    final safePlanned =
        plannedRatio.isFinite ? plannedRatio.clamp(0.0, 1.0).toDouble() : 0.0;
    final total = (actualRatio.isFinite ? actualRatio : 0.0) +
        (plannedRatio.isFinite ? plannedRatio : 0.0);
    final resolvedActualColor = actualColor ??
        (total > 1.0
            ? palette.expense
            : total >= alertThreshold
                ? palette.warning
                : palette.seed);
    final resolvedPlannedColor = plannedColor ?? resolvedActualColor;
    final resolvedTrackColor = trackColor ?? palette.surfaceAlt;

    final bar = SizedBox(
      width: double.infinity,
      height: height,
      child: CustomPaint(
        painter: _CompassDualProgressPainter(
          actualRatio: safeActual,
          plannedRatio: safePlanned,
          alertThreshold: alertThreshold,
          actualColor: resolvedActualColor,
          plannedColor: resolvedPlannedColor,
          trackColor: resolvedTrackColor,
          thresholdColor: palette.cardBorderStrong.withValues(alpha: .7),
        ),
      ),
    );
    if (semanticsLabel case final label?) {
      return Semantics(
        label: label,
        value: '${(total * 100).round()}%',
        excludeSemantics: true,
        child: bar,
      );
    }
    return bar;
  }
}

class _CompassDualProgressPainter extends CustomPainter {
  const _CompassDualProgressPainter({
    required this.actualRatio,
    required this.plannedRatio,
    required this.alertThreshold,
    required this.actualColor,
    required this.plannedColor,
    required this.trackColor,
    required this.thresholdColor,
  });

  final double actualRatio;
  final double plannedRatio;
  final double alertThreshold;
  final Color actualColor;
  final Color plannedColor;
  final Color trackColor;
  final Color thresholdColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    final radius = Radius.circular(size.height / 2);
    final trackRect = Offset.zero & size;
    final trackRRect = RRect.fromRectAndRadius(trackRect, radius);
    canvas.save();
    canvas.clipRRect(trackRRect);

    canvas.drawRect(trackRect, Paint()..color = trackColor);

    final actualWidth = (size.width * actualRatio).clamp(0.0, size.width);
    if (actualWidth > 0) {
      canvas.drawRect(
        Rect.fromLTWH(0, 0, actualWidth, size.height),
        Paint()..color = actualColor,
      );
    }

    final remainingWidth = size.width - actualWidth;
    final plannedWidth = (size.width * plannedRatio).clamp(0.0, remainingWidth);
    if (plannedWidth > 0) {
      final plannedRect =
          Rect.fromLTWH(actualWidth, 0, plannedWidth, size.height);
      canvas.drawRect(
        plannedRect,
        Paint()..color = plannedColor.withValues(alpha: .22),
      );
      canvas.save();
      canvas.clipRect(plannedRect);
      final stripePaint = Paint()
        ..color = plannedColor.withValues(alpha: .65)
        ..strokeWidth = 1.4;
      final step = math.max(4.0, size.height * 0.85);
      for (var x = plannedRect.left - size.height;
          x < plannedRect.right + size.height;
          x += step) {
        canvas.drawLine(
          Offset(x, size.height),
          Offset(x + size.height, 0),
          stripePaint,
        );
      }
      canvas.restore();
    }

    if (alertThreshold > 0 && alertThreshold < 1) {
      final markerX = size.width * alertThreshold;
      canvas.drawLine(
        Offset(markerX, 0),
        Offset(markerX, size.height),
        Paint()
          ..color = thresholdColor
          ..strokeWidth = 1,
      );
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _CompassDualProgressPainter oldDelegate) =>
      oldDelegate.actualRatio != actualRatio ||
      oldDelegate.plannedRatio != plannedRatio ||
      oldDelegate.alertThreshold != alertThreshold ||
      oldDelegate.actualColor != actualColor ||
      oldDelegate.plannedColor != plannedColor ||
      oldDelegate.trackColor != trackColor ||
      oldDelegate.thresholdColor != thresholdColor;
}

class CompassDistributionBar extends StatelessWidget {
  const CompassDistributionBar({
    super.key,
    required this.values,
    required this.colors,
    this.labels,
    this.height = 22,
  });

  final List<double> values;
  final List<Color> colors;
  final List<String>? labels;
  final double height;

  @override
  Widget build(BuildContext context) {
    final total = values.fold<double>(0, (sum, item) => sum + item.abs());
    return ClipRRect(
      borderRadius: BorderRadius.circular(height / 2),
      child: SizedBox(
        height: height,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: List.generate(values.length, (index) {
            final ratio =
                total == 0 ? 1 / values.length : values[index].abs() / total;
            return Expanded(
              flex: math.max(1, (ratio * 1000).round()),
              child: ColoredBox(
                color: colors[index],
                child: labels == null
                    ? const SizedBox.expand()
                    : Center(
                        child: Text(
                          labels![index],
                          style: TextStyle(
                            color: financeForegroundOn(colors[index]),
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
              ),
            );
          }),
        ),
      ),
    );
  }
}

class CompassAreaChart extends StatefulWidget {
  const CompassAreaChart({
    super.key,
    required this.values,
    this.height = 170,
    this.lineColor,
    this.markerIndex,
    this.markerColor = FinanceColors.compassOrange,
    this.labels,
    this.formatValue,
    this.showMinMaxLabels = false,
  });

  final List<double> values;
  final double height;
  final Color? lineColor;
  final int? markerIndex;
  final Color markerColor;
  final List<String>? labels;
  final String Function(double value)? formatValue;
  final bool showMinMaxLabels;

  @override
  State<CompassAreaChart> createState() => _CompassAreaChartState();
}

class _CompassAreaChartState extends State<CompassAreaChart> {
  int? _activeIndex;

  bool get _interactive =>
      widget.values.length >= 2 &&
      (widget.labels != null || widget.formatValue != null);

  void _updateFromDx(double dx, double width) {
    if (!_interactive || width <= 0 || widget.values.length < 2) return;
    final ratio = (dx / width).clamp(0.0, 1.0);
    final index = (ratio * (widget.values.length - 1))
        .round()
        .clamp(0, widget.values.length - 1);
    if (_activeIndex != index) {
      setState(() => _activeIndex = index);
    }
  }

  void _clearActive() {
    if (_activeIndex != null) {
      setState(() => _activeIndex = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = financePaletteOf(context);
    final resolvedLineColor = widget.lineColor ?? palette.seed;
    final fontFamily = DefaultTextStyle.of(context).style.fontFamily;
    return SizedBox(
      width: double.infinity,
      height: widget.height,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final paint = RepaintBoundary(
            child: CustomPaint(
              painter: _CompassAreaChartPainter(
                values: widget.values,
                lineColor: resolvedLineColor,
                markerIndex: widget.markerIndex,
                markerColor: widget.markerColor,
                activeIndex: _activeIndex,
                labels: widget.labels,
                formatValue: widget.formatValue,
                showMinMaxLabels: widget.showMinMaxLabels,
                palette: palette,
                fontFamily: fontFamily,
              ),
            ),
          );
          if (!_interactive) return paint;
          return MouseRegion(
            onHover: (event) => _updateFromDx(event.localPosition.dx, width),
            onExit: (_) => _clearActive(),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (details) =>
                  _updateFromDx(details.localPosition.dx, width),
              onHorizontalDragStart: (details) =>
                  _updateFromDx(details.localPosition.dx, width),
              onHorizontalDragUpdate: (details) =>
                  _updateFromDx(details.localPosition.dx, width),
              onHorizontalDragEnd: (_) => _clearActive(),
              onTapUp: (_) => _clearActive(),
              onTapCancel: _clearActive,
              child: paint,
            ),
          );
        },
      ),
    );
  }
}

class _CompassAreaChartPainter extends CustomPainter {
  const _CompassAreaChartPainter({
    required this.values,
    required this.lineColor,
    required this.markerIndex,
    required this.markerColor,
    required this.activeIndex,
    required this.labels,
    required this.formatValue,
    required this.showMinMaxLabels,
    required this.palette,
    this.fontFamily,
  });

  final List<double> values;
  final Color lineColor;
  final int? markerIndex;
  final Color markerColor;
  final int? activeIndex;
  final List<String>? labels;
  final String Function(double value)? formatValue;
  final bool showMinMaxLabels;
  final FinanceThemePalette palette;
  final String? fontFamily;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2 || size.width <= 0 || size.height <= 0) return;
    final minValue = values.reduce(math.min);
    final maxValue = values.reduce(math.max);
    final range = math.max(1.0, maxValue - minValue);
    final topY = size.height * .12;
    final bottomY = size.height * .84;
    Offset pointAt(int index) {
      final fraction =
          minValue == maxValue ? .5 : (values[index] - minValue) / range;
      return Offset(
        size.width * index / (values.length - 1),
        topY + (bottomY - topY) * (1 - fraction),
      );
    }

    if (showMinMaxLabels && maxValue > minValue) {
      final guidePaint = Paint()
        ..color = palette.border.withValues(alpha: .75)
        ..strokeWidth = 0.8;
      for (final y in [topY, bottomY]) {
        for (var x = 0.0; x < size.width; x += 7) {
          canvas.drawLine(
            Offset(x, y),
            Offset(math.min(x + 3.5, size.width), y),
            guidePaint,
          );
        }
      }
      if (formatValue case final format?) {
        _paintScaleLabel(
          canvas,
          size,
          format(maxValue),
          topY + 3,
        );
        _paintScaleLabel(
          canvas,
          size,
          format(minValue),
          bottomY - 14,
        );
      }
    }

    final path = Path()..moveTo(pointAt(0).dx, pointAt(0).dy);
    for (var i = 1; i < values.length; i++) {
      final previous = pointAt(i - 1);
      final current = pointAt(i);
      final midX = (previous.dx + current.dx) / 2;
      path.cubicTo(midX, previous.dy, midX, current.dy, current.dx, current.dy);
    }
    final fill = Path.from(path)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(
          colors: [
            lineColor.withValues(alpha: .28),
            lineColor.withValues(alpha: .02)
          ],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = lineColor
        ..strokeWidth = 2.2
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round,
    );
    final index = markerIndex;
    if (index != null && index >= 0 && index < values.length) {
      final point = pointAt(index);
      canvas.drawLine(
        Offset(point.dx, point.dy),
        Offset(point.dx, size.height),
        Paint()
          ..color = markerColor
          ..strokeWidth = 1
          ..style = PaintingStyle.stroke,
      );
      canvas.drawCircle(point, 6, Paint()..color = markerColor);
    }
    if (activeIndex case final hoverIndex?
        when hoverIndex >= 0 && hoverIndex < values.length) {
      final point = pointAt(hoverIndex);
      canvas.drawLine(
        Offset(point.dx, 0),
        Offset(point.dx, size.height),
        Paint()
          ..color = palette.textMuted.withValues(alpha: .45)
          ..strokeWidth = 1,
      );
      canvas.drawCircle(point, 5.5, Paint()..color = palette.surface);
      canvas.drawCircle(point, 3.8, Paint()..color = lineColor);

      final label = labels != null && hoverIndex < labels!.length
          ? labels![hoverIndex]
          : null;
      final valueText = formatValue != null
          ? formatValue!(values[hoverIndex])
          : values[hoverIndex].toStringAsFixed(0);
      final tooltipText =
          label != null && label.isNotEmpty ? '$label · $valueText' : valueText;
      final painter = TextPainter(
        text: TextSpan(
          text: tooltipText,
          style: TextStyle(
            color: financeForegroundOn(palette.textPrimary),
            fontFamily: fontFamily,
            fontSize: 11,
            fontWeight: FontWeight.w600,
            fontFeatures: compassTabularFigures,
          ),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout(maxWidth: math.max(80, size.width - 16));
      final pillWidth = painter.width + 14;
      final pillHeight = painter.height + 8;
      final dx = (point.dx - pillWidth / 2)
          .clamp(4.0, math.max(4.0, size.width - pillWidth - 4))
          .toDouble();
      final preferredY = point.dy - pillHeight - 8;
      final dy = preferredY >= 4
          ? preferredY
          : (point.dy + 10)
              .clamp(4.0, math.max(4.0, size.height - pillHeight - 4))
              .toDouble();
      final rrect = RRect.fromRectAndRadius(
        Rect.fromLTWH(dx, dy, pillWidth, pillHeight),
        const Radius.circular(8),
      );
      canvas.drawRRect(rrect, Paint()..color = palette.textPrimary);
      painter.paint(canvas, Offset(dx + 7, dy + 4));
    }
  }

  void _paintScaleLabel(
    Canvas canvas,
    Size size,
    String text,
    double y,
  ) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: palette.textMuted.withValues(alpha: .72),
          fontFamily: fontFamily,
          fontSize: 10,
          fontFeatures: compassTabularFigures,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout(maxWidth: size.width * .6);
    painter.paint(
      canvas,
      Offset(math.max(0, size.width - painter.width - 2), y),
    );
  }

  @override
  bool shouldRepaint(covariant _CompassAreaChartPainter oldDelegate) =>
      !listEquals(oldDelegate.values, values) ||
      oldDelegate.markerIndex != markerIndex ||
      oldDelegate.lineColor != lineColor ||
      oldDelegate.activeIndex != activeIndex ||
      oldDelegate.showMinMaxLabels != showMinMaxLabels ||
      oldDelegate.palette != palette ||
      oldDelegate.fontFamily != fontFamily;
}

/// Pinned bottom action bar for forms and detail workflows so primary actions
/// stay reachable without scrolling to the bottom of long forms.
class CompassStickyFooter extends StatelessWidget {
  const CompassStickyFooter({
    super.key,
    required this.child,
    this.maxWidth = compassSubpageMaxWidth,
    this.padding,
  });

  final Widget child;
  final double maxWidth;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final palette = financePaletteOf(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isLiquidGlass = palette.glassHighlightColor != null;
    final cpuSoftware = compassIsCpuSoftwareWeb;
    final sidePadding =
        math.max(16.0, (MediaQuery.sizeOf(context).width - maxWidth) / 2);
    final bar = DecoratedBox(
      decoration: BoxDecoration(
        color: isLiquidGlass
            ? null
            : palette.surface.withValues(alpha: .96),
        gradient: isLiquidGlass
            ? LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: isDark
                    ? [
                        const Color(0xFF142842).withValues(
                            alpha: cpuSoftware ? .92 : .56),
                        const Color(0xFF0A1728).withValues(
                            alpha: cpuSoftware ? .94 : .68),
                      ]
                    : [
                        Colors.white.withValues(alpha: cpuSoftware ? .90 : .58),
                        const Color(0xFFEAF4FF)
                            .withValues(alpha: cpuSoftware ? .88 : .48),
                      ],
              )
            : null,
        border: Border(
          top: BorderSide(
            color: isLiquidGlass
                ? Colors.white.withValues(alpha: isDark ? .22 : .88)
                : palette.border,
            width: isLiquidGlass ? 1.1 : .8,
          ),
        ),
        boxShadow: isLiquidGlass && !cpuSoftware
            ? [
                BoxShadow(
                  color: (palette.cardShadowColor ?? Colors.black12)
                      .withValues(alpha: isDark ? .45 : .14),
                  blurRadius: 22,
                  offset: const Offset(0, -8),
                ),
              ]
            : const [],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding:
              padding ?? EdgeInsets.fromLTRB(sidePadding, 10, sidePadding, 12),
          child: child,
        ),
      ),
    );
    if (isLiquidGlass && !cpuSoftware) {
      return ClipRect(
        child: BackdropFilter(
          filter: ImageFilter.blur(
            sigmaX: 22,
            sigmaY: 22,
            tileMode: TileMode.clamp,
          ),
          child: bar,
        ),
      );
    }
    return bar;
  }
}

/// Unified empty state block across v0.11 screens.
class CompassEmptyState extends StatelessWidget {
  const CompassEmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.action,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final palette = financePaletteOf(context);
    final textTheme = Theme.of(context).textTheme;
    return CompassCard(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CompassIconBadge(
            icon: icon,
            size: 46,
            outlined: true,
            color: palette.seed,
          ),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 6),
            Text(
              subtitle!,
              textAlign: TextAlign.center,
              style: textTheme.bodySmall,
            ),
          ],
          if (action != null) ...[
            const SizedBox(height: 14),
            action!,
          ],
        ],
      ),
    );
  }
}
