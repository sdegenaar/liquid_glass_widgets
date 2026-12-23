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
import 'package:flutter/foundation.dart';

import 'package:flutter/rendering.dart';
import '../../constants/glass_defaults.dart';
import '../renderer/fragment_shader_extensions.dart';
import 'liquid_glass.dart';
import 'liquid_glass_blend_group.dart';
import 'liquid_glass_settings.dart';
import 'liquid_shape.dart';
import 'rendering/liquid_glass_render_object.dart';
import 'snap_rect_to_pixels.dart';

/// The state of liquid glass geometry, used to determine if it needs to be
/// updated.
enum LiquidGlassGeometryState {
  /// The geometry is up to date and does not need to be updated.
  updated,

  /// The geometry might need to be updated, but could potentially be reused.
  ///
  /// This happens mainly when all of the geometry itself is unchanged, but all
  /// of the geometry has been uniformly transformed.
  ///
  /// In this case, we can use the existing geometry matte and transform it to
  /// save GPU cycles.
  mightNeedUpdate,

  /// The geometry definitely needs to be updated.
  needsUpdate,
}

/// A base class for any render object that represents liquid glass geometry.
///
/// This will paint to the screen normally, but use a [GlassGroupLink] to gather
/// shape information and generate a geometry matte using the provided
/// [geometryShader].
abstract class RenderLiquidGlassGeometry extends RenderProxyBox {
  /// Creates a new [RenderLiquidGlassGeometry] with the given
  /// [geometryShader] (which may be `null` while compiling lazily on first
  /// mount).
  RenderLiquidGlassGeometry({
    required GeometryRenderLink renderLink,
    required FragmentShader? geometryShader,
    required LiquidGlassSettings settings,
    required double devicePixelRatio,
  })  : _renderLink = renderLink,
        _geometryShader = geometryShader,
        _settings = settings,
        _devicePixelRatio = devicePixelRatio {
    if (_geometryShader != null) {
      updateShaderWithSettings(settings, devicePixelRatio);
    }
  }

  FragmentShader? _geometryShader;

  /// The shader that generates the geometry matte, or `null` while still
  /// compiling lazily.
  FragmentShader? get geometryShader => _geometryShader;

  set geometryShader(FragmentShader? value) {
    if (identical(_geometryShader, value)) return;
    _geometryShader = value;
    if (value != null) {
      updateShaderWithSettings(settings, _devicePixelRatio);
      markGeometryNeedsUpdate(force: true);
    } else {
      geometry?.dispose();
      geometry = null;
      _followedTransform = null;
      geometryState = LiquidGlassGeometryState.needsUpdate;
    }
    _renderLink?.notifyGeometryChanged(this);
    markNeedsPaint();
  }

  LiquidGlassSettings? _settings;

  /// The settings used for liquid glass rendering.
  ///
  /// If these settings change in a way that affects geometry, the geometry
  /// will be marked as needing an update.
  LiquidGlassSettings get settings => _settings!;
  set settings(LiquidGlassSettings value) {
    if (_settings == value) return;

    if (value.requiresGeometryRebuild(_settings)) {
      markGeometryNeedsUpdate(force: true);
    }

    _settings = value;
    if (_geometryShader != null) {
      updateShaderWithSettings(value, _devicePixelRatio);
    }
    markNeedsPaint();
  }

  double _devicePixelRatio;

  /// The device pixel ratio used for rendering.
  ///
  /// If this changes, the geometry will be marked as needing an update.
  double get devicePixelRatio => _devicePixelRatio;
  set devicePixelRatio(double value) {
    if (_devicePixelRatio == value) return;
    _devicePixelRatio = value;
    markGeometryNeedsUpdate(force: true);
    if (_geometryShader != null) {
      updateShaderWithSettings(settings, value);
    }
    markNeedsPaint();
  }

  GeometryRenderLink? _renderLink;
  GeometryRenderLink? get renderLink => _renderLink;
  set renderLink(GeometryRenderLink? value) {
    if (_renderLink == value) return;
    _renderLink?.unregisterGeometry(this);
    _renderLink = value;
    // Registration follows attachment: [attach] registers and [detach]
    // unregisters. Registering here while detached would add this object a
    // second time on the next attach.
    if (attached) _renderLink?.registerGeometry(this);
    // The matte is laid out in the new layer's space.
    markGeometryNeedsUpdate(force: true);
    markNeedsPaint();
  }

