// Copyright 2024-2025 Tim Lehmann for whynotmake.it
//
// SPDX-License-Identifier: MIT
//
// Originally from liquid_glass_renderer (whynotmake.it).
// Maintained and evolved in-tree for liquid_glass_widgets.
// See lib/src/engine/ATTRIBUTION.md for provenance and modification history.

// ignore_for_file: avoid_setters_without_getters, public_member_api_docs

import 'dart:ui';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter/rendering.dart';
import '../renderer/glass_materialize_scope.dart';
import 'internal/transform_tracking_repaint_boundary_mixin.dart';
import 'liquid_glass_blend_group.dart';
import 'liquid_glass_layer.dart';
import 'liquid_glass_render_scope.dart';
import 'liquid_glass_settings.dart';
import 'liquid_shape.dart';
import 'render_liquid_glass_geometry.dart';

/// A liquid glass shape.
///
/// To render liquid glass, you probably want to wrap this in a
/// [LiquidGlassLayer], where the glass effect will be rendered.
///
/// This can either create a single shape, or be blended together with other
/// shapes in a parent [LiquidGlassBlendGroup] by using the
/// [LiquidGlass.grouped] constructor.
///
/// If you only need a single shape with its own settings, you can also use the
/// [LiquidGlass.withOwnLayer] constructor, which will create its own
/// [LiquidGlassLayer] internally.
/// Be mindful that creating many individual layers can be expensive.
///
/// See the [LiquidGlassLayer] documentation for more information.
class LiquidGlass extends StatelessWidget {
  /// Creates a new [LiquidGlass] with the given [child] and [shape].
  ///
  /// This will expect a parent [LiquidGlassLayer] to be present in the widget
  /// tree, where the liquid glass effect will be rendered.
  const LiquidGlass({
    required this.child,
    required this.shape,
    this.glassContainsChild = false,
    this.clipBehavior = Clip.hardEdge,
    super.key,
  })  : grouped = false,
        isCutout = false,
        blendGroupLink = null,
        clipExpansion = EdgeInsets.zero,
        shadows = const <BoxShadow>[],
        ownLayerConfig = null,
        _captureImage = null,
        _captureOriginInScreenSpace = Offset.zero;

  /// Creates a new [LiquidGlass] that is part of a [LiquidGlassBlendGroup].
  ///
  /// This will expect a parent [LiquidGlassBlendGroup] to be present in the
  /// widget tree, as well as a parent [LiquidGlassLayer] above that, where the
  /// result will be rendered.
  const LiquidGlass.grouped({
    required this.child,
    required this.shape,
    super.key,
    this.glassContainsChild = false,
    this.clipBehavior = Clip.hardEdge,
    this.blendGroupLink,
  })  : ownLayerConfig = null,
        clipExpansion = EdgeInsets.zero,
        shadows = const <BoxShadow>[],
        _captureImage = null,
        _captureOriginInScreenSpace = Offset.zero,
        isCutout = false,
        grouped = true;

  /// Creates a smooth boolean cutout inside a [LiquidGlassBlendGroup].
  ///
  /// Carves [shape] out of the positive glass shapes in the enclosing blend
  /// group using GPU SDF smooth subtraction. Does not paint glass content.
  const LiquidGlass.cutout({
    required this.shape,
    this.child = const SizedBox.shrink(),
    this.blendGroupLink,
    super.key,
  })  : ownLayerConfig = null,
        clipExpansion = EdgeInsets.zero,
        shadows = const <BoxShadow>[],
        _captureImage = null,
        _captureOriginInScreenSpace = Offset.zero,
        glassContainsChild = false,
        clipBehavior = Clip.none,
        isCutout = true,
        grouped = true;

