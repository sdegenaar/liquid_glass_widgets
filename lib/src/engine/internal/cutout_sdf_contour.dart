import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter/painting.dart' show AxisDirection;

import '../../../constants/glass_defaults.dart';
import '../liquid_shape.dart';
import '../render_liquid_glass_geometry.dart';

/// Resolved 2-slot logical-coordinate layout for a
/// [LiquidArrowedRoundedSuperellipse] (`body` squircle + `arrow` popoverArrow).
///
/// Shared between [RenderLiquidGlassBlendGroup.updateGeometryShaderShapes] and
/// [CutoutSdfContourBuilder] so GPU uniform packing and CPU SDF contour
/// extraction can never drift out of sync.
typedef PopoverArrowSlotLayout = ({
  Rect bodyRect,
  double bodyRadius,
  Offset innerApex,
  double triHalfWidth,
  double triHeight,
  double tipRadius,
  double dirCode,
});

/// Computes the logical-space body + embedded popover arrow slots matching
/// `shaders/sdf.glsl`'s `sdfPopoverArrowGrad` primitive.
PopoverArrowSlotLayout resolvePopoverArrowSlotLayout(
  LiquidArrowedRoundedSuperellipse raw,
  Rect outer,
  Size renderSize,
) {
  final scaleX = renderSize.width > 0.0 ? outer.width / renderSize.width : 1.0;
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

  final arrowH = scaledShape.arrowHeight.clamp(
    0.0,
    scaledShape.isVerticalArrow ? outer.height : outer.width,
  );
  final rTip = scaledShape.arrowTipRadius.clamp(0.0, arrowH * 0.9);
  final slope = math.max(0.05, scaledShape.arrowSlope);
  final bodyDepth = scaledShape.isVerticalArrow ? body.height : body.width;
  final edgeLen = scaledShape.isVerticalArrow ? body.width : body.height;
  final c = scaledShape.clampedArrowCenterFor(outer);
  final sideRoom = math.min(c, edgeLen - c);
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

  return (
    bodyRect: body,
    bodyRadius: bodyR,
    innerApex: innerApex,
    triHalfWidth: triHalfW,
    triHeight: triH,
    tipRadius: rTip,
    dirCode: dirCode,
  );
}

/// Reusable, zero-GC CPU iso-contour builder for smooth boolean cutout
/// (`AdaptiveGlass.cutout` with `blend > 0`) clip paths.
///
/// Mirrors `shaders/sdf.glsl` (`sceneSDF`) exactly in logical geometry-local
/// coordinates and extracts the closed iso-contour at [isoLevel] via a 2-level
/// sparse uniform Marching Squares grid (`24 pt` → `12 pt` → `4 pt`) with
/// saddle disambiguation and chord-tolerance simplification.
///
/// Why this exists:
/// `RenderLiquidGlassLayer` clips Pass 1a (blur) and Pass 1b (frost +
/// `frostWeight`) to `GeometryCache.path`, relying on the invariant that the
/// Pass 1 clip lies inside Pass 2's opaque glass silhouette. For cutouts with
/// `blend > 0`, `smoothSubtraction(dPos, dCut, k)` and
/// `smoothUnion(cut1, cut2, k)` carve smooth fillets inside the hard `k = 0`
/// boolean difference (`Path.combine`), leaving exposed spandrels where Pass 1b
/// would otherwise darken/blur the backdrop outside the glass. Tracing the
/// exact smooth-subtracted iso-contour fixes Pass 1a/1b clipping with zero
/// extra GPU passes, zero extra VRAM, and zero overhead for non-cutout glass.
class CutoutSdfContourBuilder {
  /// Creates a reusable cutout SDF contour builder.
  CutoutSdfContourBuilder();

  static const int _maxSlots = 16;
  static const int _slotStride = 7;

  /// Aux stride per slot:
  /// - For squircle (`type == 1`):
  ///   `[0] zoneTop, [1] nTop, [2] invNTop, [3] nMinus1Top,`
  ///   `[4] zoneBot, [5] nBot, [6] invNBot, [7] nMinus1Bot`
  /// - For ellipse (`type == 2`):
  ///   `[0] invRx, [1] invRy, [2] invRx2, [3] invRy2`
  static const int _auxStride = 8;

  /// Fine cells per mid sub-tile (`3 × 3` fine cells → `4 × 4 = 16` vertices).
  static const int _subTileCells = 3;

  /// Mid sub-tiles per coarse tile (`2 × 2` → `6 × 6` fine cells per coarse tile).
  static const int _coarseSubTiles = 2;
  static const int _coarseCells = _subTileCells * _coarseSubTiles; // 6

  /// Default iso-level inset (logical px).
  ///
  /// Frosted geometry mattes reach `foregroundAlpha == 1.0` by `sd <= -0.09 pt`
  /// while Pass 2 reads the frost cloud at `sd <= -1.0 pt` (`4 * dprScale`
  /// inward). Contouring at `-0.20 pt` guarantees 0/255 exterior leak across
  /// concave chords and `Clip.antiAlias` feathering while leaving `0.8+ pt`
  /// margin before Pass 2's cloud sample.
  static const double defaultIsoLevel = -0.20;

  /// Chord-tolerance (logical px) for Ramer-Douglas-Peucker simplification.
  static const double _simplifyTolerance = 0.15;

  // Packed shape slots & precomputed constants (reused across frames).
  final Float64List _slots = Float64List(_maxSlots * _slotStride);
  final Float64List _aux = Float64List(_maxSlots * _auxStride);
  int _slotCount = 0;
  double _blend = 0.0;
  double _asymHalfBand = 2.0 / 3.0;

  // Scalar return slots for zero-allocation primitive evaluation.
  double _evalD = 0.0;
  double _evalNx = 0.0;
  double _evalNy = 1.0;

  // 4×4 local vertex buffer for each active 3×3 fine sub-tile (128 bytes).
  final Float64List _subTileV =
      Float64List((_subTileCells + 1) * (_subTileCells + 1));

  // Generation-stamped vertex SDF cache so shared edges/corners between
  // adjacent 3×3 sub-tiles are evaluated at most ONCE per frame (zero clear
  // loop, zero GC).
  int _vCacheCap = 0;
  int _vCacheGen = 1;
  Float64List _vCacheVal = Float64List(0);
  Int32List _vCacheStamp = Int32List(0);

  // Active band clamp (set when restricting Marching Squares to
  // `cutBounds.inflate(blend + collar)` on large positive sheets).
  bool _clampToDomain = false;
  double _domMinX = 0.0;
  double _domMinY = 0.0;
  double _domMaxX = 0.0;
  double _domMaxY = 0.0;
  Rect? _lastCutBounds;
  int _lastPositiveCount = 0;

  // Segment arrays (grow on demand, reused across calls).
  int _segCap = 512;
  int _segCount = 0;
  late Int32List _segStartKey = Int32List(_segCap);
  late Int32List _segEndKey = Int32List(_segCap);
  late Float64List _segX = Float64List(_segCap);
  late Float64List _segY = Float64List(_segCap);
  late Uint8List _segVisited = Uint8List(_segCap);

