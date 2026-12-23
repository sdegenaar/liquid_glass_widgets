// Copyright 2024-2025 Tim Lehmann for whynotmake.it
//
// SPDX-License-Identifier: MIT
//
// Originally from liquid_glass_renderer (whynotmake.it).
// Maintained and evolved in-tree for liquid_glass_widgets.
// See lib/src/engine/ATTRIBUTION.md for provenance and modification history.

// ignore_for_file: avoid_setters_without_getters, public_member_api_docs

import 'dart:math' as math;
import 'dart:ui';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/widgets.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart' show SchedulerBinding, SchedulerPhase;
import '../renderer/glass_backdrop_group.dart';
import '../renderer/glass_backdrop_group_boundary.dart';
import '../renderer/glass_frost_budget.dart';
import '../renderer/glass_materialize_scope.dart';
import '../renderer/liquid_glass_push_back_scope.dart';
import '../renderer/liquid_glass_renderer.dart'
    show debugPaintLiquidGlassGeometry;
import '../renderer/liquid_glass_self_scale_scope.dart';
import 'glass_glow.dart';
import 'internal/transform_tracking_repaint_boundary_mixin.dart';
import 'liquid_glass_render_scope.dart';
import 'liquid_glass_settings.dart';
import 'liquid_shape.dart';
import 'multi_shader_builder.dart';
import 'render_liquid_glass_geometry.dart';
import 'rendering/liquid_glass_render_object.dart';
import 'shader_image_filter.dart';
import 'shaders.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Scale-safe repaint boundary
//
// Flutter's built-in [RepaintBoundary] rasterises its subtree to a GPU texture
// whose dimensions exactly match the widget's layout size.  When an ancestor
// [Transform.scale] (e.g. from [LiquidStretch] during a press animation) tries
// to expand that texture beyond its original bounds, Impeller clips at the
// layer boundary — producing the "top-cut" artefact on nav-bar buttons.
//
// [_ScaleSafeRepaintBoundary] is a drop-in replacement that overrides
// [paintBounds] to include the [clipExpansion] insets in all four directions.
// This tells Impeller to allocate a slightly larger texture so the scale
// animation has transparent headroom to paint into.
//
// When [clipExpansion] is [EdgeInsets.zero] (the default) the behaviour is
// identical to a plain [RepaintBoundary] — zero extra GPU cost.
// ─────────────────────────────────────────────────────────────────────────────

class _ScaleSafeRepaintBoundary extends SingleChildRenderObjectWidget {
  const _ScaleSafeRepaintBoundary({
    required super.child,
    this.expansion = EdgeInsets.zero,
  });

  /// Extra space (logical pixels) to inflate [paintBounds] in each direction.
  ///
  /// Set this to the same value as [LiquidGlassLayer.clipExpansion] so the
  /// repaint-boundary texture is large enough to absorb any ancestor scale or
  /// translate transform without hard-clipping the glass content.
  final EdgeInsets expansion;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderScaleSafeRepaintBoundary(expansion: expansion);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderScaleSafeRepaintBoundary renderObject,
  ) {
    renderObject.expansion = expansion;
  }
}

class _RenderScaleSafeRepaintBoundary extends RenderProxyBox {
  _RenderScaleSafeRepaintBoundary({required EdgeInsets expansion})
      : _expansion = expansion;

  EdgeInsets _expansion;
  set expansion(EdgeInsets value) {
    if (_expansion == value) return;
    _expansion = value;
    markNeedsPaint();
  }

  /// Acts as a repaint boundary — tells Flutter to rasterise the subtree into
  /// its own GPU layer rather than painting inline into the parent.
  @override
  bool get isRepaintBoundary => true;

  /// Inflate the declared paint area by [_expansion].  This causes Impeller to
  /// allocate a texture whose pixel region includes the expansion margin, so
  /// parent [Transform.scale] animations can expand into that space without
  /// triggering a hard clip at the original layout boundary.
  @override
  Rect get paintBounds => Rect.fromLTRB(
        -_expansion.left,
        -_expansion.top,
        size.width + _expansion.right,
        size.height + _expansion.bottom,
      );
}

/// Represents a layer of multiple `LiquidGlass` shapes or
/// [LiquidGlassBlendGroup]s that have shared [LiquidGlassSettings] and will be
/// rendered together.
///
/// If you create a [LiquidGlassLayer] with one or more `LiquidGlass` or
/// [LiquidGlassBlendGroup] widgets, the liquid glass effect will be rendered
/// where this layer is.
///
/// Make sure not to stack any other widgets between the [LiquidGlassLayer] and
/// the `LiquidGlass` widgets, otherwise the liquid glass effect will be behind
/// them.
///
/// ## Example
///
/// ```dart
/// Widget build(BuildContext context) {
///   return LiquidGlassLayer(
///     child: Column(
///       children: [
///         LiquidGlass(
///           shape: LiquidRoundedSuperellipse(
///             borderRadius: 10,
///           ),
///           child: const SizedBox.square(
///             dimension: 100,
///           ),
///         ),
///         const SizedBox(height: 100),
///         LiquidGlassBlendGroup(
///          blend: 20,
///          child: Row(
///             children: [
///               LiquidGlass.grouped(
///                 shape: const LiquidOval(),
///                 child: const SizedBox.square(
///                   dimension: 100,
///                 ),
///               ),
///               LiquidGlass.grouped(
///                 shape: const LiquidRoundedSuperellipse(
///                   borderRadius: 20,
///                 ),
///                 child: const SizedBox.square(
///                   dimension: 100,
///                 ),
///               ),
///             ],
///           ),
///         ),
///       ],
///     ),
///   );
/// }
class LiquidGlassLayer extends StatefulWidget {
  /// Creates a new [LiquidGlassLayer] with the given [child] and [settings].
  const LiquidGlassLayer({
    required this.child,
    this.settings = const LiquidGlassSettings(),
    this.shadows = const <BoxShadow>[],
    this.clipExpansion = EdgeInsets.zero,
    this.captureImage,
    this.captureOriginInScreenSpace = Offset.zero,
    super.key,
  });

  /// The subtree in which you should include at least one `LiquidGlass` widget.
  ///
  /// The [LiquidGlassLayer] will automatically register all `LiquidGlass`
  /// widgets in the subtree as shapes and render them.
  final Widget child;

  /// The settings for the liquid glass effect for all shapes in this layer.
  final LiquidGlassSettings settings;

  /// The shadows to render using the merged SDF geometry.
  final List<BoxShadow> shadows;

  /// Extra space to add around the geometry bounding box before clipping the
  /// [BackdropFilterLayer] that runs the glass shader.
  ///
  /// The clip rect is normally tight to the glass shape's geometry.  Any
  /// ancestor [Transform] (e.g. jelly squash-and-stretch on an indicator)
  /// can push painted pixels outside that tight rect, producing a hard edge
  /// cutoff.  Set [clipExpansion] to a safe margin that covers the maximum
  /// expected deformation so the shader is applied over the full animated area.
  ///
  /// Defaults to [EdgeInsets.zero] — zero extra GPU cost for static glass.
  final EdgeInsets clipExpansion;

  /// Pre-captured background image to use instead of a live [BackdropFilterLayer].
  ///
  /// When non-null, the glass shader reads from this image directly (sampler
  /// slot 0) instead of letting the compositor extract the backdrop. This
  /// eliminates the Impeller compositor ordering dependency that caused the
  /// opaque-white indicator bug (#99). The image must come from a
  /// [RenderRepaintBoundary.toImageSync] call on a boundary that covers the
  /// full background region behind the glass.
  ///
  /// Defaults to null — falls through to the BackdropFilterLayer path.
  final ui.Image? captureImage;

  /// The global (screen-space) logical-pixel origin of the [RepaintBoundary]
  /// that produced [captureImage]. Used to compute `uCaptureOffset` inside
  /// the shader so `FlutterFragCoord()` fragments are correctly mapped into
  /// the capture image's coordinate space.
  ///
  /// Ignored when [captureImage] is null.
  final Offset captureOriginInScreenSpace;

  @override
  State<LiquidGlassLayer> createState() => _LiquidGlassLayerState();
}

class _LiquidGlassLayerState extends State<LiquidGlassLayer> {
  late final GeometryRenderLink _link = GeometryRenderLink();
  late final BackdropKey _backdropKey = BackdropKey();

