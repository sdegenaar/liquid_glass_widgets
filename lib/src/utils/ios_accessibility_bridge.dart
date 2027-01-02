import 'dart:async';

import 'package:flutter/foundation.dart'
    show
        TargetPlatform,
        ValueListenable,
        VoidCallback,
        defaultTargetPlatform,
        kIsWeb,
        visibleForTesting;
import 'package:flutter/services.dart';

/// Bridges native iOS `UIAccessibility.isReduceTransparencyEnabled` to Dart.
///
/// Flutter does not yet expose iOS's Reduce Transparency setting through
/// `MediaQuery` / `AccessibilityFeatures` (`flutter/flutter#190318`). On iOS,
/// this package's native Swift plugin reads
/// `UIAccessibility.isReduceTransparencyEnabled` directly and pushes live
/// updates on `UIAccessibility.reduceTransparencyStatusDidChangeNotification`.
///
/// Implements [ValueListenable] without extending `ChangeNotifier` so the
/// process-wide singleton never triggers `LeakTesting` in consumer test suites.
///
/// When unavailable (non-iOS platforms, web, headless unit tests without a
/// mocked channel, or add-to-app embedders without plugin registration),
/// [value] stays `null` so callers fall back cleanly to
/// `MediaQuery.highContrastOf`.
class IosAccessibilityBridge implements ValueListenable<bool?> {
  IosAccessibilityBridge._();

  /// The process-wide bridge instance.
  static final IosAccessibilityBridge instance = IosAccessibilityBridge._();

  static const MethodChannel _channel =
      MethodChannel('liquid_glass_widgets/accessibility');

  final Set<VoidCallback> _listeners = <VoidCallback>{};
  bool _observing = false;
  Future<void>? _initialLoad;
  bool? _value;

  @override
  bool? get value => _value;

  @override
  void addListener(VoidCallback listener) {
    _listeners.add(listener);
  }

  @override
  void removeListener(VoidCallback listener) {
    _listeners.remove(listener);
  }

  void _setValue(bool? next) {
    if (_value == next) return;
    _value = next;
    for (final listener in List<VoidCallback>.of(_listeners)) {
      listener();
    }
  }

  /// Starts observing native iOS Reduce Transparency if on iOS and not already
  /// observing.
  ///
  /// Safe to call repeatedly; leaves [value] as `null` when the native plugin
  /// is not registered.
  void observe() {
    unawaited(ensureInitialized());
  }

  /// Ensures native iOS Reduce Transparency observation is started and awaits
  /// the initial platform read so frame 0 has the exact OS value without a
  /// fallback transition.
  ///
  /// Returns immediately on non-iOS platforms, web, or when already loaded.
  Future<void> ensureInitialized() {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.iOS) {
      return Future<void>.value();
    }
    if (_observing) {
      return _initialLoad ?? Future<void>.value();
    }
    _observing = true;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'didChange' && call.arguments is bool) {
        _setValue(call.arguments as bool);
      }
    });
    final future = _observe();
    _initialLoad = future;
    return future;
  }

  Future<void> _observe() async {
    try {
      final enabled = await _channel.invokeMethod<bool>('observe');
      if (enabled != null && _observing) {
        _setValue(enabled);
      }
    } on MissingPluginException {
      // Plugin not registered (e.g. unit tests or non-plugin embedders); keep
      // `value == null` so callers fall back to `MediaQuery.highContrastOf`.
    } on PlatformException {
      // Unexpected platform error; fall back cleanly without crashing startup.
    }
  }

  /// Stops observing and clears cached state between tests.
  @visibleForTesting
  void debugReset() {
    _channel.setMethodCallHandler(null);
    _observing = false;
    _initialLoad = null;
    _value = null;
  }
}
