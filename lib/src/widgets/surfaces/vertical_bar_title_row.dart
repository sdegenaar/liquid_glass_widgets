import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../../../widgets/surfaces/glass_large_title.dart';
import '../../../widgets/surfaces/glass_vertical_bar.dart';
import 'large_title_handover.dart';

/// Makes part of the navigation bar in iPhone Duo's vertical bar strip follow
/// a [GlassLargeTitle].
///
/// Natively a large title in the strip layout sits in the title row at the top
/// of the content, and the row is part of the navigation bar the content
/// scrolls under: as the content scrolls, the bar's height shrinks from
/// [contentTop] to [GlassVerticalBarMetrics.edgeMargin], taking the row — the
/// title and the items that stay horizontal beside it — with it. No inline
/// title replaces it. While the title's search is open the navigation bar
/// hides altogether, the strip's items included.
///
/// [child] follows both where [collapses], and only the search where it does
/// not — the strip's own column stays put as the content scrolls.
class VerticalBarTitleRow extends StatefulWidget {
  /// Makes [child] follow [controller], or returns it unchanged where there is
  /// no large title.
  const VerticalBarTitleRow({
    super.key,
    required this.controller,
    this.collapses = true,
    required this.child,
  });

  /// Distance from the top of the screen to the content below a large title:
  /// the title row, and 10pt beneath it.
  static const double contentTop = GlassVerticalBarMetrics.edgeMargin +
      GlassVerticalBarMetrics.rowHeight +
      10.0;

  /// How far the content scrolls before the title row is gone.
  static const double collapseExtent =
      contentTop - GlassVerticalBarMetrics.edgeMargin;

  /// Size of a large title in the row.
  ///
  /// Natively the row keeps the title's large weight but sets it at 28pt,
  /// where a navigation bar's large title is 34pt, so it fits the row's
  /// [GlassVerticalBarMetrics.rowHeight].
  static const double largeTitleFontSize = 28.0;

  /// Whether the screen has UIKit's regular horizontal size class, which
  /// changes how search lays out in the strip layout.
  ///
  /// Flutter does not surface size classes. On iPhone Duo the inner display,
  /// 951pt across in landscape, is regular, and the outer display, 678pt at
  /// most, is compact; this splits the two.
  static bool regularWidth(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= 800;

  /// Returns the effective collapse progress (`[0.0, 1.0]`) for strip chrome
  /// paired with [controller].
  ///
  /// When [GlassLargeTitleController.showInlineTitleWhenDetached] is enabled
  /// and no [GlassLargeTitle] is currently attached, returns `0.0` so the
  /// strip's title row remains visible over loading or empty states.
  static double effectiveCollapseProgress(
    GlassLargeTitleController controller,
  ) {
    if (controller.showInlineTitleWhenDetached &&
        !hasLargeTitleAttached(controller)) {
      return 0.0;
    }
    return controller.isSearchPresented ? 1.0 : controller.collapseProgress;
  }

  /// The large title to follow, or null for none.
  final GlassLargeTitleController? controller;

  /// Whether [child] scrolls away with the title row.
  final bool collapses;

  /// The part of the bar that follows the title.
  final Widget child;

  @override
  State<VerticalBarTitleRow> createState() => _VerticalBarTitleRowState();
}

class _VerticalBarTitleRowState extends State<VerticalBarTitleRow> {
  bool _postFramePending = false;

  @override
  void initState() {
    super.initState();
    _subscribe(widget.controller);
  }

  @override
  void didUpdateWidget(VerticalBarTitleRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      _unsubscribe(oldWidget.controller);
      _subscribe(widget.controller);
    }
  }

  @override
  void dispose() {
    _unsubscribe(widget.controller);
    super.dispose();
  }

  void _subscribe(GlassLargeTitleController? controller) {
    if (controller == null) return;
    controller.addListener(_onChanged);
    addLargeTitleAttachmentListener(controller, _onAttachmentChanged);
  }

