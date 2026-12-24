# Performance & Benchmarks

> Measured on physical **iPhone 16 Pro** (`iPhone17,1`, 120 Hz ProMotion, iOS 27.2.1, Flutter 3.50.1, Impeller Metal) in `flutter drive --profile` mode.

`liquid_glass_widgets` is engineered to hold **120 Hz** on modern mobile GPUs while keeping memory overhead low and scaling down gracefully on Skia, Web, and mid-range Android devices.

---

## Practical Performance Rules

If you only follow four rules in your app, you will get nearly all of the library's 120 Hz headroom automatically:

1. **Use `GlassScaffold` for screens with bars.** It mounts a scoped `GlassBackdropGroup.hoisted` layer between your body content and floating chrome, collapsing `N` non-overlapping bars and buttons from `N + 1` full-screen Impeller framebuffer copies down to **2** (1 shared frost read + 1 shared glass read).
2. **Use `GlassSurfaceStyle.solid` for dense scrolling feed cards.** Native iOS 26 / 27 reserves refractive glass for floating navigation chrome, controls, and overlays while keeping inset-grouped list cards opaque (`0` shaders, `0` blur passes). Child controls inside solid cards inherit `solid` automatically, while `GlassSwitch`, `GlassSlider`, and `GlassSegmentedControl` keep their full lifted glass lens on touch.
3. **Wrap custom scrolling glass lists in `GlassBackdropGroup.hoisted`.** If your design intentionally scrolls multiple refractive glass cards over a shared photo or gradient backdrop, `GlassBackdropGroup.hoisted(backdrop:, overlay:)` shares Pass-1 frost and Pass-2 backdrop reads across all visible non-overlapping cards with zero post-frame repaints during scroll.
4. **Opt overlapping floating overlays out of ancestor groups.** `GlassMenu`, `GlassPopover`, and `GlassModalSheet` do this automatically. For custom overlays that sit above other glass surfaces, wrap them in `GlassBackdropGroup(enabled: false, child: ...)` so they sample the live pixels directly behind them.

---

## Physical Device Benchmarks (iPhone 16 Pro, 120 Hz)

All measurements compare `v1.24.0` against `v1.25.0` using the reproducible integration harness in [`example/integration_test/perf_glass_test.dart`](../example/integration_test/perf_glass_test.dart) (`BENCH_ROUNDS=1`, sustained multi-fling scrolling over high-contrast photo and headline lists).

### Light Mode (`v1.24.0` → `v1.25.0`)

| Scene | Style | Raster avg (ms) | Raster p90 (ms) | GPU avg (ms) | VRAM (MB) | Missed frames (16 ms)* |
| :--- | :--- | ---: | ---: | ---: | ---: | ---: |
| `scaffold_hoist` (App bar + tab bar over scrolling feed) | `ios27` | 2.18 → **2.03** (-6.9%) | 2.56 → **2.33** | 6.37 → **6.47** | 66.8 → **61.8** (-7.5%) | 0 → **0** *(120 Hz)* |
| `scaffold_hoist` (App bar + tab bar over scrolling feed) | `ios26` | 2.08 → **2.00** (-3.8%) | 2.44 → **2.24** | 6.44 → **6.34** | 65.0 → **60.0** (-7.7%) | 0 → **0** *(120 Hz)* |
| `hoisted_cards` (Scrolling cards in `GlassBackdropGroup.hoisted`) | `ios27` | 16.50 → **2.69** (**-83.7%**) | 33.60 → **3.20** | 26.71 → **6.01** (**-77.5%**) | 189.2 → **126.4** (-33.2%) | 462 → **0** *(120 Hz)* |
| `hoisted_cards` (Scrolling cards in `GlassBackdropGroup.hoisted`) | `ios26` | 9.46 → **2.53** (**-73.3%**) | 16.30 → **3.06** | 14.44 → **6.21** (**-57.0%**) | 179.6 → **127.2** (-29.2%) | 142 → **0** *(120 Hz)* |
| `cards` (Unhoisted scrolling glass card list) | `ios27` | 21.44 → **11.94** (**-44.3%**) | 27.48 → **12.57** | 23.86 → **14.33** (**-39.9%**) | 352.9 → **171.8** (**-51.3%**) | 692 → **0** |
| `cards` (Unhoisted scrolling glass card list) | `ios26` | 22.97 → **13.39** (**-41.7%**) | 23.82 → **13.75** | 25.82 → **16.41** (**-36.4%**) | 347.1 → **176.1** (**-49.3%**) | 668 → **0** |
| `large_cards` (Unhoisted 172 pt glass card list) | `ios27` | 24.54 → **8.87** (**-63.8%**) | 26.25 → **9.66** | 27.25 → **11.42** (**-58.1%**) | 413.5 → **207.9** (**-49.7%**) | 636 → **0** |
| `large_cards` (Unhoisted 172 pt glass card list) | `ios26` | 19.76 → **10.20** (**-48.4%**) | 21.20 → **11.06** | 22.35 → **13.16** (**-41.1%**) | 418.3 → **204.8** (**-51.0%**) | 723 → **0** |

