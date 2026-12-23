// Copyright 2024-2025 Tim Lehmann for whynotmake.it
//
// SPDX-License-Identifier: MIT
//
// Originally from liquid_glass_renderer (whynotmake.it).
// Maintained and evolved in-tree for liquid_glass_widgets.
// See lib/src/engine/ATTRIBUTION.md for provenance and modification history.

// ignore_for_file: public_member_api_docs

import 'dart:collection';
import 'dart:math';
import 'dart:ui';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import '../../renderer/liquid_glass_renderer.dart'
    show debugPaintLiquidGlassGeometry;
import '../glass_face_optics.dart';
import '../liquid_glass.dart' show RenderLiquidGlass;
import '../liquid_glass_settings.dart';
import '../render_liquid_glass_geometry.dart';
import '../shader_image_filter.dart';
import '../snap_rect_to_pixels.dart';

@pragma('vm:prefer-inline')
bool _isImageFilterTransform(RenderObject cursor) =>
    cursor is RenderTransform &&
    cursor.filterQuality != null &&
    cursor.child != null &&
    cursor.hasSize;

/// Returns the nearest ancestor [RenderTransform] of [node] that paints via an
/// [ImageFilterLayer] (`filterQuality != null`), such as Flutter's
/// `CupertinoSheetRoute` `ScaleTransition`.
///
/// When `filterQuality != null`, [RenderTransform.paint] rasterizes its child
/// into an unscaled offscreen subpass via `ImageFilter.matrix` and scales the
/// result afterwards, even though [RenderTransform.applyPaintTransform] still
/// multiplies the scale into `getTransformTo(null)`.
RenderTransform? findEnclosingImageFilterTransform(RenderObject node) {
  RenderObject? cursor = node.parent;
  while (cursor != null) {
    if (_isImageFilterTransform(cursor)) {
      return cursor as RenderTransform;
    }
    cursor = cursor.parent;
  }
  return null;
}

/// Returns `true` when [ancestor] is on [node]'s parent chain (or identical to
/// [node]), making it safe to pass as `ancestor:` to `localToGlobal` /
/// `getTransformTo`.
bool isRenderObjectAncestor(RenderObject ancestor, RenderObject node) {
  RenderObject? cursor = node;
  while (cursor != null) {
    if (identical(cursor, ancestor)) return true;
    cursor = cursor.parent;
  }
  return false;
}

Rect? _saveLayerClipRect(RenderObject node) {
  bool saves(Clip clip) => clip == Clip.antiAliasWithSaveLayer;
  if (node is! RenderBox || !node.hasSize) return null;
  return switch (node) {
    RenderClipRect(:final clipBehavior) when saves(clipBehavior) =>
      Offset.zero & node.size,
    RenderClipRRect(:final clipBehavior) when saves(clipBehavior) =>
      Offset.zero & node.size,
    RenderClipRSuperellipse(:final clipBehavior) when saves(clipBehavior) =>
      Offset.zero & node.size,
    RenderClipOval(:final clipBehavior) when saves(clipBehavior) =>
      Offset.zero & node.size,
    RenderClipPath(:final clipBehavior) when saves(clipBehavior) =>
      Offset.zero & node.size,
    RenderPhysicalModel(:final clipBehavior) when saves(clipBehavior) =>
      Offset.zero & node.size,
    RenderPhysicalShape(:final clipBehavior) when saves(clipBehavior) =>
      Offset.zero & node.size,
    _ => null,
  };
}

Size _rootSurfaceSizeOf(RenderObject node) => switch (node.owner?.rootNode) {
      final RenderView rv => rv.size,
      final RenderBox rb => rb.size,
      _ => Size.zero,
    };

/// Implemented by internal render objects outside [RenderBackdropFilter] and
/// [LiquidGlassRenderObject] that conditionally push a [BackdropFilterLayer]
/// around their children (for example, `LightweightLiquidGlass`).
abstract interface class BackdropPassProvider {
  /// Local-space bounds of the active [BackdropFilterLayer] pass, or `null`
  /// when painting directly into the enclosing pass.
  Rect? get activeBackdropPassRectLocal;
}

@pragma('vm:prefer-inline')
Rect? _boundedPassLocalRect(
  RenderObject cursor, {
  required bool passedThroughGlassShape,
}) {
  if (cursor is RenderBackdropFilter && cursor.hasSize) {
    // Flutter's BackdropFilter opens a pass scoped to its own logical size.
    return Offset.zero & cursor.size;
  }
  if (cursor case final BackdropPassProvider provider) {
    return provider.activeBackdropPassRectLocal;
  }
  if (cursor is LiquidGlassRenderObject) {
    if (passedThroughGlassShape || cursor.encloseDirectChildrenInPass) {
      return cursor.backdropPassClipRectLocal;
    }
    return null;
  }
  if (cursor is RenderShaderMask && cursor.hasSize) {
    return Offset.zero & cursor.size;
  }
  return _saveLayerClipRect(cursor);
}

@pragma('vm:prefer-inline')
bool _isTranslucentAlpha(double opacity) {
  final alpha = ui.Color.getAlphaFromOpacity(opacity);
  return alpha > 0 && alpha < 255;
}

@pragma('vm:prefer-inline')
bool _isTranslucentOpacityNode(RenderObject cursor) {
  if (cursor is RenderOpacity) {
    return _isTranslucentAlpha(cursor.opacity);
  }
  if (cursor is RenderSliverOpacity) {
    return _isTranslucentAlpha(cursor.opacity);
  }
  if (cursor is RenderAnimatedOpacityMixin) {
    return _isTranslucentAlpha(cursor.opacity.value);
  }
  return false;
}

/// Shared single-pass ancestor walk used by [findEnclosingBackdropPassRect],
/// [hasEnclosingTranslucentOpacity], and
/// [LiquidGlassRenderObject.resolveEnclosingPassForComposite].
({Rect? passRect, bool inOpacityPass}) _walkEnclosingPass(
  RenderObject node, {
  required Size? rootSurfaceSize,
  required bool includeOpacityAsPassRect,
  required bool suppressPassRectInOpacity,
  required bool computePassRect,
}) {
  RenderObject? cursor = node.parent;
  bool passedThroughGlassShape = false;
  RenderObject? passNode;
  Rect? passLocal;
  RenderTransform? filterTransform;
  bool inOpacityPass = false;
  bool hitBoundedBackdrop = false;

  while (cursor != null) {
    if (_isImageFilterTransform(cursor)) {
      filterTransform = cursor as RenderTransform;
      break;
    }
    if (!hitBoundedBackdrop) {
      if (cursor is RenderLiquidGlass) {
        passedThroughGlassShape = true;
      } else {
        final local = _boundedPassLocalRect(
          cursor,
          passedThroughGlassShape: passedThroughGlassShape,
        );
        if (cursor is LiquidGlassRenderObject) {
          passedThroughGlassShape = false;
        }
        if (local != null) {
          hitBoundedBackdrop = true;
          if (passNode == null) {
            passNode = cursor;
            passLocal = local;
          }
          if (!computePassRect) {
            return (passRect: null, inOpacityPass: false);
          }
        } else if (_isTranslucentOpacityNode(cursor)) {
          inOpacityPass = true;
          if (!computePassRect) {
            return (passRect: null, inOpacityPass: true);
          }
          if (includeOpacityAsPassRect &&
              passNode == null &&
              cursor is RenderBox &&
              cursor.hasSize) {
            passNode = cursor;
            passLocal = Offset.zero & cursor.size;
          }
        }
      }
    }
    cursor = cursor.parent;
  }

  if (!computePassRect) {
    return (passRect: null, inOpacityPass: inOpacityPass);
  }
  if (inOpacityPass && suppressPassRectInOpacity) {
    return (passRect: null, inOpacityPass: true);
  }
  if (passNode != null) {
    final global = MatrixUtils.transformRect(
      passNode.getTransformTo(filterTransform?.child),
      passLocal!,
    );
    final surfaceSize = filterTransform != null
        ? filterTransform.size
        : (rootSurfaceSize ?? _rootSurfaceSizeOf(node));
    // Coverage never exceeds the enclosing surface.
    return (
      passRect: global.intersect(Offset.zero & surfaceSize),
      inOpacityPass: inOpacityPass,
    );
  }
  if (filterTransform != null) {
    return (
      passRect: Offset.zero & filterTransform.size,
      inOpacityPass: inOpacityPass,
    );
  }
  return (passRect: null, inOpacityPass: inOpacityPass);
}

/// Logical rect of the nearest enclosing Impeller compositor pass that a
/// [BackdropFilterLayer] inside [node] samples from, or `null` when that pass
/// is the root surface.
///
/// The returned rect is in root screen coordinates unless [node] sits inside a
/// [RenderTransform] with non-null `filterQuality` (an [ImageFilterLayer]
/// subpass), in which case it is expressed in that transform child's unscaled
/// pre-filter coordinate space.
///
/// Recognises:
///   1. Flutter's [RenderBackdropFilter].
///   2. A [LiquidGlassRenderObject] whose `backdropPassClipRectLocal` is
///      non-null when [node] is inside a [RenderLiquidGlass] shape (or when
///      `encloseDirectChildrenInPass` is true).
///   3. A [RenderShaderMask] (e.g. `GlassModalSheet`'s expanded top-fade mask).
///   4. When [includeOpacity] is `true` (default, used by `ProgressiveBlur`),
///      a translucent [RenderOpacity] / [RenderAnimatedOpacityMixin]
///      (`0 < alpha < 255`) or a clip/physical widget with
///      [Clip.antiAliasWithSaveLayer].
///   5. A [RenderTransform] with non-null `filterQuality` (e.g.
///      `CupertinoSheetRoute`'s `ScaleTransition`).
Rect? findEnclosingBackdropPassRect(
  RenderObject node, {
  Size? rootSurfaceSize,
  bool includeOpacity = true,
}) =>
    _walkEnclosingPass(
      node,
      rootSurfaceSize: rootSurfaceSize,
      includeOpacityAsPassRect: includeOpacity,
      suppressPassRectInOpacity: false,
      computePassRect: true,
    ).passRect;

/// Returns `true` when [cursor] opens an Impeller compositor pass recognised by
/// [findEnclosingBackdropPassRect] (including translucent opacity layers).
bool isBackdropPassBoundary(
  RenderObject cursor, {
  required bool passedThroughGlassShape,
}) =>
    _boundedPassLocalRect(
          cursor,
          passedThroughGlassShape: passedThroughGlassShape,
        ) !=
        null ||
    _isTranslucentOpacityNode(cursor);

/// Returns `true` when [node] sits inside an enclosing translucent
/// [RenderOpacity], [RenderSliverOpacity], or [RenderAnimatedOpacityMixin]
/// (`0 < alpha < 255`) closer than any bounded backdrop pass
/// ([RenderBackdropFilter], own-layer [LiquidGlassRenderObject], or
/// [RenderTransform] with `filterQuality != null`).
///
/// Impeller allocates `OpacityLayer` as an unbounded tight-coverage `SaveLayer`
/// whose origin shifts with child shadows, `clipExpansion`, or padding and
/// whose buffer contains no backdrop from behind the opacity layer. Premium
/// glass therefore bypasses `BackdropFilterLayer` and paints directly onto
/// the canvas in Picture-local coordinates while translucent (#607).
bool hasEnclosingTranslucentOpacity(RenderObject node) => _walkEnclosingPass(
      node,
      rootSurfaceSize: null,
      includeOpacityAsPassRect: false,
      suppressPassRectInOpacity: false,
      computePassRect: false,
    ).inOpacityPass;

/// A render object that can assemble [RenderLiquidGlassGeometry] shapes and
/// render them to the screen with the liquid glass effect.
abstract class LiquidGlassRenderObject extends RenderProxyBox {
  LiquidGlassRenderObject({
    required GeometryRenderLink link,
    FragmentShader? renderShader,
    required LiquidGlassSettings settings,
    required double devicePixelRatio,
    double displayRefreshRate = 60.0,
    BackdropKey? backdropKey,
    ui.Image? captureImage,
    Offset captureOriginInScreenSpace = Offset.zero,
  })  : _renderShader = renderShader,
        _settings = settings,
        _devicePixelRatio = devicePixelRatio,
        _displayRefreshRate =
            displayRefreshRate.isFinite && displayRefreshRate > 0.0
                ? displayRefreshRate
                : 60.0,
        _backdropKey = backdropKey,
        _captureImage = captureImage,
        _captureOriginInScreenSpace = captureOriginInScreenSpace,
        _link = link,
        _cachedLightDir = Offset(
          cos(settings.lightAngle),
          -sin(settings.lightAngle),
        );