  /// The current state of the geometry.
  @visibleForTesting
  @protected
  LiquidGlassGeometryState geometryState = LiquidGlassGeometryState.needsUpdate;

  /// The current geometry matte image.
  @visibleForTesting
  @protected
  GeometryCache? geometry;

  Matrix4? _followedTransform;

  /// The uniform scale (with the translation that places it, e.g. a scale
  /// about a shape's centre), in this render object's space, that took every
  /// shape from where [geometry] was built to where it is now, or `null`
  /// while the shapes are still where it was built.
  ///
  /// While this is set, the cached geometry is drawn through it instead of
  /// being rebuilt, so a paint-only press scale (e.g. `LiquidStretch` in
  /// `GlassTabBar`) costs no new matte on every frame of its spring.
  Matrix4? get followedTransform => _followedTransform;

  /// Forces the geometry to be rebuilt where the shapes are now on the next
  /// [maybeRebuildGeometry], if it is currently following them.
  ///
  /// The glass layer calls this once the shapes stop moving, so a resting
  /// matte is always one built for where the shapes rest.
  void rebuildFollowedGeometry() {
    if (_followedTransform == null) return;
    _followedTransform = null;
    markGeometryNeedsUpdate(force: true);
  }

  /// The maximum distance, in physical pixels, that following a scale may
  /// move any feature of the matte away from where a freshly built matte
  /// would put it.
  ///
  /// The rim, its thickness and the corner radii are fixed sizes — they
  /// scale with a followed matte but stay put in a rebuilt one. Past half a
  /// physical pixel the difference could become visible, so the geometry is
  /// rebuilt instead.
  static const double maxFollowedScaleErrorPixels = 0.5;

  /// Marks the geometry as needing an update.
  ///
  /// If [force] is true, the geometry will be marked as definitely needing an
  /// update. Otherwise, it will be marked as possibly needing an update,
  /// unless it is already marked as definitely needing an update.
  @protected
  void markGeometryNeedsUpdate({bool force = false}) {
    final newState = force
        ? LiquidGlassGeometryState.needsUpdate
        : LiquidGlassGeometryState.mightNeedUpdate;

    geometryState = switch ((geometryState, newState)) {
      (LiquidGlassGeometryState.needsUpdate, _) =>
        LiquidGlassGeometryState.needsUpdate,
      (_, LiquidGlassGeometryState.needsUpdate) =>
        LiquidGlassGeometryState.needsUpdate,
      _ => LiquidGlassGeometryState.mightNeedUpdate,
    };
  }

  @override
  @mustCallSuper
  void attach(PipelineOwner owner) {
    _renderLink?.registerGeometry(this);
    super.attach(owner);
  }

  @override
  @mustCallSuper
  void detach() {
    _renderLink?.unregisterGeometry(this);
    super.detach();
  }

  @override
  @mustCallSuper
  void dispose() {
    _renderLink?.unregisterGeometry(this);
    geometry?.dispose();
    geometry = null;
    _followedTransform = null;
    super.dispose();
  }

  /// Updates the shader with the current settings and device pixel ratio.
  void updateShaderWithSettings(
    LiquidGlassSettings settings,
    double devicePixelRatio,
  );

  /// Uploads shape data to geometry shader in screen space coordinates
  void updateGeometryShaderShapes(
    List<ShapeGeometry> shapes,
  );

  /// Whether any shape in this geometry paints child content inside the glass
  /// (`glassContainsChild == true`). Used by `RenderLiquidGlassLayer` to skip
  /// Pass-1 frost hoisting when child content must paint inside Pass 1.
  bool get hasInsideGlassContent => false;

  /// Paints the contents of all shapes to the given [context] at the given
  /// [offset].
  void paintShapeContents(
    RenderObject from,
    PaintingContext context,
    Offset offset, {
    required bool insideGlass,
  });

  /// Gathers all shapes and computes them in both layer and screen space
  /// Returns (layerBounds, shapes, anyShapeChangedInLayer)
  (
    Rect bounds,
    List<ShapeGeometry> geometries,
    bool needsUpdate,
  ) gatherShapeData();

