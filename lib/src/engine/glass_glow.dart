// Copyright 2024-2025 Tim Lehmann for whynotmake.it
//
// SPDX-License-Identifier: MIT
//
// Originally from liquid_glass_renderer (whynotmake.it).
// Maintained and evolved in-tree for liquid_glass_widgets.
// See lib/src/engine/ATTRIBUTION.md for provenance and modification history.

// ignore_for_file: public_member_api_docs

import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/rendering.dart';
import '../../../widgets/shared/inherited_liquid_glass.dart';
import '../../../utils/glass_spring.dart';
import 'rendering/liquid_glass_render_object.dart';

/// {@template glass_glow}
/// If placed as a descendant of a [GlassGlowLayer], this widget will
/// send touch updates to that layer to create a glow effect.
/// {@endtemplate}
class GlassGlow extends StatefulWidget {
  /// {@macro glass_glow}
  const GlassGlow({
    required this.child,
    // Whitelisted: Renderer constant, out of scope for widget criteria.
    this.glowColor = const Color(0x33FFFFFF), // white24 equivalent
    this.glowRadius = 1,
    this.glowBlurRadius = 0,
    this.glowSpreadRadius = 0,
    this.glowOpacity = 1,
    this.pulse = 0,
    this.clipper,
    this.hitTestBehavior = HitTestBehavior.opaque,
    this.enabled = true,
    this.glowOnTapOnly = false,
    super.key,
  });

  /// The radius of the glow effect relative to the layer's shortest side.
  ///
  /// A value of 0.8 means the glow radius will be 80% of the shortest
  /// dimension (width or height) of the [GlassGlowLayer].
  ///
  /// Defaults to 1.
  final double glowRadius;

  /// The color of the glow effect.
  ///
  /// The glow will have this colors opacity at the center, and will fade out
  /// to fully transparent at the edge of the glow.
  final Color glowColor;

  /// Additional Gaussian blur sigma applied analytically to the glow halo.
  ///
  /// A value of 0 (the default) produces a linear radial gradient ending at
  /// [glowRadius]. Higher values fold the equivalent isotropic 2D Gaussian
  /// convolution directly into the [RadialGradient] stops out to
  /// `radius + 3σ`, producing the same diffuse halo with zero [MaskFilter.blur]
  /// offscreen blur passes or `3σ` primitive inflation on clipped surfaces.
  ///
  /// Corresponds to [GlassGlowColors.glowBlurRadius].
  final double glowBlurRadius;

  /// Extra radius added to the drawn circle beyond the physics radius.
  ///
  /// A value of 0 (the default) draws the circle at the physics radius. A
  /// positive value (e.g. 0.2) expands it by that fraction of the layer's
  /// shortest side — useful for making the glow bleed slightly further from
  /// the touch point without inflating the radius spring.
  ///
  /// Corresponds to [GlassGlowColors.glowSpreadRadius].
  final double glowSpreadRadius;

  /// Master opacity multiplier applied on top of [glowColor]'s own alpha.
  ///
  /// Range 0–1. Defaults to 1 (no change). A value of 0.5 halves the effective
  /// glow opacity without changing the color itself, making it easy to dial
  /// the intensity down from the theme without adjusting the raw color.
  ///
  /// Corresponds to [GlassGlowColors.glowOpacity].
  final double glowOpacity;

  /// Global pulse intensity (0.0 to 1.0) for a full-window saturation/brightness
  /// highlight. Used by [GlassModalSheet] to synchronise a whole-surface pulse
  /// during high-velocity drag interactions.
  ///
  /// Defaults to 0 (no pulse).
  final double pulse;

  /// The hit test behavior of this gesture listener.
  ///
  /// Defaults to [HitTestBehavior.opaque].
  final HitTestBehavior hitTestBehavior;

  /// The child that will be painted above the glow effect.
  final Widget child;

  /// The shape to clip the glow to.
  /// Only clips the additive glow effect, not the child widget.
  final CustomClipper<Path>? clipper;

  /// Whether the glow responds to pointer events.
  ///
  /// When false, pointer events are ignored and any active glow fades out
  /// while keeping [GlassGlowLayer] and [child] stably mounted so stateful
  /// descendants are never remounted when toggling [enabled].
  ///
  /// Defaults to true.
  final bool enabled;

  /// When true, the glow fires on touch-down but is suppressed after the
  /// finger travels more than 10 logical pixels (i.e. a drag or scroll).
  ///
  /// This prevents the "stuck glow" artefact during scrollable menus or
  /// lists where a drag gesture should not leave a persistent glare behind.
  /// The glow is re-enabled automatically on the next touch-down.
  ///
  /// Defaults to false (glow always follows the pointer).
  final bool glowOnTapOnly;

  @override
  State<GlassGlow> createState() => _GlassGlowState();
}