  // Open-addressing hash table mapping `startEdgeKey -> segIndex` with O(1)
  // generation-stamp reset (zero clear loop, zero GC).
  int _htCap = 2048; // power of 2
  int _htGen = 1;
  late Int32List _htKey = Int32List(_htCap);
  late Int32List _htVal = Int32List(_htCap);
  late Int32List _htStamp = Int32List(_htCap);

  // Loop & RDP scratch buffers.
  int _loopCap = 512;
  late Float64List _loopX = Float64List(_loopCap);
  late Float64List _loopY = Float64List(_loopCap);
  late Uint8List _rdpKeep = Uint8List(_loopCap);
  final Int32List _rdpStack = Int32List(256);

  /// Packs [shapes] into this builder's internal slot buffer and returns the
  /// positive shapes' union bounding rect (or `null` if no positive shapes
  /// exist).
  ///
  /// Exposed for unit-testing exact parity between [evalSceneSdf] and
  /// `shaders/sdf.glsl`.
  Rect? loadShapes(
    List<ShapeGeometry> shapes, {
    required double blend,
    required double devicePixelRatio,
  }) {
    _blend = blend > 0.0 ? blend : 0.0;
    final dpr = devicePixelRatio > 0.0 ? devicePixelRatio : 1.0;
    _asymHalfBand = 2.0 / dpr;

    var slot = 0;
    var positiveCount = 0;
    Rect? posBounds;
    Rect? cutBounds;

    for (var i = 0; i < shapes.length; i++) {
      final shape = shapes[i];
      if (!shape.isCutout) {
        positiveCount++;
        posBounds = posBounds == null
            ? shape.shapeBounds
            : posBounds.expandToInclude(shape.shapeBounds);
      } else {
        cutBounds = cutBounds == null
            ? shape.shapeBounds
            : cutBounds.expandToInclude(shape.shapeBounds);
      }

      final raw = shape.shape;
      if (raw is LiquidArrowedRoundedSuperellipse && raw.arrowHeight > 0.0) {
        if (slot + 2 > _maxSlots) break;
        final outer = shape.shapeBounds;
        final renderSize =
            shape.renderObject.hasSize ? shape.renderObject.size : outer.size;
        final layout = resolvePopoverArrowSlotLayout(raw, outer, renderSize);
        final sign = shape.isCutout ? -1.0 : 1.0;
        _writeSlot(
          slot++,
          sign * RawShapeType.squircle.shaderIndex,
          layout.bodyRect.center.dx,
          layout.bodyRect.center.dy,
          layout.bodyRect.width,
          layout.bodyRect.height,
          layout.bodyRadius,
          layout.bodyRadius,
        );
        _writeSlot(
          slot++,
          sign * RawShapeType.popoverArrow.shaderIndex,
          layout.innerApex.dx,
          layout.innerApex.dy,
          layout.triHalfWidth,
          layout.triHeight,
          layout.tipRadius,
          layout.dirCode,
        );
      } else {
        if (slot + 1 > _maxSlots) break;
        final b = shape.shapeBounds;
        _writeSlot(
          slot++,
          shape.signedShaderIndex,
          b.center.dx,
          b.center.dy,
          b.width,
          b.height,
          shape.rawCornerRadius,
          shape.rawBottomCornerRadius,
        );
      }
    }

    _slotCount = slot;
    _lastCutBounds = cutBounds;
    _lastPositiveCount = positiveCount;
    return posBounds;
  }

  void _writeSlot(
    int slot,
    double signedType,
    double cx,
    double cy,
    double sx,
    double sy,
    double rTop,
    double rBot,
  ) {
    final base = slot * _slotStride;
    _slots[base + 0] = signedType;
    _slots[base + 1] = cx;
    _slots[base + 2] = cy;
    _slots[base + 3] = sx;
    _slots[base + 4] = sy;
    _slots[base + 5] = rTop;
    _slots[base + 6] = rBot;

    final absType = signedType.abs();
    final auxBase = slot * _auxStride;
    if (absType == 1.0) {
      // Precompute squircle Lamé exponents once per slot (zero log2 in loop).
      final bx = sx * 0.5;
      final by = sy * 0.5;
      final boxShort = math.min(bx, by);
      _writeSquircleAux(auxBase, boxShort, rTop);
      if (rBot == rTop) {
        _aux[auxBase + 4] = _aux[auxBase + 0];
        _aux[auxBase + 5] = _aux[auxBase + 1];
        _aux[auxBase + 6] = _aux[auxBase + 2];
        _aux[auxBase + 7] = _aux[auxBase + 3];
      } else {
        _writeSquircleAux(auxBase + 4, boxShort, rBot);
      }
    } else if (absType == 2.0) {
      final rx = math.max(sx * 0.5, 1e-4);
      final ry = math.max(sy * 0.5, 1e-4);
      final invRx = 1.0 / rx;
      final invRy = 1.0 / ry;
      _aux[auxBase + 0] = invRx;
      _aux[auxBase + 1] = invRy;
      _aux[auxBase + 2] = invRx * invRx;
      _aux[auxBase + 3] = invRy * invRy;
    }
  }

  void _writeSquircleAux(int offset, double boxShort, double r) {
    final rc = math.min(r, boxShort);
    final zone = math.min(rc * 1.528, boxShort);
    final denom = zone > 1e-4 ? zone : 1e-4;
    final rawBase = 1.0 - 0.29289322 * (rc / denom);
    final clampedBase =
        rawBase < 0.5 ? 0.5 : (rawBase > 0.9999 ? 0.9999 : rawBase);
    final n = -math.ln2 / math.log(clampedBase);
    _aux[offset + 0] = zone;
    _aux[offset + 1] = n;
    _aux[offset + 2] = 1.0 / n;
    _aux[offset + 3] = n - 1.0;
  }

  void _ensureVertexCache(int totalVertices) {
    if (_vCacheCap < totalVertices) {
      var cap = _vCacheCap == 0 ? 4096 : _vCacheCap;
      while (cap < totalVertices) {
        cap <<= 1;
      }
      _vCacheCap = cap;
      _vCacheVal = Float64List(cap);
      _vCacheStamp = Int32List(cap);
      _vCacheGen = 1;
    } else {
      _vCacheGen++;
      if (_vCacheGen >= 0x3FFFFFFF) {
        _vCacheStamp.fillRange(0, _vCacheCap, 0);
        _vCacheGen = 1;
      }
    }
  }

  /// Evaluates `sceneSDF` optionally intersected with the active cutout band
  /// rect (`[_domMinX.._domMaxX, _domMinY.._domMaxY]`).
  double _evalBandSdf(double px, double py) {
    final sd = evalSceneSdf(px, py);
    if (!_clampToDomain) return sd;
    // Signed distance to the axis-aligned domain rect (exact inside & outside).
    final dxL = _domMinX - px;
    final dxR = px - _domMaxX;
    final dyT = _domMinY - py;
    final dyB = py - _domMaxY;
    final ox = dxL > dxR ? dxL : dxR;
    final oy = dyT > dyB ? dyT : dyB;
    final domSd = (ox > 0.0 && oy > 0.0)
        ? math.sqrt(ox * ox + oy * oy)
        : (ox > oy ? ox : oy);
    return sd > domSd ? sd : domSd;
  }

