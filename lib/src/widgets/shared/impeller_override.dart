import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show kDebugMode, visibleForTesting;

/// Test-only override for [isImpellerShaderFilterSupported] so VM widget tests
/// (which run on Skia where `ui.ImageFilter.isShaderFilterSupported` is
/// `false`) can deterministically exercise Impeller-only widget branches in
/// [AdaptiveGlass].
///
/// Ignored in release/profile builds so AOT and dart2js constant-fold
/// [isImpellerShaderFilterSupported] directly to
/// `ui.ImageFilter.isShaderFilterSupported`.
@visibleForTesting
bool? debugOverrideImpellerShaderFilterSupported;

/// Whether Impeller shader filters are supported in the active renderer.
bool get isImpellerShaderFilterSupported => kDebugMode
    ? (debugOverrideImpellerShaderFilterSupported ??
        ui.ImageFilter.isShaderFilterSupported)
    : ui.ImageFilter.isShaderFilterSupported;