class _GlassGlowState extends State<GlassGlow> {
  final GlobalKey<GlassGlowLayerState> _layerKey =
      GlobalKey<GlassGlowLayerState>();
  Offset? _initialPointerDown;
  bool _pointerActive = false;
  bool _glowSuppressed = false;

  // BUG 3 FIX: Reset suppression flag when glowOnTapOnly is toggled off at
  // runtime (e.g. animation-driven state changes). Without this, the glow
  // remains permanently muted until the next pointer-down.
  @override
  void didUpdateWidget(GlassGlow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.glowOnTapOnly && !widget.glowOnTapOnly) {
      _glowSuppressed = false;
    }
    if (oldWidget.enabled && !widget.enabled) {
      _pointerActive = false;
      _initialPointerDown = null;
      _glowSuppressed = false;
      _layerKey.currentState?.removeTouch();
    }
  }

  @override
  Widget build(BuildContext context) {
    // Keep GlassGlowLayer -> Builder -> Listener -> widget.child stably mounted
    // regardless of widget.enabled (matching LiquidStretch's tree-stability
    // invariant) so toggling enabled never remounts stateful descendants.
    return GlassGlowLayer(
      key: _layerKey,
      clipper: widget.clipper,
      pulse: widget.enabled ? widget.pulse : 0.0,
      child: Builder(
        builder: (innerContext) => Listener(
          behavior: widget.enabled
              ? widget.hitTestBehavior
              : HitTestBehavior.deferToChild,
          onPointerDown: (event) {
            if (!widget.enabled) return;
            _pointerActive = true;
            _initialPointerDown = event.localPosition;
            _glowSuppressed = false;
            _handlePointer(innerContext, event);
          },
          onPointerMove: (event) {
            if (!widget.enabled || !_pointerActive) return;
            if (widget.glowOnTapOnly && !_glowSuppressed) {
              final delta =
                  event.localPosition - (_initialPointerDown ?? Offset.zero);
              if (delta.distance > 10.0) {
                _glowSuppressed = true;
                _removeTouch(innerContext);
                return;
              }
            }
            if (!_glowSuppressed) _handlePointer(innerContext, event);
          },
          onPointerUp: (event) {
            if (!_pointerActive) return;
            _pointerActive = false;
            _initialPointerDown = null;
            if (!widget.enabled) return;
            _removeTouch(innerContext);
          },
          onPointerCancel: (event) {
            if (!_pointerActive) return;
            _pointerActive = false;
            _initialPointerDown = null;
            if (!widget.enabled) return;
            _removeTouch(innerContext);
          },
          child: widget.child,
        ),
      ),
    );
  }

  void _handlePointer(BuildContext context, PointerEvent event) {
    final layerState = GlassGlowLayer.maybeOf(context);
    if (layerState == null) return;

    // GlassGlowLayer may be at a different level than GlassGlow — e.g. a
    // toolbar GlassGlowLayer wrapping three buttons, each with their own
    // GlassGlow. event.localPosition is relative to this GlassGlow widget,
    // not relative to the GlassGlowLayer. We must convert via global space.
    final myBox = context.findRenderObject() as RenderBox?;
    final layerBox = layerState.context.findRenderObject() as RenderBox?;

    Offset pos;
    if (myBox != null &&
        layerBox != null &&
        myBox.attached &&
        layerBox.attached) {
      // local-in-GlassGlow → global screen → local-in-GlassGlowLayer
      pos = layerBox.globalToLocal(myBox.localToGlobal(event.localPosition));
      // Keep the glow inside the layer it belongs to. A pointer that has been
      // captured keeps reporting moves after it leaves the widget, and the
      // layer clips the glow to [GlassGlowLayer.clipper], so an unclamped
      // centre slides the highlight out of the clip and the light fades to
      // nothing while the finger is still down. On a wide bar that is very
      // visible: drag off a GlassTabBar.bottom and the touch light vanishes
      // while the selection indicator, which does clamp, keeps tracking the
      // same finger. Clamping keeps the two agreeing, and matches the
      // platform, where the highlight belongs to the element and stays on it.
      pos = Offset(
        pos.dx.clamp(0.0, layerBox.size.width),
        pos.dy.clamp(0.0, layerBox.size.height),
      );
    } else {
      // Fallback for tests or during layout (same-level case is also correct).
      pos = event.localPosition;
    }

    layerState.updateTouch(
      pos,
      radius: widget.glowRadius,
      color: widget.glowColor,
      blurRadius: widget.glowBlurRadius,
      spreadRadius: widget.glowSpreadRadius,
      opacity: widget.glowOpacity,
    );
  }

  void _removeTouch(BuildContext context) {
    GlassGlowLayer.maybeOf(context)?.removeTouch();
  }
}

