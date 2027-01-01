// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file. In this package, that license is reproduced in
// THIRD_PARTY_NOTICES (section 3).

// Separable gaussian blur whose radius follows a gradient, for
// _RenderProgressiveBlur.paint in progressive_blur.dart:
//
//   - uAxis 0, then 1: the two single-axis passes. They blur a whole strip at
//     full resolution, or the strong part of a strip on a half-resolution copy
//     of the backdrop. Lengths are texels of the input, and uTexelsPerPx says
//     how many of them make a device pixel.
//   - uAxis 2: one pass at full resolution that blurs both axes at once, for
//     the sharp end of a strip whose strong part runs at half resolution.
//
// With pair taps (uPairTaps 1, used at half resolution) no tap skips a texel:
// a tap either reads one texel or sits between two and reads both, which
// takes linear filtering. A strip at full resolution keeps the taps it always
// had, up to two texels apart.
//
// The blur radius follows a gradient (strong at one edge, easing to sharp at the
// other). The bound texture is the whole backdrop (screen), so the gradient is
// normalised over the widget's own device-pixel rectangle passed from Dart.

#include <flutter/runtime_effect.glsl>
#include "gles_compat.glsl"

// Packed into 9 non-sampler uniforms (<= 12 Metal constant buffers on iOS
// 15–17 Simulators; see #719) while keeping every Dart setFloat(0..32) slot
// index unchanged.
uniform vec2 uSize;          // 0,1    bound-texture size, device px (engine)
uniform vec4 uBlurConfig;    // 2..5   maxSigma (px), falloff, direction (0..3), axis (0..2)
uniform vec4 uRegionPx;      // 6..9   regionOriginPx.xy, regionSizePx.xy (device px)
uniform vec4 uClipBoundsPx;  // 10..13 enclosing clip rect (l,t,r,b), device px
uniform vec4 uCornerRectPx;  // 14..17 enclosing rounded clip rect (l,t,r,b), device px
uniform vec4 uCornerZonePx;  // 18..21 Lamé corner zone (tl,tr,br,bl), device px
uniform vec4 uCornerExp;     // 22..25 Lamé corner exponent (tl,tr,br,bl)
uniform vec4 uResampleConfig;// 26..29 contentMaxPx.xy, sigmaLoss (texels²), texelsPerPx (1 or 0.5)
uniform vec3 uPassConfig;    // 30..32 passEndPx.xy (texels), pairTaps (1 = linear pair taps)
uniform sampler2D uTexture;  //        input (backdrop for pass 1, pass-1 out for pass 2)

#define uMaxSigma       (uBlurConfig.x)
#define uFalloff        (uBlurConfig.y)
#define uDirection      (uBlurConfig.z)
#define uAxis           (uBlurConfig.w)
#define uRegionOriginPx (uRegionPx.xy)
#define uRegionSizePx   (uRegionPx.zw)
#define uContentMaxPx   (uResampleConfig.xy)
#define uSigmaLoss      (uResampleConfig.z)
#define uTexelsPerPx    (uResampleConfig.w)
#define uPassEndPx      (uPassConfig.xy)
#define uPairTaps       (uPassConfig.z)

out vec4 fragColor;

// Taps cover ±3σ on each side. A tap reads one texel, or the two texels it
// sits between, so the taps are kMaxStride texels apart at most and no texel
// is skipped. Only a reach of more than kMaxTaps * kMaxStride texels (a sigma
// above 85 texels) widens the stride past kMaxStride.
const int kMaxTaps = 128;
const float kMaxStride = 2.0;

// Inward margin (device px) on interior clip edges and curved corners so
// anti-aliased boundary texels and bilinear filter taps never pull exterior
// backdrop colours (e.g. a modal barrier scrim or sheet drop shadow) inside.
const float kEdgeAaInsetPx = 1.5;
const float kCornerAaInsetPx = 2.5;

// How far outside the strip, in texels, the blur is still computed.
const float kOutsideMarginPx = 4.0;