  /// Creates a new [LiquidGlass] that creates its own [LiquidGlassLayer].
  ///
  /// While this might seem convenient, creating many individual layers can be
  /// expensive.
  ///
  /// You should prefer rendering multiple [LiquidGlass] shapes that share the
  /// same settings inside a single [LiquidGlassLayer] for better performance.
  const LiquidGlass.withOwnLayer({
    required this.child,
    required this.shape,
    LiquidGlassSettings settings = const LiquidGlassSettings(),
    this.shadows = const <BoxShadow>[],
    super.key,
    this.glassContainsChild = false,
    this.clipBehavior = Clip.hardEdge,
    this.blendGroupLink,
    this.clipExpansion = EdgeInsets.zero,
    ui.Image? captureImage,
    Offset captureOriginInScreenSpace = Offset.zero,
  })  : ownLayerConfig = settings,
        _captureImage = captureImage,
        _captureOriginInScreenSpace = captureOriginInScreenSpace,
        isCutout = false,
        grouped = false;

  /// The child of this widget.
  ///
  /// You can choose whether this should be rendered "inside" of the glass, or
  /// on top using [glassContainsChild].
  final Widget child;

  /// {@template liquid_glass_renderer.LiquidGlass.shape}
  /// The shape of this glass.
  ///
  /// This is the shape of the glass that will be rendered.
  /// {@endtemplate}
  final LiquidShape shape;

  /// Whether this glass should be rendered "inside" of the glass, or on top.
  ///
  /// If it is rendered inside, the color tint
  /// of the glass will affect the child, and it will also be refracted.
  ///
  /// Defaults to `false`.
  final bool glassContainsChild;

  /// The clip behavior of this glass.
  ///
  /// Defaults to [Clip.none], so [child] will not be clipped.
  final Clip clipBehavior;

  /// Whether this glass is part of a blend group.
  final bool grouped;

  /// Whether this shape acts as a smooth boolean cutout inside a
  /// [LiquidGlassBlendGroup].
  final bool isCutout;

  /// The link to this glass's blend group if it is part of one.
  final GlassGroupLink? blendGroupLink;

  /// The settings for this glass if it is supposed to create its own layer.
  final LiquidGlassSettings? ownLayerConfig;

  /// The shadow to pass to the created layer (only applies for withOwnLayer).
  final List<BoxShadow> shadows;

  /// Extra clip expansion forwarded to [LiquidGlassLayer.clipExpansion].
  ///
  /// Only meaningful when using [LiquidGlass.withOwnLayer]. Has no effect on
  /// the grouped or default constructors.
  final EdgeInsets clipExpansion;

  // Capture-path fields — only set by LiquidGlass.withOwnLayer.
  // When non-null, LiquidGlassLayer bypasses its BackdropFilterLayer and
  // feeds this image directly to the shader as uBackgroundTexture.
  final ui.Image? _captureImage;
  final Offset _captureOriginInScreenSpace;

  @override
  Widget build(BuildContext context) {
    // If we have our own layer config, we create our own layer.
    if (ownLayerConfig case final settings?) {
      return LiquidGlassLayer(
        settings: settings,
        shadows: shadows,
        clipExpansion: clipExpansion,
        captureImage: _captureImage,
        captureOriginInScreenSpace: _captureOriginInScreenSpace,
        child: LiquidGlassBlendGroup(
          blend: shape is LiquidArrowedRoundedSuperellipse
              ? (shape as LiquidArrowedRoundedSuperellipse).sdfBlendRadius
              : 0,
          child: Builder(
            builder: _buildContent,
          ),
        ),
      );
    }

    final blendGroupLink = grouped
        ? this.blendGroupLink ?? LiquidGlassBlendGroup.maybeOf(context)
        : null;

    if (blendGroupLink == null) {
      // For now we create our own blend group until we support non-blended
      // geometry generation
      return LiquidGlassBlendGroup(
        blend: shape is LiquidArrowedRoundedSuperellipse
            ? (shape as LiquidArrowedRoundedSuperellipse).sdfBlendRadius
            : 0,
        child: Builder(
          builder: (context) => _buildContent(
            context,
            LiquidGlassBlendGroup.of(context),
          ),
        ),
      );
    }

    return _buildContent(
      context,
      blendGroupLink,
    );
  }