  FragmentShader? _renderShader;

  /// The render fragment shader, or `null` while still compiling lazily on
  /// first mount.
  FragmentShader? get renderShader => _renderShader;

  set renderShader(FragmentShader? value) {
    if (identical(_renderShader, value)) return;
    final wasCompositing = alwaysNeedsCompositing;
    _renderShader = value;
    if (wasCompositing != alwaysNeedsCompositing) {
      markNeedsCompositingBitsUpdate();
    }
    markNeedsPaint();
  }

  /// Whether Pass-1b frost is active on the current paint/composite pass.
  ///
  /// When `true` and [frostRowsBasePath] is non-null, Pass 1b clips its blur
  /// to odd pass-relative physical rows so the render shader can blend the
  /// blurred cloud with the sharp even-row ghost.
  ///
  /// When `true` and [frostRowsBasePath] is `null`, the effective frost
  /// opacity is `1.0` (`uFrost.x >= 1.0`, e.g. overlay platters such as
  /// `GlassModalSheet`, `GlassDialog`, `GlassMenu`, `GlassPopover`) so the
  /// shader returns the cloud directly without reading even rows and Pass 1b
  /// skips building and tessellating hundreds of 1-px [FrostRows] clip rects.
  @protected
  bool frostActive = false;

  /// Whether Pass-1b frost is currently active, for tests.
  @visibleForTesting
  bool get debugFrostActive => frostActive;

  /// Unshifted phase-0 frost row path in local coordinates, or null when
  /// frost is inactive, full-opacity (`uFrost.x >= 1.0`), on the capture path,
  /// or rotated/skewed.
  ///
  /// Translated by [frostRowsPhaseOffsetY] in compositing via an [OffsetLayer]
  /// so scrolling never clones/shifts the row [Path] or re-tessellates the
  /// [ClipPathLayer].
  @protected
  Path? frostRowsBasePath;

  /// Vertical phase translation (local logical px) applied to
  /// [frostRowsBasePath] so its rects land on odd pass-relative physical rows.
  @protected
  double frostRowsPhaseOffsetY = 0;

  /// With a frost, the alternate pixel rows its blur pass is clipped to, in
  /// local coordinates: every row with an odd y in the enclosing pass, over
  /// the glass's bounds. The render shader reads the frost's cloud from
  /// these rows and the sharp backdrop from the rows between (see uFrost in
  /// liquid_glass_render.frag). Null without a frost, on the capture path,
  /// or when the glass is rotated or skewed and rows in local space would
  /// not land on pixel rows.
  ///
  /// Lazily shifts [frostRowsBasePath] on demand (primarily for tests);
  /// production compositing uses [frostRowsBasePath] + [frostRowsPhaseOffsetY]
  /// directly with zero per-frame [Path] copies.
  Path? get frostRowsPath =>
      frostRowsBasePath == null ? null : _frostRowsCache.shiftedPath;

  /// Widest blur, as a sigma in physical pixels, that the render shader
  /// applies to the copy of the content showing through a frost; a wider
  /// [LiquidGlassSettings.blur] runs as its own pass first.
  static const double frostGhostMaxSigma = 2.4;

  // Built once per size and scale; phase-shifted via OffsetLayer while moving.
  final FrostRows _frostRowsCache = FrostRows();

  /// How many times the frost rows were built from scratch, for tests.
  @visibleForTesting
  int get debugFrostRowsBuilds => _frostRowsCache.builds;

  /// How many times the frost rows were materialized via [Path.shift], for tests.
  @visibleForTesting
  int get debugFrostRowsShifts => _frostRowsCache.shifts;

  /// Cached light direction vector — updated only when [settings.lightAngle]
  /// changes. Avoids recomputing cos/sin on every setting change.
  Offset _cachedLightDir;

  /// The size that the geometry texture should have.
  Size get desiredMatteSize;

  Matrix4 get matteTransform;

  /// Resolves [matteTransform] using an already-computed [screenTransform] to
  /// avoid redundant `getTransformTo(null)` tree walks.
  @protected
  Matrix4 resolveMatteTransform(Matrix4 screenTransform) => matteTransform;

  /// Local-space rect of the backdrop-reading compositor pass this render
  /// object opened on its last paint (the clip around its
  /// [BackdropFilterLayer]), or null when it painted via the capture path
  /// (no live backdrop pass opened). Descendant glass uses this via
  /// [enclosingBackdropPassRect] to find the pass its own fragment
  /// coordinates are relative to.
  Rect? backdropPassClipRectLocal;

  /// Whether direct children in [child] painted via [super.paint] should
  /// inherit [backdropPassClipRectLocal] even if they are not descendants of
  /// a [RenderLiquidGlass] shape.
  ///
  /// Defaults to `false` for [RenderLiquidGlassLayer] because it paints [child]
  /// outside the [BackdropFilterLayer] via [super.paint], and only paints
  /// [RenderLiquidGlass] shapes inside the backdrop pass.
  ///
  /// Test fixtures or custom subclasses that composite their [child] directly
  /// inside the backdrop pass can override this to `true`.
  bool get encloseDirectChildrenInPass => false;

  /// Resolves the phase-0 base path and vertical phase offset for the glass's
  /// current bounds and screen transform without cloning the [Path].
  ({Path base, double phaseOffsetY})? _resolveFrostRows(
    Matrix4 screenTransform,
    Rect passPhysical,
    double dpr,
  ) =>
      _frostRowsCache.resolve(
        transform: screenTransform,
        bounds: _paintBounds,
        passPhysical: passPhysical,
        dpr: dpr,
      );

  /// Resolves the updated `FrostRows` base path and vertical phase offset for
  /// a pre-composite sync (e.g. a moving hoisted Pass-1 layer) without
  /// rewriting render-shader uniforms.
  @protected
  ({Path base, double phaseOffsetY})? resolveFrostRowsForComposite({
    required Matrix4 screenTransform,
    required Rect? passLogical,
  }) {
    final dpr = devicePixelRatio;
    final passPhysical = passLogical == null
        ? Offset.zero & (desiredMatteSize * dpr)
        : Rect.fromLTRB(
            (passLogical.left * dpr).floorToDouble(),
            (passLogical.top * dpr).floorToDouble(),
            (passLogical.right * dpr).ceilToDouble(),
            (passLogical.bottom * dpr).ceilToDouble(),
          );
    return _resolveFrostRows(screenTransform, passPhysical, dpr);
  }

  /// Logical margin outside a clipping scrollable viewport within which glass
  /// mattes and layers pre-warm so fast flings enter view with zero pop-in.
  static const double _kViewportPrewarmMargin = 96.0;

  /// Returns `true` when this glass layer sits inside a clipping scrollable
  /// viewport (`RenderAbstractViewport`, e.g. `SingleChildScrollView` or
  /// `ListView`) and [localBounds] lies completely outside the viewport plus
  /// [_kViewportPrewarmMargin].
  ///
  /// Non-scrolling surfaces (or viewports with `Clip.none`) always return
  /// `false`.
  @protected
  bool isFarOutsideViewport(Rect localBounds) {
    if (localBounds.isEmpty || !localBounds.isFinite) return false;
    final viewport = RenderAbstractViewport.maybeOf(this);
    if (viewport is! RenderBox) return false;
    final box = viewport as RenderBox;
    if (!box.attached || !box.hasSize) return false;
    if (viewport is RenderViewportBase && viewport.clipBehavior == Clip.none) {
      return false;
    }
    final viewportSize = box.size;
    if (viewportSize.isEmpty || !viewportSize.isFinite) return false;
    final Matrix4 toViewport;
    try {
      toViewport = getTransformTo(box);
    } catch (_) {
      return false;
    }
    final inViewport = MatrixUtils.transformRect(toViewport, localBounds);
    final prewarmRect =
        (Offset.zero & viewportSize).inflate(_kViewportPrewarmMargin);
    return !inViewport.overlaps(prewarmRect);
  }

  /// Called by [paint] when this surface is culled far outside an enclosing
  /// scrollable viewport so subclasses can release active backdrop layers and
  /// hoisted Pass-1 entries.
  @protected
  void onCulledOffscreen() {}

  /// Returns the nearest enclosing [RenderTransform] that paints via an
  /// [ImageFilterLayer] (`filterQuality != null`), such as Flutter's
  /// `CupertinoSheetRoute` push-back `ScaleTransition`.
  ///
  /// When `filterQuality != null`, [RenderTransform.paint] rasterizes its child
  /// into an unscaled offscreen subpass via `ImageFilter.matrix` and scales the
  /// result afterwards, even though [RenderTransform.applyPaintTransform] still
  /// multiplies the scale into `getTransformTo(null)`.
  @protected
  RenderTransform? enclosingImageFilterTransform() =>
      findEnclosingImageFilterTransform(this);

  /// Transform from this render object's local coordinate space into the
  /// coordinate space of the Impeller render pass it actually paints into.
  ///
  /// Equals `getTransformTo(null)` (root screen space) in the common case, or
  /// `getTransformTo(filterTransform.child)` (pre-filter subpass space) when
  /// inside a [RenderTransform] with non-null [RenderTransform.filterQuality].
  @protected
  Matrix4 computePassTransform() {
    final filterTransform = enclosingImageFilterTransform();
    if (filterTransform != null) {
      return getTransformTo(filterTransform.child);
    }
    return getTransformTo(null);
  }

  /// Screen-space (logical) rect of the nearest enclosing Impeller compositor
  /// pass that a [BackdropFilterLayer] in this subtree samples from, or null
  /// when that pass is the root surface.
  ///
  /// On Impeller, every [BackdropFilterLayer] — and every [RenderTransform]
  /// with non-null `filterQuality` (which pushes an [ImageFilterLayer]) —
  /// renders its subtree into an offscreen pass. [FlutterFragCoord()] inside
  /// any shader nested in that subtree is relative to the pass, not the screen,
  /// and the backdrop texture the nested shader samples IS that pass. The
  /// live-path uniforms (`uSize`, `uGeometryOffset`, `uTouchPosition`) must
  /// therefore be expressed against this rect rather than the screen.
  ///
  /// Recognises three pass sources:
  ///   1. Flutter's own [RenderBackdropFilter] (any BackdropFilter widget).
  ///   2. A [LiquidGlassRenderObject] whose [backdropPassClipRectLocal] is
  ///      non-null (any own-layer glass surface on the live/backdrop path)
  ///      when the querying node is inside a [RenderLiquidGlass] shape (or
  ///      when [encloseDirectChildrenInPass] is true).
  ///   3. A [RenderTransform] with non-null `filterQuality` (e.g.
  ///      `CupertinoSheetRoute`'s delegated `ScaleTransition`), whose subpass
  ///      lives in `filterTransform.child`'s unscaled coordinate space.
  ///
  /// Returns null (→ uniforms reduce to current behaviour) when no such
  /// ancestor is found, i.e. the glass composes directly into the root pass.
  ///
  /// Excludes translucent [RenderOpacity] / [RenderAnimatedOpacityMixin]
  /// because Impeller allocates `OpacityLayer` as an unbounded tight-coverage
  /// `SaveLayer` whose origin does not match the opacity widget's layout rect;
  /// those are handled via [hasEnclosingTranslucentOpacity] and
  /// [paintLiquidGlassInOpacityPass] instead (#607).
  Rect? enclosingBackdropPassRect() => findEnclosingBackdropPassRect(
        this,
        rootSurfaceSize: desiredMatteSize,
        includeOpacity: false,
      );

  /// Whether this layer currently sits under a translucent [RenderOpacity] or
  /// [RenderAnimatedOpacityMixin] (`0 < alpha < 255`) closer than any bounded
  /// backdrop pass.
  bool enclosingTranslucentOpacity() => hasEnclosingTranslucentOpacity(this);

  late GeometryRenderLink _link;
  GeometryRenderLink get link => _link;
  set link(GeometryRenderLink value) {
    if (_link == value) return;
    markNeedsPaint();
    _link = value;
  }

  LiquidGlassSettings? _settings;
  LiquidGlassSettings get settings => _settings!;
  set settings(LiquidGlassSettings value) {
    if (_settings == value) return;
    // Only recompute the trig if lightAngle actually changed.
    if (value.lightAngle != _settings?.lightAngle) {
      _cachedLightDir = Offset(
        cos(value.lightAngle),
        -sin(value.lightAngle),
      );
    }
    // alwaysNeedsCompositing depends on _settings (effectiveThickness,
    // effectiveBlur, and — while _renderShader is still compiling — the
    // loading-fallback frost threshold). Capture the pre-update state and
    // request a compositing-bits re-evaluation whenever it flips.
    final wasCompositing = alwaysNeedsCompositing;
    _settings = value;
    if (wasCompositing != alwaysNeedsCompositing) {
      markNeedsCompositingBitsUpdate();
    }
    markNeedsPaint();
  }