// Inward edge inset along one axis for a Lamé corner of zone `z` (device px)
// and exponent `n` (2.0 = circular RRect, ~3.26 = RSuperellipse), evaluated at
// perpendicular distance `d` from the corner's orthogonal edge.
float cornerInset(float d, float z, float n) {
  float res = 0.0;
  if (z > 0.5 && d < z) {
    float v = clamp((z - d) / z, 0.0, 1.0);
    float vn = (v > 1e-5) ? pow(v, n) : 0.0;
    float rem = 1.0 - vn;
    float u = (rem > 1e-5) ? pow(rem, 1.0 / n) : 0.0;
    res = z * (1.0 - u);
  }
  return res;
}

// Smooth coverage [0, 1] inside an enclosing rounded clip's Lamé corners so
// fragments outside a ClipRSuperellipse / ClipRRect curve pass through the
// underlying backdrop untouched even when BackdropFilterLayer ignores
// non-rectangular ancestor clips on Impeller (#741).
float roundedCornerDist(float dX, float dY, float z, float n) {
  float dist = 1e4;
  if (z > 0.5 && dX < z && dY < z) {
    float u = (z - dX) / z;
    float v = (z - dY) / z;
    float un = (u > 1e-5) ? pow(u, n) : 0.0;
    float vn = (v > 1e-5) ? pow(v, n) : 0.0;
    float r = pow(max(un + vn, 1e-12), 1.0 / n);
    dist = z * (1.0 - r);
  }
  return dist;
}

float roundedClipCoverage(vec2 p) {
  float dL = p.x - uCornerRectPx.x;
  float dR = uCornerRectPx.z - p.x;
  float dT = p.y - uCornerRectPx.y;
  float dB = uCornerRectPx.w - p.y;
  float d = min(
      min(roundedCornerDist(dL, dT, uCornerZonePx.x, uCornerExp.x),
          roundedCornerDist(dR, dT, uCornerZonePx.y, uCornerExp.y)),
      min(roundedCornerDist(dR, dB, uCornerZonePx.z, uCornerExp.z),
          roundedCornerDist(dL, dB, uCornerZonePx.w, uCornerExp.w)));
  return smoothstep(-1.0, 0.0, d);
}

// The vertical pass does not read the backdrop but the result of the
// horizontal pass, and Impeller hands that over with this many transparent
// pixels around it (the default `coverage_expansion` of
// `Contents::RenderToSnapshot`). So in the vertical pass the texture is two
// pixels larger than the backdrop, and everything in it sits one pixel further
// right and down than the uniforms say.
const float kPassPadPx = 1.0;

// Where pixel (0, 0) of the pass sits in the texture. The vertical pass has
// the border above in front of it. And when the backdrop layer is clipped, the
// engine starts the half-size copy that far before the pass (it rasterises the
// copy from the layer's own origin), which shows in the size of the texture.
vec2 passOrigin() {
  vec2 origin = vec2(abs(uAxis - 1.0) < 0.5 ? kPassPadPx : 0.0);
  if (uTexelsPerPx < 1.0) {
    origin += max(uSize - 2.0 * origin - ceil(uPassEndPx), vec2(0.0));
  }
  return origin;
}

// Convert top-down pass-relative device pixels to sampling UV. Pre-3.46 GLES
// captured the backdrop y-flipped; 3.46+ stores it top-down like every other
// backend. See gles_compat.glsl.
vec2 pxToUv(vec2 px) {
  vec2 uv = (px + passOrigin()) / uSize;
#ifdef LGR_GLES_FLIP_SAMPLE_Y
  uv.y = 1.0 - uv.y;
#endif
  return uv;
}

// Most taps to either side of the fragment, per axis, when both axes are
// blurred at once: enough for three sigma of the largest sigma that is drawn
// this way (see _kHalfResolutionSigmaPx in progressive_blur.dart).
const int kMaxPairs = 7;

// Limits along x for taps on row `y`: the clip box, narrowed across the
// corners of the enclosing rounded clip.
vec2 rowLimits(float y, vec2 safeMin, vec2 safeMax, float cornerAaInset) {
  float dTop = y - uCornerRectPx.y;
  float dBot = uCornerRectPx.w - y;
  float inL = max(cornerInset(dTop, uCornerZonePx.x, uCornerExp.x),
                  cornerInset(dBot, uCornerZonePx.w, uCornerExp.w));
  float inR = max(cornerInset(dTop, uCornerZonePx.y, uCornerExp.y),
                  cornerInset(dBot, uCornerZonePx.z, uCornerExp.z));
  vec2 limits = vec2(safeMin.x, safeMax.x);
  if (inL > 0.0) {
    limits.x = max(limits.x, uCornerRectPx.x + inL + cornerAaInset);
  }
  if (inR > 0.0) {
    limits.y = min(limits.y, uCornerRectPx.z - inR - cornerAaInset);
  }
  return limits;
}

