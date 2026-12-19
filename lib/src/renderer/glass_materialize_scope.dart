import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../engine/liquid_glass_settings.dart';

/// Threads a materialize transition's per-frame state to the glass surfaces
/// below it, so they dissolve through the shader's own uniforms instead of
/// layer opacity.
///
/// An ancestor [Opacity] or [ImageFiltered] cannot fade glass: a backdrop
/// pass renders fully or not at all, so the glass pops while its child fades
/// (the same Impeller limitation [ProgressiveBlur] documents for ShaderMask).
/// Every uniform upload already reads the `effective*` getters on
/// [LiquidGlassSettings], which scale by [LiquidGlassSettings.visibility] —
/// at zero the refraction warp lerps to identity and the render object skips
/// the pass entirely. That is the legal fade channel, and this scope is how a
/// transition widget reaches it for every surface in its subtree at once.
///
/// Two channels ride on the scope:
///
/// * **Glass** — [glassProgress] scales `visibility`, the single input every
///   shader uniform and every widget-level decoration reads through its own
///   `effective*` getter. The configured blur is left alone: the shader
///   multiplies it by visibility, so a dissolving surface stops blurring its
///   backdrop as it goes. Driving the blur *up* to keep the surface looking
///   frosty smears whatever is behind a shape nobody can see any more.
/// * **Content** — [contentOpacity] and [contentSigma] fade and gaussian-blur
///   the glass *child*, which is ordinary painted content where those
///   compose fine. Kept separate from the glass channel so the transition can
///   lag one behind the other (glass resolves first, the icon sharpens last).
class GlassMaterializeScope extends InheritedWidget {
  /// Declares the materialize state for the glass surfaces below [child].
  const GlassMaterializeScope({
    required this.glassProgress,
    required this.contentOpacity,
    required this.contentSigma,
    required super.child,
    super.key,
  });

  /// How materialized the glass is: 0.0 = fully dematerialized, 1.0 = at
  /// rest. At 1.0 the scope is inert — [resolveSettings] returns its input
  /// unchanged and [wrapContent] adds nothing.
  final double glassProgress;

  /// Opacity applied to glass children, on top of the visibility fade the
  /// glass channel already applies through [LiquidGlassSettings].
  final double contentOpacity;

  /// Gaussian sigma applied to glass children, in logical pixels.
  final double contentSigma;

  /// The nearest scope above [context], or null when no transition is
  /// running anywhere above.
  static GlassMaterializeScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<GlassMaterializeScope>();

  /// Applies the nearest scope's glass channel to [base].
  ///
  /// Returns [base] itself — the same instance — when no scope is present or
  /// the scope is at rest, so resting glass pays nothing beyond the inherited
  /// lookup.
  static LiquidGlassSettings resolveSettings(
    BuildContext context,
    LiquidGlassSettings base,
  ) {
    final scope = maybeOf(context);
    if (scope == null || scope.glassProgress >= 1.0) return base;
    return scope._transform(base);
  }

  /// Applies the nearest scope's content channel around [child], optionally
  /// folding an additional [opacity] multiplier (such as
  /// `LiquidGlassSettings.visibility`) into the same [GlassControlledOpacity]
  /// so nested opacity render objects never stack or stale ancestor clip
  /// compositing bits.
  ///
  /// When no scope is present and [alwaysMountOpacity] is `false`, returns
  /// [child] untouched whenever [opacity] is `>= 1.0`. Passing
  /// `alwaysMountOpacity: true` keeps [GlassControlledOpacity] mounted at every
  /// opacity (still pushing zero compositing layers at `0.0` and `1.0`) so
  /// stateful children never remount when [opacity] animates across `1.0`.
  /// When a scope is present, [GlassControlledOpacity] and [ImageFiltered] stay
  /// mounted at every progress (`enabled: scope.contentSigma > 0.0`) for
  /// constant element depth across `0.0 ↔ 1.0`.
  static Widget wrapContent(
    BuildContext context,
    Widget child, {
    double opacity = 1.0,
    bool alwaysMountOpacity = false,
  }) {
    final scope = maybeOf(context);
    final clampedOpacity = opacity.clamp(0.0, 1.0);
    if (scope == null) {
      if (!alwaysMountOpacity && clampedOpacity >= 1.0) {
        return child;
      }
      return GlassControlledOpacity(
        opacity: clampedOpacity,
        child: child,
      );
    }
    final combinedOpacity =
        (clampedOpacity * scope.contentOpacity.clamp(0.0, 1.0)).clamp(0.0, 1.0);
    return GlassControlledOpacity(
      opacity: combinedOpacity,
      child: ImageFiltered(
        enabled: scope.contentSigma > 0.0,
        imageFilter: ui.ImageFilter.blur(
          sigmaX: scope.contentSigma,
          sigmaY: scope.contentSigma,
        ),
        child: child,
      ),
    );
  }

