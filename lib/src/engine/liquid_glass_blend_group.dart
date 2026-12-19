// Copyright 2024-2025 Tim Lehmann for whynotmake.it
//
// SPDX-License-Identifier: MIT
//
// Originally from liquid_glass_renderer (whynotmake.it).
// Maintained and evolved in-tree for liquid_glass_widgets.
// See lib/src/engine/ATTRIBUTION.md for provenance and modification history.

// ignore_for_file: public_member_api_docs

import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import '../../constants/glass_defaults.dart';
import '../renderer/fragment_shader_extensions.dart';
import 'glass_face_optics.dart';
import 'internal/transform_tracking_repaint_boundary_mixin.dart';
import 'liquid_glass.dart';
import 'liquid_glass_render_scope.dart';
import 'liquid_glass_settings.dart';
import 'liquid_shape.dart';
import 'multi_shader_builder.dart';
import 'render_liquid_glass_geometry.dart';
import 'rendering/liquid_glass_render_object.dart';
import 'shaders.dart';

/// A widget that groups multiple liquid glass shapes for blending.
///
/// Any [LiquidGlass.grouped] widgets inside this group will blend together.
///
/// This widget will expect a parent [LiquidGlassLayer] to render the liquid
/// glass effect on.
class LiquidGlassBlendGroup extends StatefulWidget {
  /// Creates a new [LiquidGlassBlendGroup].
  const LiquidGlassBlendGroup({
    required this.child,
    this.blend = 20.0,
    super.key,
  });

  /// The amount of blending between shapes in this group.
  ///
  /// Roughly corresponds to distance of logical pixels at which shapes start to
  /// blend.
  final double blend;

  /// The child widget containing liquid glass shapes.
  final Widget child;

  /// Maximum number of shapes supported per layer.
  static const int maxShapesPerLayer = 16;

  /// Retrieves the [GlassGroupLink] from the nearest ancestor
  /// [LiquidGlassBlendGroup].
  ///
  /// Can be used by child shapes to register themselves for blending.
  static GlassGroupLink of(BuildContext context) {
    final inherited = _InheritedLiquidGlassBlendGroup.of(context);
    assert(inherited != null, 'No LiquidGlassBlendGroup found in context');
    return inherited!.link;
  }

  /// Retrieves the [GlassGroupLink] from the nearest ancestor
  /// [LiquidGlassBlendGroup], or null if none is found.
  static GlassGroupLink? maybeOf(BuildContext context) {
    final inherited = _InheritedLiquidGlassBlendGroup.of(context);
    return inherited?.link;
  }

  @override
  State<LiquidGlassBlendGroup> createState() => _LiquidGlassBlendGroupState();
}

class _LiquidGlassBlendGroupState extends State<LiquidGlassBlendGroup> {
  late final GlassGroupLink _geometryLink = GlassGroupLink();

  @override
  void dispose() {
    _geometryLink.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // On non-Impeller backends (Skia, web) the geometry shader cannot be
    // compiled.  Pass through to children so the widget tree still builds.
    if (!ImageFilter.isShaderFilterSupported) {
      return _InheritedLiquidGlassBlendGroup(
        link: _geometryLink,
        child: widget.child,
      );
    }

    return _InheritedLiquidGlassBlendGroup(
      link: _geometryLink,
      child: NullableShaderBuilder(
        (context, shader, child) {
          final renderLink = InheritedGeometryRenderLink.of(context);

          assert(
            renderLink != null,
            '\n'
            '[liquid_glass_widgets] LiquidGlassBlendGroup could not find an '
            'InheritedGeometryRenderLink in the widget tree.\n\n'
            'This happens when GlassQuality.premium is used outside of a '
            'LiquidGlassLayer (or AdaptiveLiquidGlassLayer).\n\n'
            'To fix this, either:\n'
            '  • Wrap the widget in a LiquidGlassLayer / AdaptiveLiquidGlassLayer, OR\n'
            '  • Set useOwnLayer: true on your GlassButton / AdaptiveGlass, which '
            'provisions its own layer automatically.\n\n'
            'Example:\n'
            '  GlassButton(\n'
            '    quality: GlassQuality.premium,\n'
            '    useOwnLayer: true, // ← add this\n'
            '    ...\n'
            '  )\n',
          );

          // In release builds, if no render link is available, fall back
          // gracefully by rendering the child without the glass blend effect
          // rather than crashing the app.
          if (renderLink == null) return child!;

          return _RawLiquidGlassBlendGroup(
            blend: widget.blend,
            shader: shader,
            link: _geometryLink,
            renderLink: renderLink,
            settings: LiquidGlassRenderScope.of(context).settings,
            child: child,
          );
        },
        assetKey: ShaderKeys.blendedGeometry,
        child: widget.child,
      ),
    );
  }
}

