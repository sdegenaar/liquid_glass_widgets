import 'package:flutter/widgets.dart';

import '../src/types/glass_button_size_metrics.dart';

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
/// UIKit unifies `.mini` and `.small` Liquid Glass buttons at `28 pt`
/// (`10 × 5 pt` content insets and `15 pt` Regular label typography) on iOS
/// 27.0; both enum values are preserved for direct parity with UIKit's
/// `UIButton.Configuration.Size`.
///
/// Presets match UIKit's **painted** capsule bounds without inflating layout or
/// hit-test geometry. When using [mini], [small] (`28 pt`), or [medium]
/// (`34 pt`) outside dense toolbars, wrap the button with outer padding if you
/// need Apple HIG's `44 × 44 pt` minimum touch target.
///
/// Use [resolvePadding] when laying out text buttons so compact presets
/// ([mini], [small], and [medium]) gain extra vertical breathing room for tall
/// scripts (such as Thai, Arabic, Devanagari, Burmese, Khmer, and Lao) without
/// inflating [large]'s already generous `15 pt` vertical insets.
enum GlassButtonSize {
  /// Compact `28 pt` button (`UIButton.Configuration.Size.mini`).
  ///
  /// Matches [small] in iOS 27.0 Liquid Glass button sizing.
  mini(
    minHeight: GlassButtonSizeMetrics.compactMinHeight,
    horizontalPadding: 10.0,
    verticalPadding: 5.0,
    fontSize: 15.0,
    letterSpacing: -0.23,
    iconSize: GlassButtonSizeMetrics.compactIconSize,
    iconButtonBorderRadius: GlassButtonSizeMetrics.compactBorderRadius,
  ),

  /// Small `28 pt` button (`UIButton.Configuration.Size.small`).
  small(
    minHeight: GlassButtonSizeMetrics.compactMinHeight,
    horizontalPadding: 10.0,
    verticalPadding: 5.0,
    fontSize: 15.0,
    letterSpacing: -0.23,
    iconSize: GlassButtonSizeMetrics.compactIconSize,
    iconButtonBorderRadius: GlassButtonSizeMetrics.compactBorderRadius,
  ),

  /// Standard `34 pt` button (`UIButton.Configuration.Size.medium`).
  ///
  /// Matches UIKit's `34.33 pt` (`20.29 pt` line height + `2 × 7 pt` inset)
  /// default Liquid Glass button height.
  medium(
    minHeight: GlassButtonSizeMetrics.mediumMinHeight,
    horizontalPadding: 12.0,
    verticalPadding: 7.0,
    fontSize: 17.0,
    letterSpacing: -0.41,
    iconSize: GlassButtonSizeMetrics.mediumIconSize,
    iconButtonBorderRadius: GlassButtonSizeMetrics.mediumBorderRadius,
  ),

  /// Large `50 pt` prominent-scale button (`UIButton.Configuration.Size.large`).
  ///
  /// Matches UIKit's `50.33 pt` (`20.29 pt` line height + `2 × 15 pt` inset)
  /// large Liquid Glass button height.
  large(
    minHeight: GlassButtonSizeMetrics.largeMinHeight,
    horizontalPadding: 20.0,
    verticalPadding: 15.0,
    fontSize: 17.0,
    letterSpacing: -0.41,
    iconSize: GlassButtonSizeMetrics.largeIconSize,
    iconButtonBorderRadius: GlassButtonSizeMetrics.largeBorderRadius,
  );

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

  /// Default label [TextStyle] matching UIKit's Liquid Glass button typography.
  ///
  /// Keeps a compact line box (`20.3 / 17.0`, matching UIKit's `17.90 pt` and
  /// `20.29 pt` label bounds) so tall-script buttons stay sleek capsules rather
  /// than expanding into circular pills; vertical tone marks and stacked
  /// diacritics paint cleanly into [resolvePadding]'s breathing room.
  TextStyle get labelStyle => TextStyle(
        fontSize: fontSize,
        fontWeight: FontWeight.w400,
        letterSpacing: letterSpacing,
        height: 20.3 / 17.0,
      );

  /// Extra vertical padding applied per edge on compact presets (`mini`,
  /// `small`, and `medium`, where [verticalPadding] is below
  /// [_tallScriptSafeVerticalPadding]) for tall-script locales.
  static const double _tallScriptExtraVerticalPadding = 2.0;

  /// Vertical edge inset threshold above which tall-script diacritics already
  /// have ample room inside the capsule without inflating height.
  static const double _tallScriptSafeVerticalPadding = 10.0;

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
  /// inset padding on compact presets.
  static bool isTallScriptLocale(Locale? locale) =>
      locale != null &&
      _tallScriptLanguages.contains(locale.languageCode.toLowerCase());

  /// Resolves directional content padding for the ambient locale in [context].
  ///
  /// Standard Latin, Cyrillic, Greek, and CJK locales receive [padding]
  /// verbatim. Tall scripts receive an extra `2 pt` top and bottom inset on
  /// compact presets ([mini], [small], and [medium]); [large] already provides
  /// `15 pt` per vertical edge and remains `50 pt` tall.
  EdgeInsetsDirectional resolvePadding(BuildContext context) {
    final needsExtraV = verticalPadding < _tallScriptSafeVerticalPadding &&
        isTallScriptLocale(Localizations.maybeLocaleOf(context));
    return EdgeInsetsDirectional.symmetric(
      horizontal: horizontalPadding,
      vertical:
          verticalPadding + (needsExtraV ? _tallScriptExtraVerticalPadding : 0),
    );
  }
}