  double _devicePixelRatio;
  double get devicePixelRatio => _devicePixelRatio;
  set devicePixelRatio(double value) {
    if (_devicePixelRatio == value) return;
    _devicePixelRatio = value;
    markNeedsPaint();
  }

  /// Active display refresh rate in Hz (e.g. `60.0`, `90.0`, `120.0`, `144.0`).
  ///
  /// Scales [animatingMattePixelBudget] inversely above 60 Hz so active morphs
  /// keep a constant GPU pixel-throughput budget on high-refresh-rate screens
  /// without decoupling optical updates from display motion.
  double _displayRefreshRate;
  double get displayRefreshRate => _displayRefreshRate;
  set displayRefreshRate(double value) {
    final normalized = value.isFinite && value > 0.0 ? value : 60.0;
    if (_displayRefreshRate == normalized) return;
    _displayRefreshRate = normalized;
    // Resting mattes are always rasterized at full devicePixelRatio, so a
    // refresh-rate change never requires repainting an idle surface.
  }

  /// The [BackdropKey] for blur-sharing via the layer's own [BackdropGroup].
  /// Set to [BackdropGroup.of(context)?.backdropKey] from the layer's local
  /// [BackdropGroup]; null when no group exists (no-op).
  BackdropKey? _backdropKey;
  BackdropKey? get backdropKey => _backdropKey;
  set backdropKey(BackdropKey? value) {
    if (_backdropKey == value) return;
    _backdropKey = value;
    markNeedsPaint();
  }

  // ── Capture-path fields ───────────────────────────────────────────────────
  //
  // When [captureImage] is non-null, [paintLiquidGlass] implementations MUST
  // use [paintLiquidGlassWithCapture] instead of the BackdropFilterLayer path.
  // The captured image is the background texture fed directly to the shader,
  // bypassing the live compositor read entirely.
  //
  // [captureOriginInScreenSpace] is the global (screen-space) logical-pixel
  // position of the RepaintBoundary that produced [captureImage]. It is used
  // to derive [uCaptureOffset]: the physical-pixel shift from the render
  // surface's canvas origin to the capture boundary's origin, which corrects
  // [FlutterFragCoord()] (canvas-local) into capture-image space.

  ui.Image? _captureImage;
  ui.Image? get captureImage => _captureImage;
  set captureImage(ui.Image? value) {
    if (identical(_captureImage, value)) return;
    _captureImage = value;
    markNeedsPaint();
  }

  Offset _captureOriginInScreenSpace = Offset.zero;
  Offset get captureOriginInScreenSpace => _captureOriginInScreenSpace;
  set captureOriginInScreenSpace(Offset value) {
    if (_captureOriginInScreenSpace == value) return;
    _captureOriginInScreenSpace = value;
    markNeedsPaint();
  }

  // ── Touch Specular fields ─────────────────────────────────────────────────
  //
  // Driven by GlassGlowLayerState via a ValueNotifier. The logical-pixel touch
  // position and spring-animated intensity are forwarded to the shader as
  // uTouchPosition (physical px) and uTouchIntensity.
  //
  // setTouchSpecular() is the only public mutation point: it guards against
  // redundant markNeedsPaint() calls (equality check on both fields) and
  // performs the DPR scale so callers work in logical pixels.

  /// Touch point in logical pixels (layer-local).
  Offset _touchPosition = Offset.zero;

  /// Spring-animated touch presence scalar [0.0 at rest, 1.0 while pressed].
  double _touchIntensity = 0.0;

  @visibleForTesting
  Offset get touchPosition => _touchPosition;

  @visibleForTesting
  double get touchIntensity => _touchIntensity;

  /// Updates the touch specular uniforms and schedules a repaint if changed.
  ///
  /// [position] must be in layer-local **logical pixels**.
  /// [intensity] must be in [0.0, 1.0].
  ///
  /// Called from [GlassGlowLayerState] on every spring animation tick via a
  /// [ValueNotifier] listener — never from a widget build or setState.
  void setTouchSpecular(Offset position, double intensity) {
    final clamped = intensity.clamp(0.0, 1.0);
    if (_touchPosition == position && _touchIntensity == clamped) return;
    _touchPosition = position;
    _touchIntensity = clamped;
    markNeedsPaint();
  }

  @override
  bool get alwaysNeedsCompositing {
    final s = _settings;
    if (s == null) return false;
    if (_renderShader != null) {
      return s.effectiveThickness > 0 || s.effectiveBlur > 0;
    }
    // During lazy shader init, paintLoadingFallback pushes a
    // BackdropFilterLayer + ClipPathLayer whenever blur or frostProxy > 0.05.
    final frostProxy = s.effectiveFrost * s.frostOpacity.clamp(0.0, 1.0);
    return max(s.effectiveBlur, frostProxy) > 0.05;
  }

  /// Pre-rendered geometry texture in the render object's LOCAL coordinate space.
  /// Because the geometry is recorded without `matteTransform`, its screen-space
  /// position is always derived synchronously at paint time — zero async lag.
  ui.Image? _geometryImage;
  @protected
  ui.Image? get geometryImage => _geometryImage;

  double _resolveFrostOpacity() => max(
        resolvedFaceOptics.effectiveFrostOpacity.clamp(0.0, 1.0) *
            (settings.effectiveFrost / 2).clamp(0.0, 1.0),
        1e-3,
      );

  /// Resolved CoreAnimation face optics for the current paint pass.
  @protected
  ResolvedGlassFaceOptics resolvedFaceOptics = ResolvedGlassFaceOptics.disabled;

  LiquidGlassSettings? _cachedFaceOpticsSettings;
  double _cachedFaceOpticsShortestSide = -1.0;

  /// Optional screen transform precomputed by a subclass's [paint] override
  /// (e.g. `RenderLiquidGlassLayer.paint`), reused across [writeScreenUniformsWith]
  /// and `paintLiquidGlass` to avoid duplicate `getTransformTo(null)` tree walks.
  @protected
  Matrix4? paintScreenTransformHint;

  /// Screen transform resolved during the current [paint] pass, exposed to
  /// subclasses' `paintLiquidGlass` to avoid a third `getTransformTo(null)` walk.
  @protected
  Matrix4? lastPaintScreenTransform;

  /// Enclosing backdrop pass rect resolved during the current [paint] pass,
  /// exposed to subclasses' `paintLiquidGlass` to avoid a second full render-tree
  /// walk in `enclosingBackdropPassRect`.
  @protected
  Rect? lastPaintPassRect;

  /// Whether the current [paint] pass detected an enclosing translucent
  /// [RenderOpacity] / [RenderAnimatedOpacityMixin] (`0 < alpha < 255`) closer
  /// than any bounded backdrop pass (#607).
  @protected
  bool lastPaintInOpacityPass = false;

  // Lightweight boundary-crossing listener tracking for ancestor
  // RenderAnimatedOpacityMixin (FadeTransition) nodes. Zero allocations and
  // zero listeners when no FadeTransition sits above this layer; only calls
  // markNeedsPaint() when alpha crosses the 255 <-> 1..254 boundary.
  Animation<double>? _primaryOpacityAnim;
  List<Animation<double>>? _extraOpacityAnims;
  bool _paintedOpacityTranslucent = false;

  void _detachOpacityListeners() {
    if (_primaryOpacityAnim != null) {
      _primaryOpacityAnim!.removeListener(_onAncestorOpacityChanged);
      _primaryOpacityAnim = null;
    }
    if (_extraOpacityAnims != null) {
      for (final anim in _extraOpacityAnims!) {
        anim.removeListener(_onAncestorOpacityChanged);
      }
      _extraOpacityAnims = null;
    }
  }

  void _onAncestorOpacityChanged() {
    if (!attached || _captureImage != null) return;
    bool anyZero = false;
    bool anyTranslucent = false;
    void inspect(Animation<double> anim) {
      final alpha = ui.Color.getAlphaFromOpacity(anim.value);
      if (alpha == 0) {
        anyZero = true;
      } else if (alpha < 255) {
        anyTranslucent = true;
      }
    }

    final primary = _primaryOpacityAnim;
    if (primary != null) inspect(primary);
    final extras = _extraOpacityAnims;
    if (extras != null) {
      for (final anim in extras) {
        inspect(anim);
      }
    }
    // While alpha == 0, RenderAnimatedOpacity skips painting its child; retain
    // _paintedOpacityTranslucent so returning to 0..254 or 255 triggers a
    // repaint only if the target mode differs from the last paint.
    if (anyZero) return;
    final effectiveTranslucent =
        anyTranslucent || enclosingTranslucentOpacity();
    if (effectiveTranslucent != _paintedOpacityTranslucent) {
      _paintedOpacityTranslucent = effectiveTranslucent;
      markNeedsPaint();
    }
  }

  /// Single-pass ancestor walk used during compositing (`_updateAtComposite`,
  /// `_queryHoistComposite`) to resolve both [passRect] and [inOpacityPass] in
  /// one traversal without touching listener state or allocating.
  @protected
  ({Rect? passRect, bool inOpacityPass}) resolveEnclosingPassForComposite() =>
      _walkEnclosingPass(
        this,
        rootSurfaceSize: desiredMatteSize,
        includeOpacityAsPassRect: false,
        suppressPassRectInOpacity: true,
        computePassRect: true,
      );

  /// Single-pass ancestor walk run once per [paint] call: resolves both the
  /// bounded enclosing backdrop pass rect (if any) and whether a closer
  /// translucent opacity pass exists, while keeping [RenderAnimatedOpacityMixin]
  /// boundary listeners synchronized with zero heap allocation on the common
  /// (0- or 1-FadeTransition) paths.
  ({Rect? passRect, bool inOpacityPass}) _resolveEnclosingPassForPaint() {
    RenderObject? cursor = parent;
    bool passedThroughGlassShape = false;
    RenderObject? passNode;
    Rect? passLocal;
    RenderTransform? filterTransform;
    bool inOpacityPass = false;
    Animation<double>? foundPrimary;
    List<Animation<double>>? foundExtras;
    bool hitBoundedBackdrop = false;

    while (cursor != null) {
      if (_isImageFilterTransform(cursor)) {
        filterTransform = cursor as RenderTransform;
        break;
      }
      if (!hitBoundedBackdrop) {
        if (cursor is RenderLiquidGlass) {
          passedThroughGlassShape = true;
        } else {
          final local = _boundedPassLocalRect(
            cursor,
            passedThroughGlassShape: passedThroughGlassShape,
          );
          if (cursor is LiquidGlassRenderObject) {
            passedThroughGlassShape = false;
          }
          if (local != null) {
            hitBoundedBackdrop = true;
            if (passNode == null) {
              passNode = cursor;
              passLocal = local;
            }
          } else {
            if (cursor is RenderAnimatedOpacityMixin) {
              final anim = cursor.opacity;
              if (foundPrimary == null) {
                foundPrimary = anim;
              } else if (!identical(foundPrimary, anim)) {
                foundExtras ??= <Animation<double>>[];
                if (!foundExtras.contains(anim)) {
                  foundExtras.add(anim);
                }
              }
            }
            if (_isTranslucentOpacityNode(cursor)) {
              inOpacityPass = true;
            }
          }
        }
      }
      cursor = cursor.parent;
    }

    // Sync FadeTransition listeners with zero churn when ancestors are unchanged.
    final bool sameSingle = identical(foundPrimary, _primaryOpacityAnim) &&
        foundExtras == null &&
        _extraOpacityAnims == null;
    if (!sameSingle) {
      bool sameMulti = identical(foundPrimary, _primaryOpacityAnim) &&
          foundExtras != null &&
          _extraOpacityAnims != null &&
          foundExtras.length == _extraOpacityAnims!.length;
      if (sameMulti) {
        for (var i = 0; i < foundExtras.length; i++) {
          if (!identical(foundExtras[i], _extraOpacityAnims![i])) {
            sameMulti = false;
            break;
          }
        }
      }
      if (!sameMulti) {
        _detachOpacityListeners();
        if (foundPrimary != null) {
          _primaryOpacityAnim = foundPrimary;
          foundPrimary.addListener(_onAncestorOpacityChanged);
        }
        if (foundExtras != null) {
          _extraOpacityAnims = foundExtras;
          for (final anim in foundExtras) {
            anim.addListener(_onAncestorOpacityChanged);
          }
        }
      }
    }
    _paintedOpacityTranslucent = inOpacityPass;

    if (inOpacityPass) {
      return (passRect: null, inOpacityPass: true);
    }
    if (passNode != null) {
      final global = MatrixUtils.transformRect(
        passNode.getTransformTo(filterTransform?.child),
        passLocal!,
      );
      final surfaceSize =
          filterTransform != null ? filterTransform.size : desiredMatteSize;
      return (
        passRect: global.intersect(Offset.zero & surfaceSize),
        inOpacityPass: false,
      );
    }
    if (filterTransform != null) {
      return (
        passRect: Offset.zero & filterTransform.size,
        inOpacityPass: false,
      );
    }
    return (passRect: null, inOpacityPass: false);
  }