  Widget _buildContent(BuildContext context, [GlassGroupLink? blendGroupLink]) {
    final renderScope = LiquidGlassRenderScope.of(context);
    final nearestMaterialize = GlassMaterializeScope.maybeOf(context);
    final settings = !identical(
              nearestMaterialize,
              renderScope.appliedMaterializeScope,
            ) &&
            nearestMaterialize != null
        ? GlassMaterializeScope.resolveSettings(
            context,
            renderScope.rawSettings,
          )
        : renderScope.settings;

    if (!ImageFilter.isShaderFilterSupported) {
      // No Impeller — render child without glass effect.
      // Use AdaptiveLiquidGlassLayer / LightweightLiquidGlass for non-Impeller.
      return child;
    }

    // Shapes inside a shared LiquidGlassLayer (such as a menu trigger pill
    // inside GlassTabBar.minimizable) dematerialize individually via an inner
    // GlassMaterializeScope while sibling shapes in the same layer stay
    // visible. Marking glassVisible false omits this shape from uShapeData[]
    // while keeping its slot order and layout intact for the closing morph.
    final isGlassVisible =
        ownLayerConfig != null || settings.visibility > 0.001;

    return _RawLiquidGlass(
      blendGroupLink: blendGroupLink ?? LiquidGlassBlendGroup.of(context),
      shape: shape,
      glassContainsChild: glassContainsChild,
      glassVisible: isGlassVisible,
      isCutout: isCutout,
      child: isCutout
          ? child
          : ClipPath(
              clipper: ShapeBorderClipper(shape: shape),
              clipBehavior: clipBehavior,
              // [LOCAL PATCH]: fold settings.visibility and any enclosing
              // GlassMaterializeScope.contentOpacity into a single
              // GlassControlledOpacity so resting glass pushes zero
              // OpacityLayers and nested opacity transitions cannot leave
              // RenderClipPath.needsCompositing stale (#676).
              child: GlassMaterializeScope.wrapContent(
                context,
                child,
                opacity: settings.visibility,
                alwaysMountOpacity: true,
              ),
            ),
    );
  }
}

class _RawLiquidGlass extends SingleChildRenderObjectWidget {
  const _RawLiquidGlass({
    required super.child,
    required this.shape,
    required this.glassContainsChild,
    required this.blendGroupLink,
    required this.glassVisible,
    required this.isCutout,
  });

  final LiquidShape shape;

  final bool glassContainsChild;

  final GlassGroupLink? blendGroupLink;

  final bool glassVisible;

  final bool isCutout;

  @override
  RenderObject createRenderObject(BuildContext context) {
    return RenderLiquidGlass(
      shape: shape,
      glassContainsChild: glassContainsChild,
      blendGroupLink: blendGroupLink,
      glassVisible: glassVisible,
      isCutout: isCutout,
    );
  }

  @override
  void updateRenderObject(
    BuildContext context,
    RenderLiquidGlass renderObject,
  ) {
    renderObject
      ..shape = shape
      ..glassContainsChild = glassContainsChild
      ..blendGroupLink = blendGroupLink
      ..glassVisible = glassVisible
      ..isCutout = isCutout;
  }
}

