import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/rendering.dart';

import '../../src/renderer/liquid_glass_renderer.dart';
import '../../theme/glass_theme_helpers.dart';
import '../../types/glass_quality.dart';
import '../../types/glass_surface_style.dart';
import '../shared/adaptive_glass.dart';
import '../shared/glass_isolation_scope.dart';
import '../shared/glass_solid_surface.dart';
import '../shared/inherited_liquid_glass.dart';
import 'glass_container.dart';
import 'glass_divider.dart';
import 'glass_grouped_section.dart';
import 'glass_list_tile.dart';

/// A lazy sliver counterpart to [GlassGroupedSection] for use directly inside
/// a [CustomScrollView].
///
/// [SliverGlassGroupedSection] preserves the iOS inset-grouped card appearance
/// of [GlassGroupedSection] — margins, styled header/footer, rounded card
/// surface, first/last-row corner scopes ([InheritedGlassSectionRow]),
/// clipping, and automatic [GlassDivider] separators — while building only the
/// visible rows lazily.
///
/// ## Constructors
///
/// * [SliverGlassGroupedSection.builder] — variable-height lazy rows backed by
///   [SliverList.separated].
/// * [SliverGlassGroupedSection.fixedExtent] — uniform-height lazy rows backed
///   by [SliverFixedExtentList] for O(1) scroll-offset calculation.
///
/// ## Usage
///
/// ```dart
/// CustomScrollView(
///   slivers: [
///     SliverGlassGroupedSection.builder(
///       header: const Text('EMPLOYEES'),
///       footer: const Text('1,000 employees'),
///       surfaceStyle: GlassSurfaceStyle.solid,
///       dividerIndent: 56,
///       itemCount: users.length,
///       itemBuilder: (context, index) => GlassListTile(
///         leading: const Icon(CupertinoIcons.person),
///         title: Text(users[index].name),
///         trailing: GlassListTile.chevron,
///       ),
///     ),
///   ],
/// )
/// ```
///
/// ## Surface style & memory safety
///
/// * [GlassSurfaceStyle.solid] is the zero-overhead lazy path: it composes
///   [SliverMainAxisGroup], [DecoratedSliver], and [SliverList.separated] (or
///   [SliverFixedExtentList]) with viewport-clamped shape clipping and no
///   shader or backdrop pass.
/// * [GlassSurfaceStyle.glass] (default in 1.x for parity with
///   [GlassGroupedSection]) keeps lazy row building and renders an
///   [AdaptiveGlass] backdrop whose size is strictly bounded to the visible
///   viewport plus a small edge bleed, so tall or infinite lists never blow up
///   shader or GPU texture memory.
class SliverGlassGroupedSection extends StatelessWidget {
  /// Creates a lazy variable-height grouped section sliver backed by
  /// [SliverList.separated].
  const SliverGlassGroupedSection.builder({
    super.key,
    required this.itemBuilder,
    this.itemCount,
    this.separatorBuilder,
    this.findItemIndexCallback,
    this.addAutomaticKeepAlives = true,
    this.addRepaintBoundaries = true,
    this.addSemanticIndexes = true,
    this.header,
    this.footer,
    this.margin,
    this.shape,
    this.settings,
    this.useOwnLayer = false,
    this.quality,
    this.dividerIndent,
    this.surfaceStyle = GlassSurfaceStyle.glass,
    this.color,
    this.clipBehavior,
  })  : assert(
          itemCount == null || itemCount >= 0,
          'itemCount must be non-negative',
        ),
        itemExtent = null;

  /// Creates a lazy fixed-extent grouped section sliver backed by
  /// [SliverFixedExtentList].
  ///
  /// Every row occupies exactly [itemExtent] logical pixels along the main
  /// axis. Separators (from [separatorBuilder] or the default [GlassDivider])
  /// are positioned non-interactively behind the trailing edge of each
  /// non-final row's slot so the fixed extent invariant is preserved, swipe
  /// drawers and press highlights paint cleanly over separators, and row
  /// interactions (such as [GlassListTile] swipe actions and context-menu lift
  /// previews) exclude the separator. Pass [itemCount] whenever the list length
  /// is finite so the final row receives rounded trailing corners and omits the
  /// trailing separator.
  const SliverGlassGroupedSection.fixedExtent({
    super.key,
    required double this.itemExtent,
    required this.itemBuilder,
    this.itemCount,
    this.separatorBuilder,
    this.findItemIndexCallback,
    this.addAutomaticKeepAlives = true,
    this.addRepaintBoundaries = true,
    this.addSemanticIndexes = true,
    this.header,
    this.footer,
    this.margin,
    this.shape,
    this.settings,
    this.useOwnLayer = false,
    this.quality,
    this.dividerIndent,
    this.surfaceStyle = GlassSurfaceStyle.glass,
    this.color,
    this.clipBehavior,
  })  : assert(itemExtent > 0, 'itemExtent must be positive'),
        assert(
          itemCount == null || itemCount >= 0,
          'itemCount must be non-negative',
        );

  /// Called lazily to build each row at `index` in `0 .. itemCount - 1`.
  ///
  /// Typically returns a [GlassListTile]. Returning `null` terminates the list
  /// when [itemCount] is `null`.
  final NullableIndexedWidgetBuilder itemBuilder;

