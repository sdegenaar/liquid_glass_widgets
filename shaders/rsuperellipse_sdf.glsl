// Copyright 2013 The Flutter Authors. All rights reserved.
// Copyright 2026, Sebastian Degenaar for pixel-innovations.com (liquid_glass_widgets)
//
// SPDX-License-Identifier: BSD-3-Clause AND MIT
//
// Exact GLSL port of Flutter Impeller's `RoundSuperellipseParam`
// (`engine/src/flutter/impeller/geometry/round_superellipse_param.cc`) paired
// with `rsuperellipse_blur.frag` rim-band blending into `sdfRRect`.
//
// Properties:
//   • Zero-level boundary (`sd == 0`) matches `ClipRSuperellipse` /
//     `RoundedSuperellipseBorder` to machine precision across squares,
//     rounded rectangles, and wide/tall full pills (`r >= min(b.x, b.y)`).
//   • Outward unit normal is C1-continuous across both the superellipse-to-arc
//     junction `J` and the 45-degree octant bisector `M`.
//   • Smoothly relaxes into exact Euclidean `sdfRRect` beyond `0.65 * r` from
//     the boundary so interior centers of curvature never create gradient
//     singularities or break `unitGradBound`.
//   • Zero dynamic array indexing and zero loops (SkSL / SPIR-V / HLSL safe).

#ifndef LGR_RSUPERELLIPSE_SDF_GLSL
#define LGR_RSUPERELLIPSE_SDF_GLSL

float _rsePow(float x, float n) {
    return x <= 1e-6 ? 0.0 : exp2(n * log2(x));
}

// Lookup table from `impeller::ComputeNAndXj` (`round_superellipse_param.cc`),
// expressed with literal branch intervals so SkSL / glslang sees only constants.
// Returns `vec2(n, xJ / a)`.
vec2 _rseComputeNAndXj(float ratio) {
    if (ratio > 5.0) {
        float dr = min(ratio, 1024.0) - 5.0;
        float n = 1.55959939 * dr + 6.43023796;
        float kxj = 0.52280719 * dr + 2.98020421;
        return vec2(n, 1.0 - 1.0 / kxj);
    }
    float rc = clamp(ratio, 2.0, 5.0);
    float n0; float n1; float k0; float k1; float f;
    if (rc < 2.1) {
        f = (rc - 2.0) * 10.0;
        n0 = 2.00000000; n1 = 2.18349805; k0 = 1.13276676; k1 = 1.20311921;
    } else if (rc < 2.2) {
        f = (rc - 2.1) * 10.0;
        n0 = 2.18349805; n1 = 2.33888662; k0 = 1.20311921; k1 = 1.28698796;
    } else if (rc < 2.3) {
        f = (rc - 2.2) * 10.0;
        n0 = 2.33888662; n1 = 2.48660575; k0 = 1.28698796; k1 = 1.36351941;
    } else if (rc < 2.4) {
        f = (rc - 2.3) * 10.0;
        n0 = 2.48660575; n1 = 2.62226596; k0 = 1.36351941; k1 = 1.44717976;
    } else if (rc < 2.5) {
        f = (rc - 2.4) * 10.0;
        n0 = 2.62226596; n1 = 2.75148990; k0 = 1.44717976; k1 = 1.53385819;
    } else if (rc < 3.0) {
        f = (rc - 2.5) * 2.0;
        n0 = 2.75148990; n1 = 3.36298265; k0 = 1.53385819; k1 = 1.98288283;
    } else if (rc < 3.5) {
        f = (rc - 3.0) * 2.0;
        n0 = 3.36298265; n1 = 4.08649929; k0 = 1.98288283; k1 = 2.23811846;
    } else if (rc < 4.0) {
        f = (rc - 3.5) * 2.0;
        n0 = 4.08649929; n1 = 4.85481134; k0 = 2.23811846; k1 = 2.47563463;
    } else if (rc < 4.5) {
        f = (rc - 4.0) * 2.0;
        n0 = 4.85481134; n1 = 5.62945551; k0 = 2.47563463; k1 = 2.72948597;
    } else {
        f = (rc - 4.5) * 2.0;
        n0 = 5.62945551; n1 = 6.43023796; k0 = 2.72948597; k1 = 2.98020421;
    }
    float n = mix(n0, n1, f);
    float kxj = mix(k0, k1, f);
    return vec2(n, 1.0 - 1.0 / kxj);
}

