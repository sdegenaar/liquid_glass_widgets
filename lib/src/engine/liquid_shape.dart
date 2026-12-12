// Copyright 2024-2025 Tim Lehmann for whynotmake.it
//
// SPDX-License-Identifier: MIT
//
// Originally from liquid_glass_renderer (whynotmake.it).
// Maintained and evolved in-tree for liquid_glass_widgets.
// See lib/src/engine/ATTRIBUTION.md for provenance and modification history.

import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../constants/glass_defaults.dart';

/// Represents a shape that can be used by a `LiquidGlass` widget.
// ignore: deprecated_member_use
sealed class LiquidShape extends OutlinedBorder {
  const LiquidShape({super.side = BorderSide.none});

  @protected
  OutlinedBorder get _equivalentOutlinedBorder;

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) {
    return _equivalentOutlinedBorder.getInnerPath(
      rect,
      textDirection: textDirection,
    );
  }

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) {
    return _equivalentOutlinedBorder.getOuterPath(
      rect,
      textDirection: textDirection,
    );
  }

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    _equivalentOutlinedBorder.paint(canvas, rect, textDirection: textDirection);
  }

  /// The effective corner radius passed to the shader for this shape.
  ///
  /// For symmetric shapes this is the single corner radius value. For
  /// asymmetric shapes (e.g. [LiquidVerticalRoundedRectangle]) it is the
  /// dominant / largest corner radius; the shader receives the per-corner
  /// breakdown separately. For shapes that are inherently circular (e.g.
  /// [LiquidOval]) this returns [double.infinity], which callers clamp to
  /// `min(width, height) / 2`.
  ///
  /// This getter is the single source of truth consumed by all rendering paths
  /// and is obfuscation-safe — unlike `runtimeType.toString()` heuristics or
  /// `dynamic` property access, which break under `--obfuscate`.
  double get effectiveRadius;

  /// Returns the [BorderRadius] associated with this shape if it has rounded
  /// corners, or `null` if the shape is inherently non-rectangular (e.g. [LiquidOval]).
  ///
  /// Non-finite radii (such as [double.infinity]) are safely guarded via
  /// [GlassDefaults.safeRadius] so that Flutter's RRect scaling algorithm does
  /// not collapse the corners to zero.
  BorderRadius? toBorderRadius() => null;

  /// Returns whether this shape is a superellipse (squircle) rather than a
  /// standard rounded rectangle.
  bool get isSuperellipse => false;

  /// Returns the equivalent standard Flutter [OutlinedBorder] representing this shape.
  OutlinedBorder toOutlinedBorder() => _equivalentOutlinedBorder;
}

/// Represents a squircle shape that can be used by a `LiquidGlass` widget.
///
/// Works like a [RoundedSuperellipseBorder].
class LiquidRoundedSuperellipse extends LiquidShape {
  /// Creates a new [LiquidRoundedSuperellipse] with the given [borderRadius].
  const LiquidRoundedSuperellipse({
    required this.borderRadius,
    super.side = BorderSide.none,
  });

  /// The radius of the squircle.
  ///
  /// This is the radius of the corners of the squircle.
  final double borderRadius;

  @override
  double get effectiveRadius => borderRadius;

  @override
  BorderRadius toBorderRadius() => GlassDefaults.safeBorderRadius(borderRadius);

  @override
  bool get isSuperellipse => true;

  @override
  OutlinedBorder get _equivalentOutlinedBorder => RoundedSuperellipseBorder(
        borderRadius: toBorderRadius(),
        side: side,
      );

  @override
  LiquidRoundedSuperellipse copyWith({
    BorderSide? side,
    double? borderRadius,
  }) {
    return LiquidRoundedSuperellipse(
      side: side ?? this.side,
      borderRadius: borderRadius ?? this.borderRadius,
    );
  }

