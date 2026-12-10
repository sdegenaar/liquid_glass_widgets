// Copyright 2026, Sebastian Degenaar for pixel-innovations.com (liquid_glass_widgets)
//
// SPDX-License-Identifier: MIT

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Internal inherited transport carrying a per-control smoothed backdrop
/// luminance [ValueListenable] (`L_bar ∈ [0.0, 1.0]`, or `null` before the
/// first sample / when bypassed via `brightnessOverride`).
///
/// Passing the listenable *identity* rather than the raw double lets render
/// objects (`LiquidGlassRenderObject` and `_RenderLightweightGlass`) listen
/// directly and call `markNeedsPaint()` only when `h <= 64 pt`, avoiding full
/// widget-subtree rebuilds across every tick of the critically damped spring.
class GlassBackdropLumaScope extends InheritedWidget {
  /// Creates a backdrop luminance scope publishing [lumaListenable].
  const GlassBackdropLumaScope({
    required this.lumaListenable,
    required super.child,
    super.key,
  });

  /// Smoothed mean sRGB backdrop luminance for the enclosing adaptive control.
  final ValueListenable<double?> lumaListenable;

  /// Returns the enclosing [lumaListenable], registering a dependency on the
  /// scope identity (never firing on luminance value ticks), or `null` when no
  /// adaptive brightness consumer is above [context].
  static ValueListenable<double?>? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<GlassBackdropLumaScope>()
        ?.lumaListenable;
  }

  @override
  bool updateShouldNotify(GlassBackdropLumaScope oldWidget) =>
      lumaListenable != oldWidget.lumaListenable;
}