/// {@template glass_glow}
/// Represents a layer that can paint a glowing effect below its child.
///
/// Any child [GlassGlow] will send touch updates to this layer to
/// update the glow effect.
///
/// This is similar to how an `InkWell` works with a `Material` widget.
/// {@endtemplate}
class GlassGlowLayer extends StatefulWidget {
  /// {@macro glass_glow}
  const GlassGlowLayer({
    required this.child,
    this.clipper,
    this.pulse = 0,
    super.key,
  });

  /// The child that will be painted above the glow effect.
  final Widget child;

  /// The shape to clip the glow to.
  final CustomClipper<Path>? clipper;

  /// Global pulse intensity (0.0 to 1.0) for a full-window glow effect.
  final double pulse;

  @override
  State<GlassGlowLayer> createState() => GlassGlowLayerState();

  static GlassGlowLayerState? maybeOf(BuildContext context) {
    if (!context.mounted) return null;
    return context.findAncestorStateOfType<GlassGlowLayerState>();
  }

  /// Returns the [ValueNotifier] that carries live touch-specular data from
  /// the nearest ancestor [GlassGlowLayerState] to [LiquidGlassRenderObject].
  ///
  /// The notifier fires on every spring animation tick when a touch is active
  /// (or on release, as intensity decays to 0). Listeners call
  /// [LiquidGlassRenderObject.setTouchSpecular] directly — zero [setState],
  /// zero widget rebuild, only [RenderObject.markNeedsPaint].
  static ValueNotifier<({Offset position, double intensity})>?
      touchSpecularNotifierOf(BuildContext context) {
    if (!context.mounted) return null;
    return context
        .findAncestorStateOfType<GlassGlowLayerState>()
        ?._touchSpecularNotifier;
  }
}