  double _resolveShortestSideLogical() {
    double maxShortest = 0.0;
    for (final entry in _shapesWithGeometry) {
      if (!entry.$1.attached) continue;
      final shapes = entry.$2.shapes;
      // A followed geometry's shapes are drawn at the followed scale.
      final followedScale = entry.$1.followedTransform?.storage[0] ?? 1.0;
      if (shapes.isNotEmpty) {
        for (final shape in shapes) {
          if (shape.isCutout) continue;
          final s = shape.shapeBounds.shortestSide * followedScale;
          if (s > maxShortest) maxShortest = s;
        }
      } else {
        final s = entry.$2.bounds.shortestSide;
        if (s > maxShortest) maxShortest = s;
      }
    }
    if (maxShortest > 0.0) return maxShortest;
    return _geometryLocalBounds.shortestSide;
  }

  /// Bounding box of [_geometryImage] in the render object's LOCAL logical-pixel
  /// coordinate space (snapped to physical pixels).
  /// Apply `matteTransform` at paint time to get the current screen-space bounds.
  Rect _geometryLocalBounds = Rect.zero;
  @protected
  Rect get geometryLocalBounds => _geometryLocalBounds;

  /// Baseline physical-pixel budget for [_geometryImage] while its shape is
  /// animating on a 60 Hz display. See [animatingMattePixelBudget].
  static const double _kAnimatingMattePixelBudget = 1024 * 1024;

  /// Lower floor for [animatingMattePixelBudget] on ultra-high-refresh-rate
  /// displays (e.g. 144–240 Hz) so moving morph edges remain crisp.
  static const double _kMinAnimatingMattePixelBudget = 512 * 512;

  /// Physical-pixel budget for [_geometryImage] while its shape is animating.
  ///
  /// At `<= 60 Hz` this equals `1024 × 1024` (`1,048,576` px). Above `60 Hz`
  /// it scales inversely with [displayRefreshRate] (e.g. `512 × 1024` px at
  /// `120 Hz`, `~437 × 1024` px at `144 Hz`, floored at `512 × 512` px) so
  /// high-refresh-rate morphs keep the same per-second GPU pixel throughput as
  /// 60 Hz while resting surfaces always settle at full [devicePixelRatio].
  @visibleForTesting
  double get animatingMattePixelBudget {
    final hz = _displayRefreshRate;
    if (!hz.isFinite || hz <= 60.0) return _kAnimatingMattePixelBudget;
    return max(
      _kMinAnimatingMattePixelBudget,
      _kAnimatingMattePixelBudget * (60.0 / hz),
    );
  }

  /// Whether the previous paint rebuilt [_geometryImage]. A rebuild on the
  /// paint right after a rebuild means the shape is animating.
  bool _rebuiltGeometryLastPaint = false;

  /// Whether [_geometryImage] was built for an animating shape and still owes
  /// a rebuild once the shape comes to rest: it was rasterized below
  /// [devicePixelRatio], or its shapes were replayed where a resting matte
  /// rasterizes them on their own (see [rasterizeGeometryMattesSeparately]).
  bool _geometryImageUnsettled = false;

  /// Whether the paint that settles an unsettled matte is already requested.
  bool _settleGeometryScheduled = false;

  /// The shape transforms [_geometryImage] was rasterized with, relative to
  /// this render object. A blend group that moved on screen only needs a new
  /// matte if it moved relative to this layer, not when both moved together
  /// (glass scrolling with its content, a sheet sliding in).
  final List<Matrix4> _geometryImageTransforms = [];

  @override
  @mustCallSuper
  void attach(PipelineOwner owner) {
    super.attach(owner);
  }

  @override
  @mustCallSuper
  void detach() {
    _detachOpacityListeners();
    backdropPassClipRectLocal = null;
    lastPaintInOpacityPass = false;
    _paintedOpacityTranslucent = false;
    // Reset transient paint-state flags so a re-attached surface always starts
    // its first paint at full resolution, without inheriting stale animation
    // state (e.g. a surface that was animating when removed would otherwise
    // cap its first post-reattach matte).
    _rebuiltGeometryLastPaint = false;
    _settleGeometryScheduled = false;
    _settleFollowedScheduled = false;
    _followingTransforms.clear();
    _shapesWithGeometry.clear();
    super.detach();
  }

  Size? _lastLayoutSize;

  @override
  void performLayout() {
    super.performLayout();
    // Only invalidate the cached geometry matte when this layer's own size
    // actually changes; child shape/transform changes invalidate via
    // link._dirty and _sameTransformsAsMatte(). Previously overriding layout()
    // forced a full toImageSync matte rebuild on every parent relayout pass
    // even when constraints and size were unchanged.
    if (_lastLayoutSize != size) {
      _lastLayoutSize = size;
      needsGeometryUpdate = true;
    }
  }

  ui.Rect _paintBounds = ui.Rect.zero;

  @override
  ui.Rect get paintBounds => _paintBounds;

  // Reusable list to avoid per-frame allocations during paint traversal.
  final _shapesWithGeometry =
      <(RenderLiquidGlassGeometry, GeometryCache, Matrix4)>[];

  static final Matrix4 _kIdentityTransform = Matrix4.identity();

  /// [_geometryLocalBounds] as it was when [_geometryImage] was built.
  ///
  /// While the matte follows a uniform scale of its geometries,
  /// [_geometryLocalBounds] is this rect mapped through that transform, so
  /// every consumer of it (shader uniforms, the opacity pass, the capture
  /// path) draws the existing matte where the geometries are now.
  Rect _matteBuiltBounds = Rect.zero;

  /// Whether the paint that settles a followed matte is already requested.
  bool _settleFollowedScheduled = false;

  /// The single uniform scale + translation (in this render object's space)
  /// that maps every geometry from where [_geometryImage] was built to where
  /// it is drawn now.
  ///
  /// Returns the identity when nothing moved, and `null` when no single
  /// transform does it, the geometries were only translated, or following the
  /// scale would move a feature by more than
  /// [RenderLiquidGlassGeometry.maxFollowedScaleErrorPixels] — the matte must
  /// then be rebuilt.
  Matrix4? _matteFollowTransform() {
    if (_geometryImage == null ||
        _geometryImageTransforms.length != _shapesWithGeometry.length) {
      return null;
    }
    if (_sameTransformsAsMatte()) return _kIdentityTransform;
    Matrix4? followed;
    for (var i = 0; i < _shapesWithGeometry.length; i++) {
      final inverse = Matrix4.tryInvert(_geometryImageTransforms[i]);
      if (inverse == null) return null;
      final step = _shapesWithGeometry[i].$3.multiplied(inverse);
      followed ??= step;
      if (!isUniformScaleAndTranslation(step) ||
          !nearlyEqualTransforms(step, followed)) {
        return null;
      }
    }
    if (followed == null) return null;
    // Absorb floating-point residuals from [Matrix4.tryInvert] / composition
    // when geometries are back at where [_geometryImage] was built.
    if (nearlyEqualTransforms(followed, _kIdentityTransform)) {
      return _kIdentityTransform;
    }
    // A pure translation (scale 1) is rebuilt in the same frame, as before —
    // see `RenderLiquidGlassGeometry._transformFollowing` for why.
    final scale = followed.storage[0];
    if ((scale - 1).abs() < 1e-9) {
      return null;
    }
    // Enforce the same half-pixel feature-error bound as
    // `RenderLiquidGlassGeometry._transformFollowing` so a large scale between
    // this layer and a blend group (e.g. a 0.2x -> 1.0x zoom) cannot stretch a
    // low-resolution matte indefinitely. A 1e-4 slack avoids 1-ULP disagreement
    // when the geometry already passed the intra-group bound.
    var deepest = 0.0;
    for (var i = 0; i < _shapesWithGeometry.length; i++) {
      final builtScale = _geometryImageTransforms[i].storage[0].abs();
      final shapes = _shapesWithGeometry[i].$2.shapes;
      if (shapes.isNotEmpty) {
        for (final shape in shapes) {
          if (shape.isCutout) continue;
          deepest =
              max(deepest, shape.shapeBounds.shortestSide * builtScale / 2);
        }
      } else {
        deepest = max(deepest, _matteBuiltBounds.shortestSide / 2);
      }
    }
    final errorPixels = (scale - 1).abs() * deepest * devicePixelRatio;
    if (errorPixels >
        RenderLiquidGlassGeometry.maxFollowedScaleErrorPixels + 1e-4) {
      return null;
    }
    return followed;
  }

  void _drawMatteFollowing(Matrix4 followed) {
    _geometryLocalBounds = followed.isIdentity()
        ? _matteBuiltBounds
        : MatrixUtils.transformRect(followed, _matteBuiltBounds);
  }

  bool _hasFollowedGeometry() {
    for (final entry in _shapesWithGeometry) {
      if (entry.$1.followedTransform != null) return true;
    }
    return false;
  }

  /// Whether the matte drawn by this paint was built for a position other
  /// than where its geometries are now.
  bool _drawsFollowedMatte() =>
      (!identical(_geometryLocalBounds, _matteBuiltBounds) &&
          _geometryLocalBounds != _matteBuiltBounds) ||
      _hasFollowedGeometry();

  /// The geometry transforms composed by the last paint that drew a
  /// followed matte.
  final List<Matrix4> _followingTransforms = [];

  bool _sameAsFollowingTransforms() {
    if (_followingTransforms.isEmpty ||
        _followingTransforms.length != _shapesWithGeometry.length) {
      return false;
    }
    for (var i = 0; i < _followingTransforms.length; i++) {
      if (!nearlyEqualTransforms(
        _followingTransforms[i],
        _shapesWithGeometry[i].$3,
      )) {
        return false;
      }
    }
    return true;
  }

  void _recordFollowingTransforms() {
    _followingTransforms.clear();
    for (final entry in _shapesWithGeometry) {
      _followingTransforms.add(entry.$3);
    }
  }