  void _unsubscribe(GlassLargeTitleController? controller) {
    if (controller == null) return;
    controller.removeListener(_onChanged);
    removeLargeTitleAttachmentListener(controller, _onAttachmentChanged);
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  void _onAttachmentChanged() {
    if (!mounted) return;
    final phase = SchedulerBinding.instance.schedulerPhase;
    if (phase == SchedulerPhase.persistentCallbacks ||
        phase == SchedulerPhase.midFrameMicrotasks) {
      if (_postFramePending) return;
      _postFramePending = true;
      SchedulerBinding.instance.addPostFrameCallback((_) {
        _postFramePending = false;
        if (mounted) setState(() {});
      });
    } else {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    if (controller == null) return widget.child;
    final detachedOverride = controller.showInlineTitleWhenDetached &&
        !hasLargeTitleAttached(controller);
    final hidden = !detachedOverride && controller.isSearchPresented;
    return AnimatedOpacity(
      opacity: hidden ? 0.0 : 1.0,
      duration: const Duration(milliseconds: 200),
      child: _VerticalBarTitleRowGate(
        controller: controller,
        collapses: widget.collapses,
        collapseProgress: controller.collapseProgress,
        searchHidden: hidden,
        child: widget.child,
      ),
    );
  }
}

/// Synchronously gates [VerticalBarTitleRow]'s collapse translation, fade
/// opacity, semantics exclusion, and pointer hit-testing against live
/// attachment changes so detaching [GlassLargeTitle] under
/// [GlassLargeTitleController.showInlineTitleWhenDetached] restores the row on
/// Frame 1 with zero blank-title flash.
class _VerticalBarTitleRowGate extends SingleChildRenderObjectWidget {
  const _VerticalBarTitleRowGate({
    required this.controller,
    required this.collapses,
    required this.collapseProgress,
    required this.searchHidden,
    super.child,
  });

  final GlassLargeTitleController controller;
  final bool collapses;
  final double collapseProgress;
  final bool searchHidden;

  @override
  _RenderVerticalBarTitleRowGate createRenderObject(BuildContext context) =>
      _RenderVerticalBarTitleRowGate(
        controller: controller,
        collapses: collapses,
        collapseProgress: collapseProgress,
        searchHidden: searchHidden,
      );

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderVerticalBarTitleRowGate renderObject,
  ) {
    renderObject
      ..controller = controller
      ..collapses = collapses
      ..collapseProgress = collapseProgress
      ..searchHidden = searchHidden;
  }
}

class _RenderVerticalBarTitleRowGate extends RenderProxyBox {
  _RenderVerticalBarTitleRowGate({
    required GlassLargeTitleController controller,
    required bool collapses,
    required double collapseProgress,
    required bool searchHidden,
  })  : _controller = controller,
        _collapses = collapses,
        _collapseProgress = collapseProgress,
        _searchHidden = searchHidden {
    _lastNeedsCompositing = _needsOpacityLayer;
  }

  final LayerHandle<OpacityLayer> _opacityLayer = LayerHandle<OpacityLayer>();

  GlassLargeTitleController _controller;
  bool _collapses;
  double _collapseProgress;
  bool _searchHidden;
  late bool _lastNeedsCompositing;

  set controller(GlassLargeTitleController value) {
    if (identical(_controller, value)) return;
    if (attached) {
      removeLargeTitleAttachmentListener(_controller, _onAttachmentChanged);
    }
    _controller = value;
    if (attached) {
      addLargeTitleAttachmentListener(_controller, _onAttachmentChanged);
    }
    _syncVisuals();
  }

  set collapses(bool value) {
    if (_collapses == value) return;
    _collapses = value;
    _syncVisuals();
  }

  set collapseProgress(double value) {
    if (_collapseProgress == value) return;
    _collapseProgress = value;
    _syncVisuals();
  }

  set searchHidden(bool value) {
    if (_searchHidden == value) return;
    _searchHidden = value;
    _syncVisuals();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    addLargeTitleAttachmentListener(_controller, _onAttachmentChanged);
    _lastNeedsCompositing = _needsOpacityLayer;
  }

