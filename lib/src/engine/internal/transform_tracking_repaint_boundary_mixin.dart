// Copyright 2024-2025 Tim Lehmann for whynotmake.it
//
// SPDX-License-Identifier: MIT
//
// Originally from liquid_glass_renderer (whynotmake.it).
// Maintained and evolved in-tree for liquid_glass_widgets.
// See lib/src/engine/ATTRIBUTION.md for provenance and modification history.

// ignore_for_file: public_member_api_docs

import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';

mixin TransformTrackingRepaintBoundaryMixin on RenderProxyBox {
  @override
  GeometryTransformTrackingLayer? get layer =>
      super.layer as GeometryTransformTrackingLayer?;

  @override
  bool get isRepaintBoundary => true;

  @override
  OffsetLayer updateCompositedLayer({
    covariant GeometryTransformTrackingLayer? oldLayer,
  }) {
    final layer = oldLayer ??= GeometryTransformTrackingLayer();

    // ignore: cascade_invocations
    layer
      ..renderObject = this
      ..onTransformChanged = () {
        if (attached) {
          onTransformChanged();
        }
      };

    return layer;
  }

  @mustCallSuper
  @override
  void paint(PaintingContext context, ui.Offset offset) {
    layer!.offset = offset;
    super.paint(context, offset);
  }

  void onTransformChanged();
}

mixin TransformTrackingRenderObjectMixin on RenderProxyBox {
  @override
  GeometryTransformTrackingLayer? get layer =>
      super.layer as GeometryTransformTrackingLayer?;

  @override
  @nonVirtual
  bool get isRepaintBoundary => false;

  @override
  bool get alwaysNeedsCompositing => true;

  /// Whether [paint] should push a [GeometryTransformTrackingLayer] to watch
  /// ancestor transform changes during compositing.
  ///
  /// Defaults to [alwaysNeedsCompositing]. Render objects that only need
  /// compositing for another layer (e.g. [BackdropFilterLayer]) and evaluate
  /// their shader purely in local canvas coordinates may override this to
  /// `false` to avoid pushing an extra layer, splitting the picture, and
  /// running per-frame `getTransformTo` walks while scrolling.
  @protected
  bool get needsTransformTracking => alwaysNeedsCompositing;

  @mustCallSuper
  @override
  void paint(PaintingContext context, ui.Offset offset) {
    if (needsTransformTracking) {
      assert(
        alwaysNeedsCompositing,
        '$runtimeType returned needsTransformTracking == true while '
        'alwaysNeedsCompositing == false, which breaks ancestor '
        'non-composited clips when pushLayer splits the PaintingContext.',
      );
      setUpLayer(offset);
      context.pushLayer(layer!, (context, offset) {}, offset);
    } else {
      layer = null;
    }
    super.paint(context, offset);
  }

  /// Optional ancestor to track transforms relative to instead of screen space.
  ///
  /// When non-null, [GeometryTransformTrackingLayer] computes
  /// `getTransformTo(ancestor)` instead of `getTransformTo(null)`, avoiding
  /// full-tree walks and redundant post-frame callbacks when an entire glass
  /// subtree translates together (e.g. scrolling cards).
  RenderObject? get transformTrackingAncestor => null;

  GeometryTransformTrackingLayer setUpLayer(Offset offset) {
    // ignore: unnecessary_this
    return (this.layer ??= GeometryTransformTrackingLayer())
      ..renderObject = this
      ..ancestor = transformTrackingAncestor
      ..onTransformChanged = () {
        if (attached) {
          onTransformChanged();
        }
      };
  }

  void onTransformChanged();
}

class GeometryTransformTrackingLayer extends OffsetLayer {
  GeometryTransformTrackingLayer();

  RenderObject? renderObject;
  RenderObject? _ancestor;
  RenderObject? get ancestor => _ancestor;
  set ancestor(RenderObject? value) {
    if (identical(_ancestor, value)) return;
    _ancestor = value;
    _lastAncestor = null;
    _lastTransform = null;
  }

  VoidCallback? onTransformChanged;