  /// Total number of items in the section, or `null` for an unbounded list.
  ///
  /// Whenever the list length is finite, prefer supplying [itemCount] so the
  /// final row receives rounded trailing [InheritedGlassSectionRow] corners and
  /// [SliverGlassGroupedSection.fixedExtent] omits the trailing separator.
  final int? itemCount;

  /// Optional fixed main-axis extent per row for
  /// [SliverGlassGroupedSection.fixedExtent]. Null for `.builder`.
  final double? itemExtent;

  /// Optional builder for separators between adjacent items (`index` in
  /// `0 .. itemCount - 2`).
  ///
  /// When null, defaults to a [GlassDivider] using [dividerIndent] (defaulting
  /// to `16.0`) and an `endIndent` of `16.0` for [GlassSurfaceStyle.solid] or
  /// `0.0` for [GlassSurfaceStyle.glass].
  final IndexedWidgetBuilder? separatorBuilder;

  /// Optional callback to locate an item's new index by [Key] when items
  /// reorder, matching [SliverList.separated]'s `findItemIndexCallback`.
  final ChildIndexGetter? findItemIndexCallback;

  /// Whether to wrap each row in an [AutomaticKeepAlive]. Defaults to `true`.
  final bool addAutomaticKeepAlives;

  /// Whether to wrap each row in a [RepaintBoundary]. Defaults to `true`.
  final bool addRepaintBoundaries;

  /// Whether to wrap each row in an [IndexedSemantics]. Defaults to `true`.
  final bool addSemanticIndexes;

  /// Optional header displayed above the section card.
  ///
  /// Styled with muted secondary label typography matching
  /// [GlassGroupedSection.header].
  final Widget? header;

  /// Optional footer displayed below the section card.
  ///
  /// Styled with muted secondary label typography matching
  /// [GlassGroupedSection.footer].
  final Widget? footer;

  /// Empty space surrounding the section.
  ///
  /// Defaults to `EdgeInsets.symmetric(horizontal: 16, vertical: 6)` matching
  /// [GlassGroupedSection.margin].
  final EdgeInsetsGeometry? margin;

  /// Shape of the section card.
  ///
  /// Defaults to a 26px [LiquidRoundedSuperellipse] for
  /// [GlassSurfaceStyle.solid] and a 12px [LiquidRoundedSuperellipse] for
  /// [GlassSurfaceStyle.glass], matching [GlassContainer.card] and
  /// [GlassGroupedSection].
  final LiquidShape? shape;

  /// Glass effect settings.
  ///
  /// If null, inherits from the parent layer or theme. Ignored when
  /// [surfaceStyle] is [GlassSurfaceStyle.solid].
  final LiquidGlassSettings? settings;

  /// Whether the glass backdrop creates its own glass layer.
  ///
  /// Defaults to `false` (grouped mode) so short sections batch cleanly into an
  /// enclosing [LiquidGlassLayer]. Sections taller than the viewport (or
  /// unbounded lists with `itemCount == null`) automatically promote to their
  /// own layer so viewport overhang clipping never bleeds outside section
  /// bounds; set `useOwnLayer: true` explicitly to skip the initial layout
  /// promotion on known-tall glass sections inside a [LiquidGlassLayer].
  /// Ignored when [surfaceStyle] is [GlassSurfaceStyle.solid].
  final bool useOwnLayer;

  /// Rendering quality for the glass backdrop.
  ///
  /// Ignored when [surfaceStyle] is [GlassSurfaceStyle.solid].
  final GlassQuality? quality;

  /// Start inset of the default [GlassDivider] when [separatorBuilder] is null.
  ///
  /// Defaults to `16.0`. Pass `56.0` when rows have a standard leading icon
  /// (32pt slot + 12pt gap + 12pt inset), or `72.0` for a 44pt avatar row.
  final double? dividerIndent;

  /// How the section card surface is painted.
  ///
  /// Defaults to [GlassSurfaceStyle.glass] in 1.x for consistency with
  /// [GlassGroupedSection]. Use [GlassSurfaceStyle.solid] for the zero-overhead
  /// native iOS inset-grouped list card.
  final GlassSurfaceStyle surfaceStyle;

  /// Explicit fill color override when [surfaceStyle] is
  /// [GlassSurfaceStyle.solid].
  ///
  /// Supports [CupertinoDynamicColor], resolved via
  /// [resolveGlassSolidSurfaceColor]. Ignored when [surfaceStyle] is
  /// [GlassSurfaceStyle.glass].
  final Color? color;

  /// How the section card clips its rows to the card corners.
  ///
  /// Defaults to [Clip.antiAlias] when [surfaceStyle] is
  /// [GlassSurfaceStyle.solid] and [Clip.none] when [surfaceStyle] is
  /// [GlassSurfaceStyle.glass], matching [GlassGroupedSection].
  final Clip? clipBehavior;

  static const LiquidShape _kSolidCardShape =
      LiquidRoundedSuperellipse(borderRadius: 26);
  static const LiquidShape _kGlassCardShape =
      LiquidRoundedSuperellipse(borderRadius: 12);

