/// The order of a glass surface's child relative to its optical pass.
enum GlassChildPaintOrder {
  /// Draw the child above the glass so the optics do not affect its pixels.
  aboveOptics,

  /// Draw the child before the glass, so the optics can affect the child.
  ///
  /// This changes the shader paint order, not the material or blur settings.
  /// When there is no shader, the regular fallback remains behind the child.
  belowOptics,
}
