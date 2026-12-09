import 'package:flutter/widgets.dart';

/// Native iOS button size presets matching `UIButton.Configuration.Size` on
/// iOS 26 / iOS 27 Liquid Glass buttons.
///
/// Metrics below were measured directly against live iOS 27.0
/// (`UIButton.Configuration.glass()` and `.clearGlass()` at `3×` display
/// scale):
///
/// | Preset | [minHeight] | Padding (`H × V`) | Label | [iconSize] |
/// | :--- | :---: | :---: | :---: | :---: |
/// | [mini] | `28 pt` | `10 × 5 pt` | `15 pt` Regular | `18 pt` |
/// | [small] | `28 pt` | `10 × 5 pt` | `15 pt` Regular | `18 pt` |
/// | [medium] | `34 pt` | `12 × 7 pt` | `17 pt` Regular | `21 pt` |
/// | [large] | `50 pt` | `20 × 15 pt` | `17 pt` Regular | `22 pt` |
///
/// Note that UIKit unifies `.mini` and `.small` Liquid Glass buttons at `28 pt`
/// (`10 × 5 pt` content insets and `15 pt` Regular label typography) on iOS
/// 27.0; both enum cases are preserved for direct parity with UIKit's
/// `UIButton.Configuration.Size`.
///
/// Use [resolvePadding] when laying out text so tall scripts (such as Thai,
/// Arabic, Devanagari, Burmese, Khmer, and Lao) gain extra vertical breathing
/// room instead of clipping ascenders or diacritics.
enum GlassButtonSize {
  /// Compact `28 pt` button (`UIButton.Configuration.Size.mini`).
  ///
  /// Matches [small] in iOS 27.0 Liquid Glass button sizing.
  mini(
    minHeight: compactMinHeight,
    horizontalPadding: 10.0,
    verticalPadding: 5.0,
    fontSize: 15.0,
    letterSpacing: -0.23,
    iconSize: compactIconSize,
    iconButtonBorderRadius: compactBorderRadius,
  ),

  /// Small `28 pt` button (`UIButton.Configuration.Size.small`).
  small(
    minHeight: compactMinHeight,
    horizontalPadding: 10.0,
    verticalPadding: 5.0,
    fontSize: 15.0,
    letterSpacing: -0.23,
    iconSize: compactIconSize,
    iconButtonBorderRadius: compactBorderRadius,
  ),

  /// Standard `34 pt` button (`UIButton.Configuration.Size.medium`).
  ///
  /// Matches UIKit's `34.33 pt` (`20.29 pt` line height + `2 × 7 pt` inset)
  /// default Liquid Glass button height.
  medium(
    minHeight: mediumMinHeight,
    horizontalPadding: 12.0,
    verticalPadding: 7.0,
    fontSize: 17.0,
    letterSpacing: -0.41,
    iconSize: mediumIconSize,
    iconButtonBorderRadius: mediumBorderRadius,
  ),

  /// Large `50 pt` prominent-scale button (`UIButton.Configuration.Size.large`).
  ///
  /// Matches UIKit's `50.33 pt` (`20.29 pt` line height + `2 × 15 pt` inset)
  /// large Liquid Glass button height.
  large(
    minHeight: largeMinHeight,
    horizontalPadding: 20.0,
    verticalPadding: 15.0,
    fontSize: 17.0,
    letterSpacing: -0.41,
    iconSize: largeIconSize,
    iconButtonBorderRadius: largeBorderRadius,
  );

  /// Minimum height (in logical pixels) shared by [mini] and [small].
  static const double compactMinHeight = 28.0;

  /// Minimum height (in logical pixels) for [medium].
  static const double mediumMinHeight = 34.0;

  /// Minimum height (in logical pixels) for [large].
  static const double largeMinHeight = 50.0;

  /// Default icon size (in logical pixels) shared by [mini] and [small],
  /// matching iOS 27.0's `~19 pt` rendered SF Symbol glyph bounds.
  static const double compactIconSize = 18.0;

  /// Default icon size (in logical pixels) for [medium], matching iOS 27.0's
  /// `~21.7 pt` rendered SF Symbol glyph bounds.
  static const double mediumIconSize = 21.0;