  @override
  ShapeBorder scale(double t) {
    return LiquidRoundedSuperellipse(
      borderRadius: borderRadius * t,
      side: side.scale(t),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other.runtimeType != runtimeType) return false;
    return other is LiquidRoundedSuperellipse &&
        other.side == side &&
        other.borderRadius == borderRadius;
  }

  @override
  int get hashCode => Object.hash(side, borderRadius);
}

/// Represents an ellipse shape that can be used by a `LiquidGlass` widget.
///
/// Works like an [OvalBorder].
class LiquidOval extends LiquidShape {
  /// Creates a new [LiquidOval] with the given [side].
  const LiquidOval({super.side = BorderSide.none});

  /// Returns [double.infinity] — callers clamp to `min(width, height) / 2`.
  @override
  double get effectiveRadius => double.infinity;

  @override
  OutlinedBorder get _equivalentOutlinedBorder => const OvalBorder();

  @override
  OutlinedBorder copyWith({BorderSide? side}) {
    return LiquidOval(
      side: side ?? this.side,
    );
  }

  @override
  ShapeBorder scale(double t) {
    return LiquidOval(
      side: side.scale(t),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other.runtimeType != runtimeType) return false;
    return other is LiquidOval && other.side == side;
  }

  @override
  int get hashCode => side.hashCode;
}

/// Represents a rounded rectangle shape that can be used by a `LiquidGlass`
/// widget.
///
/// Works like a [RoundedRectangleBorder].
class LiquidRoundedRectangle extends LiquidShape {
  /// Creates a new [LiquidRoundedRectangle] with the given [borderRadius].
  const LiquidRoundedRectangle({
    required this.borderRadius,
    super.side = BorderSide.none,
  });

  /// The radius of the rounded rectangle.
  ///
  /// This is the radius of the corners of the rounded rectangle.
  final double borderRadius;

  @override
  double get effectiveRadius => borderRadius;

  @override
  BorderRadius toBorderRadius() => GlassDefaults.safeBorderRadius(borderRadius);

  @override
  OutlinedBorder get _equivalentOutlinedBorder => RoundedRectangleBorder(
        borderRadius: toBorderRadius(),
        side: side,
      );

  @override
  LiquidRoundedRectangle copyWith({
    BorderSide? side,
    double? borderRadius,
  }) {
    return LiquidRoundedRectangle(
      side: side ?? this.side,
      borderRadius: borderRadius ?? this.borderRadius,
    );
  }

  @override
  ShapeBorder scale(double t) {
    return LiquidRoundedRectangle(
      borderRadius: borderRadius * t,
      side: side.scale(t),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other.runtimeType != runtimeType) return false;
    return other is LiquidRoundedRectangle &&
        other.side == side &&
        other.borderRadius == borderRadius;
  }

  @override
  int get hashCode => Object.hash(side, borderRadius);
}

/// Represents a rounded rectangle shape with different radii for top and bottom.
class LiquidVerticalRoundedRectangle extends LiquidShape {
  /// Creates a new [LiquidVerticalRoundedRectangle].
  const LiquidVerticalRoundedRectangle({
    required this.topRadius,
    required this.bottomRadius,
    super.side = BorderSide.none,
  });

  /// The radius of the top corners.
  final double topRadius;

  /// The radius of the bottom corners.
  final double bottomRadius;

  /// Returns the larger of [topRadius] and [bottomRadius].
  ///
  /// The shader receives individual per-corner radii separately via the
  /// asymmetric data path; this value is used only when a single representative
  /// radius is needed.
  @override
  double get effectiveRadius => math.max(topRadius, bottomRadius);

  @override
  BorderRadius toBorderRadius() =>
      GlassDefaults.safeVerticalBorderRadius(topRadius, bottomRadius);

  @override
  OutlinedBorder get _equivalentOutlinedBorder => RoundedRectangleBorder(
        borderRadius: toBorderRadius(),
        side: side,
      );