class GlassGlowLayerState extends State<GlassGlowLayer>
    with TickerProviderStateMixin {
  late final _offsetController = OffsetSpringController(
    vsync: this,
    spring: GlassSpring.smooth(duration: const Duration(seconds: 1)),
    initialValue: Offset.zero,
  );

  late final _alphaController = SingleSpringController(
    vsync: this,
    spring: GlassSpring.smooth(),
    initialValue: 0,
    lowerBound: 0,
    upperBound: 1,
  );

  late final _radiusController = SingleSpringController(
    vsync: this,
    spring: GlassSpring.smooth(),
    initialValue: 1.2,
  );

  /// Carries the current touch position (layer-local logical px) and
  /// spring-animated intensity to [LiquidGlassRenderObject.setTouchSpecular].
  ///
  /// Updated on every spring animation tick, so listeners need not poll.
  /// At rest: intensity == 0.0. While pressed: intensity rises to 1.0.
  final _touchSpecularNotifier =
      ValueNotifier<({Offset position, double intensity})>(
    (position: Offset.zero, intensity: 0.0),
  );

  bool _dragging = false;

  /// Whether a touch is currently active.
  ///
  /// Exposed for testing to verify the spring-switching behaviour introduced
  /// in the glow-follow-speed fix.
  @visibleForTesting
  bool get dragging => _dragging;

  double _baseRadius = 0;
  Color _baseColor = const Color.fromARGB(0, 0, 0, 0);
  double _baseBlurRadius = 0;
  double _baseSpreadRadius = 0;
  double _baseOpacity = 1;

  @override
  void initState() {
    super.initState();
    _offsetController.addListener(_syncTouchSpecular);
    _alphaController.addListener(_syncTouchSpecular);
  }

  void _syncTouchSpecular() {
    final currentIntensity = _alphaController.value;
    final currentPosition = _offsetController.value;
    final prev = _touchSpecularNotifier.value;
    if (prev.intensity != currentIntensity ||
        prev.position != currentPosition) {
      _touchSpecularNotifier.value = (
        position: currentPosition,
        intensity: currentIntensity,
      );
    }
  }

  @override
  void dispose() {
    _offsetController.removeListener(_syncTouchSpecular);
    _alphaController.removeListener(_syncTouchSpecular);
    _offsetController.dispose();
    _alphaController.dispose();
    _radiusController.dispose();
    _touchSpecularNotifier.dispose();
    super.dispose();
  }

  void updateTouch(
    Offset offset, {
    required double radius,
    required Color color,
    double blurRadius = 0,
    double spreadRadius = 0,
    double opacity = 1,
  }) {
    final clampedOpacity = opacity.clamp(0.0, 1.0);
    if (_baseRadius != radius ||
        _baseColor != color ||
        _baseBlurRadius != blurRadius ||
        _baseSpreadRadius != spreadRadius ||
        _baseOpacity != clampedOpacity) {
      setState(() {
        _baseRadius = radius;
        _baseColor = color;
        _baseBlurRadius = blurRadius;
        _baseSpreadRadius = spreadRadius;
        _baseOpacity = clampedOpacity;
      });
    }

    if (!_dragging) {
      _dragging = true;
      // Snap to the exact touch point immediately so the glow appears right
      // where the finger lands — not at Offset.zero drifting over. Alpha then
      // fades in at the correct position instead of mid-spring.
      _offsetController.value = offset;
      _alphaController.spring = GlassSpring.interactive();
      _radiusController.spring = GlassSpring.interactive();
      // Switch position tracking to a critically damped smooth spring so the
      // glow follows the finger smoothly without any micro-bounce or resonance jitter.
      _offsetController.spring = GlassSpring.smooth(
        duration: const Duration(milliseconds: 100),
      );
      _alphaController.animateTo(1, fromVelocity: 0);
      _radiusController.animateTo(1, fromVelocity: 0);
      _touchSpecularNotifier.value = (
        position: offset,
        intensity: _alphaController.value,
      );
    } else {
      // Deadband threshold (3.0 px, matching GlassDragBuilder._kTouchSlopPx):
      // ignore capacitive sensor centroid fluctuations on a stationary finger to
      // completely eliminate micro-shaking and spring oscillation during a stationary hold.
      //
      // Position uses an IMMEDIATE set (not animateTo) for the drag phase.
      //
      // Rationale: for buttons with a full glass shader (non-nested), the shader
      // touch-specular is driven by _touchSpecularNotifier at the ACTUAL pointer
      // position (no spring lag) and dominates visually. The local glow-circle
      // spring lag is masked by the shader output.
      //
      // For nested glass (_VibrancyFill, avoidsRefraction = true), the local
      // glow circle IS the only visual feedback — propagateToAncestor is false,
      // so the shader path never fires. A 100 ms spring lag is fully visible on
      // the clean vibrancy surface and reads as jitter/chase to the user.
      //
      // Using _offsetController.value (immediate) eliminates the lag while the
      // 3 px deadband above continues to suppress capacitive noise at a stationary
      // hold. The spring is preserved for the alpha fade-in/out and for the
      // release drift configured in removeTouch().
      final delta = offset - _offsetController.value;
      if (delta.distanceSquared >= 9.0) {
        _offsetController.value = offset;
        _touchSpecularNotifier.value = (
          position: offset,
          intensity: _alphaController.value,
        );
      }
    }
  }

  void removeTouch() {
    if (!_dragging) return;
    _alphaController.spring = GlassSpring.smooth();
    _radiusController.spring = GlassSpring.smooth();
    // Restore smooth spring for the position fade-out drift.
    _offsetController.spring = GlassSpring.smooth(
      duration: const Duration(seconds: 1),
    );
    _dragging = false;
    _radiusController.animateTo(1.2);
    _alphaController.animateTo(0);
    // Notify touch-specular listeners that the touch is gone.
    // Position is kept (last touch point) so the specular fades from the
    // correct spot rather than jumping to Offset.zero.
    _touchSpecularNotifier.value = (
      position: _offsetController.value,
      intensity: 0.0,
    );
  }

  late final Listenable _glowListenable = Listenable.merge([
    _offsetController,
    _alphaController,
    _radiusController,
  ]);

  @override
  Widget build(BuildContext context) {
    final inherited =
        context.dependOnInheritedWidgetOfExactType<InheritedLiquidGlass>();
    final avoidsRefraction = inherited?.avoidsRefraction ?? false;

    return ListenableBuilder(
      listenable: _glowListenable,
      builder: (context, child) {
        final animatedAlpha = _baseColor.a * _alphaController.value;

        return _RenderGlassGlowLayerWidget(
          clipper: widget.clipper,
          pulse: widget.pulse,
          glowRadius: _baseRadius * _radiusController.value,
          glowColor: _baseColor.withValues(
            alpha: animatedAlpha * _baseOpacity,
          ),
          touchIntensity: _baseColor.a > 0 ? _alphaController.value : 0.0,
          glowOffset: _offsetController.value,
          glowBlurRadius: _baseBlurRadius,
          glowSpreadRadius: _baseSpreadRadius,
          propagateToAncestor: !avoidsRefraction,
          child: child,
        );
      },
      child: widget.child,
    );
  }
}

class _RenderGlassGlowLayerWidget extends SingleChildRenderObjectWidget {
  const _RenderGlassGlowLayerWidget({
    required this.clipper,
    required this.pulse,
    required this.glowRadius,
    required this.glowColor,
    this.touchIntensity = 0.0,
    required this.glowOffset,
    required this.glowBlurRadius,
    required this.glowSpreadRadius,
    this.propagateToAncestor = true,
    required super.child,
  });

  final CustomClipper<Path>? clipper;
  final double pulse;
  final double glowRadius;
  final Color glowColor;
  final double touchIntensity;
  final Offset glowOffset;
  final double glowBlurRadius;
  final double glowSpreadRadius;
  final bool propagateToAncestor;