// Signed distance and outward unit normal for a single first-octant curve
// (`0 <= u.x <= u.y`, half-size `a`, corner radius `r`).
vec3 _rseOctantSDFGrad(vec2 u, float a, float r) {
    float ratio = (2.0 * a) / max(r, 1e-4);
    if (ratio <= 2.0001) {
        float uLen = length(u);
        vec2 gCirc = uLen > 1e-4 ? (u / uLen) : vec2(0.0, 1.0);
        return vec3(uLen - a, gCirc);
    }
    float g = 0.29289322 * r;
    vec2 nxj = _rseComputeNAndXj(ratio);
    float n = nxj.x;
    float xjFrac = nxj.y;
    float xJ = xjFrac * a;
    float yJ = _rsePow(max(1.0 - _rsePow(xjFrac, n), 1e-6), 1.0 / n) * a;
    float tanPhiJ = _rsePow(xJ / max(yJ, 1e-5), n - 1.0);
    float dDiag = (xJ - tanPhiJ * yJ) / max(1.0 - tanPhiJ, 1e-5);
    float arcR = (a - dDiag - g) * 1.41421356;
    float mCoord = a - g;

    vec2 jm = vec2(mCoord - xJ, mCoord - yJ);
    vec2 mid = 0.5 * vec2(xJ + mCoord, yJ + mCoord);
    float distJM = length(jm);
    float halfJM = 0.5 * distJM;
    float distCM = sqrt(max(arcR * arcR - halfJM * halfJM, 0.0));
    vec2 perp = distJM > 1e-5 ? (vec2(-jm.y, jm.x) / distJM) : vec2(-0.70710678, 0.70710678);
    vec2 arcC = mid - distCM * perp;

    vec2 v = u - arcC;
    vec2 cj = vec2(xJ, yJ) - arcC;
    if (v.x * cj.y - v.y * cj.x >= 0.0) {
        float vLen = length(v);
        vec2 gArc = vLen > 1e-5 ? (v / vLen) : vec2(0.70710678);
        return vec3(vLen - arcR, gArc);
    }

    float uMax = max(u.x, u.y);
    if (uMax <= 1e-5) {
        return vec3(-a, 0.0, 1.0);
    }
    vec2 un = u / uMax;
    float f = uMax * _rsePow(_rsePow(un.x, n) + _rsePow(un.y, n), 1.0 / n);
    vec2 rawG = vec2(
        u.x > 1e-5 ? _rsePow(u.x / f, n - 1.0) : 0.0,
        u.y > 1e-5 ? _rsePow(u.y / f, n - 1.0) : 0.0
    );
    float gLen = max(length(rawG), 1e-5);
    return vec3((f - a) / gLen, rawG / gLen);
}

// Signed distance and outward unit normal for a symmetric `RSuperellipse` of
// half-size `b` and corner radius `r`, centered at the origin.
vec3 rseSDFGrad(vec2 p, vec2 b, float r) {
    float boxShort = min(b.x, b.y);
    r = min(r, boxShort);
    vec2 q = abs(p) - b + vec2(r);
    vec2 m = max(q, vec2(0.0));
    float mLen = length(m);
    float dRRect = mLen + min(max(q.x, q.y), 0.0) - r;
    vec2 signP = vec2(p.x < 0.0 ? -1.0 : 1.0, p.y < 0.0 ? -1.0 : 1.0);
    vec2 gRRectLocal = (mLen > 1e-4)
        ? (m / mLen)
        : (q.x > q.y ? vec2(1.0, 0.0) : vec2(0.0, 1.0));
    if (r <= 1e-4) {
        return vec3(dRRect, signP * gRRectLocal);
    }

    float bandFull = min(3.0, 0.2 * r);
    float bandZero = max(bandFull + 4.0, 0.65 * r);
    float w = 1.0 - smoothstep(bandFull, bandZero, abs(dRRect));
    if (w <= 0.0) {
        return vec3(dRRect, signP * gRRectLocal);
    }

    vec2 ap = abs(p);
    float c = b.x - b.y;
    vec3 oct;
    vec2 gExactLocal;
    if (ap.x - ap.y <= c) {
        oct = _rseOctantSDFGrad(vec2(ap.x, ap.y + c), b.x, r);
        gExactLocal = oct.yz;
    } else {
        oct = _rseOctantSDFGrad(vec2(ap.y, ap.x - c), b.y, r);
        gExactLocal = vec2(oct.z, oct.y);
    }
    float sd = dRRect + w * (oct.x - dRRect);
    vec2 gMix = mix(gRRectLocal, gExactLocal, w);
    float gMixLen = length(gMix);
    vec2 gUnit = gMixLen > 1e-5 ? (gMix / gMixLen) : gExactLocal;
    return vec3(sd, signP * gUnit);
}

float rseSDF(vec2 p, vec2 b, float r) {
    return rseSDFGrad(p, b, r).x;
}

#endif // LGR_RSUPERELLIPSE_SDF_GLSL