  @override
  LiquidVerticalRoundedRectangle copyWith({
    BorderSide? side,
    double? topRadius,
    double? bottomRadius,
  }) {
    return LiquidVerticalRoundedRectangle(
      side: side ?? this.side,
      topRadius: topRadius ?? this.topRadius,
      bottomRadius: bottomRadius ?? this.bottomRadius,
    );
  }

  @override
  ShapeBorder scale(double t) {
    return LiquidVerticalRoundedRectangle(
      topRadius: topRadius * t,
      bottomRadius: bottomRadius * t,
      side: side.scale(t),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other.runtimeType != runtimeType) return false;
    return other is LiquidVerticalRoundedRectangle &&
        other.side == side &&
        other.topRadius == topRadius &&
        other.bottomRadius == bottomRadius;
  }

  @override
  int get hashCode => Object.hash(side, topRadius, bottomRadius);
}

/// Represents a squircle shape with different radii for top and bottom.
///
/// Works like a [RoundedSuperellipseBorder] with vertical border radii.
class LiquidVerticalRoundedSuperellipse extends LiquidShape {
  /// Creates a new [LiquidVerticalRoundedSuperellipse].
  const LiquidVerticalRoundedSuperellipse({
    required this.topRadius,
    required this.bottomRadius,
    super.side = BorderSide.none,
  });

  /// The radius of the top corners.
  final double topRadius;

  /// The radius of the bottom corners.
  final double bottomRadius;

  /// Returns the larger of [topRadius] and [bottomRadius].
  ///
  /// The shader receives individual per-corner radii separately via the
  /// asymmetric data path; this value is used only when a single representative
  /// radius is needed.
  @override
  double get effectiveRadius => math.max(topRadius, bottomRadius);

  @override
  BorderRadius toBorderRadius() =>
      GlassDefaults.safeVerticalBorderRadius(topRadius, bottomRadius);

  @override
  bool get isSuperellipse => true;

  @override
  OutlinedBorder get _equivalentOutlinedBorder => RoundedSuperellipseBorder(
        borderRadius: toBorderRadius(),
        side: side,
      );

  @override
  LiquidVerticalRoundedSuperellipse copyWith({
    BorderSide? side,
    double? topRadius,
    double? bottomRadius,
  }) {
    return LiquidVerticalRoundedSuperellipse(
      side: side ?? this.side,
      topRadius: topRadius ?? this.topRadius,
      bottomRadius: bottomRadius ?? this.bottomRadius,
    );
  }

  @override
  ShapeBorder scale(double t) {
    return LiquidVerticalRoundedSuperellipse(
      topRadius: topRadius * t,
      bottomRadius: bottomRadius * t,
      side: side.scale(t),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other.runtimeType != runtimeType) return false;
    return other is LiquidVerticalRoundedSuperellipse &&
        other.side == side &&
        other.topRadius == topRadius &&
        other.bottomRadius == bottomRadius;
  }

  @override
  int get hashCode => Object.hash(side, topRadius, bottomRadius);
}

/// A rounded superellipse with an integral directional glass pointer arrow,
/// calibrated to iOS 27 `UIPopoverPresentationController` (`GlassPopoverView`).
///
/// The shape's outer [Rect] includes the [arrowHeight] protrusion along
/// [arrowDirection]; the popover body occupies [bodyRectFor]. On
/// `GlassQuality.premium` (Impeller), this shape automatically encodes both the
/// superellipse body and the rounded isosceles arrow primitive into the cached
/// SDF geometry matte with a smooth-union concave root fillet ([sdfBlendRadius]),
/// while [getOuterPath] produces the matching continuous single-contour vector
/// path for `standard`, `minimal`, `GlassGlow`, and shadow clipping.
class LiquidArrowedRoundedSuperellipse extends LiquidShape {
  /// Creates a new [LiquidArrowedRoundedSuperellipse].
  const LiquidArrowedRoundedSuperellipse({
    required this.borderRadius,
    required this.arrowDirection,
    required this.arrowCenter,
    this.arrowHeight = defaultArrowHeight,
    this.arrowSlope = defaultArrowSlope,
    this.arrowTipRadius = defaultArrowTipRadius,
    this.arrowFilletRadius = defaultArrowFilletRadius,
    this.sdfBlendRadius = defaultSdfBlendRadius,
    super.side = BorderSide.none,
  });