  /// Requests one more paint after drawing a followed matte. While the scale
  /// keeps changing, this coalesces into the next animation frame; once the
  /// shapes come to rest, that paint sees unchanged transforms and rebuilds
  /// the matte directly at their resting place.
  void _scheduleFollowedSettle() {
    if (_settleFollowedScheduled) return;
    _settleFollowedScheduled = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _settleFollowedScheduled = false;
      if (attached && _followingTransforms.isNotEmpty) markNeedsPaint();
    });
  }

  /// Rebuilds any geometry currently following a scale and re-gathers
  /// [_shapesWithGeometry] and its combined bounding rect.
  Rect? _gatherShapesWithGeometry({bool forceRebuildFollowed = false}) {
    _shapesWithGeometry.clear();
    Rect? boundingBox;
    for (final geometryRo in link.shapes) {
      if (forceRebuildFollowed) {
        geometryRo.rebuildFollowedGeometry();
      }
      final geometry = geometryRo.maybeRebuildGeometry();
      if (geometry == null) continue;

      final transform = geometryRo.getTransformTo(this);
      // A geometry following its shapes is drawn through their scale.
      if (geometryRo.followedTransform case final followed?) {
        transform.multiply(followed);
      }
      _shapesWithGeometry.add((geometryRo, geometry, transform));

      final geoBounds = MatrixUtils.transformRect(
        transform,
        geometry.bounds,
      );
      boundingBox = boundingBox == null
          ? geoBounds
          : boundingBox.expandToInclude(geoBounds);
    }
    return boundingBox;
  }

  bool _sameTransformsAsMatte() {
    if (_geometryImageTransforms.length != _shapesWithGeometry.length) {
      return false;
    }
    for (var i = 0; i < _shapesWithGeometry.length; i++) {
      if (_shapesWithGeometry[i].$3 != _geometryImageTransforms[i]) {
        return false;
      }
    }
    return true;
  }

  /// Whether every shape is, right now, where [_geometryImage] was
  /// rasterized for it, relative to this render object.
  ///
  /// Unlike [_sameTransformsAsMatte], which compares what the last paint saw,
  /// this reads the live transforms, so it can be asked between paints. False
  /// whenever that can't be told.
  bool get matteMatchesShapeTransforms {
    final shapes = link.shapes;
    if (_geometryImage == null ||
        _geometryImageTransforms.length != shapes.length) {
      return false;
    }
    try {
      for (var i = 0; i < shapes.length; i++) {
        if (!shapes[i].attached) return false;
        final transform = shapes[i].getTransformTo(this);
        // Compose the followed transform exactly as paint() does.
        if (shapes[i].followedTransform case final followed?) {
          transform.multiply(followed);
        }
        if (!MatrixUtils.matrixEquals(
          transform,
          _geometryImageTransforms[i],
        )) {
          return false;
        }
      }
    } catch (_) {
      return false;
    }
    return true;
  }

  // MARK: Painting

  /// Paints a calibrated shader-free fallback while [renderShader] or any
  /// descendant [RenderLiquidGlassGeometry.geometryShader] is still compiling
  /// lazily on first mount, keeping child content visible with zero Element
  /// subtree remounts.
  @protected
  void paintLoadingFallback(
    PaintingContext context,
    Offset offset,
    List<(RenderLiquidGlassGeometry, List<ShapeGeometry>, Path, Matrix4)>
        shapes,
    Rect boundingBox,
  ) {
    for (final (geometryRo, _, _, _) in shapes) {
      if (!geometryRo.attached) continue;
      geometryRo.paintShapeContents(this, context, offset, insideGlass: true);
    }
    for (final (geometryRo, _, _, _) in shapes) {
      if (!geometryRo.attached) continue;
      geometryRo.paintShapeContents(this, context, offset, insideGlass: false);
    }
  }

  /// Called by [paint] on entering the full shader path so subclasses can
  /// release any transient layers allocated by [paintLoadingFallback].
  @protected
  void releaseLoadingFallbackLayers() {}

  /// Called by [paint] when the glass surface has nothing to render (empty
  /// bounds, zero thickness and zero blur, or empty loading fallback), so
  /// subclasses can release backdrop layers, hoisted passes, baked shadows,
  /// and cached paths immediately.
  @protected
  void onGlassInactive() {}

  @override
  @nonVirtual
  void paint(PaintingContext context, Offset offset) {
    // Guard: if this render object has been detached mid-frame (e.g. rapid
    // widget removal during isolate shutdown), skip all GPU operations to
    // prevent use-after-free on Mali GPU Vulkan resources.
    if (!attached) return;

    // Lazy shader initialization path: while either the render shader or any
    // blend group's geometry shader is still compiling asynchronously, skip
    // GPU matte allocation and paint a calibrated shader-free fallback so the
    // surface and all children are visible from frame 0 with zero remounts.
    var allShadersReady = renderShader != null;
    if (allShadersReady) {
      for (final geometryRo in link.shapes) {
        if (geometryRo.attached && geometryRo.geometryShader == null) {
          allShadersReady = false;
          break;
        }
      }
    }
    if (!allShadersReady) {
      _clearGeometryImage();
      final fallbackShapes =
          <(RenderLiquidGlassGeometry, List<ShapeGeometry>, Path, Matrix4)>[];
      Rect? fallbackBounds;
      for (final geometryRo in link.shapes) {
        if (!geometryRo.attached) continue;
        final (layerBounds, shapeList, _) = geometryRo.gatherShapeData();
        if (shapeList.isEmpty || layerBounds.isEmpty || !layerBounds.isFinite) {
          continue;
        }
        final transform = geometryRo.getTransformTo(this);
        final path = geometryRo.getPath(shapeList);
        fallbackShapes.add((geometryRo, shapeList, path, transform));
        final geoBounds = MatrixUtils.transformRect(transform, layerBounds);
        fallbackBounds = fallbackBounds == null
            ? geoBounds
            : fallbackBounds.expandToInclude(geoBounds);
      }
      if (fallbackBounds != null &&
          !fallbackBounds.isEmpty &&
          fallbackBounds.isFinite) {
        backdropPassClipRectLocal = null;
        _paintBounds = fallbackBounds;
        paintLoadingFallback(context, offset, fallbackShapes, fallbackBounds);
      } else {
        onGlassInactive();
      }
      super.paint(context, offset);
      return;
    }

    releaseLoadingFallbackLayers();

    Rect? boundingBox = _gatherShapesWithGeometry();

    if (boundingBox == null || boundingBox.isEmpty || !boundingBox.isFinite) {
      _clearGeometryImage();
      onGlassInactive();

      super.paint(context, offset);
      return;
    }

    _paintBounds = boundingBox;

    // Fast-path: if there is no geometric thickness and no blur, there is
    // nothing to render — skip the expensive geometry build and shader pass.
    if (settings.effectiveThickness <= 0 && settings.effectiveBlur <= 0) {
      _clearGeometryImage();
      onGlassInactive();
      backdropPassClipRectLocal = null;
      paintShapeContents(
        context,
        offset,
        _shapesWithGeometry,
        insideGlass: true,
      );
      paintShapeContents(
        context,
        offset,
        _shapesWithGeometry,
        insideGlass: false,
      );
      super.paint(context, offset);
      return;
    }

    // Off-screen scrollable viewport culling: when a glass surface lies far
    // outside a clipping scrollable viewport (e.g. off-screen cards in a
    // SingleChildScrollView or wide cacheExtent), skip synchronous toImageSync
    // matte builds, shadow baking, and BackdropFilterLayer passes while
    // keeping child content and transform tracking mounted so scrolling within
    // the pre-warm margin seamlessly builds the matte before reaching the screen.
    if (_captureImage == null &&
        !debugPaintLiquidGlassGeometry &&
        isFarOutsideViewport(boundingBox)) {
      backdropPassClipRectLocal = null;
      onCulledOffscreen();
      paintShapeContents(
        context,
        offset,
        _shapesWithGeometry,
        insideGlass: true,
      );
      paintShapeContents(
        context,
        offset,
        _shapesWithGeometry,
        insideGlass: false,
      );
      super.paint(context, offset);
      return;
    }

    // Geometries that were scaled together keep the matte, drawn through that
    // scale, instead of rasterizing a new matte on every frame of it.
    final matteFollow = _matteFollowTransform();
    final rebuildGeometry = needsGeometryUpdate ||
        _geometryImage == null ||
        link._dirty ||
        matteFollow == null;
    if (rebuildGeometry) {
      link._dirty = false;
      needsGeometryUpdate = false;

      // Synchronous rasterization (toImageSync) eliminates 1-frame jitter
      // during size animations (like modal sheet expansion).
      //
      // The first rebuild after a quiet paint is at full resolution; every
      // consecutive one is capped, since a shape that rebuilds on every paint
      // is animating and the matte is only on screen for one frame.
      _updateGeometrySync(
        _shapesWithGeometry,
        boundingBox,
        capped: _rebuiltGeometryLastPaint,
      );

      // The image is now current — no latency. On the very first frame there
      // is no previous image — fall through to the early-return below via the
      // null check on _geometryImage.
    } else if (_geometryImageUnsettled) {
      // The shape came to rest on an animation matte: settle it. If any
      // geometry inside is also followed and already still, settle both in
      // this single paint.
      if (_hasFollowedGeometry() && _sameAsFollowingTransforms()) {
        final settledBounds =
            _gatherShapesWithGeometry(forceRebuildFollowed: true);
        if (settledBounds != null &&
            !settledBounds.isEmpty &&
            settledBounds.isFinite) {
          boundingBox = settledBounds;
          _paintBounds = settledBounds;
        }
        link._dirty = false;
        needsGeometryUpdate = false;
      }
      _updateGeometrySync(_shapesWithGeometry, boundingBox, capped: false);
    } else if ((!matteFollow.isIdentity() || _hasFollowedGeometry()) &&
        _sameAsFollowingTransforms()) {
      // Two consecutive paints drew a followed matte at the same transforms:
      // the shapes have come to rest, so settle the matte here in this frame.
      final settledBounds =
          _gatherShapesWithGeometry(forceRebuildFollowed: true);
      if (settledBounds != null &&
          !settledBounds.isEmpty &&
          settledBounds.isFinite) {
        boundingBox = settledBounds;
        _paintBounds = settledBounds;
      }
      link._dirty = false;
      needsGeometryUpdate = false;
      _updateGeometrySync(_shapesWithGeometry, boundingBox, capped: false);
    } else {
      // Draw the existing matte through the scale.
      _drawMatteFollowing(matteFollow);
    }
    _rebuiltGeometryLastPaint = rebuildGeometry;
    // A followed matte is rebuilt once the shapes stop.
    if (_drawsFollowedMatte()) {
      _recordFollowingTransforms();
      _scheduleFollowedSettle();
    } else {
      _followingTransforms.clear();
    }

    if (debugPaintLiquidGlassGeometry) {
      _debugPaintGeometry(context, offset);
      paintShapeContents(
        context,
        offset,
        _shapesWithGeometry,
        insideGlass: true,
      );
      paintShapeContents(
        context,
        offset,
        _shapesWithGeometry,
        insideGlass: false,
      );
    } else {
      if (_geometryImage case final geometryImage?) {
        // Scale physical thickness to maintain identical logical rim width across DPRs.
        // The baseline visual thickness was tuned on a 3x Retina display.
        final dpr = devicePixelRatio;
        final scale = dpr / 3.0;

        final shortestSide = _resolveShortestSideLogical();
        if (!identical(_cachedFaceOpticsSettings, settings) ||
            _cachedFaceOpticsShortestSide != shortestSide) {
          resolvedFaceOptics = resolveGlassFaceOptics(settings, shortestSide);
          _cachedFaceOpticsSettings = settings;
          _cachedFaceOpticsShortestSide = shortestSide;
        }

        final screenTransform =
            paintScreenTransformHint ?? computePassTransform();
        final Rect? passRect;
        final bool inOpacityPass;
        if (_captureImage != null) {
          // Capture-mode layers draw directly onto canvas from captureImage and
          // never use paintLiquidGlassInOpacityPass, so detach any ancestor
          // FadeTransition listeners to avoid spurious boundary repaints.
          _detachOpacityListeners();
          _paintedOpacityTranslucent = false;
          passRect = enclosingBackdropPassRect();
          inOpacityPass = false;
        } else {
          final resolvedPass = _resolveEnclosingPassForPaint();
          passRect = resolvedPass.passRect;
          inOpacityPass = resolvedPass.inOpacityPass;
        }
        lastPaintScreenTransform = screenTransform;
        lastPaintPassRect = passRect;
        lastPaintInOpacityPass = inOpacityPass;

        if (!inOpacityPass) {
          writeScreenUniformsWith(
            screenTransform: screenTransform,
            passLogical: passRect,
          );

          renderShader!.setImageSampler(
            1,
            geometryImage,
            filterQuality: FilterQuality.medium,
          );
          _writeMaterialUniforms(
            renderShader!,
            dpr: dpr,
            scale: scale,
            captureOffset: Offset.zero,
            isCapture: false,
            hardwareBilinear: probeShaderFilterQuality(renderShader!),
          );
        } else {
          frostActive = false;
          frostRowsBasePath = null;
          frostRowsPhaseOffsetY = 0.0;
        }
        paintLiquidGlass(
          context,
          offset,
          _shapesWithGeometry,
          _paintBounds,
        );
      }
    }

    super.paint(context, offset);
  }

  /// Writes the uniforms that depend on where the glass is on screen (uSize,
  /// uGeometryOffset, uGeometrySize, uTouchPosition) and updates
  /// [frostRowsBasePath]/[frostRowsPhaseOffsetY] for that position, from the
  /// current [matteTransform]. Paint calls it, and so does a layer moved
  /// without a repaint, while it is composited.
  @protected
  void writeScreenUniforms() {
    writeScreenUniformsWith(
      screenTransform: computePassTransform(),
      passLogical: enclosingBackdropPassRect(),
    );
  }

  /// Same as [writeScreenUniforms], reusing caller-resolved [screenTransform]
  /// and [passLogical] to avoid duplicate render-tree walks during compositing.
  @protected
  void writeScreenUniformsWith({
    required Matrix4 screenTransform,
    required Rect? passLogical,
  }) {
    final dpr = devicePixelRatio;
    // Map the texture to exactly the bounds it was originally built for
    // (_geometryLocalBounds) rather than the newly expanding current frame
    // bounds (_paintBounds).
    //
    // Using _paintBounds causes severe multi-button jitter during animations:
    // as one button scales, _paintBounds expands/shifts to contain it. Since
    // the asynchronous texture lags 1 frame behind, rendering the old texture
    // using the new origin visually shifted entire group of buttons on the
    // screen until the next texture arrived.
    //
    // Locking the shader mapping to the precise bounds the texture was built
    // with ensures stable pixel positioning for the life of the texture.
    final activeBounds = MatrixUtils.transformRect(
      resolveMatteTransform(screenTransform),
      _geometryLocalBounds,
    ).snapToPixels(dpr);

    // On Impeller, any ancestor BackdropFilter (Flutter's or our own
    // own-layer glass) renders its subtree into an offscreen pass scoped to
    // that ancestor's clip. FlutterFragCoord() inside our shader is then
    // relative to that pass, not the screen, and the backdrop texture IS
    // that pass. Express uSize and uGeometryOffset against that pass rect.
    // When there is no such ancestor, passLogical is null and passPhysical
    // equals the full screen — uniforms reduce exactly to their previous
    // values (zero regression for top-level surfaces).
    // Impeller allocates offscreen-pass textures in whole physical pixels;
    // round out so our size matches the actual texture dimensions.
    final passPhysical = passLogical == null
        ? Offset.zero & (desiredMatteSize * dpr)
        : Rect.fromLTRB(
            (passLogical.left * dpr).floorToDouble(),
            (passLogical.top * dpr).floorToDouble(),
            (passLogical.right * dpr).ceilToDouble(),
            (passLogical.bottom * dpr).ceilToDouble(),
          );

    // The capture path draws without a live backdrop, so no frost.
    if (settings.effectiveFrost > 0 && _captureImage == null) {
      if (_resolveFrostOpacity() >= 1.0) {
        // Full cloud opacity (uFrost.x == 1.0): liquid_glass_render.frag skips
        // the sharp even-row ghost taps completely, so Pass 1b can blur the
        // full shape directly without building or tessellating hundreds of
        // 1-px FrostRows clip rectangles per frame.
        frostActive = true;
        frostRowsBasePath = null;
        frostRowsPhaseOffsetY = 0.0;
      } else {
        final resolved = _resolveFrostRows(screenTransform, passPhysical, dpr);
        frostActive = resolved != null;
        frostRowsBasePath = resolved?.base;
        frostRowsPhaseOffsetY = resolved?.phaseOffsetY ?? 0.0;
      }
    } else {
      frostActive = false;
      frostRowsBasePath = null;
      frostRowsPhaseOffsetY = 0.0;
    }

    final shader = renderShader!;
    // Slot 0-1: uSize — physical-pixel size of the enclosing compositor
    // pass (root surface when no backdrop ancestor exists).
    shader.setFloat(0, passPhysical.width);
    shader.setFloat(1, passPhysical.height);
    // Slots 2-5: uGeometryOffset + uGeometrySize, pass-relative.
    // Subtracting passPhysical.topLeft converts screen-space activeBounds
    // into coordinates relative to the pass texture's origin (0,0).
    shader.setFloat(2, activeBounds.left * dpr - passPhysical.left);
    shader.setFloat(3, activeBounds.top * dpr - passPhysical.top);
    shader.setFloat(4, activeBounds.width * dpr);
    shader.setFloat(5, activeBounds.height * dpr);
    // Slots 34-35: uTouchPosition (physical px); Slot 36: uTouchIntensity.
    // Multiply by DPR here so the shader receives physical-pixel coords
    // matching FlutterFragCoord() — GlassGlowLayerState delivers logical px.
    // Subtract passPhysical.topLeft for the same reason as uGeometryOffset:
    // touch position must be relative to the enclosing pass, not the screen.
    shader.setFloat(34, _touchPosition.dx * dpr - passPhysical.left);
    shader.setFloat(35, _touchPosition.dy * dpr - passPhysical.top);
    shader.setFloat(36, _touchIntensity.clamp(0.0, 1.0));
  }

  /// Writes slots 6..33 and 37..61 directly onto [shader] with zero
  /// intermediate `List<double>` or closure allocations per paint frame.
  void _writeMaterialUniforms(
    FragmentShader shader, {
    required double dpr,
    required double scale,
    required Offset captureOffset,
    required bool isCapture,
    required bool hardwareBilinear,
    Color? backgroundFallbackOverride,
    bool forcePassthrough = false,
  }) {
    final s = settings;
    final face = resolvedFaceOptics;
    final gc = s.effectiveGlassColor;
    final b = backgroundFallbackOverride ??
        s.platformViewFallbackColor ??
        s.effectiveBackerColor ??
        const Color(0x00000000);
    final warp = s.lensWarp;

    // Slots 6-9: uGlassColor (straight RGBA).
    shader.setFloat(6, gc.r);
    shader.setFloat(7, gc.g);
    shader.setFloat(8, gc.b);
    shader.setFloat(9, gc.a);
    // Slots 10-16: uOpticalProps + uLightConfig.
    shader.setFloat(10, s.effectiveRefractiveIndex);
    shader.setFloat(11, s.effectiveChromaticAberration);
    shader.setFloat(12, face.effectiveThickness * scale);
    shader.setFloat(13, face.effectiveRefractScale); // uRefractScale
    shader.setFloat(14, s.effectiveLightIntensity);
    shader.setFloat(15, s.effectiveAmbientStrength);
    shader.setFloat(16, s.effectiveSaturation);
    // Slots 17-18: uLightDirection.
    shader.setFloat(17, _cachedLightDir.dx);
    shader.setFloat(18, _cachedLightDir.dy);
    // Slots 19-21: uWhiten, uWhitenGated, uPinchStrength.
    shader.setFloat(19, s.effectiveWhitenStrength);
    shader.setFloat(20, s.whitenGated ? 1.0 : 0.0);
    shader.setFloat(21, s.pinchStrength);
    // Slots 22-25: uBackgroundFallback (straight RGBA).
    shader.setFloat(22, b.r);
    shader.setFloat(23, b.g);
    shader.setFloat(24, b.b);
    shader.setFloat(25, b.a);
    // Slots 26-27: uCaptureOffset.
    shader.setFloat(26, captureOffset.dx);
    shader.setFloat(27, captureOffset.dy);
    // Slots 28-31: uEdgeConfig (ambientRim, fresnelStrength, dprScale, edgeAbsorption).
    shader.setFloat(28, s.effectiveAmbientRim * scale);
    shader.setFloat(29, s.effectiveFresnelStrength);
    shader.setFloat(30, scale);
    shader.setFloat(31, s.effectiveEdgeAbsorption);
    // Slots 32-33: uPlatformViewMode, uBodyMode.
    shader.setFloat(
      32,
      (forcePassthrough ||
              s.platformViewMode == PlatformViewGlassMode.passthrough)
          ? 1.0
          : 0.0,
    );
    shader.setFloat(33, s.bodyMode == GlassBodyMode.clear ? 1.0 : 0.0);
    // Slots 37-40: uRimConfig + uLensModel.
    shader.setFloat(37, s.effectiveRimShade);
    shader.setFloat(38, s.effectiveRimLight);
    shader.setFloat(39, s.rimShadeEnds);
    shader.setFloat(40, s.lensModel == GlassLensModel.paraxial ? 1.0 : 0.0);
    // Slots 41-44: uFrost.
    if (isCapture) {
      shader.setFloat(41, 0.0);
      shader.setFloat(42, 0.0);
      shader.setFloat(43, 0.0);
      shader.setFloat(44, 1.0);
    } else {
      final frostOpacity = _resolveFrostOpacity();
      final ghostSigma = s.effectiveBlur * dpr;
      shader.setFloat(41, frostActive ? frostOpacity : 0.0);
      shader.setFloat(42, s.frostClamp.clamp(-1.0, 1.0));
      shader.setFloat(43, ghostSigma > frostGhostMaxSigma ? 0.0 : ghostSigma);
      shader.setFloat(44, max(s.blurWeight, 0.0));
    }
    // Slot 45: uBodyShade.
    shader.setFloat(45, s.effectiveBodyShade.clamp(0.0, 1.0));
    // Slots 46-53: uNativeLens + uNativeAberration (slot 52 = hardwareBilinear).
    final double hwBilinear = hardwareBilinear ? 1.0 : 0.0;
    if (warp == null) {
      shader.setFloat(46, 0.0);
      shader.setFloat(47, 0.0);
      shader.setFloat(48, 0.0);
      shader.setFloat(49, 0.0);
      shader.setFloat(50, 0.0);
      shader.setFloat(51, 0.0);
      shader.setFloat(52, hwBilinear);
      shader.setFloat(53, 0.0);
    } else {
      shader.setFloat(46, warp.displacement * dpr);
      shader.setFloat(47, warp.bevel * dpr);
      shader.setFloat(48, warp.ovalization);
      shader.setFloat(49, 1.0);
      shader.setFloat(50, warp.aberration * dpr);
      shader.setFloat(51, warp.aberrationBand * dpr);
      shader.setFloat(52, hwBilinear);
      shader.setFloat(53, 0.0);
    }
    // Slots 54-57: uFace.
    shader.setFloat(54, face.faceBlack);
    shader.setFloat(55, face.faceWhite);
    shader.setFloat(56, face.faceMaxLuma);
    shader.setFloat(57, face.faceFillAlpha);
    // Slots 58-61: uFaceExtra.
    shader.setFloat(58, face.faceChroma);
    shader.setFloat(59, face.bleedStrength);
    shader.setFloat(60, face.bleedSign);
    shader.setFloat(61, face.lumaBracketTint);
  }

  /// Slots 46-53 of the render shader: the native tab-bar lens backdrop warp
  /// (`uNativeLens`: displacement, bevel, ovalization, on) and its channel
  /// split (`uNativeAberration`: amount, band), in physical pixels.
  @visibleForTesting
  static List<double> lensWarpUniforms(GlassLensWarp? warp, double dpr) {
    if (warp == null) return const [0, 0, 0, 0, 0, 0, 0, 0];
    return [
      warp.displacement * dpr,
      warp.bevel * dpr,
      warp.ovalization,
      1.0,
      warp.aberration * dpr,
      warp.aberrationBand * dpr,
      0.0,
      0.0,
    ];
  }

  void _clearGeometryImage() {
    _geometryImage?.dispose();
    _geometryImage = null;
    _matteBuiltBounds = Rect.zero;
    _geometryImageUnsettled = false;
    _followingTransforms.clear();
    _geometryImageTransforms.clear();
  }

  /// Subclasses implement the actual glass rendering
  /// (e.g., with backdrop filters)
  void paintLiquidGlass(
    PaintingContext context,
    Offset offset,
    List<(RenderLiquidGlassGeometry, GeometryCache, Matrix4)> shapes,
    Rect boundingBox,
  );

  /// Direct-draw paint path used when [captureImage] is non-null.
  ///
  /// Instead of emitting a [BackdropFilterLayer] (which reads from the live
  /// compositor), this draws the shader as a plain rect onto the current canvas,
  /// binding the pre-captured background image to sampler slot 0.
  ///
  /// Coordinate math:
  ///   [FlutterFragCoord()] in a plain canvas.drawRect gives the fragment
  ///   position within the current compositing layer (the RepaintBoundary that
  ///   [LiquidGlassLayer] creates). [captureOriginInScreenSpace] is the global
  ///   logical-pixel origin of the capture boundary (from localToGlobal).
  ///   The physical-pixel offset between the two coordinate origins is:
  ///
  ///     uCaptureOffset = (captureOriginGlobal - thisRenderOriginGlobal) * dpr
  ///
  ///   Adding this to [FlutterFragCoord()] maps each fragment into capture-image
  ///   space, so [screenUV] correctly addresses the pre-captured bar texture.
  @protected
  void paintLiquidGlassWithCapture(
    PaintingContext context,
    Offset offset,
    List<(RenderLiquidGlassGeometry, GeometryCache, Matrix4)> shapes,
    Rect boundingBox,
    ui.Image capture,
  ) {
    if (!attached) return;

    final dpr = devicePixelRatio;

    // Our render object's global logical-pixel origin.
    final thisOriginGlobal = matteTransform.getTranslation();
    final thisOriginLogical = Offset(thisOriginGlobal.x, thisOriginGlobal.y);

    // Physical-pixel offset from our canvas origin → capture-boundary origin.
    // This is the uCaptureOffset uniform: it shifts FlutterFragCoord() (which
    // is relative to the compositing layer, i.e. our RepaintBoundary surface)
    // into the capture image's coordinate space.
    final captureOffset =
        (captureOriginInScreenSpace - thisOriginLogical) * dpr;

    // uSize: physical pixel dimensions of the captured image.
    final captureSize =
        ui.Size(capture.width.toDouble(), capture.height.toDouble());

    // Geometry bounds in screen space, snapped to pixels.
    final activeBounds = MatrixUtils.transformRect(
      matteTransform,
      _geometryLocalBounds,
    ).snapToPixels(dpr);

    // uGeometryOffset/uGeometrySize are relative to the capture origin
    // (not screen origin) so that geometryUV = (fragCoord + uCaptureOffset -
    // uGeometryOffset) / uGeometrySize resolves correctly.
    final geometryOffsetInCapture =
        (activeBounds.topLeft - captureOriginInScreenSpace) * dpr;
    final geometrySizePhysical = activeBounds.size * dpr;
    final scale = dpr / 3.0;

    final shader = renderShader!;
    // Slot 0-1: uSize — physical size of the capture image.
    shader.setFloat(0, captureSize.width);
    shader.setFloat(1, captureSize.height);
    // Slots 2-5: uGeometryOffset + uGeometrySize, relative to capture origin.
    shader.setFloat(2, geometryOffsetInCapture.dx);
    shader.setFloat(3, geometryOffsetInCapture.dy);
    shader.setFloat(4, geometrySizePhysical.width);
    shader.setFloat(5, geometrySizePhysical.height);
    // Slots 34-36: uTouchPosition (physical px) + uTouchIntensity.
    shader.setFloat(34, _touchPosition.dx * dpr);
    shader.setFloat(35, _touchPosition.dy * dpr);
    shader.setFloat(36, _touchIntensity.clamp(0.0, 1.0));
    _writeMaterialUniforms(
      shader,
      dpr: dpr,
      scale: scale,
      captureOffset: captureOffset,
      isCapture: true,
      hardwareBilinear: true,
    );
    // Slot 0: captured background image with hardware bilinear filtering
    // (replaces the BackdropFilter read and 4-tap manual textureBilinear).
    shader
      ..setImageSampler(0, capture, filterQuality: FilterQuality.low)
      ..setImageSampler(1, geometryImage!, filterQuality: FilterQuality.medium);

    // Draw the capture path: no BackdropFilterLayer needed — draw directly
    // onto the canvas over the expanded clip rect.
    final clipRect = boundingBox.expandToInclude(
      Rect.fromLTRB(
        boundingBox.left - 20,
        boundingBox.top - 15,
        boundingBox.right + 20,
        boundingBox.bottom + 15,
      ),
    );

    // Pass 1 (blur): retained even in capture mode — the blur layer reads from
    // the BackdropGroup which is the internal bar blur, not the external capture.
    // This is correct: the inner blur pass blurs icon content inside the glass,
    // the capture provides the bar background behind the glass.
    paintShapeContents(context, offset, shapes, insideGlass: true);

    // Pass 2: glass refraction shader as a plain canvas.drawRect.
    // No BackdropFilter wrapper; the captured image is already bound to slot 0.
    context.canvas
      ..save()
      ..clipRect(clipRect.shift(offset))
      ..drawRect(
        clipRect.shift(offset),
        Paint()..shader = renderShader!,
      )
      ..restore();

    // Pass 3: shape contents painted on top (non-glass child layer).
    paintShapeContents(context, offset, shapes, insideGlass: false);
  }

  // Lazily created, ref-counted 1×1 transparent texture bound to sampler slot 0
  // during [paintLiquidGlassInOpacityPass]. Zero GPU allocation until an
  // opacity pass is painted, and deterministically disposed when the last
  // consumer disposes (preventing Mali Vulkan isolate-shutdown retention and
  // leak_tracker warnings).
  static ui.Image? _opacityDummyImage;
  static int _opacityDummyRefCount = 0;
  bool _holdsOpacityDummyRef = false;

  /// Number of live [LiquidGlassRenderObject] instances currently holding a
  /// reference to the shared 1×1 opacity fallback texture, for tests.
  @visibleForTesting
  static int get debugOpacityDummyRefCount => _opacityDummyRefCount;

  /// Whether the shared 1×1 opacity fallback texture is currently allocated,
  /// for tests.
  @visibleForTesting
  static bool get debugHasOpacityDummyImage => _opacityDummyImage != null;

  ui.Image _acquireOpacityDummyImage() {
    var existing = _opacityDummyImage;
    if (existing == null) {
      final recorder = ui.PictureRecorder();
      ui.Canvas(recorder);
      final picture = recorder.endRecording();
      try {
        existing = picture.toImageSync(1, 1);
      } finally {
        picture.dispose();
      }
      _opacityDummyImage = existing;
      _opacityDummyRefCount = 1;
      _holdsOpacityDummyRef = true;
      return existing;
    }
    if (!_holdsOpacityDummyRef) {
      _holdsOpacityDummyRef = true;
      _opacityDummyRefCount++;
    }
    return existing;
  }

  void _releaseOpacityDummyImage() {
    if (!_holdsOpacityDummyRef) return;
    _holdsOpacityDummyRef = false;
    if (_opacityDummyRefCount > 0) {
      _opacityDummyRefCount--;
    }
    if (_opacityDummyRefCount == 0) {
      _opacityDummyImage?.dispose();
      _opacityDummyImage = null;
    }
  }

  /// Releases the cached 1×1 transparent texture used by the opacity-pass
  /// fallback, for tests.
  @visibleForTesting
  static void resetOpacityDummyImageForTesting() {
    _opacityDummyImage?.dispose();
    _opacityDummyImage = null;
    _opacityDummyRefCount = 0;
  }

  Color _resolveOpacityFallbackColor() {
    final s = settings;
    if (s.platformViewFallbackColor case final fallback? when fallback.a > 0) {
      return fallback;
    }
    if (s.bodyMode == GlassBodyMode.clear) {
      return const Color.fromARGB(36, 255, 255, 255);
    }
    final face = resolvedFaceOptics;
    if (face.isActive) {
      return face.faceFillAlpha >= 0
          ? const Color.fromARGB(92, 248, 248, 250)
          : const Color.fromARGB(108, 44, 44, 48);
    }
    final gc = s.effectiveGlassColor;
    if (gc.a > 0.05) {
      return gc.withValues(alpha: (gc.a * 1.4).clamp(0.28, 0.55));
    }
    return const Color.fromARGB(92, 248, 248, 250);
  }

  /// Direct-canvas paint path used when an enclosing [RenderOpacity] or
  /// [RenderAnimatedOpacityMixin] (`0 < alpha < 255`) wraps this glass layer
  /// (#607).
  ///
  /// Impeller allocates `OpacityLayer` as an unbounded tight-coverage
  /// `SaveLayer` whose origin shifts with child shadows / `clipExpansion` /
  /// padding and whose offscreen buffer holds no screen backdrop. Drawing
  /// [renderShader] directly onto [context.canvas] maps `FlutterFragCoord()`
  /// via `canvas.getTransform()` in Picture-local coordinates — invariant to
  /// `OpacityLayer`'s subpass origin — while keeping the exact SDF silhouette,
  /// rim lighting, hairline, and smooth alpha fade with child content.
  @protected
  void paintLiquidGlassInOpacityPass(
    PaintingContext context,
    Offset offset,
    List<(RenderLiquidGlassGeometry, GeometryCache, Matrix4)> shapes,
  ) {
    if (!attached) return;
    final shader = renderShader;
    final geometry = geometryImage;
    if (shader == null || geometry == null || _geometryLocalBounds.isEmpty) {
      paintShapeContents(context, offset, shapes, insideGlass: true);
      paintShapeContents(context, offset, shapes, insideGlass: false);
      return;
    }

    final drawRect = _geometryLocalBounds.shift(offset);
    final rawMatrix = context.canvas.getTransform();
    final canvasMatrix = Matrix4.fromFloat64List(rawMatrix);
    final rectInFragSpace = MatrixUtils.transformRect(canvasMatrix, drawRect);
    final double scaleX =
        sqrt(rawMatrix[0] * rawMatrix[0] + rawMatrix[1] * rawMatrix[1]);
    final double scaleY =
        sqrt(rawMatrix[4] * rawMatrix[4] + rawMatrix[5] * rawMatrix[5]);
    final double canvasScale = ((scaleX + scaleY) * 0.5).clamp(0.1, 16.0);
    final double scale = canvasScale / 3.0;

    // Map touch highlight into canvas fragment coordinates when active.
    final double touchX;
    final double touchY;
    if (_touchIntensity > 0.001) {
      final activeBounds = MatrixUtils.transformRect(
        resolveMatteTransform(
            lastPaintScreenTransform ?? computePassTransform()),
        _geometryLocalBounds,
      );
      touchX = rectInFragSpace.left +
          (_touchPosition.dx - activeBounds.left) * canvasScale;
      touchY = rectInFragSpace.top +
          (_touchPosition.dy - activeBounds.top) * canvasScale;
    } else {
      touchX = 0.0;
      touchY = 0.0;
    }

    // Slot 0-1: uSize — 1×1 transparent dummy backdrop.
    shader.setFloat(0, 1.0);
    shader.setFloat(1, 1.0);
    // Slots 2-5: uGeometryOffset + uGeometrySize in Picture fragment coords.
    shader.setFloat(2, rectInFragSpace.left);
    shader.setFloat(3, rectInFragSpace.top);
    shader.setFloat(4, rectInFragSpace.width);
    shader.setFloat(5, rectInFragSpace.height);
    // Slots 34-36: uTouchPosition + uTouchIntensity.
    shader.setFloat(34, touchX);
    shader.setFloat(35, touchY);
    shader.setFloat(36, _touchIntensity.clamp(0.0, 1.0));

    _writeMaterialUniforms(
      shader,
      dpr: canvasScale,
      scale: scale,
      captureOffset: Offset.zero,
      isCapture: true,
      hardwareBilinear: true,
      backgroundFallbackOverride: _resolveOpacityFallbackColor(),
      forcePassthrough: true,
    );
    shader
      ..setImageSampler(
        0,
        _acquireOpacityDummyImage(),
        filterQuality: FilterQuality.low,
      )
      ..setImageSampler(
        1,
        geometry,
        filterQuality: FilterQuality.medium,
      );

    paintShapeContents(context, offset, shapes, insideGlass: true);

    context.canvas.drawRect(
      drawRect,
      Paint()..shader = shader,
    );

    paintShapeContents(context, offset, shapes, insideGlass: false);
  }

  @protected
  void paintShapeContents(
    PaintingContext context,
    Offset offset,
    List<(RenderLiquidGlassGeometry, GeometryCache, Matrix4)> shapes, {
    required bool insideGlass,
  }) {
    for (final (geometryRenderObject, _, _) in shapes) {
      geometryRenderObject.paintShapeContents(
        this,
        context,
        offset,
        insideGlass: insideGlass,
      );
    }
  }

  void _debugPaintGeometry(PaintingContext context, Offset offset) {
    if (_geometryImage case final geometryImage?) {
      // The geometry image is in local space. Draw it into _geometryLocalBounds
      // so it stays aligned with both capped and scale-followed mattes.
      context.canvas.drawImageRect(
        geometryImage,
        Rect.fromLTWH(
          0,
          0,
          geometryImage.width.toDouble(),
          geometryImage.height.toDouble(),
        ),
        _geometryLocalBounds,
        Paint()..blendMode = BlendMode.src,
      );
    }
  }

  /// Synchronously rasterizes the geometry picture using [ui.Picture.toImageSync].
  /// This eliminates the 1-frame async lag that caused visible ghosting during
  /// modal sheet and button-group animations. For the small pill-shape geometry
  /// used here, synchronous GPU upload is sub-millisecond and safe.
  ///
  /// With [capped], the matte is rasterized at [_matteDevicePixelRatio], its
  /// shapes are replayed rather than rasterized on their own, and one more
  /// paint is requested so it settles once the shape stops changing.
  void _updateGeometrySync(
    List<(RenderLiquidGlassGeometry, GeometryCache, Matrix4)> geometries,
    Rect bounds, {
    required bool capped,
  }) {
    final matteDevicePixelRatio =
        _matteDevicePixelRatio(bounds.size, capped: capped);
    // Record canvas commands synchronously — pure CPU work.
    final separateMattes = rasterizeGeometryMattesSeparately;
    final rasterizeShapes = !capped && separateMattes;
    final (picture, localBounds, imageSize, replayedUnrendered) =
        _recordGeometryPicture(
      geometries,
      bounds,
      matteDevicePixelRatio,
      rasterizeShapes: rasterizeShapes,
    );

    try {
      // Synchronous GPU rasterization — no async lag.
      // Clamp to ≥1: jelly squash can push geometry to near-zero size and
      // toImageSync(0, n) throws "Invalid image dimensions".
      final image = picture.toImageSync(
        max(1, imageSize.width.ceil()),
        max(1, imageSize.height.ceil()),
      );

      _clearGeometryImage();
      _geometryImage = image;
      _geometryImageTransforms
        ..clear()
        ..addAll([for (final (_, _, transform) in geometries) transform]);
      _geometryLocalBounds = localBounds;
      _matteBuiltBounds = localBounds;
      _geometryImageUnsettled = matteDevicePixelRatio < devicePixelRatio ||
          (capped && separateMattes && replayedUnrendered);
      // No markNeedsPaint() needed — we are already inside paint().
      if (_geometryImageUnsettled) _scheduleGeometrySettle();
    } finally {
      picture.dispose();
    }
  }

  /// The pixel ratio to rasterize the geometry matte at.
  ///
  /// A resting surface builds its matte once and holds it, so full resolution
  /// costs nothing per frame there and it is always rasterized at
  /// [devicePixelRatio]. An animating surface rebuilds it on every frame, and
  /// the raster thread frees each texture some frames after the UI thread
  /// allocated the next: a sheet-sized matte is ~8 MB at 3×, which at 120 Hz
  /// grows the working set by hundreds of megabytes for the length of the
  /// animation. While [capped], the matte is scaled down to at most
  /// [_kAnimatingMattePixelBudget] physical pixels. The render shader samples
  /// it through a normalized UV with bilinear filtering, so a moving edge at
  /// ~1.5× is not visibly different from 3×; a capsule or tab bar is under
  /// the budget at any pixel ratio and is untouched.
  double _matteDevicePixelRatio(Size logicalSize, {required bool capped}) {
    final dpr = devicePixelRatio;
    if (!capped) return dpr;
    final budget = animatingMattePixelBudget;
    final pixels = logicalSize.width * logicalSize.height * dpr * dpr;
    if (pixels <= budget) return dpr;
    return dpr * sqrt(budget / pixels);
  }

  /// Requests one more paint after a capped rebuild. Nothing repaints a
  /// surface once its animation stops, so without this it would rest on the
  /// last animation matte.
  void _scheduleGeometrySettle() {
    if (_settleGeometryScheduled) return;
    _settleGeometryScheduled = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _settleGeometryScheduled = false;
      if (attached && _geometryImageUnsettled) markNeedsPaint();
    });
  }

  @override
  @mustCallSuper
  void dispose() {
    _detachOpacityListeners();
    _clearGeometryImage();
    _shapesWithGeometry.clear();
    _releaseOpacityDummyImage();
    // Break reference chains to prevent stale GPU resource retention during
    // isolate shutdown. The render shader holds a DlRuntimeEffectColorSource
    // that retains Vulkan textures — nulling _settings ensures no closure
    // retains a path back to the shader's GPU resources past the Vulkan
    // context lifetime (Crash 2 in Mali GPU crash analysis).
    _settings = null;
    _cachedFaceOpticsSettings = null;
    paintScreenTransformHint = null;
    lastPaintScreenTransform = null;
    lastPaintPassRect = null;
    lastPaintInOpacityPass = false;
    _paintedOpacityTranslucent = false;
    super.dispose();
  }

  // MARK: Geometry

  @protected
  bool needsGeometryUpdate = true;

  /// Records all geometry drawing commands into a [ui.Picture] synchronously.
  /// Returns the picture, the LOCAL-SPACE bounding rect, the physical pixel
  /// size needed for rasterization at [matteDevicePixelRatio], and whether any
  /// finite [UnrenderedGeometryCache] was replayed via `drawPicture`. The
  /// caller is responsible for disposing the picture after rasterization.
  ///
  /// With [rasterizeShapes], a shape whose matte is still a picture is
  /// rasterized on its own and drawn as an image instead of being replayed
  /// (see [rasterizeGeometryMattesSeparately]).
  ///
  /// ## Local-space rasterization (A3)
  ///
  /// The geometry is recorded WITHOUT applying [matteTransform] (position,
  /// jelly scale, global screen offset). This means:
  ///
  /// - The image represents the pill SDF purely in the render object's own
  ///   coordinate space, at its current LOCAL size.
  /// - [matteTransform] is applied SYNCHRONOUSLY at paint time to derive the
  ///   screen-space [uGeometryOffset] / [uGeometrySize] uniforms — no 1-2
  ///   frame async lag, no correction needed.
  /// - Geometry rebuilds are only needed when the LOCAL shape changes
  ///   (layout/style), not for every position or jelly-scale animation frame.
  (ui.Picture, Rect, Size, bool) _recordGeometryPicture(
    List<(RenderLiquidGlassGeometry, GeometryCache, Matrix4)> geometries,
    Rect bounds,
    double matteDevicePixelRatio, {
    required bool rasterizeShapes,
  }) {
    // Work in local coordinate space — no matteTransform applied.
    // Inflate by 2 logical pixels (= 2×DPR physical pixels after snapToPixels
    // aligns to the pixel grid) to ensure the anti-aliased SDF edge is fully
    // captured. Without this, the picture boundaries tightly crop the fractional
    // edge pixels, abruptly cutting off the rim lighting at the pill boundary.
    final localBounds = bounds.snapToPixels(devicePixelRatio).inflate(2.0);
    final size = localBounds.size * matteDevicePixelRatio;

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    var replayedUnrendered = false;

    for (final (_, geometry, transform) in geometries) {
      canvas
        ..save()
        ..scale(matteDevicePixelRatio)
        // Shift so localBounds.topLeft is the texture origin.
        ..translate(-localBounds.left, -localBounds.top)
        // Apply geometry-local → glass-local transform only (no matteTransform).
        ..transform(transform.storage)
        // Each shape's matte is in physical pixels at the real pixel ratio.
        ..scale(1 / devicePixelRatio)
        ..translate(
          geometry.matteBounds.topLeft.dx,
          geometry.matteBounds.topLeft.dy,
        );

      switch (geometry) {
        case UnrenderedGeometryCache(matte: final picture):
          final matteBounds = geometry.matteBounds;
          if (rasterizeShapes && matteBounds.isFinite) {
            // The recorded picture keeps the image alive, so this handle can
            // go straight away. Fall back to replaying the picture if
            // synchronous rasterization fails transiently (matching
            // UnrenderedGeometryCache.render).
            ui.Image? image;
            try {
              image = picture.toImageSync(
                max(1, matteBounds.width.ceil()),
                max(1, matteBounds.height.ceil()),
              );
              canvas.drawImage(
                image,
                Offset.zero,
                Paint()..filterQuality = FilterQuality.medium,
              );
            } catch (_) {
              canvas.drawPicture(picture);
            } finally {
              image?.dispose();
            }
          } else {
            if (matteBounds.isFinite) replayedUnrendered = true;
            canvas.drawPicture(picture);
          }
        case RenderedGeometryCache(matte: final image):
          // The geometry-local transform above can scale this matte (shapes
          // under a Transform/LiquidStretch inside a shared layer). Paint()
          // defaults to FilterQuality.none — nearest — which stair-steps
          // the edge under any non-1:1 mapping; medium restores bilinear
          // resampling.
          canvas.drawImage(
            image,
            Offset.zero,
            Paint()..filterQuality = FilterQuality.medium,
          );
      }

      canvas.restore();
    }

    return (recorder.endRecording(), localBounds, size, replayedUnrendered);
  }
}

