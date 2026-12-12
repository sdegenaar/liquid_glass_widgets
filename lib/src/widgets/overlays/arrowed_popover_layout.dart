import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../../widgets/overlays/glass_popover.dart'
    show GlassPopoverArrowEdge;
import '../../engine/liquid_shape.dart';

/// Immutable placement geometry for an arrowed `GlassPopover`.
@immutable
class ArrowedPopoverLayout {
  /// Creates an [ArrowedPopoverLayout].
  const ArrowedPopoverLayout({
    required this.arrowDirection,
    required this.outerRect,
    required this.bodyRect,
    required this.arrowCenter,
    required this.arrowTipAlignment,
    required this.contentPadding,
  });

  /// Physical edge of the popover carrying the directional arrow.
  final AxisDirection arrowDirection;

  /// Outer bounding rectangle (body + arrow protrusion) in global coordinates.
  final Rect outerRect;

  /// Content body rectangle (excluding arrow protrusion) in global coordinates.
  final Rect bodyRect;

  /// Offset of the arrow centre along [arrowDirection]'s edge, measured in
  /// logical pixels from [outerRect]'s top-left corner (`x` for `up`/`down`,
  /// `y` for `left`/`right`).
  final double arrowCenter;

  /// Alignment of the arrow tip inside [outerRect] (`[-1, 1] × [-1, 1]`),
  /// used as the scale origin during iOS 27 open/dismiss springs.
  final Alignment arrowTipAlignment;

  /// Padding that insets child content out of the arrow protrusion region.
  final EdgeInsets contentPadding;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ArrowedPopoverLayout &&
          other.arrowDirection == arrowDirection &&
          other.outerRect == outerRect &&
          other.bodyRect == bodyRect &&
          other.arrowCenter == arrowCenter &&
          other.arrowTipAlignment == arrowTipAlignment &&
          other.contentPadding == contentPadding);

  @override
  int get hashCode => Object.hash(
        arrowDirection,
        outerRect,
        bodyRect,
        arrowCenter,
        arrowTipAlignment,
        contentPadding,
      );
}

/// Resolves a [GlassPopoverArrowEdge] to a physical [AxisDirection] given
/// [textDirection].
AxisDirection resolvePopoverArrowDirection(
  GlassPopoverArrowEdge edge,
  TextDirection textDirection,
) {
  return switch (edge) {
    GlassPopoverArrowEdge.top => AxisDirection.up,
    GlassPopoverArrowEdge.bottom => AxisDirection.down,
    GlassPopoverArrowEdge.leading => textDirection == TextDirection.rtl
        ? AxisDirection.right
        : AxisDirection.left,
    GlassPopoverArrowEdge.trailing => textDirection == TextDirection.rtl
        ? AxisDirection.left
        : AxisDirection.right,
  };
}

