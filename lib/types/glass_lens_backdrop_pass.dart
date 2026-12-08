import 'package:flutter/rendering.dart';

/// An explicit compositor pass for premium glass that samples a live backdrop.
///
/// Implement this on a custom render object when it paints glass descendants
/// into an offscreen pass that cannot be inferred from its Flutter type. It
/// supplies coordinates only; it does not create a layer or affect captured
/// backdrop textures.
abstract interface class GlassLensBackdropPass {
  /// The active pass bounds in this render object's local logical coordinates.
  ///
  /// This can be queried during paint or while compositing a retained layer.
  /// Return `null` when the pass is disabled or [descendant] paints outside it,
  /// even if that descendant still belongs to this render subtree.
  Rect? lensBackdropPassBounds(RenderObject descendant);
}