  Path getPath(
    List<ShapeGeometry> geometries,
  ) {
    var hasCutout = false;
    for (final shape in geometries) {
      if (shape.isCutout) {
        hasCutout = true;
        break;
      }
    }
    if (!hasCutout) {
      final path = Path();
      for (final shape in geometries) {
        path.addPath(
          shape.renderObject.getPath(),
          Offset.zero,
          matrix4: shape.shapeToGeometry?.storage,
        );
      }
      return path;
    }

    final posPath = Path();
    final cutPath = Path();
    for (final shape in geometries) {
      final target = shape.isCutout ? cutPath : posPath;
      target.addPath(
        shape.renderObject.getPath(),
        Offset.zero,
        matrix4: shape.shapeToGeometry?.storage,
      );
    }
    return Path.combine(PathOperation.difference, posPath, cutPath);
  }

  /// Whether the cached [geometry] still matches the current shapes and their
  /// transforms relative to this render object.
  @protected
  bool get isGeometryCacheValid => true;

  /// Should be called from within [paint] to maybe rebuild the [geometry].
  GeometryCache? maybeRebuildGeometry() {
    if (_geometryShader == null) {
      geometry?.dispose();
      geometry = null;
      _followedTransform = null;
      geometryState = LiquidGlassGeometryState.needsUpdate;
      return null;
    }
    if (geometryState == LiquidGlassGeometryState.updated &&
        geometry != null &&
        isGeometryCacheValid) {
      return geometry;
    }

    final (layerBounds, shapes, anyShapeChangedInLayer) = gatherShapeData();

    if (geometryState == LiquidGlassGeometryState.mightNeedUpdate &&
        !anyShapeChangedInLayer &&
        geometry != null) {
      // Nothing about the shapes changed in the group's space, so the layer's
      // matte is still right and the link is not marked dirty. Only turn the
      // recorded Picture into an image when the parent layer composites
      // multiple blend groups (so a moving sibling can blit this static group
      // without replaying its shader). On a 1-group standalone layer (all
      // useOwnLayer: true surfaces), the layer's own _geometryImage already
      // caches the rasterized matte — calling render() here would retain a
      // duplicate full-size GPU texture in VRAM for nothing.
      if ((_renderLink?.shapes.length ?? 0) > 1) {
        geometry = geometry!.render();
      }
      geometryState = LiquidGlassGeometryState.updated;
      // The shapes are back where the geometry was built.
      _followedTransform = null;
      return geometry;
    }

    // Shapes that were only scaled together keep the geometry, drawn through
    // that scale. Without this, a press scale between the shapes and their
    // group (e.g. the tab bar's LiquidStretch swell) rebuilt the geometry —
    // and the layer's matte — on every frame of the spring.
    if (geometryState != LiquidGlassGeometryState.needsUpdate &&
        geometry != null) {
      final followed = _transformFollowing(geometry!.shapes, shapes);
      if (followed != null) {
        _followedTransform = followed.isIdentity() ? null : followed;
        geometryState = LiquidGlassGeometryState.updated;
        return geometry;
      }
    }
    _followedTransform = null;

    final hadGeometry = geometry != null;
    geometry?.dispose();
    geometry = null;
    geometryState = LiquidGlassGeometryState.updated;

    if (shapes.isEmpty) {
      if (hadGeometry) {
        _renderLink?.notifyGeometryChanged(this);
      }
      return null;
    }

    final snappedBounds = layerBounds.snapToPixels(devicePixelRatio);
    final matteBounds = Rect.fromLTWH(
      snappedBounds.left * devicePixelRatio,
      snappedBounds.top * devicePixelRatio,
      snappedBounds.width * devicePixelRatio,
      snappedBounds.height * devicePixelRatio,
    ).snapToPixels(1);

    // Set the new geometry
    final newGeo = geometry = UnrenderedGeometryCache(
      matte: _buildGeometryPicture(snappedBounds, shapes),
      bounds: snappedBounds,
      matteBounds: matteBounds,
      shapes: shapes,
      path: getPath(shapes),
    );

    // We have updated the geometry.
    _renderLink?.notifyGeometryChanged(this);
    return newGeo;
  }