### Dark Mode (`v1.24.0` → `v1.25.0`)

| Scene | Style | Raster avg (ms) | Raster p90 (ms) | GPU avg (ms) | VRAM (MB) | Missed frames (16 ms)* |
| :--- | :--- | ---: | ---: | ---: | ---: | ---: |
| `scaffold_hoist` (App bar + tab bar over scrolling feed) | `ios27` | 2.04 → **1.95** (-4.1%) | 2.36 → **2.23** | 6.52 → **6.56** | 61.8 → **61.8** | 0 → **0** *(120 Hz)* |
| `scaffold_hoist` (App bar + tab bar over scrolling feed) | `ios26` | 2.15 → **1.93** (-10.1%) | 2.54 → **2.22** | 6.51 → **6.38** | 60.0 → **60.0** | 0 → **0** *(120 Hz)* |
| `hoisted_cards` (Scrolling cards in `GlassBackdropGroup.hoisted`) | `ios27` | 15.72 → **2.54** (**-83.8%**) | 33.25 → **3.02** | 25.92 → **5.99** (**-76.9%**) | 139.2 → **125.3** (-10.0%) | 437 → **0** *(120 Hz)* |
| `hoisted_cards` (Scrolling cards in `GlassBackdropGroup.hoisted`) | `ios26` | 9.20 → **2.37** (**-74.2%**) | 17.24 → **2.90** | 13.71 → **6.32** (**-53.9%**) | 131.3 → **125.4** (-4.5%) | 179 → **0** *(120 Hz)* |
| `cards` (Unhoisted scrolling glass card list) | `ios27` | 16.53 → **11.50** (**-30.4%**) | 17.49 → **12.05** | 19.44 → **13.83** (**-28.8%**) | 171.6 → **167.4** | 659 → **0** |
| `cards` (Unhoisted scrolling glass card list) | `ios26` | 19.26 → **13.07** (**-32.2%**) | 20.18 → **13.40** | 22.55 → **16.03** (**-28.9%**) | 176.9 → **176.6** | 757 → **1** |
| `large_cards` (Unhoisted 172 pt glass card list) | `ios27` | 19.96 → **9.64** (**-51.7%**) | 21.15 → **13.40** | 23.21 → **12.74** (**-45.1%**) | 202.9 → **206.3** | 743 → **2** |
| `large_cards` (Unhoisted 172 pt glass card list) | `ios26` | 16.77 → **9.98** (**-40.5%**) | 17.71 → **10.85** | 20.25 → **12.85** (**-36.5%**) | 209.3 → **204.6** | 684 → **0** |

> *\*Flutter's `TimelineSummary.missed_frame_rasterizer_budget_count` counts frames over the hardcoded **16 ms (60 Hz)** budget. Rows tagged **(120 Hz)** also stayed strictly under the **8.33 ms (120 Hz)** ProMotion frame budget across every frame — worst single raster frame on `hoisted_cards | ios27` was **4.71 ms** Light (1,609 frames) and **6.59 ms** Dark (1,623 frames), and **3.70 ms** / **3.82 ms** on `scaffold_hoist | ios27`.*

---

## How the Engine Stays Fast