// The same along y, for taps in column `x`.
vec2 columnLimits(float x, vec2 safeMin, vec2 safeMax, float cornerAaInset) {
  float dLeft = x - uCornerRectPx.x;
  float dRight = uCornerRectPx.z - x;
  float inT = max(cornerInset(dLeft, uCornerZonePx.x, uCornerExp.x),
                  cornerInset(dRight, uCornerZonePx.y, uCornerExp.y));
  float inB = max(cornerInset(dLeft, uCornerZonePx.w, uCornerExp.w),
                  cornerInset(dRight, uCornerZonePx.z, uCornerExp.z));
  vec2 limits = vec2(safeMin.y, safeMax.y);
  if (inT > 0.0) {
    limits.x = max(limits.x, uCornerRectPx.y + inT + cornerAaInset);
  }
  if (inB > 0.0) {
    limits.y = min(limits.y, uCornerRectPx.w - inB - cornerAaInset);
  }
  return limits;
}

// The gaussian over both axes in one pass, for the small sigmas at the sharp
// end of a strip. Drawn straight into the layer, it needs no pass of its own,
// and a pass costs more than these few taps: the engine runs each one over
// the whole backdrop.
//
// Besides the fragment's own row and column, every tap reads two rows and two
// columns at once. It sits between them where linear filtering weighs them as
// the gaussian does, so the result is the gaussian over every pixel, and a
// pixel outside the limits simply drops out of its tap.
vec4 blurBothAxes(vec2 fragPx, float sigma, vec2 safeMin, vec2 safeMax,
                  float cornerAaInset, vec4 centerTap) {
  float inv2s2 = 1.0 / (2.0 * sigma * sigma);
  float pairs = min(ceil(1.5 * sigma), float(kMaxPairs));
  float g1 = exp(-inv2s2);
  float g2 = g1 * g1;
  bool corners = max(max(uCornerZonePx.x, uCornerZonePx.y),
                     max(uCornerZonePx.z, uCornerZonePx.w)) > 0.5;
  vec2 centre = floor(fragPx) + 0.5;
  // pxToUv, with its constant parts taken out of the loops.
  vec2 uvScale = 1.0 / uSize;
  vec2 uvOrigin = passOrigin() * uvScale;
#ifdef LGR_GLES_FLIP_SAMPLE_Y
  uvOrigin.y = 1.0 - uvOrigin.y;
  uvScale.y = -uvScale.y;
#endif
  // The rows this column may read. They are the same for every tap.
  vec2 rows = corners
      ? columnLimits(centre.x, safeMin, safeMax, cornerAaInset)
      : vec2(safeMin.y, safeMax.y);
  vec4 acc = vec4(0.0);
  float wsum = 0.0;
  for (int jj = 0; jj <= 2 * kMaxPairs; jj++) {
    float j = float(jj) - pairs;
    if (j > pairs) {
      break;
    }
    // Rows of this tap: the fragment's own, or two further out.
    float side = sign(j);
    float da = 2.0 * abs(j) - 1.0;
    float ya = centre.y + side * da;
    float yb = ya + side;
    float wa = exp(-da * da * inv2s2);
    float wb = exp(-(da + 1.0) * (da + 1.0) * inv2s2);
    if (j == 0.0) {
      ya = centre.y;
      yb = centre.y;
      wa = 1.0;
      wb = 0.0;
    }
    wa *= step(rows.x, ya) * step(ya, rows.y);
    wb *= step(rows.x, yb) * step(yb, rows.y);
    float wy = wa + wb;
    if (wy > 0.0) {
      float py = (ya * wa + yb * wb) / wy;
      vec2 limits = corners
          ? rowLimits(py, safeMin, safeMax, cornerAaInset)
          : vec2(safeMin.x, safeMax.x);
      float w0 = wy * step(limits.x, centre.x) * step(centre.x, limits.y);
      if (w0 > 0.0) {
        acc += texture(uTexture, uvOrigin + vec2(centre.x, py) * uvScale) * w0;
        wsum += w0;
      }
      // Columns outwards, with the multiply recurrence of the single-axis
      // passes (see below).
      float w = 1.0;
      float g = g1;
      for (int i = 1; i <= kMaxPairs; i++) {
        if (float(i) > pairs) {
          break;
        }
        float d = 2.0 * float(i) - 1.0;
        w *= g;
        g *= g2;
        float ua = w;
        w *= g;
        g *= g2;
        float ub = w;
        float pa = ua * step(centre.x + d, limits.y);
        float pb = ub * step(centre.x + d + 1.0, limits.y);
        float ma = ua * step(limits.x, centre.x - d);
        float mb = ub * step(limits.x, centre.x - d - 1.0);
        // Both sides start inside the lower and the upper limit only if the
        // fragment itself does, so each is tested against both.
        pa *= step(limits.x, centre.x + d);
        pb *= step(limits.x, centre.x + d + 1.0);
        ma *= step(centre.x - d, limits.y);
        mb *= step(centre.x - d - 1.0, limits.y);
        float wp = pa + pb;
        float wm = ma + mb;
        if (wp > 0.0) {
          float px = centre.x + d + pb / wp;
          acc += texture(uTexture, uvOrigin + vec2(px, py) * uvScale) * (wp * wy);
          wsum += wp * wy;
        }
        if (wm > 0.0) {
          float px = centre.x - d - mb / wm;
          acc += texture(uTexture, uvOrigin + vec2(px, py) * uvScale) * (wm * wy);
          wsum += wm * wy;
        }
      }
    }
  }
  return (wsum > 0.0) ? (acc / wsum) : centerTap;
}

