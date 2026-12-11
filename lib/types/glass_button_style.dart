/// Visual style of a glass button.
enum GlassButtonStyle {
  /// Standard button with glass background and shape.
  ///
  /// Maps to iOS 26's `.glass` button configuration — a translucent, adaptive
  /// surface that blends with the content behind it.
  filled,

  /// Prominent button with higher-opacity glass for primary actions.
  ///
  /// Maps to iOS 26's `.prominentGlass` / `.glassProminent` button
  /// configuration — a thicker, more opaque glass surface that stands out
  /// from surrounding controls. Use for primary call-to-action buttons.
  ///
  /// Renders with increased glass thickness and reduced transparency compared
  /// to [filled], making the button visually heavier and more prominent.
  prominent,

  /// Low-frost crystal glass button for rich media, maps, and vivid backdrops.
  ///
  /// Maps to iOS 26/27's `UIButton.Configuration.clearGlass()` button
  /// configuration. Resolves its default optical parameters via
  /// `LiquidGlassSettings.clear(context)` (unless an explicit `settings`
  /// override is provided) and isolates the button onto its own layer when not
  /// nested inside a non-refracting surface so grouped frosted layers do not
  /// wash out its clarity.
  clear,

  /// Transparent button (no background shape), usable within groups.
  /// Still renders interactions (glow, stretch) and content.
  transparent,
}