  static Path _buildPositiveUnionPath(List<ShapeGeometry> shapes) {
    final posPath = Path();
    for (var i = 0; i < shapes.length; i++) {
      final shape = shapes[i];
      if (shape.isCutout) continue;
      if (shape.renderObject.hasSize) {
        posPath.addPath(
          shape.renderObject.getPath(),
          Offset.zero,
          matrix4: shape.shapeToGeometry?.storage,
        );
      } else {
        posPath.addPath(
            shape.shape.getOuterPath(shape.shapeBounds), Offset.zero);
      }
    }
    return posPath;
  }

  /// Builds the smooth-subtracted silhouette [Path] in geometry-local logical
  /// coordinates for [shapes] with smooth blend radius [blend].
  Path buildPath(
    List<ShapeGeometry> shapes, {
    required double blend,
    required double devicePixelRatio,
    double isoLevel = defaultIsoLevel,
  }) {
    final posBounds = loadShapes(
      shapes,
      blend: blend,
      devicePixelRatio: devicePixelRatio,
    );
    if (posBounds == null ||
        posBounds.isEmpty ||
        !posBounds.isFinite ||
        _slotCount == 0) {
      return Path();
    }

    // Mathematical decomposition: outside `cutBounds.inflate(blend)`,
    // `dCut > blend` everywhere so `smoothSubtraction(dPos, dCut, blend) <= 0`
    // iff `dPos <= 0`. When the cutout band occupies less than ~65% of
    // `posBounds` along the longer axis, split `posBounds` into up to two
    // hole-free outer slabs (strictly outside `cutInner`) plus one full-width
    // (or full-height) active band containing all cutouts and their smooth
    // fillets. Because outer slabs never enclose a cutout, every slab contour
    // has pure CW (+1) non-zero winding — guaranteeing exact CCW (-1) hole
    // cancellation inside the active band and solid (+2) overlap at the 2 pt
    // seam collars while cutting work 3-25x on tall sheets and scrollviews.
    final cutBounds = _lastCutBounds;
    Rect traceDomain = posBounds;
    Path? outsideSlabsPath;
    _clampToDomain = false;

    if (cutBounds != null && cutBounds.isFinite) {
      final cutInner = cutBounds.inflate(_blend + 2.0);
      if (!cutInner.overlaps(posBounds)) {
        // Cutouts sit completely outside smooth-subtraction reach of all
        // positive shapes -> return exact positive path immediately.
        return _buildPositiveUnionPath(shapes);
      }

      // Only apply 1D outer-slab splitting when a single convex positive shape
      // owns `posBounds` (guarantees hole-free CW slabs with zero Skia
      // Path.combine evenOdd winding ambiguity). Multi-positive groups trace
      // `posBounds` directly so arbitrary positive rings + smoothUnion necks
      // retain exact CW/CCW non-zero winding.
      if (_lastPositiveCount == 1) {
        final cutOuter = cutBounds.inflate(_blend + 4.0);
        final bandTop = math.max(posBounds.top, cutOuter.top);
        final bandBot = math.min(posBounds.bottom, cutOuter.bottom);
        final bandLeft = math.max(posBounds.left, cutOuter.left);
        final bandRight = math.min(posBounds.right, cutOuter.right);
        final vBandRatio = posBounds.height > 0.0
            ? (bandBot - bandTop) / posBounds.height
            : 1.0;
        final hBandRatio = posBounds.width > 0.0
            ? (bandRight - bandLeft) / posBounds.width
            : 1.0;

        // Choose the axis that trims the most untouched positive area (only
        // when trimming at least ~30% of `posBounds`).
        if (vBandRatio < 0.70 && vBandRatio <= hBandRatio) {
          final slabClips = Path();
          var hasSlab = false;
          if (cutInner.top > posBounds.top + 1.0) {
            slabClips.addRect(
              Rect.fromLTRB(
                posBounds.left - 1.0,
                posBounds.top - 1.0,
                posBounds.right + 1.0,
                cutInner.top,
              ),
            );
            hasSlab = true;
          }
          if (cutInner.bottom < posBounds.bottom - 1.0) {
            slabClips.addRect(
              Rect.fromLTRB(
                posBounds.left - 1.0,
                cutInner.bottom,
                posBounds.right + 1.0,
                posBounds.bottom + 1.0,
              ),
            );
            hasSlab = true;
          }
          if (hasSlab) {
            traceDomain = Rect.fromLTRB(
              posBounds.left,
              bandTop,
              posBounds.right,
              bandBot,
            );
            outsideSlabsPath = Path.combine(
              PathOperation.intersect,
              _buildPositiveUnionPath(shapes),
              slabClips,
            );
            _clampToDomain = true;
            _domMinX = traceDomain.left;
            _domMinY = traceDomain.top;
            _domMaxX = traceDomain.right;
            _domMaxY = traceDomain.bottom;
          }
        } else if (hBandRatio < 0.70) {
          final slabClips = Path();
          var hasSlab = false;
          if (cutInner.left > posBounds.left + 1.0) {
            slabClips.addRect(
              Rect.fromLTRB(
                posBounds.left - 1.0,
                posBounds.top - 1.0,
                cutInner.left,
                posBounds.bottom + 1.0,
              ),
            );
            hasSlab = true;
          }
          if (cutInner.right < posBounds.right - 1.0) {
            slabClips.addRect(
              Rect.fromLTRB(
                cutInner.right,
                posBounds.top - 1.0,
                posBounds.right + 1.0,
                posBounds.bottom + 1.0,
              ),
            );
            hasSlab = true;
          }
          if (hasSlab) {
            traceDomain = Rect.fromLTRB(
              bandLeft,
              posBounds.top,
              bandRight,
              posBounds.bottom,
            );
            outsideSlabsPath = Path.combine(
              PathOperation.intersect,
              _buildPositiveUnionPath(shapes),
              slabClips,
            );
            _clampToDomain = true;
            _domMinX = traceDomain.left;
            _domMinY = traceDomain.top;
            _domMaxX = traceDomain.right;
            _domMaxY = traceDomain.bottom;
          }
        }
      }
    }

    // Fine cell size: 4 pt at standard blend radii (44 pt -> ~0.05 pt sagitta
    // on R=38 pt corners), scaling down to 2 pt for tighter blends and capped
    // for very large cutout bands so worst-case work stays bounded.
    final baseStep = (_blend * 0.12).clamp(2.0, 4.0);
    final longest = math.max(traceDomain.width, traceDomain.height);
    final h = math.max(baseStep, longest / 320.0);

    // Pad 1 full fine cell outside traceDomain on every side so every outer
    // perimeter vertex satisfies d >= +h > 0 -> guaranteed closed loops.
    final minX = traceDomain.left - h;
    final minY = traceDomain.top - h;
    final fineCols = ((traceDomain.width + 2.0 * h) / h).ceil();
    final fineRows = ((traceDomain.height + 2.0 * h) / h).ceil();
    if (fineCols <= 0 || fineRows <= 0) return outsideSlabsPath ?? Path();

    final vStride = fineCols + 1;
    _ensureVertexCache(vStride * (fineRows + 1));

    final edgeStride = fineCols + 2;
    _segCount = 0;

    final coarseStep = _coarseCells * h;
    final subStep = _subTileCells * h;
    // Conservative Lipschitz factor (2.0) covers normal-weighted smoothUnion
    // transitions and eccentric ellipses with zero missed thin bridges/notches.
    final coarseReject = 0.7071067811865476 * coarseStep * 2.0 + h;
    final subReject = 0.7071067811865476 * subStep * 2.0 + h;

    final coarseCols = (fineCols + _coarseCells - 1) ~/ _coarseCells;
    final coarseRows = (fineRows + _coarseCells - 1) ~/ _coarseCells;

    for (var cy = 0; cy < coarseRows; cy++) {
      final cellYStart = cy * _coarseCells;
      final cellYEnd = math.min(cellYStart + _coarseCells, fineRows);
      final coarseCenterY = minY + (cellYStart + cellYEnd) * 0.5 * h;

      for (var cx = 0; cx < coarseCols; cx++) {
        final cellXStart = cx * _coarseCells;
        final cellXEnd = math.min(cellXStart + _coarseCells, fineCols);
        final coarseCenterX = minX + (cellXStart + cellXEnd) * 0.5 * h;

        if ((_evalBandSdf(coarseCenterX, coarseCenterY) - isoLevel).abs() >
            coarseReject) {
          continue;
        }

        // Subdivide active coarse tile into up to 2×2 mid sub-tiles (3×3 fine
        // cells each) to prune away non-crossing quadrants before fine evals.
        for (var sy = 0; sy < _coarseSubTiles; sy++) {
          final subY0 = cellYStart + sy * _subTileCells;
          if (subY0 >= cellYEnd) break;
          final subY1 = math.min(subY0 + _subTileCells, cellYEnd);
          final subCenterY = minY + (subY0 + subY1) * 0.5 * h;

          for (var sx = 0; sx < _coarseSubTiles; sx++) {
            final subX0 = cellXStart + sx * _subTileCells;
            if (subX0 >= cellXEnd) break;
            final subX1 = math.min(subX0 + _subTileCells, cellXEnd);
            final subCenterX = minX + (subX0 + subX1) * 0.5 * h;

            if ((_evalBandSdf(subCenterX, subCenterY) - isoLevel).abs() >
                subReject) {
              continue;
            }

            _extractSubTileSegments(
              subX0: subX0,
              subY0: subY0,
              subCols: subX1 - subX0,
              subRows: subY1 - subY0,
              minX: minX,
              minY: minY,
              h: h,
              isoLevel: isoLevel,
              vStride: vStride,
              edgeStride: edgeStride,
            );
          }
        }
      }
    }

    if (_segCount == 0) return outsideSlabsPath ?? Path();
    final bandPath = _assembleLoopsToPath();
    if (outsideSlabsPath != null) {
      // Both outer slabs (strictly hole-free) and bandPath outer loops use
      // CW (+1) winding while bandPath inner holes use CCW (-1) winding.
      // Copying into a PathFillType.nonZero path keeps the 2 pt overlap collar
      // solid (+2 != 0) while preserving exact CCW hole cancellation.
      final combined = Path()
        ..fillType = PathFillType.nonZero
        ..addPath(outsideSlabsPath, Offset.zero)
        ..addPath(bandPath, Offset.zero);
      return combined;
    }
    return bandPath;
  }