  /// Native iOS 27 popover arrow protrusion height (`13.0 pt`).
  static const double defaultArrowHeight = 13.0;

  /// Native iOS 27 popover arrow flank ratio `dx / dy` (`5.5 / 6.0`).
  static const double defaultArrowSlope = 5.5 / 6.0;

  /// Native iOS 27 popover arrow tip rounding radius (`2.713 pt`).
  static const double defaultArrowTipRadius = 2.713;

  /// Native iOS 27 popover arrow base concave fillet radius (`2.6 pt`).
  static const double defaultArrowFilletRadius = 2.6;

  /// Smooth-union `k` (`14.0 pt`) calibrated against live iOS 27.0 Retina
  /// captures (`0.091 pt` RMSE across base fillet, flanks, and rounded tip).
  static const double defaultSdfBlendRadius = 14.0;

  /// Corner radius of the superellipse body.
  final double borderRadius;

  /// Which edge of the shape carries the directional arrow.
  ///
  /// For example, [AxisDirection.down] places the arrow on the bottom edge
  /// pointing downward; [AxisDirection.up] places it on the top edge pointing
  /// upward.
  final AxisDirection arrowDirection;

  /// Position of the arrow centre along [arrowDirection]'s edge, measured in
  /// logical pixels from the shape's top-left origin (`x` for
  /// [AxisDirection.up] / [AxisDirection.down]; `y` for [AxisDirection.left] /
  /// [AxisDirection.right]).
  final double arrowCenter;

  /// Protrusion length of the arrow beyond the body edge, in logical pixels.
  final double arrowHeight;

  /// Flank horizontal-to-vertical ratio (`dx / dy`). Defaults to `5.5 / 6.0`.
  final double arrowSlope;

  /// Tip rounding radius in logical pixels. Defaults to `2.713`.
  final double arrowTipRadius;

  /// Concave root fillet radius in logical pixels where the arrow flanks meet
  /// the body wall. Defaults to `2.6`.
  final double arrowFilletRadius;

  /// Smooth-union blend radius (logical pixels) used by the Impeller SDF
  /// geometry pass to fuse the body and arrow with a continuous concave fillet.
  final double sdfBlendRadius;

  @override
  double get effectiveRadius => borderRadius;

  @override
  bool get isSuperellipse => true;

  /// Whether the arrow sits on the top or bottom horizontal edge.
  bool get isVerticalArrow =>
      arrowDirection == AxisDirection.up ||
      arrowDirection == AxisDirection.down;

  /// Returns the popover body rect obtained by insetting [outerRect] by
  /// [arrowHeight] along [arrowDirection].
  Rect bodyRectFor(Rect outerRect) {
    final h = arrowHeight.clamp(
      0.0,
      isVerticalArrow ? outerRect.height : outerRect.width,
    );
    return switch (arrowDirection) {
      AxisDirection.up => Rect.fromLTRB(
          outerRect.left,
          outerRect.top + h,
          outerRect.right,
          outerRect.bottom,
        ),
      AxisDirection.down => Rect.fromLTRB(
          outerRect.left,
          outerRect.top,
          outerRect.right,
          outerRect.bottom - h,
        ),
      AxisDirection.left => Rect.fromLTRB(
          outerRect.left + h,
          outerRect.top,
          outerRect.right,
          outerRect.bottom,
        ),
      AxisDirection.right => Rect.fromLTRB(
          outerRect.left,
          outerRect.top,
          outerRect.right - h,
          outerRect.bottom,
        ),
    };
  }

