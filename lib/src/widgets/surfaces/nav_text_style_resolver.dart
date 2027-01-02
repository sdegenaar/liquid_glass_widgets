import 'package:flutter/cupertino.dart';

/// Resolves an Apple navigation-chrome [TextStyle] from [themeStyle] while
/// backfilling any omitted properties from [stock] — even when [themeStyle]
/// sets `inherit: false` (which causes [TextStyle.merge] to return
/// [themeStyle] verbatim and drop stock Cupertino metrics or font family).
///
/// Always returns a style with `inherit: false` so enclosing `Scaffold.body`
/// [DefaultTextStyle]s (such as a custom body font) never leak into navigation
/// chrome. Explicit overrides ([fontSizeOverride], [fontWeightOverride],
/// [letterSpacingOverride], [colorOverride]) win over both [themeStyle] and
/// [stock]; when [colorOverride] is non-null it also clears any `foreground`
/// [Paint] on [themeStyle] so the explicit colour takes effect.
TextStyle resolveCupertinoChromeTextStyle(
  BuildContext context, {
  required TextStyle stock,
  required TextStyle themeStyle,
  double? fontSizeOverride,
  FontWeight? fontWeightOverride,
  double? letterSpacingOverride,
  Color? colorOverride,
  double? defaultHeight,
}) {
  final Color? effectiveColor;
  final Paint? effectiveForeground;
  if (colorOverride != null) {
    effectiveColor = CupertinoDynamicColor.resolve(colorOverride, context);
    effectiveForeground = null;
  } else if (themeStyle.foreground != null) {
    effectiveColor = null;
    effectiveForeground = themeStyle.foreground;
  } else {
    effectiveColor = CupertinoDynamicColor.resolve(
      themeStyle.color ?? stock.color ?? CupertinoColors.label,
      context,
    );
    effectiveForeground = null;
  }

  final Color? effectiveBackgroundColor;
  final Paint? effectiveBackground;
  if (themeStyle.background != null) {
    effectiveBackgroundColor = null;
    effectiveBackground = themeStyle.background;
  } else {
    effectiveBackgroundColor = CupertinoDynamicColor.maybeResolve(
      themeStyle.backgroundColor ?? stock.backgroundColor,
      context,
    );
    effectiveBackground = null;
  }

  return TextStyle(
    inherit: false,
    color: effectiveColor,
    backgroundColor: effectiveBackgroundColor,
    fontSize: fontSizeOverride ?? themeStyle.fontSize ?? stock.fontSize,
    fontWeight: fontWeightOverride ?? themeStyle.fontWeight ?? stock.fontWeight,
    fontStyle: themeStyle.fontStyle ?? stock.fontStyle,
    letterSpacing: letterSpacingOverride ??
        themeStyle.letterSpacing ??
        stock.letterSpacing,
    wordSpacing: themeStyle.wordSpacing ?? stock.wordSpacing,
    textBaseline: themeStyle.textBaseline ?? stock.textBaseline,
    height: themeStyle.height ?? stock.height ?? defaultHeight,
    leadingDistribution:
        themeStyle.leadingDistribution ?? stock.leadingDistribution,
    locale: themeStyle.locale ?? stock.locale,
    foreground: effectiveForeground,
    background: effectiveBackground,
    shadows: themeStyle.shadows ?? stock.shadows,
    fontFeatures: themeStyle.fontFeatures ?? stock.fontFeatures,
    fontVariations: themeStyle.fontVariations ?? stock.fontVariations,
    decoration: themeStyle.decoration ?? stock.decoration,
    decorationColor: CupertinoDynamicColor.maybeResolve(
      themeStyle.decorationColor ?? stock.decorationColor,
      context,
    ),
    decorationStyle: themeStyle.decorationStyle ?? stock.decorationStyle,
    decorationThickness:
        themeStyle.decorationThickness ?? stock.decorationThickness,
    fontFamily: themeStyle.fontFamily ?? stock.fontFamily,
    fontFamilyFallback:
        themeStyle.fontFamilyFallback ?? stock.fontFamilyFallback,
    overflow: themeStyle.overflow ?? stock.overflow,
  );
}