  void _extractSubTileSegments({
    required int subX0,
    required int subY0,
    required int subCols,
    required int subRows,
    required double minX,
    required double minY,
    required double h,
    required double isoLevel,
    required int vStride,
    required int edgeStride,
  }) {
    final vxCount = subCols + 1;
    final vyCount = subRows + 1;
    final vBuf = _subTileV;
    final vVal = _vCacheVal;
    final vStamp = _vCacheStamp;
    final vGen = _vCacheGen;
    var anyInside = false;
    var anyOutside = false;

    for (var ly = 0; ly < vyCount; ly++) {
      final gy = subY0 + ly;
      final py = minY + gy * h;
      final rowOff = ly * vxCount;
      final gRowOff = gy * vStride + subX0;
      for (var lx = 0; lx < vxCount; lx++) {
        final gIdx = gRowOff + lx;
        final double v;
        if (vStamp[gIdx] == vGen) {
          v = vVal[gIdx];
        } else {
          final px = minX + (subX0 + lx) * h;
          v = _evalBandSdf(px, py) - isoLevel;
          vVal[gIdx] = v;
          vStamp[gIdx] = vGen;
        }
        vBuf[rowOff + lx] = v;
        if (v <= 0.0) {
          anyInside = true;
        } else {
          anyOutside = true;
        }
      }
    }

    if (!anyInside || !anyOutside) return;

    for (var ly = 0; ly < subRows; ly++) {
      final iy = subY0 + ly;
      final y0 = minY + iy * h;
      final y1 = y0 + h;
      final row0 = ly * vxCount;
      final row1 = row0 + vxCount;

      for (var lx = 0; lx < subCols; lx++) {
        final v0 = vBuf[row0 + lx]; // TL
        final v1 = vBuf[row0 + lx + 1]; // TR
        final v2 = vBuf[row1 + lx + 1]; // BR
        final v3 = vBuf[row1 + lx]; // BL

        var mask = 0;
        if (v0 <= 0.0) mask |= 1;
        if (v1 <= 0.0) mask |= 2;
        if (v2 <= 0.0) mask |= 4;
        if (v3 <= 0.0) mask |= 8;
        if (mask == 0 || mask == 15) continue;

        final ix = subX0 + lx;
        final x0 = minX + ix * h;
        final x1 = x0 + h;

        // Directed segments keep interior (`v <= 0`) on the RIGHT in Y-down
        // coordinates (CW outer boundaries, CCW inner holes).
        switch (mask) {
          case 1:
            _emitEdgeSeg(
                0, 3, ix, iy, x0, y0, x1, y1, v0, v1, v2, v3, edgeStride);
          case 2:
            _emitEdgeSeg(
                1, 0, ix, iy, x0, y0, x1, y1, v0, v1, v2, v3, edgeStride);
          case 3:
            _emitEdgeSeg(
                1, 3, ix, iy, x0, y0, x1, y1, v0, v1, v2, v3, edgeStride);
          case 4:
            _emitEdgeSeg(
                2, 1, ix, iy, x0, y0, x1, y1, v0, v1, v2, v3, edgeStride);
          case 5:
            final vCenter = _evalBandSdf(x0 + h * 0.5, y0 + h * 0.5) - isoLevel;
            if (vCenter <= 0.0) {
              _emitEdgeSeg(
                  0, 1, ix, iy, x0, y0, x1, y1, v0, v1, v2, v3, edgeStride);
              _emitEdgeSeg(
                  2, 3, ix, iy, x0, y0, x1, y1, v0, v1, v2, v3, edgeStride);
            } else {
              _emitEdgeSeg(
                  0, 3, ix, iy, x0, y0, x1, y1, v0, v1, v2, v3, edgeStride);
              _emitEdgeSeg(
                  2, 1, ix, iy, x0, y0, x1, y1, v0, v1, v2, v3, edgeStride);
            }
          case 6:
            _emitEdgeSeg(
                2, 0, ix, iy, x0, y0, x1, y1, v0, v1, v2, v3, edgeStride);
          case 7:
            _emitEdgeSeg(
                2, 3, ix, iy, x0, y0, x1, y1, v0, v1, v2, v3, edgeStride);
          case 8:
            _emitEdgeSeg(
                3, 2, ix, iy, x0, y0, x1, y1, v0, v1, v2, v3, edgeStride);
          case 9:
            _emitEdgeSeg(
                0, 2, ix, iy, x0, y0, x1, y1, v0, v1, v2, v3, edgeStride);
          case 10:
            final vCenter = _evalBandSdf(x0 + h * 0.5, y0 + h * 0.5) - isoLevel;
            if (vCenter <= 0.0) {
              _emitEdgeSeg(
                  3, 0, ix, iy, x0, y0, x1, y1, v0, v1, v2, v3, edgeStride);
              _emitEdgeSeg(
                  1, 2, ix, iy, x0, y0, x1, y1, v0, v1, v2, v3, edgeStride);
            } else {
              _emitEdgeSeg(
                  1, 0, ix, iy, x0, y0, x1, y1, v0, v1, v2, v3, edgeStride);
              _emitEdgeSeg(
                  3, 2, ix, iy, x0, y0, x1, y1, v0, v1, v2, v3, edgeStride);
            }
          case 11:
            _emitEdgeSeg(
                1, 2, ix, iy, x0, y0, x1, y1, v0, v1, v2, v3, edgeStride);
          case 12:
            _emitEdgeSeg(
                3, 1, ix, iy, x0, y0, x1, y1, v0, v1, v2, v3, edgeStride);
          case 13:
            _emitEdgeSeg(
                0, 1, ix, iy, x0, y0, x1, y1, v0, v1, v2, v3, edgeStride);
          case 14:
            _emitEdgeSeg(
                3, 0, ix, iy, x0, y0, x1, y1, v0, v1, v2, v3, edgeStride);
        }
      }
    }
  }

