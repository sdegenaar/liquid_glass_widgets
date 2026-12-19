import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../../src/engine/internal/transform_tracking_repaint_boundary_mixin.dart';
import '../../src/engine/rendering/liquid_glass_render_object.dart'
    show
        LiquidGlassRenderObject,
        findEnclosingBackdropPassRect,
        findEnclosingImageFilterTransform,
        isBackdropPassBoundary;
import '../../src/engine/liquid_glass.dart' show RenderLiquidGlass;
import '../../src/engine/shader_image_filter.dart';

/// The edge a [ProgressiveBlur] is *strongest* at; it eases to perfectly sharp
/// at the opposite edge. Named after the direction the blur travels — e.g.
/// [topToBottom] is heavy at the top and dissolves downward (the classic
/// app-bar / status-bar look), [bottomToTop] is heavy at the bottom (e.g. a
/// bottom bar or a fade above a docked toolbar).
enum ProgressiveBlurDirection {
  /// Strong at the top edge, sharp at the bottom.
  topToBottom,

  /// Strong at the bottom edge, sharp at the top.
  bottomToTop,

  /// Strong at the left edge, sharp at the right.
  leftToRight,

  /// Strong at the right edge, sharp at the left.
  rightToLeft;

  /// The `uDirection` uniform value the shader expects (0 top, 1 bottom, 2 left,
  /// 3 right = where the blur is strongest).
  double get _uniform => index.toDouble();
}

/// A *progressive* (graduated) backdrop blur — the Signal / iOS-26 header look:
/// a clean gaussian frost that is strongest at one edge and eases to perfectly
/// sharp at the opposite edge. Stack it behind a translucent app bar so content
/// dissolves beneath it instead of ending on a hard cut-off.
///
/// This is the graduated-blur primitive the rest of the library does not
/// provide (glass surfaces apply a *uniform* blur). It is self-contained — it
/// needs no [LiquidGlassLayer] or glass ancestor — so it can back any bar.
///
/// ## How it works — a single GPU pass that samples the backdrop
///
/// The naive "blur then fade with a ShaderMask" recipe does NOT work: a
/// [BackdropFilter]'s captured backdrop is not included in an ancestor
/// [ShaderMask]'s layer on Impeller, so the mask reveals nothing and iOS shows
/// no blur at all. Instead this uses [ui.ImageFilter.shader]: a fragment shader
/// runs as the [ui.ImageFilter] of a [BackdropFilter], so the engine binds the
/// captured backdrop to the shader's sampler — sampling it reliably on every
/// backend. `shaders/progressive_blur.frag` reads that backdrop with an
/// importance-sampled gaussian whose sigma follows the gradient (normalised over
/// the widget's own device-pixel rectangle, since the bound texture is the whole
/// screen), giving a smooth, band-free dissolve in one backdrop capture + one
/// draw.
///
/// Drive [maxSigma] from a scroll offset to fade the blur in/out (0 → sharp).
///
/// ```dart
/// Stack(
///   children: [
///     const Positioned(top: 0, left: 0, right: 0, height: 96,
///       child: ProgressiveBlur(maxSigma: 20)),
///     // ... your translucent app bar on top ...
///   ],
/// )
/// ```
///
/// Call [preload] once from `main()` (after the binding is initialised) to
/// pre-compile the shader so the first bar paint already has it.
class ProgressiveBlur extends StatefulWidget {
  /// Creates a new [ProgressiveBlur].
  const ProgressiveBlur({
    super.key,
    this.maxSigma = 18,
    this.direction = ProgressiveBlurDirection.topToBottom,
    this.falloff = 1.2,
    this.backdropKey,
  });

  /// Blur sigma (logical px) at the strong edge. 0 ⇒ no blur (passthrough).
  /// Optional — defaults to a moderate 18.
  final double maxSigma;

  /// Which edge the blur is strongest at (it eases to sharp at the opposite
  /// edge). Defaults to [ProgressiveBlurDirection.topToBottom].
  final ProgressiveBlurDirection direction;

  /// Gradient gamma. >1 keeps the blur strong across the strong edge then eases
  /// to sharp near the opposite edge.
  final double falloff;

  /// Optional [BackdropKey] allowing multiple non-overlapping [ProgressiveBlur]
  /// strips (e.g. top and bottom scroll edge blurs) to share a single backdrop
  /// copy on Impeller.
  final BackdropKey? backdropKey;

  /// Whether strong blur is computed at half resolution. Tests and benchmarks
  /// turn it off to compare against the full-resolution blur.
  @visibleForTesting
  static bool debugHalfResolution = true;

  /// Whether the blur at full resolution is computed by the half-resolution
  /// shader, which reads every texel. The taps of the full-resolution shader
  /// are up to two pixels apart. Tests turn this on, together with
  /// [debugHalfResolution] off, for a reference without that approximation.
  @visibleForTesting
  static bool debugEveryTexel = false;

  // ── Shader program: compiled once, process-wide ───────────────────────────
  static ui.FragmentProgram? _program;
  static Future<void>? _loading;

  // The shader of the half-resolution path. It is a program of its own so
  // that the blur at full resolution stays exactly the shader it was.
  static ui.FragmentProgram? _halfResolutionProgram;

  /// Whether the progressive blur shader program is currently cached.
  @visibleForTesting
  static bool get isCachedForTesting => _program != null;

  /// Resets static shader state for testing.
  @visibleForTesting
  static void resetForTesting() {
    _program = null;
    _halfResolutionProgram = null;
    _loading = null;
  }

  /// Pre-compiles the blur shader so the first bar paint already has it. Safe to
  /// call repeatedly (compiled once). Call from `main()` after the binding is
  /// initialized. Never throws — on failure the widget falls back to a uniform
  /// blur.
  static Future<void> preload() {
    if (_program != null) return Future<void>.value();
    if (_loading case final pending?) return pending;
    final load = _load();
    _loading = load;
    load.whenComplete(() {
      if (identical(_loading, load)) _loading = null;
    });
    return load;
  }

  static Future<void> _load() async {
    // Package-qualified asset path (this shader ships with the package); the
    // bare path is the fallback for unit tests where the package prefix may not
    // resolve.
    const path = 'packages/liquid_glass_widgets/shaders/progressive_blur.frag';
    const testPath = 'shaders/progressive_blur.frag';
    // The half-resolution program is only ever used where shader filters
    // exist. It loads alongside the main one so that it adds no start-up time.
    final half = ui.ImageFilter.isShaderFilterSupported
        ? _loadProgram(
            'packages/liquid_glass_widgets/shaders/'
                'progressive_blur_half_resolution.frag',
            'shaders/progressive_blur_half_resolution.frag',
          ).then<ui.FragmentProgram?>((program) => program,
            onError: (Object e) {
            // Without it the blur is computed at full resolution throughout.
            debugPrint('progressive_blur_half_resolution.frag load failed: $e');
            return null;
          })
        : Future<ui.FragmentProgram?>.value();
    try {
      _program = await _loadProgram(path, testPath);
    } catch (e) {
      // Graceful degradation: the widget falls back to a uniform blur. (Also the
      // path taken in unit tests, where compiled shaders aren't bundled.)
      debugPrint(
        'progressive_blur.frag load failed, using uniform-blur fallback: $e',
      );
      return;
    }
    _halfResolutionProgram = await half;
  }