  /// Brings the render object's last paint up to date with its current
  /// transform while this frame is composited, for a move that reused its
  /// layers without a repaint. Returning true suppresses
  /// [onTransformChanged]; returning false lets it run instead.
  ///
  /// It runs inside [addToScene], before the parent adds this layer's later
  /// siblings, so it may change only layers added after this one: those the
  /// render object paints after pushing this layer
  /// ([TransformTrackingRenderObjectMixin.paint]).
  bool Function()? updateAtComposite;
  Matrix4? _lastTransform;
  RenderObject? _lastAncestor;
  Matrix4? _currentTransform;

  /// The transform computed during the most recent [addToScene] pass, for
  /// [updateAtComposite] callbacks to reuse without repeating `getTransformTo`.
  Matrix4? get currentTransform => _currentTransform;

  @override
  bool get alwaysNeedsAddToScene => true;

  @override
  void addToScene(ui.SceneBuilder builder) {
    if (renderObject == null || !renderObject!.attached) return;
    final targetAncestor = ancestor;
    if (targetAncestor != null && !targetAncestor.attached) return;
    Matrix4? currentTransform;
    try {
      currentTransform = renderObject!.getTransformTo(targetAncestor);
    } catch (_) {
      return;
    }
    _currentTransform = currentTransform;
    if (!identical(targetAncestor, _lastAncestor)) {
      _lastAncestor = targetAncestor;
      _lastTransform = null;
    }
    final transformChanged =
        !MatrixUtils.matrixEquals(currentTransform, _lastTransform);
    if (updateAtComposite case final update?) {
      // Always give a composited glass layer a chance to reconcile its
      // screen-space uniforms during addToScene — even when its own transform
      // has not changed — because an ancestor LiquidGlassRenderObject (shallower
      // depth, so painted AFTER this repaint boundary in flushPaint) may have
      // opened, closed, or resized its backdrop pass in the same frame.
      //
      // A repaint is requested only for a real move that could not be
      // followed. A layer that simply has nothing to update (capture path,
      // matte not built yet) returns false on every composite; notifying for
      // that would repaint it, and so recomposite it, on every frame forever.
      // The update callback requests its own one-shot repaint for a pass
      // change it cannot follow.
      final reconciled = update();
      if (!reconciled && transformChanged && _lastTransform != null) {
        _notifyTransformChanged();
      }
    } else if (transformChanged) {
      // Don't trigger onTransformChanged on the very first frame (when _lastTransform is null).
      // The render object just painted itself, so it is already up to date. Triggering it
      // here would needlessly dirty the render tree and force a second frame to render.
      if (_lastTransform != null) {
        _notifyTransformChanged();
      }
    }
    _lastTransform = currentTransform;
  }

  /// Runs [onTransformChanged] at a point where dirtying the render tree
  /// actually schedules a frame.
  ///
  /// [addToScene] is called while the current frame is being composited
  /// (`SchedulerPhase.persistentCallbacks`), and every [onTransformChanged]
  /// implementation ends in `markNeedsPaint`. From inside a frame that sets
  /// `_needsPaint` up to the nearest repaint boundary but
  /// `ensureVisualUpdate` schedules nothing; the next change in that subtree
  /// (a scroll step, say) then returns early from `markNeedsPaint` because
  /// the flag is already set, and no frame is requested until something
  /// unrelated asks for one. On a page whose scrolled content holds glass,
  /// a slow finger drag froze that way and jumped on release (flings were
  /// fine only because their ticker kept requesting frames; accessibility
  /// masks it too, since `markNeedsSemanticsUpdate` requests a frame of its
  /// own). A post-frame callback runs in `SchedulerPhase.postFrameCallbacks`,
  /// where `markNeedsPaint` does schedule the frame. Outside a frame (an
  /// `OffsetLayer.toImage` snapshot) the callback is safe to run directly.
  void _notifyTransformChanged() {
    final callback = onTransformChanged;
    if (callback == null) return;
    final binding = SchedulerBinding.instance;
    if (binding.schedulerPhase
        case SchedulerPhase.idle || SchedulerPhase.postFrameCallbacks) {
      callback();
    } else {
      binding.addPostFrameCallback((_) => onTransformChanged?.call());
    }
  }

  @override
  void dispose() {
    renderObject = null;
    _ancestor = null;
    _lastAncestor = null;
    _lastTransform = null;
    _currentTransform = null;
    onTransformChanged = null;
    updateAtComposite = null;
    super.dispose();
  }
}
