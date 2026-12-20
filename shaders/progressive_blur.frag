// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file. In this package, that license is reproduced in
// THIRD_PARTY_NOTICES (section 3).

// Originally: Separable Gaussian blur with 97 taps and per-tap exp() calls.
// Modifications (2026):
//   - Reduced taps from 97 to 49 (kHalf = 24), halving texture fetch bandwidth.
//   - Replaced transcendental exp() with incremental IIR Gaussian multiply recurrence.
//   - Taps at most 2 device px apart (never further apart than before), with
//     as many taps as 3σ needs (up to kMaxTaps per side), so large blurs no
//     longer show a grid.
//
// One axis of a SEPARABLE gaussian, used twice (horizontal then vertical) via
// ImageFilter.compose to build a full, clean 2-D gaussian in O(σ) work per pass
// instead of the O(σ²) a single-pass disk needs (a disk either streaks with too
// few taps or turns to noise with importance sampling — this avoids both).
//
// The blur radius follows a gradient (strong at one edge, easing to sharp at the
// other). The bound texture is the whole backdrop (screen), so the gradient is
// normalised over the widget's own device-pixel rectangle passed from Dart.

#include <flutter/runtime_effect.glsl>
#include "gles_compat.glsl"

uniform vec2 uSize;          // 0,1    bound-texture size, device px (engine)
uniform float uMaxSigma;     // 2      sigma at the strong edge, device px
uniform float uFalloff;      // 3      gradient gamma
uniform float uDirection;    // 4      strong edge: 0 top,1 bottom,2 left,3 right
uniform float uAxis;         // 5      blur axis: 0 = X (horizontal), 1 = Y (vertical)
uniform vec2 uRegionOriginPx;// 6,7    region top-left, device px
uniform vec2 uRegionSizePx;  // 8,9    region size, device px
uniform vec4 uClipBoundsPx;  // 10..13 enclosing clip rect (l,t,r,b), device px
uniform vec4 uCornerRectPx;  // 14..17 enclosing rounded clip rect (l,t,r,b), device px
uniform vec4 uCornerZonePx;  // 18..21 Lamé corner zone (tl,tr,br,bl), device px
uniform vec4 uCornerExp;     // 22..25 Lamé corner exponent (tl,tr,br,bl)
uniform sampler2D uTexture;  //        input (backdrop for pass 1, pass-1 out for pass 2)

out vec4 fragColor;

// Taps cover ±3σ on each side. A stride of several pixels skips texels, and
// fine detail such as text and 1 px rules shows through as faint repeated
// copies near the strong edge (https://github.com/flutter/flutter/issues/197664).
// The stride starts from 3σ / 24 (24 taps per side) and is capped at
// kMaxStride device px, with as many taps as 3σ then needs, up to kMaxTaps.
// Small sigmas near the sharp edge keep their stride below kMaxStride, so text
// that comes back into focus there isn't sampled any coarser. Only sigmas
// above kMaxTaps * kMaxStride / 3 device px (85 px, for example maxSigma 28 on
// a 3x screen) widen the stride past kMaxStride again.
const int kMaxTaps = 128;
const float kMaxStride = 2.0;

// Inward margin (device px) on interior clip edges and curved corners so
// anti-aliased boundary texels and bilinear filter taps never pull exterior
// backdrop colours (e.g. a modal barrier scrim or sheet drop shadow) inside.
const float kEdgeAaInsetPx = 1.5;
const float kCornerAaInsetPx = 2.5;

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

// The vertical pass does not read the backdrop but the result of the
// horizontal pass, and Impeller hands that over with this many transparent
// pixels around it (the default `coverage_expansion` of
// `Contents::RenderToSnapshot`). So in the vertical pass the texture is two
// pixels larger than the backdrop, and everything in it sits one pixel further
// right and down than the uniforms say.
const float kPassPadPx = 1.0;

// Convert top-down pass-relative device pixels to sampling UV. Pre-3.46 GLES
// captured the backdrop y-flipped; 3.46+ stores it top-down like every other
// backend. See gles_compat.glsl.
vec2 pxToUv(vec2 px) {
  vec2 uv = (px + vec2(uAxis < 0.5 ? 0.0 : kPassPadPx)) / uSize;
#ifdef LGR_GLES_FLIP_SAMPLE_Y
  uv.y = 1.0 - uv.y;
#endif
  return uv;
}