  Widget _buildHeader(BuildContext context) {
    return Padding(
      padding:
          const EdgeInsetsDirectional.only(start: 16.0, end: 16.0, bottom: 6.0),
      child: DefaultTextStyle(
        style: TextStyle(
          color: CupertinoColors.secondaryLabel.resolveFrom(context),
          fontSize: 13,
          fontWeight: FontWeight.w400,
          letterSpacing: 0.2,
        ),
        child: header!,
      ),
    );
  }

  Widget _buildFooter(BuildContext context) {
    return Padding(
      padding:
          const EdgeInsetsDirectional.only(start: 16.0, end: 16.0, top: 6.0),
      child: DefaultTextStyle(
        style: TextStyle(
          color: CupertinoColors.secondaryLabel.resolveFrom(context),
          fontSize: 13,
          fontWeight: FontWeight.w400,
        ),
        child: footer!,
      ),
    );
  }

  ({Radius top, Radius bottom, double maxRadius}) _resolveCorners(
    LiquidShape effectiveShape,
  ) {
    final BorderRadius? resolved = effectiveShape.toBorderRadius();
    if (resolved != null) {
      final top = resolved.topLeft;
      final bottom = resolved.bottomLeft;
      return (
        top: top,
        bottom: bottom,
        maxRadius: math.max(top.x, bottom.x),
      );
    }
    final fallback = surfaceStyle == GlassSurfaceStyle.solid ? 26.0 : 12.0;
    final radius = Radius.circular(fallback);
    return (top: radius, bottom: radius, maxRadius: fallback);
  }

  Widget _defaultSeparator(
    BuildContext context,
    int index, {
    required Axis axis,
  }) {
    final double indent = dividerIndent ?? 16.0;
    final double endIndent =
        surfaceStyle == GlassSurfaceStyle.solid ? 16.0 : 0.0;
    return axis == Axis.horizontal
        ? GlassDivider.vertical(indent: indent, endIndent: endIndent)
        : GlassDivider(indent: indent, endIndent: endIndent);
  }

  BorderRadius _rowCorners({
    required bool isFirst,
    required bool isLast,
    required Radius topCorner,
    required Radius bottomCorner,
    required AxisDirection scrollDirection,
  }) {
    final Radius startRadius = isFirst ? topCorner : Radius.zero;
    final Radius endRadius = isLast ? bottomCorner : Radius.zero;
    return switch (scrollDirection) {
      AxisDirection.down =>
        BorderRadius.vertical(top: startRadius, bottom: endRadius),
      AxisDirection.up =>
        BorderRadius.vertical(top: endRadius, bottom: startRadius),
      AxisDirection.right =>
        BorderRadius.horizontal(left: startRadius, right: endRadius),
      AxisDirection.left =>
        BorderRadius.horizontal(left: endRadius, right: startRadius),
    };
  }

  Widget? _wrapRow(
    BuildContext context,
    int index, {
    required Radius topCorner,
    required Radius bottomCorner,
    required AxisDirection scrollDirection,
    bool attachLocalKey = true,
  }) {
    final child = itemBuilder(context, index);
    if (child == null) return null;
    if (child is GlassDivider) return child;
    final bool isFirst = index == 0;
    final bool isLast = itemCount != null && index == itemCount! - 1;
    final Key? childKey = child.key;
    return InheritedGlassSectionRow(
      key: attachLocalKey && childKey is LocalKey ? childKey : null,
      corners: _rowCorners(
        isFirst: isFirst,
        isLast: isLast,
        topCorner: topCorner,
        bottomCorner: bottomCorner,
        scrollDirection: scrollDirection,
      ),
      child: child,
    );
  }

  Widget _buildListSliver(
    BuildContext context, {
    required Radius topCorner,
    required Radius bottomCorner,
    required AxisDirection scrollDirection,
  }) {
    final Axis axis = axisDirectionToAxis(scrollDirection);
    final IndexedWidgetBuilder effectiveSeparatorBuilder = separatorBuilder ??
        (BuildContext ctx, int idx) => _defaultSeparator(ctx, idx, axis: axis);

    if (itemExtent != null) {
      return SliverFixedExtentList.builder(
        itemExtent: itemExtent!,
        itemCount: itemCount,
        findChildIndexCallback: findItemIndexCallback,
        addAutomaticKeepAlives: addAutomaticKeepAlives,
        addRepaintBoundaries: addRepaintBoundaries,
        addSemanticIndexes: addSemanticIndexes,
        itemBuilder: (context, index) {
          final bool isLast = itemCount != null && index == itemCount! - 1;
          final row = _wrapRow(
            context,
            index,
            topCorner: topCorner,
            bottomCorner: bottomCorner,
            scrollDirection: scrollDirection,
            attachLocalKey: isLast,
          );
          if (row == null) return null;
          if (isLast || row is GlassDivider) return row;

          // Position the separator non-interactively behind the row at its
          // trailing main-axis edge so it never intercepts taps, never paints
          // over open GlassSwipeActions drawers or press highlights, and works
          // across vertical, reversed, and horizontal scroll views.
          final Widget separator = IgnorePointer(
            child: effectiveSeparatorBuilder(context, index),
          );
          final Widget positionedSeparator = switch (scrollDirection) {
            AxisDirection.down => Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: separator,
              ),
            AxisDirection.up => Positioned(
                left: 0,
                right: 0,
                top: 0,
                child: separator,
              ),
            AxisDirection.right => Positioned(
                top: 0,
                bottom: 0,
                right: 0,
                child: separator,
              ),
            AxisDirection.left => Positioned(
                top: 0,
                bottom: 0,
                left: 0,
                child: separator,
              ),
          };
          final Key? innerKey =
              row is InheritedGlassSectionRow ? row.child.key : row.key;
          return Stack(
            key: innerKey is LocalKey ? innerKey : null,
            fit: StackFit.expand,
            children: [
              positionedSeparator,
              row,
            ],
          );
        },
      );
    }