  @override
  RenderObject createRenderObject(BuildContext context) {
    return _RenderGlassGlowLayer(
      clipper: clipper,
      pulse: pulse,
      glowRadius: glowRadius,
      glowColor: glowColor,
      touchIntensity: touchIntensity,
      glowOffset: glowOffset,
      glowBlurRadius: glowBlurRadius,
      glowSpreadRadius: glowSpreadRadius,
      propagateToAncestor: propagateToAncestor,
    );
  }

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderGlassGlowLayer renderObject,
  ) {
    renderObject
      ..clipper = clipper
      ..pulse = pulse
      ..glowRadius = glowRadius
      ..glowColor = glowColor
      ..touchIntensity = touchIntensity
      ..glowOffset = glowOffset
      ..glowBlurRadius = glowBlurRadius
      ..glowSpreadRadius = glowSpreadRadius
      ..propagateToAncestor = propagateToAncestor;
  }
}

class _RenderGlassGlowLayer extends RenderProxyBox {
  _RenderGlassGlowLayer({
    required double glowRadius,
    required Color glowColor,
    double touchIntensity = 0.0,
    required Offset glowOffset,
    required double glowBlurRadius,
    required double glowSpreadRadius,
    required double pulse,
    bool propagateToAncestor = true,
    CustomClipper<Path>? clipper,
  })  : _glowRadius = glowRadius,
        _glowColor = glowColor,
        _touchIntensity = touchIntensity,
        _glowOffset = glowOffset,
        _glowBlurRadius = glowBlurRadius,
        _glowSpreadRadius = glowSpreadRadius,
        _pulse = pulse,
        _propagateToAncestor = propagateToAncestor,
        _clipper = clipper;

  // ---------------------------------------------------------------------------
  // Clipper — path caching + proper shouldReclip / ChangeNotifier wiring.
  //
  // Follows the Flutter engine's RenderCustomClip pattern:
  //   • The computed Path is cached keyed on size, so the
  //     superellipse/oval getOuterPath() construction runs at most once per
  //     layout change, not once per paint frame (120 x/s on ProMotion).
  //   • shouldReclip is respected so value-equal clippers don't invalidate.
  //   • addListener/removeListener wires dynamic clippers that notify on
  //     parameter change (e.g. a morph-animated clipper in GlassButtonGroup).
  // ---------------------------------------------------------------------------
  CustomClipper<Path>? _clipper;
  CustomClipper<Path>? get clipper => _clipper;
  set clipper(CustomClipper<Path>? value) {
    if (_clipper == value) return;
    final oldClipper = _clipper;
    _clipper = value;
    if (value == null) {
      _markNeedsClip();
    } else if (oldClipper == null ||
        oldClipper.runtimeType != value.runtimeType ||
        value.shouldReclip(oldClipper)) {
      _markNeedsClip();
    }
    if (attached) {
      oldClipper?.removeListener(_markNeedsClip);
      value?.addListener(_markNeedsClip);
    }
  }

  Path? _cachedClipPath;
  Size? _cachedClipSize;

  void _markNeedsClip() {
    _cachedClipPath = null;
    _cachedClipSize = null;
    markNeedsPaint();
  }

  /// Returns the clip [Path] for [size], reusing the cached instance when
  /// [size] is unchanged. Eliminates redundant [getOuterPath] calls (and the
  /// associated native [Path] construction) on every animation frame.
  Path _getClipPath(Size size) {
    if (_cachedClipPath == null || _cachedClipSize != size) {
      _cachedClipPath = _clipper!.getClip(size);
      _cachedClipSize = size;
    }
    return _cachedClipPath!;
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _clipper?.addListener(_markNeedsClip);
  }

  @override
  void detach() {
    _needsAncestorPropagation = false;
    _clipper?.removeListener(_markNeedsClip);
    super.detach();
  }

  double _pulse;
  double get pulse => _pulse;
  set pulse(double value) {
    if (_pulse == value) return;
    _pulse = value;
    markNeedsPaint();
  }

  double _glowRadius;
  double get glowRadius => _glowRadius;
  set glowRadius(double value) {
    if (_glowRadius == value) return;
    _glowRadius = value;
    markNeedsPaint();
  }

  Color _glowColor;
  Color get glowColor => _glowColor;
  set glowColor(Color value) {
    if (_glowColor == value) return;
    _glowColor = value;
    _propagateToAncestorLiquidGlass();
    markNeedsPaint();
  }

  double _touchIntensity;
  double get touchIntensity => _touchIntensity;
  set touchIntensity(double value) {
    if (_touchIntensity == value) return;
    _touchIntensity = value;
    _propagateToAncestorLiquidGlass();
  }