  /// Half-width where the concave root fillet becomes tangent to the body wall.
  double get arrowFilletHalfBase {
    final slope = math.max(0.05, arrowSlope);
    final theta = math.atan(slope);
    final sinT = math.sin(theta);
    final cosT = math.cos(theta);
    final rTip = arrowTipRadius.clamp(0.0, arrowHeight * 0.9);
    final yApex = arrowHeight + rTip * (1.0 / sinT - 1.0);
    return (arrowFilletRadius + (yApex - arrowFilletRadius) * sinT) / cosT;
  }

  /// Clamps [arrowCenter] inside the straight run of [arrowDirection]'s edge
  /// for [outerRect] so the arrow base fillet never collides with the corners.
  double clampedArrowCenterFor(Rect outerRect) {
    final body = bodyRectFor(outerRect);
    final edgeLength = isVerticalArrow ? body.width : body.height;
    if (edgeLength <= 0.0) return 0.0;
    final halfFillet = arrowFilletHalfBase;
    final maxInset = edgeLength * 0.5;
    final minInset = math.min(maxInset, halfFillet);
    return arrowCenter.clamp(minInset, edgeLength - minInset);
  }

  @override
  OutlinedBorder get _equivalentOutlinedBorder => RoundedSuperellipseBorder(
        borderRadius: GlassDefaults.safeBorderRadius(borderRadius),
        side: side,
      );

