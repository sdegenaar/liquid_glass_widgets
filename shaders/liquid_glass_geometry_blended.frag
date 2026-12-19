// Copyright 2025, Tim Lehmann for whynotmake.it
// Copyright 2026, Sebastian Degenaar for pixel-innovations.com (liquid_glass_widgets)
//
// SPDX-License-Identifier: MIT
//
// Originally: Geometry precomputation shader using displacement-based encoding
// Modifications (2026):
//   - Migrated from displacement encoding to true surface normal encoding (V1).
//   - Switched precision from mediump to highp to fix ~1.5px banding on mobile.
//   - Added Windows/SkSL SPIR-V compatibility (literal-only indexing).
//   - Normal computed via dFdx/dFdy on the SDF field for accurate blend zones.
//   - MAX_SHAPES reduced from 64 to 16 to fit Impeller uniform buffer limits.
//   - Native iOS 27 edge (uNativeEdge) under a rim outline.
//   - Smooth boolean subtraction cutouts via negative shape type in sdf.glsl.
//
// Geometry precomputation shader for blended liquid glass shapes
// This shader pre-computes the surface normal and encodes it into a texture.
// Only needs to be re-run when shape geometry or layout changes.
//
// Texture layout (slots → displacement_encoding.glsl):
//   R: normal.x  [-1, 1] → [0, 1]
//   G: normal.y  [-1, 1] → [0, 1]
//   B: height    normalized to thickness
//   A: foreground alpha (SDF anti-aliasing)

#version 460 core
precision highp float; // mediump caused ~1.5px displacement banding on mobile (10-bit mantissa)

#include <flutter/runtime_effect.glsl>

// MAX_SHAPES must be defined before uShapeData so the array size is known.
// sdf.glsl uses an #ifndef guard so this definition takes precedence.
#define MAX_SHAPES 16

layout(location = 0) uniform vec2 uSize;
layout(location = 1) uniform vec4 uOpticalProps;
layout(location = 2) uniform vec2 uShapeSettings; // x = numShapes, y = dpr
layout(location = 3) uniform float uShapeData[MAX_SHAPES * 7];
// 1 with a rim outline or a frost (LiquidGlassSettings.rimShade or frost
// above 0): the native edge below. 0 leaves the geometry exactly as it was. Location 3 + MAX_SHAPES * 7,
// each element of uShapeData taking one.
layout(location = 115) uniform float uNativeEdge;

// sdf.glsl functions access uShapeData as a global (no array-by-value parameters,
// which are rejected by glslang on Windows/Vulkan SPIR-V compilation).
#include "sdf.glsl"
#include "displacement_encoding.glsl"

layout(location = 0) out vec4 fragColor;