    return SliverList.separated(
      itemCount: itemCount,
      findItemIndexCallback: findItemIndexCallback,
      addAutomaticKeepAlives: addAutomaticKeepAlives,
      addRepaintBoundaries: addRepaintBoundaries,
      addSemanticIndexes: addSemanticIndexes,
      itemBuilder: (context, index) => _wrapRow(
        context,
        index,
        topCorner: topCorner,
        bottomCorner: bottomCorner,
        scrollDirection: scrollDirection,
      ),
      separatorBuilder: effectiveSeparatorBuilder,
    );
  }

  @override
  Widget build(BuildContext context) {
    assert(() {
      if (color != null && surfaceStyle != GlassSurfaceStyle.solid) {
        debugPrint(
          'SliverGlassGroupedSection: `color` has no effect when '
          '`surfaceStyle` is GlassSurfaceStyle.glass (use `settings` '
          'with `LiquidGlassSettings(glassColor: ...)` to tint a glass '
          'section, or set `surfaceStyle: GlassSurfaceStyle.solid`).',
        );
      }
      if ((settings != null || quality != null) &&
          surfaceStyle == GlassSurfaceStyle.solid) {
        debugPrint(
          'SliverGlassGroupedSection: `settings` / `quality` have no effect '
          'when `surfaceStyle` is GlassSurfaceStyle.solid (a solid card is a '
          'flat opaque fill and does not use the glass shader).',
        );
      }
      return true;
    }());

    final bool hasItems = itemCount == null || itemCount! > 0;
    if (!hasItems && header == null && footer == null) {
      return const SliverMainAxisGroup(slivers: []);
    }

    final effectiveMargin =
        margin ?? const EdgeInsets.symmetric(horizontal: 16, vertical: 6);
    final effectiveShape = shape ??
        (surfaceStyle == GlassSurfaceStyle.solid
            ? _kSolidCardShape
            : _kGlassCardShape);
    final effectiveClipBehavior = clipBehavior ??
        (surfaceStyle == GlassSurfaceStyle.solid ? Clip.antiAlias : Clip.none);
    final corners = _resolveCorners(effectiveShape);
    final edgePad = math.max(corners.maxRadius * 2.0, 64.0);
    final textDirection = Directionality.maybeOf(context);
    final AxisDirection scrollDirection =
        Scrollable.maybeOf(context)?.axisDirection ?? AxisDirection.down;

    Widget? cardSliver;
    if (hasItems) {
      final effectiveQuality = GlassThemeHelpers.resolveQuality(
        context,
        widgetQuality: quality,
      );
      final effectiveSettings = GlassThemeHelpers.resolveSettings(
        context,
        explicit: settings,
      );

      Widget listSliver = _buildListSliver(
        context,
        topCorner: corners.top,
        bottomCorner: corners.bottom,
        scrollDirection: scrollDirection,
      );

      if (effectiveClipBehavior != Clip.none) {
        listSliver = _SliverShapeClip(
          shape: effectiveShape,
          clipBehavior: effectiveClipBehavior,
          edgePad: edgePad,
          textDirection: textDirection,
          child: listSliver,
        );
      }

      final resolvedSolidColor = surfaceStyle == GlassSurfaceStyle.solid
          ? resolveGlassSolidSurfaceColor(context, override: color)
          : null;

      final inheritedSliver = InheritedGlassSurfaceStyle(
        surfaceStyle: surfaceStyle,
        solidColor: resolvedSolidColor != null && resolvedSolidColor.a > 0
            ? resolvedSolidColor
            : null,
        child: InheritedLiquidGlass(
          settings: effectiveSettings,
          quality: effectiveQuality,
          avoidsRefraction: surfaceStyle != GlassSurfaceStyle.solid,
          hasExplicitSettings: settings != null ||
              InheritedLiquidGlass.hasExplicitSettingsOf(context),
          hasExplicitQuality: quality != null ||
              InheritedLiquidGlass.hasExplicitQualityOf(context),
          child: listSliver,
        ),
      );

      if (surfaceStyle == GlassSurfaceStyle.solid) {
        cardSliver = DecoratedSliver(
          decoration: ShapeDecoration(
            color: resolvedSolidColor,
            shape: effectiveShape,
          ),
          sliver: inheritedSliver,
        );
      } else {
        cardSliver = _SliverGlassBackdropHost(
          edgeBleed: edgePad,
          shape: effectiveShape,
          settings: effectiveSettings,
          quality: effectiveQuality,
          useOwnLayer: useOwnLayer,
          unbounded: itemCount == null,
          sliver: inheritedSliver,
        );
      }
    }

    final Widget group = SliverMainAxisGroup(
      slivers: [
        if (header != null) SliverToBoxAdapter(child: _buildHeader(context)),
        if (cardSliver != null) cardSliver,
        if (footer != null) SliverToBoxAdapter(child: _buildFooter(context)),
      ],
    );

    if (effectiveMargin == EdgeInsets.zero) {
      return group;
    }
    return SliverPadding(
      padding: effectiveMargin,
      sliver: group,
    );
  }
}