  /// Returns the single uniform scale + translation that maps every shape in
  /// [built] onto its place in [now], or the identity when none of them moved.
  ///
  /// Returns `null` when no such transform exists, when anything else about a
  /// shape changed (render object, shape or `glassContainsChild`), when the
  /// shapes were only translated, or when following the scale would move the
  /// matte by more than [maxFollowedScaleErrorPixels].
  ///
  /// The bound: every feature of the matte (rim, bevel, corner) lies within
  /// half a shape's shortest side of its edge, and following a scale `s`
  /// moves a feature at depth `d` by `d * |s - 1|` — the edge itself lands
  /// exactly where a rebuilt matte would put it.
  Matrix4? _transformFollowing(
    List<ShapeGeometry> built,
    List<ShapeGeometry> now,
  ) {
    if (built.isEmpty || built.length != now.length) return null;
    Matrix4? followed;
    var deepest = 0.0;
    for (var i = 0; i < built.length; i++) {
      final was = built[i];
      final shape = now[i];
      final wasTransform = was.shapeToGeometry;
      final transform = shape.shapeToGeometry;
      if (!identical(was.renderObject, shape.renderObject) ||
          was.shape != shape.shape ||
          was.glassContainsChild != shape.glassContainsChild ||
          was.isCutout != shape.isCutout ||
          wasTransform == null ||
          transform == null) {
        return null;
      }
      final inverse = Matrix4.tryInvert(wasTransform);
      if (inverse == null) return null;
      final step = transform.multiplied(inverse);
      followed ??= step;
      if (!isUniformScaleAndTranslation(step) ||
          !nearlyEqualTransforms(step, followed) ||
          !_nearlyEqualRects(
            MatrixUtils.transformRect(followed, was.shapeBounds),
            shape.shapeBounds,
          )) {
        return null;
      }
      if (!was.isCutout) {
        deepest = math.max(deepest, was.shapeBounds.shortestSide / 2);
      }
    }
    final scale = followed!.storage[0];
    // Absorb floating-point residuals from [Matrix4.tryInvert] when shapes
    // return to the exact transform where the geometry was built.
    if (nearlyEqualTransforms(followed, _kIdentityTransform)) {
      return _kIdentityTransform;
    }
    // A pure translation (scale 1) is deliberately not followed: a shape or
    // group that moved within its layer keeps the existing same-frame
    // rebuild, and following moves showed no measurable gain on device. The
    // epsilon only absorbs floating-point rounding in the composed
    // transforms, so any real press scale (e.g. 1.04) is still followed.
    if ((scale - 1).abs() < 1e-9) {
      return null;
    }
    final errorPixels = (scale - 1).abs() * deepest * devicePixelRatio;
    if (errorPixels > maxFollowedScaleErrorPixels) return null;
    return followed;
  }

  static bool _nearlyEqualRects(Rect a, Rect b) =>
      (a.left - b.left).abs() < 1e-3 &&
      (a.top - b.top).abs() < 1e-3 &&
      (a.right - b.right).abs() < 1e-3 &&
      (a.bottom - b.bottom).abs() < 1e-3;

  Picture _buildGeometryPicture(
    Rect geometryBounds,
    List<ShapeGeometry> shapes,
  ) {
    final bounds = geometryBounds.snapToPixels(devicePixelRatio);

    if (bounds.isEmpty || !bounds.isFinite) {
      final recorder = PictureRecorder();
      Canvas(recorder); // Recorder must be started by a Canvas
      return recorder.endRecording();
    }

    final shader = _geometryShader!;
    final width = (bounds.width * devicePixelRatio).ceil();
    final height = (bounds.height * devicePixelRatio).ceil();

    shader.setFloatUniforms((value) {
      value
        ..setFloat(width.toDouble())
        ..setFloat(height.toDouble());
    });

    updateGeometryShaderShapes(shapes);

    final recorder = PictureRecorder();
    final canvas = Canvas(recorder);
    final paint = Paint()..shader = shader;

    final leftPixel = (geometryBounds.left * devicePixelRatio).roundToDouble();
    final topPixel = (geometryBounds.top * devicePixelRatio).roundToDouble();

    canvas
      // This translation might seem redundant, but we do it to ensure pixel
      // snapping
      ..translate(-leftPixel, -topPixel)
      ..drawRect(
        Rect.fromLTWH(
          leftPixel,
          topPixel,
          width.toDouble(),
          height.toDouble(),
        ),
        paint,
      );

    return recorder.endRecording();
  }
}

@immutable
sealed class GeometryCache {
  const GeometryCache({
    required this.matteBounds,
    required this.bounds,
    required this.shapes,
    required this.path,
  });