class _InheritedLiquidGlassBlendGroup extends InheritedWidget {
  const _InheritedLiquidGlassBlendGroup({
    required this.link,
    required super.child,
  });

  final GlassGroupLink link;

  static _InheritedLiquidGlassBlendGroup? of(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<_InheritedLiquidGlassBlendGroup>();
  }

  @override
  bool updateShouldNotify(covariant InheritedWidget oldWidget) {
    return oldWidget is! _InheritedLiquidGlassBlendGroup ||
        oldWidget.link != link;
  }
}

class _RawLiquidGlassBlendGroup extends SingleChildRenderObjectWidget {
  const _RawLiquidGlassBlendGroup({
    required this.blend,
    required this.shader,
    required this.renderLink,
    required this.link,
    required this.settings,
    super.child,
  });

  final double blend;
  final FragmentShader? shader;
  final GeometryRenderLink renderLink;
  final GlassGroupLink link;
  final LiquidGlassSettings settings;

  @override
  RenderObject createRenderObject(BuildContext context) {
    return RenderLiquidGlassBlendGroup(
      renderLink: renderLink,
      devicePixelRatio: MediaQuery.devicePixelRatioOf(context),
      geometryShader: shader,
      settings: settings,
      link: link,
      blend: blend,
    );
  }

  @override
  void updateRenderObject(
    BuildContext context,
    RenderLiquidGlassBlendGroup renderObject,
  ) {
    renderObject
      ..renderLink = renderLink
      ..geometryShader = shader
      ..blend = blend
      ..devicePixelRatio = MediaQuery.devicePixelRatioOf(context)
      ..settings = settings
      ..link = link;
  }
}