void main() {
  // Backdrop pixels, as the uniforms count them, and the backdrop's size.
  float pad = abs(uAxis - 1.0) < 0.5 ? kPassPadPx : 0.0;
  vec2 origin = passOrigin();
  vec2 fragPx = FlutterFragCoord().xy - origin;
  vec2 passSize = uSize - origin - vec2(pad);
  // Fragments in the border repeat the edge, so that scaling the result up
  // does not blend the border in.
  fragPx = clamp(fragPx, vec2(0.5), passSize - vec2(0.5));

  // Gradient sigma from the fragment's position within the region.
  vec2 rn = clamp(
      (fragPx - uRegionOriginPx) / max(uRegionSizePx, vec2(1.0)), 0.0, 1.0);
  float g;
  if (uDirection < 0.5)      g = rn.y;        // strong TOP
  else if (uDirection < 1.5) g = 1.0 - rn.y;  // strong BOTTOM
  else if (uDirection < 2.5) g = rn.x;        // strong LEFT
  else                       g = 1.0 - rn.x;  // strong RIGHT
  float sigma = uMaxSigma * pow(max(1.0 - g, 1e-5), uFalloff);
  // The engine runs the pass over the whole backdrop, and past the strong edge
  // and the lateral ones the clamped gradient above would blur all of it at
  // full strength. Nothing out there is shown, and no tap of the strip reads it
  // (see boxMin and boxMax below), so it stays as it is. Only the texels next
  // to the edge, which scaling the result up can blend in, are still blurred.
  vec2 beyond = max(uRegionOriginPx - fragPx,
                    fragPx - uRegionOriginPx - uRegionSizePx);
  if (max(beyond.x, beyond.y) > kOutsideMarginPx) {
    sigma = 0.0;
  }
  // Hoist centre tap before the sigma branch so both paths share it and main()
  // has a single exit point (multiple returns alongside samplers can fail
  // Windows HLSL/FXC compilation; see flutter/flutter#190809).
  vec4 centerTap = texture(uTexture, clamp(pxToUv(fragPx), 0.0, 1.0));
  float clipCoverage = roundedClipCoverage(fragPx);

  if (sigma < 0.5 || clipCoverage <= 0.0) {
    fragColor = centerTap;
  } else {
    sigma = sqrt(max(sigma * sigma - uSigmaLoss, 0.0625));
    float reach = 3.0 * sigma;
    // Up to 24 texels of reach every texel gets its own tap. Past that the
    // taps move apart, up to kMaxStride texels. With pair taps each of them
    // sits between two texels and reads both, so no texel is skipped; that
    // takes linear filtering. Without pair taps they sit up to two texels
    // apart, as this blur always did at full resolution.
    bool pairs = reach > 24.0 && uPairTaps > 0.5;
    float stride = pairs ? kMaxStride : clamp(reach / 24.0, 1.0, kMaxStride);
    float taps = min(ceil(reach / stride), float(kMaxTaps));
    stride = max(stride, reach / taps); // texels between taps

    // Clamp samples to the bound texture, any enclosing ancestor clip rect,
    // and this strip's own strong and lateral edges — leaving the opposite
    // sharp edge open so scrolling content just beyond a short blur zone still
    // blends smoothly inside the same container (#619).
    vec2 regMin = uRegionOriginPx;
    vec2 regMax = uRegionOriginPx + uRegionSizePx;
    vec2 boxMin = uClipBoundsPx.xy;
    vec2 boxMax = uClipBoundsPx.zw;
    if (uDirection < 0.5) {
      boxMin = max(boxMin, regMin);
      boxMax.x = min(boxMax.x, regMax.x);
    } else if (uDirection < 1.5) {
      boxMin.x = max(boxMin.x, regMin.x);
      boxMax = min(boxMax, regMax);
    } else if (uDirection < 2.5) {
      boxMin = max(boxMin, regMin);
      boxMax.y = min(boxMax.y, regMax.y);
    } else {
      boxMin.y = max(boxMin.y, regMin.y);
      boxMax = min(boxMax, regMax);
    }

    // Also inset edges adjacent to a rounded corner even when the clip edge
    // coincides with the pass boundary (e.g. inside a sheet's BackdropFilter
    // pass), because the corner's G2 superellipse shoulder begins anti-aliasing
    // on row/column 0 across the full corner zone (#619).
    bool roundL = (uCornerZonePx.x > 0.5) || (uCornerZonePx.w > 0.5);
    bool roundT = (uCornerZonePx.x > 0.5) || (uCornerZonePx.y > 0.5);
    bool roundR = (uCornerZonePx.y > 0.5) || (uCornerZonePx.z > 0.5);
    bool roundB = (uCornerZonePx.z > 0.5) || (uCornerZonePx.w > 0.5);
    // The margins are device pixels. On the half-resolution copy a tap also
    // has to stay clear of the texel that holds the last of them.
    float half_ = 0.5 * uTexelsPerPx;
    float edgeInset = kEdgeAaInsetPx * uTexelsPerPx + (1.0 - uTexelsPerPx);
    float cornerAaInset = kCornerAaInsetPx * uTexelsPerPx + (1.0 - uTexelsPerPx);
    float aaMinX = (boxMin.x > half_ || roundL) ? edgeInset : 0.0;
    float aaMinY = (boxMin.y > half_ || roundT) ? edgeInset : 0.0;
    vec2 passEnd = min(passSize, uPassEndPx);
    float aaMaxX = (boxMax.x < passEnd.x - half_ || roundR) ? edgeInset : 0.0;
    float aaMaxY = (boxMax.y < passEnd.y - half_ || roundB) ? edgeInset : 0.0;
    vec2 safeMin = max(vec2(0.0), boxMin + vec2(aaMinX, aaMinY));
    vec2 safeMax = min(passSize, boxMax - vec2(aaMaxX, aaMaxY));
    safeMax = min(safeMax, uContentMaxPx);

    if (uAxis > 1.5) {
      vec4 blurred = blurBothAxes(fragPx, sigma, safeMin, safeMax,
                                  cornerAaInset, centerTap);
      fragColor = mix(centerTap, blurred, clipCoverage);
    } else {
      // Narrow the 1-D sample chord across the enclosing rounded clip's corners.
      // Because the separable pass is axis-aligned and rounded rectangles /
      // superellipses are convex, computing [minCoord, maxCoord] once before the
      // loop keeps both passes strictly inside the clip with zero extra inner-loop
      // math or offscreen saveLayers.
      // At half resolution, scaling the result up blends the texel next to a
      // clip edge into the last pixels inside it. A pass does not look across
      // its own axis, so such a texel would carry whatever lies outside the
      // clip; it repeats the nearest line inside instead.
      vec2 linePx = fragPx;
      if (uTexelsPerPx < 1.0) {
        vec2 lineMin = ceil(safeMin - 0.5) + 0.5;
        vec2 lineMax = floor(safeMax + 0.5) - 0.5;
        if (lineMax.x >= lineMin.x && lineMax.y >= lineMin.y) {
          linePx = clamp(fragPx, lineMin, lineMax);
        }
      }

      float minCoord;
      float maxCoord;
      float fragCoord;
      vec2 axisPx;
      if (uAxis < 0.5) {
        float dTop = linePx.y - uCornerRectPx.y;
        float dBot = uCornerRectPx.w - linePx.y;
        float inL = max(cornerInset(dTop, uCornerZonePx.x, uCornerExp.x),
                        cornerInset(dBot, uCornerZonePx.w, uCornerExp.w));
        float inR = max(cornerInset(dTop, uCornerZonePx.y, uCornerExp.y),
                        cornerInset(dBot, uCornerZonePx.z, uCornerExp.z));
        minCoord = safeMin.x;
        maxCoord = safeMax.x;
        if (inL > 0.0) {
          minCoord = max(minCoord, uCornerRectPx.x + inL + cornerAaInset);
        }
        if (inR > 0.0) {
          maxCoord = min(maxCoord, uCornerRectPx.z - inR - cornerAaInset);
        }
        fragCoord = fragPx.x;
        axisPx = vec2(1.0, 0.0);
      } else {
        float dLeft = linePx.x - uCornerRectPx.x;
        float dRight = uCornerRectPx.z - linePx.x;
        float inT = max(cornerInset(dLeft, uCornerZonePx.x, uCornerExp.x),
                        cornerInset(dRight, uCornerZonePx.y, uCornerExp.y));
        float inB = max(cornerInset(dLeft, uCornerZonePx.w, uCornerExp.w),
                        cornerInset(dRight, uCornerZonePx.z, uCornerExp.z));
        minCoord = safeMin.y;
        maxCoord = safeMax.y;
        if (inT > 0.0) {
          minCoord = max(minCoord, uCornerRectPx.y + inT + cornerAaInset);
        }
        if (inB > 0.0) {
          maxCoord = min(maxCoord, uCornerRectPx.w - inB - cornerAaInset);
        }
        fragCoord = fragPx.y;
        axisPx = vec2(0.0, 1.0);
      }

      // Phase 3A (perf): Replace per-tap exp(-d²/2σ²) with a multiply recurrence.
      //
      // The IIR Gaussian trick: given w(i) = exp(-(i*stride)² * inv2s2),
      //   g1 = exp(-stride² * inv2s2)   [ratio w(1)/w(0)]
      //   g2 = g1 * g1                  [g2 = exp(-2*stride²*inv2s2)]
      //
      // Recurrence (per iteration):
      //   w ← w * g1
      //   g1 ← g1 * g2
      //
      // Proof: after k steps, g1 = exp(-(2k+1)*stride²*inv2s2), so
      //   w = exp(-1*inv) * exp(-3*inv) * … * exp(-(2k-1)*inv)
      //     = exp(-(1+3+…+(2k-1))*inv) = exp(-k²*stride²*inv2s2) = w(k). ✓
      //
      // Two multiplies per tap vs one exp() per tap. On Mali/Adreno/Apple GPU,
      // exp() costs ~4–8× a multiply — this saves one transcendental call per tap.
      //
      // With pair taps the first tap sits half a texel off the fragment
      // (`first`), so the two sides start from their own ratio; with first = 0
      // both are the g1 above.
      float first = pairs ? 0.5 : 0.0;
      float inv2s2 = 1.0 / (2.0 * sigma * sigma);
      float g0 = exp(-stride * stride * inv2s2);
      float g2 = g0 * g0;
      float skew = exp(-2.0 * first * stride * inv2s2);
      float gp = g0 * skew;
      float gm = g0 / skew;

      // Limits for the taps. A pair tap must not mix in a texel beyond a limit:
      // the limits become whole texels (those whose centre is inside), the read
      // is clamped to half a texel inside them, and the tap loses `fade` of its
      // weight per texel the clamp moved it. A pair tap right on a limit so
      // reads the one texel inside and counts half. A single tap outside the
      // limits is dropped (clamping would smear the edge pixel).
      float lo = minCoord;
      float hi = maxCoord;
      float inset = 0.0;
      float fade = 1e4;
      if (pairs) {
        lo = ceil(minCoord - 0.5);
        hi = floor(maxCoord + 0.5);
        inset = 0.5;
        fade = 1.0;
        if (uTexelsPerPx < 1.0) {
          // One texel alone is half of what was a pair of pixel pairs, and a
          // fine pattern can put all of its contrast between the two. A tap on
          // a limit reads the first whole pair inside instead, at half weight.
          inset = 1.0;
          fade = 0.5;
        }
      }
      float tapMin = lo + inset;
      float tapMax = hi - inset;
      if (tapMax < tapMin) {
        taps = 0.0; // nothing inside the limits: keep the centre tap
        fade = 1e4;
        tapMin = -1e4;
        tapMax = -1e4;
      }
      vec2 uvStep = axisPx / uSize;
  #ifdef LGR_GLES_FLIP_SAMPLE_Y
      uvStep.y = -uvStep.y;
  #endif
      vec2 uvBase = pxToUv(linePx * (vec2(1.0) - axisPx));


      // Exclude the centre tap when the fragment itself lies in the narrow AA
      // fringe outside the limits so interior taps fill the fringe cleanly
      // (falling back to centerTap only if no tap reaches the interior).
      float c0 = fragCoord + first;
      float t0 = clamp(c0, tapMin, tapMax);
      vec4 acc;
      float wsum;
      if (pairs) {
        float ic = clamp(1.0 - abs(c0 - t0) * fade, 0.0, 1.0);
        acc = texture(uTexture, uvBase + uvStep * t0) * ic;
        wsum = ic;
        float wp = 1.0; // multiplied by its ratio at the top of every iteration
        float wm = 1.0;
        for (int i = 1; i <= kMaxTaps; i++) {
          if (float(i) > taps) {
            break;
          }
          float d = float(i) * stride; // texels between this tap and the first
          wp *= gp;
          wm *= gm;
          gp *= g2;
          gm *= g2;
          float cp = c0 + d;
          float cm = c0 - d;
          float tp = clamp(cp, tapMin, tapMax);
          float tm = clamp(cm, tapMin, tapMax);
          float ip = wp * clamp(1.0 - abs(cp - tp) * fade, 0.0, 1.0);
          float im = wm * clamp(1.0 - abs(cm - tm) * fade, 0.0, 1.0);
          acc += texture(uTexture, uvBase + uvStep * tp) * ip;
          acc += texture(uTexture, uvBase + uvStep * tm) * im;
          wsum += ip + im;
        }
      } else {
        // One texel per tap, and a tap outside the limits is dropped. The
        // work per tap counts about as much as the read itself, so this loop
        // does without what the pair taps need.
        float ic = step(tapMin, c0) * step(c0, tapMax);
        vec4 centre = centerTap;
        if (uTexelsPerPx < 1.0) {
          centre = texture(uTexture, uvBase + uvStep * c0);
        }
        acc = centre * ic;
        wsum = ic;
        float w = 1.0;
        float g1 = g0;
        for (int i = 1; i <= kMaxTaps; i++) {
          if (float(i) > taps) {
            break;
          }
          float d = float(i) * stride;
          w *= g1;
          g1 *= g2;
          float cp = c0 + d;
          float cm = c0 - d;
          float ip = w * step(tapMin, cp) * step(cp, tapMax);
          float im = w * step(tapMin, cm) * step(cm, tapMax);
          acc += texture(uTexture, uvBase + uvStep * cp) * ip;
          acc += texture(uTexture, uvBase + uvStep * cm) * im;
          wsum += ip + im;
        }
      }

      // No tap inside the limits: the fragment lies outside the clip, further
      // from it than the blur reaches, and keeps its own colour. At half
      // resolution, scaling up blends such a texel into the pixels just inside
      // the clip, so a texel that close takes the nearest colour inside instead.
      vec4 alone = centerTap;
      if (uTexelsPerPx < 1.0 && abs(c0 - t0) <= 3.0) {
        alone = texture(uTexture, uvBase + uvStep * t0);
      }
      vec4 blurred = (wsum > 0.0) ? (acc / wsum) : alone;
      fragColor = mix(centerTap, blurred, clipCoverage);
    }
  }
}