void main() {
  // Backdrop pixels, as the uniforms count them, and the backdrop's size.
  float pad = uAxis < 0.5 ? 0.0 : kPassPadPx;
  vec2 fragPx = FlutterFragCoord().xy - vec2(pad);
  vec2 passSize = uSize - vec2(2.0 * pad);

  // Gradient sigma from the fragment's position within the region.
  vec2 rn = clamp(
      (fragPx - uRegionOriginPx) / max(uRegionSizePx, vec2(1.0)), 0.0, 1.0);
  float g;
  if (uDirection < 0.5)      g = rn.y;        // strong TOP
  else if (uDirection < 1.5) g = 1.0 - rn.y;  // strong BOTTOM
  else if (uDirection < 2.5) g = rn.x;        // strong LEFT
  else                       g = 1.0 - rn.x;  // strong RIGHT
  float sigma = uMaxSigma * pow(max(1.0 - g, 1e-5), uFalloff);

  // Hoist centre tap before the sigma branch so both paths share it and main()
  // has a single exit point (multiple returns alongside samplers can fail
  // Windows HLSL/FXC compilation; see flutter/flutter#190809).
  vec4 centerTap = texture(uTexture, clamp(pxToUv(fragPx), 0.0, 1.0));

  if (sigma < 0.5) {
    fragColor = centerTap;
  } else {
    float reach = 3.0 * sigma;
    float stride = clamp(reach / 24.0, 1.0, kMaxStride);
    float taps = min(ceil(reach / stride), float(kMaxTaps));
    stride = max(1.0, reach / taps); // device px between taps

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
    float aaMinX = (boxMin.x > 0.5 || roundL) ? kEdgeAaInsetPx : 0.0;
    float aaMinY = (boxMin.y > 0.5 || roundT) ? kEdgeAaInsetPx : 0.0;
    float aaMaxX = (boxMax.x < passSize.x - 0.5 || roundR) ? kEdgeAaInsetPx : 0.0;
    float aaMaxY = (boxMax.y < passSize.y - 0.5 || roundB) ? kEdgeAaInsetPx : 0.0;
    vec2 safeMin = max(vec2(0.0), boxMin + vec2(aaMinX, aaMinY));
    vec2 safeMax = min(passSize, boxMax - vec2(aaMaxX, aaMaxY));

    // Narrow the 1-D sample chord across the enclosing rounded clip's corners.
    // Because the separable pass is axis-aligned and rounded rectangles /
    // superellipses are convex, computing [minCoord, maxCoord] once before the
    // loop keeps both passes strictly inside the clip with zero extra inner-loop
    // math or offscreen saveLayers.
    float minCoord;
    float maxCoord;
    float fragCoord;
    vec2 axisPx;
    if (uAxis < 0.5) {
      float dTop = fragPx.y - uCornerRectPx.y;
      float dBot = uCornerRectPx.w - fragPx.y;
      float inL = max(cornerInset(dTop, uCornerZonePx.x, uCornerExp.x),
                      cornerInset(dBot, uCornerZonePx.w, uCornerExp.w));
      float inR = max(cornerInset(dTop, uCornerZonePx.y, uCornerExp.y),
                      cornerInset(dBot, uCornerZonePx.z, uCornerExp.z));
      minCoord = safeMin.x;
      maxCoord = safeMax.x;
      if (inL > 0.0) {
        minCoord = max(minCoord, uCornerRectPx.x + inL + kCornerAaInsetPx);
      }
      if (inR > 0.0) {
        maxCoord = min(maxCoord, uCornerRectPx.z - inR - kCornerAaInsetPx);
      }
      fragCoord = fragPx.x;
      axisPx = vec2(1.0, 0.0);
    } else {
      float dLeft = fragPx.x - uCornerRectPx.x;
      float dRight = uCornerRectPx.z - fragPx.x;
      float inT = max(cornerInset(dLeft, uCornerZonePx.x, uCornerExp.x),
                      cornerInset(dRight, uCornerZonePx.y, uCornerExp.y));
      float inB = max(cornerInset(dLeft, uCornerZonePx.w, uCornerExp.w),
                      cornerInset(dRight, uCornerZonePx.z, uCornerExp.z));
      minCoord = safeMin.y;
      maxCoord = safeMax.y;
      if (inT > 0.0) {
        minCoord = max(minCoord, uCornerRectPx.y + inT + kCornerAaInsetPx);
      }
      if (inB > 0.0) {
        maxCoord = min(maxCoord, uCornerRectPx.w - inB - kCornerAaInsetPx);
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
    float inv2s2 = 1.0 / (2.0 * sigma * sigma);
    float g1 = exp(-stride * stride * inv2s2);
    float g2 = g1 * g1;

    // Exclude centre tap when the fragment itself lies in the narrow AA fringe
    // outside [minCoord, maxCoord] so interior taps fill the fringe cleanly
    // (falling back to centerTap only if no tap reaches the interior).
    float ic = step(minCoord, fragCoord) * step(fragCoord, maxCoord);
    vec4 acc = centerTap * ic;
    float wsum = ic;
    float w = 1.0; // will be multiplied by g1 at top of first iteration
    for (int i = 1; i <= kMaxTaps; i++) {
      if (float(i) > taps) {
        break;
      }
      float d = float(i) * stride;    // device px offset
      w *= g1;                        // w = exp(-(i*stride)² * inv2s2) ✓
      g1 *= g2;                       // advance g1 for next iteration
      float cp = fragCoord + d;
      float cm = fragCoord - d;
      // Discard out-of-bounds taps (clamping would smear the edge pixel).
      float ip = step(minCoord, cp) * step(cp, maxCoord);
      float im = step(minCoord, cm) * step(cm, maxCoord);
      vec2 pp = fragPx + axisPx * d;
      vec2 pm = fragPx - axisPx * d;
      acc += texture(uTexture, clamp(pxToUv(pp), 0.0, 1.0)) * (w * ip);
      acc += texture(uTexture, clamp(pxToUv(pm), 0.0, 1.0)) * (w * im);
      wsum += w * ip + w * im;
    }

    fragColor = (wsum > 0.0) ? (acc / wsum) : centerTap;
  }
}
