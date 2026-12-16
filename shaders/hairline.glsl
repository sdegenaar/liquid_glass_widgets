// Copyright 2026, Sebastian Degenaar for pixel-innovations.com (liquid_glass_widgets)
//
// SPDX-License-Identifier: MIT
//
// iOS 27 hairline outline coverage, shared by the Premium and Standard
// render shaders.

#ifndef HAIRLINE_GLSL
#define HAIRLINE_GLSL

// How much of one pixel the iOS 27 hairline outline covers, as a share of the
// part of the pixel the glass covers.
//
// [inside] is the pixel centre's distance inside the silhouette and [width]
// the line's width, both in physical pixels. The silhouette is box-filtered
// (coverage clamp(inside + 0.5, 0, 1)), so the line's share is its own
// box-filtered coverage divided by the silhouette's. That keeps the amount of
// line per unit of perimeter the same wherever the pixel grid falls on a
// curved edge. A thresholded line narrower than a pixel cannot do that: at 1x
// some edge pixels land on it and their neighbours miss it, and the outline
// breaks up into dots.
float hairlineCoverage(float inside, float width) {
    return inside < 0.5
        ? clamp(width / max(inside + 0.5, 1e-3), 0.0, 1.0)
        : clamp(width + 0.5 - inside, 0.0, 1.0);
}

#endif