  /// Scales `visibility`, and nothing else.
  ///
  /// Every channel that has to fade with the glass — the shader uniforms, the
  /// shadow, the whitening veil, the backer pad — reads its own `effective*`
  /// getter, and each of those already multiplies by `visibility`. Scaling any
  /// of them here as well applied the progress twice: the built-in shadow
  /// faded as t², so it left roughly twice as fast as the glass it belonged
  /// to.
  LiquidGlassSettings _transform(LiquidGlassSettings base) => base.copyWith(
      visibility: base.visibility * glassProgress.clamp(0.0, 1.0));

  @override
  bool updateShouldNotify(GlassMaterializeScope oldWidget) =>
      glassProgress != oldWidget.glassProgress ||
      contentOpacity != oldWidget.contentOpacity ||
      contentSigma != oldWidget.contentSigma;
}

/// An opacity wrapper that stays mounted across `0.0 ↔ 1.0` for stable child
/// element identity, while setting `alwaysNeedsCompositing = false` (and thus
/// `isRepaintBoundary = false`) at both `alpha == 0` and `alpha == 255` (`1.0`).
///
/// Subclasses Flutter's [RenderOpacity] (`rendering/proxy_box.dart`), which
/// sets `alwaysNeedsCompositing => child != null && _alpha > 0` and keeps an
/// [OpacityLayer] + repaint boundary alive even at `opacity == 1.0` — forcing
/// `needsCompositing = true` on resting glass ancestors when `blur == 0` or
/// shaders are unloaded. Overriding [RenderOpacity.alwaysNeedsCompositing]
/// inherits all framework paint, layer-update, and semantics logic verbatim.
class GlassControlledOpacity extends SingleChildRenderObjectWidget {
  /// Creates an opacity wrapper that only requests compositing when fractional.
  const GlassControlledOpacity({
    required this.opacity,
    required super.child,
    super.key,
  });

  /// Target opacity, clamped to `[0.0, 1.0]`.
  final double opacity;

  @override
  RenderOpacity createRenderObject(BuildContext context) =>
      _RenderGlassControlledOpacity(opacity: opacity.clamp(0.0, 1.0));

  @override
  void updateRenderObject(
    BuildContext context,
    covariant RenderOpacity renderObject,
  ) {
    renderObject.opacity = opacity.clamp(0.0, 1.0);
  }
}

class _RenderGlassControlledOpacity extends RenderOpacity {
  _RenderGlassControlledOpacity({required super.opacity});

  @override
  bool get alwaysNeedsCompositing =>
      super.alwaysNeedsCompositing &&
      ui.Color.getAlphaFromOpacity(opacity) < 255;

  @override
  set opacity(double value) {
    final bool didNeedCompositing = alwaysNeedsCompositing;
    super.opacity = value;
    // Flutter's RenderObject.markNeedsCompositingBitsUpdate skips notifying
    // ancestors when both `_wasRepaintBoundary` and `isRepaintBoundary` are
    // true. If this node dropped to non-boundary (alpha == 0 or 255) while
    // an ancestor skipped painting it (e.g. an outer Opacity(0.0) during a
    // menu morph), `_wasRepaintBoundary` stays stale `true`, so flipping back
    // to fractional alpha would leave ancestor clips with
    // `needsCompositing == false` while this node pushes an OpacityLayer.
    if (!didNeedCompositing && alwaysNeedsCompositing) {
      _propagateCompositingBitsToParent();
    }
  }

  @override
  set child(RenderBox? value) {
    final bool didNeedCompositing = alwaysNeedsCompositing;
    super.child = value;
    if (!didNeedCompositing && alwaysNeedsCompositing) {
      _propagateCompositingBitsToParent();
    }
  }

  void _propagateCompositingBitsToParent() {
    final RenderObject? p = parent;
    if (p != null && !p.isRepaintBoundary) {
      p.markNeedsCompositingBitsUpdate();
    }
  }
}