  void _emitEdgeSeg(
    int startEdge,
    int endEdge,
    int ix,
    int iy,
    double x0,
    double y0,
    double x1,
    double y1,
    double v0,
    double v1,
    double v2,
    double v3,
    int edgeStride,
  ) {
    final idx = _segCount;
    if (idx >= _segCap) {
      _growSegments();
    }

    final double sx;
    final double sy;
    final int startKey;
    switch (startEdge) {
      case 0: // Top: (x0, y0) -> (x1, y0)
        final denom = v0 - v1;
        final t = denom != 0.0 ? (v0 / denom).clamp(0.0, 1.0) : 0.5;
        sx = x0 + (x1 - x0) * t;
        sy = y0;
        startKey = (iy * edgeStride + ix) << 1;
      case 1: // Right: (x1, y0) -> (x1, y1)
        final denom = v1 - v2;
        final t = denom != 0.0 ? (v1 / denom).clamp(0.0, 1.0) : 0.5;
        sx = x1;
        sy = y0 + (y1 - y0) * t;
        startKey = ((iy * edgeStride + (ix + 1)) << 1) | 1;
      case 2: // Bottom: (x0, y1) -> (x1, y1)
        final denom = v3 - v2;
        final t = denom != 0.0 ? (v3 / denom).clamp(0.0, 1.0) : 0.5;
        sx = x0 + (x1 - x0) * t;
        sy = y1;
        startKey = ((iy + 1) * edgeStride + ix) << 1;
      default: // 3 = Left: (x0, y0) -> (x0, y1)
        final denom = v0 - v3;
        final t = denom != 0.0 ? (v0 / denom).clamp(0.0, 1.0) : 0.5;
        sx = x0;
        sy = y0 + (y1 - y0) * t;
        startKey = ((iy * edgeStride + ix) << 1) | 1;
    }

    final int endKey;
    switch (endEdge) {
      case 0:
        endKey = (iy * edgeStride + ix) << 1;
      case 1:
        endKey = ((iy * edgeStride + (ix + 1)) << 1) | 1;
      case 2:
        endKey = ((iy + 1) * edgeStride + ix) << 1;
      default:
        endKey = ((iy * edgeStride + ix) << 1) | 1;
    }

    _segStartKey[idx] = startKey;
    _segEndKey[idx] = endKey;
    _segX[idx] = sx;
    _segY[idx] = sy;
    _segVisited[idx] = 0;
    _segCount = idx + 1;
  }

  void _growSegments() {
    final newCap = _segCap * 2;
    final nStart = Int32List(newCap)..setRange(0, _segCap, _segStartKey);
    final nEnd = Int32List(newCap)..setRange(0, _segCap, _segEndKey);
    final nX = Float64List(newCap)..setRange(0, _segCap, _segX);
    final nY = Float64List(newCap)..setRange(0, _segCap, _segY);
    final nVis = Uint8List(newCap)..setRange(0, _segCap, _segVisited);
    _segStartKey = nStart;
    _segEndKey = nEnd;
    _segX = nX;
    _segY = nY;
    _segVisited = nVis;
    _segCap = newCap;
  }

  void _ensureHashCapacity(int segCount) {
    final needed = segCount * 2 + 16;
    if (_htCap >= needed) return;
    var cap = _htCap;
    while (cap < needed) {
      cap <<= 1;
    }
    _htCap = cap;
    _htKey = Int32List(cap);
    _htVal = Int32List(cap);
    _htStamp = Int32List(cap);
    _htGen = 1;
  }

  void _ensureLoopCapacity(int needed) {
    if (_loopCap >= needed) return;
    var cap = _loopCap;
    while (cap < needed) {
      cap <<= 1;
    }
    _loopCap = cap;
    _loopX = Float64List(cap);
    _loopY = Float64List(cap);
    _rdpKeep = Uint8List(cap);
  }