/// Computes the full-extent and visible-extent rectangles of a [RenderSliver]
/// in its local paint coordinate space (where `(0, 0)` corresponds to the
/// `offset` argument passed to [RenderSliver.paint]).
///
/// Mirrors Flutter's `RenderSliver.getMaxPaintRect()` directly so this widget
/// compiles on the Flutter `3.41.0` floor (where `getMaxPaintRect` did not yet
/// exist) while handling all four [AxisDirection]s and both [GrowthDirection]s
/// (`reverse: true`, `center` slivers, and horizontal scroll views).
({Rect fullRect, Rect visibleRect}) _sliverPaintRects(
  SliverConstraints constraints,
  SliverGeometry geometry,
) {
  if (geometry == SliverGeometry.zero || geometry.paintExtent <= 0.0) {
    return (fullRect: Rect.zero, visibleRect: Rect.zero);
  }
  final double paintExtent = geometry.paintExtent;
  final double maxLeading = math.max(
    0.0,
    geometry.scrollExtent - geometry.maxScrollObstructionExtent,
  );
  final double leadingOffset = constraints.scrollOffset.clamp(0.0, maxLeading);

  double maxPaintExtent = geometry.maxPaintExtent;
  if (maxPaintExtent.isInfinite) {
    maxPaintExtent = constraints.scrollOffset +
        geometry.cacheExtent +
        constraints.cacheOrigin;
  }
  // Guard against transient SliverList estimateMaxScrollOffset underestimates
  // so `visibleRect` is always contained within `fullRect`.
  maxPaintExtent = math.max(
    maxPaintExtent,
    leadingOffset + geometry.paintOrigin + paintExtent,
  );
  final double crossAxisExtent =
      geometry.crossAxisExtent ?? constraints.crossAxisExtent;

  final Rect forwardFull;
  final Rect forwardVisible;
  if (constraints.axis == Axis.vertical) {
    forwardFull = Rect.fromLTWH(
      0.0,
      -leadingOffset,
      crossAxisExtent,
      maxPaintExtent,
    );
    forwardVisible = Rect.fromLTWH(
      0.0,
      geometry.paintOrigin,
      crossAxisExtent,
      paintExtent,
    );
  } else {
    forwardFull = Rect.fromLTWH(
      -leadingOffset,
      0.0,
      maxPaintExtent,
      crossAxisExtent,
    );
    forwardVisible = Rect.fromLTWH(
      geometry.paintOrigin,
      0.0,
      paintExtent,
      crossAxisExtent,
    );
  }

  return switch (applyGrowthDirectionToAxisDirection(
    constraints.axisDirection,
    constraints.growthDirection,
  )) {
    AxisDirection.down || AxisDirection.right => (
        fullRect: forwardFull,
        visibleRect: forwardVisible,
      ),
    AxisDirection.up => (
        fullRect: Rect.fromLTRB(
          forwardFull.left,
          paintExtent - forwardFull.bottom,
          forwardFull.right,
          paintExtent - forwardFull.top,
        ),
        visibleRect: Rect.fromLTRB(
          forwardVisible.left,
          paintExtent - forwardVisible.bottom,
          forwardVisible.right,
          paintExtent - forwardVisible.top,
        ),
      ),
    AxisDirection.left => (
        fullRect: Rect.fromLTRB(
          paintExtent - forwardFull.right,
          forwardFull.top,
          paintExtent - forwardFull.left,
          forwardFull.bottom,
        ),
        visibleRect: Rect.fromLTRB(
          paintExtent - forwardVisible.right,
          forwardVisible.top,
          paintExtent - forwardVisible.left,
          forwardVisible.bottom,
        ),
      ),
  };
}

/// Clips a sliver's painted output to [shape] using viewport-clamped path
/// bounds so tall or infinite lists never generate huge off-screen path
/// coordinates.
class _SliverShapeClip extends SingleChildRenderObjectWidget {
  const _SliverShapeClip({
    required this.shape,
    required this.clipBehavior,
    required this.edgePad,
    required this.textDirection,
    required Widget child,
  }) : super(child: child);

  final LiquidShape shape;
  final Clip clipBehavior;
  final double edgePad;
  final TextDirection? textDirection;

  @override
  _RenderSliverShapeClip createRenderObject(BuildContext context) {
    return _RenderSliverShapeClip(
      shape: shape,
      clipBehavior: clipBehavior,
      edgePad: edgePad,
      textDirection: textDirection,
    );
  }

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderSliverShapeClip renderObject,
  ) {
    renderObject
      ..shape = shape
      ..clipBehavior = clipBehavior
      ..edgePad = edgePad
      ..textDirection = textDirection;
  }
}

class _RenderSliverShapeClip extends RenderProxySliver {
  _RenderSliverShapeClip({
    required LiquidShape shape,
    required Clip clipBehavior,
    required double edgePad,
    required TextDirection? textDirection,
  })  : _shape = shape,
        _clipBehavior = clipBehavior,
        _edgePad = edgePad,
        _textDirection = textDirection;