  @override
  void dispose() {
    _link.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // [LOCAL PATCH]: a running materialize transition above this layer
    // dissolves its glass through the settings' visibility channel — the one
    // fade the backdrop pass honours. Identity (the same instance) at rest.
    final appliedScope = GlassMaterializeScope.maybeOf(context);
    // Apply GlassFrostBudget here (in addition to materialize) so both
    // LiquidGlassRenderScope (consumed by RenderLiquidGlassBlendGroup for
    // uNativeEdge) and RenderLiquidGlassLayer see the exact same frost state.
    final settings = GlassFrostBudget.apply(
      context,
      GlassMaterializeScope.resolveSettings(context, widget.settings),
    );

    if (!ImageFilter.isShaderFilterSupported) {
      return LiquidGlassRenderScope(
        settings: settings,
        rawSettings: widget.settings,
        appliedMaterializeScope: appliedScope,
        child: InheritedGeometryRenderLink(
          link: _link,
          child: widget.child,
        ),
      );
    }

    return BackdropGroup(
      // Inside a GlassBackdropGroup the blur and frost passes share the
      // group's backdrop read instead of this layer's own.
      backdropKey: GlassBackdropGroup.keyOf(context) ?? _backdropKey,
      child: _ScaleSafeRepaintBoundary(
        // Inflate the RepaintBoundary texture by clipExpansion so that any
        // ancestor Transform.scale (e.g. LiquidStretch press animation) can
        // expand into the margin without hard-clipping at the original bounds.
        expansion: widget.clipExpansion,
        child: LiquidGlassRenderScope(
          settings: settings,
          rawSettings: widget.settings,
          appliedMaterializeScope: appliedScope,
          child: InheritedGeometryRenderLink(
            link: _link,
            child: NullableShaderBuilder(
              assetKey: ShaderKeys.liquidGlassRender,
              (context, shader, child) => _TouchSpecularBridge(
                renderShader: shader,
                backdropKey: BackdropGroup.of(context)?.backdropKey,
                settings: settings,
                shadows: widget.shadows,
                link: _link,
                clipExpansion: widget.clipExpansion,
                captureImage: widget.captureImage,
                captureOriginInScreenSpace: widget.captureOriginInScreenSpace,
                selfScaled: LiquidGlassSelfScaleScope.of(context),
                pushBackActive: LiquidGlassPushBackScope.of(context),
                child: child!,
              ),
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// _TouchSpecularBridge — zero-rebuild touch-specular wiring
//
// Subscribes to GlassGlowLayer.touchSpecularNotifierOf() and pushes position
// + intensity directly to RenderLiquidGlassLayer.setTouchSpecular().
//
// No setState. No widget rebuild. The listener fires on every spring animation
// tick (driven by GlassGlowLayerState's ListenableBuilder) and calls
// markNeedsPaint() on the render object only when values have changed.
//
// If no GlassGlowLayer ancestor exists (e.g. GlassAppBar with no GlassButton
// children), touchSpecularNotifierOf returns null and this bridge is a
// transparent passthrough with zero overhead.
// ---------------------------------------------------------------------------
class _TouchSpecularBridge extends StatefulWidget {
  const _TouchSpecularBridge({
    required this.renderShader,
    required this.backdropKey,
    required this.settings,
    required this.shadows,
    required this.link,
    required this.child,
    this.clipExpansion = EdgeInsets.zero,
    this.captureImage,
    this.captureOriginInScreenSpace = Offset.zero,
    this.selfScaled = false,
    this.pushBackActive = false,
  });

  final FragmentShader? renderShader;
  final BackdropKey? backdropKey;
  final LiquidGlassSettings settings;
  final List<BoxShadow> shadows;
  final GeometryRenderLink link;
  final Widget child;
  final EdgeInsets clipExpansion;
  final ui.Image? captureImage;
  final Offset captureOriginInScreenSpace;
  final bool selfScaled;
  final bool pushBackActive;

  @override
  State<_TouchSpecularBridge> createState() => _TouchSpecularBridgeState();
}

class _TouchSpecularBridgeState extends State<_TouchSpecularBridge> {
  final _rawShapesKey = GlobalKey();
  ValueNotifier<({Offset position, double intensity})>? _notifier;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _rebindNotifier();
  }

  void _rebindNotifier() {
    final next = GlassGlowLayer.touchSpecularNotifierOf(context);
    if (next == _notifier) return;
    _notifier?.removeListener(_onTouchSpecular);
    _notifier = next;
    _notifier?.addListener(_onTouchSpecular);
  }

  void _onTouchSpecular() {
    final v = _notifier?.value;
    if (v == null) return;
    final ro = _rawShapesKey.currentContext?.findRenderObject()
        as RenderLiquidGlassLayer?;
    if (ro == null) return;

    final layerBox = GlassGlowLayer.maybeOf(context)?.context.findRenderObject()
        as RenderBox?;
    final Offset pos;
    if (layerBox != null && layerBox.attached && layerBox.hasSize) {
      // Express the touch point in the same coordinate space as
      // LiquidGlassRenderObject.computePassTransform() so uTouchPosition
      // matches FlutterFragCoord() inside ImageFilterLayer transforms
      // (e.g. CupertinoSheetRoute's ScaleTransition with filterQuality).
      final filterChild = findEnclosingImageFilterTransform(ro)?.child;
      if (filterChild != null &&
          isRenderObjectAncestor(filterChild, layerBox)) {
        pos = layerBox.localToGlobal(v.position, ancestor: filterChild);
      } else if (filterChild is RenderBox &&
          filterChild.attached &&
          filterChild.hasSize) {
        pos = filterChild.globalToLocal(layerBox.localToGlobal(v.position));
      } else {
        pos = layerBox.localToGlobal(v.position);
      }
    } else {
      pos = v.position;
    }
    ro.setTouchSpecular(pos, v.intensity);
  }

  @override
  void dispose() {
    _notifier?.removeListener(_onTouchSpecular);
    super.dispose();
  }

  static double _resolveDisplayRefreshRate(BuildContext context) {
    final hz = View.maybeOf(context)?.display.refreshRate;
    if (hz != null && hz.isFinite && hz > 0.0) {
      return hz;
    }
    return 60.0;
  }

  @override
  Widget build(BuildContext context) {
    return _RawShapes(
      key: _rawShapesKey,
      renderShader: widget.renderShader,
      backdropKey: widget.backdropKey,
      settings: widget.settings,
      shadows: widget.shadows,
      link: widget.link,
      displayRefreshRate: _resolveDisplayRefreshRate(context),
      clipExpansion: widget.clipExpansion,
      captureImage: widget.captureImage,
      captureOriginInScreenSpace: widget.captureOriginInScreenSpace,
      selfScaled: widget.selfScaled,
      pushBackActive: widget.pushBackActive,
      child: widget.child,
    );
  }
}

class _RawShapes extends SingleChildRenderObjectWidget {
  const _RawShapes({
    required this.renderShader,
    required this.backdropKey,
    required this.settings,
    required this.shadows,
    required Widget super.child,
    required this.link,
    this.displayRefreshRate = 60.0,
    super.key,
    this.clipExpansion = EdgeInsets.zero,
    this.captureImage,
    this.captureOriginInScreenSpace = Offset.zero,
    this.selfScaled = false,
    this.pushBackActive = false,
  });

  final FragmentShader? renderShader;
  final BackdropKey? backdropKey;
  final LiquidGlassSettings settings;
  final List<BoxShadow> shadows;
  final GeometryRenderLink link;
  final double displayRefreshRate;
  final EdgeInsets clipExpansion;
  final ui.Image? captureImage;
  final Offset captureOriginInScreenSpace;

  /// See [LiquidGlassSelfScaleScope].
  final bool selfScaled;

  /// See [LiquidGlassPushBackScope]. When `false` (the default),
  /// [RenderLiquidGlassLayer._hasScale] always returns `false` regardless of
  /// the ancestor transform — a static app-level scale (e.g.
  /// `responsive_framework`) never freezes UV coordinates.
  final bool pushBackActive;

  @override
  RenderObject createRenderObject(BuildContext context) {
    return RenderLiquidGlassLayer(
      devicePixelRatio: MediaQuery.devicePixelRatioOf(context),
      displayRefreshRate: displayRefreshRate,
      renderShader: renderShader,
      backdropKey: backdropKey,
      settings: GlassFrostBudget.apply(context, settings),
      shadows: shadows,
      link: link,
      clipExpansion: clipExpansion,
      captureImage: captureImage,
      captureOriginInScreenSpace: captureOriginInScreenSpace,
      selfScaled: selfScaled,
      pushBackActive: pushBackActive,
    )
      ..sharedBackdrop = GlassBackdropGroup.keyOf(context) != null
      ..hoistAllowed = !GlassBackdropHoistOptOut.isOptedOut(context);
  }

  @override
  void updateRenderObject(
    BuildContext context,
    RenderLiquidGlassLayer renderObject,
  ) {
    renderObject
      ..renderShader = renderShader
      ..link = link
      ..devicePixelRatio = MediaQuery.devicePixelRatioOf(context)
      ..displayRefreshRate = displayRefreshRate
      ..settings = GlassFrostBudget.apply(context, settings)
      ..shadows = shadows
      ..backdropKey = backdropKey
      ..clipExpansion = clipExpansion
      ..captureImage = captureImage
      ..captureOriginInScreenSpace = captureOriginInScreenSpace
      ..selfScaled = selfScaled
      ..pushBackActive = pushBackActive
      ..sharedBackdrop = GlassBackdropGroup.keyOf(context) != null
      ..hoistAllowed = !GlassBackdropHoistOptOut.isOptedOut(context);
  }
}

class RenderLiquidGlassLayer extends LiquidGlassRenderObject
    with TransformTrackingRenderObjectMixin {
  RenderLiquidGlassLayer({
    required super.renderShader,
    required super.devicePixelRatio,
    super.displayRefreshRate,
    required super.settings,
    required List<BoxShadow> shadows,
    required super.link,
    super.backdropKey,
    super.captureImage,
    super.captureOriginInScreenSpace,
    EdgeInsets clipExpansion = EdgeInsets.zero,
    bool selfScaled = false,
    bool pushBackActive = false,
  })  : _shadows = shadows,
        _clipExpansion = clipExpansion,
        _selfScaled = selfScaled,
        _pushBackActive = pushBackActive;

  // ── Cached filters ──────────────────────────────────────────────────────
  // The BackdropFilterLayers' filters are rebuilt only when their settings
  // change — not on every paint frame during jelly/morph animations.
  ImageFilter? _cachedBlur;
  double _cachedBlurSigma = -1;
  ImageFilter? _cachedFrost;
  double _cachedFrostSigma = -1;
  ColorFilter? _cachedWeight;
  double _cachedWeightValue = 1;
  ImageFilter? _cachedSharedFrost;

  /// Whether this layer's blur and frost share the backdrop read of an
  /// enclosing [GlassBackdropGroup]; see there.
  bool get sharedBackdrop => _sharedBackdrop;
  bool _sharedBackdrop = false;
  set sharedBackdrop(bool value) {
    if (_sharedBackdrop == value) return;
    _sharedBackdrop = value;
    markNeedsPaint();
  }

  /// Whether Pass-1 frost hoisting is permitted for this layer (false inside
  /// [GlassBackdropHoistOptOut], e.g. app bar buttons sitting above an iOS 27
  /// scroll-under blur surface).
  bool get hoistAllowed => _hoistAllowed;
  bool _hoistAllowed = true;
  set hoistAllowed(bool value) {
    if (_hoistAllowed == value) return;
    _hoistAllowed = value;
    markNeedsPaint();
  }

  /// The group this layer shares the backdrop read with, while it does.
  RenderGlassBackdropGroupBoundary? _group;

  /// Whether the last paint shared the group's backdrop read.
  @visibleForTesting
  bool get debugSharesBackdrop => _sharesBackdrop;
  bool _sharesBackdrop = false;

  /// Whether the last paint hoisted Pass 1 blur/frost into the group's
  /// [GlassBackdropHoistSlot].
  @visibleForTesting
  bool get debugIsHoisted => _isHoisted;
  bool _isHoisted = false;

  /// The [BackdropKey] currently bound to Pass 2's shader [BackdropFilterLayer],
  /// for tests.
  @visibleForTesting
  BackdropKey? get debugShaderBackdropKey => _shaderHandle.layer?.backdropKey;

  /// Runs the group check [paintLiquidGlass] runs; see there.
  @visibleForTesting
  bool debugResolveSharing() =>
      _resolveSharing(inNestedPass: enclosingBackdropPassRect() != null);

  /// Whether Pass 2 should bind the group's shared `glassKey` for a layer with
  /// [hasPass1], given the current sharing and hoisting state.
  @visibleForTesting
  bool debugShouldSharePass2({required bool hasPass1}) =>
      _shouldSharePass2(shared: _sharesBackdrop, hasPass1: hasPass1);

  bool _shouldSharePass2({
    required bool shared,
    required bool hasPass1,
  }) =>
      shared &&
      _group != null &&
      _uniformsPassRect == null &&
      ((_isHoisted && _group!.hoistedCount >= 2) ||
          (!hasPass1 && _group!.allMembersWithoutPass1));

  /// Returns the pure 2D translation from this render object's coordinate space
  /// to [host], or `null` if any rotation, scale, skew, or perspective exists.
  Offset? _pureTranslationTo(RenderObject host) {
    final m = getTransformTo(host);
    // Pure translation iff linear 3x3 is identity and perspective row is (0,0,0,1).
    const eps = 1e-4;
    if ((m[0] - 1.0).abs() > eps ||
        m[1].abs() > eps ||
        m[2].abs() > eps ||
        m[3].abs() > eps ||
        m[4].abs() > eps ||
        (m[5] - 1.0).abs() > eps ||
        m[6].abs() > eps ||
        m[7].abs() > eps ||
        m[8].abs() > eps ||
        m[9].abs() > eps ||
        (m[10] - 1.0).abs() > eps ||
        m[11].abs() > eps ||
        m[14].abs() > eps ||
        (m[15] - 1.0).abs() > eps) {
      return null;
    }
    return Offset(m[12], m[13]);
  }

  void _clearHoisted() {
    _hoistedSyncedTransform = null;
    _hoistedSyncedPassRect = null;
    if (_isHoisted || _hoistedPass1Handle.layer != null) {
      _group?.removeHoisted(this);
      _hoistedPass1Handle.layer?.removeAllChildren();
      _hoistedPass1Handle.layer?.remove();
      _hoistedPass1Handle.layer = null;
      _isHoisted = false;
    }
  }

  /// Intersects the clip rects of any clipping ancestors (e.g. scrolling
  /// `RenderViewport`, `RenderClipRect`) between this layer and [hostBox],
  /// expressed in [hostBox]-local coordinates, or `null` if unclipped.
  Rect? _viewportClipInHost(RenderObject hostBox) {
    Rect? clipInHost;
    RenderObject? node = parent;
    while (node != null && !identical(node, hostBox)) {
      Rect? localClip;
      if (node is RenderViewportBase) {
        if (node.clipBehavior != Clip.none && node.hasSize) {
          localClip = Offset.zero & node.size;
        }
      } else if (node is RenderAbstractViewport && node is RenderBox) {
        final box = node as RenderBox;
        if (box.hasSize) {
          localClip = Offset.zero & box.size;
        }
      } else if (node is RenderClipRect &&
          node.clipBehavior != Clip.none &&
          node.hasSize) {
        localClip =
            node.clipper?.getClip(node.size) ?? (Offset.zero & node.size);
      }
      if (localClip != null) {
        final Matrix4 toHost;
        try {
          toHost = node.getTransformTo(hostBox);
        } catch (_) {
          return null;
        }
        final transformed = MatrixUtils.transformRect(toHost, localClip);
        clipInHost = clipInHost == null
            ? transformed
            : clipInHost.intersect(transformed);
      }
      node = node.parent;
    }
    return clipInHost;
  }

  /// Computes the tight viewport clip needed for [rectInHost] inside
  /// [hostBox], returning `null` when [rectInHost] lies strictly inside all
  /// ancestor clips, or [Rect.zero] when completely clipped out.
  ({bool visible, Rect? straddleClip}) _resolveHoistViewportClip(
    RenderObject hostBox,
    Rect rectInHost,
  ) {
    final clip = _viewportClipInHost(hostBox);
    if (clip == null) return (visible: true, straddleClip: null);
    if (clip.isEmpty || !rectInHost.overlaps(clip)) {
      return (visible: false, straddleClip: null);
    }
    final fullyInside = clip.left <= rectInHost.left &&
        clip.top <= rectInHost.top &&
        clip.right >= rectInHost.right &&
        clip.bottom >= rectInHost.bottom;
    return (visible: true, straddleClip: fullyInside ? null : clip);
  }

  ({
    Rect rectInHost,
    Offset hostTranslation,
    Matrix4 screenTransform,
    Rect? passRect,
    Rect? viewportClipInHost,
  })? _queryHoistComposite(
    RenderGlassBackdropHoistSlot slot, {
    required bool checkLayerAttached,
  }) {
    if (!attached ||
        !_isHoisted ||
        debugPaintLiquidGlassGeometry ||
        geometryImage == null ||
        captureImage != null ||
        _hoistedPass1Handle.layer == null) {
      return null;
    }
    // When a ListView child scrolls out of the paint extent into cacheExtent,
    // RenderSliverList detaches its RepaintBoundary layer from the scene tree
    // while keeping the RenderObject attached. Skip hoisting while detached.
    if (checkLayerAttached) {
      final trackingLayer = layer;
      if (trackingLayer == null || !trackingLayer.attached) {
        return null;
      }
    }
    final Offset? hostTranslation;
    try {
      hostTranslation = _pureTranslationTo(slot);
    } catch (_) {
      return null;
    }
    if (hostTranslation == null) return null;
    final rectInHost = paintBounds.shift(hostTranslation);
    final clipInfo = _resolveHoistViewportClip(slot, rectInHost);
    if (!clipInfo.visible) return null;

    final resolvedPass = resolveEnclosingPassForComposite();
    if (resolvedPass.passRect != null || resolvedPass.inOpacityPass) {
      return null;
    }
    final passRect = resolvedPass.passRect;

    final Matrix4 screenTransform;
    try {
      screenTransform = computePassTransform();
    } catch (_) {
      return null;
    }
    return (
      rectInHost: rectInHost,
      hostTranslation: hostTranslation,
      screenTransform: screenTransform,
      passRect: passRect,
      viewportClipInHost: clipInfo.straddleClip,
    );
  }

  void _applyHoistComposite({
    required Offset hostTranslation,
    required Matrix4 screenTransform,
    required Rect? passRect,
    required Rect? viewportClipInHost,
  }) {
    final hoistLayer = _hoistedPass1Handle.layer;
    if (hoistLayer == null) {
      _hoistedSyncedTransform = null;
      _hoistedSyncedPassRect = null;
      return;
    }
    final nextLocalClip = viewportClipInHost?.shift(-hostTranslation);
    final moved = hoistLayer.offset != hostTranslation;
    final clipChanged = hoistLayer.localClipRect != nextLocalClip;
    if (moved) {
      hoistLayer.offset = hostTranslation;
    }
    if (clipChanged) {
      hoistLayer.localClipRect = nextLocalClip;
    }
    if (frostRowsBasePath case final prevBase?) {
      final needsPhaseCheck = moved ||
          _uniformsTransform == null ||
          !MatrixUtils.matrixEquals(screenTransform, _uniformsTransform);
      if (needsPhaseCheck) {
        final resolved = resolveFrostRowsForComposite(
          screenTransform: screenTransform,
          passLogical: passRect,
        );
        final rowsLayer = _frostRowsLayerHandle.layer;
        final rowsOffsetLayer = _frostRowsOffsetHandle.layer;
        if (resolved == null || rowsLayer == null || rowsOffsetLayer == null) {
          _hoistedSyncedTransform = null;
          _hoistedSyncedPassRect = null;
          return;
        }
        final baseChanged = !identical(resolved.base, prevBase);
        final phaseChanged = resolved.phaseOffsetY != frostRowsPhaseOffsetY;
        if (baseChanged || phaseChanged) {
          frostRowsBasePath = resolved.base;
          frostRowsPhaseOffsetY = resolved.phaseOffsetY;
          _Recomposite.mark(hoistLayer);
          if (!_Recomposite.mark(_frostClipLayerHandle.layer)) {
            _hoistedSyncedTransform = null;
            _hoistedSyncedPassRect = null;
            return;
          }
          if (baseChanged) {
            _Recomposite.mark(rowsOffsetLayer);
            rowsLayer.clipPath = resolved.base;
          }
          if (phaseChanged) {
            rowsOffsetLayer.offset = Offset(0, resolved.phaseOffsetY);
          }
        }
      }
    }
    _hoistedSyncedTransform = screenTransform;
    _hoistedSyncedPassRect = passRect;
  }

  void _hideHoistComposite() {
    _hoistedSyncedTransform = null;
    _hoistedSyncedPassRect = null;
  }

  /// Whether this surface has a visible backer pad painted beneath it (see
  /// `AdaptiveGlass._wrapWithBacker`). The glass's blur has to read that pad
  /// back; a read shared with other members is taken when the first of them
  /// paints, before this surface's pad exists, and would be drawn over it.
  bool get _hasBacker => (settings.effectiveBackerColor?.a ?? 0) > 0;

  /// Joins or leaves the enclosing group for this paint, and says whether
  /// the blur and frost share its backdrop read: only with another member
  /// in it, only while no render pass of its own opens between this layer
  /// and the group (see [opensRenderPassBelow]), and never with a backer of
  /// its own to read back.
  bool _resolveSharing({required bool inNestedPass}) {
    // Impeller double-applies the enclosing subpass's origin when a
    // BackdropFilterLayer carries a BackdropKey inside a nested
    // BackdropFilter / LiquidGlassLayer offscreen pass (e.g. GlassAppBar
    // buttons inside a GlassModalSheet). Stay unkeyed inside nested passes
    // so sampling stays aligned with the enclosing subpass coordinates.
    final group =
        sharedBackdrop && backdropKey != null && !_hasBacker && !inNestedPass
            ? enclosingBackdropGroup(this, expectedKey: backdropKey)
            : null;
    if (!identical(group, _group)) {
      _group?.leave(this);
      _group = group;
    }
    group?.join(this);
    return _sharesBackdrop = group != null && group.memberCount >= 2;
  }

  @override
  void detach() {
    _clearHoisted();
    _group?.leave(this);
    _group = null;
    _sharesBackdrop = false;
    _disposeBakedShadow();
    _clearCachedPaths();
    _uniformsTransform = null;
    _uniformsPassRect = null;
    _paintedInOpacityPass = false;
    super.detach();
  }

  void _disposeBakedShadow() {
    _bakedShadow?.dispose();
    _bakedShadow = null;
    _bakedShadowGeometry = null;
    _bakedShadowList = null;
    _bakedShadowUnitSingle = null;
    _bakedShadowBounds = Rect.zero;
    _lastShadowGeometry = null;
    _lastShadowBounds = null;
    _lastShadowWasAnalytical = false;
  }

  void _clearCachedPaths() {
    _cachedShapePath = null;
    _cachedShapePathGeometries.clear();
    _cachedShapePathTransforms.clear();
    _cachedShadowOutsideClip = null;
    _cachedShadowOutsideShapePath = null;
    _cachedShadowOutsideArea = null;
  }

  // ── Baked shadow ────────────────────────────────────────────────────────
  // The shadows drawn once into an image while the geometry holds still, so
  // a resting surface doesn't pay a saveLayer and a blur for them on every
  // frame the backdrop moves. See _paintShadows.
  ui.Image? _lastShadowGeometry;
  Rect? _lastShadowBounds;
  ui.Image? _bakedShadow;
  Rect _bakedShadowRect = Rect.zero;
  ui.Image? _bakedShadowGeometry;
  List<BoxShadow>? _bakedShadowList;
  BoxShadow? _bakedShadowUnitSingle;
  Rect _bakedShadowBounds = Rect.zero;
  double _bakedShadowDpr = 0;
  double _bakedShadowOpacityScale = 1.0;
  Path? _cachedShadowOutsideClip;
  Path? _cachedShadowOutsideShapePath;
  Rect? _cachedShadowOutsideArea;
  bool _lastShadowWasAnalytical = false;

  final _shaderHandle = LayerHandle<BackdropFilterLayer>();
  final _blurLayerHandle = LayerHandle<BackdropFilterLayer>();
  final _frostLayerHandle = LayerHandle<BackdropFilterLayer>();
  final _weightLayerHandle = LayerHandle<BackdropFilterLayer>();
  final _clipRectLayerHandle = LayerHandle<ClipRectLayer>();
  final _clipPathLayerHandle = LayerHandle<ClipPathLayer>();
  final _frostClipLayerHandle = LayerHandle<ClipPathLayer>();
  final _frostRowsOffsetHandle = LayerHandle<OffsetLayer>();
  final _frostRowsLayerHandle = LayerHandle<ClipPathLayer>();
  final _hoistedPass1Handle = LayerHandle<_HoistMemberLayer>();
  final _loadingClipHandle = LayerHandle<ClipPathLayer>();
  final _loadingBlurHandle = LayerHandle<BackdropFilterLayer>();
  bool _lastFrostUsedRows = false;
  bool _wasCulledOffscreen = false;
  bool _paintedInOpacityPass = false;

  /// Whether the most recent paint used the direct-canvas translucent opacity
  /// fallback instead of `BackdropFilterLayer` (#607), for tests.
  @visibleForTesting
  bool get debugPaintedInOpacityPass => _paintedInOpacityPass;

  static final ImageFilter _identityPassFilter =
      ImageFilter.matrix(Matrix4.identity().storage);
  static final ImageFilter _zeroBlurFilter =
      ImageFilter.blur(sigmaX: 0, sigmaY: 0);

  void _releaseBackdropLayers() {
    // Eagerly clear filter references on the backdrop layers before nulling
    // the handles. During isolate shutdown on Mali GPUs, GC finalization of
    // BackdropFilterLayer retains DlRuntimeEffectColorSource → TextureVK →
    // Vulkan mutex chains that outlive the GPU context (Crash 2). Clearing
    // the filter property breaks this retention chain immediately.
    _shaderHandle.layer?.filter = _zeroBlurFilter;
    _blurLayerHandle.layer?.filter = _zeroBlurFilter;
    _frostLayerHandle.layer?.filter = _zeroBlurFilter;
    _weightLayerHandle.layer?.filter = _zeroBlurFilter;
    _shaderHandle.layer = null;
    _blurLayerHandle.layer = null;
    _frostLayerHandle.layer = null;
    _weightLayerHandle.layer = null;
    _clipRectLayerHandle.layer = null;
    _clipPathLayerHandle.layer = null;
    _frostClipLayerHandle.layer = null;
    _frostRowsOffsetHandle.layer = null;
    _frostRowsLayerHandle.layer = null;
    _lastFrostUsedRows = false;
  }

  void _neutralizeBackdropLayersForOpacityTransition() {
    if (_shaderHandle.layer case final shaderLayer?) {
      shaderLayer.filter = _identityPassFilter;
      _Recomposite.mark(_clipRectLayerHandle.layer);
    }
    if (_blurLayerHandle.layer case final blurLayer?) {
      blurLayer.filter = _identityPassFilter;
      _Recomposite.mark(_clipPathLayerHandle.layer);
    }
    if (_frostLayerHandle.layer case final frostLayer?) {
      frostLayer.filter = _identityPassFilter;
      _Recomposite.mark(_frostClipLayerHandle.layer);
    }
    if (_weightLayerHandle.layer case final weightLayer?) {
      weightLayer.filter = _identityPassFilter;
    }
  }

  void _schedulePassRepaint() {
    final binding = SchedulerBinding.instance;
    if (binding.schedulerPhase
        case SchedulerPhase.idle || SchedulerPhase.postFrameCallbacks) {
      markNeedsPaint();
    } else {
      binding.addPostFrameCallback((_) {
        if (attached) markNeedsPaint();
      });
    }
  }

  Matrix4? _hoistedSyncedTransform;
  Rect? _hoistedSyncedPassRect;

  Path? _cachedShapePath;
  final List<GeometryCache> _cachedShapePathGeometries = [];
  final List<Matrix4> _cachedShapePathTransforms = [];

  /// The union of [shapes]' paths in local coordinates.
  ///
  /// Cached across Pass 1 (blur/content clip), Pass 1b (frost clip), and
  /// subsequent frames whenever the attached geometries and their relative
  /// transforms are unchanged. Callers must treat the returned [Path] as
  /// read-only.
  Path _shapePath(
    List<(RenderLiquidGlassGeometry, GeometryCache, Matrix4)> shapes,
  ) {
    if (_cachedShapePath != null) {
      var idx = 0;
      var matches = true;
      for (final entry in shapes) {
        if (!entry.$1.attached) continue;
        if (idx >= _cachedShapePathGeometries.length ||
            !identical(_cachedShapePathGeometries[idx], entry.$2) ||
            _cachedShapePathTransforms[idx] != entry.$3) {
          matches = false;
          break;
        }
        idx++;
      }
      if (matches && idx == _cachedShapePathGeometries.length) {
        return _cachedShapePath!;
      }
    }

    final path = Path();
    _cachedShapePathGeometries.clear();
    _cachedShapePathTransforms.clear();
    for (final geometry in shapes) {
      if (!geometry.$1.attached) continue;
      _cachedShapePathGeometries.add(geometry.$2);
      _cachedShapePathTransforms.add(geometry.$3);
      path.addPath(
        geometry.$2.path,
        Offset.zero,
        matrix4: geometry.$3.storage,
      );
    }
    return _cachedShapePath = path;
  }

  EdgeInsets _clipExpansion;
  set clipExpansion(EdgeInsets value) {
    if (_clipExpansion == value) return;
    _clipExpansion = value;
    markNeedsPaint();
  }

  /// See [LiquidGlassSelfScaleScope]. Repaints on change: the shader's shape
  /// bounds are derived from [matteTransform], which this switches.
  bool _selfScaled;
  set selfScaled(bool value) {
    if (_selfScaled == value) return;
    _selfScaled = value;
    markNeedsPaint();
  }

  /// See [LiquidGlassPushBackScope]. When `false`, [_hasScale] returns
  /// `false` unconditionally — a static app-level scale (e.g.
  /// `responsive_framework`) is never mistaken for a CupertinoSheet push-back.
  bool _pushBackActive;
  set pushBackActive(bool value) {
    if (_pushBackActive == value) return;
    // Called by updateRenderObject during build. An attached ancestor may
    // still need layout (e.g. a newly inserted route SlideTransition), so
    // reading getTransformTo here can throw. Refresh the resting snapshot
    // on the next paint, after the entire ancestor chain has been laid out.
    _pushBackActive = value;
    markNeedsPaint();
  }

  List<BoxShadow> _shadows;
  List<BoxShadow> get shadows => _shadows;
  set shadows(List<BoxShadow> value) {
    if (listEquals(_shadows, value)) return;
    _shadows = value;
    if (_shadows.isEmpty) {
      _disposeBakedShadow();
    }
    markNeedsPaint();
  }

  @override
  Size get desiredMatteSize => switch (owner?.rootNode) {
        final RenderView rv => rv.size,
        final RenderBox rb => rb.size,
        _ => Size.zero,
      };

  Matrix4? _unscaledTransform;
  Offset? _unscaledCaptureOrigin;

  bool _hasScale(Matrix4 m) {
    // A surface scaling itself leaves its backdrop where it was, so the live
    // transform is the right one and freezing would strand the shape.
    if (_selfScaled) return false;
    // A push-back scope must be active — a persistent app-level scale
    // (e.g. responsive_framework, FittedBox, InteractiveViewer) must never
    // freeze UV coordinates. Only a CupertinoSheet push-back emits the scope.
    if (!_pushBackActive) return false;
    // Detects the CupertinoSheet push-back, which scales the page down
    // uniformly on both X and Y axes simultaneously (< 1.0 on both).
    //
    // Requiring BOTH axes to shrink correctly rejects:
    //   - 1D jelly physics (one axis squashes, the other stretches; always one >= 1.0)
    //   - Pure translations (both axes remain 1.0)
    //   - Z-axis perspective flattening (m[10] == 0 but m[0] == m[5] == 1)
    final scaleX = m[0].abs();
    final scaleY = m[5].abs();
    // Use a very tight tolerance (0.9999) to catch the very first frame of the CupertinoSheet
    // scale animation. A looser tolerance (0.99) allowed early frames of the animation
    // (e.g., 0.995) to overwrite the snapshot before freezing, causing a slight jump.
    const threshold = LiquidGlassSelfScaleScope.freezeScaleThreshold;
    return (scaleX < threshold && scaleX > 0.0) &&
        (scaleY < threshold && scaleY > 0.0);
  }

  /// Snapshots the layer's current screen-space transform and capture origin
  /// whenever no ancestor scale is active. When a scale IS active (e.g.
  /// CupertinoSheet push-back), the snapshot is frozen at the last unscaled
  /// values so [matteTransform] and [captureOriginInScreenSpace] can return
  /// coordinates that match the unscaled [captureImage] texture.
  ///
  /// Called from [paint] on every frame, and from [_updateAtComposite] when
  /// a move reuses the last paint — not from [onTransformChanged] — because
  /// [GeometryTransformTrackingLayer] skips the callback on the very first
  /// frame (when [_lastTransform] is null), and only fires again when the
  /// accumulated transform actually changes between scene builds.  A
  /// CupertinoSheet that opens before any movement would leave
  /// [_unscaledTransform] null if we relied on [onTransformChanged] alone,
  /// causing the frozen-coordinate fallback to silently miss.
  ///
  /// Updating a cached field inside [paint] or while compositing is safe: it
  /// calls no [markNeedsPaint], no [setState], and no layout-invalidation, so
  /// it does not violate Flutter's read-only paint contract.
  void _updateScaleState(
      Matrix4 currentTransform, Offset currentCaptureOrigin) {
    if (!_hasScale(currentTransform)) {
      _unscaledTransform = currentTransform;
      _unscaledCaptureOrigin = currentCaptureOrigin;
    }
  }

  @override
  Matrix4 resolveMatteTransform(Matrix4 screenTransform) {
    if (_unscaledTransform case final frozen? when _hasScale(screenTransform)) {
      return frozen;
    }
    return screenTransform;
  }

  @override
  Matrix4 get matteTransform => resolveMatteTransform(computePassTransform());

  @override
  Offset get captureOriginInScreenSpace {
    if (_unscaledCaptureOrigin case final frozen?
        when _hasScale(computePassTransform())) {
      return frozen;
    }
    return super.captureOriginInScreenSpace;
  }

  @override
  void onTransformChanged() {
    // Geometry is in LOCAL space; matteTransform is applied at paint time,
    // so only a repaint — not a layout/geometry rebuild — is required here.
    markNeedsPaint();
  }

  @override
  GeometryTransformTrackingLayer setUpLayer(Offset offset) =>
      super.setUpLayer(offset)..updateAtComposite = _updateAtComposite;

  /// The offset of the last [paintLiquidGlass], which its clips are shifted by.
  Offset _paintOffset = Offset.zero;

  /// The transform and enclosing backdrop pass rect the shader filter's
  /// screen-space uniforms were last written for, by [paintLiquidGlass] or
  /// [_updateAtComposite].
  Matrix4? _uniformsTransform;
  Rect? _uniformsPassRect;

  /// The backdrop pass rect the screen-space uniforms were last written for,
  /// for tests.
  @visibleForTesting
  Rect? get debugUniformsPassRect => _uniformsPassRect;

  @override
  void releaseLoadingFallbackLayers() {
    _loadingBlurHandle.layer?.filter = _zeroBlurFilter;
    _loadingBlurHandle.layer = null;
    _loadingClipHandle.layer = null;
  }

  @override
  void onGlassInactive() {
    _clearHoisted();
    _group?.leave(this);
    _group = null;
    _sharesBackdrop = false;
    _releaseBackdropLayers();
    releaseLoadingFallbackLayers();
    _disposeBakedShadow();
    _clearCachedPaths();
    _paintedInOpacityPass = false;
    _uniformsTransform = null;
    _uniformsPassRect = null;
  }

  @override
  void paintLoadingFallback(
    PaintingContext context,
    Offset offset,
    List<(RenderLiquidGlassGeometry, List<ShapeGeometry>, Path, Matrix4)>
        shapes,
    Rect boundingBox,
  ) {
    if (!attached) return;
    _clearHoisted();
    _releaseBackdropLayers();
    _disposeBakedShadow();
    _clearCachedPaths();
    _paintedInOpacityPass = false;

    final unionPath = Path();
    var hasNonFlatShape = false;
    for (final (_, shapeList, path, transform) in shapes) {
      unionPath.addPath(path, Offset.zero, matrix4: transform.storage);
      for (final s in shapeList) {
        if (s.shape.effectiveRadius > 0.0) {
          hasNonFlatShape = true;
        }
      }
    }

    final vis = settings.visibility.clamp(0.0, 1.0);
    if (shadows.isNotEmpty && vis > 0.01) {
      Rect? area;
      for (final s in shadows) {
        if (s.color.a <= 0) continue;
        final c = _shadowClip(boundingBox, s);
        area = area == null ? c : area.expandToInclude(c);
      }
      if (area != null) {
        area = area.expandToInclude(boundingBox.inflate(1.0));
        final outside = Path()
          ..fillType = PathFillType.evenOdd
          ..addRect(area)
          ..addPath(unionPath, Offset.zero);
        final canvas = context.canvas;
        canvas.save();
        if (offset != Offset.zero) {
          canvas.translate(offset.dx, offset.dy);
        }
        canvas.clipPath(outside);
        for (final shadow in shadows) {
          if (shadow.color.a <= 0) continue;
          final color = vis >= 0.999
              ? shadow.color
              : shadow.color.withValues(
                  alpha: (shadow.color.a * vis).clamp(0.0, 1.0),
                );
          final paint = Paint()..color = color;
          if (shadow.blurSigma > 0) {
            paint.maskFilter = MaskFilter.blur(
              BlurStyle.normal,
              shadow.blurSigma,
            );
          }
          canvas.save();
          canvas.translate(shadow.offset.dx, shadow.offset.dy);
          canvas.drawPath(unionPath, paint);
          canvas.restore();
        }
        canvas.restore();
      }
    }

    void paintBodyAndContents(PaintingContext ctx, Offset off) {
      if (vis > 0.0) {
        final canvas = ctx.canvas;
        canvas.save();
        if (off != Offset.zero) {
          canvas.translate(off.dx, off.dy);
        }
        canvas.clipPath(unionPath);

        final baseColor = settings.effectiveGlassColor;
        if (settings.bodyMode == GlassBodyMode.clear) {
          if (baseColor.a > 0) {
            canvas.drawPath(unionPath, Paint()..color = baseColor);
          }
        } else {
          final frostFloor = settings.effectiveFrost > 0
              ? (0.14 * settings.frostOpacity * vis)
              : 0.0;
          final fillAlpha = math
              .max(baseColor.a, math.max(0.10 * vis, frostFloor))
              .clamp(0.0, 0.85);
          if (fillAlpha > 0) {
            canvas.drawPath(
              unionPath,
              Paint()..color = baseColor.withValues(alpha: fillAlpha),
            );
          }
        }

        final whiten = (settings.whitenStrength * vis).clamp(0.0, 1.0);
        if (whiten > 0.005) {
          canvas.drawPath(
            unionPath,
            Paint()
              ..color = Color.fromRGBO(
                255,
                255,
                255,
                (whiten * 0.45).clamp(0.0, 0.65),
              ),
          );
        }

        if (hasNonFlatShape && vis > 0.01) {
          final luma = baseColor.r * 0.2126 +
              baseColor.g * 0.7152 +
              baseColor.b * 0.0722;
          final rimAlpha = ((luma >= 0.5 ? 0.32 : 0.18) * vis).clamp(0.0, 0.45);
          canvas.drawPath(
            unionPath,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.0
              ..color = Color.fromRGBO(255, 255, 255, rimAlpha),
          );
        }

        canvas.restore();
      }

      for (final (geometryRo, _, _, _) in shapes) {
        if (!geometryRo.attached) continue;
        geometryRo.paintShapeContents(this, ctx, off, insideGlass: true);
      }
      for (final (geometryRo, _, _, _) in shapes) {
        if (!geometryRo.attached) continue;
        geometryRo.paintShapeContents(this, ctx, off, insideGlass: false);
      }
    }

    final double frostProxy =
        settings.effectiveFrost * settings.frostOpacity.clamp(0.0, 1.0);
    final double blurSigma = math.max(settings.effectiveBlur, frostProxy);
    final bool inOpacityPass = hasEnclosingTranslucentOpacity(this);
    if (!inOpacityPass && blurSigma > 0.05) {
      if (_cachedBlur == null || _cachedBlurSigma != blurSigma) {
        _cachedBlur = ImageFilter.blur(
          tileMode: TileMode.mirror,
          sigmaX: blurSigma,
          sigmaY: blurSigma,
        );
        _cachedBlurSigma = blurSigma;
      }
      final blurLayer = (_loadingBlurHandle.layer ??= BackdropFilterLayer())
        ..backdropKey = null
        ..filter = _cachedBlur!;
      _loadingClipHandle.layer = context.pushClipPath(
        needsCompositing,
        offset,
        boundingBox,
        unionPath,
        (ctx, off) {
          ctx.pushLayer(blurLayer, paintBodyAndContents, off);
        },
        oldLayer: _loadingClipHandle.layer,
      );
    } else {
      releaseLoadingFallbackLayers();
      paintBodyAndContents(context, offset);
    }
  }

  @override
  void onCulledOffscreen() {
    _wasCulledOffscreen = true;
    _paintedInOpacityPass = false;
    _clearHoisted();
    _group?.leave(this);
    _group = null;
    _sharesBackdrop = false;
    _releaseBackdropLayers();
    releaseLoadingFallbackLayers();
    _disposeBakedShadow();
    _clearCachedPaths();
    _uniformsTransform = null;
    _uniformsPassRect = null;
  }

  /// Moves the last paint's screen-space uniforms to where an ancestor moved
  /// this layer without repainting it (a reused repaint boundary: layout or a
  /// scroll that only translated it), or when an ancestor glass layer opened,
  /// closed, or resized its backdrop pass later in the same paint flush, in the
  /// frame being composited.
  bool _updateAtComposite() {
    if (!attached) return false;
    // Stay silent while far outside a clipping scrollable viewport so
    // off-screen cards in SingleChildScrollView / wide cacheExtent never
    // trigger shader filter allocations or post-frame repaints until they
    // scroll into the pre-warm band.
    if (captureImage == null &&
        !debugPaintLiquidGlassGeometry &&
        isFarOutsideViewport(paintBounds)) {
      _hoistedSyncedTransform = null;
      _hoistedSyncedPassRect = null;
      return true;
    }
    if (_wasCulledOffscreen) {
      // Previously culled while far off-screen, now inside the viewport
      // pre-warm band (via scroll OR viewport expansion such as keyboard
      // dismissal where this layer's own screen transform did not change).
      _wasCulledOffscreen = false;
      _schedulePassRepaint();
      return true;
    }
    if (debugPaintLiquidGlassGeometry ||
        renderShader == null ||
        geometryImage == null ||
        captureImage != null) {
      return false;
    }
    // Single upward walk resolves both enclosing bounded backdrop pass and
    // translucent opacity status — zero extra tree walks vs the baseline path.
    final resolvedPass = resolveEnclosingPassForComposite();
    final inOpacityPass = resolvedPass.inOpacityPass;
    if (_paintedInOpacityPass) {
      if (inOpacityPass) {
        // Direct-canvas Paint.shader uses Picture-local coordinates, so
        // opacity ticks and translations require zero repaints.
        return true;
      }
      // Exited translucent opacity pass (e.g. static Opacity 0.5 → 1.0):
      // repaint once to restore live BackdropFilterLayer glass.
      _schedulePassRepaint();
      return true;
    } else if (inOpacityPass) {
      // Entered a translucent opacity pass without a pre-paint rebuild
      // (e.g. static Opacity 1.0 → 0.5). Neutralize stale BackdropFilter
      // layers on this frame so zero offset glass flashes, then repaint.
      _neutralizeBackdropLayersForOpacityTransition();
      _schedulePassRepaint();
      return true;
    }
    final shaderLayer = _shaderHandle.layer;
    final clipLayer = _clipRectLayerHandle.layer;
    if (shaderLayer == null || clipLayer == null) {
      return false;
    }
    final filterTransform = enclosingImageFilterTransform();
    final transform = filterTransform != null
        ? getTransformTo(filterTransform.child)
        : (layer?.currentTransform ?? getTransformTo(null));
    final passRect = resolvedPass.passRect;
    // Painted this frame where it is now and in the same backdrop pass:
    // the layers are already current.
    if (transform == _uniformsTransform && passRect == _uniformsPassRect) {
      return true;
    }
    // A move is repainted by the caller when this returns false. A change of
    // enclosing pass alone is not a move, so it has to ask for itself.
    final passChanged = passRect != _uniformsPassRect;
    bool needsFullPaint() {
      if (passChanged) {
        _schedulePassRepaint();
      }
      return false;
    }

    // For hoisted surfaces, Pass 1 lives in an earlier sibling
    // (GlassBackdropHoistSlot). Its _HoistContainerLayer runs
    // syncHoistedBeforeScene() right before adding Pass-1 layers to the scene:
    // if Pass 1 was already synchronized to this exact transform and passRect
    // without overlaps, we only need to update Pass 2's shader filter below.
    // Otherwise (overlap, rotation/scale, new enclosing pass) fall back to a
    // full paint so Pass 1 and Pass 2 stay in lockstep.
    if (_isHoisted) {
      final hoistSynced = _hoistedSyncedTransform != null &&
          MatrixUtils.matrixEquals(_hoistedSyncedTransform, transform) &&
          _hoistedSyncedPassRect == passRect;
      if (!hoistSynced) {
        return needsFullPaint();
      }
    }

    _uniformsTransform = null;
    _uniformsPassRect = null;
    final prevFrostActive = frostActive;
    final prevFrostBase = frostRowsBasePath;
    final prevFrostPhaseY = frostRowsPhaseOffsetY;
    _updateScaleState(transform, super.captureOriginInScreenSpace);
    writeScreenUniformsWith(
      screenTransform: transform,
      passLogical: passRect,
    );
    // uFrost.x or interleaved-row mode changed; that needs a full paint.
    if (frostActive != prevFrostActive ||
        (frostRowsBasePath != null) != (prevFrostBase != null)) {
      return needsFullPaint();
    }
    // Re-add the clips around changed layers instead of their retained copy.
    if (!_Recomposite.mark(clipLayer)) return needsFullPaint();
    if (!_isHoisted) {
      if (frostRowsBasePath case final base?) {
        final rowsLayer = _frostRowsLayerHandle.layer;
        final rowsOffsetLayer = _frostRowsOffsetHandle.layer;
        if (rowsLayer == null || rowsOffsetLayer == null) {
          return needsFullPaint();
        }
        final baseChanged = !identical(base, prevFrostBase);
        final phaseChanged = frostRowsPhaseOffsetY != prevFrostPhaseY;
        if (baseChanged || phaseChanged) {
          if (!_Recomposite.mark(_frostClipLayerHandle.layer)) {
            return needsFullPaint();
          }
          if (baseChanged) {
            _Recomposite.mark(rowsOffsetLayer);
            rowsLayer.clipPath = base;
          }
          if (phaseChanged) {
            rowsOffsetLayer.offset =
                _paintOffset + Offset(0, frostRowsPhaseOffsetY);
          }
        }
      }
    }
    // The filter holds the uniforms it was created with.
    shaderLayer.filter = createShaderImageFilter(
      renderShader!,
      filterQuality: FilterQuality.low,
    );
    _uniformsTransform = transform;
    _uniformsPassRect = passRect;
    return true;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (!attached) return;
    // Compute pass transform ONCE for this paint pass and reuse it across
    // _updateScaleState, writeScreenUniformsWith, and paintLiquidGlass.
    final screenTransform = computePassTransform();
    _updateScaleState(screenTransform, super.captureOriginInScreenSpace);
    paintScreenTransformHint = screenTransform;
    try {
      super.paint(context, offset);
    } finally {
      paintScreenTransformHint = null;
    }
  }

  @override
  void paintLiquidGlass(
    PaintingContext context,
    Offset offset,
    List<(RenderLiquidGlassGeometry, GeometryCache, Matrix4)> shapes,
    Rect boundingBox,
  ) {
    if (!attached) return;
    _wasCulledOffscreen = false;
    _paintOffset = offset;
    _uniformsTransform = lastPaintScreenTransform ?? computePassTransform();
    _uniformsPassRect = lastPaintPassRect;
    final inOpacityPass = lastPaintInOpacityPass && captureImage == null;
    final shared = _resolveSharing(
      inNestedPass: _uniformsPassRect != null || inOpacityPass,
    );

    // ── Pass 0: SDF Shadows ──────────────────────────────────────────────────
    if (shadows.isNotEmpty && geometryImage != null) {
      final analyticalRRect = _resolveAnalyticalShadowRRect(shapes);
      if (analyticalRRect != null) {
        if (_bakedShadow != null) {
          _disposeBakedShadow();
        }
        _paintAnalyticalShadows(
          context.canvas,
          offset,
          analyticalRRect,
          _shapePath(shapes),
        );
        _lastShadowWasAnalytical = true;
      } else {
        _paintShadows(
          context.canvas,
          offset,
          geometryImage!,
          geometryLocalBounds,
        );
        _lastShadowWasAnalytical = false;
      }
    } else {
      if (_bakedShadow != null || _lastShadowGeometry != null) {
        _disposeBakedShadow();
      } else {
        _lastShadowWasAnalytical = false;
      }
    }

    // ── Translucent OpacityLayer direct-canvas path (#607) ───────────────────
    // Under an ancestor Opacity / FadeTransition (0 < alpha < 255), Impeller
    // opens an unbounded tight-coverage SaveLayer whose origin shifts with
    // shadows / clipExpansion / padding and whose buffer contains no live
    // screen backdrop. Bypass BackdropFilterLayer entirely and paint the
    // render shader directly onto context.canvas in Picture-local coordinates.
    if (inOpacityPass) {
      _clearHoisted();
      _releaseBackdropLayers();
      backdropPassClipRectLocal = null;
      _paintedInOpacityPass = true;
      paintLiquidGlassInOpacityPass(context, offset, shapes);
      return;
    }
    _paintedInOpacityPass = false;

    // ── Pass 1a: Blur ────────────────────────────────────────────────────────
    // Use Flutter's native ImageFilter.blur for smooth, multi-pass Gaussian
    // quality (the inline 9-tap shader approximation was pixelated with text).
    // Clip tightly to the actual pill shape path — no expansion needed here.
    //
    // Under a frost the render shader blurs the ghost itself, from the sharp
    // rows the frost pass leaves (see Pass 1b), so there is no blur pass
    // unless the blur is wider than the shader takes.
    final frostBase = frostRowsBasePath;
    final frostPhaseY = frostRowsPhaseOffsetY;
    final bool needsFrostPass = frostActive;
    final bool needsFrostRows = frostBase != null;
    final bool needsBlurPass = settings.effectiveBlur > 0 &&
        (!needsFrostPass ||
            settings.effectiveBlur * devicePixelRatio >
                LiquidGlassRenderObject.frostGhostMaxSigma);
    final bool hasPass1 = needsBlurPass || needsFrostPass;
    _group?.setMemberHasPass1(this, hasPass1);

    bool hasInsideGlass = false;
    for (final (g, _, _) in shapes) {
      if (g.hasInsideGlassContent) {
        hasInsideGlass = true;
        break;
      }
    }

    // Check Pass-1 hoisting eligibility: when this layer shares a backdrop
    // group that has a GlassBackdropHoistSlot, has Pass 1 blur/frost with no
    // inside-glass children, has a pure translation to the hoist host, and does
    // not overlap any other hoisted member, paint Pass 1 into the group's
    // hoisted ContainerLayer (ahead of all Pass-2 shaders) so Pass 2 can share
    // _group.glassKey (reducing N + 1 full-screen copies to 2 total).
    Offset? hostTranslation;
    Rect? rectInHost;
    Rect? hoistViewportClipInHost;
    bool willHoist = false;
    if (shared &&
        _hoistAllowed &&
        _uniformsPassRect == null &&
        _group != null &&
        _group!.hasHoistHost &&
        hasPass1 &&
        captureImage == null &&
        !hasInsideGlass) {
      final hostBox = _group!.hoistHostBox;
      if (hostBox != null) {
        hostTranslation = _pureTranslationTo(hostBox);
        if (hostTranslation != null) {
          // getTransformTo(hostBox) already maps this layer's local (0, 0) to
          // hostBox's local coordinates (whose _HoistContainerLayer carries
          // hostBox's own paint offset), so never add `offset` again.
          rectInHost = boundingBox.shift(hostTranslation);
          final clipInfo = _resolveHoistViewportClip(hostBox, rectInHost);
          if (clipInfo.visible &&
              !_group!.overlapsOtherHoisted(this, rectInHost)) {
            hoistViewportClipInHost = clipInfo.straddleClip;
            willHoist = true;
          }
        }
      }
    }

    final bool hoistModeChanged = _isHoisted != willHoist;
    final bool frostRowModeChanged =
        needsFrostPass && _lastFrostUsedRows != needsFrostRows;
    if (hoistModeChanged) {
      // Detach leaf backdrop layers and clear cached clip/offset handles so
      // no child Layer is reparented across inline and hoisted containers in
      // the same frame.
      _blurLayerHandle.layer?.remove();
      _frostLayerHandle.layer?.remove();
      _weightLayerHandle.layer?.remove();
      _clipPathLayerHandle.layer = null;
      _frostClipLayerHandle.layer = null;
      _frostRowsOffsetHandle.layer = null;
      _frostRowsLayerHandle.layer = null;
    } else if (frostRowModeChanged) {
      // Detach frost leaf layers before switching between interleaved
      // FrostRows clip layers and direct full-shape frost inside
      // _frostClipLayerHandle.
      _frostLayerHandle.layer?.remove();
      _weightLayerHandle.layer?.remove();
      _frostRowsOffsetHandle.layer = null;
      _frostRowsLayerHandle.layer = null;
    }

    PaintingContext pass1Context = context;
    Offset pass1Offset = offset;
    _HoistMemberLayer? hoistOffsetLayer;
    _HoistPaintingContext? hoistPaintingContext;
    if (willHoist) {
      hoistOffsetLayer = (_hoistedPass1Handle.layer ??= _HoistMemberLayer())
        ..offset = hostTranslation!
        ..localClipRect = hoistViewportClipInHost?.shift(-hostTranslation);
      hoistOffsetLayer.removeAllChildren();
      hoistPaintingContext = _HoistPaintingContext(
        hoistOffsetLayer,
        boundingBox,
      );
      pass1Context = hoistPaintingContext;
      pass1Offset = Offset.zero;
    } else {
      _clearHoisted();
    }

    if (needsBlurPass) {
      final blurSigma = settings.effectiveBlur;
      // Reuse cached blur filter when sigma hasn't changed.
      if (_cachedBlur == null || _cachedBlurSigma != blurSigma) {
        _cachedBlur = ImageFilter.blur(
          tileMode: TileMode.mirror,
          sigmaX: blurSigma,
          sigmaY: blurSigma,
        );
        _cachedBlurSigma = blurSigma;
      }

      final blurLayer = (_blurLayerHandle.layer ??= BackdropFilterLayer())
        // Outside a group the key is this layer's own BackdropGroup. A group
        // member that does not share this frame (alone, or in a render pass
        // of its own) — or any layer inside an enclosing BackdropFilter pass —
        // must not bind a BackdropKey.
        ..backdropKey = _uniformsPassRect == null && (shared || !sharedBackdrop)
            ? backdropKey
            : null
        ..filter = _cachedBlur!;

      _clipPathLayerHandle.layer = pass1Context.pushClipPath(
        needsCompositing,
        pass1Offset,
        boundingBox,
        _shapePath(shapes),
        (context, offset) {
          context.pushLayer(
            blurLayer,
            (context, offset) {
              if (!willHoist) {
                paintShapeContents(context, offset, shapes, insideGlass: true);
              }
            },
            offset,
          );
        },
        oldLayer: _clipPathLayerHandle.layer,
      );
    } else if (needsFrostPass) {
      _blurLayerHandle.layer = null;
      if (!willHoist) {
        // Straight onto the backdrop, where the frost will read it.
        _clipPathLayerHandle.layer = context.pushClipPath(
          needsCompositing,
          offset,
          boundingBox,
          _shapePath(shapes),
          (context, offset) {
            paintShapeContents(context, offset, shapes, insideGlass: true);
          },
          oldLayer: _clipPathLayerHandle.layer,
        );
      } else {
        _clipPathLayerHandle.layer = null;
      }
    } else {
      _blurLayerHandle.layer = null;
      _clipPathLayerHandle.layer = null;
    }

    // ── Pass 1b: Frost ───────────────────────────────────────────────────────
    if (needsFrostPass) {
      // Inside a shared GlassBackdropGroup, keep every member's frost sigma
      // locked to settings.effectiveFrost so Impeller's BackdropKey filter
      // cache (all_filters_equal) runs the full-screen frost blur ONCE for the
      // entire group instead of busting the cache on a 0.5 pt height delta.
      final frostSigma = shared
          ? settings.effectiveFrost
          : resolvedFaceOptics.effectiveFrostSigma;
      if (_cachedFrost == null || _cachedFrostSigma != frostSigma) {
        _cachedSharedFrost = null;
        _cachedFrost = ImageFilter.blur(
          tileMode: TileMode.mirror,
          sigmaX: frostSigma,
          sigmaY: frostSigma,
        );
        _cachedFrostSigma = frostSigma;
      }
      final weight = settings.frostWeight;
      final weighted = weight != 1.0 && weight > 0;
      if (weighted && (_cachedWeight == null || _cachedWeightValue != weight)) {
        // alpha = base + slope * luma, with white weighing `weight` times
        // black and the heavier end at 1.
        final base = weight > 1 ? 1 / weight : 1.0;
        final slope = weight > 1 ? 1 - 1 / weight : weight - 1;
        _cachedWeight = ColorFilter.matrix(<double>[
          1, 0, 0, 0, 0, //
          0, 1, 0, 0, 0, //
          0, 0, 1, 0, 0, //
          slope * 0.2126, slope * 0.7152, slope * 0.0722, base, 0, //
        ]);
        _cachedWeightValue = weight;
        _cachedSharedFrost = null;
      }
      ImageFilter frostFilter = _cachedFrost!;
      if (shared && weighted) {
        frostFilter = _cachedSharedFrost ??= ImageFilter.compose(
          outer: _cachedFrost!,
          inner: _cachedWeight!,
        );
      }
      final frostLayer = (_frostLayerHandle.layer ??= BackdropFilterLayer())
        ..backdropKey = shared ? backdropKey : null
        ..blendMode = weighted ? BlendMode.src : BlendMode.srcOver
        ..filter = frostFilter;

      if (weighted && !shared) {
        (_weightLayerHandle.layer ??= BackdropFilterLayer())
          ..backdropKey = null
          ..blendMode = BlendMode.dstIn
          ..filter = _cachedWeight!;
      } else {
        _weightLayerHandle.layer = null;
      }

      _frostClipLayerHandle.layer = pass1Context.pushClipPath(
        needsCompositing,
        pass1Offset,
        boundingBox,
        _shapePath(shapes),
        (context, offset) {
          if (_weightLayerHandle.layer case final weightLayer?) {
            context.pushLayer(weightLayer, (context, offset) {}, offset);
          }
          if (frostBase != null) {
            final rowsOffsetLayer = (_frostRowsOffsetHandle.layer ??=
                _OffsetLayer())
              ..offset = offset + Offset(0, frostPhaseY);
            context.pushLayer(
              rowsOffsetLayer,
              (context, offset) {
                _frostRowsLayerHandle.layer = context.pushClipPath(
                  needsCompositing,
                  offset,
                  boundingBox,
                  frostBase,
                  (context, offset) {
                    context.pushLayer(frostLayer, (context, offset) {}, offset);
                  },
                  clipBehavior: Clip.hardEdge,
                  oldLayer: _frostRowsLayerHandle.layer,
                );
              },
              Offset.zero,
            );
          } else {
            _frostRowsOffsetHandle.layer = null;
            _frostRowsLayerHandle.layer = null;
            context.pushLayer(frostLayer, (context, offset) {}, offset);
          }
        },
        oldLayer: _frostClipLayerHandle.layer ??
            (needsCompositing ? _ClipPathLayer() : null),
      );
      _lastFrostUsedRows = needsFrostRows;
    } else {
      _lastFrostUsedRows = false;
      _frostLayerHandle.layer = null;
      _weightLayerHandle.layer = null;
      _frostClipLayerHandle.layer = null;
      _frostRowsOffsetHandle.layer = null;
      _frostRowsLayerHandle.layer = null;
    }

    if (willHoist) {
      hoistPaintingContext!.finish();
      _group!.setHoisted(
        this,
        hoistOffsetLayer!,
        rectInHost!,
        query: _queryHoistComposite,
        apply: _applyHoistComposite,
        hide: _hideHoistComposite,
      );
      _isHoisted = true;
      _hoistedSyncedTransform = _uniformsTransform;
      _hoistedSyncedPassRect = _uniformsPassRect;
    }

    // ── Pass 2: Glass refraction + lighting shader ────────────────────────────
    // Inflate the clip rect by _clipExpansion so jelly squash-and-stretch can
    // push deformed pixels beyond the tight bounding box without a hard clip
    // edge. For static glass _clipExpansion == EdgeInsets.zero (no-op).
    final clipRect = _clipExpansion == EdgeInsets.zero
        ? boundingBox
        : Rect.fromLTRB(
            boundingBox.left - _clipExpansion.left,
            boundingBox.top - _clipExpansion.top,
            boundingBox.right + _clipExpansion.right,
            boundingBox.bottom + _clipExpansion.bottom,
          );

    // Capture path: when a pre-captured background image is available, bypass
    // the BackdropFilterLayer entirely and draw the shader directly onto the
    // canvas, binding the captured image as uBackgroundTexture (slot 0).
    // This eliminates the live compositor read, making the indicator rendering
    // deterministic and immune to Impeller compositor ordering bugs (#99).
    //
    // IMPORTANT: skip the capture path when the ancestor transform applies a scale
    // (e.g. during a CupertinoSheet drag). The capture image's UV coordinates are
    // computed relative to the layer's original bounds. When scaled, FlutterFragCoord()
    // shifts relative to the baked UV constants, sending samples out of range →
    // The captureImage path correctly maps coordinates on Impeller, but suffers from
    // double-scaling if the ancestor transform applies a scale (like CupertinoSheet drag),
    // because the captureImage itself is captured unscaled.
    // To fix this, we snapshot the layer's unscaled transform on every paint
    // via _updateScaleState. The moment a 3D perspective scale is applied,
    // the snapshot stops updating. The matteTransform and
    // captureOriginInScreenSpace getters then return the last known unscaled
    // coordinates, perfectly neutralising the double-scale artifact.

    if (captureImage case final capture?) {
      paintLiquidGlassWithCapture(
        context,
        offset,
        shapes,
        clipRect,
        capture,
      );
      // paintLiquidGlassWithCapture handles all three passes (blur, shader, contents).
      // Release the stale BackdropFilter layer handles so the engine can collect
      // the offscreen surface when we're no longer using the backdrop path.
      _shaderHandle.layer = null;
      _clipRectLayerHandle.layer = null;
      // Capture path does not open a live backdrop pass — clear so that
      // descendant glass does not inherit a stale pass rect.
      backdropPassClipRectLocal = null;
      return;
    }
    // BackdropFilter path (default): live compositor read via BackdropFilterLayer.
    // Publish the clip rect so descendant premium glass can find the pass their
    // FlutterFragCoord() is relative to (see enclosingBackdropPassRect).
    backdropPassClipRectLocal = clipRect;
    final bool sharePass2 = _shouldSharePass2(
      shared: shared,
      hasPass1: hasPass1,
    );
    final shaderLayer = (_shaderHandle.layer ??= BackdropFilterLayer())
      ..backdropKey = sharePass2 ? _group!.glassKey : null
      ..filter = createShaderImageFilter(
        renderShader!,
        filterQuality: FilterQuality.low,
      );

    _clipRectLayerHandle.layer = context.pushClipRect(
      needsCompositing,
      offset,
      clipRect,
      (context, offset) {
        context.pushLayer(
          shaderLayer,
          (context, offset) {
            paintShapeContents(context, offset, shapes, insideGlass: false);
          },
          offset,
        );
      },
      oldLayer: _clipRectLayerHandle.layer ??
          (needsCompositing ? _ClipRectLayer() : null),
    );
  }

  /// Whether the most recent Pass 0 shadow draw used the zero-VRAM analytical
  /// `RRectBlur` path instead of a geometry-matte `saveLayer` / baked image.
  @visibleForTesting
  bool get debugLastShadowWasAnalytical => _lastShadowWasAnalytical;

  /// Returns a uniform positive 2D scale factor when [m] consists strictly of
  /// uniform positive scale and 2D translation (zero rotation, skew, flip, or
  /// perspective), or `null` otherwise.
  static double? _uniformPositive2DScale(Matrix4 m) {
    final s = m.storage;
    const eps = 1e-4;
    final sx = s[0];
    final sy = s[5];
    if (sx <= 0 ||
        sy <= 0 ||
        (sx - sy).abs() > eps ||
        s[1].abs() > eps ||
        s[2].abs() > eps ||
        s[3].abs() > eps ||
        s[4].abs() > eps ||
        s[6].abs() > eps ||
        s[7].abs() > eps ||
        s[8].abs() > eps ||
        s[9].abs() > eps ||
        (s[10] - 1.0).abs() > eps ||
        s[11].abs() > eps ||
        s[14].abs() > eps ||
        (s[15] - 1.0).abs() > eps) {
      return null;
    }
    return sx;
  }

  /// Resolves a single layer-local uniform-radius [RRect] when [shapes]
  /// qualifies for Impeller's closed-form analytical `RRectBlurContents`
  /// shadow path (zero `saveLayer`, zero offscreen blur pass, zero VRAM).
  ///
  /// Falls back (`null`) for multi-shape blended metaballs, asymmetric corners,
  /// non-circular ovals, rotated or non-uniformly-scaled shapes (e.g. 1D jelly),
  /// or razor-sharp custom shadows (`blurSigma < 1 pt`) on superellipses.
  RRect? _resolveAnalyticalShadowRRect(
    List<(RenderLiquidGlassGeometry, GeometryCache, Matrix4)> shapes,
  ) {
    (RenderLiquidGlassGeometry, GeometryCache, Matrix4)? single;
    for (final entry in shapes) {
      if (!entry.$1.attached) continue;
      if (single != null) return null;
      single = entry;
    }
    if (single == null) return null;
    final (_, cache, geoToLayer) = single;
    if (cache.shapes.length != 1) return null;
    final shapeGeo = cache.shapes.single;

    final geoScale = _uniformPositive2DScale(geoToLayer);
    if (geoScale == null) return null;
    final shapeScale = shapeGeo.shapeToGeometry == null
        ? 1.0
        : _uniformPositive2DScale(shapeGeo.shapeToGeometry!);
    if (shapeScale == null) return null;
    final totalScale = geoScale * shapeScale;

    final rect = MatrixUtils.transformRect(geoToLayer, shapeGeo.shapeBounds);
    if (rect.isEmpty) return null;

    final double maxR = math.min(rect.width, rect.height) * 0.5;
    for (final s in shadows) {
      if (s.color.a > 0 && s.blurStyle != BlurStyle.normal) return null;
    }
    final shape = shapeGeo.shape;
    final double radius;
    switch (shape) {
      case LiquidRoundedRectangle():
        radius = (shapeGeo.rawCornerRadius * totalScale).clamp(0.0, maxR);
      case LiquidRoundedSuperellipse():
        for (final s in shadows) {
          if (s.color.a > 0 && s.blurSigma < 1.0) return null;
        }
        radius = (shapeGeo.rawCornerRadius * totalScale).clamp(0.0, maxR);
      case LiquidOval():
        if ((rect.width - rect.height).abs() > 0.5) return null;
        radius = maxR;
      case LiquidVerticalRoundedRectangle():
      case LiquidVerticalRoundedSuperellipse():
        if ((shapeGeo.rawCornerRadius - shapeGeo.rawBottomCornerRadius).abs() >
            0.5) {
          return null;
        }
        if (shape is LiquidVerticalRoundedSuperellipse) {
          for (final s in shadows) {
            if (s.color.a > 0 && s.blurSigma < 1.0) return null;
          }
        }
        radius = (shapeGeo.rawCornerRadius * totalScale).clamp(0.0, maxR);
      case LiquidArrowedRoundedSuperellipse():
        return null;
    }
    return RRect.fromRectAndRadius(rect, Radius.circular(radius));
  }

  /// Draws [shadows] analytically via Impeller's `RRectBlurContents` (`drawRRect`
  /// + `MaskFilter.blur`) clipped strictly outside [shapePath] via a cached
  /// even-odd stencil path — avoiding `saveLayer`, offscreen blur passes, and
  /// per-card baked shadow textures on Light-mode scrolling glass lists.
  void _paintAnalyticalShadows(
    Canvas canvas,
    Offset offset,
    RRect rrect,
    Path shapePath,
  ) {
    final shadowScale = resolvedFaceOptics.shadowOpacityScale;
    final rect = rrect.outerRect;
    Rect? area;
    for (final shadow in shadows) {
      if (shadow.color.a == 0) continue;
      final clip = _shadowClip(rect, shadow);
      area = area == null ? clip : area.expandToInclude(clip);
    }
    if (area == null) return;
    // Guarantee [shapePath] lies strictly inside [area] even under large
    // shadow offsets so PathFillType.evenOdd punches out the full interior.
    area = area.expandToInclude(rect.inflate(1.0));

    final Path outsideClip;
    if (identical(_cachedShadowOutsideShapePath, shapePath) &&
        _cachedShadowOutsideArea == area &&
        _cachedShadowOutsideClip != null) {
      outsideClip = _cachedShadowOutsideClip!;
    } else {
      outsideClip = Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(area)
        ..addPath(shapePath, Offset.zero);
      _cachedShadowOutsideShapePath = shapePath;
      _cachedShadowOutsideArea = area;
      _cachedShadowOutsideClip = outsideClip;
    }

    canvas.save();
    if (offset != Offset.zero) {
      canvas.translate(offset.dx, offset.dy);
    }
    canvas.clipPath(outsideClip);
    for (final shadow in shadows) {
      if (shadow.color.a == 0) continue;
      final Color effectiveColor = shadowScale >= 0.999
          ? shadow.color
          : shadow.color.withValues(
              alpha: (shadow.color.a * shadowScale).clamp(0.0, 1.0),
            );
      final shiftedRect =
          rect.shift(shadow.offset).inflate(shadow.spreadRadius);
      if (shiftedRect.width <= 0 || shiftedRect.height <= 0) continue;
      final maxR = math.min(shiftedRect.width, shiftedRect.height) * 0.5;
      final r = (rrect.tlRadiusX + shadow.spreadRadius).clamp(0.0, maxR);
      final paint = Paint()..color = effectiveColor;
      if (shadow.blurSigma > 0) {
        paint.maskFilter = MaskFilter.blur(BlurStyle.normal, shadow.blurSigma);
      }
      canvas.drawRRect(
        RRect.fromRectAndRadius(shiftedRect, Radius.circular(r)),
        paint,
      );
    }
    canvas.restore();
  }

  /// Paints analytical RRect shadows directly, for pixel-parity tests.
  @visibleForTesting
  void debugPaintAnalyticalShadows(
    Canvas canvas,
    Offset offset,
    RRect rrect,
    Path shapePath,
  ) =>
      _paintAnalyticalShadows(canvas, offset, rrect, shapePath);

  /// Returns the sole non-transparent [BoxShadow] in [shadows], or `null` if
  /// zero or multiple shadows have non-zero alpha.
  BoxShadow? _singleVisibleShadow() {
    BoxShadow? single;
    for (final s in shadows) {
      if (s.color.a <= 0) continue;
      if (single != null) return null;
      single = s;
    }
    return single;
  }

  /// Draws [shadows] under the glass.
  ///
  /// While the geometry changes from frame to frame (a jelly squash, a morph)
  /// they are drawn live. Once the same geometry image is painted a second
  /// time they are drawn once into an image and that image is drawn from
  /// then on: same pixels, but no saveLayer and no blur per frame.
  ///
  /// For a single visible shadow (all standard iOS 26/27 surface and popover
  /// presets), the shadow texture is baked once at unit alpha (`1.0`) and
  /// modulated via [Paint.color] alpha on draw — eliminating per-frame
  /// `toImageSync` texture re-bakes whenever `GlassMaterializeScope` or
  /// `shadowOpacityScale` animates shadow opacity.
  void _paintShadows(
    Canvas canvas,
    Offset offset,
    ui.Image geometry,
    Rect bounds,
  ) {
    final shadowScale = resolvedFaceOptics.shadowOpacityScale;
    // A followed matte keeps [geometry] across frames while [bounds] scales
    // with the press spring: only bake once both image and bounds hold still,
    // otherwise every followed frame would re-bake a blurred shadow texture.
    final stable =
        identical(geometry, _lastShadowGeometry) && bounds == _lastShadowBounds;
    _lastShadowGeometry = geometry;
    _lastShadowBounds = bounds;
    if (stable) {
      final single = _singleVisibleShadow();
      if (single != null) {
        final effectiveAlpha = (single.color.a * shadowScale).clamp(0.0, 1.0);
        if (effectiveAlpha <= 0) return;
        final unitShadow = BoxShadow(
          color: single.color.withValues(alpha: 1.0),
          offset: single.offset,
          blurRadius: single.blurRadius,
          spreadRadius: single.spreadRadius,
          blurStyle: single.blurStyle,
        );
        if (!identical(_bakedShadowGeometry, geometry) ||
            _bakedShadowUnitSingle != unitShadow ||
            _bakedShadowBounds != bounds ||
            _bakedShadowDpr != devicePixelRatio) {
          _bakeShadows(
            geometry,
            bounds,
            1.0,
            overrideShadows: <BoxShadow>[unitShadow],
            unitSingleKey: unitShadow,
          );
        }
        if (_bakedShadow case final baked?) {
          _bakedShadowModulatedPaint.color =
              Color.fromRGBO(255, 255, 255, effectiveAlpha);
          canvas.drawImageRect(
            baked,
            Rect.fromLTWH(
                0, 0, baked.width.toDouble(), baked.height.toDouble()),
            _bakedShadowRect.shift(offset),
            _bakedShadowModulatedPaint,
          );
          return;
        }
      } else {
        if (!identical(_bakedShadowGeometry, geometry) ||
            _bakedShadowUnitSingle != null ||
            !listEquals(_bakedShadowList, shadows) ||
            _bakedShadowBounds != bounds ||
            _bakedShadowDpr != devicePixelRatio ||
            _bakedShadowOpacityScale != shadowScale) {
          _bakeShadows(geometry, bounds, shadowScale);
        }
        if (_bakedShadow case final baked?) {
          canvas.drawImageRect(
            baked,
            Rect.fromLTWH(
                0, 0, baked.width.toDouble(), baked.height.toDouble()),
            _bakedShadowRect.shift(offset),
            _bakedShadowDrawPaint,
          );
          return;
        }
      }
    } else if (_bakedShadow != null) {
      // Geometry or bounds moved (e.g. a followed press scale): drop any stale
      // baked shadow texture and draw live until both hold still again.
      _bakedShadow!.dispose();
      _bakedShadow = null;
      _bakedShadowGeometry = null;
    }
    _drawShadows(canvas, bounds.shift(offset), geometry, shadowScale);
  }

  void _bakeShadows(
    ui.Image geometry,
    Rect bounds,
    double shadowScale, {
    List<BoxShadow>? overrideShadows,
    BoxShadow? unitSingleKey,
  }) {
    _bakedShadow?.dispose();
    _bakedShadow = null;
    _bakedShadowGeometry = geometry;
    _bakedShadowUnitSingle = unitSingleKey;
    _bakedShadowList = unitSingleKey == null ? List.of(shadows) : null;
    _bakedShadowBounds = bounds;
    _bakedShadowDpr = devicePixelRatio;
    _bakedShadowOpacityScale = shadowScale;

    final activeShadows = overrideShadows ?? shadows;
    Rect? area;
    for (final shadow in activeShadows) {
      if (shadow.color.a == 0) continue;
      final clip = _shadowClip(bounds, shadow);
      area = area == null ? clip : area.expandToInclude(clip);
    }
    if (area == null || !area.isFinite) return;
    final dpr = devicePixelRatio;
    final width = (area.width * dpr).ceil();
    final height = (area.height * dpr).ceil();
    if (width <= 0 || height <= 0) return;
    // Whole physical pixels, so the image is drawn back unscaled.
    final rect = Rect.fromLTWH(area.left, area.top, width / dpr, height / dpr);

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)
      ..scale(dpr)
      ..translate(-rect.left, -rect.top);
    _drawShadows(
      canvas,
      bounds,
      geometry,
      shadowScale,
      overrideShadows: activeShadows,
    );
    final picture = recorder.endRecording();
    try {
      _bakedShadow = picture.toImageSync(width, height);
    } finally {
      picture.dispose();
    }
    _bakedShadowRect = rect;
  }

  /// Paints the shadows as a paint pass would, for tests: [geometry] stands
  /// in for the geometry matte and [bounds] for where it lies.
  @visibleForTesting
  void debugPaintShadows(
    Canvas canvas,
    Offset offset,
    ui.Image geometry,
    Rect bounds,
  ) =>
      _paintShadows(canvas, offset, geometry, bounds);

  /// The image the shadows are baked into, once the geometry held still.
  @visibleForTesting
  ui.Image? get debugBakedShadow => _bakedShadow;

  static final Paint _bakedShadowDrawPaint = Paint()
    ..filterQuality = FilterQuality.low;
  static final Paint _bakedShadowModulatedPaint = Paint()
    ..filterQuality = FilterQuality.low;
  static final Paint _shadowLayerPaint = Paint();
  static final Paint _shadowCutoutPaint = Paint()..blendMode = BlendMode.dstOut;

  static Rect _shadowClip(Rect bounds, BoxShadow shadow) =>
      // 3 * blurSigma covers 99.7% of the Gaussian tail (previously blurRadius * 3
      // inflated to ~5.2 sigma, wasting 21-34% shadow texture area/VRAM).
      bounds
          .shift(shadow.offset)
          .inflate(shadow.spreadRadius + (shadow.blurSigma * 3).ceil());

  void _drawShadows(
    Canvas canvas,
    Rect bounds,
    ui.Image geometry,
    double shadowScale, {
    List<BoxShadow>? overrideShadows,
  }) {
    final activeShadows = overrideShadows ?? shadows;
    Rect? area;
    for (final shadow in activeShadows) {
      if (shadow.color.a == 0) continue;
      final clip = _shadowClip(bounds, shadow);
      area = area == null ? clip : area.expandToInclude(clip);
    }
    if (area == null) return;

    final src = Rect.fromLTWH(
      0,
      0,
      geometry.width.toDouble(),
      geometry.height.toDouble(),
    );

    // Single saveLayer + single dstOut cutout for all shadows in this layer
    // (cuts live animating shadow passes from N saveLayers to 1).
    canvas.saveLayer(area, _shadowLayerPaint);
    for (final shadow in activeShadows) {
      if (shadow.color.a == 0) continue;
      final Color effectiveColor = shadowScale >= 0.999
          ? shadow.color
          : shadow.color.withValues(
              alpha: (shadow.color.a * shadowScale).clamp(0.0, 1.0),
            );

      // 1. Draw the geometry matte as a blurred, tinted shadow
      final shadowPaint = Paint()
        ..colorFilter = ColorFilter.mode(effectiveColor, BlendMode.srcIn)
        ..imageFilter = ImageFilter.blur(
          sigmaX: shadow.blurSigma,
          sigmaY: shadow.blurSigma,
          tileMode: TileMode.decal,
        );
      canvas.drawImageRect(
        geometry,
        src,
        bounds.shift(shadow.offset),
        shadowPaint,
      );
    }

    // 2. GPU Cutout (dstOut): punch out the interior using the same geometry
    // matte to prevent the glass from blurring its own shadow (dirty rim).
    canvas.drawImageRect(
      geometry,
      src,
      bounds,
      _shadowCutoutPaint,
    );

    canvas.restore();
  }

  @override
  void dispose() {
    _clearHoisted();
    _disposeBakedShadow();
    _releaseBackdropLayers();
    releaseLoadingFallbackLayers();
    _wasCulledOffscreen = false;
    _paintedInOpacityPass = false;
    _uniformsTransform = null;
    _uniformsPassRect = null;
    _clearCachedPaths();
    backdropPassClipRectLocal = null;
    super.dispose();
  }
}

/// A layer that can be re-added to the scene being built, in place of its
/// retained copy, when a layer below it changed during compositing.
///
/// [Layer.markNeedsAddToScene] does not propagate to the parent. That is
/// enough here because the parent these clips share with the
/// [GeometryTransformTrackingLayer] is re-added on every frame:
/// [Layer.updateSubtreeNeedsAddToScene] marks it for the tracking layer's
/// [Layer.alwaysNeedsAddToScene].
mixin _Recomposite on Layer {
  /// Marks [layer] to be re-added; false when it is not a [_Recomposite].
  static bool mark(Layer? layer) {
    if (layer case final _Recomposite layer) {
      layer.markNeedsAddToScene();
      return true;
    }
    return false;
  }
}

class _ClipRectLayer = ClipRectLayer with _Recomposite;

class _ClipPathLayer = ClipPathLayer with _Recomposite;

class _OffsetLayer = OffsetLayer with _Recomposite;

/// Hoisted Pass-1 wrapper layer owned by a [RenderLiquidGlassLayer] and
/// attached inside [RenderGlassBackdropHoistSlot]'s container.
///
/// Applies an optional hardware scissor clip ([localClipRect]) when the
/// hoisted glass surface straddles a smaller clipping ancestor (such as an
/// inset `ListView` viewport) so hoisted frost never bleeds past the viewport
/// edge. When [localClipRect] is `null`, delegates straight to
/// [OffsetLayer.addToScene] with zero extra scene commands.
class _HoistMemberLayer extends OffsetLayer with _Recomposite {
  Rect? _localClipRect;
  Rect? get localClipRect => _localClipRect;
  set localClipRect(Rect? value) {
    if (_localClipRect == value) return;
    _localClipRect = value;
    markNeedsAddToScene();
  }

  ui.ClipRectEngineLayer? _clipEngineLayer;

  @override
  void addToScene(ui.SceneBuilder builder) {
    final clip = _localClipRect;
    if (clip == null) {
      _clipEngineLayer?.dispose();
      _clipEngineLayer = null;
      super.addToScene(builder);
      return;
    }
    engineLayer = builder.pushOffset(
      offset.dx,
      offset.dy,
      oldLayer: engineLayer as ui.OffsetEngineLayer?,
    );
    final oldClip = _clipEngineLayer;
    _clipEngineLayer = builder.pushClipRect(
      clip,
      clipBehavior: Clip.hardEdge,
      oldLayer: oldClip,
    );
    if (!identical(oldClip, _clipEngineLayer)) {
      oldClip?.dispose();
    }
    addChildrenToScene(builder);
    builder.pop();
    builder.pop();
  }

  @override
  void dispose() {
    _clipEngineLayer?.dispose();
    _clipEngineLayer = null;
    super.dispose();
  }
}

class _HoistPaintingContext extends PaintingContext {
  _HoistPaintingContext(super.containerLayer, super.estimatedBounds);

  void finish() => stopRecordingIfNeeded();
}
