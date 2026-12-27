import 'package:flutter/cupertino.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

/// Signature Braun / Dieter Rams accent colour presets.
abstract final class TaktAccents {
  /// Classic Braun vermilion-orange (`#E85D2A`) seen in the reference clip.
  static const Color vermilion = Color(0xFFE85D2A);

  /// Braun BN0032 / AB 1 yellow-amber second-hand signal (`#D99B00`).
  static const Color signalYellow = Color(0xFFD99B00);

  /// Swiss studio cobalt blue (`#246BFD`).
  static const Color cobalt = Color(0xFF246BFD);

  /// Alpine sage-matcha green (`#2A9D6B`).
  static const Color matcha = Color(0xFF2A9D6B);

  /// Studio rose-crimson (`#D6336C`).
  static const Color rose = Color(0xFFD6336C);

  /// Palette options for [GlassPalettePicker] in Settings and header menus.
  static const List<GlassPaletteOption<Color>> swatches = [
    GlassPaletteOption.color(
      value: vermilion,
      color: vermilion,
      semanticLabel: 'Braun Vermilion',
    ),
    GlassPaletteOption.color(
      value: signalYellow,
      color: signalYellow,
      semanticLabel: 'Signal Yellow',
    ),
    GlassPaletteOption.color(
      value: cobalt,
      color: cobalt,
      semanticLabel: 'Studio Cobalt',
    ),
    GlassPaletteOption.color(
      value: matcha,
      color: matcha,
      semanticLabel: 'Alpine Matcha',
    ),
    GlassPaletteOption.color(
      value: rose,
      color: rose,
      semanticLabel: 'Studio Rose',
    ),
  ];

  /// Human-readable label for a preset accent colour.
  static String nameOf(Color color) {
    if (color == vermilion) return 'Vermilion';
    if (color == signalYellow) return 'Signal Yellow';
    if (color == cobalt) return 'Studio Cobalt';
    if (color == matcha) return 'Alpine Matcha';
    if (color == rose) return 'Studio Rose';
    return 'Custom';
  }
}

/// Colour and typography tokens for **Takt** across Alabaster Light and
/// Braun Matte Graphite Dark appearances.
@immutable
class TaktPalette {
  const TaktPalette({
    required this.brightness,
    required this.accent,
  });

  final Brightness brightness;
  final Color accent;

  bool get isDark => brightness == Brightness.dark;

  /// Primary background canvas (warm Braun alabaster vs. matte graphite).
  Color get canvas =>
      isDark ? const Color(0xFF0E0E10) : const Color(0xFFF6F6F4);

  /// Elevated solid surface for cards and grouped controls.
  Color get surface =>
      isDark ? const Color(0xFF1A1A1E) : const Color(0xFFFFFFFF);

  /// Secondary subtle well (buttons, badges, recessed dial track).
  Color get recessed =>
      isDark ? const Color(0xFF26262B) : const Color(0xFFEBEBE8);

  /// Crisp hairline border for machined hardware framing.
  Color get hairline =>
      isDark ? const Color(0xFF2E2E34) : const Color(0xFFE4E4E0);

  /// Primary typography & active instrument ink.
  Color get ink => isDark ? const Color(0xFFF5F5F7) : const Color(0xFF111111);

  /// Secondary typography ink.
  Color get secondaryInk =>
      isDark ? const Color(0xFFA0A0A8) : const Color(0xFF6B6B70);

  /// Muted tertiary ink (inactive dial tracks, subtle metadata).
  Color get mutedInk =>
      isDark ? const Color(0xFF63636A) : const Color(0xFF9A9AA0);

  /// Inverted cutout ink (clock hands & rotary notch inside solid icon body).
  Color get knockout =>
      isDark ? const Color(0xFF111111) : const Color(0xFFFFFFFF);

  /// Subtle ghost watermark numeral (e.g. the `12` dial preview in Settings).
  Color get ghostInk =>
      isDark ? const Color(0xFF2C2C32) : const Color(0xFFC8C8CC);

  /// Tabular numeric [TextStyle] for precision clocks, timers, and card stats.
  TextStyle tabular({
    required double fontSize,
    FontWeight fontWeight = FontWeight.w400,
    Color? color,
    double? letterSpacing,
    double? height,
  }) {
    return TextStyle(
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color ?? ink,
      letterSpacing: letterSpacing ?? -0.8,
      height: height,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
  }

  /// Editorial uppercase section eyebrow style (Dieter Rams instrumentation).
  TextStyle eyebrow({Color? color}) {
    return TextStyle(
      fontSize: 11,
      fontWeight: FontWeight.w600,
      letterSpacing: 1.2,
      color: color ?? secondaryInk,
    );
  }
}

/// Colour pair for a pastel bento card in Light and Dark appearances.
@immutable
class TaktCardTone {
  const TaktCardTone({
    required this.id,
    required this.name,
    required this.lightFill,
    required this.darkFill,
    required this.lightGlyph,
    required this.darkGlyph,
  });

  final String id;
  final String name;
  final Color lightFill;
  final Color darkFill;
  final Color lightGlyph;
  final Color darkGlyph;

  Color fill(bool isDark) => isDark ? darkFill : lightFill;
  Color glyph(bool isDark) => isDark ? darkGlyph : lightGlyph;

  /// Signature blush-pink dumbbell card seen in the reference clip.
  static const TaktCardTone blush = TaktCardTone(
    id: 'blush',
    name: 'Blush',
    lightFill: Color(0xFFFCE6EC),
    darkFill: Color(0xFF2D1B22),
    lightGlyph: Color(0xFFC2255C),
    darkGlyph: Color(0xFFFF6B9D),
  );

  /// Warm butter-cream card positioned right next to the dumbbell card.
  static const TaktCardTone butter = TaktCardTone(
    id: 'butter',
    name: 'Butter',
    lightFill: Color(0xFFFDF3D6),
    darkFill: Color(0xFF2B2416),
    lightGlyph: Color(0xFFB87B14),
    darkGlyph: Color(0xFFFFC95C),
  );

  /// Cool alpine sage card for endurance / Zone 2 runs.
  static const TaktCardTone sage = TaktCardTone(
    id: 'sage',
    name: 'Sage',
    lightFill: Color(0xFFE4F4EA),
    darkFill: Color(0xFF172920),
    lightGlyph: Color(0xFF1F7A4C),
    darkGlyph: Color(0xFF5CD695),
  );

  /// Crisp ice-blue card for HIIT / sprints.
  static const TaktCardTone sky = TaktCardTone(
    id: 'sky',
    name: 'Sky',
    lightFill: Color(0xFFE5F0FD),
    darkFill: Color(0xFF162333),
    lightGlyph: Color(0xFF1D62C6),
    darkGlyph: Color(0xFF6BA8FF),
  );

  /// Warm apricot-coral card for mobility & core blocks.
  static const TaktCardTone coral = TaktCardTone(
    id: 'coral',
    name: 'Coral',
    lightFill: Color(0xFFFEEAE2),
    darkFill: Color(0xFF301E19),
    lightGlyph: Color(0xFFD44A1A),
    darkGlyph: Color(0xFFFF8860),
  );

  /// Quiet studio lavender card for breathwork & recovery.
  static const TaktCardTone lavender = TaktCardTone(
    id: 'lavender',
    name: 'Lavender',
    lightFill: Color(0xFFEEEAFD),
    darkFill: Color(0xFF221D33),
    lightGlyph: Color(0xFF5F46C4),
    darkGlyph: Color(0xFFA792FF),
  );

  static const List<TaktCardTone> all = [
    blush,
    butter,
    sage,
    sky,
    coral,
    lavender,
  ];
}