  /// The bounds of the geometry in the coordinate space of its
  /// [RenderLiquidGlassGeometry] parent.
  final Rect bounds;

  /// The bounds of the matte image in physical pixels.
  final Rect matteBounds;

  final List<ShapeGeometry> shapes;

  final Path path;

  /// Ensure that this geometry is rendered and potentially dispose this
  /// instance.
  ///
  /// Using this object isn't safe after calling this method.
  /// Make sure to only use the returned object after calling this.
  ///
  /// If this is a [UnrenderedGeometryCache], this will produce a
  /// [RenderedGeometryCache].
  ///
  /// If this is already rendered, it will return itself.
  RenderedGeometryCache render();

  Future<RenderedGeometryCache> renderAsync();

  void dispose();
}

/// Represents a current snapshot of the geometry used for liquid glass
/// rendering.
@immutable
class UnrenderedGeometryCache extends GeometryCache {
  const UnrenderedGeometryCache({
    required this.matte,
    required super.matteBounds,
    required super.bounds,
    required super.shapes,
    required super.path,
  });

  /// The matte image representing the geometry.
  final Picture matte;

  static final Expando<Object> _disposedPictures =
      Expando<Object>('UnrenderedGeometryCache.disposed');
  static const Object _disposedSentinel = Object();

  RenderedGeometryCache _emptyFallbackCache() {
    final recorder = PictureRecorder();
    Canvas(recorder);
    final fallback = recorder.endRecording();
    final Image image;
    try {
      image = fallback.toImageSync(1, 1);
    } finally {
      fallback.dispose();
    }
    return RenderedGeometryCache(
      matte: image,
      matteBounds: const Rect.fromLTWH(0, 0, 1, 1),
      bounds: bounds,
      shapes: shapes,
      path: path,
    );
  }

  @override
  Future<RenderedGeometryCache> renderAsync() async {
    // Guard: non-finite or zero/negative dimensions can corrupt Mali GPU
    // driver state during rapid layout changes (jelly animations, modal
    // expansion). Return a minimal 1×1 cache rather than throwing on `.ceil()`
    // or handing the GPU an invalid texture request.
    if (!matteBounds.isFinite) {
      dispose();
      return _emptyFallbackCache();
    }
    final width = matteBounds.width.ceil();
    final height = matteBounds.height.ceil();
    if (width < 1 || height < 1) {
      dispose();
      return _emptyFallbackCache();
    }
    try {
      final image = await matte.toImage(width, height);
      return RenderedGeometryCache(
        matte: image,
        matteBounds: matteBounds,
        bounds: bounds,
        shapes: shapes,
        path: path,
      );
    } finally {
      // Like [render], this cache is consumed even if [toImage] throws:
      // release the recorded Picture deterministically rather than leaving it
      // to the finalizer.
      dispose();
    }
  }

  @override
  RenderedGeometryCache render() {
    // Guard: non-finite or zero/negative dimensions during jelly squash or
    // rapid layout transitions can throw on `.ceil()` or produce invalid GPU
    // texture requests on Mali GPUs.
    if (!matteBounds.isFinite) {
      dispose();
      return _emptyFallbackCache();
    }
    final width = matteBounds.width.ceil();
    final height = matteBounds.height.ceil();
    if (width < 1 || height < 1) {
      dispose();
      return _emptyFallbackCache();
    }
    try {
      final image = matte.toImageSync(width, height);
      return RenderedGeometryCache(
        matte: image,
        matteBounds: matteBounds,
        bounds: bounds,
        shapes: shapes,
        path: path,
      );
    } catch (_) {
      // Mali GPU driver failure during toImageSync — return a safe 1×1 fallback
      // rather than crashing the entire app. The next paint frame will rebuild
      // the geometry with valid dimensions.
      return _emptyFallbackCache();
    } finally {
      dispose();
    }
  }

  /// Disposes of the resources used by the geometry (idempotent).
  @override
  void dispose() {
    if (_disposedPictures[matte] != null) return;
    _disposedPictures[matte] = _disposedSentinel;
    matte.dispose();
  }
}

/// Represents a current snapshot of the geometry used for liquid glass
/// rendering.
@immutable
class RenderedGeometryCache extends GeometryCache {
  const RenderedGeometryCache({
    required this.matte,
    required super.matteBounds,
    required super.bounds,
    required super.shapes,
    required super.path,
  });