  Offset _glowOffset;
  Offset get glowOffset => _glowOffset;
  set glowOffset(Offset value) {
    if (_glowOffset == value) return;
    _glowOffset = value;
    _propagateToAncestorLiquidGlass();
    markNeedsPaint();
  }

  bool _propagateToAncestor;
  bool get propagateToAncestor => _propagateToAncestor;
  set propagateToAncestor(bool value) {
    if (_propagateToAncestor == value) return;
    _propagateToAncestor = value;
    // If toggled off while a touch is active, flush a zero-intensity
    // notification so the ancestor LiquidGlassRenderObject doesn't retain
    // stale specular data. Consistent with all other property setters.
    _propagateToAncestorLiquidGlass();
  }

  bool _needsAncestorPropagation = false;

  /// Returns true only if every [RenderBox] in the ancestor chain from `this`
  /// up to [ancestor] (inclusive) is attached and has been laid out.
  bool _canTransformToAncestor(RenderObject ancestor) {
    if (!attached || !ancestor.attached) return false;
    RenderObject? node = this;
    while (node != null) {
      if (node is RenderBox && !node.hasSize) {
        return false;
      }
      if (node == ancestor) {
        return true;
      }
      node = node.parent;
    }
    return false;
  }

  /// Propagates touch specular data to an ancestor [LiquidGlassRenderObject]
  /// when [GlassGlow] is placed inside a glass surface (e.g. inside [GlassButton]).
  void _propagateToAncestorLiquidGlass() {
    if (!_propagateToAncestor) {
      _needsAncestorPropagation = false;
      RenderObject? p = parent;
      while (p != null) {
        if (p is LiquidGlassRenderObject) {
          p.setTouchSpecular(Offset.zero, 0.0);
          break;
        }
        p = p.parent;
      }
      return;
    }

    RenderObject? p = parent;
    while (p != null) {
      if (p is LiquidGlassRenderObject) {
        if (_canTransformToAncestor(p)) {
          _needsAncestorPropagation = false;
          final layerPos = localToGlobal(_glowOffset, ancestor: p);
          p.setTouchSpecular(layerPos, _touchIntensity);
        } else {
          p.setTouchSpecular(_glowOffset, _touchIntensity);
          if (!_needsAncestorPropagation && attached) {
            _needsAncestorPropagation = true;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!attached || !_needsAncestorPropagation) return;
              _needsAncestorPropagation = false;
              _propagateToAncestorLiquidGlass();
            });
          }
        }
        break;
      }
      p = p.parent;
    }
  }

  double _glowBlurRadius;
  double get glowBlurRadius => _glowBlurRadius;
  set glowBlurRadius(double value) {
    if (_glowBlurRadius == value) return;
    _glowBlurRadius = value;
    markNeedsPaint();
  }

  double _glowSpreadRadius;
  double get glowSpreadRadius => _glowSpreadRadius;
  set glowSpreadRadius(double value) {
    if (_glowSpreadRadius == value) return;
    _glowSpreadRadius = value;
    markNeedsPaint();
  }

  static const _sharpStops = <double>[0.0, 1.0];
  Color? _cachedGradientColor;
  List<double>? _cachedGradientWeights;
  List<Color>? _cachedGradientColors;

  List<Color> _resolveGradientColors(Color color, List<double>? weights) {
    if (_cachedGradientColor == color &&
        identical(_cachedGradientWeights, weights) &&
        _cachedGradientColors != null) {
      return _cachedGradientColors!;
    }
    final colors = weights == null
        ? <Color>[color, color.withValues(alpha: 0.0)]
        : List<Color>.generate(
            weights.length,
            (i) => color.withValues(
              alpha: (color.a * weights[i]).clamp(0.0, 1.0),
            ),
            growable: false,
          );
    _cachedGradientColor = color;
    _cachedGradientWeights = weights;
    _cachedGradientColors = colors;
    return colors;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    // 1. Paint the children (which includes AdaptiveGlass taking its backdrop snapshot)
    super.paint(context, offset);

    final canvas = context.canvas;
    final bool hasClipper = _clipper != null;

    // For both drawing operations we translate the canvas to the render
    // object's local origin before clipping and drawing. This means:
    //   • _getClipPath returns a path in [0,0,width,height] — no .shift() needed.
    //   • drawRect / drawCircle arguments live in local space.
    // The net effect: 0 Path allocations per frame during the spring animation
    // (previously 2 per frame: getClip() construction + .shift() clone).

    // 2. Global Specular Pulse (full-window additive highlight, driven by GlassModalSheet
    //    saturation controller during high-velocity drag interactions).
    if (_pulse > 0 && !size.isEmpty) {
      final pulsePaint = Paint()
        // Renderer optical constant — pure white is the correct math anchor for saturation bloom.
        ..color = CupertinoColors.white.withValues(alpha: 0.08 * _pulse)
        ..blendMode = BlendMode.plus;

      if (hasClipper) {
        canvas.save();
        canvas.translate(offset.dx, offset.dy);
        canvas.clipPath(_getClipPath(size));
        canvas.drawRect(Offset.zero & size, pulsePaint);
        canvas.restore();
      } else {
        canvas.drawRect(offset & size, pulsePaint);
      }
    }

    // 3. Local Interactive Glow (finger glare — radial gradient following the touch point)
    if (_glowColor.a > 0 && _glowRadius > 0 && !size.isEmpty) {
      // _glowOffset is in local layer coordinates: _handlePointer converts the
      // raw pointer position from GlassGlow-local → global → GlassGlowLayer-local
      // before calling updateTouch(), so no further adjustment is needed here.
      final shortSide = math.min(size.width, size.height);
      final radius = _glowRadius * shortSide + _glowSpreadRadius * shortSide;
      if (!radius.isFinite || radius <= 0) return;

      final blurSigma = (_glowBlurRadius > 0 && _glowBlurRadius.isFinite)
          ? _glowBlurRadius
          : 0.0;
      final blurRatio = blurSigma / radius;
      if (blurRatio > _kMaxGlowBlurRatio) return;
      final ({List<double> stops, List<double> weights})? profile =
          blurRatio >= _kMinGlowBlurRatio
              ? computeBlurredRadialGlowProfile(blurRatio)
              : null;
      if (profile != null &&
          _glowColor.a * profile.weights.first < _kMinVisibleGlowAlpha) {
        return;
      }
      final effectiveRadius =
          profile != null ? radius + blurSigma * 3.0 : radius;

      final circleBounds =
          Rect.fromCircle(center: _glowOffset, radius: effectiveRadius);
      Rect? clippedDrawRect;
      bool drawAsCircle = true;
      if (hasClipper) {
        // Because the Gaussian blur is folded analytically into the radial
        // gradient (no MaskFilter.blur), no 3σ inflation is required. Intersect
        // with the exact layout rect so wide controls never fall back to an
        // oversized drawCircle on partial edge overlap, and skip entirely when
        // the glow does not reach the surface.
        final clipBounds = Offset.zero & size;
        final intersection = circleBounds.intersect(clipBounds);
        if (intersection.width <= 0 || intersection.height <= 0) return;
        drawAsCircle = circleBounds.left >= clipBounds.left &&
            circleBounds.top >= clipBounds.top &&
            circleBounds.right <= clipBounds.right &&
            circleBounds.bottom <= clipBounds.bottom;
        if (!drawAsCircle) {
          clippedDrawRect = intersection;
        }
      }

      // RadialGradient.createShader() bakes the center position into the shader
      // via the Rect passed to it — caching across position changes is incorrect.
      // Per-frame creation is uniform-only and avoids Impeller's multi-pass
      // offscreen Gaussian blur targets altogether.
      final paint = Paint()
        ..shader = RadialGradient(
          colors: _resolveGradientColors(_glowColor, profile?.weights),
          stops: profile?.stops ?? _sharpStops,
        ).createShader(circleBounds.shift(hasClipper ? Offset.zero : offset))
        ..blendMode = BlendMode.plus;

      // Additive specular light, clipped to the glass geometry boundary.
      if (hasClipper) {
        canvas.save();
        canvas.translate(offset.dx, offset.dy);
        canvas.clipPath(_getClipPath(size));
        if (drawAsCircle) {
          canvas.drawCircle(_glowOffset, effectiveRadius, paint);
        } else {
          canvas.drawRect(clippedDrawRect!, paint);
        }
        canvas.restore();
      } else {
        canvas.drawCircle(offset + _glowOffset, effectiveRadius, paint);
      }
    }
  }
}

