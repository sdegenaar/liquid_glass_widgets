// Copyright 2025, Tim Lehmann for whynotmake.it
// Copyright 2026, Sebastian Degenaar for pixel-innovations.com (liquid_glass_widgets)
//
// SPDX-License-Identifier: MIT
//
// Originally: Final render pass reading displacement texture; basic refraction
// Modifications (2026):
//   - Migrated to V1 surface normal encoding (displacement_encoding.glsl V1).
//   - Added chromatic aberration pass (RGB channel split on refraction vector).
//   - Added Rec. 709 saturation control (applySaturation).
//   - Added iOS 26-style luminosity-preserving tint (applyGlassColor).
//   - Added meniscus darkening (VQ5) for physical glass depth.
//   - Switched from mediump to highp to eliminate colour banding on mobile.
//   - Expanded from ~62 lines to full multi-pass pipeline (~487 lines).
//   - Uniform layout migrated to explicit layout(location) slots for Impeller.
//   - Added the iOS 27 material: hairline outline and rim light (uRimConfig),
//     paraxial lens (uLensModel) and the frost read from interleaved rows
//     (uFrost).
//
// Final rendering pass for liquid glass with pre-computed geometry.
// Reads surface normal data from the geometry texture (V1 encoding) and applies
// the liquid glass effect: refraction, chromatic aberration, tint, and edge lighting.
//
// Geometry texture layout (displacement_encoding.glsl):
//   R: normal.x  [-1, 1] → [0, 1]
//   G: normal.y  [-1, 1] → [0, 1]
//   B: height    normalized to thickness
//   A: foreground alpha (SDF AA)

#version 460 core
precision highp float; // mediump causes colour banding (10-bit mantissa on mobile)

#define DEBUG_GEOMETRY 0

#include <flutter/runtime_effect.glsl>
#include "displacement_encoding.glsl"
#include "gles_compat.glsl"
#include "hairline.glsl"
#include "render.glsl"

// Uniform layout (62 floats, slots 0..61):
//   0..1    uSize (vec2) — physical-pixel size of the backdrop capture
//   2..61   uParams[15] (vec4[15]) — packed 60-float parameter block so Metal
//           binds only 2 constant buffers total (well under the 14-buffer limit
//           on iOS 15–17 Simulators; see #719). Indexed strictly with
//           compile-time integer literals [0]..[14] for full Impeller / SkSL /
//           SPIR-V / GLES compatibility, preserving every Dart setFloat(0..61)
//           slot index verbatim:
//   2..3    uParams[0].xy         uGeometryOffset (matte top-left, physical px)
//   4..5    uParams[0].zw         uGeometrySize (matte size, physical px)
//   6..9    uParams[1]            uGlassColor (straight RGBA)
//   10..13  uParams[2]            uOpticalProps (refractiveIndex, chromaticAberration, thickness, refractScale)
//   14..16  uParams[3].xyz        uLightConfig (lightIntensity, ambientStrength, saturation)
//   17..18  uParams[3].w, [4].x   uLightDirection (cos, -sin)
//   19..21  uParams[4].yzw        uWhiten, uWhitenGated, uPinchStrength
//   22..25  uParams[5]            uBackgroundFallback (straight RGBA; a == 0 disables)
//   26..27  uParams[6].xy         uCaptureOffset (capture-path fragCoord shift, physical px)
//   28..31  uParams[6].zw, [7].xy uEdgeConfig (ambientRim, fresnelStrength, dprScale, edgeAbsorption)
//   32..33  uParams[7].zw         uPlatformViewMode (0 fallback, 1 passthrough), uBodyMode (0 adaptive, 1 clear)
//   34..36  uParams[8].xyz        uTouchPosition (physical px), uTouchIntensity [0..1]
//   37..39  uParams[8].w, [9].xy  uRimConfig (rimShade, rimLight, rimShadeEnds)
//   40      uParams[9].z          uLensModel (0 spherical, 1 paraxial)
//   41..44  uParams[9].w, [10].xyz uFrost (frostOpacity, frostClamp, ghostSigma, blurWeight)
//   45      uParams[10].w         uBodyShade
//   46..49  uParams[11]           uNativeLens (displacement, bevel, ovalization, on)
//   50..53  uParams[12]           uNativeAberration (aberration, band, hardwareBilinear, unused)
//   54..57  uParams[13]           uFace (faceBlack, faceWhite, faceMaxLuma, faceFillAlpha)
//   58..61  uParams[14]           uFaceExtra (faceChroma, bleedStrength, bleedSign, lumaBracketTint)
uniform vec2 uSize;
uniform vec4 uParams[15];

#define uGeometryOffset     (uParams[0].xy)
#define uGeometrySize       (uParams[0].zw)
#define uGlassColor         (uParams[1])
#define uOpticalProps       (uParams[2])
#define uLightConfig        (uParams[3].xyz)
#define uLightDirection     vec2(uParams[3].w, uParams[4].x)
#define uWhiten             (uParams[4].y)
#define uWhitenGated        (uParams[4].z)
#define uPinchStrength      (uParams[4].w)
#define uBackgroundFallback (uParams[5])
#define uCaptureOffset      (uParams[6].xy)
#define uEdgeConfig         vec4(uParams[6].zw, uParams[7].xy)
#define uPlatformViewMode   (uParams[7].z)
#define uBodyMode           (uParams[7].w)
#define uTouchPosition      (uParams[8].xy)
#define uTouchIntensity     (uParams[8].z)
#define uRimConfig          vec3(uParams[8].w, uParams[9].xy)
#define uLensModel          (uParams[9].z)
#define uFrost              vec4(uParams[9].w, uParams[10].xyz)
#define uBodyShade          (uParams[10].w)
#define uNativeLens         (uParams[11])
#define uNativeAberration   (uParams[12])
#define uFace               (uParams[13])
#define uFaceExtra          (uParams[14])

uniform sampler2D uBackgroundTexture;
uniform sampler2D uGeometryTexture;

layout(location = 0) out vec4 fragColor;

// ── Manual Bilinear Filtering ─────────────────────────────────────────────
// Impeller's implicit BackdropFilterLayer sampler is bound to the
// FragmentShader as Nearest-Neighbor with no Dart API to override it.
// Tracked as:
//   Flutter Issue #139887 — original bug report (NN aliasing on backdrop)
//   Flutter Issue #188365 — feature request to expose FilterQuality on
//                           BackdropFilterLayer (filed during 0.18.2 work)
// Once #188365 is resolved, this entire function can be replaced with a
// single texture() call and the physTexSize/invTexSize derivation removed.
//
// On-screen bilinear is lost without this workaround, which means continuous
// sub-pixel UV shifts (pinch lens, refraction) snap to integer texels and
// produce stair-step aliasing on high-contrast background edges.
//
// This function replaces all uBackgroundTexture lookups with 4 Nearest-Neighbor
// fetches and a standard bilinear mix, restoring perfectly smooth sub-pixel
// sampling at the cost of 3 additional cache-hot reads per invocation.
//
// NOTE: uGeometryTexture is intentionally excluded — it is a pre-rasterized
// SDF picture whose texels are pixel-aligned by construction. Bilinear
// filtering it would soften the SDF alpha channel and degrade anti-aliasing.
//
// Windows/SkSL: texture() with literal-computed UVs is legal in glslang
// SPIR-V path; floor(), fract(), and vec2 arithmetic are all universally
// supported. This function introduces no new platform compatibility issues.
vec4 textureBilinear(vec2 uv, vec2 size, vec2 invSize) {
    vec4 bg;
    if (uNativeAberration.z > 0.5) {
        // Hardware bilinear filtering (Flutter >=3.50 ImageFilter.shader
        // filterQuality: FilterQuality.low, or capture setImageSampler):
        // uniform branch reduces 4 manual taps to 1 hardware fetch.
        bg = texture(uBackgroundTexture, uv);
    } else {
        vec2 px = uv * size - 0.5;
        vec2 f = fract(px);
        vec2 p0 = floor(px);
        vec2 p1 = p0 + vec2(1.0, 0.0);
        vec2 p2 = p0 + vec2(0.0, 1.0);
        vec2 p3 = p0 + vec2(1.0, 1.0);

        vec4 c0 = texture(uBackgroundTexture, (p0 + 0.5) * invSize);
        vec4 c1 = texture(uBackgroundTexture, (p1 + 0.5) * invSize);
        vec4 c2 = texture(uBackgroundTexture, (p2 + 0.5) * invSize);
        vec4 c3 = texture(uBackgroundTexture, (p3 + 0.5) * invSize);

        vec4 cTop = mix(c0, c1, f.x);
        vec4 cBot = mix(c2, c3, f.x);
        bg = mix(cTop, cBot, f.y);
    }

    // Composite the (premultiplied) backdrop sample OVER the fallback colour.
    // Where the engine couldn't capture a backdrop (a PlatformView past the bar
    // → transparent black, bg.a ≈ 0) this yields the fallback; where the
    // backdrop is real (bg.a ≈ 1) it is left untouched. uBackgroundFallback is
    // straight RGBA, so premultiply it by its own alpha before the over.
    //
    // Phase 3B (perf): The alpha check is a uniform — coherent across the entire
    // draw call — so the GPU branch predictor takes it for free. In the common
    // case (no PlatformView / platformViewFallbackColor not set) this skips 4
    // MADs and a 2× MAD per sample point.
    if (uBackgroundFallback.a > 0.0) {
        bg.rgb += uBackgroundFallback.rgb * uBackgroundFallback.a * (1.0 - bg.a);
        bg.a += uBackgroundFallback.a * (1.0 - bg.a);
    }
    return bg;
}

// Nearest texel at pixel [p] (pass-relative, whole pixels) as straight RGB.
vec3 texelAt(vec2 p, vec2 invSize) {
    vec2 uv = (p + 0.5) * invSize;
    #ifdef LGR_GLES_FLIP_SAMPLE_Y
        uv.y = 1.0 - uv.y;
    #endif
    vec4 c = texture(uBackgroundTexture, uv);
    return c.a > 0.001 ? c.rgb / c.a : c.rgb;
}

// Bilinearly samples only even physical rows (so exterior lookups never hit an
// adjacent glass widget's odd-row FrostRows blur) with continuous horizontal
// filtering and linear interpolation across the two bracketing even rows (#718).
vec3 outerTexelEvenRows(vec2 pos, vec2 maxTexPx, vec2 invSize) {
    vec2 cp = clamp(pos, vec2(0.5), maxTexPx);
    float y0 = max(0.0, floor((cp.y - 0.5) * 0.5) * 2.0);
    float y1 = min(y0 + 2.0, floor(maxTexPx.y * 0.5) * 2.0);
    float ty = clamp((cp.y - (y0 + 0.5)) * 0.5, 0.0, 1.0);
    if (uNativeAberration.z > 0.5) {
        // Hardware bilinear at exact even-row centers (y + 0.5): 0% vertical
        // bleed from odd rows, smooth hardware linear filtering along X.
        vec2 uv0 = vec2(cp.x, y0 + 0.5) * invSize;
        vec2 uv1 = vec2(cp.x, y1 + 0.5) * invSize;
        #ifdef LGR_GLES_FLIP_SAMPLE_Y
            uv0.y = 1.0 - uv0.y;
            uv1.y = 1.0 - uv1.y;
        #endif
        vec4 s0 = texture(uBackgroundTexture, uv0);
        vec4 s1 = texture(uBackgroundTexture, uv1);
        vec3 c0 = s0.a > 0.001 ? s0.rgb / s0.a : s0.rgb;
        vec3 c1 = s1.a > 0.001 ? s1.rgb / s1.a : s1.rgb;
        return mix(c0, c1, ty);
    }
    float sx = cp.x - 0.5;
    float x0 = max(0.0, floor(sx));
    float x1 = min(x0 + 1.0, floor(maxTexPx.x));
    float tx = fract(sx);
    vec3 r0 = mix(texelAt(vec2(x0, y0), invSize),
                  texelAt(vec2(x1, y0), invSize), tx);
    vec3 r1 = mix(texelAt(vec2(x0, y1), invSize),
                  texelAt(vec2(x1, y1), invSize), tx);
    return mix(r0, r1, ty);
}

// Accumulates one luminance-weighted ghost tap into [acc] / [wsum].
void accumGhostTap(
    vec2 pos,
    float wSpatial,
    float slope,
    vec2 invSize,
    inout vec3 acc,
    inout float wsum
) {
    vec3 c = texelAt(pos, invSize);
    float w = wSpatial * (1.0 + slope * dot(c, LUMA_WEIGHTS));
    acc += w * c;
    wsum += w;
}