class RenderLiquidGlass extends RenderProxyBox
    with TransformTrackingRenderObjectMixin {
  RenderLiquidGlass({
    required LiquidShape shape,
    required bool glassContainsChild,
    required GlassGroupLink? blendGroupLink,
    bool glassVisible = true,
    bool isCutout = false,
  })  : _shape = shape,
        _glassVisible = glassVisible,
        _isCutout = isCutout,
        _glassContainsChild = glassContainsChild,
        _blendGroupLink = blendGroupLink;

  late LiquidShape _shape;
  LiquidShape get shape => _shape;
  set shape(LiquidShape value) {
    if (_shape == value) return;
    _shape = value;
    _cachedShapePath = null;
    markNeedsPaint();
    if (attached) _updateBlendGroupLink();
  }

  bool _glassContainsChild = true;
  bool get glassContainsChild => _glassContainsChild;
  set glassContainsChild(bool value) {
    if (_glassContainsChild == value) return;
    _glassContainsChild = value;
    if (attached) _updateBlendGroupLink();
  }

  bool _glassVisible;
  bool get glassVisible => _glassVisible;
  set glassVisible(bool value) {
    if (_glassVisible == value) return;
    _glassVisible = value;
    if (!value) {
      transformLayerHandle.layer = null;
      layer = null;
    }
    if (attached) _updateBlendGroupLink();
    markNeedsPaint();
  }

  bool _isCutout;
  bool get isCutout => _isCutout;
  set isCutout(bool value) {
    if (_isCutout == value) return;
    _isCutout = value;
    if (value) transformLayerHandle.layer = null;
    if (attached) _updateBlendGroupLink();
    markNeedsPaint();
  }

  GlassGroupLink? _blendGroupLink;
  set blendGroupLink(GlassGroupLink? value) {
    if (_blendGroupLink == value) return;
    _unregisterFromParentLayer();
    _blendGroupLink = value;
    if (attached) _registerWithLink();
  }

  final transformLayerHandle = LayerHandle<TransformLayer>();
  RenderLiquidGlassGeometry? _cachedBlendGroup;

  RenderLiquidGlassGeometry? _findEnclosingBlendGroup() {
    RenderObject? node = parent;
    while (node != null && node is! RenderLiquidGlassGeometry) {
      node = node.parent;
    }
    return node as RenderLiquidGlassGeometry?;
  }

  @override
  RenderObject? get transformTrackingAncestor =>
      _cachedBlendGroup ?? _findEnclosingBlendGroup();

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _cachedBlendGroup = _findEnclosingBlendGroup();
    layer?.ancestor = _cachedBlendGroup;
    _registerWithLink();
  }

  @override
  void detach() {
    _unregisterFromParentLayer();
    _cachedBlendGroup = null;
    layer?.ancestor = null;
    transformLayerHandle.layer = null;
    super.detach();
  }

  @override
  void dispose() {
    _unregisterFromParentLayer();
    _cachedBlendGroup = null;
    layer?.ancestor = null;
    transformLayerHandle.layer = null;
    super.dispose();
  }

  void _registerWithLink() {
    if (_blendGroupLink != null) {
      _blendGroupLink!.registerShape(
        this,
        _shape,
        glassContainsChild: _glassContainsChild,
      );
    }
  }

  void _unregisterFromParentLayer() {
    _blendGroupLink?.unregisterShape(this);
  }

  void _updateBlendGroupLink() {
    _blendGroupLink?.updateShape(
      this,
      _shape,
      glassContainsChild: _glassContainsChild,
    );
  }

  Size? _lastLayoutSize;
  LiquidShape? _lastLayoutShape;
  Path? _cachedShapePath;

  @override
  void performLayout() {
    super.performLayout();
    // Only invalidate the cached outer Path and notify the blend group when
    // size or shape actually changed; no-op relayouts at identical size/shape
    // must not force a synchronous SDF geometry matte rebuild.
    if (_lastLayoutSize != size || _lastLayoutShape != shape) {
      _lastLayoutSize = size;
      _lastLayoutShape = shape;
      _cachedShapePath = null;
      _blendGroupLink?.notifyShapeLayoutChanged(this);
    }
  }

  @override
  void onTransformChanged() {
    _blendGroupLink?.notifyShapeTransformChanged(this);
  }

  @override
  // ignore: must_call_super
  void paint(PaintingContext context, Offset offset) {
    if (!glassVisible) {
      // Keep the child mounted and paint its independent content channel in
      // the normal traversal while the blend group omits the glass surface.
      if (child case final content?) context.paintChild(content, offset);
      return;
    }

    setUpLayer(offset);
    // Push the tracking layer during the normal paint traversal.
    // We pass an empty painter because the child is NOT drawn here;
    // it is drawn by the blend group via paintFromLayer.
    // Pushing the layer ensures it is added to the scene, which
    // allows onTransformChanged to fire when the user scrolls.
    context.pushLayer(layer!, (context, offset) {}, offset);
  }

  void paintFromLayer(
    PaintingContext context,
    Matrix4 transform,
    Offset offset,
  ) {
    if (attached) {
      transformLayerHandle.layer = context.pushTransform(
        needsCompositing,
        offset,
        transform,
        (context, offset) {
          if (child case final content?) {
            context.paintChild(content, offset);
          }
        },
        oldLayer: transformLayerHandle.layer,
      );
    }
  }

  // The backdrop clip must follow shape-only morphs even without layout.
  Path getPath() => _cachedShapePath ??= shape.getOuterPath(Offset.zero & size);
}