  /// Default icon size (in logical pixels) for [large], matching iOS 27.0's
  /// `~22–23.7 pt` rendered SF Symbol glyph bounds.
  static const double largeIconSize = 22.0;

  /// Default rounded-square icon-button corner radius for [mini] and [small].
  static const double compactBorderRadius = 8.0;

  /// Default rounded-square icon-button corner radius for [medium].
  static const double mediumBorderRadius = 10.0;

  /// Default rounded-square icon-button corner radius for [large].
  static const double largeBorderRadius = 14.0;

  const GlassButtonSize({
    required this.minHeight,
    required this.horizontalPadding,
    required this.verticalPadding,
    required this.fontSize,
    required this.letterSpacing,
    required this.iconSize,
    required this.iconButtonBorderRadius,
  });

  /// Minimum height (and circular diameter for icon-only buttons) in logical
  /// pixels.
  final double minHeight;

  /// Leading and trailing content inset in logical pixels.
  final double horizontalPadding;

  /// Base top and bottom content inset in logical pixels for standard scripts.
  final double verticalPadding;

  /// Default label font size in logical pixels.
  final double fontSize;

  /// Default Apple SF Pro tracking for [fontSize].
  final double letterSpacing;

  /// Default icon point size in logical pixels.
  final double iconSize;

  /// Default corner radius when paired with a rounded-square icon button.
  final double iconButtonBorderRadius;

  /// Base directional content padding matching UIKit's `contentInsets`.
  EdgeInsetsDirectional get padding => EdgeInsetsDirectional.symmetric(
        horizontal: horizontalPadding,
        vertical: verticalPadding,
      );

  /// Default label [TextStyle] for standard (non-tall) scripts.
  ///
  /// Prefer [resolveLabelStyle] inside widget build methods so tall scripts
  /// keep their natural font line height instead of tightening to Latin metrics.
  TextStyle get labelStyle => TextStyle(
        fontSize: fontSize,
        fontWeight: FontWeight.w400,
        letterSpacing: letterSpacing,
        height: 20.3 / 17.0,
      );

  /// Resolves the default label [TextStyle] for the ambient locale in
  /// [context], omitting the tight Latin line-height multiplier on tall scripts
  /// so stacked ascenders and diacritics never clip.
  TextStyle resolveLabelStyle(BuildContext context) {
    if (isTallScriptLocale(Localizations.maybeLocaleOf(context))) {
      return TextStyle(
        fontSize: fontSize,
        fontWeight: FontWeight.w400,
        letterSpacing: letterSpacing,
      );
    }
    return labelStyle;
  }

  /// Extra vertical padding applied per edge for locales whose primary script
  /// carries tall stacked ascenders, descenders, or tone marks.
  static const double _tallScriptExtraVerticalPadding = 2.0;

  /// ISO 639-1 language codes corresponding to Flutter's tall typography
  /// script category (South/Southeast Asian and Arabic-script languages).
  static const Set<String> _tallScriptLanguages = <String>{
    'ar',
    'bn',
    'bo',
    'dz',
    'fa',
    'gu',
    'hi',
    'km',
    'kn',
    'lo',
    'ml',
    'mr',
    'my',
    'ne',
    'or',
    'pa',
    'ps',
    'si',
    'ta',
    'te',
    'th',
    'ug',
    'ur',
  };

  /// Returns whether [locale] uses a tall script requiring additional vertical
  /// inset padding.
  static bool isTallScriptLocale(Locale? locale) =>
      locale != null && _tallScriptLanguages.contains(locale.languageCode);

  /// Resolves directional content padding for the ambient locale in [context].
  ///
  /// Standard Latin, Cyrillic, Greek, and CJK locales receive [padding]
  /// verbatim; tall scripts receive an extra `2 pt` top and bottom inset so
  /// stacked diacritics remain balanced inside the capsule without clipping.
  EdgeInsetsDirectional resolvePadding(BuildContext context) {
    final extraV = isTallScriptLocale(Localizations.maybeLocaleOf(context))
        ? _tallScriptExtraVerticalPadding
        : 0.0;
    return EdgeInsetsDirectional.symmetric(
      horizontal: horizontalPadding,
      vertical: verticalPadding + extraV,
    );
  }
}