  Path _assembleLoopsToPath() {
    final count = _segCount;
    _ensureHashCapacity(count);
    _htGen++;
    if (_htGen >= 0x3FFFFFFF) {
      _htStamp.fillRange(0, _htCap, 0);
      _htGen = 1;
    }
    final gen = _htGen;
    final mask = _htCap - 1;
    final htKey = _htKey;
    final htVal = _htVal;
    final htStamp = _htStamp;

    for (var i = 0; i < count; i++) {
      final k = _segStartKey[i];
      var slot = ((k * 0x45D9F3B) ^ (k >>> 16)) & mask;
      while (htStamp[slot] == gen) {
        slot = (slot + 1) & mask;
      }
      htStamp[slot] = gen;
      htKey[slot] = k;
      htVal[slot] = i;
    }

    final path = Path();
    for (var i = 0; i < count; i++) {
      if (_segVisited[i] != 0) continue;

      var loopLen = 0;
      var cur = i;
      while (cur >= 0 && _segVisited[cur] == 0) {
        _segVisited[cur] = 1;
        final x = _segX[cur];
        final y = _segY[cur];
        // Drop degenerate zero-length duplicate points (when contour passes
        // directly through an integer grid vertex with v == 0).
        if (loopLen == 0 ||
            (x - _loopX[loopLen - 1]).abs() > 1e-6 ||
            (y - _loopY[loopLen - 1]).abs() > 1e-6) {
          if (loopLen >= _loopCap) {
            _ensureLoopCapacity(loopLen + 1);
          }
          _loopX[loopLen] = x;
          _loopY[loopLen] = y;
          loopLen++;
        }

        final nextKey = _segEndKey[cur];
        var slot = ((nextKey * 0x45D9F3B) ^ (nextKey >>> 16)) & mask;
        var nextIdx = -1;
        while (htStamp[slot] == gen) {
          if (htKey[slot] == nextKey) {
            nextIdx = htVal[slot];
            break;
          }
          slot = (slot + 1) & mask;
        }
        cur = nextIdx;
      }

      // Drop closing duplicate equal to loop start.
      while (loopLen > 1 &&
          (_loopX[loopLen - 1] - _loopX[0]).abs() <= 1e-6 &&
          (_loopY[loopLen - 1] - _loopY[0]).abs() <= 1e-6) {
        loopLen--;
      }
      if (loopLen < 3) continue;

      _emitSimplifiedLoop(path, loopLen);
    }

    return path;
  }

  /// Simplifies a closed polyline (`_loopX[0..n-1]`, `_loopY[0..n-1]`) using
  /// iterative Ramer-Douglas-Peucker split at the loop's two farthest extremal
  /// vertices so sharp corners are preserved exactly while straight walls
  /// collapse to 2 endpoints.
  void _emitSimplifiedLoop(Path path, int n) {
    if (n <= 4) {
      path.moveTo(_loopX[0], _loopY[0]);
      for (var i = 1; i < n; i++) {
        path.lineTo(_loopX[i], _loopY[i]);
      }
      path.close();
      return;
    }

    final lx = _loopX;
    final ly = _loopY;
    final keep = _rdpKeep;
    keep.fillRange(0, n, 0);

    // Find extremal anchor iA (farthest from vertex 0), then iB (farthest from iA).
    var iA = 0;
    var bestD2 = -1.0;
    final x0 = lx[0];
    final y0 = ly[0];
    for (var i = 1; i < n; i++) {
      final dx = lx[i] - x0;
      final dy = ly[i] - y0;
      final d2 = dx * dx + dy * dy;
      if (d2 > bestD2) {
        bestD2 = d2;
        iA = i;
      }
    }
    var iB = iA;
    bestD2 = -1.0;
    final xA = lx[iA];
    final yA = ly[iA];
    for (var i = 0; i < n; i++) {
      final dx = lx[i] - xA;
      final dy = ly[i] - yA;
      final d2 = dx * dx + dy * dy;
      if (d2 > bestD2) {
        bestD2 = d2;
        iB = i;
      }
    }
    if (iA == iB) return;

    keep[iA] = 1;
    keep[iB] = 1;
    const tolSq = _simplifyTolerance * _simplifyTolerance;
    _rdpCyclicArc(n, iA, iB, tolSq);
    _rdpCyclicArc(n, iB, iA, tolSq);

    var started = false;
    var emitted = 0;
    for (var step = 0; step < n; step++) {
      final idx = (iA + step) % n;
      if (keep[idx] == 0) continue;
      if (!started) {
        path.moveTo(lx[idx], ly[idx]);
        started = true;
      } else {
        path.lineTo(lx[idx], ly[idx]);
      }
      emitted++;
    }
    if (emitted >= 3) {
      path.close();
    }
  }

  /// Iterative RDP along the cyclic chain from [start] to [end] (modulo [n]).
  void _rdpCyclicArc(int n, int start, int end, double tolSq) {
    final lx = _loopX;
    final ly = _loopY;
    final keep = _rdpKeep;
    final stack = _rdpStack;
    var sp = 0;
    stack[sp++] = start;
    stack[sp++] = end;

    while (sp > 0) {
      final b = stack[--sp];
      final a = stack[--sp];
      final span = (b - a + n) % n;
      if (span <= 1) continue;

      final ax = lx[a];
      final ay = ly[a];
      final bx = lx[b];
      final by = ly[b];
      final abx = bx - ax;
      final aby = by - ay;
      final abLenSq = abx * abx + aby * aby;

      var maxDistSq = -1.0;
      var splitIdx = -1;
      for (var step = 1; step < span; step++) {
        final idx = (a + step) % n;
        final px = lx[idx] - ax;
        final py = ly[idx] - ay;
        final double distSq;
        if (abLenSq <= 1e-12) {
          distSq = px * px + py * py;
        } else {
          final proj = px * abx + py * aby;
          if (proj <= 0.0) {
            distSq = px * px + py * py;
          } else if (proj >= abLenSq) {
            final qx = lx[idx] - bx;
            final qy = ly[idx] - by;
            distSq = qx * qx + qy * qy;
          } else {
            final cross = px * aby - py * abx;
            distSq = (cross * cross) / abLenSq;
          }
        }
        if (distSq > maxDistSq) {
          maxDistSq = distSq;
          splitIdx = idx;
        }
      }

      if (maxDistSq > tolSq && splitIdx >= 0) {
        keep[splitIdx] = 1;
        if (sp + 4 <= stack.length) {
          stack[sp++] = a;
          stack[sp++] = splitIdx;
          stack[sp++] = splitIdx;
          stack[sp++] = b;
        } else {
          // Guard against extreme pathological recursion depth: retain points.
          for (var step = 1; step < span; step++) {
            keep[(a + step) % n] = 1;
          }
        }
      }
    }
  }

  // ── Exact CPU mirror of shaders/sdf.glsl ───────────────────────────────────

