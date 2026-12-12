import 'package:flutter/foundation.dart'
    show kDebugMode, kIsWeb, visibleForTesting;

/// Test-only override for [useWebOvalClip] so VM widget tests can exercise
/// both the Web CanvasKit (`ClipOval`) path and the native (`ClipRRect` /
/// `ClipPath`) path deterministically.
///
/// Ignored in release/profile builds so AOT and dart2js constant-fold
/// [useWebOvalClip] directly to [kIsWeb].
@visibleForTesting
bool? debugOverrideWebOvalClip;

/// Whether `LiquidOval` should clip via [ClipOval] (and cast shadows via
/// `ShapeDecoration(shape: OvalBorder())`) rather than `ClipRRect(9999)` or
/// `ClipPath`.
///
/// On Web (CanvasKit), the large `9999` radius used by the iOS PlatformView
/// clip-forwarding workaround (Flutter PR #177551) breaks path clipping, and
/// native `ClipOval` uses Skia's analytic oval clip directly. Off-web, the
/// `#177551` `ClipRRect` workaround for `platformViewBackdrop: true` and the
/// exact `ClipPath` fallback remain unchanged.
bool get useWebOvalClip =>
    kDebugMode ? (debugOverrideWebOvalClip ?? kIsWeb) : kIsWeb;