@visibleForTesting
class RenderLiquidGlassBlendGroup extends RenderLiquidGlassGeometry
    with TransformTrackingRenderObjectMixin {
  RenderLiquidGlassBlendGroup({
    required super.renderLink,
    required super.devicePixelRatio,
    required super.geometryShader,
    required super.settings,
    required GlassGroupLink link,
    required double blend,
  })  : _link = link,
        _blend = blend {
    link.addListener(_onLinkUpdate);
    link.onShapeTransformChanged = _onShapeTransformChanged;
  }

  GlassGroupLink _link;

  /// The link that provides shape information to this geometry.
  GlassGroupLink get link => _link;

  set link(GlassGroupLink value) {
    if (_link == value) return;
    _releaseLink();
    _link = value;
    value.addListener(_onLinkUpdate);
    value.onShapeTransformChanged = _onShapeTransformChanged;
    markNeedsPaint();
  }

  /// Stops listening to [_link].
  ///
  /// The transform callback is a single slot, and Flutter creates a
  /// replacement render object before it disposes this one, so the slot is
  /// only cleared if it still holds this object's callback.
  void _releaseLink() {
    _link.removeListener(_onLinkUpdate);
    if (_link.onShapeTransformChanged == _onShapeTransformChanged) {
      _link.onShapeTransformChanged = null;
    }
  }

  @override
  void dispose() {
    // The link belongs to the LiquidGlassBlendGroup state and can outlive
    // this render object; it must not keep calling into it.
    // ChangeNotifier allows removeListener after it is disposed.
    _releaseLink();
    super.dispose();
  }

  double _blend = 0;
  double get blend => _blend;
  set blend(double value) {
    if (_blend == value) return;
    _blend = value;
    updateShaderWithSettings(settings, devicePixelRatio);
    markGeometryNeedsUpdate(force: true);
    markNeedsPaint();
  }

  void _onLinkUpdate() {
    markGeometryNeedsUpdate(force: true);
    markNeedsPaint();
    _enclosingGlassLayer()?.markNeedsPaint();
  }

  void _onShapeTransformChanged(RenderObject renderObject) {
    // The matte is in this group's space, so a shape that is still where the
    // matte was built for needs nothing, however far the whole group moved
    // on screen. Repainting anyway would cost a frame and a matte rebuild
    // after every layout-only move.
    if (_shapeAtCachedTransform(renderObject)) return;
    markGeometryNeedsUpdate();
    markNeedsPaint();
    _enclosingGlassLayer()?.markNeedsPaint();
  }

  LiquidGlassRenderObject? _cachedGlassLayer;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _cachedGlassLayer = _findEnclosingGlassLayer();
    layer?.ancestor = _cachedGlassLayer;
  }

  @override
  void detach() {
    _cachedGlassLayer = null;
    layer?.ancestor = null;
    super.detach();
  }

  @override
  RenderObject? get transformTrackingAncestor => _enclosingGlassLayer();

  /// The glass layer this group paints into, whose space the matte is in.
  LiquidGlassRenderObject? _enclosingGlassLayer() =>
      _cachedGlassLayer ?? _findEnclosingGlassLayer();

  LiquidGlassRenderObject? _findEnclosingGlassLayer() {
    RenderObject? node = parent;
    while (node != null && node is! LiquidGlassRenderObject) {
      node = node.parent;
    }
    return node as LiquidGlassRenderObject?;
  }

  bool _shapeMatchesTransform(RenderObject shape, Matrix4? built) {
    if (built == null || !shape.attached) return false;
    try {
      // A followed geometry is drawn through [followedTransform], so the
      // shape must still sit where that transform puts it.
      final followed = followedTransform;
      if (followed != null) {
        return nearlyEqualTransforms(
          shape.getTransformTo(this),
          followed.multiplied(built),
        );
      }
      return MatrixUtils.matrixEquals(shape.getTransformTo(this), built);
    } catch (_) {
      return false;
    }
  }

  /// Whether [shape] sits in this group exactly where the cached matte is
  /// drawn for it. False whenever that can't be told.
  bool _shapeAtCachedTransform(RenderObject shape) {
    final cached = geometry;
    if (cached == null || geometryState != LiquidGlassGeometryState.updated) {
      return false;
    }
    for (final entry in cached.shapes) {
      if (identical(entry.renderObject, shape)) {
        return _shapeMatchesTransform(shape, entry.shapeToGeometry);
      }
    }
    return false;
  }

  @override
  bool get isGeometryCacheValid {
    final cached = geometry;
    if (cached == null) return false;
    var i = 0;
    for (final MapEntry(key: renderObject, value: (shape, glassContainsChild))
        in link.shapeEntries) {
      if (!renderObject.glassVisible ||
          !renderObject.attached ||
          !renderObject.hasSize) {
        continue;
      }
      if (i >= cached.shapes.length) return false;
      final existing = cached.shapes[i++];
      if (!identical(existing.renderObject, renderObject) ||
          existing.shape != shape ||
          existing.glassContainsChild != glassContainsChild ||
          existing.isCutout != renderObject.isCutout ||
          !_shapeMatchesTransform(renderObject, existing.shapeToGeometry)) {
        return false;
      }
    }
    return i == cached.shapes.length;
  }

  @override
  void onTransformChanged() {
    // The layer follows a move of its own (see
    // RenderLiquidGlassLayer.updateAtComposite). If every shape is still
    // where the matte was rasterized for it, the whole layer only travelled
    // together: nothing to repaint and the matte is still right.
    final layer = _enclosingGlassLayer();
    if (layer != null && layer.attached && layer.matteMatchesShapeTransforms) {
      return;
    }
    markNeedsPaint();
    layer?.markNeedsPaint();
  }

  double _lastShortestSide = 0.0;

  @override
  void updateShaderWithSettings(
    LiquidGlassSettings settings,
    double devicePixelRatio,
  ) {
    final shader = geometryShader;
    if (shader == null) return;
    // The baseline visual thickness was tuned on a 3x Retina display.
    // To maintain this exact logical thickness on all screens, we multiply by (DPR / 3.0).
    // This scales the physical rim width so it always occupies the same logical space.
    final scale = devicePixelRatio / 3.0;
    final effectiveThickness =
        resolveEffectiveGlassThickness(settings, _lastShortestSide);

    shader.setFloatUniforms(initialIndex: 2, (value) {
      value.setFloats([
        settings.effectiveRefractiveIndex,
        settings.effectiveChromaticAberration,
        effectiveThickness * scale,
        blend * devicePixelRatio,
      ]);
    });
    // uNativeEdge, after the shape array:
    //   0.0 = classic smooth edge (1.5 * uDpr ramp)
    //   1.0 = frosted native platter edge
    //   2.0 = clear native lens edge (wider AA ramp for jelly-scaled indicators)
    shader.setFloatUniforms(
      initialIndex: 8 + LiquidGlassBlendGroup.maxShapesPerLayer * 7,
      (value) => value.setFloat(
        settings.frost > 0
            ? 1.0
            : ((settings.rimShade > 0 ||
                    (settings.lensModel == GlassLensModel.paraxial &&
                        settings.rimLight > 0))
                ? 2.0
                : 0.0),
      ),
    );
  }

  @override
  void updateGeometryShaderShapes(
    List<ShapeGeometry> shapes,
  ) {
    final shader = geometryShader;
    if (shader == null) return;
    var totalSlots = 0;
    for (final shape in shapes) {
      final raw = shape.shape;
      totalSlots +=
          (raw is LiquidArrowedRoundedSuperellipse && raw.arrowHeight > 0.0)
              ? 2
              : 1;
    }
    if (totalSlots > LiquidGlassBlendGroup.maxShapesPerLayer) {
      throw UnsupportedError(
        'Only ${LiquidGlassBlendGroup.maxShapesPerLayer} shapes are supported '
        'at the moment!',
      );
    }

    double maxShortest = 0.0;
    for (final shape in shapes) {
      if (shape.isCutout) continue;
      final raw = shape.shape;
      final s = raw is LiquidArrowedRoundedSuperellipse
          ? raw.bodyRectFor(shape.shapeBounds).shortestSide
          : shape.shapeBounds.shortestSide;
      if (s > maxShortest) maxShortest = s;
    }
    if (maxShortest != _lastShortestSide) {
      _lastShortestSide = maxShortest;
      final scale = devicePixelRatio / 3.0;
      shader.setFloat(
        4,
        resolveEffectiveGlassThickness(settings, _lastShortestSide) * scale,
      );
    }

    shader.setFloatUniforms(initialIndex: 6, (value) {
      value.setFloat(totalSlots.toDouble());
      value.setFloat(devicePixelRatio);
      for (final shape in shapes) {
        final raw = shape.shape;
        if (raw is LiquidArrowedRoundedSuperellipse && raw.arrowHeight > 0.0) {
          final outer = shape.shapeBounds;
          final renderSize =
              shape.renderObject.hasSize ? shape.renderObject.size : outer.size;
          final scaleX =
              renderSize.width > 0.0 ? outer.width / renderSize.width : 1.0;
          final scaleY =
              renderSize.height > 0.0 ? outer.height / renderSize.height : 1.0;
          final primaryScale = raw.isVerticalArrow ? scaleY : scaleX;
          final perpScale = raw.isVerticalArrow ? scaleX : scaleY;
          final uniformScale = math.min(scaleX, scaleY);
          final scaledShape = raw.copyWith(
            borderRadius: raw.borderRadius * uniformScale,
            arrowCenter: raw.arrowCenter * perpScale,
            arrowHeight: raw.arrowHeight * primaryScale,
            arrowTipRadius: raw.arrowTipRadius * uniformScale,
            arrowFilletRadius: raw.arrowFilletRadius * uniformScale,
          );
          final body = scaledShape.bodyRectFor(outer);
          final bodyR = GlassDefaults.safeRadius(scaledShape.borderRadius);
          // Slot 1: superellipse popover body.
          final typeSign = shape.isCutout ? -1.0 : 1.0;
          value
            ..setFloat(typeSign * RawShapeType.squircle.shaderIndex)
            ..setFloat(body.center.dx * devicePixelRatio)
            ..setFloat(body.center.dy * devicePixelRatio)
            ..setFloat(body.width * devicePixelRatio)
            ..setFloat(body.height * devicePixelRatio)
            ..setFloat(bodyR * devicePixelRatio)
            ..setFloat(bodyR * devicePixelRatio);

          // Slot 2: rounded isosceles arrow primitive rooted inside the body.
          final arrowH = scaledShape.arrowHeight.clamp(
            0.0,
            scaledShape.isVerticalArrow ? outer.height : outer.width,
          );
          final rTip = scaledShape.arrowTipRadius.clamp(0.0, arrowH * 0.9);
          final slope = math.max(0.05, scaledShape.arrowSlope);
          final bodyDepth =
              scaledShape.isVerticalArrow ? body.height : body.width;
          final edgeLen =
              scaledShape.isVerticalArrow ? body.width : body.height;
          final c = scaledShape.clampedArrowCenterFor(outer);
          final sideRoom = math.min(c, edgeLen - c);
          // Embed deeply enough inside the body that the smooth base cap sits
          // past the glass bevel (`thickness` ~ 32 pt), eliminating any
          // bevel-zone normal reversal while guarding against poking through
          // either the opposite wall or a nearby side corner on compact shapes.
          final embed = math.min(48.0 * primaryScale, bodyDepth * 0.55);
          final maxTriHBySide = math.max(
            arrowH - rTip,
            (sideRoom - rTip - 4.0 * perpScale) / slope,
          );
          final triH = math.max(
            0.5,
            math.min(arrowH - rTip + embed, maxTriHBySide),
          );
          final triHalfW = triH * slope;
          final Offset innerApex;
          final double dirCode;
          switch (scaledShape.arrowDirection) {
            case AxisDirection.up:
              innerApex = Offset(body.left + c, outer.top + rTip);
              dirCode = 0.0;
            case AxisDirection.down:
              innerApex = Offset(body.left + c, outer.bottom - rTip);
              dirCode = 1.0;
            case AxisDirection.left:
              innerApex = Offset(outer.left + rTip, body.top + c);
              dirCode = 2.0;
            case AxisDirection.right:
              innerApex = Offset(outer.right - rTip, body.top + c);
              dirCode = 3.0;
          }
          value
            ..setFloat(typeSign * RawShapeType.popoverArrow.shaderIndex)
            ..setFloat(innerApex.dx * devicePixelRatio)
            ..setFloat(innerApex.dy * devicePixelRatio)
            ..setFloat(triHalfW * devicePixelRatio)
            ..setFloat(triH * devicePixelRatio)
            ..setFloat(rTip * devicePixelRatio)
            ..setFloat(dirCode);
          continue;
        }

        final center = shape.shapeBounds.center;
        final size = shape.shapeBounds.size;
        // 7-float per-shape stride: type, center.xy, size.xy, top corner
        // radius, bottom corner radius. For symmetric shapes top == bottom
        // so the shader's `sdfRRectAsym` collapses to plain `sdfRRect`
        // (mathematical identity, no behavior change). See sdf.glsl's
        // shape-slot layout comment.
        value
          ..setFloat(shape.signedShaderIndex)
          ..setFloat(center.dx * devicePixelRatio)
          ..setFloat(center.dy * devicePixelRatio)
          ..setFloat(size.width * devicePixelRatio)
          ..setFloat(size.height * devicePixelRatio)
          ..setFloat(shape.rawCornerRadius * devicePixelRatio)
          ..setFloat(shape.rawBottomCornerRadius * devicePixelRatio);
      }
    });
  }

  @override
  (Rect, List<ShapeGeometry>, bool) gatherShapeData() {
    final shapes = <ShapeGeometry>[];
    final cachedShapes = geometry?.shapes ?? [];

    var anyShapeChangedInLayer = false;

    Rect? layerBounds;

    for (final MapEntry(key: renderObject, value: (shape, glassContainsChild))
        in link.shapeEntries) {
      if (!renderObject.glassVisible ||
          !renderObject.attached ||
          !renderObject.hasSize) {
        continue;
      }

      try {
        final index = shapes.length;
        final shapeData = _computeShapeInfo(
          renderObject,
          shape,
          glassContainsChild,
        );
        shapes.add(shapeData);

        if (!shapeData.isCutout) {
          layerBounds = layerBounds?.expandToInclude(shapeData.shapeBounds) ??
              shapeData.shapeBounds;
        }

        final existingShape =
            cachedShapes.length > index ? cachedShapes[index] : null;

        if (existingShape == null ||
            !identical(existingShape.renderObject, renderObject) ||
            existingShape.shapeBounds != shapeData.shapeBounds ||
            existingShape.shape != shapeData.shape ||
            existingShape.isCutout != shapeData.isCutout) {
          anyShapeChangedInLayer = true;
        }
      } catch (e) {
        debugPrint('Failed to compute shape info: $e');
      }
    }

    if (layerBounds == null) {
      return (
        Rect.zero,
        const <ShapeGeometry>[],
        anyShapeChangedInLayer || cachedShapes.isNotEmpty,
      );
    }

    return (
      // The geometry pass draws the outer half of the SDF anti-aliasing ramp
      // (and, under uNativeEdge, a 1px silhouette expansion for the rim
      // outline / frost) outside shapeBounds: reserve 3 physical pixels for
      // that band plus a transparent border texel, since the matte's edge
      // texels are what the shadow blurs and what the render pass clamps to
      // outside the matte.
      layerBounds.inflate(
        blend * .25 + 3 / devicePixelRatio,
      ),
      shapes,
      anyShapeChangedInLayer || shapes.length != cachedShapes.length,
    );
  }

  @override
  bool get hasInsideGlassContent {
    for (final shapeEntry in link.shapeEntries) {
      if (shapeEntry.key.glassVisible &&
          shapeEntry.key.attached &&
          shapeEntry.key.glassContainsChild) {
        return true;
      }
    }
    return false;
  }

  @override
  void paintShapeContents(
    RenderObject from,
    PaintingContext context,
    Offset offset, {
    required bool insideGlass,
  }) {
    for (final shapeEntry in link.shapeEntries) {
      final renderObject = shapeEntry.key;
      if (!renderObject.glassVisible ||
          renderObject.isCutout ||
          !renderObject.attached ||
          renderObject.glassContainsChild != insideGlass) {
        continue;
      }

      // Fetch the true live paint transform. Paint-only animations
      // (LiquidStretch, scale) bypass SDF geometry rebuilds — inside a group
      // the cached geometry follows a uniform scale of all its shapes via
      // [followedTransform] — so we must NOT use transforming caches derived
      // from the old layout geometry.
      final transform = renderObject.getTransformTo(from);

      renderObject.paintFromLayer(context, transform, offset);
    }
  }

  ShapeGeometry _computeShapeInfo(
    RenderLiquidGlass renderObject,
    LiquidShape shape,
    bool glassContainsChild,
  ) {
    if (!hasSize) {
      throw StateError(
        'Cannot compute shape info for $renderObject because '
        '$this LiquidGlassGeometry has no size yet.',
      );
    }

    if (!renderObject.hasSize) {
      throw StateError(
        'Cannot compute shape info for LiquidGlass $renderObject because it '
        'has no size yet.',
      );
    }

    // We remember the shapes transform to this blend group.
    final transformToGeometry = renderObject.getTransformTo(this);

    final blendGroupRect = MatrixUtils.transformRect(
      transformToGeometry,
      Offset.zero & renderObject.size,
    );

    return ShapeGeometry(
      renderObject: renderObject,
      shape: shape,
      glassContainsChild: glassContainsChild,
      isCutout: renderObject.isCutout,
      shapeBounds: blendGroupRect,
      shapeToGeometry: transformToGeometry,
    );
  }
}