// The frost at [p], a pass-relative position in physical px, with the cloud
// read at [q] (kept a few px inside the shape, where the cloud rows are).
//
// When uFrost.x >= 1.0 (full-shape frost — Pass 1b skips FrostRows so every
// physical row holds the blurred cloud): flat interior reads 1 full-res texel
// at [q], and curved bevel pixels read 4-tap manual bilinear at [pCloud]
// (refracted inward and clamped inside Pass 1b's blur clip).
//
// Otherwise (interleaved odd/even rows):
// Ghost: a Gaussian of uFrost.z px over the sharp (even) rows around p,
// each texel weighted by its luminance (uFrost.w, blurWeight).
// Cloud: the two odd rows either side of q, which hold the blur pass's
// output. The ghost is held within frostClamp of the cloud on one side, then
// the cloud is laid over it at frostOpacity:
//   frost = op * cloud + (1 - op) * max(ghost, cloud - clamp)   (clamp > 0)
//   frost = op * cloud + (1 - op) * min(ghost, cloud - clamp)   (clamp < 0)
vec3 frostAt(vec2 p, vec2 q, vec2 pCloud, vec2 invSize, bool flatInterior) {
    // Full-opacity cloud (uFrost.x >= 1.0) hides the ghost completely, and
    // Pass 1b blurred the full shape without FrostRows odd-row clipping.
    // uFrost.x is uniform, so the whole draw takes the same branch.
    if (uFrost.x >= 1.0) {
        if (flatInterior) {
            return texelAt(floor(q), invSize);
        }
        if (uNativeAberration.z > 0.5) {
            vec2 uv = pCloud * invSize;
            #ifdef LGR_GLES_FLIP_SAMPLE_Y
                uv.y = 1.0 - uv.y;
            #endif
            vec4 c = texture(uBackgroundTexture, uv);
            return c.a > 0.001 ? c.rgb / c.a : c.rgb;
        }
        vec2 sp = pCloud - 0.5;
        vec2 f = fract(sp);
        vec2 p0 = floor(sp);
        vec3 c0 = texelAt(p0, invSize);
        vec3 c1 = texelAt(p0 + vec2(1.0, 0.0), invSize);
        vec3 c2 = texelAt(p0 + vec2(0.0, 1.0), invSize);
        vec3 c3 = texelAt(p0 + vec2(1.0, 1.0), invSize);
        return mix(mix(c0, c1, f.x), mix(c2, c3, f.x), f.y);
    }

    vec2 qb = floor(q);
    float ya = qb.y - mod(qb.y + 1.0, 2.0); // odd row at or above q
    float t = clamp((q.y - (ya + 0.5)) * 0.5, 0.0, 1.0);
    vec3 cloud = mix(texelAt(vec2(qb.x, ya), invSize),
                     texelAt(vec2(qb.x, ya + 2.0), invSize), t);
    if (!flatInterior && uFace.y > uFace.x && uRimConfig.x > 0.001) {
        // CoreAnimation glassBackground blurs the already-refracted backdrop,
        // so inside the curved bevel the 8 pt cloud carries ~50% refracted
        // interior cloud alongside ~50% local edge cloud. Preserving local
        // exterior chroma (when localCloud is more chromatic than refrCloud)
        // reproduces silky 2D-Gaussian rim color bleed from nearby vivid cards
        // without unblurred point-tap radial spokes or extra texture fetches.
        vec3 localCloud = cloud;
        vec2 pb = floor(pCloud);
        float yp = pb.y - mod(pb.y + 1.0, 2.0);
        float tp = clamp((pCloud.y - (yp + 0.5)) * 0.5, 0.0, 1.0);
        vec3 refrCloud = mix(texelAt(vec2(pb.x, yp), invSize),
                             texelAt(vec2(pb.x, yp + 2.0), invSize), tp);
        cloud = mix(localCloud, refrCloud, 0.50);
        vec3 localChroma = localCloud - vec3(dot(localCloud, LUMA_WEIGHTS));
        float localC = max(max(localCloud.r, localCloud.g), localCloud.b)
                     - min(min(localCloud.r, localCloud.g), localCloud.b);
        float refrC  = max(max(refrCloud.r, refrCloud.g), refrCloud.b)
                     - min(min(refrCloud.r, refrCloud.g), refrCloud.b);
        float extChromaBoost = clamp((localC - refrC) * 4.0, 0.0, 1.0);
        cloud = clamp(cloud + localChroma * (1.05 * extChromaBoost), 0.0, 1.0);
    }

    float sigma = max(uFrost.z, 0.3);
    vec2 base = floor(p);
    // Each texel also weighs by its luminance, white uFrost.w times as much
    // as black: below 1 dark detail dominates the ghost.
    float inv2s2 = 1.0 / (2.0 * sigma * sigma);
    float slope = uFrost.w - 1.0;
    vec3 acc = vec3(0.0);
    float wsum = 0.0;

    // Centre-seeded Gaussian IIR weights along X: mathematically identical to
    // calling exp(-dx*dx*inv2s2) per column, but uses 3 exp() calls instead of
    // 9 and avoids fp32 underflow at small sigma because |d0| <= 0.5.
    float d0 = base.x + 0.5 - p.x;
    float e1 = exp(-inv2s2);
    float ex = exp(-2.0 * d0 * inv2s2);
    float rPos = e1 * ex;
    float rNeg = e1 / ex;
    float w4 = exp(-d0 * d0 * inv2s2);

    if (uFrost.z <= 0.3) {
        // At the floor sigma of 0.3 px only the three columns around p on
        // the two even rows either side of it carry weight: every other tap
        // weighs under 4e-6 of the centre, so these 6 taps come out within
        // 0.03/255 of all 45, with the luminance weighting at its extremes
        // (frost_ghost_taps_test.dart). That is the sigma whenever the blur
        // runs as its own pass or is 0. uFrost.z is uniform.
        float cy = base.y - mod(base.y, 2.0);
        float wx[9];
        wx[3] = w4 * rNeg;
        wx[4] = w4;
        wx[5] = w4 * rPos;
        for (int j = 0; j <= 1; j++) {
            float y = cy + 2.0 * float(j);
            float dy = y + 0.5 - p.y;
            float wy = exp(-dy * dy * inv2s2);
            for (int i = 3; i <= 5; i++) {
                float x = base.x + float(i - 4);
                vec3 c = texelAt(vec2(x, y), invSize);
                float w = wy * wx[i] * (1.0 + slope * dot(c, LUMA_WEIGHTS));
                acc += w * c;
                wsum += w;
            }
        }
    } else {
        // Fill all 9 horizontal weights via IIR recurrence (0 extra exp()).
        float qx = e1 * e1;
        float wx4 = w4;
        float wp = w4 * rPos;
        float wx5 = wp;
        float rp = rPos * qx;
        wp *= rp;
        float wx6 = wp;
        rp *= qx;
        wp *= rp;
        float wx7 = wp;
        rp *= qx;
        float wx8 = wp * rp;
        float wn = w4 * rNeg;
        float wx3 = wn;
        float rn = rNeg * qx;
        wn *= rn;
        float wx2 = wn;
        rn *= qx;
        wn *= rn;
        float wx1 = wn;
        rn *= qx;
        float wx0 = wn * rn;

        if (uFrost.z <= 1.25) {
            // 2x DPR (sigma <= 1.25): 16-tap 4-row bracketing Voronoi disk
            // (3, 5, 5, 3) — drops the far 5th row (|dy| in [4, 6]) on every
            // pixel and absorbs outer tail mass into boundary columns (mean
            // <= 0.19/255 vs 45 taps on real photos + AA text).
            float y0 = floor((p.y - 0.5) * 0.5) * 2.0;
            float dy0 = y0 + 0.5 - p.y;
            float dym1 = dy0 - 2.0;
            float dy1 = dy0 + 2.0;
            float dy2 = dy0 + 4.0;
            float wym1 = exp(-dym1 * dym1 * inv2s2);
            float wy0 = exp(-dy0 * dy0 * inv2s2);
            float wy1 = exp(-dy1 * dy1 * inv2s2);
            float wy2 = exp(-dy2 * dy2 * inv2s2);

            float inM2 = wx0 + wx1 + wx2;
            float inP2 = wx6 + wx7 + wx8;
            float outM1 = inM2 + wx3;
            float outP1 = inP2 + wx5;

            for (int r = 0; r < 2; r++) {
                float y = r == 0 ? y0 : (y0 + 2.0);
                float wy = r == 0 ? wy0 : wy1;
                accumGhostTap(vec2(base.x - 2.0, y), wy * inM2, slope, invSize, acc, wsum);
                accumGhostTap(vec2(base.x - 1.0, y), wy * wx3,  slope, invSize, acc, wsum);
                accumGhostTap(vec2(base.x,       y), wy * wx4,  slope, invSize, acc, wsum);
                accumGhostTap(vec2(base.x + 1.0, y), wy * wx5,  slope, invSize, acc, wsum);
                accumGhostTap(vec2(base.x + 2.0, y), wy * inP2, slope, invSize, acc, wsum);
            }
            for (int r = 0; r < 2; r++) {
                float y = r == 0 ? (y0 - 2.0) : (y0 + 4.0);
                float wy = r == 0 ? wym1 : wy2;
                accumGhostTap(vec2(base.x - 1.0, y), wy * outM1, slope, invSize, acc, wsum);
                accumGhostTap(vec2(base.x,       y), wy * wx4,   slope, invSize, acc, wsum);
                accumGhostTap(vec2(base.x + 1.0, y), wy * outP1, slope, invSize, acc, wsum);
            }
        } else if (uFrost.z <= 1.85) {
            // 2.8x-3x DPR (1.25 < sigma <= 1.85): 20-tap 4-row bracketing
            // Voronoi disk (3, 7, 7, 3) — keeps a dense 5-px core (-2..+2) +
            // quadrature wings at +-4 on the 2 inner rows and (-2, 0, +2) on
            // the 2 outer rows. Preserves exact partition of unity across all
            // sub-pixel phases (mean <= 0.32/255 vs 45 taps, -39% taps vs 33).
            float y0 = floor((p.y - 0.5) * 0.5) * 2.0;
            float dy0 = y0 + 0.5 - p.y;
            float dym1 = dy0 - 2.0;
            float dy1 = dy0 + 2.0;
            float dy2 = dy0 + 4.0;
            float wym1 = exp(-dym1 * dym1 * inv2s2);
            float wy0 = exp(-dy0 * dy0 * inv2s2);
            float wy1 = exp(-dy1 * dy1 * inv2s2);
            float wy2 = exp(-dy2 * dy2 * inv2s2);

            float inM4 = wx0 + 0.5 * wx1;
            float inM2 = wx2 + 0.5 * wx1;
            float inP2 = wx6 + 0.5 * wx7;
            float inP4 = wx8 + 0.5 * wx7;
            float outM2 = wx0 + wx1 + wx2 + 0.5 * wx3;
            float out0  = wx4 + 0.5 * (wx3 + wx5);
            float outP2 = wx8 + wx7 + wx6 + 0.5 * wx5;

            for (int r = 0; r < 2; r++) {
                float y = r == 0 ? y0 : (y0 + 2.0);
                float wy = r == 0 ? wy0 : wy1;
                accumGhostTap(vec2(base.x - 4.0, y), wy * inM4, slope, invSize, acc, wsum);
                accumGhostTap(vec2(base.x - 2.0, y), wy * inM2, slope, invSize, acc, wsum);
                accumGhostTap(vec2(base.x - 1.0, y), wy * wx3,  slope, invSize, acc, wsum);
                accumGhostTap(vec2(base.x,       y), wy * wx4,  slope, invSize, acc, wsum);
                accumGhostTap(vec2(base.x + 1.0, y), wy * wx5,  slope, invSize, acc, wsum);
                accumGhostTap(vec2(base.x + 2.0, y), wy * inP2, slope, invSize, acc, wsum);
                accumGhostTap(vec2(base.x + 4.0, y), wy * inP4, slope, invSize, acc, wsum);
            }
            for (int r = 0; r < 2; r++) {
                float y = r == 0 ? (y0 - 2.0) : (y0 + 4.0);
                float wy = r == 0 ? wym1 : wy2;
                accumGhostTap(vec2(base.x - 2.0, y), wy * outM2, slope, invSize, acc, wsum);
                accumGhostTap(vec2(base.x,       y), wy * out0,  slope, invSize, acc, wsum);
                accumGhostTap(vec2(base.x + 2.0, y), wy * outP2, slope, invSize, acc, wsum);
            }
        } else {
            // Wide ghost (1.85 < sigma <= 2.4): keep all 45 taps so wide-radius
            // blurs (e.g. 3.5x-4x DPR or blur > 0.6) retain full corner tails.
            float wx[9];
            wx[0] = wx0;
            wx[1] = wx1;
            wx[2] = wx2;
            wx[3] = wx3;
            wx[4] = wx4;
            wx[5] = wx5;
            wx[6] = wx6;
            wx[7] = wx7;
            wx[8] = wx8;
            float e4 = qx * qx;
            float qy = e4 * e4;
            float cy = floor((p.y - 0.5) * 0.5 + 0.5) * 2.0;
            float dy0 = cy + 0.5 - p.y;
            float ey = exp(-4.0 * dy0 * inv2s2);
            float ryPos = e4 * ey;
            float ryNeg = e4 / ey;
            float wy2 = exp(-dy0 * dy0 * inv2s2);
            float wy3 = wy2 * ryPos;
            float wy4 = wy3 * ryPos * qy;
            float wy1 = wy2 * ryNeg;
            float wy0 = wy1 * ryNeg * qy;
            float wy[5];
            wy[0] = wy0;
            wy[1] = wy1;
            wy[2] = wy2;
            wy[3] = wy3;
            wy[4] = wy4;
            for (int j = -2; j <= 2; j++) {
                float y = cy + 2.0 * float(j);
                float wyj = wy[j + 2];
                for (int i = 0; i < 9; i++) {
                    float x = base.x + float(i - 4);
                    vec3 c = texelAt(vec2(x, y), invSize);
                    float w = wyj * wx[i] * (1.0 + slope * dot(c, LUMA_WEIGHTS));
                    acc += w * c;
                    wsum += w;
                }
            }
        }
    }
    vec3 ghost = acc / max(wsum, 1e-5);

    // frostClamp 0 leaves both sides free.
    float k = uFrost.y;
    float op = clamp(uFrost.x, 0.0, 1.0);
    if (uFace.y > uFace.x && abs(k) > 0.001) {
        // Live iOS 26/27 CoreAnimation glassBackground blurFill:
        //   1. Normal blend of the 8 pt blur cloud over the refracted copy at
        //      uFrost.x (inputBlurFillNormalOpacity = 0.50 in both Light & Dark).
        //   2. Directional Lighten (k > 0, inputBlurFillLightenOpacity = 0.90)
        //      in Light mode or Darken (k < 0, inputBlurFillDarkenOpacity = 0.90)
        //      in Dark mode.
        // Lighten lifts dark-on-light text and photo details 90% toward the
        // smooth blur cloud so headlines never clash with tab icons, while
        // leaving solid colorful cards (ghost ≈ cloud) and bright refractions
        // (ghost > cloud) at full vivid clarity.
        vec3 normalFill = mix(ghost, cloud, op);
        float dirStrength = clamp(abs(k) / 0.40, 0.0, 1.0) * 0.90;
        vec3 dirTarget = k > 0.0 ? max(normalFill, cloud) : min(normalFill, cloud);
        return mix(normalFill, dirTarget, dirStrength);
    }
    vec3 held = k > 0.0 ? max(ghost, cloud - k)
              : k < 0.0 ? min(ghost, cloud - k)
              : ghost;
    return mix(held, cloud, op);
}