/// Computes the resting geometry of an arrowed `GlassPopover` relative to
/// [anchorRect] within [screenSize] and [safeAreaInsets].
///
/// Placement order:
/// - When [preferredEdge] is `null`, candidates are evaluated strictly in
///   `above → below → right → left` order (arrow on `down → up → left → right`
///   edge of the popover).
/// - When [preferredEdge] is non-null and [autoAdjustToScreen] is `true`,
///   [preferredEdge] is honored whenever it fits inside the safe bounds; if
///   constrained (for example near a screen edge, after rotation, or when the
///   keyboard opens), candidates fall back in `preferred → opposite →
///   cross-axis` order so the popover never covers its trigger or collapses.
/// - When [preferredEdge] is non-null and [autoAdjustToScreen] is `false`,
///   [preferredEdge] is strictly locked with no flipping or screen clamping.
///
/// If no candidate side fits completely inside the safe bounds while
/// [autoAdjustToScreen] is `true`, the side with the greatest primary-axis
/// surplus is chosen (breaking ties in candidate order) and the popover clamps
/// into the safe area.
ArrowedPopoverLayout computeArrowedPopoverLayout({
  required Rect anchorRect,
  required Size bodySize,
  required Size screenSize,
  required EdgeInsets safeAreaInsets,
  required TextDirection textDirection,
  GlassPopoverArrowEdge? preferredEdge,
  bool autoAdjustToScreen = true,
  double cornerRadius = 32.0,
  double arrowHeight = LiquidArrowedRoundedSuperellipse.defaultArrowHeight,
  double arrowTipGap = 0.0,
  double arrowHalfBaseWithFillet = 16.0,
}) {
  final hasFiniteWidth = screenSize.width.isFinite;
  final hasFiniteHeight = screenSize.height.isFinite;
  final safeLeft = safeAreaInsets.left;
  final safeTop = safeAreaInsets.top;
  final safeRight = hasFiniteWidth
      ? math.max(safeLeft, screenSize.width - safeAreaInsets.right)
      : double.infinity;
  final safeBottom = hasFiniteHeight
      ? math.max(safeTop, screenSize.height - safeAreaInsets.bottom)
      : double.infinity;
  final safeWidth = hasFiniteWidth ? safeRight - safeLeft : double.infinity;
  final safeHeight = hasFiniteHeight ? safeBottom - safeTop : double.infinity;

  double surplusFor(AxisDirection candidate) => switch (candidate) {
        AxisDirection.down => (hasFiniteHeight
                ? anchorRect.top - arrowTipGap - safeTop
                : double.infinity) -
            (bodySize.height + arrowHeight),
        AxisDirection.up => (hasFiniteHeight
                ? safeBottom - (anchorRect.bottom + arrowTipGap)
                : double.infinity) -
            (bodySize.height + arrowHeight),
        AxisDirection.left => (hasFiniteWidth
                ? safeRight - (anchorRect.right + arrowTipGap)
                : double.infinity) -
            (bodySize.width + arrowHeight),
        AxisDirection.right => (hasFiniteWidth
                ? anchorRect.left - arrowTipGap - safeLeft
                : double.infinity) -
            (bodySize.width + arrowHeight),
      };

  final AxisDirection direction;
  if (preferredEdge != null && !autoAdjustToScreen) {
    direction = resolvePopoverArrowDirection(preferredEdge, textDirection);
  } else {
    // Default auto-placement priority: above -> below -> right -> left.
    const defaultOrder = <AxisDirection>[
      AxisDirection.down,
      AxisDirection.up,
      AxisDirection.left,
      AxisDirection.right,
    ];
    final List<AxisDirection> order;
    if (preferredEdge != null) {
      final preferred =
          resolvePopoverArrowDirection(preferredEdge, textDirection);
      final opposite = flipAxisDirection(preferred);
      order = <AxisDirection>[
        preferred,
        opposite,
        for (final candidate in defaultOrder)
          if (candidate != preferred && candidate != opposite) candidate,
      ];
    } else {
      order = defaultOrder;
    }

    AxisDirection? fitting;
    var best = order.first;
    var bestSurplus = surplusFor(best);
    if (bestSurplus >= 0.0) {
      fitting = best;
    } else {
      for (var i = 1; i < order.length; i++) {
        final candidate = order[i];
        final surplus = surplusFor(candidate);
        if (surplus >= 0.0) {
          fitting = candidate;
          break;
        }
        if (surplus > bestSurplus) {
          best = candidate;
          bestSurplus = surplus;
        }
      }
    }
    direction = fitting ?? best;
  }

  final isVertical =
      direction == AxisDirection.up || direction == AxisDirection.down;
  final bodyW = autoAdjustToScreen && safeWidth.isFinite
      ? math.min(
          bodySize.width,
          math.max(0.0, safeWidth - (isVertical ? 0.0 : arrowHeight)),
        )
      : bodySize.width;
  final bodyH = autoAdjustToScreen && safeHeight.isFinite
      ? math.min(
          bodySize.height,
          math.max(0.0, safeHeight - (isVertical ? arrowHeight : 0.0)),
        )
      : bodySize.height;

  final outerW = isVertical ? bodyW : bodyW + arrowHeight;
  final outerH = isVertical ? bodyH + arrowHeight : bodyH;

  double outerLeft;
  double outerTop;
  switch (direction) {
    case AxisDirection.down:
      outerLeft = anchorRect.center.dx - outerW * 0.5;
      outerTop = anchorRect.top - arrowTipGap - outerH;
    case AxisDirection.up:
      outerLeft = anchorRect.center.dx - outerW * 0.5;
      outerTop = anchorRect.bottom + arrowTipGap;
    case AxisDirection.left:
      outerLeft = anchorRect.right + arrowTipGap;
      outerTop = anchorRect.center.dy - outerH * 0.5;
    case AxisDirection.right:
      outerLeft = anchorRect.left - arrowTipGap - outerW;
      outerTop = anchorRect.center.dy - outerH * 0.5;
  }

  if (autoAdjustToScreen) {
    if (safeRight.isFinite) {
      outerLeft =
          outerLeft.clamp(safeLeft, math.max(safeLeft, safeRight - outerW));
    }
    if (safeBottom.isFinite) {
      outerTop =
          outerTop.clamp(safeTop, math.max(safeTop, safeBottom - outerH));
    }
  }

  final outerRect = Rect.fromLTWH(outerLeft, outerTop, outerW, outerH);
  final EdgeInsets contentPadding = switch (direction) {
    AxisDirection.up => EdgeInsets.only(top: arrowHeight),
    AxisDirection.down => EdgeInsets.only(bottom: arrowHeight),
    AxisDirection.left => EdgeInsets.only(left: arrowHeight),
    AxisDirection.right => EdgeInsets.only(right: arrowHeight),
  };
  final bodyRect = contentPadding.deflateRect(outerRect);

  final edgeLen = isVertical ? bodyRect.width : bodyRect.height;
  final rawCenter = isVertical
      ? anchorRect.center.dx - bodyRect.left
      : anchorRect.center.dy - bodyRect.top;
  final effectiveR =
      math.min(cornerRadius, math.min(bodyRect.width, bodyRect.height) * 0.5);
  final minInset =
      math.min(edgeLen * 0.5, effectiveR + arrowHalfBaseWithFillet);
  final arrowCenter =
      edgeLen > 0.0 ? rawCenter.clamp(minInset, edgeLen - minInset) : 0.0;

  final Alignment arrowTipAlignment = switch (direction) {
    AxisDirection.up => Alignment(
        outerW > 0.0 ? (arrowCenter / outerW) * 2.0 - 1.0 : 0.0,
        -1.0,
      ),
    AxisDirection.down => Alignment(
        outerW > 0.0 ? (arrowCenter / outerW) * 2.0 - 1.0 : 0.0,
        1.0,
      ),
    AxisDirection.left => Alignment(
        -1.0,
        outerH > 0.0 ? (arrowCenter / outerH) * 2.0 - 1.0 : 0.0,
      ),
    AxisDirection.right => Alignment(
        1.0,
        outerH > 0.0 ? (arrowCenter / outerH) * 2.0 - 1.0 : 0.0,
      ),
  };

  return ArrowedPopoverLayout(
    arrowDirection: direction,
    outerRect: outerRect,
    bodyRect: bodyRect,
    arrowCenter: arrowCenter,
    arrowTipAlignment: arrowTipAlignment,
    contentPadding: contentPadding,
  );
}