  static Future<ui.FragmentProgram> _loadProgram(
    String path,
    String testPath,
  ) async {
    try {
      return await ui.FragmentProgram.fromAsset(path);
    } catch (_) {
      return ui.FragmentProgram.fromAsset(testPath);
    }
  }

  @override
  State<ProgressiveBlur> createState() => _ProgressiveBlurState();
}

class _ProgressiveBlurState extends State<ProgressiveBlur> {
  // Two instances of the same program: one blurs along X, the other along Y.
  ui.FragmentShader? _hShader;
  ui.FragmentShader? _vShader;
  // Three instances of the half-resolution program: both axes for the strong
  // part of the strip and one for its sharp end, see
  // [_RenderProgressiveBlur.paint].
  ui.FragmentShader? _halfHShader;
  ui.FragmentShader? _halfVShader;
  ui.FragmentShader? _edgeShader;

  @override
  void initState() {
    super.initState();
    if (!ui.ImageFilter.isShaderFilterSupported) return;
    _makeShaders();
    if (_hShader == null) {
      // Not pre-compiled yet — load, then rebuild with the shaders.
      ProgressiveBlur.preload().then((_) {
        if (mounted && ProgressiveBlur._program != null) {
          setState(_makeShaders);
        }
      });
    }
  }

  void _makeShaders() {
    final p = ProgressiveBlur._program;
    if (p != null && _hShader == null) {
      _hShader = p.fragmentShader(); // coverage:ignore-line
      _vShader = p.fragmentShader(); // coverage:ignore-line
      // coverage:ignore-start
      final half = ProgressiveBlur._halfResolutionProgram;
      if (half != null) {
        _halfHShader = half.fragmentShader();
        _halfVShader = half.fragmentShader();
        _edgeShader = half.fragmentShader();
      }
      // coverage:ignore-end
    }
  }

  @override
  void dispose() {
    _hShader?.dispose(); // coverage:ignore-line
    _vShader?.dispose(); // coverage:ignore-line
    _halfHShader?.dispose(); // coverage:ignore-line
    _halfVShader?.dispose(); // coverage:ignore-line
    _edgeShader?.dispose(); // coverage:ignore-line
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.maxSigma <= 0) return const SizedBox.expand();

    final h = _hShader;
    final v = _vShader;
    // Fallback — the shaders aren't ready yet, or the backend can't run shader
    // filters (Skia / web: isShaderFilterSupported == false). A single uniform
    // backdrop blur is a cheap stand-in; the translucent scrim above the bar
    // hides the harder bottom edge. Web/desktop have the headroom for it.
    if (h == null || v == null || !ui.ImageFilter.isShaderFilterSupported) {
      return ClipRect(
        child: BackdropFilter(
          backdropGroupKey: widget.backdropKey,
          // Replace, as on the shader path; see _RenderProgressiveBlur.paint.
          blendMode: BlendMode.src,
          filter: ui.ImageFilter.blur(
            sigmaX: widget.maxSigma * 0.6,
            sigmaY: widget.maxSigma * 0.6,
          ),
          child: const SizedBox.expand(),
        ),
      );
    }

    // The bound texture (and thus uSize, float indices 0,1) is the WHOLE
    // backdrop, not this widget — so the shader needs this widget's own
    // device-pixel rectangle to normalise the gradient over. Both halves of
    // that rectangle are resolved at PAINT time; see [_RenderProgressiveBlur].
    //
    // The ClipRect bounds what the filter WRITES — a backdrop filter otherwise
    // reaches up to the nearest ancestor clip, and the shader clamps its
    // gradient at the region's edges rather than stopping there, so an
    // unclipped band frosted the whole backdrop width. Under a Cupertino pop
    // that is the route being revealed, which is translated, not clipped
    // (#278).
    // coverage:ignore-start
    // Requires a compiled FragmentProgram; the headless test VM never provides
    // one. The fallback path above is tested.
    return ClipRect(
      child: _ProgressiveBlurLayer(
        hShader: h,
        vShader: v,
        halfHShader: _halfHShader,
        halfVShader: _halfVShader,
        edgeShader: _edgeShader,
        maxSigma: widget.maxSigma,
        falloff: widget.falloff,
        direction: widget.direction,
        devicePixelRatio: MediaQuery.devicePixelRatioOf(context),
        backdropKey: widget.backdropKey,
        skipParentClip: true,
        child: const SizedBox.expand(),
      ),
    );
    // coverage:ignore-end
  }
}

/// FP16-safe sentinel used for unbounded max clip coordinates in
/// `progressive_blur.frag` (`min(uSize, boxMax)` clamps it to the pass size).
const double _kUnboundedClipPx = 32768.0;

/// Sigma, in device pixels, from which the blur is computed at half
/// resolution. Below it text is still readable and would turn visibly softer.
const double _kHalfResolutionSigmaPx = 4.0;

/// Variance, in device pixels squared, that averaging 2x2 pixels (1/4) and
/// scaling back up bilinearly (2/3) add to the blur. The gaussian is narrowed
/// by it, so both resolutions come out equally soft.
const double _kHalfResolutionVariancePx = 0.92;

/// Computes the Lamé corner `(zonePx, exponent)` used by
/// `shaders/progressive_blur.frag` to bound separable blur taps inside a
/// circular [RRect] (`isSuperellipse: false`) or Flutter's [RSuperellipse]
/// (`isSuperellipse: true`, matching `sdfSquircle` in `shaders/sdf.glsl`).
(double zonePx, double exponent) _progressiveBlurCornerLame({
  required double radiusPx,
  required double halfShortPx,
  required bool isSuperellipse,
}) {
  if (radiusPx <= 0.5 || halfShortPx <= 0.5) return (0.0, 2.0);
  final r = math.min(radiusPx, halfShortPx);
  if (!isSuperellipse) return (r, 2.0);
  final zone = math.min(r * 1.528, halfShortPx);
  final base =
      (1.0 - 0.29289322 * (r / math.max(zone, 1e-4))).clamp(0.5, 0.9999);
  final n = -1.0 / (math.log(base) / math.ln2);
  return (zone, n);
}