  /// Evaluates the exact `sceneSDF` from `shaders/sdf.glsl` at logical
  /// geometry-local coordinates ([px], [py]).
  double evalSceneSdf(double px, double py) {
    final n = _slotCount;
    if (n <= 0) return 1e9;
    final slots = _slots;

    if (n == 1) {
      final type = slots[0];
      if (type < 0.0) return 1e9;
      _evalShapeGrad(0, type, px, py);
      return _evalD;
    }

    var near1D = 1e9;
    var near1Nx = 0.0;
    var near1Ny = 1.0;
    var near2D = 1e9;
    var near2Nx = 0.0;
    var near2Ny = 1.0;

    var cut1D = 1e9;
    var cut1Nx = 0.0;
    var cut1Ny = 1.0;
    var cut2D = 1e9;
    var cut2Nx = 0.0;
    var cut2Ny = 1.0;
    var hasCut = false;

    for (var i = 0; i < n; i++) {
      final signedType = slots[i * _slotStride];
      final isCut = signedType < 0.0;
      _evalShapeGrad(i, isCut ? -signedType : signedType, px, py);
      final d = _evalD;
      final nx = _evalNx;
      final ny = _evalNy;

      if (isCut) {
        hasCut = true;
        if (d < cut1D) {
          cut2D = cut1D;
          cut2Nx = cut1Nx;
          cut2Ny = cut1Ny;
          cut1D = d;
          cut1Nx = nx;
          cut1Ny = ny;
        } else if (d < cut2D) {
          cut2D = d;
          cut2Nx = nx;
          cut2Ny = ny;
        }
      } else {
        if (d < near1D) {
          near2D = near1D;
          near2Nx = near1Nx;
          near2Ny = near1Ny;
          near1D = d;
          near1Nx = nx;
          near1Ny = ny;
        } else if (d < near2D) {
          near2D = d;
          near2Nx = nx;
          near2Ny = ny;
        }
      }
    }

    final k = _blend;
    if (!hasCut) {
      if (k <= 0.0) return near1D;
      final nw = (0.5 * (1.0 - (near1Nx * near2Nx + near1Ny * near2Ny)))
          .clamp(0.0, 1.0);
      final gate = _smoothstep(-k, 0.0, math.max(near1D, near2D));
      final effW = 1.0 + (nw - 1.0) * gate;
      return _smoothUnion(near1D, near2D, k * effW);
    }

    if (near1D > 1e8) return 1e9;
    if (k <= 0.0) return math.max(near1D, -cut1D);

    final posNW =
        (0.5 * (1.0 - (near1Nx * near2Nx + near1Ny * near2Ny))).clamp(0.0, 1.0);
    final posGate = _smoothstep(-k, 0.0, math.max(near1D, near2D));
    final dPos = _smoothUnion(
      near1D,
      near2D,
      k * (1.0 + (posNW - 1.0) * posGate),
    );

    final cutNW =
        (0.5 * (1.0 - (cut1Nx * cut2Nx + cut1Ny * cut2Ny))).clamp(0.0, 1.0);
    final cutGate = _smoothstep(-k, 0.0, math.max(cut1D, cut2D));
    final dCut = _smoothUnion(
      cut1D,
      cut2D,
      k * (1.0 + (cutNW - 1.0) * cutGate),
    );

    return _smoothSubtraction(dPos, dCut, k);
  }

  void _evalShapeGrad(int slot, double absType, double px, double py) {
    final base = slot * _slotStride;
    final slots = _slots;
    final lx = px - slots[base + 1];
    final ly = py - slots[base + 2];
    final sx = slots[base + 3];
    final sy = slots[base + 4];
    final rTop = slots[base + 5];
    final rBot = slots[base + 6];

    if (absType == 3.0) {
      _evalRRectAsymGrad(lx, ly, sx * 0.5, sy * 0.5, rTop, rBot);
    } else if (absType == 1.0) {
      _evalSquircleAsymGrad(slot, lx, ly, sx * 0.5, sy * 0.5, rTop == rBot);
    } else if (absType == 2.0) {
      _evalEllipseGrad(slot, lx, ly);
    } else if (absType == 4.0) {
      _evalPopoverArrowGrad(lx, ly, sx, sy, rTop, rBot);
    } else {
      _evalD = 1e9;
      _evalNx = 0.0;
      _evalNy = 1.0;
    }
  }

  void _evalRRectGrad(
    double px,
    double py,
    double bx,
    double by,
    double r,
  ) {
    final shortest = math.min(bx, by);
    final rc = math.min(r, shortest);
    final qx = px.abs() - bx + rc;
    final qy = py.abs() - by + rc;
    final mx = qx > 0.0 ? qx : 0.0;
    final my = qy > 0.0 ? qy : 0.0;
    final mLen = math.sqrt(mx * mx + my * my);
    final maxQ = qx > qy ? qx : qy;
    _evalD = (maxQ < 0.0 ? maxQ : 0.0) + mLen - rc;

    final double gx;
    final double gy;
    if (mLen > 1e-4) {
      gx = mx / mLen;
      gy = my / mLen;
    } else if (qx > qy) {
      gx = 1.0;
      gy = 0.0;
    } else {
      gx = 0.0;
      gy = 1.0;
    }
    _evalNx = px < 0.0 ? -gx : gx;
    _evalNy = py < 0.0 ? -gy : gy;
  }

  void _evalRRectAsymGrad(
    double px,
    double py,
    double bx,
    double by,
    double rTop,
    double rBot,
  ) {
    if (rTop == rBot) {
      _evalRRectGrad(px, py, bx, by, rTop);
      return;
    }
    _evalRRectGrad(px, py, bx, by, rTop);
    final dT = _evalD;
    final nxT = _evalNx;
    final nyT = _evalNy;
    _evalRRectGrad(px, py, bx, by, rBot);
    final dB = _evalD;
    final nxB = _evalNx;
    final nyB = _evalNy;
    final t = _smoothstep(-_asymHalfBand, _asymHalfBand, py);
    _evalD = dT + (dB - dT) * t;
    final gx = nxT + (nxB - nxT) * t;
    final gy = nyT + (nyB - nyT) * t;
    final gLen = math.sqrt(gx * gx + gy * gy);
    if (gLen > 1e-4) {
      _evalNx = gx / gLen;
      _evalNy = gy / gLen;
    } else {
      _evalNx = nxT;
      _evalNy = nyT;
    }
  }

  void _evalSquircleSingle(
    double px,
    double py,
    double bx,
    double by,
    int auxOffset,
  ) {
    final aux = _aux;
    final zone = aux[auxOffset + 0];
    final n = aux[auxOffset + 1];
    final invN = aux[auxOffset + 2];
    final nMinus1 = aux[auxOffset + 3];

    final qx = px.abs() - bx + zone;
    final qy = py.abs() - by + zone;
    final mx = qx > 0.0 ? qx : 0.0;
    final my = qy > 0.0 ? qy : 0.0;
    final mMax = mx > my ? mx : my;
    var corner = 0.0;
    final double gx;
    final double gy;
    if (mMax > 1e-4) {
      final mnx = mx / mMax;
      final mny = my / mMax;
      final pxN = math.pow(mnx > 1e-4 ? mnx : 1e-4, n).toDouble();
      final pyN = math.pow(mny > 1e-4 ? mny : 1e-4, n).toDouble();
      final sum = pxN + pyN;
      corner = mMax * math.pow(sum > 1e-4 ? sum : 1e-4, invN).toDouble();
      final dgx = mnx > 1e-4 ? math.pow(mnx, nMinus1).toDouble() : 0.0;
      final dgy = mny > 1e-4 ? math.pow(mny, nMinus1).toDouble() : 0.0;
      final dgLen = math.sqrt(dgx * dgx + dgy * dgy);
      if (dgLen > 1e-4) {
        gx = dgx / dgLen;
        gy = dgy / dgLen;
      } else if (qx > qy) {
        gx = 1.0;
        gy = 0.0;
      } else {
        gx = 0.0;
        gy = 1.0;
      }
    } else if (qx > qy) {
      gx = 1.0;
      gy = 0.0;
    } else {
      gx = 0.0;
      gy = 1.0;
    }
    final maxQ = qx > qy ? qx : qy;
    _evalD = (maxQ < 0.0 ? maxQ : 0.0) + corner - zone;
    _evalNx = px < 0.0 ? -gx : gx;
    _evalNy = py < 0.0 ? -gy : gy;
  }

