import 'package:flutter/cupertino.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

/// Explicit dark iOS 27 glass settings used on photography-overlaid hero
/// surfaces so they stay authentically dark even when the enclosing
/// [GlassScaffold] is in Light appearance (where its page-level
/// `InheritedLiquidGlass` carries light settings).
const LiquidGlassSettings kWanderlustDarkGlass = LiquidGlassSettings.ios27Dark;

/// Dark translucent glass used on photography card captions and heart badges
/// so cards stay luminous and cohesive over rich photos in both Light and Dark
/// appearance (matching Apple Photos / Apple TV+ editorial cards).
final LiquidGlassSettings kWanderlustCardGlass =
    LiquidGlassSettings.ios27Dark.copyWith(
  glassColor: const Color(0x40070C14),
  frostOpacity: 0.56,
);

/// Forces the dark glass + Cupertino theme for [child], so cinematic surfaces
/// (hero, detail page, booking sheet, photo card overlays) stay dark whatever
/// the app appearance.
Widget wanderlustDarkScope(BuildContext context, Widget child) {
  return GlassTheme(
    data: GlassThemeData.ios27(brightness: Brightness.dark),
    child: CupertinoTheme(
      data: CupertinoTheme.of(context).copyWith(brightness: Brightness.dark),
      child: child,
    ),
  );
}

/// Optional launch-time hero weight override (`light` / `regular` / `medium` /
/// `semibold`) for visual comparison; defaults to architectural `w400` Regular
/// on full-bleed luxury photography.
const String _kHeroWeightEnv = String.fromEnvironment('WL_HERO_WEIGHT');

FontWeight get _defaultHeroWeight => switch (_kHeroWeightEnv) {
      'light' => FontWeight.w300,
      'regular' => FontWeight.w400,
      'medium' => FontWeight.w500,
      'semibold' => FontWeight.w600,
      'bold' => FontWeight.w700,
      _ => FontWeight.w300,
    };

/// Wanderlust typography: native Apple SF Pro Display / system sans with
/// luxury editorial weight contrast — sleek, airy Light/Regular hero headlines
/// over full-bleed photography paired with crisp Semibold/Bold iOS 27 UI
/// Large Titles and tabular lining figures for prices and counters.
abstract final class WanderlustType {
  static const List<FontFeature> _lining = [FontFeature.liningFigures()];
  static const List<FontFeature> _tabularLining = [
    FontFeature.liningFigures(),
    FontFeature.tabularFigures(),
  ];

  /// Architectural luxury hero headline (used on full-bleed Hero & Detail
  /// photography) — sleek Light/Medium weight with tight negative optical
  /// tracking for refined Apple TV+ / luxury hospitality presence.
  static TextStyle heroTitle(
    double size, {
    FontWeight? weight,
    Color? color,
    double height = 1.04,
  }) {
    final effectiveWeight = weight ?? _defaultHeroWeight;
    return TextStyle(
      fontSize: size,
      fontWeight: effectiveWeight,
      height: height,
      letterSpacing: (-0.030 * size).clamp(-1.5, -0.3),
      color: color,
      fontFeatures: _lining,
    );
  }

  /// Crisp Apple-style UI display title (SF Pro Display on iOS/macOS, system
  /// sans elsewhere) with size-proportional negative tracking and tight leading.
  static TextStyle display(
    double size, {
    FontWeight weight = FontWeight.w700,
    Color? color,
    double height = 1.08,
    double? letterSpacing,
  }) {
    return TextStyle(
      fontSize: size,
      fontWeight: weight,
      height: height,
      letterSpacing: letterSpacing ?? (-0.026 * size).clamp(-1.2, -0.2),
      color: color,
      fontFeatures: _lining,
    );
  }

  /// Refined Semibold numeric price / counter style with tabular lining
  /// figures so live price transitions and counters never jitter horizontally.
  static TextStyle price(
    double size, {
    FontWeight weight = FontWeight.w600,
    Color? color,
    double height = 1.08,
  }) {
    return TextStyle(
      fontSize: size,
      fontWeight: weight,
      height: height,
      letterSpacing: (-0.022 * size).clamp(-0.9, -0.2),
      color: color,
      fontFeatures: _tabularLining,
    );
  }

  /// Small tracked-caps eyebrow label.
  static TextStyle eyebrow({Color? color, double size = 11.0}) => TextStyle(
        fontSize: size,
        fontWeight: FontWeight.w600,
        letterSpacing: 2.3,
        color: color,
      );
}

/// Deep-navy backdrop with two soft static colour glows — atmospheric luxury
/// depth without a continuously repainting animation under the glass.
class NavyBackdrop extends StatelessWidget {
  const NavyBackdrop({super.key, required this.accent});

  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF0A1929), Color(0xFF111B2B), Color(0xFF0B141F)],
              stops: [0.0, 0.5, 1.0],
            ),
          ),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: const Alignment(0.9, -0.55),
              radius: 0.9,
              colors: [accent.withValues(alpha: 0.20), const Color(0x00000000)],
            ),
          ),
        ),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: Alignment(-0.95, 0.75),
              radius: 0.85,
              colors: [Color(0x2E7B5CFF), Color(0x00000000)],
            ),
          ),
        ),
      ],
    );
  }
}

/// Warm ivory backdrop for Light appearance.
class IvoryBackdrop extends StatelessWidget {
  const IvoryBackdrop({super.key});

  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFF8F4EC), Color(0xFFEFE7D9)],
        ),
      ),
      child: SizedBox.expand(),
    );
  }
}