// Native tab-bar lens (uNativeLens): signed distance to the lens in pass
// pixels (negative inside) at a pass-pixel position, and the warp direction
// there: the outward rim normal bent toward the inscribed ellipse's normal.
// The matte is the shape inflated by 2 logical pixels.
float nativeLensDistance(vec2 frag, out vec2 normal) {
    float px = 3.0 * max(0.1, uEdgeConfig.z);
    vec2 halfSize = max(0.5 * uGeometrySize - vec2(2.0 * px), vec2(1.0));
    vec2 p = frag - (uGeometryOffset + 0.5 * uGeometrySize);
    float radius = min(halfSize.x, halfSize.y);
    vec2 q = abs(p) - halfSize + vec2(radius);
    float sd = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - radius;
    vec2 s = vec2(p.x >= 0.0 ? 1.0 : -1.0, p.y >= 0.0 ? 1.0 : -1.0);
    vec2 rimNormal;
    if (q.x > 0.0 && q.y > 0.0) {
        rimNormal = normalize(q) * s;
    } else if (q.x > q.y) {
        rimNormal = vec2(s.x, 0.0);
    } else {
        rimNormal = vec2(0.0, s.y);
    }
    vec2 ellipseNormal = p / (halfSize * halfSize);
    float ellipseLength = length(ellipseNormal);
    ellipseNormal = ellipseLength > 1e-6 ? ellipseNormal / ellipseLength : rimNormal;
    vec2 n = mix(rimNormal, ellipseNormal, uNativeLens.z);
    float nLength = length(n);
    normal = nLength > 1e-6 ? n / nLength : rimNormal;
    return sd;
}

// Clamps a pass-pixel sample point strictly inside the lens capsule silhouette
// (not merely its bounding rectangle) and converts it to backdrop UV space.
// Keeping samples inside the capsule preserves the native edge-smear around
// top/bottom bar overhangs while preventing curved corners from reaching into
// inverse-clipped unselected tab glyphs outside the lens. Capsule invariants
// are hoisted once by the caller to avoid 5x recomputation in the rim loop.
vec2 nativeLensClampUV(
    vec2 point,
    vec2 center,
    vec2 seg,
    float rIn,
    vec2 halfTexel,
    vec2 invSize
) {
    vec2 rel = point - center;
    vec2 spine = clamp(rel, -seg, seg);
    vec2 delta = rel - spine;
    float dist = length(delta);
    if (dist > rIn) {
        point = center + spine + delta * (rIn / dist);
    }
    vec2 uv = clamp((point + uCaptureOffset) * invSize,
                    halfTexel, vec2(1.0) - halfTexel);
    #ifdef LGR_GLES_FLIP_SAMPLE_Y
        uv.y = 1.0 - uv.y;
    #endif
    return uv;
}

// The backdrop sample point (in pass pixels) the native lens reads at a
// fragment: displaced along the warp direction by
// displacement * (1 - sqrt(1 - t^2)), t = 1 - d / bevel.
vec2 nativeLensSamplePoint(vec2 frag, float sd, vec2 normal) {
    float d = max(-sd, 0.0);
    float t = clamp(1.0 - d / max(uNativeLens.y, 1.0), 0.0, 1.0);
    float profile = 1.0 - sqrt(max(0.0, 1.0 - t * t));
    return frag + normal * (uNativeLens.x * profile);
}