  LiquidShape _shape;
  set shape(LiquidShape value) {
    if (_shape == value) return;
    _shape = value;
    markNeedsPaint();
  }

  Clip _clipBehavior;
  set clipBehavior(Clip value) {
    if (_clipBehavior == value) return;
    _clipBehavior = value;
    markNeedsPaint();
  }

  double _edgePad;
  set edgePad(double value) {
    if (_edgePad == value) return;
    _edgePad = value;
    markNeedsPaint();
  }

  TextDirection? _textDirection;
  set textDirection(TextDirection? value) {
    if (_textDirection == value) return;
    _textDirection = value;
    markNeedsPaint();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (child == null ||
        !child!.geometry!.visible ||
        child!.geometry!.paintExtent <= 0.0) {
      layer = null;
      return;
    }
    if (_clipBehavior == Clip.none) {
      layer = null;
      context.paintChild(child!, offset);
      return;
    }

    final SliverGeometry geo = child!.geometry!;
    final (:Rect fullRect, :Rect visibleRect) =
        _sliverPaintRects(constraints, geo);
    final Rect boundedShapeRect;

    if (constraints.axis == Axis.vertical) {
      final double top = math.max(fullRect.top, visibleRect.top - _edgePad);
      final double bottom =
          math.min(fullRect.bottom, visibleRect.bottom + _edgePad);
      boundedShapeRect = Rect.fromLTRB(
        fullRect.left,
        top,
        fullRect.right,
        math.max(top, bottom),
      );
    } else {
      final double left = math.max(fullRect.left, visibleRect.left - _edgePad);
      final double right =
          math.min(fullRect.right, visibleRect.right + _edgePad);
      boundedShapeRect = Rect.fromLTRB(
        left,
        fullRect.top,
        math.max(left, right),
        fullRect.bottom,
      );
    }

    final Path path = _shape.getOuterPath(
      boundedShapeRect,
      textDirection: _textDirection,
    );
    layer = context.pushClipPath(
      needsCompositing,
      offset,
      visibleRect,
      path,
      super.paint,
      clipBehavior: _clipBehavior,
      oldLayer: layer as ClipPathLayer?,
    );
  }
}

enum _GlassSliverSlot { background, sliver }

/// Manages automatic own-layer promotion for tall glass sections inside an
/// ancestor [LiquidGlassLayer].
///
/// Short sections (`fullExtent <= viewportExtent + 2 * edgeBleed`) never
/// overhang their visible sliver bounds, so they stay grouped in the enclosing
/// [LiquidGlassLayer] when `useOwnLayer: false`. Tall sections need a
/// [ClipRectLayer] to trim their off-screen overhang, which cannot clip an
/// ancestor [RenderLiquidGlassLayer]; this host promotes tall sections to
/// `useOwnLayer: true` (while clamping the single transition frame tightly to
/// visible bounds so overhang never bleeds).
class _SliverGlassBackdropHost extends StatefulWidget {
  const _SliverGlassBackdropHost({
    required this.edgeBleed,
    required this.shape,
    required this.settings,
    required this.quality,
    required this.useOwnLayer,
    required this.unbounded,
    required this.sliver,
  });

  final double edgeBleed;
  final LiquidShape shape;
  final LiquidGlassSettings settings;
  final GlassQuality quality;
  final bool useOwnLayer;
  final bool unbounded;
  final Widget sliver;

  @override
  State<_SliverGlassBackdropHost> createState() =>
      _SliverGlassBackdropHostState();
}

class _SliverGlassBackdropHostState extends State<_SliverGlassBackdropHost> {
  bool _promotedToOwnLayer = false;

  void _handleRequireOwnLayer() {
    if (_promotedToOwnLayer) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_promotedToOwnLayer) {
        setState(() => _promotedToOwnLayer = true);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final bool hasAncestorLayer =
        InheritedGeometryRenderLink.of(context) != null;
    final bool effectiveUseOwnLayer = widget.useOwnLayer ||
        widget.unbounded ||
        _promotedToOwnLayer ||
        !hasAncestorLayer ||
        GlassIsolationScope.isIsolated(context);

    return _SliverGlassBackdrop(
      edgeBleed: widget.edgeBleed,
      isOwnLayer: effectiveUseOwnLayer,
      onRequireOwnLayer: _handleRequireOwnLayer,
      background: ExcludeSemantics(
        child: IgnorePointer(
          child: AdaptiveGlass(
            shape: widget.shape,
            settings: widget.settings,
            quality: widget.quality,
            useOwnLayer: effectiveUseOwnLayer,
            clipBehavior: Clip.none,
            allowElevation: false,
            child: const SizedBox.expand(),
          ),
        ),
      ),
      sliver: widget.sliver,
    );
  }
}