void main() {
    // Unpacked here rather than at global scope: global non-constant initialisers
    // (e.g. float x = uniform.y) are valid in desktop GLSL 4.6 but rejected by
    // SkSL / glslang on Windows.
    float uThickness = uOpticalProps.z;
    float uBlend = uOpticalProps.w;

    float uNumShapes = uShapeSettings.x;
    float uDpr = uShapeSettings.y;

    vec2 fragCoord = FlutterFragCoord().xy;

    int numShapes = int(uNumShapes);

    float smoothing = 1.5 * max(1.0, uDpr);
    float edgePad = 0.0;
    if (uNativeEdge > 1.5) {
        // Clear interactive lens (e.g. ios27Indicator): keep a ~1.25 logical-pixel
        // AA ramp so the curved shoulders survive jelly Transform scaling without
        // stair-stepping, while still expanding by 1 physical pixel at 3x for the
        // native hairline outline.
        smoothing = max(1.5, 1.25 * uDpr);
        edgePad = max(1.0, uDpr / 3.0);
    } else if (uNativeEdge > 0.5) {
        // Frosted native platter: ends in a crisp anti-aliased edge while
        // keeping enough ramp width to avoid diagonal/shoulder stair-stepping.
        smoothing = max(1.5, 0.85 * uDpr);
        edgePad = max(1.0, uDpr / 3.0);
    }

    // Symmetric squircles (type 1) and rounded rectangles (type 3) satisfy
    // |∇sd| <= 1 everywhere. When all active shapes meet this invariant (both
    // single platters and multi-shape GlassMenu/GlassSheet morphs), deep
    // interior and far exterior fragments can skip the 4 finite-difference
    // sceneSDF() evaluations with bit-identical output.
    bool allUnitGrad = numShapes > 0;
    for (int i = 0; i < LGR_SDF_LOOP_MAX; ++i) {
        if (i >= numShapes) break;
        SdfShape s = shapeAt(i);
        if ((s.type != 1.0 && s.type != 3.0) || s.rTop != s.rBottom) {
            allUnitGrad = false;
            break;
        }
    }

    // Compute the SDF value and finite-difference gradient for surface normal
    // generation through a single sceneSDF() call site. Folding the 5 taps into
    // a compile-time bounded loop prevents impellerc / SPIRV-Cross from
    // inlining sceneSDF() 5x into main(), keeping Metal .iplr ~35x smaller.
    //
    // The tap spacing acts as a spatial low-pass filter. To ensure the normal
    // is smoothed identically on all devices regardless of pixel density, the
    // physical tap distance scales with DPR (baseline: 1.0px at 3x Retina).
    float stepDist = uDpr / 3.0;
    float sd = 0.0;
    float sdPX = 0.0;
    float sdMX = 0.0;
    float sdPY = 0.0;
    float sdMY = 0.0;
    bool earlyOut = false;

    for (int tap = 0; tap < 5; ++tap) {
        vec2 tapOffset = vec2(0.0);
        if (tap == 1) tapOffset = vec2(stepDist, 0.0);
        else if (tap == 2) tapOffset = vec2(-stepDist, 0.0);
        else if (tap == 3) tapOffset = vec2(0.0, stepDist);
        else if (tap == 4) tapOffset = vec2(0.0, -stepDist);

        float val = sceneSDF(fragCoord + tapOffset, numShapes, uBlend);

        if (tap == 0) {
            sd = val;
            if (allUnitGrad) {
                // For numShapes == 1, |∇sd| <= 1 holds everywhere.
                // For numShapes > 1, normal-weighted smoothUnion has |∇sd| <= 1
                // wherever near1 <= -2*k (outside blend band) or near2 <= -k
                // (exteriorGate == 0, constant k_eff == k), and stays bounded
                // far outside 2.5*k in the exterior.
                float deepBound = (numShapes == 1)
                    ? (uThickness + edgePad + smoothing)
                    : max(uThickness + edgePad + smoothing,
                          2.25 * uBlend + 2.0 * stepDist);
                float farBound = (numShapes == 1)
                    ? (smoothing + edgePad + 2.0)
                    : max(2.0 * (smoothing + edgePad + 2.0),
                          2.5 * uBlend + smoothing + edgePad + 2.0);
                if (uThickness > 0.0 && sd < -deepBound) {
                    fragColor = encodeGeometryData(
                        vec2(0.0), uThickness, uThickness, 1.0);
                    earlyOut = true;
                    break;
                }
                if (sd > farBound) {
                    fragColor = encodeGeometryData(
                        vec2(0.0), 0.0, uThickness, 0.0);
                    earlyOut = true;
                    break;
                }
            }
        } else if (tap == 1) {
            sdPX = val;
        } else if (tap == 2) {
            sdMX = val;
        } else if (tap == 3) {
            sdPY = val;
        } else {
            sdMY = val;
        }
    }

    if (!earlyOut) {

    // Span is 2.0 * stepDist, so divide by it for the unit gradient.
    float dx = (sdPX - sdMX) / (2.0 * stepDist);
    float dy = (sdPY - sdMY) / (2.0 * stepDist);

    float gradMag = sqrt(dx * dx + dy * dy);
    // Normalize the SDF using the gradient magnitude. In multi-shape metaball
    // saddle regions gradMag -> 0, so clamp the divisor below 0.85 to prevent
    // distance spikes and preserve seam-free unnormalized saddle refraction.
    float safeGrad = (numShapes > 1) ? max(gradMag, 0.85) : gradMag;
    float sdN = (safeGrad > 0.1) ? sd / safeGrad : sd;
    sdN -= edgePad;

    vec2 gradUnit = (gradMag > 1e-4) ? vec2(dx, dy) / gradMag : vec2(0.0);
    // For single native frosted platters (uNativeEdge == 1, squircle or
    // roundrect), preserve exact silhouette distance sdN while computing the
    // surface normal direction from CoreAnimation's rounder 5/3 * r box + 0.5
    // gradientOvalization above 64..72 pt. Classic, custom, clear lenses
    // (uNativeEdge == 2), and multi-shape metaball necks keep exact gradUnit.
    bool useNativePlatterGrad = (numShapes == 1) &&
                                (uNativeEdge > 0.5 && uNativeEdge < 1.5) &&
                                (uShapeData[0] == 1.0 || uShapeData[0] == 3.0);
    vec2 surfaceDir = useNativePlatterGrad
        ? nativePlatterNormal(
              fragCoord,
              vec2(uShapeData[1], uShapeData[2]),
              vec2(uShapeData[3], uShapeData[4]),
              uShapeData[5],
              uShapeData[6],
              uDpr)
        : gradUnit;
    float foregroundAlpha = smoothstep(smoothing * 0.5, -smoothing * 0.5, sdN);
    if (foregroundAlpha < 0.01) {
        // Store the continuous outward normal in RG even when alpha == 0 so
        // hardware bilinear filtering (FilterQuality.medium) across the outer
        // edge never blends valid normals with RG=(0,0) (which decodes to (-1,-1)).
        fragColor = encodeGeometryData(surfaceDir, 0.0, uThickness, 0.0);
    } else if (uThickness <= 0.0) {
        fragColor = encodeGeometryData(surfaceDir, 0.0, 1.0, 0.0);
    } else {
        float n_cos = max(uThickness + sdN, 0.0) / uThickness;
        float n_sin = sqrt(max(0.0, 1.0 - n_cos * n_cos));

        // True surface normal from the SDF gradient — this is what we store.
        // In blend-group neck zones the displacement vector diverges from this
        // normal, which is why storing the normal (not displacement) fixes lighting.
        vec2 normalXY = useNativePlatterGrad
            ? (surfaceDir * n_cos)
            : vec2(dx * n_cos, dy * n_cos);
        vec3 normal = normalize(vec3(normalXY, n_sin));

        // Fragments just outside the silhouette (0 <= sdN < smoothing * 0.5)
        // still carry the outer half of the smoothstep's AA coverage. The dome
        // meets the ground plane there — rimDist is 0 and the surface normal is
        // horizontal along the gradient (the n_sin == 0 limit of the same
        // profile), so the texel stays continuous with the rim while alpha
        // ramps to 0. Clearing alpha at the SDF edge instead truncates the band
        // at its midpoint — a hard ~0.5 → 0 step that stair-steps the rounded
        // silhouette, most visibly when the matte is resampled under the
        // indicator's drag/stretch transform.
        if (sdN >= 0.0) {
            vec2 edgeNormal = length(normal.xy) > 1e-4 ? normal.xy : surfaceDir;
            fragColor =
                encodeGeometryData(edgeNormal, 0.0, uThickness, foregroundAlpha);
        } else {
            float rimDist = clamp(-sdN, 0.0, uThickness);

            // Encode normal.xy + linear rimDist progression + alpha.
            // The render pass recomputes displacement = refract(incident, normal, 1/n)
            // and circular-arc height from linear rimDist/uThickness with zero 8-bit
            // sqrt() quantization stepping near the rim.
            fragColor = encodeGeometryData(normal.xy, rimDist, uThickness, foregroundAlpha);
        }
    }
    } // end !earlyOut
}