class GeometryRenderLink {
  final List<RenderLiquidGlassGeometry> _shapeGeometries = [];

  UnmodifiableListView<RenderLiquidGlassGeometry> get shapes =>
      UnmodifiableListView(_shapeGeometries);

  bool _dirty = false;

  void registerGeometry(
    RenderLiquidGlassGeometry renderObject,
  ) {
    _dirty = true;
    // Idempotent: the layer paints one matte per entry, and [unregisterGeometry]
    // removes a single entry, so a duplicate would be painted twice and
    // outlive its detach.
    if (_shapeGeometries.contains(renderObject)) return;
    _shapeGeometries.add(renderObject);
  }

  /// Signals that a geometry object has completed a rebuild and the render
  /// layer should integrate the updated result on the next paint.
  void notifyGeometryChanged(RenderLiquidGlassGeometry renderObject) {
    _dirty = true;
  }

  void unregisterGeometry(RenderLiquidGlassGeometry renderObject) {
    if (_shapeGeometries.remove(renderObject)) {
      _dirty = true;
    }
  }

  void dispose() {
    _shapeGeometries.clear();
  }
}

class InheritedGeometryRenderLink extends InheritedWidget {
  const InheritedGeometryRenderLink({
    required this.link,
    required super.child,
    super.key,
  });