/// A link that connects liquid glass shapes to their parent
/// [LiquidGlassBlendGroup] for efficient communication of position, size, and
/// transform changes.
class GlassGroupLink with ChangeNotifier {
  /// Creates a new [GlassGroupLink].
  GlassGroupLink();

  /// Information about a shape registered with this link.
  final Map<RenderLiquidGlass, (LiquidShape shape, bool glassContainsChild)>
      _shapes = {};

  /// Shape entries as an iterable — returned directly from the underlying Map
  /// without allocating a new List. All call sites only need to iterate, never
  /// index, so Iterable is sufficient and avoids 2–3 heap allocations per frame.
  Iterable<
      MapEntry<RenderLiquidGlass,
          (LiquidShape shape, bool glassContainsChild)>> get shapeEntries =>
      _shapes.entries;

  /// Check if any shapes are registered.
  bool get hasShapes => _shapes.isNotEmpty;

  /// Register a shape with this link.
  void registerShape(
    RenderLiquidGlass renderObject,
    LiquidShape shape, {
    required bool glassContainsChild,
  }) {
    _shapes[renderObject] = (shape, glassContainsChild);
    notifyListeners();
  }

  /// Unregister a shape from this link.
  void unregisterShape(RenderLiquidGlass renderObject) {
    _shapes.remove(renderObject);
    notifyListeners();
  }

  /// Update the shape properties for a registered render object.
  void updateShape(
    RenderLiquidGlass renderObject,
    LiquidShape shape, {
    required bool glassContainsChild,
  }) {
    _shapes[renderObject] = (shape, glassContainsChild);
    notifyListeners();
  }

  /// Notify that a shape's layout has changed.
  void notifyShapeLayoutChanged(RenderObject renderObject) {
    if (_shapes.containsKey(renderObject)) {
      notifyListeners();
    }
  }

  /// Called when a shape's transform changes, requesting a repaint without a geometry rebuild.
  void Function(RenderObject)? onShapeTransformChanged;

  /// Notify that a shape's transform has changed.
  void notifyShapeTransformChanged(RenderObject renderObject) {
    if (_shapes.containsKey(renderObject)) {
      onShapeTransformChanged?.call(renderObject);
    }
  }

  @override
  void dispose() {
    _shapes.clear();
    super.dispose();
  }
}