void main() {
    // Unpacked here rather than at global scope: global non-constant initialisers
    // (e.g. float x = uniform.y) are valid in desktop GLSL 4.6 but rejected by
    // SkSL / glslang on Windows (SPIR-V path). Same fix as 0.7.10 geometry shader.
    float uRefractiveIndex     = uOpticalProps.x;
    float uChromaticAberration = uOpticalProps.y;
    float uThickness           = uOpticalProps.z;
    float uLightIntensity      = uLightConfig.x;
    float uAmbientStrength     = uLightConfig.y;
    float uSaturation          = uLightConfig.z;

    vec2 fragCoord = FlutterFragCoord().xy;

    vec2 physTexSize = uSize;
    vec2 invTexSize = 1.0 / physTexSize;
    // uCaptureOffset shifts the fragment into capture-image space.
    // In BackdropFilter mode uCaptureOffset == vec2(0) so this is a no-op.
    vec2 screenUV = (fragCoord + uCaptureOffset) * invTexSize;

    // Pre-3.46 GLES stored render-to-texture content bottom-up; see
    // gles_compat.glsl. On 3.46+ the backend absorbs the difference and this
    // flip must NOT be applied, or the glass samples the backdrop mirrored
    // about the screen's horizontal centre line.
    #ifdef LGR_GLES_FLIP_SAMPLE_Y
        screenUV.y = 1.0 - screenUV.y;
    #endif

    vec2 geometryUV = (fragCoord - uGeometryOffset) / uGeometrySize;
    #ifdef LGR_GLES_FLIP_SAMPLE_Y
        geometryUV.y = 1.0 - geometryUV.y;
    #endif

    // Clamp geometryUV to [0, 1] for two reasons:
    // 1. Impeller's texture samplers may default to Repeat mode. Without this
    //    clamp, a fragment slightly outside uGeometrySize (e.g. during
    //    LiquidStretch scaling overshoot) wraps around and samples the opposite
    //    edge of the geometry SDF, producing inverted normals and extreme
    //    chromatic aliasing (jagged rainbows).
    // 2. Fragments genuinely outside the pill (the _clipExpansion zone) get
    //    clamped to the SDF edge, which has near-zero alpha. The
    //    `geometryData.a < 0.01` early-out below discards them efficiently
    //    without needing a separate bounds check here.
    geometryUV = clamp(geometryUV, 0.0, 1.0);

    vec4 geometryData = texture(uGeometryTexture, geometryUV);

    // Single-exit main() for Windows HLSL/FXC compatibility (flutter#190809):
    // avoid early `return;` alongside texture samplers.
    #if DEBUG_GEOMETRY
    fragColor = geometryData;
    #else
    if (geometryData.a < 0.01) {
        fragColor = vec4(0.0);
    } else {

    // --- V1: Decode true surface normal from geometry texture ---
    //
    // The geometry pass stores the SDF-gradient-derived normal in RG.
    // Before V1 this stored displacement XY, and the render pass called
    // normalize(displacement) as a proxy for the normal — which diverges
    // from the true normal in blend-group neck zones (smooth-union joins).
    // The true normal is now decoded and used for both refraction and lighting.
    vec2 normalXY = decodeNormalXY(geometryData);
    float normalLenSq = dot(normalXY, normalXY);
    float normalZSq = max(0.0, 1.0 - normalLenSq);
    float normalZ   = sqrt(normalZSq);
    vec3  normal    = vec3(normalXY, normalZ);   // unit-length surface normal
    // Compute normalized 2D rim normal once and reuse across meniscus, hairline,
    // frost inward inset, specular, touch glint, and rim light.
    float normalLen = sqrt(normalLenSq);
    vec2  rimN      = normalXY / max(normalLen, 1e-4);

    // Distance from the rim, in the same physical-pixel units as uThickness:
    // geometryData.b stores linear rim progression clamp(-sdN / uThickness, 0, 1),
    // giving uniform sub-pixel precision across the entire bevel. Circular-arc
    // normalizedHeight = sqrt(t * (2 - t)) is computed once and reused for both
    // refraction height and edge lighting.
    float rimProgress      = geometryData.b;
    float rimDist          = rimProgress * uThickness;
    float normalizedHeight = sqrt(max(0.0, rimProgress * (2.0 - rimProgress)));
    // The native tab-bar lens replaces the lens refraction and the
    // bar-indicator pinch with its own warp (nativeLensSamplePoint), sampled
    // below. uNativeLens.w is uniform so gating the unused refraction math on
    // !nativeLens avoids dead ALU and sqrt() with zero warp divergence.
    bool nativeLens = uNativeLens.w > 0.5;
    float pinch = nativeLens ? 0.0 : uPinchStrength;
    // Scoped strictly to iOS 27 clear paraxial glass (frost == 0, rimShade > 0,
    // rimShadeEnds == 0) so tinted/prominent frosted chrome (which also sets
    // GlassBodyMode.clear for accurate hex fills) and iOS 26 presets stay exact.
    bool isClearGlass = (uBodyMode > 0.5 && uFrost.x <= 0.0 && uLensModel > 0.5
                      && uRimConfig.x > 0.001 && uRimConfig.z < 0.01);

    float height           = normalizedHeight * uThickness;
    float baseHeight       = uThickness * 8.0;
    vec2  displacement     = vec2(0.0);
    if (!nativeLens) {
        if (normalLenSq >= 1e-4) {
            if (uLensModel > 0.5) {
                if (uFace.y > uFace.x || isClearGlass) {
                    // Live iOS 26/27 CoreAnimation glassBackground inner
                    // refraction dome profile (.regular and .clear):
                    //   disp(d) = A * (1 - sqrt(1 - t^2)), t = 1 - d / B
                    // Compensate for uNativeEdge's 1 px outward expansion so
                    // the inverted rim tracks native UIKit to sub-pixel RMSE
                    // across h = 28..160 pt while leaving indicators and custom
                    // paraxial presets unchanged. Clear glass (uFrost == 0) and
                    // iOS 26 single-pass low-blur glass (uRimConfig.x <= 0.001)
                    // subtract the full 1.0 * edgePad to recover exact -sd;
                    // iOS 27 frosted glass keeps 0.5 * edgePad to balance the
                    // 8 pt cloud blur inset.
                    float caEdgePad = (isClearGlass || uRimConfig.x <= 0.001)
                        ? max(1.0, max(0.1, uEdgeConfig.z))
                        : (0.5 * max(1.0, max(0.1, uEdgeConfig.z)));
                    float caRimDist = max(0.0, rimDist - caEdgePad);
                    float caT = clamp(1.0 - caRimDist / max(uThickness, 1.0), 0.0, 1.0);
                    float caProfile = 1.0 - sqrt(max(0.0, 1.0 - caT * caT));
                    displacement = -rimN * (uRefractiveIndex - 1.0)
                                 * baseHeight * caProfile;
                } else {
                    // Paraxial lens for non-adaptive / indicator / iOS 26 clear
                    // surfaces: deviation = (n - 1) * sin(incidence)^2 * base.
                    displacement = -normalXY * (uRefractiveIndex - 1.0)
                                 * normalLen * baseHeight;
                }
            } else {
                vec3  incident    = vec3(0.0, 0.0, -1.0);
                float invN        = 1.0 / max(uRefractiveIndex, 0.001);
                vec3  baseRefract = refract(incident, normal, invN);
                float refractLen  = (height + baseHeight)
                                  / max(0.001, abs(baseRefract.z));
                displacement = baseRefract.xy * refractLen;
            }
        }
        // Scale displacement by uRefractScale (uOpticalProps.w) to ensure logical-pixel
        // identical refraction magnitude across all device pixel ratios.
        displacement *= uOpticalProps.w;

        // A lens cannot show what lies beyond its far side. At the rim the normal is
        // nearly horizontal and refract() returns a displacement that grows with
        // uThickness, not with the shape: on a pill a few dozen pixels tall the
        // bottom rim sampled the backdrop well above the pill's top edge, so any
        // text sitting there — a page title, a logo — came through as noise along
        // the rim, split into red, green and blue by the dispersion below.
        // Holding the reach to half the matte's shorter side keeps every sample,
        // chromatic offsets included, inside the glass's own footprint. Surfaces
        // large enough that the displacement never came near that bound are
        // unchanged.
        float maxReach = 0.5 * min(uGeometrySize.x, uGeometrySize.y);
        float reachSq = dot(displacement, displacement);
        if (reachSq > maxReach * maxReach) {
            float reach = sqrt(reachSq);
            displacement *= maxReach / reach;
        }
    }

    float dprScale = max(0.1, uEdgeConfig.z);
    // dprScale is (devicePixelRatio / 3.0), so 1 logical point = 3.0 * dprScale
    // physical pixels. Convert rimDist to logical points (rimPt):
    float pxPerPt = 3.0 * dprScale;
    float rimPt = rimDist / pxPerPt;

    // When concave platter pinch is active on the iOS 27 paraxial lens
    // (uLensModel > 0.5 && uPinchStrength > 0.001), drive the outer 0.6..1.6 pt
    // meniscus band inward along -normalXY by ~4.8 pt so it catches the track
    // edge (at 5.33 pt inside the 38.33 pt lens) to form the native 0.7 pt
    // BackdropView meniscus ring and left/right nose flare without invading the
    // 8 pt white moat.
    // Compact thumbs (GlassSwitch / GlassSlider) are ~60–65 pt wide × 42–45 pt
    // tall, whereas GlassSegmentedControl lenses are ≥ ~99 pt wide × ~50 pt
    // tall and thin below 48 pt vertically during jelly stretch/drag. Checking
    // either axis keeps segmented controls firmly on the bar-indicator path
    // throughout vertical jelly deformation instead of strobing across 48 pt.
    float isBarIndicator = max(
        step(48.0 * pxPerPt, uGeometrySize.y),
        step(76.0 * pxPerPt, uGeometrySize.x)
    );
    vec2 barCaDisp = vec2(0.0);
    float barIconGate = 0.0;
    if (uLensModel > 0.5 && pinch > 0.001) {
        if (isBarIndicator < 0.5) {
            float meniscusBand = smoothstep(0.35, 0.75, rimPt)
                               * (1.0 - smoothstep(1.15, 1.75, rimPt));
            vec2 inwardUnit = -normalXY / max(length(normalXY), 1e-4);
            vec2 meniscusDisp = inwardUnit * (4.8 * pxPerPt) * meniscusBand;
            displacement = mix(displacement, meniscusDisp, clamp(pinch, 0.0, 1.0));
        } else {
            // On tall bar indicator lenses (GlassTabBar):
            // 1. Outer meniscus ring (rimPt = 0.22..1.35 pt) on the left/right
            //    end caps (endCapX) catches the 4.0 pt platter overhang without
            //    double-crossing the top/bottom horizontal edge before barPinchVert.
            // 2. Cap outward pinch (rimPt = 1.35..7.60 pt) displaces the platter
            //    outward (+normalXY) around the left/right semicircle so overhanging
            //    ends show the native 6 pt concentric dark moat (and never magnify
            //    the bar when run off the end), while barCaDisp (matching Apple's
            //    contentWrapper inputAmount = -17.5, height = 11.2) magnifies and
            //    fans foreground tab icons/labels outward across the bevel.
            float barLift = clamp(pinch / 0.35, 0.0, 1.0);
            vec2 barCentered = geometryUV - vec2(0.5);
            vec2 barAbs = abs(barCentered) * 2.0;
            float tipDistPx = (0.5 - abs(barCentered.x)) * uGeometrySize.x;
            float capAbsX = clamp(1.0 - tipDistPx / max(uGeometrySize.y * 0.6514, 1.0), 0.0, 1.0);
            float iconBandY = 1.0 - smoothstep(0.66, 0.79, barAbs.y);
            float endCapX = smoothstep(0.32, 0.70, capAbsX);
            barIconGate = iconBandY * endCapX * barLift;

            float meniscusBand = smoothstep(0.22, 0.55, rimPt)
                               * (1.0 - smoothstep(0.95, 1.35, rimPt));
            vec2 inwardUnit = -normalXY / max(length(normalXY), 1e-4);
            vec2 meniscusReach = vec2(3.9 + 1.2 * endCapX, 3.9 * endCapX) * pxPerPt;
            vec2 meniscusDisp = inwardUnit * meniscusReach * meniscusBand;

            float capPinchBand = smoothstep(1.35, 4.40, rimPt)
                               * (1.0 - smoothstep(5.40, 7.80, rimPt));
            vec2 outwardUnit = -inwardUnit;
            vec2 capOutwardDisp = vec2(outwardUnit.x, outwardUnit.y * 0.35)
                                * (2.6 * pxPerPt) * capPinchBand * endCapX;

            float iconBevelX = smoothstep(0.45, 1.15, rimPt)
                             * (1.0 - smoothstep(2.60, 9.40, rimPt));
            float iconBevelY = smoothstep(0.45, 1.25, rimPt)
                             * (1.0 - smoothstep(2.20, 9.00, rimPt));
            float signX = barCentered.x >= 0.0 ? 1.0 : -1.0;
            barCaDisp = vec2(
                -signX * (5.6 * pxPerPt) * iconBevelX,
                -barCentered.y * 2.0 * (5.2 * pxPerPt) * iconBevelY
            ) * barIconGate;

            vec2 barDisp = meniscusDisp + capOutwardDisp;
            displacement = mix(displacement, barDisp, barLift);
        }
    }

    // iOS 27 hairline (uRimConfig.x): a half-point line on the very edge of
    // the glass. Measured against the native material it is the backdrop at
    // its own position, unblurred and untinted, darkened by a constant that
    // is strongest across the light axis and weakest at its ends. So within
    // the line the lens and the body tint are switched off below, and the
    // darkening is applied last.
    vec2 lensDisplacement = displacement;
    bool isClearIndicator = (uLensModel > 0.5 && uFrost.x <= 0.0 && uBodyMode < 0.5);
    float rimLitness = dot(rimN, uLightDirection); // [-1, +1]
    float clearAcross = max(1.0 - rimLitness * rimLitness, 0.0);
    float hairline = 0.0;
    if (uRimConfig.x > 0.001 || (isClearIndicator && uRimConfig.y > 0.001)) {
        // A line 1.375 px wide at 3x (it used to ramp out over 0.75..2.0 px
        // there), box-filtered so that at 2x and 1x it stays continuous
        // instead of breaking into dots (see hairline.glsl). The pixel's
        // depth inside the silhouette is the matte's rim distance. Where that
        // is 0 the pixel centre sits on or outside the edge, and its depth is
        // read from the matte's coverage instead: some such pixels arrive
        // almost fully covered, and taking them as half covered put a full
        // line on them while their neighbours got none.
        float hairInside = rimDist > 0.0 ? rimDist : geometryData.a - 0.5;
        hairline = hairlineCoverage(hairInside, 1.375 * dprScale);
        // rimDist saturates at uThickness on the flat face, which on thin
        // glass is inside the line's width: keep the line off the face.
        hairline *= 1.0 - step(0.999, normalizedHeight);
        // On iOS 27 dark frosted surfaces (rimShadeEnds == 0), the dark side
        // hairline dissolves completely across the top/bottom lit lobes so the
        // outermost pixels (0..0.46 pt) retain outer refraction, uFace, and
        // peak rimLight instead of dropping to dead black.
        bool isDarkAdaptiveLobe = (uFace.y > uFace.x) && (uBodyMode < 0.5)
                               && (uLensModel > 0.5) && (uFrost.x > 0.0)
                               && (uRimConfig.z < 0.01) && (pinch <= 0.001);
        if (isDarkAdaptiveLobe) {
            hairline *= smoothstep(0.15, 0.55, clearAcross);
        }
        // Within the line on frosted platters (or un-pinched surfaces), sample
        // just outside the shape instead of under it: the backdrop there has
        // not been through the frost, which is what the native line sits on.
        // On clear glass the hairline dissolves across the lit top/bottom lobes
        // (rimShadeEnds == 0), so suppress outward sampling there — otherwise
        // physical pixels 0..2 bleed unrefracted exterior color inside the rim.
        // On lifted bar indicator lenses (isBarIndicator > 0.5 && uPinchStrength > 0.001),
        // the pill already overhangs the bar platter by 4–7 pt, so keep the
        // hairline at the pill's own rim without pushing 2.5 px into an
        // adjacent SearchPill.
        if (isBarIndicator < 0.5 || pinch <= 0.001) {
            float outwardMask = isClearGlass
                ? hairline * smoothstep(0.15, 0.55, clearAcross)
                : hairline;
            vec2 outward = normalXY / max(length(normalXY), 1e-4)
                         * (2.5 * dprScale);
            displacement = mix(displacement, outward, outwardMask);
        }
    }
    float bodyHairline = isClearGlass
        ? hairline * smoothstep(0.15, 0.55, clearAcross)
        : hairline;
    // On pre-3.46 OpenGL ES, screenUV.y is flipped to (1.0 - y) above to
    // compensate for the bottom-left texture-origin convention.  The
    // displacement is computed in Flutter's native Y-down space (outward normal
    // at the bottom edge has +Y), but adding a positive Y delta to the flipped
    // UV moves the sample TOWARD the centre rather than away — inverting the
    // refraction.  Negating displacement.y re-aligns it with the Y-up UV
    // sampling space.  Gated on the same condition as the UV flip itself: on
    // 3.46+ the UV is not flipped, so negating here would invert refraction.
    #ifdef LGR_GLES_FLIP_SAMPLE_Y
        displacement.y = -displacement.y;
    #endif

    // ── Concave horizontal pinch ──────────────────────────────────────────────
    // iOS 26 indicator pills make the bar content behind the left/right edges
    // appear slightly compressed inward — as if the pill is a convex lens
    // squeezing the bar through its edges. The effect is HORIZONTAL ONLY:
    // the bar content at the pill edges is sampled from a position slightly
    // closer to the pill centre, making those edge regions appear to pinch in.
    //
    // The centre of the pill (over the icon/label) is left completely flat.
    //
    // Scale: shifts are in UV space relative to the FULL backdrop (uSize).
    // 0.015 UV on a 390pt screen ≈ 6pt logical pixels — subtle but visible.
    //
    // ── iOS 26 Concave Lens Pinch ─────────────────────────────────────────────
    vec2 baseScreenUV = screenUV;
    if (pinch > 0.001) {
        // We cannot use normalXY because it is 0.0 in the flat interior of the pill,
        // which prevents the background from being pinched at all.
        // We also cannot use a circular distance field, because a circle mapped to a
        // wide pill creates an elliptical lens that curves the flat top/bottom edges.
        //
        // Solution: Use an L6 norm (superellipse/squircle) distance field.
        // This mathematically mimics the physical shape of a rounded rectangle:
        // perfectly flat on the top/bottom/sides, and perfectly rounded in the corners.
        vec2 centered = geometryUV - vec2(0.5);
        vec2 absCentered = abs(centered) * 2.0; // 0.0 to 1.0

        // Compute x^4 and y^4 using multiply chains instead of pow().
        float x2 = absCentered.x * absCentered.x;
        float ax4 = x2 * x2;
        float y2 = absCentered.y * absCentered.y;
        float ay4 = y2 * y2;

        // L4 norm: (x^4 + y^4)^(1/4). 
        // Flatter than a circle (L2), but much softer in the corners than L6/L8.
        // ⁴√s = √(√(s)) — two sqrt() calls, mathematically exact.
        float s = ax4 + ay4;
        float squircleDist = sqrt(sqrt(s));

        // Map the squircle distance to a 0..1 smooth curve.
        float pinchRamp = smoothstep(0.0, 1.0, squircleDist);

        vec2 pinchShift;
        if (uLensModel > 0.5 && isBarIndicator > 0.5) {
            // iOS 27 GlassTabBar & GlassSegmentedControl indicator platter pinch:
            // 1. Horizontally stays flat across the straight middle section of
            //    the capsule (absCentered.x <= 0.48) and tapers smoothly around
            //    the semicircular shoulders (0.48..0.84) where capOutwardDisp
            //    continues the concentric 6 pt dark moat around the ends.
            // 2. Vertically confined to the top/bottom platter rim band
            //    and starts at rimPt = 1.35 pt so the central icon/label are
            //    never vertically compressed and the top/bottom bar edge is
            //    crossed monotonically once. On 44 pt segmented-control lenses
            //    (uGeometrySize.y < 56 pt, overhanging a 32 pt track by 6 pt),
            //    reach slightly further inward so the top/bottom card moat
            //    matches native UISegmentedControl.
            float isSegmentLens = 1.0 - step(56.0 * pxPerPt, uGeometrySize.y);
            float tipDistPx = (0.5 - abs(centered.x)) * uGeometrySize.x;
            float capAbsX = clamp(1.0 - tipDistPx / max(uGeometrySize.y * 0.6514, 1.0), 0.0, 1.0);
            float barPinchHoriz = 1.0 - smoothstep(0.48, 0.84, capAbsX);
            float barPinchVert = smoothstep(
                                     mix(0.42, 0.26, isSegmentLens),
                                     mix(0.74, 0.66, isSegmentLens),
                                     absCentered.y)
                               * smoothstep(1.35, 5.2, rimPt);
            float barPinchPx = mix(0.245, 0.38, isSegmentLens) * uGeometrySize.y;
            pinchShift = vec2(
                0.0,
                centered.y * barPinchHoriz * barPinchVert * pinch * (barPinchPx * invTexSize.y)
            );
            pinchShift *= (1.0 - hairline);
        } else if (uLensModel > 0.5) {
            float pinchRimGate = smoothstep(1.8, 5.2, rimPt);
            // Calibrated to live iOS 27.0 UISwitchModernVisualElement lifted
            // lens (58x38.33 pt over 63x28 pt track): horizontal 15.5 pt keeps
            // the exact 11.0 pt end-cap moat while vertical 29.5 pt pinches
            // the track to native 21.3 pt (~8.5 pt top/bottom glass lip).
            // Use separable absCentered.y ramp for the vertical axis so the
            // pinched track stays straight horizontally instead of curling
            // inward where L4 squircleDist rises near the left/right shoulders.
            vec2 pinchPx = vec2(15.5, 29.5) * pxPerPt;
            float pinchRampY = smoothstep(0.0, 1.0, absCentered.y);
            vec2 pinchShiftAxis = vec2(
                centered.x * pinchRamp,
                centered.y * pinchRampY
            );
            pinchShift = pinchShiftAxis * pinchRimGate * pinch * (pinchPx * invTexSize);
            pinchShift *= geometryData.a * (1.0 - hairline);
        } else {
            pinchShift = centered * pinchRamp * pinch * 0.025;
            pinchShift *= geometryData.a * (1.0 - hairline);
        }

        screenUV += pinchShift;
        
        // Guarantee we never sample outside the valid backdrop capture bounds,
        // preventing black/void artifacts if the pill is pressed tightly against the edge.
        screenUV = clamp(screenUV, vec2(0.001), vec2(0.999));
    }

    // PP1 optimisation: when the surface normal is flat (pointing straight up,
    // i.e. normalXY ≈ 0), refract() always produces displacement = vec2(0) and
    // the refracted UV is identical to screenUV.  Skip refract() entirely and
    // take a single background sample.  This covers the majority of pixels on
    // large surfaces (GlassAppBar, GlassPanel), where the edge zone is a small
    // fraction of the total area.
    //
    // Threshold chosen conservatively: 1e-4 in squared magnitude corresponds to
    // a normal tilted < 0.6° from vertical — visually indistinguishable from a
    // zero-displacement sample at any display resolution.
    float effectiveCA = max(
        uChromaticAberration,
        (uLensModel > 0.5) ? isBarIndicator * clamp(pinch * 0.9, 0.0, 0.36) : 0.0
    );
    vec4 refractColor;
    if (uFrost.x > 0.0 && hairline <= 0.0) {
        // Frosted body: frostAt() below replaces RGB completely. Alpha is only
        // read in passthrough mode (uPlatformViewMode > 0.5), which is uniform
        // across the draw call — skip the dead backdrop fetch otherwise.
        float a = 1.0;
        if (uPlatformViewMode > 0.5) {
            a = texture(uBackgroundTexture, screenUV).a;
            if (uBackgroundFallback.a > 0.0) {
                a += uBackgroundFallback.a * (1.0 - a);
            }
        }
        refractColor = vec4(0.0, 0.0, 0.0, a);
    } else if (nativeLens) {
        vec2 centerNormal;
        float centerSd = nativeLensDistance(fragCoord, centerNormal);
        vec2 basePoint = nativeLensSamplePoint(fragCoord, centerSd, centerNormal);
        vec2 lensCenter = uGeometryOffset + 0.5 * uGeometrySize;
        vec2 lensHalfSize = max(0.5 * uGeometrySize - vec2(2.0 * pxPerPt), vec2(1.0));
        float lensRadius = min(lensHalfSize.x, lensHalfSize.y);
        vec2 lensSeg = lensHalfSize - vec2(lensRadius);
        float lensRIn = max(lensRadius - max(pxPerPt, 2.0), 0.5);
        vec2 halfTexel = 0.5 * invTexSize;
        vec4 greenSample = textureBilinear(
            nativeLensClampUV(
                basePoint, lensCenter, lensSeg, lensRIn, halfTexel, invTexSize
            ),
            physTexSize,
            invTexSize
        );
        refractColor = greenSample;
        if (uNativeAberration.x > 0.0) {
            // UIKit's glassForeground splits red and blue across the outer
            // band of the warped backdrop along the position's normalised
            // (y, x). Applying the 5-tap spectral split directly in warped
            // backdrop-point space keeps tap spacing tighter than the 1 pt
            // tab-bar rim (eliminating separated neon red/blue bands on dark
            // bar edges) while cutting 5 redundant SDF evaluations to 1.
            float d = max(-centerSd, 0.0);
            float amount = uNativeAberration.x
                         * clamp(1.0 - d / max(uNativeAberration.y, 1.0), 0.0, 1.0);
            if (amount > 0.01) {
                vec2 rel = (fragCoord - lensCenter) / lensHalfSize;
                vec2 dir = vec2(rel.y, rel.x);
                float dirLength = length(dir);
                dir = dirLength > 1e-4 ? dir / dirLength : vec2(0.0);
                // Reuse greenSample for the centre tap (i == 2, t == 0) to
                // avoid 4 redundant bilinear texture() fetches per rim pixel.
                vec2 pointStep = dir * (amount * 0.65);
                vec3 sum = vec3(0.0);
                for (int i = 0; i < 5; i++) {
                    float t = float(i) * 0.5 - 1.0;
                    vec3 w = max(vec3(0.0),
                                 vec3(1.0) - abs(vec3(t) - vec3(1.0, 0.0, -1.0)) / 1.2);
                    vec3 tapRgb = (i == 2)
                        ? greenSample.rgb
                        : textureBilinear(
                            nativeLensClampUV(
                                basePoint + pointStep * t,
                                lensCenter,
                                lensSeg,
                                lensRIn,
                                halfTexel,
                                invTexSize
                            ),
                            physTexSize,
                            invTexSize
                          ).rgb;
                    sum += tapRgb * w;
                }
                // Exact inverse weight sums for t in {-1, -0.5, 0, 0.5, 1} / 1.2:
                // R = 21/12 (1.75), G = 30/12 (2.50), B = 21/12 (1.75).
                const vec3 invWeights = vec3(0.57142857, 0.4, 0.57142857);
                refractColor.rgb = sum * invWeights;
            }
        }
    } else if (dot(normalXY, normalXY) < 1e-4 && dot(displacement, displacement) < 1e-4) {
        // Flat interior — zero displacement. On the live BackdropFilter path
        // (uCaptureOffset == 0, uPinchStrength == 0), screenUV lands on exact
        // texel centers so 1 texture() is bit-exact with 4-tap textureBilinear.
        if (pinch <= 0.001 && dot(uCaptureOffset, uCaptureOffset) < 1e-6) {
            vec4 bg = texture(uBackgroundTexture, screenUV);
            if (uBackgroundFallback.a > 0.0) {
                bg.rgb += uBackgroundFallback.rgb * uBackgroundFallback.a * (1.0 - bg.a);
                bg.a += uBackgroundFallback.a * (1.0 - bg.a);
            }
            refractColor = bg;
        } else {
            refractColor = textureBilinear(screenUV, physTexSize, invTexSize);
        }
    } else if (effectiveCA < 0.01) {
        vec2 refractedUV = screenUV + displacement * invTexSize;
        refractColor = textureBilinear(refractedUV, physTexSize, invTexSize);
        if (hairline > 0.0) {
            // The line runs along the edge, so average it along the edge:
            // three taps 1.5 px apart keep it a line over a busy backdrop.
            vec2 tangent = vec2(-normalXY.y, normalXY.x)
                         / max(length(normalXY), 1e-4)
                         * (1.5 * dprScale) * invTexSize;
            vec4 side = textureBilinear(refractedUV + tangent, physTexSize, invTexSize)
                      + textureBilinear(refractedUV - tangent, physTexSize, invTexSize);
            refractColor = mix(refractColor, (refractColor + side) / 3.0, hairline);
        }
    } else if (isBarIndicator > 0.5 && uLensModel > 0.5 && pinch > 0.001) {
        // iOS 27 GlassTabBar two-layer optical model (_UILiquidLensView):
        // 1. Platter backdrop (BackdropView, inputAmount = +9): pinched inward
        //    around all 4 sides with zero chromatic dispersion so the outer edge
        //    never shows a red band, the overhanging ends show the native 6 pt
        //    concentric dark moat, and dragging past the end never magnifies
        //    the bar (where platterSample is outside the bar, isInsidePlatter = 0).
        // 2. Foreground icon/label portal (contentWrapper, inputAmount = -17.5,
        //    height = 11.2): wherever platterSample is inside the bar
        //    (isInsidePlatter = 1), the left/right bevel samples continuously
        //    from un-pinched baseScreenUV + barCaDisp, applying R/G/B prismatic
        //    dispersion on bright icon/label strokes.
        vec2 platterUV = screenUV + displacement * invTexSize;
        vec4 platterSample = textureBilinear(platterUV, physTexSize, invTexSize);
        float bevelGate = barIconGate * smoothstep(0.45, 1.15, rimPt) * (1.0 - hairline);
        if (bevelGate > 0.001) {
            float refX = geometryUV.x >= 0.5 ? 0.26 : 0.74;
            vec2 refUV = (uGeometryOffset + vec2(refX, 0.18) * uGeometrySize + uCaptureOffset) * invTexSize;
            #ifdef LGR_GLES_FLIP_SAMPLE_Y
                refUV.y = 1.0 - refUV.y;
            #endif
            vec3 refPlatter = texture(uBackgroundTexture, clamp(refUV, vec2(0.001), vec2(0.999))).rgb;
            // Smooth luma transition instead of a hard step(0.35, ...) cliff so
            // colourful artwork behind a dark bar (e.g. bright red circles)
            // never flips light/dark masks frame-to-frame as the pill moves.
            float isDarkPlatter = 1.0 - smoothstep(0.22, 0.48, dot(refPlatter, LUMA_WEIGHTS));
            float platterLuma = dot(platterSample.rgb, LUMA_WEIGHTS);
            float darkPlatterGate = smoothstep(0.05, 0.12, platterLuma);

            #ifdef LGR_GLES_FLIP_SAMPLE_Y
                barCaDisp.y = -barCaDisp.y;
            #endif
            vec2 iconGreenUV = clamp(baseScreenUV + barCaDisp * invTexSize, vec2(0.001), vec2(0.999));
            vec4 iconG = textureBilinear(iconGreenUV, physTexSize, invTexSize);
            float iconDiffG = length(iconG.rgb - refPlatter);
            float iconPeakG = max(iconG.r, max(iconG.g, iconG.b));
            float iconChromaG = iconPeakG - min(iconG.r, min(iconG.g, iconG.b));
            float lightIconMask = max(smoothstep(0.24, 0.42, iconDiffG), smoothstep(0.08, 0.18, iconChromaG));
            float darkIconMask = max(smoothstep(0.38, 0.55, iconPeakG), smoothstep(0.08, 0.18, iconChromaG));
            float isInsidePlatter = mix(
                lightIconMask,
                darkIconMask * darkPlatterGate,
                isDarkPlatter
            );
            float iconCaGate = mix(
                max(smoothstep(0.22, 0.40, iconDiffG), smoothstep(0.05, 0.14, iconChromaG)),
                darkIconMask * darkPlatterGate,
                isDarkPlatter
            );
            float iconDispersion = effectiveCA * 0.72 * iconCaGate;

            vec3 iconRGB = iconG.rgb;
            if (iconDispersion > 0.002) {
                vec2 iconRedUV  = clamp(baseScreenUV + barCaDisp * (1.0 + iconDispersion) * invTexSize, vec2(0.001), vec2(0.999));
                vec2 iconBlueUV = clamp(baseScreenUV + barCaDisp * (1.0 - iconDispersion) * invTexSize, vec2(0.001), vec2(0.999));
                vec3 iconR = textureBilinear(iconRedUV,  physTexSize, invTexSize).rgb;
                vec3 iconB = textureBilinear(iconBlueUV, physTexSize, invTexSize).rgb;
                float rbValid = mix(
                    1.0,
                    smoothstep(0.04, 0.12, min(dot(iconR, LUMA_WEIGHTS), dot(iconB, LUMA_WEIGHTS))),
                    isDarkPlatter
                );
                iconRGB.r = mix(iconG.r, iconR.r, rbValid);
                iconRGB.b = mix(iconG.b, iconB.b, rbValid);
            }

            float bevelBlend = isInsidePlatter * bevelGate;
            refractColor = vec4(mix(platterSample.rgb, iconRGB, bevelBlend), platterSample.a);
        } else {
            refractColor = platterSample;
        }
    } else {
        vec2 greenUV = screenUV + displacement * invTexSize;
        vec4 greenSample = textureBilinear(greenUV, physTexSize, invTexSize);
        float dispersionStrength = effectiveCA * 0.5;
        vec2 redOffset  = displacement + displacement * dispersionStrength;
        vec2 blueOffset = displacement - displacement * dispersionStrength;

        vec2 redUV  = screenUV + redOffset  * invTexSize;
        vec2 blueUV = screenUV + blueOffset * invTexSize;

        float red  = textureBilinear(redUV, physTexSize, invTexSize).r;
        float blue = textureBilinear(blueUV, physTexSize, invTexSize).b;

        refractColor = vec4(red, greenSample.g, blue, greenSample.a);
    }

    // Un-premultiply the background sample before refraction math.
    // BackdropFilter delivers premultiplied RGBA; toImageSync captures also
    // deliver premultiplied RGBA. Without un-premultiply, the chromatic
    // aberration dispersion channels (red/blue split) operate on premultiplied
    // values, which biases saturated colours toward grey at the edges.
    // On fully-opaque backdrops (refractColor.a == 1.0) this is a no-op.
    if (refractColor.a > 0.001) {
        refractColor.rgb /= refractColor.a;
    }

    if (uFrost.x > 0.0) {
        // The frosted, lensed body; the hairline keeps the sharp sample just
        // outside the shape that it was given above. When hairline >= 0.999,
        // mix(frost, refractColor.rgb, hairline) discards frost completely, so
        // skip the frostAt() fetch on pure hairline pixels.
        if (hairline < 0.999) {
            vec2 p = fragCoord + uCaptureOffset + lensDisplacement;
            vec2 inward = rimN * max(0.0, 4.0 * dprScale - rimDist);
            vec2 q = fragCoord + uCaptureOffset - inward;
            bool flatInterior =
                (normalLenSq < 1e-4) && (dot(lensDisplacement, lensDisplacement) < 1e-4);
            // Keep full-shape cloud rim refraction strictly inside Pass 1b's
            // blurred shape clip even when refraction displacement is small.
            float dispInward = -dot(lensDisplacement, rimN);
            float extraInward = max(0.0, 4.0 * dprScale - rimDist - dispInward);
            vec2 pCloud = clamp(
                p - rimN * extraInward,
                vec2(0.5),
                max(physTexSize - vec2(1.5), vec2(0.5))
            );
            vec3 frost = frostAt(p, q, pCloud, invTexSize, flatInterior);
            refractColor.rgb = mix(frost, refractColor.rgb, hairline);
        }
        // CoreAnimation iOS 26/27 glassBackground outer refraction:
        //   - iOS 27: +16 pt over sd in [-1, 0], inputRefractionOpacity = 0.60
        //   - iOS 26: +min(0.20 * h, 32 pt) over sd in [-1, 0], opacity = 0.30
        // Strictly confined to the outer 1 pt rim in DPR-invariant logical
        // units (1x, 2x, 3x, 4x) so vivid exterior elements tint the rim
        // cleanly without casting radial spokes into the bevel interior.
        bool isIos27Outer = (uRimConfig.x > 0.001)
                         && (uFrost.x > 0.0 && uFrost.x < 0.999);
        bool isIos26Outer = (uRimConfig.x <= 0.001) && (uFrost.x >= 0.999);
        bool useOuterRefraction = (uFace.y > uFace.x)
                               && (uBodyMode < 0.5)
                               && (uLensModel > 0.5)
                               && (isIos27Outer || isIos26Outer)
                               && (pinch <= 0.001)
                               && (!nativeLens);
        if (useOuterRefraction && normalLenSq >= 1e-4) {
            float edgePadPt = max(1.0, dprScale) / pxPerPt;
            float outerD = rimPt - edgePadPt;
            if (outerD > 0.0 && outerD < 1.0 && geometryData.a > 0.75) {
                // Calibrated against live rimbleed captures:
                // - iOS 27 (Light B-R +90/+76, Dark +221/+201 at 4/8 pt gaps)
                // - iOS 26 (Light B-R +32/+26, Dark +125/+108 at 4/8 pt gaps)
                // Gate off cleanly across the outer SDF AA fringe (outerD <= 0
                // or partial coverage) while reaching full 1.0 by d = 0 px so
                // curved dark rims stay smooth without losing colored rimbleed
                // calibration (#718). Compute outerWeight before sampling so
                // zero-weight AA fringe and pure side-hairline pixels skip all
                // 7 pre-filter taps.
                float outerStrength = isIos27Outer
                    ? (uFrost.y > 0.0 ? 0.62 : 0.85)
                    : (uFrost.y > 0.0 ? 0.55 : 0.90);
                float outerEdgeGate = smoothstep(0.0, 0.16, outerD)
                                    * smoothstep(0.75, 0.98, geometryData.a);
                float outerMix = outerStrength
                               * clamp(1.0 - outerD, 0.0, 1.0)
                               * outerEdgeGate;
                float rimMask = mix(
                    1.0,
                    1.0 - smoothstep(0.15, 0.55, clearAcross),
                    hairline
                );
                float outerWeight = outerMix * rimMask;
                if (outerWeight > 0.001) {
                    vec2 maxTexPx = max(physTexSize - vec2(1.5), vec2(0.5));
                    float bevelPt = uThickness / pxPerPt;
                    float outMaxPt = isIos27Outer
                        ? 16.0
                        : min(0.80 * bevelPt, 16.0);
                    float outHeightPt = isIos27Outer
                        ? 16.0
                        : max(0.50 * bevelPt, 1.0);
                    float tOut = clamp(
                        1.0 - outerD / max(outHeightPt, 1.0), 0.0, 1.0);
                    // Subtract edgePadPt so exterior objects at >= outMaxPt gap
                    // never bleed onto pixel 0 at any DPR (1x / 2x / 3x).
                    float outDispPt = max(0.0, outMaxPt - edgePadPt)
                                    * (1.0 - sqrt(max(0.0, 1.0 - tOut * tOut)));
                    vec2 outerPos = clamp(
                        fragCoord + uCaptureOffset + rimN * (outDispPt * pxPerPt),
                        vec2(0.5),
                        maxTexPx
                    );
                    // Pre-filter exterior backdrop across a 7-tap inward-arc
                    // Gaussian footprint (6 pt tangential × 2.8 pt inward
                    // radial) using bilinear even-row reads instead of 1-tap
                    // floor(x) point sampling (#718). Eliminates curved-rim
                    // speckling/aliasing over sharp white-on-black text while
                    // staying strictly <= outDispPt so #694's 4/8 pt colored
                    // rimbleed and 16 pt zero bleed stay intact. Single call
                    // site in a constant loop keeps compiled Metal .iplr
                    // compact.
                    vec2 rimT = vec2(-rimN.y, rimN.x);
                    float filterStepPx = pxPerPt * min(outDispPt * 0.18, 1.0);
                    vec3 outerColor = vec3(0.0);
                    for (int k = 0; k < 7; k++) {
                        vec2 tapOff = vec2(0.0);
                        float w = 0.20;
                        if (k == 1) {
                            tapOff = rimT * 1.5 - rimN * 0.7;
                            w = 0.16;
                        } else if (k == 2) {
                            tapOff = -rimT * 1.5 - rimN * 0.7;
                            w = 0.16;
                        } else if (k == 3) {
                            tapOff = -rimN * 1.6;
                            w = 0.16;
                        } else if (k == 4) {
                            tapOff = rimT * 3.0 - rimN * 1.8;
                            w = 0.11;
                        } else if (k == 5) {
                            tapOff = -rimT * 3.0 - rimN * 1.8;
                            w = 0.11;
                        } else if (k == 6) {
                            tapOff = -rimN * 2.8;
                            w = 0.10;
                        }
                        outerColor += outerTexelEvenRows(
                            outerPos + tapOff * filterStepPx,
                            maxTexPx,
                            invTexSize
                        ) * w;
                    }
                    refractColor.rgb = mix(
                        refractColor.rgb,
                        outerColor,
                        outerWeight
                    );
                }
            }
        }
        // A frostWeight leaves its weight in the backdrop's alpha; only
        // whether a backdrop was captured at all matters below.
        refractColor.a = step(0.001, refractColor.a);
    }

    bool useFaceModel = (uFace.y > uFace.x) && (uBodyMode < 0.5);
    float glassChroma = max(max(uGlassColor.r, uGlassColor.g), uGlassColor.b)
                      - min(min(uGlassColor.r, uGlassColor.g), uGlassColor.b);
    bool hasChromaticTint = (glassChroma > 0.04) && (uGlassColor.a > 0.001);

    float backdropLuma     = dot(refractColor.rgb, LUMA_WEIGHTS);
    float adaptiveStrength = mix(1.2, 0.8, backdropLuma);

    vec4 finalColor = refractColor;
    if (useFaceModel) {
        if (hairline < 0.999) {
            float faceL = clamp(backdropLuma, 0.0, 1.0);
            float mappedL = uFace.x + (uFace.y - uFace.x) * faceL;
            vec3 liftedRgb = vec3(mappedL) + (refractColor.rgb - vec3(faceL)) * uFaceExtra.x;
            vec3 faceRgb;
            if (uFace.y > 1.0001) {
                // Live iOS 27.0 dark UIGlassEffect(style: .regular) applies a
                // per-pixel quadratic luminance roll-off in extended range
                // before clamping to [0, 1], reusing uFace.z (0.60 at h <= 64
                // pt ramping linearly to 0.35 at h >= 104 pt):
                //   targetL = faceBlack + (faceWhite - faceBlack) * L * mix(1, maxLuma, L)
                // Scaling unclamped above 1.0 preserves saturation on vivid
                // hues whose lifted RGB briefly exceeds 1.0, and weighting by
                // (uFace.y - uFace.x) dissolves continuously to identity as
                // visibility/presence approaches 0.
                vec3 posLifted = max(liftedRgb, vec3(0.0));
                float targetL = uFace.x
                    + (uFace.y - uFace.x) * faceL * mix(1.0, uFace.z, faceL);
                faceRgb = clamp(
                    posLifted * (targetL / max(mappedL, 0.001)),
                    0.0,
                    1.0);
            } else {
                faceRgb = clamp(liftedRgb, 0.0, 1.0);
                // Apply SDR luminance ceiling (inputFaceColorMatrixMaxLumaSDR) to
                // the face matrix BEFORE compositing faceFillColor (white a=0.20 in
                // light mode). Applying it after the white fill would flat-clip all
                // light backdrops with luma >= 0.83 to uniform 0.94, erasing faint
                // dark text and scrolling card edges behind light glass.
                float outL = dot(faceRgb, LUMA_WEIGHTS);
                if (uFace.z > 0.001 && outL > uFace.z) {
                    faceRgb *= uFace.z / max(outL, 0.001);
                }
            }
            if (uFace.w > 0.001) {
                faceRgb = mix(faceRgb, vec3(1.0), uFace.w);
            } else if (uFace.w < -0.001) {
                faceRgb = mix(faceRgb, vec3(0.0), -uFace.w);
            }
            if (uFaceExtra.y > 0.001 && uThickness > 0.01) {
                float bleedBand = 1.0 - smoothstep(0.0, uThickness * 1.4, rimDist);
                float bleedMix = bleedBand * bleedBand * uFaceExtra.y * 0.35;
                vec3 bleedTarget = uFaceExtra.z >= 0.0
                    ? clamp(vec3(0.9 + 0.1 * faceL) + (refractColor.rgb - vec3(faceL)) * 1.2, 0.0, 1.0)
                    : clamp(vec3(0.125 + 0.375 * min(faceL, uFace.z)) + (refractColor.rgb - vec3(faceL)), 0.0, 1.0);
                faceRgb = mix(faceRgb, bleedTarget, bleedMix);
            }
            finalColor.rgb = mix(faceRgb, refractColor.rgb, hairline);
        }
        if (hasChromaticTint) {
            vec4 bodyGlassColor = uGlassColor;
            bodyGlassColor.a *= 1.0 - hairline;
            finalColor = applyGlassColorBracketed(finalColor, bodyGlassColor);
        }
    } else {
        vec4 bodyGlassColor = uGlassColor;
        bodyGlassColor.a *= 1.0 - bodyHairline;
        if (uFaceExtra.w > 0.5 && uBodyMode < 0.5 && hasChromaticTint) {
            finalColor = applyGlassColorBracketed(refractColor, bodyGlassColor);
        } else {
            finalColor = applyGlassColor(refractColor, bodyGlassColor, uBodyMode);
        }

        // Apply saturation with adaptive scaling.
        // adaptiveStrength > 1.0 → more vivid (dark backdrop).
        // adaptiveStrength < 1.0 → more muted (bright/uniform backdrop).
        // uSaturation is the artist-set base; we only modulate it, never replace it.
        // iOS 27 clear glass uses a fixed saturation matrix without backdrop-luma
        // scaling, and the hairline shows the backdrop as it is.
        float targetSat = isClearGlass ? uSaturation : (uSaturation * adaptiveStrength);
        finalColor.rgb = applySaturation(
            finalColor.rgb, mix(targetSat, 1.0, bodyHairline));
    }

    // Native iOS 27 _UILiquidLensView (ClearGlassView CASDFKeyFillHighlightEffect
    // + vibrantColorMatrix +0.1471 offset) adds an equal RGB diffuse lift
    // proportional to (1 - backdropLuma) on compact thumb lenses, lifting dark
    // card #1C1C1E (28,28,30) -> (52,52,54), dark off-track (90,90,94) ->
    // (106,106,110), and green on-track (48,209,88) -> (57,218,97) while
    // leaving pure white (255,255,255) and frosted bar platters unchanged.
    if (isClearIndicator) {
        float topTrough = smoothstep(0.04, 0.16, geometryUV.y)
                        * (1.0 - smoothstep(0.22, 0.52, geometryUV.y))
                        * smoothstep(1.5, 3.5, rimPt);
        if (isBarIndicator < 0.5) {
            float lensLift = 0.105 * (1.0 - 0.45 * topTrough)
                           * clamp(uRimConfig.y, 0.0, 1.0)
                           * (1.0 - clamp(backdropLuma, 0.0, 1.0))
                           * (1.0 - hairline);
            finalColor.rgb = clamp(finalColor.rgb + vec3(lensLift), 0.0, 1.0);
        }
        float keyShade = 0.025 * topTrough * clamp(backdropLuma, 0.0, 1.0) * (1.0 - hairline);
        finalColor.rgb = max(finalColor.rgb - vec3(keyShade), 0.0);
    } else if (isClearGlass) {
        // CoreAnimation iOS 27 UIButton.Configuration.clearGlass() additive lift
        // (0.50 LSB RMSE across 11 measured Light and Dark backdrop samples):
        // sat(bg, 1.06) + (0.126 - 0.043 * L), fading cleanly as explicit tint
        // alpha rises.
        float clearBgLuma = clamp(dot(refractColor.rgb, LUMA_WEIGHTS), 0.0, 1.0);
        float clearLift = (0.126 - 0.043 * clearBgLuma)
                        * (1.0 - clamp(uGlassColor.a, 0.0, 1.0))
                        * (1.0 - bodyHairline);
        finalColor.rgb = clamp(finalColor.rgb + vec3(clearLift), 0.0, 1.0);
    }

    // Modulate glass tint blend weight by adaptiveStrength (legacy path only;
    // CoreAnimation glassFace handles backdrop-luma adaptation directly).
    if (!useFaceModel) {
        finalColor.rgb = mix(finalColor.rgb,
                             uGlassColor.rgb,
                             uGlassColor.a * 0.12 * (adaptiveStrength - 1.0) * (1.0 - uBodyMode)
                             * (1.0 - hairline));
    }

    // Whitening veil — applied here, right after the body tint and BEFORE the
    // rim/fresnel passes.
    const float WHITEN_LO = 0.40;
    const float WHITEN_HI = 0.80;
    if (uWhiten > 0.001 && hairline < 0.999) {
        float whitenLuma = dot(finalColor.rgb, LUMA_WEIGHTS);
        float whitenGate =
            mix(1.0, smoothstep(WHITEN_LO, WHITEN_HI, whitenLuma), uWhitenGated);
        finalColor.rgb = mix(finalColor.rgb, vec3(1.0),
                             clamp(uWhiten, 0.0, 1.0) * whitenGate * (1.0 - hairline));
    }
    // Legacy iOS 27 body shade (uBodyShade): skipped when CoreAnimation uFace
    // already applies the size-adaptive SDR maxLuma ceiling.
    if (!useFaceModel && uBodyShade > 0.0) {
        float shadeLuma = dot(finalColor.rgb, LUMA_WEIGHTS);
        finalColor.rgb *= 1.0 - uBodyShade * shadeLuma * shadeLuma;
    }
    // Edge lighting — uses the true normal.xy (V1; was normalize(displacement))
    // The 40.0 constant was calibrated on a 3x Retina display.
    // We scale it by uEdgeConfig.z (which contains devicePixelRatio / 3.0) 
    // so the edge clamp ratio behaves identically on all pixel densities.
    float baseScale        = 40.0 * max(0.1, uEdgeConfig.z);
    float thicknessScale   = clamp(baseScale / max(uThickness, 1.0), 1.0, 4.0);
    float edgeThreshold    = mix(0.8, 0.5, 1.0 / thicknessScale);
    float edgeFactor       = uThickness < 0.01 ? 0.0 : 1.0 - smoothstep(0.0, edgeThreshold, normalizedHeight);

    // VQ5: Meniscus darkening — three physics improvements.
    //
    // [1] HEMISPHERE LENS PROFILE
    //     A glass pill cross-section follows a circular arc. The physically correct
    //     thickness profile is hemisphere-shaped: thickest at the rim boundary,
    //     thinning toward the interior following sqrt(1 - r²) where r = normalizedHeight.
    //     This gives a sharp onset at the rim and a gentler fade inward, matching
    //     real curved glass rather than the previous polynomial approximation.
    //
    // [2] LIGHT-MODULATED ABSORPTION STRENGTH
    //     On the lit side, the specular highlight compensates for absorption —
    //     the rim appears bright regardless. On the shadow side, no compensation
    //     occurs and the dark meniscus band is fully exposed. We reduce absorption
    //     strength on the lit side (0.6×) and increase it on the shadow side (1.4×)
    //     so the contrast between lit and shadow rim matches iOS 26's reference.
    //       normalXY is the 2D surface normal at this pixel (rim = non-zero, interior = 0).
    //       dot(n, L) = +1 → full lit → scale 0.6 (absorption hidden by specular)
    //       dot(n, L) = -1 → shadow  → scale 1.4 (absorption fully exposed)
    //
    // [3] CHROMATIC ABERRATION AT THE RIM
    //     Already correct here: displacement magnitude is proportional to normalXY
    //     which is zero at the interior and maximum at the rim — so the RGB split
    //     in the refraction sampling above (lines ~338-350) is already edge-weighted.
    //     No change needed.

    float litness = rimLitness; // [-1, +1]

    // [1] Hemisphere profile & [2] Light-modulated absorption strength.
    // Skip 2x sqrt when edge absorption is off or on the flat interior where
    // normalizedHeight == 1.0 (rimThickness == 0 → absorption == 1.0).
    if (uEdgeConfig.w > 0.001 && normalizedHeight < 0.999 && uThickness >= 0.01) {
        float r_rim = clamp(1.0 - normalizedHeight, 0.0, 1.0);
        float lensThickness = sqrt(max(0.0, 1.0 - r_rim * r_rim));
        float rimThickness = 1.0 - lensThickness; // 0 interior → 1 rim
        float dirScale = mix(1.4, 0.6, litness * 0.5 + 0.5);
        float absorption = 1.0 - sqrt(rimThickness) * uEdgeConfig.w * dirScale;
        finalColor.rgb *= max(0.0, absorption);
    }

    // With no light and no ambient term the block below mixes by 0 (the touch
    // glint also scales by uLightIntensity), so skip it: the iOS 27 presets
    // set lightIntensity to 0.
    if (edgeFactor > 0.01 && (uLightIntensity > 0.0 || uAmbientStrength > 0.0)) {
        float mainLight     = max(0.0, litness);
        float oppositeLight = max(0.0, -litness);
        float totalInfluence = mainLight + oppositeLight * 0.8;

        // Restore the thin, sharp iOS 26 highlight lobe!
        // pow(x, 1.5) = x * sqrt(x). This thins out the highlight without causing
        // flickering because we properly re-normalized anisoN above.
        float directional = totalInfluence * sqrt(totalInfluence) * uLightIntensity * 3.0;
        float ambient     = uAmbientStrength * 0.5;

        // Soft-clamp brightness with x/(1+x) to prevent mix() extrapolating
        // beyond highlightColor.
        float brightnessRaw = (directional + ambient) * edgeFactor * thicknessScale * 0.8;
        float brightness    = brightnessRaw / (1.0 + brightnessRaw);

        vec3 highlightColor = getHighlightColor(refractColor.rgb, 1.0);
        finalColor.rgb = mix(finalColor.rgb, highlightColor, brightness);
    }

    // Touch-driven specular highlight (Shader-Level Touch Specular, 1.5.0)
    //
    // Runs whenever a touch is active (uTouchIntensity > 0.001) and either
    // classic directional light (uLightIntensity > 0) or native rim light
    // (uRimConfig.y > 0) is present. At rest uTouchIntensity == 0.0, so this
    // block is completely culled with zero impact on resting visuals.
    float effectiveTouchLight = max(uLightIntensity, uRimConfig.y * 0.35);
    if (edgeFactor > 0.01 && uTouchIntensity > 0.001 && effectiveTouchLight > 0.001) {
        vec2 toFragPx = fragCoord - uTouchPosition;
        float touchDist = length(toFragPx);

        // Isotropic touch influence radius in physical pixels.
        // Scaled by DPR (uEdgeConfig.z contains dpr / 3.0).
        float dpr = max(1.0, uEdgeConfig.z * 3.0);
        float touchRadius = max(70.0 * dpr, uSize.y * 1.5);
        float distFactor = smoothstep(touchRadius, 0.0, touchDist);

        if (distFactor > 0.001 && touchDist > 1.0) {
            vec2 touchDir = toFragPx / touchDist;

            // Outward rim normal (rimN) dotted with outward ray from touch (touchDir).
            // Rim fragments facing the contact point align with touchDir (dot > 0).
            float rimTouchDot = max(0.0, dot(rimN, touchDir));

            // Tight specular glint curve (x⁶) scaled by touch distance falloff.
            float rtd2 = rimTouchDot * rimTouchDot;
            float tSpec = rtd2 * rtd2 * rtd2 * distFactor;

            // Scale by touch intensity, effective touch light, and Reinhard compress.
            float tBrightnessRaw = tSpec * uTouchIntensity * effectiveTouchLight * 2.5;
            float tBrightness    = tBrightnessRaw / (1.0 + tBrightnessRaw);

            vec3 highlightColor = getHighlightColor(refractColor.rgb, 1.0);
            // Blend toward highlightColor, gated by edgeFactor so it stays on the curved rim.
            finalColor.rgb = mix(finalColor.rgb, highlightColor,
                                 tBrightness * edgeFactor);
        }
    }

    // VQ2: Fresnel edge luminosity ramp.
    //
    // iOS 26 glass is subtly brighter at grazing angles (the rim) even when
    // no directional specular highlight lands there.  This is the Fresnel term:
    // at near-normal incidence (flat interior) reflected light is minimal;
    // at grazing incidence (edges) it increases.
    //
    // normalZ → 0 at the rim (surface nearly perpendicular to view ray),
    // normalZ → 1 at flat interior (surface facing the camera directly).
    // So (1.0 - normalZ) gives a smooth 0→1 ramp from interior to rim.
    //
    // Gated by edgeFactor so the effect is naturally confined to the rim zone
    // and doesn't accumulate on interior pixels where edgeFactor ≈ 0.
    //
    // Strength 0.10 produces a gentle brightening calibrated against Apple
    // reference screenshots. Fully branchless — no extra GPU divergence.
    // Fresnel strength 0.12 (was 0.10 in the calibration build).
    // The extra 0.02 restores the subtle rim luminosity that the geometry AA band
    // experiment temporarily reduced — keeping the glass edge visually present
    // against dark bar backgrounds without making it glowing or harsh.
    float rimBase = (1.0 - normalZ) * edgeFactor;
    // uEdgeConfig.x (uAmbientRim) > 0 draws an ADDITIONAL rim band of that width (in the
    // normalized space of rimDist). This gives indicator pills a crisp, physical
    // illuminated edge that is thicker than a standard Fresnel gradient.
    // 
    // At uEdgeConfig.x = 0 rendering is exactly stock.
    // At uEdgeConfig.x = 2 the rim is noticeably thicker.
    // At uEdgeConfig.x = 3 the rim is very prominent.
    // Scale the anti-aliasing window by the same DPR scale applied to the thickness,
    // so the edge remains perfectly sharp (and exactly the same logical width) across all screens.
    float ringWindow = 0.75 * max(0.1, uEdgeConfig.z);
    
    float ring    = (1.0 - smoothstep(uEdgeConfig.x - ringWindow, uEdgeConfig.x + ringWindow, rimDist))
                  * step(0.001, uEdgeConfig.x);
    float fresnel = rimBase * 0.12 * uEdgeConfig.y + ring * 0.45;
    finalColor.rgb = clamp(finalColor.rgb + vec3(fresnel), 0.0, 1.0);

    // iOS 27 rim light (uRimConfig.y): two lobes at the ends of the light
    // axis, each a sharp core one pixel inside the hairline with a soft tail
    // reaching a few points into the body. Measured on both the light and
    // the dark native material the core adds 50/255 on black, easing to
    // about 27/255 on a near-white body: 0.196 * (1 - luma)^0.3, added in
    // sRGB. Widths are in physical pixels at 3x, hence the dprScale.
    if (uRimConfig.y > 0.001 && rimDist < 30.0 * dprScale) {
        // The lobe on the lit side is a little stronger: on a black page
        // the light material reads +50 there and +32 opposite, the dark
        // material about equal.
        float lit  = max(litness, 0.0);
        float opp  = max(-litness, 0.0);
        float litWeight = isClearIndicator ? 0.84 : 1.0;
        float oppWeight = isClearIndicator ? 1.02 : 0.85;
        float lobe = litWeight * lit * lit * lit + oppWeight * opp * opp * opp;
        if (isClearIndicator && abs(uLightDirection.x) > 0.2) {
            float vertArch = rimN.y * rimN.y;
            lobe = max(lobe, vertArch * mix(0.68, 0.52, step(0.5, backdropLuma)));
        }
        float rimLight;
        if (isClearGlass) {
            // Live iOS 27.0 clearGlass() top/bottom rim is symmetric,
            // backdrop-luma invariant, starts at rimPt = 0, and splits into a
            // crisp 1 pt outer wire lip over a soft exponential inner tail
            // (0.38 LSB RMSE across pixels 0..18 at 3x scale).
            float clearLobe = lit * lit * lit + opp * opp * opp;
            float clearLip = 0.33 * exp(-rimPt / 0.8)
                           * (1.0 - smoothstep(0.75, 1.08, rimPt));
            float clearTail = 0.13 * exp(-rimPt / 2.0);
            rimLight = uRimConfig.y * clearLobe * (clearLip + clearTail)
                     * (1.0 - bodyHairline);
        } else {
            bool isDarkLobeRim = (uFace.y > uFace.x) && (uBodyMode < 0.5)
                              && (uLensModel > 0.5) && (uFrost.x > 0.0)
                              && (uRimConfig.x > 0.001)
                              && (uRimConfig.z < 0.01) && (pinch <= 0.001);
            float darkEdgePadPx = max(1.0, dprScale);
            float rimOffsetPx = isDarkLobeRim
                ? mix(darkEdgePadPx + 0.25 * dprScale,
                      2.25 * dprScale,
                      smoothstep(0.15, 0.55, clearAcross))
                : 2.25 * dprScale;
            float inset = max(0.0, rimDist - rimOffsetPx) / dprScale;
            float core = exp(-inset / 1.5);
            float tail = exp(-inset / 8.0);
            float bodyLuma = clamp(dot(finalColor.rgb, LUMA_WEIGHTS), 0.0, 1.0);
            float ease = pow(1.0 - bodyLuma, 0.3);
            float indicatorRimBoost = isClearIndicator ? 1.32 : 1.0;
            float tailWeight = isClearIndicator ? 0.055 : 0.035;
            // Keep dark-mode lit-lobe rim light cleanly anti-aliased off the
            // outer SDF AA fringe so curved arcs over pure black stay smooth
            // instead of placing the sharp core onto partial-alpha edge
            // pixels (#718).
            float darkRimAaGate = isDarkLobeRim
                ? smoothstep(0.55 * darkEdgePadPx, 1.35 * darkEdgePadPx, rimDist)
                  * smoothstep(0.60, 0.96, geometryData.a)
                : 1.0;
            // The hairline itself stays dark; the highlight peaks just inside it.
            rimLight = uRimConfig.y * indicatorRimBoost * lobe * ease
                     * (0.175 * core + tailWeight * tail)
                     * (1.0 - hairline) * darkRimAaGate;
        }
        finalColor.rgb = clamp(finalColor.rgb + vec3(rimLight), 0.0, 1.0);
    }

    // iOS 27 / iOS 26 hairline darkening: 0.31 across the light axis, uRimConfig.z
    // of that at its ends (0.3 on the light material, 0 on the dark, where
    // the line dissolves into the lobes). On surfaces it falls off as cos^2
    // of the angle from the axis' perpendicular, on both materials: the
    // iOS 27.2 light line steps 80/255 below white at the sides, 68 at 30
    // degrees from them, 36-42 at 60 and 24 at the ends, and the dark line
    // keeps 0.77 of its side strength at 30 degrees and 0.23 at 60 on every
    // backdrop grey, on circles, capsules and the tab bar alike. The clear
    // indicator lens keeps its cos^3.5. Subtracted (a linear burn) rather
    // than blended, which is how the native line stays a fixed step below
    // any backdrop colour.
    if (hairline > 0.0) {
        float acrossRaw = max(1.0 - litness * litness, 0.0);
        // x^1.75 = x * sqrt(x) * sqrt(sqrt(x)), avoiding transcendental pow().
        float acrossSqrt = sqrt(acrossRaw);
        float across = isClearIndicator
            ? acrossRaw * acrossSqrt * sqrt(acrossSqrt)
            : acrossRaw;
        float brightBackdrop = smoothstep(0.35, 0.70, backdropLuma);
        float effectiveRimShade = isClearIndicator
            ? mix(
                uRimConfig.x,
                max(uRimConfig.x, uRimConfig.y * 1.15) * 1.12,
                brightBackdrop)
            : uRimConfig.x;
        float effectiveShadeEnds = isClearIndicator
            ? mix(uRimConfig.z * 0.35, max(uRimConfig.z, 0.68), brightBackdrop)
            : uRimConfig.z;
        float shade = effectiveRimShade * 0.314 * mix(effectiveShadeEnds, 1.0, across);
        finalColor.rgb = max(finalColor.rgb - vec3(shade * hairline), 0.0);
    }

    // sortd patch: PASSTHROUGH mode, for glass over a platform view.
    //
    // Stock, the body is opaque over its whole shape. Over a platform view
    // (a map, camera preview, video, webview) the backdrop texture holds
    // nothing, so the body resolved to opaque BLACK - the black pill.
    //
    // The tab bar's own answer over a platform view is to refract its ICON
    // LAYER instead of the uncapturable backdrop. That is why simply making
    // the body transparent is not enough: the icon layer is also drawn
    // directly, so a see-through body reveals the crisp copy next to the
    // refracted one, i.e. doubled labels. The opaque body was hiding it.
    //
    // In passthrough the body is therefore dropped entirely and only the
    // rim and its highlights are drawn. What shows inside the shape is the
    // real content beneath, at its own crisp scale, over the live platform
    // view - no black, no invented fill colour, and nothing drawn twice.
    //
    bool passthrough = uPlatformViewMode > 0.5;
    float alpha = geometryData.a;
    if (passthrough) {
        // Body coverage follows what was actually sampled: opaque where the
        // refracted content is real, clear where the backdrop held nothing,
        // so the platform view shows through instead of resolving to black.
        // The rim keeps its own coverage so the edge still reads.
        // The doubling this used to cause is handled above the shader: the
        // content under the shape is not drawn there at all (see
        // SearchableTabIndicator.passthroughOverPlatformView).
        float rim = clamp(fresnel * 3.0, 0.0, 1.0);
        alpha *= max(refractColor.a, rim);
        // Over an empty backdrop the body contributes no colour, so the edge
        // would resolve to a flat grey band. Glass edges read as SPECULAR:
        // push the rim toward white in proportion to its own strength, so
        // the droplet keeps a lit, reflective edge over the platform view.
        finalColor.rgb = mix(finalColor.rgb, vec3(1.0),
                             rim * (1.0 - refractColor.a) * 0.85);
    }
    fragColor    = vec4(finalColor.rgb * alpha, alpha);
    } // end geometryData.a >= 0.01
    #endif
}