/// Hosts a viewport-bounded [RenderBox] glass surface ([background]) behind a
/// lazy [RenderSliver] list ([sliver]).
///
/// For sections shorter than `viewportMainAxisExtent + 2 * edgeBleed`, the
/// backdrop is laid out at the section's exact `scrollExtent` (matching
/// [GlassGroupedSection] with zero geometry-matte rebuilds while scrolling).
/// For taller or unbounded lists, the backdrop is held at a constant
/// `viewportMainAxisExtent + 2 * edgeBleed` extent and translated via
/// `_bgOffset`, clipping only overhanging main-axis edges so GPU/shader memory
/// stays O(viewport), geometry mattes never rebuild during scroll, and
/// exterior cross-axis drop shadows remain intact.
class _SliverGlassBackdrop extends SlottedMultiChildRenderObjectWidget<
    _GlassSliverSlot, RenderObject> {
  const _SliverGlassBackdrop({
    required this.edgeBleed,
    required this.isOwnLayer,
    required this.onRequireOwnLayer,
    required this.background,
    required this.sliver,
  });

  final double edgeBleed;
  final bool isOwnLayer;
  final VoidCallback onRequireOwnLayer;
  final Widget background;
  final Widget sliver;

  @override
  Iterable<_GlassSliverSlot> get slots => _GlassSliverSlot.values;

  @override
  Widget? childForSlot(_GlassSliverSlot slot) => switch (slot) {
        _GlassSliverSlot.background => background,
        _GlassSliverSlot.sliver => sliver,
      };

  @override
  _RenderSliverGlassBackdrop createRenderObject(BuildContext context) {
    return _RenderSliverGlassBackdrop(
      edgeBleed: edgeBleed,
      isOwnLayer: isOwnLayer,
      onRequireOwnLayer: onRequireOwnLayer,
    );
  }

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderSliverGlassBackdrop renderObject,
  ) {
    renderObject
      ..edgeBleed = edgeBleed
      ..isOwnLayer = isOwnLayer
      ..onRequireOwnLayer = onRequireOwnLayer;
  }
}