/// The 24 float uniforms describing the blur region and enclosing sampling clip,
/// in the order `shaders/progressive_blur.frag` declares them (float indices
/// 2–25).
///
/// Pure, and public to tests, because the defect this replaced was a hard-coded
/// zero in the middle of a widget build — which no test could see: the shader
/// path needs a compiled [ui.FragmentProgram], and a headless VM never provides
/// one. The arithmetic can at least be pinned.
@visibleForTesting
List<double> progressiveBlurUniforms({
  required Offset origin,
  required Size size,
  required double devicePixelRatio,
  required double maxSigma,
  required double falloff,
  required ProgressiveBlurDirection direction,
  required double axis,
  Rect? clipBounds,
  Rect? cornerRect,
  BorderRadius cornerRadii = BorderRadius.zero,
  bool isSuperellipse = false,
}) {
  final dpr = devicePixelRatio;
  final bL = clipBounds != null ? clipBounds.left * dpr : 0.0;
  final bT = clipBounds != null ? clipBounds.top * dpr : 0.0;
  final bR = clipBounds != null ? clipBounds.right * dpr : _kUnboundedClipPx;
  final bB = clipBounds != null ? clipBounds.bottom * dpr : _kUnboundedClipPx;

  final cL = cornerRect != null ? cornerRect.left * dpr : bL;
  final cT = cornerRect != null ? cornerRect.top * dpr : bT;
  final cR = cornerRect != null ? cornerRect.right * dpr : bR;
  final cB = cornerRect != null ? cornerRect.bottom * dpr : bB;

  final halfShortPx = cornerRect != null
      ? math.min(cornerRect.width, cornerRect.height) * 0.5 * dpr
      : 0.0;
  final scaled = cornerRect != null
      ? cornerRadii.toRRect(Offset.zero & cornerRect.size).scaleRadii()
      : RRect.zero;
  final (zTL, eTL) = _progressiveBlurCornerLame(
    radiusPx: math.max(scaled.tlRadiusX, scaled.tlRadiusY) * dpr,
    halfShortPx: halfShortPx,
    isSuperellipse: isSuperellipse,
  );
  final (zTR, eTR) = _progressiveBlurCornerLame(
    radiusPx: math.max(scaled.trRadiusX, scaled.trRadiusY) * dpr,
    halfShortPx: halfShortPx,
    isSuperellipse: isSuperellipse,
  );
  final (zBR, eBR) = _progressiveBlurCornerLame(
    radiusPx: math.max(scaled.brRadiusX, scaled.brRadiusY) * dpr,
    halfShortPx: halfShortPx,
    isSuperellipse: isSuperellipse,
  );
  final (zBL, eBL) = _progressiveBlurCornerLame(
    radiusPx: math.max(scaled.blRadiusX, scaled.blRadiusY) * dpr,
    halfShortPx: halfShortPx,
    isSuperellipse: isSuperellipse,
  );

  return <double>[
    maxSigma * dpr,
    falloff,
    direction._uniform,
    axis, // 0 = horizontal, 1 = vertical
    origin.dx * dpr,
    origin.dy * dpr,
    size.width * dpr,
    size.height * dpr,
    bL,
    bT,
    bR,
    bB,
    cL,
    cT,
    cR,
    cB,
    zTL,
    zTR,
    zBR,
    zBL,
    eTL,
    eTR,
    eBR,
    eBL,
  ];
}

// Everything below is reachable only with a compiled FragmentProgram, which a
// headless VM never provides — so it cannot be exercised by `flutter test`, and
// the region maths is factored into [progressiveBlurUniforms] above so that the
// part which CAN be tested, is.
// coverage:ignore-start

@immutable
final class _SamplingClipPx {
  const _SamplingClipPx({
    required this.bounds,
    required this.cornerRect,
    required this.zoneTL,
    required this.zoneTR,
    required this.zoneBR,
    required this.zoneBL,
    required this.expTL,
    required this.expTR,
    required this.expBR,
    required this.expBL,
  });

  final Rect bounds;
  final Rect cornerRect;
  final double zoneTL;
  final double zoneTR;
  final double zoneBR;
  final double zoneBL;
  final double expTL;
  final double expTR;
  final double expBR;
  final double expBL;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is _SamplingClipPx &&
          bounds == other.bounds &&
          cornerRect == other.cornerRect &&
          zoneTL == other.zoneTL &&
          zoneTR == other.zoneTR &&
          zoneBR == other.zoneBR &&
          zoneBL == other.zoneBL &&
          expTL == other.expTL &&
          expTR == other.expTR &&
          expBR == other.expBR &&
          expBL == other.expBL;

  @override
  int get hashCode => Object.hash(
        bounds,
        cornerRect,
        zoneTL,
        zoneTR,
        zoneBR,
        zoneBL,
        expTL,
        expTR,
        expBR,
        expBL,
      );
}

typedef _RoundedClipCandidate = ({
  Rect rect,
  double zTL,
  double zTR,
  double zBR,
  double zBL,
  double eTL,
  double eTR,
  double eBR,
  double eBL,
});

/// Signed inward 45° diagonal cut of a Lamé corner `(z, n)` along one axis.
double _lameDiagCut(double zonePx, double exp) =>
    zonePx <= 0.5 ? 0.0 : zonePx * (1.0 - math.pow(0.5, 1.0 / exp));

/// Returns `true` when candidate `(score, zone)` cuts strictly deeper into the
/// interior than `(bestScore, bestZone)` (tie-breaking equal diagonal cuts —
/// e.g. an `RSuperellipse(r)` over a circular `RRect(r)` — by wider shoulder
/// `zone`).
bool _cornerCutsDeeper(
  double score,
  double zone,
  double bestScore,
  double bestZone,
) {
  if (score > bestScore + 0.5) return true;
  if ((score - bestScore).abs() <= 0.5 && zone > bestZone + 0.5) return true;
  return false;
}