  void _evalSquircleAsymGrad(
    int slot,
    double px,
    double py,
    double bx,
    double by,
    bool symmetric,
  ) {
    final auxBase = slot * _auxStride;
    if (symmetric) {
      _evalSquircleSingle(px, py, bx, by, auxBase);
      return;
    }
    _evalSquircleSingle(px, py, bx, by, auxBase);
    final dT = _evalD;
    final nxT = _evalNx;
    final nyT = _evalNy;
    _evalSquircleSingle(px, py, bx, by, auxBase + 4);
    final dB = _evalD;
    final nxB = _evalNx;
    final nyB = _evalNy;
    final t = _smoothstep(-_asymHalfBand, _asymHalfBand, py);
    _evalD = dT + (dB - dT) * t;
    final gx = nxT + (nxB - nxT) * t;
    final gy = nyT + (nyB - nyT) * t;
    final gLen = math.sqrt(gx * gx + gy * gy);
    if (gLen > 1e-4) {
      _evalNx = gx / gLen;
      _evalNy = gy / gLen;
    } else {
      _evalNx = nxT;
      _evalNy = nyT;
    }
  }

  void _evalEllipseGrad(int slot, double px, double py) {
    final auxBase = slot * _auxStride;
    final aux = _aux;
    final invRx = aux[auxBase + 0];
    final invRy = aux[auxBase + 1];
    final invRx2 = aux[auxBase + 2];
    final invRy2 = aux[auxBase + 3];
    final pInvRx = px * invRx;
    final pInvRy = py * invRy;
    final k1 = math.sqrt(pInvRx * pInvRx + pInvRy * pInvRy);
    if (k1 < 1e-5) {
      // Avoid 0/0 singularity at the exact ellipse center (where k1 == k2 == 0):
      // distance to the boundary equals -min(rx, ry).
      _evalD = -1.0 / (invRx > invRy ? invRx : invRy);
      _evalNx = 0.0;
      _evalNy = 1.0;
      return;
    }
    final pInvR2x = px * invRx2;
    final pInvR2y = py * invRy2;
    final k2 = math.sqrt(pInvR2x * pInvR2x + pInvR2y * pInvR2y);
    _evalD = (k1 * (k1 - 1.0)) / (k2 > 1e-4 ? k2 : 1e-4);
    if (k2 > 1e-4) {
      _evalNx = pInvR2x / k2;
      _evalNy = pInvR2y / k2;
    } else {
      _evalNx = 0.0;
      _evalNy = 1.0;
    }
  }

  void _evalPopoverArrowGrad(
    double px,
    double py,
    double qxIn,
    double qyIn,
    double tipRadius,
    double dir,
  ) {
    final double localX;
    final double localY;
    final double signPerp;
    if (dir < 0.5) {
      localX = px.abs();
      localY = py;
      signPerp = px < 0.0 ? -1.0 : 1.0;
    } else if (dir < 1.5) {
      localX = px.abs();
      localY = -py;
      signPerp = px < 0.0 ? -1.0 : 1.0;
    } else if (dir < 2.5) {
      localX = py.abs();
      localY = px;
      signPerp = py < 0.0 ? -1.0 : 1.0;
    } else {
      localX = py.abs();
      localY = -px;
      signPerp = py < 0.0 ? -1.0 : 1.0;
    }

    final qsx = qxIn > 1e-4 ? qxIn : 1e-4;
    final qsy = qyIn > 1e-4 ? qyIn : 1e-4;
    final flankLen = math.sqrt(qsx * qsx + qsy * qsy);
    final invFlank = 1.0 / (flankLen > 1e-4 ? flankLen : 1e-4);
    final flankNx = qsy * invFlank;
    final flankNy = -qsx * invFlank;
    final proj = (localX * qsx + localY * qsy) * invFlank;

    final double dWedge;
    final double gWx;
    final double gWy;
    if (proj <= 0.0) {
      final dist = math.sqrt(localX * localX + localY * localY);
      dWedge = dist - tipRadius;
      if (dist > 1e-5) {
        gWx = localX / dist;
        gWy = localY / dist;
      } else {
        gWx = 0.0;
        gWy = -1.0;
      }
    } else {
      dWedge = (localX * flankNx + localY * flankNy) - tipRadius;
      gWx = flankNx;
      gWy = flankNy;
    }

    final dBot = localY - qsy;
    final kCap = math.max(0.35 * qsy, 1e-4);
    final hCap = math.max(kCap - (dWedge - dBot).abs(), 0.0) / kCap;
    _evalD = math.max(dWedge, dBot) + 0.25 * kCap * hCap * hCap;

    final wCap = (0.5 + 0.5 * (dWedge - dBot) / kCap).clamp(0.0, 1.0);
    var glx = wCap * gWx;
    var gly = wCap * gWy + (1.0 - wCap);
    final gMag = math.sqrt(glx * glx + gly * gly);
    if (gMag > 1e-5) {
      glx /= gMag;
      gly /= gMag;
    } else {
      glx = flankNx;
      gly = flankNy;
    }

    if (dir < 0.5) {
      _evalNx = signPerp * glx;
      _evalNy = gly;
    } else if (dir < 1.5) {
      _evalNx = signPerp * glx;
      _evalNy = -gly;
    } else if (dir < 2.5) {
      _evalNx = gly;
      _evalNy = signPerp * glx;
    } else {
      _evalNx = -gly;
      _evalNy = signPerp * glx;
    }
  }

  static double _smoothUnion(double d1, double d2, double k) {
    final e = math.max(k - (d1 - d2).abs(), 0.0);
    return math.min(d1, d2) - e * e * 0.25 / (k > 1e-5 ? k : 1e-5);
  }

  static double _smoothSubtraction(double dPos, double dCut, double k) {
    final e = math.max(k - (dPos + dCut).abs(), 0.0);
    return math.max(dPos, -dCut) + e * e * 0.25 / (k > 1e-5 ? k : 1e-5);
  }

  static double _smoothstep(double edge0, double edge1, double x) {
    final t = ((x - edge0) / (edge1 - edge0)).clamp(0.0, 1.0);
    return t * t * (3.0 - 2.0 * t);
  }
}