  /// The matte image representing the geometry.
  final Image matte;

  @override
  RenderedGeometryCache render() => this;

  @override
  Future<RenderedGeometryCache> renderAsync() => Future.value(this);

  /// Disposes of the resources used by the geometry.
  @override
  void dispose() {
    matte.dispose();
  }
}

final Matrix4 _kIdentityTransform = Matrix4.identity();

/// Whether [transform] is a single positive 2D uniform scale (equal on X and
/// Y) plus a 2D translation — no rotation, skew, tilt, or perspective.
bool isUniformScaleAndTranslation(Matrix4 transform) {
  final m = transform.storage;
  final scale = m[0];
  return scale.isFinite &&
      scale > 0 &&
      m[10].isFinite &&
      m[10] > 0 &&
      m[12].isFinite &&
      m[13].isFinite &&
      _nearly(m[5], scale) &&
      _nearly(m[1], 0) &&
      _nearly(m[2], 0) &&
      _nearly(m[3], 0) &&
      _nearly(m[4], 0) &&
      _nearly(m[6], 0) &&
      _nearly(m[7], 0) &&
      _nearly(m[8], 0) &&
      _nearly(m[9], 0) &&
      _nearly(m[11], 0) &&
      _nearly(m[14], 0) &&
      _nearly(m[15], 1);
}

/// Whether [a] and [b] map the plane identically, up to floating-point
/// rounding.
bool nearlyEqualTransforms(Matrix4 a, Matrix4 b) {
  final x = a.storage;
  final y = b.storage;
  for (final i in const [0, 1, 3, 4, 5, 7, 12, 13, 15]) {
    if (!_nearly(x[i], y[i])) return false;
  }
  return true;
}

bool _nearly(double a, double b) =>
    (a - b).abs() <= 1e-6 * math.max(1.0, math.max(a.abs(), b.abs()));

extension on LiquidGlassSettings {
  bool requiresGeometryRebuild(LiquidGlassSettings? other) {
    if (other == null) return false;

    // blend is intentionally excluded here — it is set directly on
    // RenderLiquidGlassBlendGroup and triggers a forced geometry rebuild via
    // its own setter. refractiveIndex is also excluded because
    // liquid_glass_geometry_blended.frag encodes pure surface normals/height
    // and never reads uOpticalProps.x (refractiveIndex is applied in the
    // render shader only).
    return effectiveThickness != other.effectiveThickness ||
        // A rim outline or a frost switches the matte's edge (uNativeEdge).
        (frost > 0) != (other.frost > 0) ||
        (rimShade > 0) != (other.rimShade > 0) ||
        (lensModel == GlassLensModel.paraxial && rimLight > 0) !=
            (other.lensModel == GlassLensModel.paraxial && other.rimLight > 0);
  }
}

enum RawShapeType {
  // none(0), unused in CPU code
  squircle(1),
  ellipse(2),
  roundedRectangle(3),
  popoverArrow(4);

  const RawShapeType(this.shaderIndex);

  final double shaderIndex;

  static RawShapeType fromLiquidGlassShape(LiquidShape shape) {
    switch (shape) {
      case LiquidRoundedSuperellipse():
        return RawShapeType.squircle;
      case LiquidOval():
        return RawShapeType.ellipse;
      case LiquidRoundedRectangle():
        return RawShapeType.roundedRectangle;
      case LiquidVerticalRoundedRectangle():
        return RawShapeType.roundedRectangle;
      case LiquidVerticalRoundedSuperellipse():
        return RawShapeType.squircle;
      case LiquidArrowedRoundedSuperellipse():
        return RawShapeType.squircle;
    }
  }
}

/// The geometry of a single shape.
///
/// Can be part of multiple blended shapes in [RenderLiquidGlassGeometry], or on
/// its own.
class ShapeGeometry {
  ShapeGeometry({
    required this.renderObject,
    required this.shape,
    required this.glassContainsChild,
    required this.shapeBounds,
    this.shapeToGeometry,
    this.isCutout = false,
  })  : rawCornerRadius = _getRadiusFromGlassShape(shape),
        rawBottomCornerRadius = _getBottomRadiusFromGlassShape(shape),
        rawShapeType = RawShapeType.fromLiquidGlassShape(shape);