  final GeometryRenderLink link;

  static GeometryRenderLink? of(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<InheritedGeometryRenderLink>()
        ?.link;
  }

  @override
  bool updateShouldNotify(covariant InheritedGeometryRenderLink oldWidget) {
    return oldWidget.link != link;
  }
}

/// The frost's pixel rows: one rect per odd pass-relative physical row across
/// a glass's bounds, in its local coordinates.
///
/// The rows only depend on the glass's size and scale and on where its top
/// edge falls between two pass rows (its phase, 0 to 2 physical px). So they
/// are built once for phase 0, with a row beyond each edge, and a glass that
/// moves (a scroll, a sheet sliding in) gets them shifted by its phase
/// instead of rebuilt. Rows past the edges don't matter: the frost is clipped
/// to the shape first.
class FrostRows {
  Path? _base;
  Path? _shifted;
  Rect? _bounds;
  double _scaleX = 0;
  double _scaleY = 0;
  double _dpr = 0;
  double _phase = -1;
  double _phaseOffsetY = 0;

  /// How many times the rows were built from scratch.
  int builds = 0;

  /// How many times the rows were cloned via [Path.shift].
  int shifts = 0;

  /// Resolves the phase-0 base [Path] and local vertical phase offset without
  /// cloning or shifting the [Path], or returns `null` when [transform]
  /// rotates, skews, or flips so rows in local space would not land on pixel
  /// rows.
  ({Path base, double phaseOffsetY})? resolve({
    required Matrix4 transform,
    required Rect bounds,
    required Rect passPhysical,
    required double dpr,
  }) {
    final storage = transform.storage;
    const tolerance = 1e-6;
    final sx = storage[0];
    final sy = storage[5];
    if (storage[1].abs() > tolerance ||
        storage[4].abs() > tolerance ||
        storage[3].abs() > tolerance ||
        storage[7].abs() > tolerance ||
        sx <= 0 ||
        sy <= 0) {
      return null;
    }
    if (_base == null ||
        bounds != _bounds ||
        sx != _scaleX ||
        sy != _scaleY ||
        dpr != _dpr) {
      _base = _build(bounds, sx, sy, dpr);
      _bounds = bounds;
      _scaleX = sx;
      _scaleY = sy;
      _dpr = dpr;
      _phase = -1;
      _shifted = null;
    }
    // Pass-relative physical y of the glass's top edge, modulo two rows.
    // Dart's % is Euclidean, so the phase is in [0, 2).
    final top = bounds.top * sy + storage[13];
    final phase = (top * dpr - passPhysical.top) % 2;
    if (phase != _phase) {
      _phase = phase;
      _phaseOffsetY = -phase / (dpr * sy);
      _shifted = null;
    }
    return (base: _base!, phaseOffsetY: _phaseOffsetY);
  }

