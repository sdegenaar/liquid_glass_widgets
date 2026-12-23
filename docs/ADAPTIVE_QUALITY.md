# Adaptive Quality — Threshold Calibration

`GlassAdaptiveScope` (enabled via `wrap(adaptiveQuality: true)`) automatically
benchmarks the device at startup and adjusts rendering quality in real time.
It is `@experimental` because its Phase 2 timing thresholds are based on limited
community data and have not yet been validated across the full Android device
landscape.

## Current defaults

| P75 warmup | Quality assigned |
|---|---|
| < 20 ms | `premium` *(based on 1 report — please share yours)* |
| 20–28 ms | `standard` *(provisional — no real-device data yet)* |
| > 28 ms | `minimal` |

## 📊 Help us tune the thresholds — takes 2 minutes

If you use `adaptiveQuality: true`, please post your results to our
[Threshold Calibration Discussion](https://github.com/sdegenaar/liquid_glass_widgets/discussions)
with the snippet below. Every report directly informs the threshold calibration
and gets us closer to removing `@experimental`.

```dart
// Add to your GlassAdaptiveScopeConfig while testing — remove before shipping:

// Option A: zero-wiring (recommended for quick reports)
GlassAdaptiveScopeConfig(
  debugLogDiagnostics: true, // prints to console in debug builds only
)

// Option B: custom handler for analytics
GlassAdaptiveScopeConfig(
  onDiagnostic: (d) {
    // d.reason, d.p75Ms, d.p95Ms, d.framesMeasured, d.phase are all set
    debugPrint('📊 ${d.from.name} → ${d.to.name} | reason: ${d.reason.name} | P75: ${d.p75Ms?.toStringAsFixed(1)}ms');
  },
)
```

Please include your **device model**, **Flutter version**, and **observed P75 ms**
in your discussion post. Thank you 🙏

---

## Persisting Settled Quality Across Cold Starts

Within a single app process, `GlassAdaptiveScope` caches the settled quality automatically. Across cold starts, you can restore a saved tier with `initialQuality` to skip Phase 2 warm-up on repeat launches.

Because `initialQuality` skips warm-up, **do not persist it indefinitely without an expiry** — otherwise a single disturbed launch (thermal throttling, background work, or first-launch shader compilation) would stay locked on every later launch. Store a timestamp and app version alongside the verdict, and persist from `onDiagnostic` (skipping `restoredFromCache` so cold-start restores do not refresh the timestamp and defeat the TTL; `warmupComplete` also refreshes fast devices that stay at `premium`):

```dart
const kQualityTtl = Duration(days: 7);
const kAppVersion = '1.0.0'; // read from package_info_plus or --dart-define

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final prefs = await SharedPreferences.getInstance();
  final saved = prefs.getString('glass_quality');
  final savedAtMs = prefs.getInt('glass_quality_saved_at');
  final savedVersion = prefs.getString('glass_quality_version');
  final nowMs = DateTime.now().millisecondsSinceEpoch;
  final ageMs = savedAtMs == null ? null : nowMs - savedAtMs;
  final isFresh = saved != null &&
      savedVersion == kAppVersion &&
      ageMs != null &&
      ageMs >= 0 &&
      ageMs < kQualityTtl.inMilliseconds;
  final initial = isFresh ? GlassQuality.values.asNameMap()[saved] : null;

  await LiquidGlassWidgets.initialize();

  runApp(LiquidGlassWidgets.wrap(
    child: const MyApp(),
    adaptiveQuality: true,
    adaptiveConfig: GlassAdaptiveScopeConfig(
      initialQuality: initial,
      allowStepUp: true,
      onDiagnostic: (d) {
        if (d.reason == GlassQualityChangeReason.restoredFromCache) return;
        prefs.setString('glass_quality', d.to.name);
        prefs.setInt(
          'glass_quality_saved_at',
          DateTime.now().millisecondsSinceEpoch,
        );
        prefs.setString('glass_quality_version', kAppVersion);
      },
    ),
  ));
}
```

## High-Refresh-Rate Displays (90 / 120 / 144 Hz)

`GlassAdaptiveScope` automatically scales its Phase 2 warm-up and Phase 3 monitoring frame windows in proportion to the display's refresh rate (`View.maybeOf(context)?.display.refreshRate`), keeping evaluation durations wall-clock consistent so short frame bursts on 120 Hz ProMotion or 144 Hz Android panels do not trigger premature demotion.

By default, timing thresholds remain anchored to the `60 Hz` budget (`16.67 ms`) so existing apps keep identical calibration behavior. To enforce strict native refresh-rate budgets (for example targeting `8.33 ms` at `120 Hz` with additive warm-up headroom), opt in via `adaptToDisplayRefreshRate: true` on `GlassAdaptiveScope` or `GlassAdaptiveScopeConfig`:

```dart
LiquidGlassWidgets.wrap(
  child: const MyApp(),
  adaptiveQuality: true,
  adaptiveConfig: const GlassAdaptiveScopeConfig(
    adaptToDisplayRefreshRate: true,
  ),
)
```

If you use `GlassPerformanceMonitor` directly outside `GlassAdaptiveScope`, call `GlassPerformanceMonitor.configureForRefreshRate(refreshRate)` to align its frame-budget thresholds with the active display.

---

## Scroll Edges and App Bar Degradation

`GlassAdaptiveScope` prioritizes preserving core glass surfaces over peripheral scroll-edge blur:

- `GlassScrollEdgeEffect(style: GlassScrollEdgeStyle.blur)` (and `GlassScaffold(edgeStyle: GlassScrollEdgeStyle.blur)`) automatically degrades to `GlassScrollEdgeStyle.soft` **first** under sustained raster pressure — before stepping down `frostStep` or glass quality tiers (`premium` / `standard`) — whenever at least one visible `.blur` edge is active in the scope, and always at `GlassQuality.minimal`. On recovery, core glass tiers recover first before `.blur` re-enables, preventing oscillation without remounting the scroll body.
- `GlassAppBar(surfaceStyle: GlassAppBarSurfaceStyle.automatic)` inside `GlassScaffold` automatically yields to the scaffold's lightweight `.soft` top fade at `GlassQuality.minimal` (when top edge fading is enabled). Standalone `GlassAppBar` instances and explicit `GlassAppBarSurfaceStyle.fullBlur` bars skip their scroll-under `BackdropFilter` at `GlassQuality.minimal` and paint a legible translucent tint + hairline (respecting `GlassAdaptiveScope.minimalOpacity` when set).

---

## Pausing Measurement During Heavy App Work

If your app performs heavy CPU/GPU work of its own (e.g., decoding a large file or loading an on-device model), pause frame measurement so the temporary slowdown is not mistaken for GPU pressure:

```dart
final hold = GlassAdaptiveScope.holdMeasurement();
try {
  await heavyWork();
} finally {
  hold.release();
}
```