  /// Returns `this` so `ShapeBorderClipper` consumers (`LightweightLiquidGlass`,
  /// `_ShapeClip`, `GlassQuality.minimal`, `platformViewBackdrop`) preserve the
  /// integral arrow silhouette instead of clipping to a plain superellipse.
  @override
  OutlinedBorder toOutlinedBorder() => this;

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) {
    final w = side.width;
    if (w <= 0.0) {
      return getOuterPath(rect, textDirection: textDirection);
    }
    final deflated = rect.deflate(w);
    if (deflated.isEmpty) return Path();
    return copyWith(
      borderRadius: math.max(0.0, borderRadius - w),
      arrowCenter: arrowCenter - w,
    ).getOuterPath(deflated, textDirection: textDirection);
  }

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) {
    if (rect.isEmpty || arrowHeight <= 0.0) {
      return _equivalentOutlinedBorder.getOuterPath(
        rect,
        textDirection: textDirection,
      );
    }
    final body = bodyRectFor(rect);
    if (body.width <= 0.0 || body.height <= 0.0) {
      return _equivalentOutlinedBorder.getOuterPath(
        rect,
        textDirection: textDirection,
      );
    }

    final boxShort = math.min(body.width, body.height) * 0.5;
    final r = GlassDefaults.safeRadius(borderRadius).clamp(0.0, boxShort);
    final baseZone = math.min(r * 1.528, boxShort);
    final slope = math.max(0.05, arrowSlope);
    final theta = math.atan(slope);
    final sinT = math.sin(theta);
    final cosT = math.cos(theta);
    final rTip = arrowTipRadius.clamp(0.0, arrowHeight * 0.9);
    final rFillet = arrowFilletRadius.clamp(0.0, arrowHeight * 0.8);
    final yApex = arrowHeight + rTip * (1.0 / sinT - 1.0);
    final tipCy = arrowHeight - rTip;
    final filletCx = (rFillet + (yApex - rFillet) * sinT) / cosT;
    final filletCy = rFillet;

    final edgeLength = isVerticalArrow ? body.width : body.height;
    final c = clampedArrowCenterFor(rect);
    final effectiveFilletCx = math.min(filletCx, math.min(c, edgeLength - c));

    // Per-corner superellipse transition zone: cap corners flanking the arrow
    // edge if the arrow approaches a corner so the contour stays strictly
    // monotone and free of self-intersections (matching iOS 27 near-edge clamp).
    double zoneTL = baseZone;
    double zoneTR = baseZone;
    double zoneBR = baseZone;
    double zoneBL = baseZone;
    final nearRoom = math.max(0.0, c - effectiveFilletCx);
    final farRoom = math.max(0.0, edgeLength - c - effectiveFilletCx);
    switch (arrowDirection) {
      case AxisDirection.up:
        zoneTL = math.min(zoneTL, nearRoom);
        zoneTR = math.min(zoneTR, farRoom);
      case AxisDirection.down:
        zoneBL = math.min(zoneBL, nearRoom);
        zoneBR = math.min(zoneBR, farRoom);
      case AxisDirection.left:
        zoneTL = math.min(zoneTL, nearRoom);
        zoneBL = math.min(zoneBL, farRoom);
      case AxisDirection.right:
        zoneTR = math.min(zoneTR, nearRoom);
        zoneBR = math.min(zoneBR, farRoom);
    }

    double lameExponent(double zone) {
      if (zone <= 1e-4) return 2.0;
      final effectiveR = math.min(r, zone);
      final base = (1.0 - 0.29289322 * (effectiveR / zone)).clamp(0.5, 0.9999);
      return -1.0 / (math.log(base) / math.ln2);
    }

    final path = Path();
    var started = false;
    void addPoint(double x, double y) {
      if (!started) {
        path.moveTo(x, y);
        started = true;
      } else {
        path.lineTo(x, y);
      }
    }

    // Adds a clockwise Lamé superellipse corner arc from startAngle to endAngle
    // in corner-local coordinates (where center sits inset by `zone` from both
    // edges).
    void addCorner(
      double cx,
      double cy,
      double zone,
      double startAngle,
      double endAngle,
    ) {
      if (zone <= 1e-4) {
        addPoint(cx, cy);
        return;
      }
      final n = lameExponent(zone);
      final invN = 2.0 / n;
      const steps = 14;
      for (var i = 0; i <= steps; i++) {
        final a = startAngle + (endAngle - startAngle) * (i / steps);
        final ca = math.cos(a);
        final sa = math.sin(a);
        final dx = ca.sign * math.pow(ca.abs(), invN).toDouble() * zone;
        final dy = sa.sign * math.pow(sa.abs(), invN).toDouble() * zone;
        addPoint(cx + dx, cy + dy);
      }
    }

    // Maps local arrow coordinates (u along clockwise edge from arrow centre,
    // v outward from body wall) into outer rect coordinates.
    void addArrowPoint(double u, double v) {
      switch (arrowDirection) {
        case AxisDirection.up:
          addPoint(body.left + c + u, body.top - v);
        case AxisDirection.right:
          addPoint(body.right + v, body.top + c + u);
        case AxisDirection.down:
          addPoint(body.left + c - u, body.bottom + v);
        case AxisDirection.left:
          addPoint(body.left - v, body.top + c - u);
      }
    }

    void addArrowContour() {
      const filletSteps = 8;
      const tipSteps = 12;
      if (rFillet > 1e-4) {
        for (var i = 0; i <= filletSteps; i++) {
          final a =
              -math.pi * 0.5 + (-theta + math.pi * 0.5) * (i / filletSteps);
          final u = (-filletCx + rFillet * math.cos(a))
              .clamp(-effectiveFilletCx, effectiveFilletCx);
          final v = math.max(0.0, filletCy + rFillet * math.sin(a));
          addArrowPoint(u, v);
        }
      } else {
        addArrowPoint(-effectiveFilletCx, 0.0);
      }

      if (rTip > 1e-4) {
        for (var i = 0; i <= tipSteps; i++) {
          final a =
              (math.pi - theta) + (2.0 * theta - math.pi) * (i / tipSteps);
          addArrowPoint(rTip * math.cos(a), tipCy + rTip * math.sin(a));
        }
      } else {
        addArrowPoint(0.0, arrowHeight);
      }

      if (rFillet > 1e-4) {
        for (var i = 0; i <= filletSteps; i++) {
          final a = (math.pi + theta) +
              (1.5 * math.pi - (math.pi + theta)) * (i / filletSteps);
          final u = (filletCx + rFillet * math.cos(a))
              .clamp(-effectiveFilletCx, effectiveFilletCx);
          final v = math.max(0.0, filletCy + rFillet * math.sin(a));
          addArrowPoint(u, v);
        }
      } else {
        addArrowPoint(effectiveFilletCx, 0.0);
      }
    }

    // Trace clockwise: TL corner -> top edge -> TR corner -> right edge ->
    // BR corner -> bottom edge -> BL corner -> left edge -> close.
    addCorner(
      body.left + zoneTL,
      body.top + zoneTL,
      zoneTL,
      math.pi,
      1.5 * math.pi,
    );
    if (arrowDirection == AxisDirection.up) {
      addArrowContour();
    }
    addCorner(
      body.right - zoneTR,
      body.top + zoneTR,
      zoneTR,
      1.5 * math.pi,
      2.0 * math.pi,
    );
    if (arrowDirection == AxisDirection.right) {
      addArrowContour();
    }
    addCorner(
      body.right - zoneBR,
      body.bottom - zoneBR,
      zoneBR,
      0.0,
      0.5 * math.pi,
    );
    if (arrowDirection == AxisDirection.down) {
      addArrowContour();
    }
    addCorner(
      body.left + zoneBL,
      body.bottom - zoneBL,
      zoneBL,
      0.5 * math.pi,
      math.pi,
    );
    if (arrowDirection == AxisDirection.left) {
      addArrowContour();
    }
    path.close();
    return path;
  }

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    if (side.style == BorderStyle.none) return;
    final path = getOuterPath(rect, textDirection: textDirection);
    canvas.drawPath(path, side.toPaint());
  }

  @override
  LiquidArrowedRoundedSuperellipse copyWith({
    BorderSide? side,
    double? borderRadius,
    AxisDirection? arrowDirection,
    double? arrowCenter,
    double? arrowHeight,
    double? arrowSlope,
    double? arrowTipRadius,
    double? arrowFilletRadius,
    double? sdfBlendRadius,
  }) {
    return LiquidArrowedRoundedSuperellipse(
      side: side ?? this.side,
      borderRadius: borderRadius ?? this.borderRadius,
      arrowDirection: arrowDirection ?? this.arrowDirection,
      arrowCenter: arrowCenter ?? this.arrowCenter,
      arrowHeight: arrowHeight ?? this.arrowHeight,
      arrowSlope: arrowSlope ?? this.arrowSlope,
      arrowTipRadius: arrowTipRadius ?? this.arrowTipRadius,
      arrowFilletRadius: arrowFilletRadius ?? this.arrowFilletRadius,
      sdfBlendRadius: sdfBlendRadius ?? this.sdfBlendRadius,
    );
  }

  @override
  ShapeBorder scale(double t) {
    return LiquidArrowedRoundedSuperellipse(
      borderRadius: borderRadius * t,
      arrowDirection: arrowDirection,
      arrowCenter: arrowCenter * t,
      arrowHeight: arrowHeight * t,
      arrowSlope: arrowSlope,
      arrowTipRadius: arrowTipRadius * t,
      arrowFilletRadius: arrowFilletRadius * t,
      sdfBlendRadius: sdfBlendRadius * t,
      side: side.scale(t),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other.runtimeType != runtimeType) return false;
    return other is LiquidArrowedRoundedSuperellipse &&
        other.side == side &&
        other.borderRadius == borderRadius &&
        other.arrowDirection == arrowDirection &&
        other.arrowCenter == arrowCenter &&
        other.arrowHeight == arrowHeight &&
        other.arrowSlope == arrowSlope &&
        other.arrowTipRadius == arrowTipRadius &&
        other.arrowFilletRadius == arrowFilletRadius &&
        other.sdfBlendRadius == sdfBlendRadius;
  }

  @override
  int get hashCode => Object.hash(
        side,
        borderRadius,
        arrowDirection,
        arrowCenter,
        arrowHeight,
        arrowSlope,
        arrowTipRadius,
        arrowFilletRadius,
        sdfBlendRadius,
      );
}