- **2-Read Hoisted Backdrop Grouping (`GlassBackdropGroup.hoisted`):** Non-overlapping floating bars and scrolling list surfaces lift Pass-1 frost into a single shared container (`frostKey`) and share Pass-2 reads (`glassKey`), reducing `N` surfaces from `N + 1` full-screen framebuffer copies to **2**. Moving hoisted surfaces synchronize Pass-1 translation, `FrostRows` phase, viewport clips, and live overlap checks during compositing with zero post-frame repaints, detach off-screen `ListView` `cacheExtent` layers until re-entry, and suppress peer repaint storms as cards mount or unmount.
- **Zero-VRAM Analytical Light-Mode Shadows:** Single uniform-radius glass shapes (`GlassContainer.card`, buttons, bars, dialogs, menus, popovers) render Light-mode drop shadows via Impeller's closed-form analytical `RRectBlurContents` (`canvas.drawRRect` + `MaskFilter.blur`) clipped strictly outside the cached shape path with an even-odd stencil clip — eliminating `saveLayer`s, 3× DPR offscreen Gaussian blur passes, and ~170–213 MB of scrolling Light-mode VRAM. Blended metaballs and asymmetric sheets keep exact geometry-matte shadows.
- **Single-Pass Frost & Tighter iOS 27 Ghost Kernels:** All `GlassStyle.ios26` surfaces, overlay platters, and large iOS 27 cards (`h >= 160 pt`) bypass odd-row `FrostRows` clip tessellation and read a single full-resolution blurred cloud (**1 tap/px** on flat interiors). Small and medium iOS 27 controls (`h <= 64 pt`) use 4-row Voronoi-mass ghost disks (**16 taps** at 2× DPR, **20 taps** at 3× DPR — `-40%` texture fetches at 3× with `< 0.35/255` mean RGB delta).
- **Conditional Flutter `>=3.50.0` Hardware Bilinear Sampling:** Probes `ImageFilter.shader(..., filterQuality: FilterQuality.low)` once via a cached constructor tear-off (staying source-compatible with Flutter `>=3.41.0`) to collapse manual 4-tap bilinear reads to **1 hardware tap (-75%)** on clear glass, lifted `nativeLens` chromatic rims (`12 → 3 taps/px`), and curved bevels, while upgrading `LensContentWarp` and `ProgressiveBlur` to hardware bilinear filtering.
- **Cached SDF Geometry & Lazy-Mounted Lenses:** Multi-shape SDF mattes and normals are baked once per layout change via an order-independent `O(N)` 2-nearest smooth union (`0` per-frame SDF evaluations when stationary). `GlassSwitch`, `GlassSlider`, and `GlassSegmentedControl` mount **0 active shader layers at rest**, creating their lifted optical lens only while pressed or dragged.
- **Off-Screen Viewport Culling:** Premium glass surfaces more than `96 pt` outside a clipping scrollable viewport (such as long `SingleChildScrollView`s or wide `cacheExtent`s) skip `toImageSync` matte builds, shadow baking, and `BackdropFilterLayer` creation until approaching the pre-warm band.

---

## Runtime Adaptive Quality & Diagnostics

- **Adaptive Runtime Quality (`GlassAdaptiveScope` / `adaptiveQuality: true`, `@experimental`):** Benchmarks real raster frame timings and steps down (`GlassScrollEdgeStyle.blur` → `.soft` first, then `premium` → frost-off → `standard` → `minimal`) under sustained thermal throttling, with optional `minimalOpacity` contrast floors. See [`ADAPTIVE_QUALITY.md`](ADAPTIVE_QUALITY.md).
- **Debug GPU Budget Monitor (`GlassPerformanceMonitor`):** Automatically active in debug/profile builds (`0` cost in release) to flag over-budget `premium` glass frames with actionable diagnostics. Disable during synthetic benchmarks with `LiquidGlassWidgets.initialize(enablePerformanceMonitor: false)`.
- **Gyroscope & Motion Specular (`GlassMotionScope`):** Feed a stream of radian angles into `GlassMotionScope(lightAngle: ...)` to drive dynamic specular highlight angles across a subtree.

---

## Reproducing the Benchmarks

Run on a **physical iOS or Android device** in profile mode (simulators only run debug builds and do not reflect mobile GPU timings):

```bash
cd example

# Light mode (12 scenes, ~4 min)
flutter drive --profile --no-dds --endless-trace-buffer -d <device-id> \
  --driver=test_driver/perf_glass_driver.dart \
  --target=integration_test/perf_glass_test.dart \
  --dart-define=BENCH_ROUNDS=1 \
  --dart-define=BENCH_DARK=false \
  --dart-define=BENCH_CONFIGS=ios27,ios26_style,ios27_noblur \
  --dart-define=BENCH_SCENES=scaffold_hoist,cards,large_cards,hoisted_cards

# Dark mode (12 scenes, ~4 min)
flutter drive --profile --no-dds --endless-trace-buffer -d <device-id> \
  --driver=test_driver/perf_glass_driver.dart \
  --target=integration_test/perf_glass_test.dart \
  --dart-define=BENCH_ROUNDS=1 \
  --dart-define=BENCH_DARK=true \
  --dart-define=BENCH_CONFIGS=ios27,ios26_style,ios27_noblur \
  --dart-define=BENCH_SCENES=scaffold_hoist,cards,large_cards,hoisted_cards

# Real-Impeller memory soak test (20 overlay/sheet/quality cycles, checks flat RSS)
flutter test integration_test/memory_soak_test.dart -d <device-id> --profile
```

Summaries are saved as JSON files under `example/build/glass-perf/`. For optical equations and shader invariants, see [`IOS26_27_OPTICS_SPEC.md`](IOS26_27_OPTICS_SPEC.md) and [`ARCHITECTURE.md`](ARCHITECTURE.md).