  /// Lazily materializes the phase-shifted [Path] for the last [resolve] call.
  Path? get shiftedPath {
    final base = _base;
    if (base == null) return null;
    if (_shifted == null) {
      shifts++;
      _shifted = base.shift(Offset(0, _phaseOffsetY));
    }
    return _shifted;
  }

  /// The rows for a glass of [bounds] under [transform] (local to screen),
  /// drawn into a pass at [passPhysical], or null when [transform] rotates,
  /// skews or flips, and rows in local space would not land on pixel rows.
  Path? rows({
    required Matrix4 transform,
    required Rect bounds,
    required Rect passPhysical,
    required double dpr,
  }) {
    final resolved = resolve(
      transform: transform,
      bounds: bounds,
      passPhysical: passPhysical,
      dpr: dpr,
    );
    if (resolved == null) return null;
    return shiftedPath;
  }

  /// The odd rows of a glass whose top edge sits on an even pass row:
  /// physical offsets -1, 1, 3, ... from the top edge, through one row past
  /// the bottom.
  Path _build(Rect bounds, double sx, double sy, double dpr) {
    builds++;
    final rowHeight = 1 / (dpr * sy);
    final left = bounds.left - 1 / (dpr * sx);
    final right = bounds.right + 1 / (dpr * sx);
    final physicalHeight = bounds.height * sy * dpr;
    final path = Path();
    for (var offset = -1.0; offset <= physicalHeight + 1; offset += 2) {
      final rowTop = bounds.top + offset * rowHeight;
      path.addRect(Rect.fromLTRB(left, rowTop, right, rowTop + rowHeight));
    }
    return path;
  }
}