  static double _getRadiusFromGlassShape(LiquidShape shape) {
    switch (shape) {
      case LiquidRoundedSuperellipse():
        return GlassDefaults.safeRadius(shape.borderRadius);
      case LiquidRoundedRectangle():
        return GlassDefaults.safeRadius(shape.borderRadius);
      case LiquidVerticalRoundedRectangle():
        return GlassDefaults.safeRadius(shape.topRadius);
      case LiquidOval():
        return 0;
      case LiquidVerticalRoundedSuperellipse():
        return GlassDefaults.safeRadius(shape.topRadius);
      case LiquidArrowedRoundedSuperellipse():
        return GlassDefaults.safeRadius(shape.borderRadius);
    }
  }

  /// Bottom corner radius. For symmetric shapes this returns the same value
  /// as [_getRadiusFromGlassShape]; for vertically-asymmetric shapes
  /// ([LiquidVerticalRoundedSuperellipse], [LiquidVerticalRoundedRectangle])
  /// it returns the distinct bottom radius. Consumed by the geometry shader
  /// via the per-shape `[base+6]` slot so the SDF can paint different top vs.
  /// bottom corners (e.g. iOS modal sheets whose bottom curves track the
  /// device chassis radius).
  static double _getBottomRadiusFromGlassShape(LiquidShape shape) {
    switch (shape) {
      case LiquidRoundedSuperellipse():
        return GlassDefaults.safeRadius(shape.borderRadius);
      case LiquidRoundedRectangle():
        return GlassDefaults.safeRadius(shape.borderRadius);
      case LiquidVerticalRoundedRectangle():
        return GlassDefaults.safeRadius(shape.bottomRadius);
      case LiquidOval():
        return 0;
      case LiquidVerticalRoundedSuperellipse():
        return GlassDefaults.safeRadius(shape.bottomRadius);
      case LiquidArrowedRoundedSuperellipse():
        return GlassDefaults.safeRadius(shape.borderRadius);
    }
  }

  final RenderLiquidGlass renderObject;

  final LiquidShape shape;

  final RawShapeType rawShapeType;

  final double rawCornerRadius;

  /// Bottom corner radius — equal to [rawCornerRadius] for symmetric shapes,
  /// distinct for vertically-asymmetric shapes. See
  /// [_getBottomRadiusFromGlassShape].
  final double rawBottomCornerRadius;

  final bool glassContainsChild;

  /// Whether this shape acts as a smooth boolean cutout in the blend group.
  final bool isCutout;

  /// Signed shader type index: positive for additive shapes, negated for
  /// subtractive cutouts (`sdf.glsl` `sceneSDF`).
  double get signedShaderIndex =>
      isCutout ? -rawShapeType.shaderIndex : rawShapeType.shaderIndex;

  /// Bounds in geometry-local coordinates (for painting)
  final Rect shapeBounds;

  final Matrix4? shapeToGeometry;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other.runtimeType != runtimeType) return false;
    return other is ShapeGeometry &&
        other.renderObject == renderObject &&
        other.shape == shape &&
        other.glassContainsChild == glassContainsChild &&
        other.isCutout == isCutout &&
        other.shapeBounds == shapeBounds;
  }

  @override
  int get hashCode => Object.hash(
        renderObject,
        shape,
        glassContainsChild,
        isCutout,
        shapeBounds,
      );
}

/// Whether a resting layer rasterizes each shape's geometry matte on its own
/// before compositing it, instead of replaying the shape's recorded picture
/// into the layer's matte.
///
/// A matte is data, not colour: RG hold the surface normal, B the distance
/// from the rim and A the coverage. Measured with Impeller on macOS, the
/// replayed geometry pass came back with errors of one to three steps out of
/// 255 in B and G that repeat every four pixels. The render pass turns B into
/// the hairline outline and the rim light, where one step is a visible change
/// in grey, so the outline came out dashed. Rasterized on its own, in the same
/// format, the values arrive intact.
///
/// Limited to Impeller on macOS, where the error was measured. Elsewhere the
/// picture is replayed as before.
bool get rasterizeGeometryMattesSeparately =>
    !kIsWeb &&
    defaultTargetPlatform == TargetPlatform.macOS &&
    ImageFilter.isShaderFilterSupported;