  @override
  void detach() {
    removeLargeTitleAttachmentListener(_controller, _onAttachmentChanged);
    super.detach();
  }

  @override
  void dispose() {
    _opacityLayer.layer = null;
    super.dispose();
  }

  void _onAttachmentChanged() {
    _syncVisuals();
  }

  void _syncVisuals() {
    final nextNeeds = _needsOpacityLayer;
    if (nextNeeds != _lastNeedsCompositing) {
      _lastNeedsCompositing = nextNeeds;
      markNeedsCompositingBitsUpdate();
    }
    markNeedsPaint();
    markNeedsSemanticsUpdate();
  }

  bool get _detachedOverride =>
      _controller.showInlineTitleWhenDetached &&
      !hasLargeTitleAttached(_controller);

  double get _effectiveProgress =>
      (!_collapses || _detachedOverride) ? 0.0 : _controller.collapseProgress;

  bool get _effectiveHidden =>
      !_detachedOverride && _controller.isSearchPresented;

  double get _effectiveOpacity =>
      Curves.easeIn.transform((1.0 - _effectiveProgress).clamp(0.0, 1.0));

  int get _alpha => (_effectiveOpacity * 255.0).round().clamp(0, 255);

  double get _effectiveOffsetY =>
      -_effectiveProgress * VerticalBarTitleRow.collapseExtent;

  // Keep hit-testing blocked while the outer AnimatedOpacity is still at 0.0
  // on the frame a search-hidden large title detaches (until the post-frame
  // rebuild transitions searchHidden -> false).
  bool get _ignoringPointers =>
      _searchHidden || _effectiveHidden || _alpha <= 0;

  bool get _needsOpacityLayer {
    final alpha = _alpha;
    return alpha > 0 && alpha < 255;
  }

  @override
  bool get alwaysNeedsCompositing => _needsOpacityLayer;

  @override
  bool paintsChild(RenderObject child) => _alpha > 0;

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    if (_alpha <= 0) return;
    super.visitChildrenForSemantics(visitor);
  }

  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    config.isBlockingUserActions = _ignoringPointers;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final child = this.child;
    if (child == null) return;
    final alpha = _alpha;
    if (alpha <= 0) {
      _opacityLayer.layer = null;
      return;
    }
    final paintOffset = offset + Offset(0.0, _effectiveOffsetY);
    if (alpha >= 255) {
      _opacityLayer.layer = null;
      context.paintChild(child, paintOffset);
    } else {
      _opacityLayer.layer = context.pushOpacity(
        paintOffset,
        alpha,
        (ctx, off) => ctx.paintChild(child, off),
        oldLayer: _opacityLayer.layer,
      );
    }
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (_ignoringPointers) return false;
    return hitTestChildren(result, position: position);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final dy = _effectiveOffsetY;
    if (dy == 0.0) return super.hitTestChildren(result, position: position);
    return result.addWithPaintOffset(
      offset: Offset(0.0, dy),
      position: position,
      hitTest: (BoxHitTestResult result, Offset transformed) {
        return super.hitTestChildren(result, position: transformed);
      },
    );
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final dy = _effectiveOffsetY;
    if (dy != 0.0) {
      transform.translateByDouble(0.0, dy, 0.0, 1.0);
    }
    super.applyPaintTransform(child, transform);
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(DoubleProperty('effectiveOpacity', _effectiveOpacity));
    properties.add(DoubleProperty('effectiveOffsetY', _effectiveOffsetY));
    properties.add(DoubleProperty('effectiveProgress', _effectiveProgress));
    properties.add(FlagProperty(
      'needsOpacityLayer',
      value: _needsOpacityLayer,
      ifTrue: 'composited',
      ifFalse: 'direct',
    ));
    properties.add(FlagProperty(
      'ignoringPointers',
      value: _ignoringPointers,
      ifTrue: 'ignoring',
      ifFalse: 'interactive',
    ));
  }
}