/// Below this `sigma / radius` ratio the Gaussian softening is sub-pixel at
/// typical 8-bit glow alphas, so we keep the fast 2-stop radial ramp.
const double _kMinGlowBlurRatio = 1e-3;

/// Above this `sigma / radius` ratio the convolved peak (`≈ 1 / (6k²)`) is
/// far below 10-bit framebuffer quantization, so skip quadrature and drawing.
const double _kMaxGlowBlurRatio = 1e4;

/// Sub-10-bit peak alpha threshold below which a diffused glow is invisible.
const double _kMinVisibleGlowAlpha = 1.0 / 1024.0;
const int _kMaxBlurredGlowProfileCacheEntries = 64;
const int _kGlowQuadratureSteps = 32;

final Map<int, ({List<double> stops, List<double> weights})>
    _blurredGlowProfileCache = {};

/// Computes normalized radial gradient `(stops, weights)` approximating the
/// exact isotropic 2D Gaussian convolution `(f * G_k)(u)` of the linear ramp
/// `f(rho) = max(0, 1 - rho)` with standard deviation [blurRatio] `k = σ / R`,
/// sampled over `u ∈ [0, 1 + 3k]`.
///
/// Results are cached in a bounded map keyed on log-quantized [blurRatio] so
/// repeated paints and sibling interactive controls share immutable lists.
@visibleForTesting
({List<double> stops, List<double> weights}) computeBlurredRadialGlowProfile(
  double blurRatio,
) {
  assert(blurRatio > 0 && blurRatio.isFinite);
  // Log-space quantization keeps relative spacing at ~0.2% across all scales.
  final key = (math.log(blurRatio) * 512.0).round();
  final cached = _blurredGlowProfileCache[key];
  if (cached != null) return cached;

  final k = math.exp(key / 512.0);
  final rMax = 1.0 + 3.0 * k;
  final raw = <double>[0.0, rMax];

  // Cluster stops across the rounded cone apex [0, min(rMax, 3k)].
  final apexEnd = math.min(rMax, 3.0 * k);
  raw.add(apexEnd * 0.15);
  raw.add(apexEnd * 0.35);
  raw.add(apexEnd * 0.65);
  raw.add(apexEnd);

  // Cluster stops across the smoothed outer cutoff [max(0, 1 - 2.5k), 1 + 3k].
  final kneeLo = math.max(0.0, 1.0 - 2.5 * k);
  for (var i = 1; i < 8; i++) {
    raw.add(kneeLo + (rMax - kneeLo) * (i / 8.0));
  }

  // Uniform baseline coverage across the full support.
  for (var i = 1; i < 8; i++) {
    raw.add(rMax * (i / 8.0));
  }

  raw.sort();
  final stops = <double>[];
  final weights = <double>[];
  for (final u in raw) {
    final t = u / rMax;
    if (stops.isNotEmpty && (t - stops.last) < 1e-4) continue;
    stops.add(t);
    weights.add(_convolveLinearConeGaussian(u, k));
  }
  stops[stops.length - 1] = 1.0;
  weights[weights.length - 1] = 0.0;

  final profile = (
    stops: List<double>.unmodifiable(stops),
    weights: List<double>.unmodifiable(weights),
  );
  if (_blurredGlowProfileCache.length >= _kMaxBlurredGlowProfileCacheEntries) {
    _blurredGlowProfileCache.remove(_blurredGlowProfileCache.keys.first);
  }
  _blurredGlowProfileCache[key] = profile;
  return profile;
}