class _RenderSliverGlassBackdrop extends RenderSliver
    with SlottedContainerRenderObjectMixin<_GlassSliverSlot, RenderObject> {
  _RenderSliverGlassBackdrop({
    required double edgeBleed,
    required bool isOwnLayer,
    required VoidCallback onRequireOwnLayer,
  })  : _edgeBleed = edgeBleed,
        _isOwnLayer = isOwnLayer,
        _onRequireOwnLayer = onRequireOwnLayer;

  static const double _kShadowCrossPad = 64.0;
  static const double _kOverhangEpsilon = 1e-3;

  double _edgeBleed;
  set edgeBleed(double value) {
    if (_edgeBleed == value) return;
    _edgeBleed = value;
    markNeedsLayout();
  }

  bool _isOwnLayer;
  set isOwnLayer(bool value) {
    if (_isOwnLayer == value) return;
    _isOwnLayer = value;
    if (!value) _hasNotifiedOwnLayer = false;
    markNeedsLayout();
  }

  VoidCallback _onRequireOwnLayer;
  set onRequireOwnLayer(VoidCallback value) {
    _onRequireOwnLayer = value;
  }

  bool _hasNotifiedOwnLayer = false;

  RenderBox? get _background =>
      childForSlot(_GlassSliverSlot.background) as RenderBox?;

  RenderSliver? get _sliver =>
      childForSlot(_GlassSliverSlot.sliver) as RenderSliver?;

  Offset _bgOffset = Offset.zero;
  Rect? _bgOverhangClip;

  @override
  void setupParentData(RenderObject child) {
    if (child is RenderBox) {
      if (child.parentData is! BoxParentData) {
        child.parentData = BoxParentData();
      }
    } else if (child is RenderSliver) {
      if (child.parentData is! SliverPhysicalParentData) {
        child.parentData = SliverPhysicalParentData();
      }
    }
  }

  @override
  void performLayout() {
    final sliver = _sliver;
    final background = _background;
    if (sliver == null) {
      geometry = SliverGeometry.zero;
      background?.layout(BoxConstraints.tight(Size.zero));
      _bgOffset = Offset.zero;
      _bgOverhangClip = null;
      return;
    }

    sliver.layout(constraints, parentUsesSize: true);
    final SliverGeometry geo = sliver.geometry!;
    geometry = geo;

    if (background == null) return;

    if (!geo.visible ||
        geo.paintExtent <= 0.0 ||
        constraints.crossAxisExtent <= 0.0) {
      background.layout(BoxConstraints.tight(Size.zero));
      (background.parentData! as BoxParentData).offset = Offset.zero;
      _bgOffset = Offset.zero;
      _bgOverhangClip = null;
      return;
    }

    final (:Rect fullRect, :Rect visibleRect) =
        _sliverPaintRects(constraints, geo);
    final double viewportExtent = constraints.viewportMainAxisExtent.isFinite
        ? constraints.viewportMainAxisExtent
        : geo.paintExtent;
    final double maxBackdropExtent =
        math.max(viewportExtent, geo.paintExtent) + 2.0 * _edgeBleed;

    final Rect bgRect;
    if (constraints.axis == Axis.vertical) {
      final double fullStart = fullRect.top;
      final double fullEnd = fullRect.bottom;
      final double visStart = visibleRect.top;
      final double visEnd = visibleRect.bottom;
      if (fullRect.height <= maxBackdropExtent) {
        bgRect = fullRect;
        _bgOverhangClip = null;
      } else if (!_isOwnLayer) {
        // Grouped inside an ancestor LiquidGlassLayer: a descendant
        // ClipRectLayer cannot clip the ancestor pass, so clamp tightly to
        // visibleRect on this frame (zero bleed) and promote to own-layer.
        bgRect = visibleRect;
        _bgOverhangClip = null;
        if (!_hasNotifiedOwnLayer) {
          _hasNotifiedOwnLayer = true;
          _onRequireOwnLayer();
        }
      } else {
        // Hold height strictly constant at `maxBackdropExtent` and only
        // translate `_bgOffset` during scroll so the Impeller SDF matte
        // texture never rebuilds frame-by-frame.
        final double maxStart =
            math.max(fullStart, fullEnd - maxBackdropExtent);
        final double bgStart = (visStart - _edgeBleed).clamp(
          fullStart,
          maxStart,
        );
        final double bgEnd = bgStart + maxBackdropExtent;
        bgRect = Rect.fromLTRB(fullRect.left, bgStart, fullRect.right, bgEnd);

        final bool overhangStart = bgStart < visStart - _kOverhangEpsilon;
        final bool overhangEnd = bgEnd > visEnd + _kOverhangEpsilon;
        if (overhangStart || overhangEnd) {
          _bgOverhangClip = Rect.fromLTRB(
            fullRect.left - _kShadowCrossPad,
            overhangStart ? visStart : visStart - _kShadowCrossPad,
            fullRect.right + _kShadowCrossPad,
            overhangEnd ? visEnd : visEnd + _kShadowCrossPad,
          );
        } else {
          _bgOverhangClip = null;
        }
      }
    } else {
      final double fullStart = fullRect.left;
      final double fullEnd = fullRect.right;
      final double visStart = visibleRect.left;
      final double visEnd = visibleRect.right;
      if (fullRect.width <= maxBackdropExtent) {
        bgRect = fullRect;
        _bgOverhangClip = null;
      } else if (!_isOwnLayer) {
        bgRect = visibleRect;
        _bgOverhangClip = null;
        if (!_hasNotifiedOwnLayer) {
          _hasNotifiedOwnLayer = true;
          _onRequireOwnLayer();
        }
      } else {
        final double maxStart =
            math.max(fullStart, fullEnd - maxBackdropExtent);
        final double bgStart = (visStart - _edgeBleed).clamp(
          fullStart,
          maxStart,
        );
        final double bgEnd = bgStart + maxBackdropExtent;
        bgRect = Rect.fromLTRB(bgStart, fullRect.top, bgEnd, fullRect.bottom);

        final bool overhangStart = bgStart < visStart - _kOverhangEpsilon;
        final bool overhangEnd = bgEnd > visEnd + _kOverhangEpsilon;
        if (overhangStart || overhangEnd) {
          _bgOverhangClip = Rect.fromLTRB(
            overhangStart ? visStart : visStart - _kShadowCrossPad,
            fullRect.top - _kShadowCrossPad,
            overhangEnd ? visEnd : visEnd + _kShadowCrossPad,
            fullRect.bottom + _kShadowCrossPad,
          );
        } else {
          _bgOverhangClip = null;
        }
      }
    }

    background.layout(BoxConstraints.tight(bgRect.size), parentUsesSize: true);
    _bgOffset = bgRect.topLeft;
    (background.parentData! as BoxParentData).offset = _bgOffset;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final sliver = _sliver;
    final geo = geometry;
    if (sliver == null ||
        geo == null ||
        !geo.visible ||
        geo.paintExtent <= 0.0) {
      layer = null;
      return;
    }

    final background = _background;
    if (background != null && !background.size.isEmpty) {
      final overhangClip = _bgOverhangClip;
      if (overhangClip != null) {
        layer = context.pushClipRect(
          needsCompositing,
          offset,
          overhangClip,
          (PaintingContext ctx, Offset off) {
            ctx.paintChild(background, off + _bgOffset);
          },
          oldLayer: layer as ClipRectLayer?,
        );
      } else {
        layer = null;
        context.paintChild(background, offset + _bgOffset);
      }
    } else {
      layer = null;
    }

    context.paintChild(sliver, offset);
  }

  @override
  bool hitTestChildren(
    SliverHitTestResult result, {
    required double mainAxisPosition,
    required double crossAxisPosition,
  }) {
    final sliver = _sliver;
    return sliver != null &&
        sliver.geometry!.hitTestExtent > 0 &&
        sliver.hitTest(
          result,
          mainAxisPosition: mainAxisPosition,
          crossAxisPosition: crossAxisPosition,
        );
  }

  @override
  double childMainAxisPosition(RenderObject child) {
    if (identical(child, _sliver)) return 0.0;
    return constraints.axis == Axis.vertical ? _bgOffset.dy : _bgOffset.dx;
  }

  @override
  void applyPaintTransform(RenderObject child, Matrix4 transform) {
    if (identical(child, _background)) {
      transform.translateByDouble(_bgOffset.dx, _bgOffset.dy, 0.0, 1.0);
    } else if (identical(child, _sliver)) {
      (_sliver!.parentData! as SliverPhysicalParentData)
          .applyPaintTransform(transform);
    }
  }

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    final sliver = _sliver;
    if (sliver != null) visitor(sliver);
  }

  @override
  Rect get semanticBounds => _sliver?.semanticBounds ?? super.semanticBounds;
}