/// Resolves the effective rounded clip contour from 2+ nested rounded clip
/// ancestors so an inner smaller-radius clip cannot mask a larger outer sheet
/// corner (#619).
_SamplingClipPx _mergeNestedRoundedClips({
  required Rect bounds,
  required List<_RoundedClipCandidate> clips,
  required ProgressiveBlurDirection direction,
}) {
  _RoundedClipCandidate pickCorner(
    double Function(_RoundedClipCandidate c) scoreOf,
    double Function(_RoundedClipCandidate c) zoneOf,
  ) {
    var best = clips.first;
    var bestScore = scoreOf(best);
    var bestZone = zoneOf(best);
    for (var i = 1; i < clips.length; i++) {
      final cand = clips[i];
      final s = scoreOf(cand);
      final z = zoneOf(cand);
      if (_cornerCutsDeeper(s, z, bestScore, bestZone)) {
        best = cand;
        bestScore = s;
        bestZone = z;
      }
    }
    return best;
  }

  double tlScore(_RoundedClipCandidate c) =>
      c.rect.left + c.rect.top + 2.0 * _lameDiagCut(c.zTL, c.eTL);
  double trScore(_RoundedClipCandidate c) =>
      -c.rect.right + c.rect.top + 2.0 * _lameDiagCut(c.zTR, c.eTR);
  double brScore(_RoundedClipCandidate c) =>
      -c.rect.right - c.rect.bottom + 2.0 * _lameDiagCut(c.zBR, c.eBR);
  double blScore(_RoundedClipCandidate c) =>
      c.rect.left - c.rect.bottom + 2.0 * _lameDiagCut(c.zBL, c.eBL);

  final wTL = pickCorner(tlScore, (c) => c.zTL);
  final wTR = pickCorner(trScore, (c) => c.zTR);
  final wBR = pickCorner(brScore, (c) => c.zBR);
  final wBL = pickCorner(blScore, (c) => c.zBL);

  bool aligned(double a, double b) => (a - b).abs() <= 0.5;
  final allOnBounds = (wTL.zTL <= 0.5 ||
          (aligned(wTL.rect.left, bounds.left) &&
              aligned(wTL.rect.top, bounds.top))) &&
      (wTR.zTR <= 0.5 ||
          (aligned(wTR.rect.right, bounds.right) &&
              aligned(wTR.rect.top, bounds.top))) &&
      (wBR.zBR <= 0.5 ||
          (aligned(wBR.rect.right, bounds.right) &&
              aligned(wBR.rect.bottom, bounds.bottom))) &&
      (wBL.zBL <= 0.5 ||
          (aligned(wBL.rect.left, bounds.left) &&
              aligned(wBL.rect.bottom, bounds.bottom)));

  if (allOnBounds) {
    return _SamplingClipPx(
      bounds: bounds,
      cornerRect: bounds,
      zoneTL: wTL.zTL,
      zoneTR: wTR.zTR,
      zoneBR: wBR.zBR,
      zoneBL: wBL.zBL,
      expTL: wTL.eTL,
      expTR: wTR.eTR,
      expBR: wBR.eBR,
      expBL: wBL.eBL,
    );
  }

  // When a winning corner sits slightly outside the intersected rect (e.g. an
  // outer r=38 sheet wrapping an inner 4 pt-inset r=8 card), select the single
  // clip whose strong-edge corner protrudes farthest into [bounds] and retain
  // its true corner anchor rect while [bounds] clamps the straight edges.
  double strongExcess(_RoundedClipCandidate c) => switch (direction) {
        ProgressiveBlurDirection.topToBottom => math.max(
            tlScore(c) - (bounds.left + bounds.top),
            trScore(c) - (-bounds.right + bounds.top),
          ),
        ProgressiveBlurDirection.bottomToTop => math.max(
            blScore(c) - (bounds.left - bounds.bottom),
            brScore(c) - (-bounds.right - bounds.bottom),
          ),
        ProgressiveBlurDirection.leftToRight => math.max(
            tlScore(c) - (bounds.left + bounds.top),
            blScore(c) - (bounds.left - bounds.bottom),
          ),
        ProgressiveBlurDirection.rightToLeft => math.max(
            trScore(c) - (-bounds.right + bounds.top),
            brScore(c) - (-bounds.right - bounds.bottom),
          ),
      };
  double strongZone(_RoundedClipCandidate c) => switch (direction) {
        ProgressiveBlurDirection.topToBottom => math.max(c.zTL, c.zTR),
        ProgressiveBlurDirection.bottomToTop => math.max(c.zBL, c.zBR),
        ProgressiveBlurDirection.leftToRight => math.max(c.zTL, c.zBL),
        ProgressiveBlurDirection.rightToLeft => math.max(c.zTR, c.zBR),
      };

  final primary = pickCorner(strongExcess, strongZone);
  return _SamplingClipPx(
    bounds: bounds,
    cornerRect: primary.rect,
    zoneTL: primary.zTL,
    zoneTR: primary.zTR,
    zoneBR: primary.zBR,
    zoneBL: primary.zBL,
    expTL: primary.eTL,
    expTR: primary.eTR,
    expBR: primary.eBR,
    expBL: primary.eBL,
  );
}

/// Applies the two-pass shader as a backdrop filter.
///
/// A render object rather than a [BackdropFilter] under a [LayoutBuilder]
/// because the region rectangle is only knowable — and only stays current — at
/// paint time. Two consequences fall out of that:
///
///  * The widget's offset within the backdrop layer changes whenever an
///    ancestor MOVES it: a sheet being dragged, a scroll, an animated inset.
///    Those move it by repainting, not by rebuilding, so an offset read during
///    build (or in a post-frame callback) is stale for as long as the motion
///    lasts, and the gradient is normalised over the wrong rectangle the whole
///    time.
///  * Even a paint-time read goes stale when the motion does NOT repaint this
///    render object: under a repaint boundary, a route transition (or any
///    animated ancestor) only moves the boundary's retained layer, and the
///    origin the last paint baked into the uniforms stays. If that paint landed
///    mid-transition, the region is offset from where the widget ends up and
///    the blur is missing or misplaced until something else repaints.
///    [TransformTrackingRenderObjectMixin] closes that gap the way the glass
///    render objects do: its layer compares the render object's transform at
///    compositing time and requests a repaint when it changed.
///  * Dropping the [LayoutBuilder] also lets a [ProgressiveBlur] sit under a
///    parent that asks for intrinsic dimensions, which LayoutBuilder refuses to
///    answer.
class _ProgressiveBlurLayer extends SingleChildRenderObjectWidget {
  const _ProgressiveBlurLayer({
    required this.hShader,
    required this.vShader,
    this.halfHShader,
    this.halfVShader,
    this.edgeShader,
    required this.maxSigma,
    required this.falloff,
    required this.direction,
    required this.devicePixelRatio,
    this.backdropKey,
    this.skipParentClip = false,
    required Widget super.child,
  });

  final ui.FragmentShader hShader;
  final ui.FragmentShader vShader;
  final ui.FragmentShader? halfHShader;
  final ui.FragmentShader? halfVShader;
  final ui.FragmentShader? edgeShader;
  final double maxSigma;
  final double falloff;
  final ProgressiveBlurDirection direction;
  final double devicePixelRatio;
  final BackdropKey? backdropKey;
  final bool skipParentClip;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderProgressiveBlur(
        hShader: hShader,
        vShader: vShader,
        halfHShader: halfHShader,
        halfVShader: halfVShader,
        edgeShader: edgeShader,
        maxSigma: maxSigma,
        falloff: falloff,
        direction: direction,
        devicePixelRatio: devicePixelRatio,
        backdropKey: backdropKey,
        skipParentClip: skipParentClip,
      );

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderProgressiveBlur renderObject,
  ) =>
      renderObject.update(
        hShader: hShader,
        vShader: vShader,
        halfHShader: halfHShader,
        halfVShader: halfVShader,
        edgeShader: edgeShader,
        maxSigma: maxSigma,
        falloff: falloff,
        direction: direction,
        devicePixelRatio: devicePixelRatio,
        backdropKey: backdropKey,
        skipParentClip: skipParentClip,
      );
}

/// The shader-path render object, exposed so tests can mount it directly.
@visibleForTesting
typedef RenderProgressiveBlur = _RenderProgressiveBlur;