/// Evaluates the polar convolution integral of `f(rho) = 1 - rho` (`rho ∈ [0,1]`)
/// with a unit-volume 2D Gaussian of standard deviation `k` at normalized
/// radius `u`, using the overflow-safe scaled Bessel factorization
/// `exp(-(u - rho)^2 / (2k^2)) * (exp(-z) * I_0(z))`, `z = u * rho / k^2`.
double _convolveLinearConeGaussian(double u, double k) {
  final lo = math.max(0.0, u - 4.0 * k);
  final hi = math.min(1.0, u + 4.0 * k);
  if (hi <= lo) return 0.0;
  final h = (hi - lo) / _kGlowQuadratureSteps;
  final invK2 = 1.0 / (k * k);
  var sum = 0.0;
  for (var i = 0; i < _kGlowQuadratureSteps; i++) {
    final rho = lo + (i + 0.5) * h;
    final diff = u - rho;
    final z = u * rho * invK2;
    sum += (1.0 - rho) *
        rho *
        invK2 *
        math.exp(-0.5 * diff * diff * invK2) *
        _besselI0Scaled(z);
  }
  return (sum * h).clamp(0.0, 1.0);
}

/// Exponentially scaled modified Bessel function `exp(-|x|) * I_0(x)` via the
/// Abramowitz & Stegun §9.8.1 / §9.8.2 minimax polynomial approximations.
double _besselI0Scaled(double x) {
  final ax = x.abs();
  if (ax < 3.75) {
    final y = (ax / 3.75) * (ax / 3.75);
    final poly = 1.0 +
        y *
            (3.5156229 +
                y *
                    (3.0899424 +
                        y *
                            (1.2067492 +
                                y *
                                    (0.2659732 +
                                        y * (0.0360768 + y * 0.0045813)))));
    return math.exp(-ax) * poly;
  }
  final y = 3.75 / ax;
  final poly = 0.39894228 +
      y *
          (0.01328592 +
              y *
                  (0.00225319 +
                      y *
                          (-0.00157565 +
                              y *
                                  (0.00916281 +
                                      y *
                                          (-0.02057706 +
                                              y *
                                                  (0.02635537 +
                                                      y *
                                                          (-0.01647633 +
                                                              y * 0.00392377)))))));
  return poly / math.sqrt(ax);
}
