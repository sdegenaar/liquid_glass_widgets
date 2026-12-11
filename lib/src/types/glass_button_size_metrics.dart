/// Internal single-source-of-truth dimensions for `GlassButtonSize`.
///
/// Kept under `lib/src/` so `const` constructor initializer lists on
/// `GlassButton`, `GlassButton.custom`, and `GlassIconButton` can default to
/// preset metrics without exposing duplicate `static const` scalars on the
/// public `GlassButtonSize` enum.
abstract final class GlassButtonSizeMetrics {
  /// Minimum height (and circular diameter) shared by `mini` and `small`.
  static const double compactMinHeight = 28.0;

  /// Minimum height (and circular diameter) for `medium`.
  static const double mediumMinHeight = 34.0;

  /// Minimum height (and circular diameter) for `large`.
  static const double largeMinHeight = 50.0;

  /// Default icon size shared by `mini` and `small`.
  static const double compactIconSize = 18.0;

  /// Default icon size for `medium`.
  static const double mediumIconSize = 21.0;

  /// Default icon size for `large`.
  static const double largeIconSize = 22.0;

  /// Default rounded-square icon-button corner radius for `mini` and `small`.
  static const double compactBorderRadius = 8.0;

  /// Default rounded-square icon-button corner radius for `medium`.
  static const double mediumBorderRadius = 10.0;

  /// Default rounded-square icon-button corner radius for `large`.
  static const double largeBorderRadius = 14.0;
}