class _RenderProgressiveBlur extends RenderProxyBox
    with TransformTrackingRenderObjectMixin {
  _RenderProgressiveBlur({
    required ui.FragmentShader hShader,
    required ui.FragmentShader vShader,
    ui.FragmentShader? halfHShader,
    ui.FragmentShader? halfVShader,
    ui.FragmentShader? edgeShader,
    required double maxSigma,
    required double falloff,
    required ProgressiveBlurDirection direction,
    required double devicePixelRatio,
    BackdropKey? backdropKey,
    bool skipParentClip = false,
  })  : _hShader = hShader,
        _vShader = vShader,
        _halfHShader = halfHShader,
        _halfVShader = halfVShader,
        _edgeShader = edgeShader,
        _maxSigma = maxSigma,
        _falloff = falloff,
        _direction = direction,
        _devicePixelRatio = devicePixelRatio,
        _backdropKey = backdropKey,
        _skipParentClip = skipParentClip;

  ui.FragmentShader _hShader;
  ui.FragmentShader _vShader;
  ui.FragmentShader? _halfHShader;
  ui.FragmentShader? _halfVShader;
  ui.FragmentShader? _edgeShader;
  double _maxSigma;
  double _falloff;
  ProgressiveBlurDirection _direction;
  double _devicePixelRatio;
  BackdropKey? _backdropKey;
  bool _skipParentClip;

  ui.ImageFilter? _cachedFilter;
  ui.ImageFilter? _cachedEdgeFilter;
  bool? _cachedSplit;
  Offset? _cachedOffset;
  Offset? _cachedWholeTexelsPx;
  BackdropKey? _ownBackdropKey;
  Offset? _cachedOriginPx;
  Size? _cachedSize;
  _SamplingClipPx? _cachedClip;

  /// One setter for the lot: every field arrives from the same widget on the
  /// same rebuild, so a single comparison is all the change detection this
  /// needs. The shaders are compared by identity — they are long-lived
  /// [ui.FragmentShader] instances owned by the [State], not values.
  void update({
    required ui.FragmentShader hShader,
    required ui.FragmentShader vShader,
    ui.FragmentShader? halfHShader,
    ui.FragmentShader? halfVShader,
    ui.FragmentShader? edgeShader,
    required double maxSigma,
    required double falloff,
    required ProgressiveBlurDirection direction,
    required double devicePixelRatio,
    BackdropKey? backdropKey,
    bool skipParentClip = false,
  }) {
    if (identical(_hShader, hShader) &&
        identical(_vShader, vShader) &&
        identical(_halfHShader, halfHShader) &&
        identical(_halfVShader, halfVShader) &&
        identical(_edgeShader, edgeShader) &&
        _maxSigma == maxSigma &&
        _falloff == falloff &&
        _direction == direction &&
        _devicePixelRatio == devicePixelRatio &&
        identical(_backdropKey, backdropKey) &&
        _skipParentClip == skipParentClip) {
      return;
    }
    _hShader = hShader;
    _vShader = vShader;
    _halfHShader = halfHShader;
    _halfVShader = halfVShader;
    _edgeShader = edgeShader;
    _maxSigma = maxSigma;
    _falloff = falloff;
    _direction = direction;
    _devicePixelRatio = devicePixelRatio;
    _backdropKey = backdropKey;
    _skipParentClip = skipParentClip;
    _cachedFilter = null;
    markNeedsPaint();
  }

  // The mixin owns `layer` (its transform-tracking layer), so the backdrop
  // layer lives in its own handle.
  final _blur = LayerHandle<BackdropFilterLayer>();
  final _edgeBlur = LayerHandle<BackdropFilterLayer>();
  final _strongClip = LayerHandle<ClipRectLayer>();
  final _edgeClip = LayerHandle<ClipRectLayer>();

  @override
  void onTransformChanged() => markNeedsPaint();

  @override
  GeometryTransformTrackingLayer setUpLayer(Offset offset) =>
      super.setUpLayer(offset)..updateAtComposite = _reconcilePassAtComposite;

  /// Physical-pixel origin and enclosing clip contour inside the Impeller
  /// compositor pass that this [BackdropFilterLayer] actually samples from —
  /// matching `FlutterFragCoord()` inside `progressive_blur.frag`.
  (
    Offset originPx,
    _SamplingClipPx clip,
    Offset passSizePx,
    Offset wholeTexelsPx,
  ) _computePassGeometry() {
    final dpr = _devicePixelRatio;
    final filterTransform = findEnclosingImageFilterTransform(this);
    final filterChild = filterTransform?.child;
    final originInSpace = localToGlobal(Offset.zero, ancestor: filterChild);
    final passRect = findEnclosingBackdropPassRect(this);
    // Impeller allocates offscreen pass textures on whole physical pixel
    // boundaries (matching LiquidGlassRenderObject.writeScreenUniformsWith).
    final passOriginPx = passRect == null
        ? Offset.zero
        : Offset(
            (passRect.left * dpr).floorToDouble(),
            (passRect.top * dpr).floorToDouble(),
          );
    final originPx = originInSpace * dpr - passOriginPx;
    final clip = _resolveSamplingClipPx(
      dpr: dpr,
      filterTransform: filterTransform,
      filterChild: filterChild,
      passOriginPx: passOriginPx,
    );
    // The size of the pass, and how far it reaches in whole half-resolution
    // texels. With an odd size the last texel is half content and half
    // nothing, and no tap may read it. Only the size of the root pass is
    // known: an enclosing pass is sized by the engine, and there the blur
    // stays at full resolution. It also stays at full resolution while an
    // ancestor scales, rotates or skews the strip (a route being pushed back,
    // a hero zoom, a FittedBox) or filters it through a transform: the
    // half-resolution texels are laid out along the pixels of the pass, which
    // the strip then no longer follows.
    Offset passSizePx = const Offset(_kUnboundedClipPx, _kUnboundedClipPx);
    var wholeTexelsPx = passSizePx;
    if (passRect == null && filterTransform == null && _isOnlyTranslated()) {
      RenderObject? node = parent;
      while (node != null && node is! RenderView) {
        node = node.parent;
      }
      if (node is RenderView) {
        final view = node.flutterView.physicalSize;
        passSizePx = Offset(view.width, view.height);
        wholeTexelsPx = Offset(
          (view.width / 2).floorToDouble() * 2,
          (view.height / 2).floorToDouble() * 2,
        );
      }
    }
    return (originPx, clip, passSizePx, wholeTexelsPx);
  }

  /// Whether a logical pixel of this strip is a logical pixel of the view:
  /// no ancestor scales, rotates or skews it.
  bool _isOnlyTranslated() {
    final transform = getTransformTo(null);
    final origin = MatrixUtils.transformPoint(transform, Offset.zero);
    final x =
        MatrixUtils.transformPoint(transform, const Offset(1, 0)) - origin;
    final y =
        MatrixUtils.transformPoint(transform, const Offset(0, 1)) - origin;
    const tolerance = 1e-6;
    return (x.dx - 1).abs() < tolerance &&
        x.dy.abs() < tolerance &&
        y.dx.abs() < tolerance &&
        (y.dy - 1).abs() < tolerance;
  }

  /// Intersects enclosing clip ancestors inside the current backdrop pass so
  /// Gaussian blur taps never cross a sheet's top edge or rounded corners into
  /// exterior modal-barrier pixels (#619).
  _SamplingClipPx _resolveSamplingClipPx({
    required double dpr,
    required RenderTransform? filterTransform,
    required RenderObject? filterChild,
    required Offset passOriginPx,
  }) {
    double bL = 0.0;
    double bT = 0.0;
    double bR = _kUnboundedClipPx;
    double bB = _kUnboundedClipPx;

    // Fast path keeps 0 or 1 rounded clip with zero List allocation; only
    // allocate when 2+ rounded clip ancestors are nested inside the same pass.
    _RoundedClipCandidate? firstRounded;
    List<_RoundedClipCandidate>? nestedRounded;

    Rect toPassPx(RenderBox node, Rect local) {
      final transformed = MatrixUtils.transformRect(
        node.getTransformTo(filterChild),
        local,
      );
      return Rect.fromLTRB(
        transformed.left * dpr - passOriginPx.dx,
        transformed.top * dpr - passOriginPx.dy,
        transformed.right * dpr - passOriginPx.dx,
        transformed.bottom * dpr - passOriginPx.dy,
      );
    }

    void intersectBounds(Rect r) {
      if (r.left > bL) bL = r.left;
      if (r.top > bT) bT = r.top;
      if (r.right < bR) bR = r.right;
      if (r.bottom < bB) bB = r.bottom;
    }

    void recordRounded(
      RenderBox node,
      RRect localRRect, {
      required bool isSuperellipse,
    }) {
      final scaled = localRRect.scaleRadii();
      final rectPx = toPassPx(node, scaled.outerRect);
      intersectBounds(rectPx);
      final sx = scaled.width > 0 ? rectPx.width / scaled.width : dpr;
      final sy = scaled.height > 0 ? rectPx.height / scaled.height : dpr;
      final halfShortPx = math.min(rectPx.width, rectPx.height) * 0.5;
      final (tlZ, tlE) = _progressiveBlurCornerLame(
        radiusPx: math.max(scaled.tlRadiusX * sx, scaled.tlRadiusY * sy),
        halfShortPx: halfShortPx,
        isSuperellipse: isSuperellipse,
      );
      final (trZ, trE) = _progressiveBlurCornerLame(
        radiusPx: math.max(scaled.trRadiusX * sx, scaled.trRadiusY * sy),
        halfShortPx: halfShortPx,
        isSuperellipse: isSuperellipse,
      );
      final (brZ, brE) = _progressiveBlurCornerLame(
        radiusPx: math.max(scaled.brRadiusX * sx, scaled.brRadiusY * sy),
        halfShortPx: halfShortPx,
        isSuperellipse: isSuperellipse,
      );
      final (blZ, blE) = _progressiveBlurCornerLame(
        radiusPx: math.max(scaled.blRadiusX * sx, scaled.blRadiusY * sy),
        halfShortPx: halfShortPx,
        isSuperellipse: isSuperellipse,
      );
      if (tlZ > 0.5 || trZ > 0.5 || brZ > 0.5 || blZ > 0.5) {
        final cand = (
          rect: rectPx,
          zTL: tlZ,
          zTR: trZ,
          zBR: brZ,
          zBL: blZ,
          eTL: tlE,
          eTR: trE,
          eBR: brE,
          eBL: blE,
        );
        if (firstRounded == null) {
          firstRounded = cand;
        } else {
          (nestedRounded ??= <_RoundedClipCandidate>[firstRounded!]).add(cand);
        }
      }
    }

    // Skip ProgressiveBlur's own wrapper ClipRect so the opposite (sharp) edge
    // remains open to sample scrolling content just beyond a short blur strip.
    RenderObject? cursor = _skipParentClip ? parent?.parent : parent;
    bool passedThroughGlassShape = false;
    while (cursor != null && !identical(cursor, filterTransform)) {
      if (cursor is RenderLiquidGlass) {
        passedThroughGlassShape = true;
        cursor = cursor.parent;
        continue;
      }

      bool isSaveLayerClip = false;
      if (cursor is RenderBox && cursor.hasSize) {
        switch (cursor) {
          case RenderClipRSuperellipse(:final clipBehavior)
              when clipBehavior != Clip.none:
            isSaveLayerClip = clipBehavior == Clip.antiAliasWithSaveLayer;
            final clipper = cursor.clipper;
            final RRect rrect;
            if (clipper != null) {
              final rs = clipper.getClip(cursor.size);
              rrect = RRect.fromRectAndCorners(
                rs.outerRect,
                topLeft: Radius.elliptical(rs.tlRadiusX, rs.tlRadiusY),
                topRight: Radius.elliptical(rs.trRadiusX, rs.trRadiusY),
                bottomRight: Radius.elliptical(rs.brRadiusX, rs.brRadiusY),
                bottomLeft: Radius.elliptical(rs.blRadiusX, rs.blRadiusY),
              );
            } else {
              rrect = cursor.borderRadius
                  .resolve(cursor.textDirection)
                  .toRRect(Offset.zero & cursor.size);
            }
            recordRounded(cursor, rrect, isSuperellipse: true);
          case RenderClipRRect(:final clipBehavior)
              when clipBehavior != Clip.none:
            isSaveLayerClip = clipBehavior == Clip.antiAliasWithSaveLayer;
            final rrect = cursor.clipper?.getClip(cursor.size) ??
                cursor.borderRadius
                    .resolve(cursor.textDirection)
                    .toRRect(Offset.zero & cursor.size);
            recordRounded(cursor, rrect, isSuperellipse: false);
          case RenderClipRect(:final clipBehavior)
              when clipBehavior != Clip.none:
            isSaveLayerClip = clipBehavior == Clip.antiAliasWithSaveLayer;
            final local = cursor.clipper?.getClip(cursor.size) ??
                (Offset.zero & cursor.size);
            intersectBounds(toPassPx(cursor, local));
          case RenderPhysicalModel(:final clipBehavior, :final shape)
              when clipBehavior != Clip.none && shape == BoxShape.rectangle:
            isSaveLayerClip = clipBehavior == Clip.antiAliasWithSaveLayer;
            final br = cursor.borderRadius;
            if (br != null && br != BorderRadius.zero) {
              recordRounded(
                cursor,
                br.toRRect(Offset.zero & cursor.size),
                isSuperellipse: false,
              );
            } else {
              intersectBounds(toPassPx(cursor, Offset.zero & cursor.size));
            }
          default:
            break;
        }
      }

      if (isSaveLayerClip) break;
      final isBoundary = isBackdropPassBoundary(
        cursor,
        passedThroughGlassShape: passedThroughGlassShape,
      );
      if (cursor is LiquidGlassRenderObject) {
        passedThroughGlassShape = false;
      }
      if (isBoundary) break;
      cursor = cursor.parent;
    }

    final bounds = Rect.fromLTRB(bL, bT, bR, bB);
    if (nestedRounded != null) {
      return _mergeNestedRoundedClips(
        bounds: bounds,
        clips: nestedRounded!,
        direction: _direction,
      );
    }
    if (firstRounded case final c?) {
      return _SamplingClipPx(
        bounds: bounds,
        cornerRect: c.rect,
        zoneTL: c.zTL,
        zoneTR: c.zTR,
        zoneBR: c.zBR,
        zoneBL: c.zBL,
        expTL: c.eTL,
        expTR: c.eTR,
        expBR: c.eBR,
        expBL: c.eBL,
      );
    }
    return _SamplingClipPx(
      bounds: bounds,
      cornerRect: bounds,
      zoneTL: 0.0,
      zoneTR: 0.0,
      zoneBR: 0.0,
      zoneBL: 0.0,
      expTL: 2.0,
      expTR: 2.0,
      expBR: 2.0,
      expBL: 2.0,
    );
  }

  /// Checks during `addToScene` (after `flushPaint`) whether the pass-relative
  /// origin or enclosing clip contour changed — e.g. because an ancestor
  /// [LiquidGlassRenderObject] opened/closed its backdrop pass later in the
  /// same paint flush, a sheet's corner radius animated, or this strip moved
  /// relative to its pass. Returning `true` when unchanged avoids redundant
  /// repaints while idle or dragging an enclosing sheet.
  bool _reconcilePassAtComposite() {
    if (!attached || _cachedOriginPx == null || !hasSize) return true;
    final Offset currentOriginPx;
    final _SamplingClipPx currentClip;
    final Offset currentWholeTexelsPx;
    try {
      (currentOriginPx, currentClip, _, currentWholeTexelsPx) =
          _computePassGeometry();
    } catch (_) {
      return true;
    }
    if (currentOriginPx == _cachedOriginPx &&
        currentClip == _cachedClip &&
        currentWholeTexelsPx == _cachedWholeTexelsPx) {
      return true;
    }
    final binding = SchedulerBinding.instance;
    if (binding.schedulerPhase
        case SchedulerPhase.idle || SchedulerPhase.postFrameCallbacks) {
      markNeedsPaint();
    } else {
      binding.addPostFrameCallback((_) {
        if (attached) markNeedsPaint();
      });
    }
    return true;
  }

  @override
  void dispose() {
    _blur.layer = null;
    _edgeBlur.layer = null;
    _strongClip.layer = null;
    _edgeClip.layer = null;
    _cachedFilter = null;
    _cachedEdgeFilter = null;
    super.dispose();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (child == null) {
      _blur.layer = null;
      _cachedOriginPx = null;
      _cachedClip = null;
      super.paint(context, offset);
      return;
    }
    // The offset and enclosing clip contour in the Impeller backdrop pass's
    // physical coordinate space — which is what the shader's FlutterFragCoord()
    // is expressed in (root screen space when top-level, or relative to the
    // nearest enclosing BackdropFilter / own-layer glass / ShaderMask /
    // translucent Opacity / saveLayer clip / ImageFilterLayer subpass).
    final (originPx, clip, passSizePx, wholeTexelsPx) = _computePassGeometry();
    final dpr = _devicePixelRatio;
    final maxSigmaPx = _maxSigma * dpr;

    // Where the blur is strong, nothing finer than a few pixels survives it, so
    // that part is blurred at half resolution: a quarter of the pixels in both
    // passes and half the taps for the same gaussian. Towards the sharp end
    // half resolution would soften text that is still readable, so the part of
    // the strip below [_kHalfResolutionSigmaPx] keeps the full resolution. Its
    // sigma is small enough to blur both axes in a single pass, which draws
    // straight into the layer. Both parts replace what is under them and meet
    // on a pixel border. All of this relies on linear filtering of the
    // backdrop, which older Flutter versions do not offer for shader filters.
    final halfH = _halfHShader;
    final halfV = _halfVShader;
    final edge = _edgeShader;
    final wanted = ProgressiveBlur.debugHalfResolution &&
        halfH != null &&
        halfV != null &&
        edge != null &&
        probeShaderFilterQuality(_hShader) &&
        passSizePx.dx < _kUnboundedClipPx &&
        maxSigmaPx >= 2 * _kHalfResolutionSigmaPx &&
        _falloff > 0;
    final vertical = _direction == ProgressiveBlurDirection.topToBottom ||
        _direction == ProgressiveBlurDirection.bottomToTop;
    final strongFirst = _direction == ProgressiveBlurDirection.topToBottom ||
        _direction == ProgressiveBlurDirection.leftToRight;
    final extent = vertical ? size.height : size.width;
    var strongPart = Offset.zero & size;
    var edgePart = Rect.zero;
    var tooShort = false;
    if (wanted) {
      // Length of the part whose sigma is at least the threshold, ending on an
      // even pixel of the pass so that it covers whole half-resolution texels.
      final g = 1 -
          math
              .pow(_kHalfResolutionSigmaPx / maxSigmaPx, 1 / _falloff)
              .toDouble();
      final startPx = vertical ? originPx.dy : originPx.dx;
      final double length;
      if (strongFirst) {
        final endPx = ((startPx + g * extent * dpr) / 2).round() * 2.0;
        length = ((endPx - startPx) / dpr).clamp(0.0, extent);
      } else {
        final endPx = startPx + extent * dpr;
        final beginPx = ((endPx - g * extent * dpr) / 2).round() * 2.0;
        length = ((endPx - beginPx) / dpr).clamp(0.0, extent);
      }
      final cut = strongFirst ? length : extent - length;
      final before = vertical
          ? Rect.fromLTRB(0, 0, size.width, cut)
          : Rect.fromLTRB(0, 0, cut, size.height);
      final after = vertical
          ? Rect.fromLTRB(0, cut, size.width, size.height)
          : Rect.fromLTRB(cut, 0, size.width, size.height);
      strongPart = strongFirst ? before : after;
      edgePart = strongFirst ? after : before;
      // The cut lands on an even pixel, so a very short strip can leave one
      // part with nothing in it. A layer for no pixels is not worth pushing,
      // and the whole strip is then one pass as before.
      final shortest = 2 / dpr - 1e-6;
      final strongLength = vertical ? strongPart.height : strongPart.width;
      final edgeLength = vertical ? edgePart.height : edgePart.width;
      if (strongLength < shortest || edgeLength < shortest) {
        tooShort = true;
        strongPart = Offset.zero & size;
        edgePart = Rect.zero;
      }
    }
    final split = wanted && !tooShort;

    if (_cachedFilter == null ||
        _cachedSplit != split ||
        _cachedOriginPx != originPx ||
        _cachedWholeTexelsPx != wholeTexelsPx ||
        _cachedOffset != offset ||
        _cachedSize != size ||
        _cachedClip != clip) {
      final scale = split ? 0.5 : 1.0;
      final limit = split
          ? wholeTexelsPx
          : const Offset(_kUnboundedClipPx, _kUnboundedClipPx);
      // What a part reads of its first pass beyond itself: three sigma at its
      // sharp end, or more where the blur grows faster than the distance to
      // that end. A few pixels on top cover what scaling up blends in.
      Rect used(Rect part, double sigmaAtEndPx) {
        final lengthPx = (vertical ? part.height : part.width) * dpr;
        final beyond = _falloff >= 1
            ? math.max(3 * sigmaAtEndPx, 3 * maxSigmaPx - lengthPx)
            : 3 * maxSigmaPx;
        return Rect.fromLTWH(
          originPx.dx + part.left * dpr,
          originPx.dy + part.top * dpr,
          part.width * dpr,
          part.height * dpr,
        ).inflate(beyond + 6);
      }

      final active = used(strongPart, split ? _kHalfResolutionSigmaPx : 0);
      // The half-resolution shader, also where a test asks for it at full
      // resolution; otherwise the shader the blur has always used.
      final every = (split || ProgressiveBlur.debugEveryTexel) &&
          halfH != null &&
          halfV != null;
      final h = every ? halfH : _hShader;
      final v = every ? halfV : _vShader;
      _configure(h, 0, originPx, clip, scale: scale);
      _configure(v, 1, originPx, clip, scale: scale);
      if (every) {
        _configureHalfResolution(h,
            scale: scale, limit: limit, passSizePx: passSizePx, active: active);
        _configureHalfResolution(v,
            scale: scale, limit: limit, passSizePx: passSizePx, active: active);
      }
      // Separable 2-pass: horizontal (inner) then vertical (outer) = a clean
      // 2-D gaussian.
      ui.ImageFilter passes(ui.FragmentShader h, ui.FragmentShader v) =>
          ui.ImageFilter.compose(
            outer: createShaderImageFilter(
              v,
              filterQuality: ui.FilterQuality.low,
            ),
            inner: createShaderImageFilter(
              h,
              filterQuality: ui.FilterQuality.low,
            ),
          );
      var filter = passes(h, v);
      if (split) {
        // Halve the backdrop, blur it, and bring the result back to size. The
        // matrices count in this layer's coordinates and scale about the point
        // that is pixel (0, 0) of the pass, so one texel of the half-size copy
        // covers two whole pixels of the pass, as the uniforms assume.
        final zero = offset - originPx / dpr;
        // Scaled back up, the result lands one pixel to the right of and below
        // its place (the same at 1x, 2x and 3x), so it is moved back by it.
        final back = -1 / dpr;
        filter = ui.ImageFilter.compose(
          outer: ui.ImageFilter.matrix(
            (Matrix4.translationValues(zero.dx + back, zero.dy + back, 0)
                  ..scaleByDouble(2, 2, 1, 1)
                  ..translateByDouble(-zero.dx, -zero.dy, 0, 1))
                .storage,
            filterQuality: ui.FilterQuality.low,
          ),
          inner: ui.ImageFilter.compose(
            outer: filter,
            inner: ui.ImageFilter.matrix(
              (Matrix4.translationValues(zero.dx, zero.dy, 0)
                    ..scaleByDouble(0.5, 0.5, 1, 1)
                    ..translateByDouble(-zero.dx, -zero.dy, 0, 1))
                  .storage,
              filterQuality: ui.FilterQuality.low,
            ),
          ),
        );
        // Blurs both axes at once, straight into the layer, so it reads
        // nothing beyond itself.
        _configure(edge, 2, originPx, clip);
        _configureHalfResolution(
          edge,
          active: Rect.fromLTWH(
            originPx.dx + edgePart.left * dpr,
            originPx.dy + edgePart.top * dpr,
            edgePart.width * dpr,
            edgePart.height * dpr,
          ).inflate(2),
        );
        _cachedEdgeFilter = createShaderImageFilter(
          edge,
          filterQuality: ui.FilterQuality.low,
        );
      } else {
        _cachedEdgeFilter = null;
      }
      _cachedFilter = filter;
      _cachedSplit = split;
      _cachedOriginPx = originPx;
      _cachedOffset = offset;
      _cachedWholeTexelsPx = wholeTexelsPx;
      _cachedSize = size;
      _cachedClip = clip;
    }

    // The blurred copy replaces what is under it. In a layer that starts out
    // transparent (a clip with antiAliasWithSaveLayer, as modal sheets use) the
    // blur of text is translucent, and drawn over the text it left the sharp
    // glyphs visible.
    final blur = (_blur.layer ??= BackdropFilterLayer())
      ..blendMode = BlendMode.src
      ..filter = _cachedFilter;
    final edgeFilter = _cachedEdgeFilter;
    if (edgeFilter == null) {
      _strongClip.layer = null;
      _edgeClip.layer = null;
      _edgeBlur.layer = null;
      blur.backdropKey = _backdropKey;
      // `super.paint` pushes the tracking layer and paints the child.
      context.pushLayer(blur, super.paint, offset);
      return;
    }
    // Both parts have to blur the same backdrop, not one the result of the
    // other, so they always share a key.
    final key = _backdropKey ?? (_ownBackdropKey ??= BackdropKey());
    blur.backdropKey = key;
    final edgeBlur = (_edgeBlur.layer ??= BackdropFilterLayer())
      ..backdropKey = key
      ..blendMode = BlendMode.src
      ..filter = edgeFilter;
    _strongClip.layer = context.pushClipRect(
      needsCompositing,
      offset,
      strongPart,
      (context, offset) => context.pushLayer(blur, super.paint, offset),
      oldLayer: _strongClip.layer,
    );
    _edgeClip.layer = context.pushClipRect(
      needsCompositing,
      offset,
      edgePart,
      (context, offset) => context.pushLayer(edgeBlur, _paintNothing, offset),
      oldLayer: _edgeClip.layer,
    );
  }

  static void _paintNothing(PaintingContext context, Offset offset) {}

  void _configure(
    ui.FragmentShader shader,
    double axis,
    Offset originPx,
    _SamplingClipPx clip, {
    double scale = 1,
  }) {
    final dpr = _devicePixelRatio;
    // The half-resolution shader counts in texels of its input.
    final s = scale;
    shader
      ..setFloat(2, _maxSigma * dpr * s)
      ..setFloat(3, _falloff)
      ..setFloat(4, _direction._uniform)
      ..setFloat(5, axis)
      ..setFloat(6, originPx.dx * s)
      ..setFloat(7, originPx.dy * s)
      ..setFloat(8, size.width * dpr * s)
      ..setFloat(9, size.height * dpr * s)
      ..setFloat(10, clip.bounds.left * s)
      ..setFloat(11, clip.bounds.top * s)
      ..setFloat(12, clip.bounds.right * s)
      ..setFloat(13, clip.bounds.bottom * s)
      ..setFloat(14, clip.cornerRect.left * s)
      ..setFloat(15, clip.cornerRect.top * s)
      ..setFloat(16, clip.cornerRect.right * s)
      ..setFloat(17, clip.cornerRect.bottom * s)
      ..setFloat(18, clip.zoneTL * s)
      ..setFloat(19, clip.zoneTR * s)
      ..setFloat(20, clip.zoneBR * s)
      ..setFloat(21, clip.zoneBL * s)
      ..setFloat(22, clip.expTL)
      ..setFloat(23, clip.expTR)
      ..setFloat(24, clip.expBR)
      ..setFloat(25, clip.expBL);
  }

  /// What `progressive_blur_half_resolution.frag` takes on top of
  /// [_configure].
  void _configureHalfResolution(
    ui.FragmentShader shader, {
    double scale = 1,
    Offset limit = const Offset(_kUnboundedClipPx, _kUnboundedClipPx),
    Offset passSizePx = const Offset(_kUnboundedClipPx, _kUnboundedClipPx),
    Rect active = Rect.zero,
  }) {
    final s = scale;
    shader
      ..setFloat(26, active.left * s)
      ..setFloat(27, active.top * s)
      ..setFloat(28, active.right * s)
      ..setFloat(29, active.bottom * s)
      ..setFloat(30, limit.dx * s)
      ..setFloat(31, limit.dy * s)
      ..setFloat(32, s < 1 ? _kHalfResolutionVariancePx * s * s : 0)
      ..setFloat(33, s)
      ..setFloat(34, passSizePx.dx * s)
      ..setFloat(35, passSizePx.dy * s);
  }
}
// coverage:ignore-end
