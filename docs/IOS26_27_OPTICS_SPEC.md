# iOS 26 / 27 Optics, Compositing & Parity Specification

> Last updated: 2026-12-14 (`v1.29.0`)

This internal engineering specification documents the CoreAnimation-calibrated Liquid Glass optical and compositing architecture shipped in `v1.23.0`, together with technical specifications for the post-`1.23.0` parity and polish items tracked in [`ROADMAP.md`](ROADMAP.md).

---

## Non-Negotiable Architecture Invariants

Every optical or component addition in this package must preserve these engine guarantees:

1. **Cross-Platform Shader Portability:** Every `.frag` file in `shaders/` must maintain a single-exit `main()`, compile-time constant loop bounds, literal array indexing (no dynamic uniform indexing), and zero `dFdx`/`dFdy`/`fwidth` calls — passing `scripts/validate_shaders.sh` across Impeller (Metal/Vulkan), SPIR-V, HLSL/ANGLE, and Web Wasm.
2. **Cached Static SDF Geometry:** Multi-shape SDF mattes and normals are baked once per layout change into `uGeometryTexture` ([`shaders/liquid_glass_geometry_blended.frag`](../shaders/liquid_glass_geometry_blended.frag)) — paying **zero** per-frame SDF evaluations when stationary. Never regress to uncached per-frame `O(N²)` SDF evaluation in render passes.
3. **Low-Tap Lifted Lenses & Hardware Bilinear Sampling:** Interactive indicator lenses (`nativeLens` + [`shaders/lens_content_warp.frag`](../shaders/lens_content_warp.frag)) must remain bounded at **≤ 25 texture taps/pixel** on the rim so mid-range mobile GPUs hold 120 Hz cleanly. On Flutter `>=3.50.0`, [`lib/src/engine/shader_image_filter.dart`](../lib/src/engine/shader_image_filter.dart) automatically detects `ImageFilter.shader(..., filterQuality: FilterQuality.low)` (preserving `>=3.41.0` compatibility) and sets `uNativeAberration.z = 1.0`, collapsing manual 4-tap `textureBilinear()` and full-shape bevel fetches to 1 hardware bilinear fetch (`12 → 3` taps on chromatic rims, `4 → 1` on curved bevels) while `LensContentWarp` and `ProgressiveBlur` gain hardware bilinear filtering at zero extra taps.
4. **Zero Third-Party Runtime Dependencies:** Pure Flutter SDK primitives only.

---

## Shipped Architecture (`v1.23.0`)

### 1. CoreAnimation `glassFace` & Directional `blurFill` Optics
- **Dart resolver:** [`lib/src/engine/glass_face_optics.dart`](../lib/src/engine/glass_face_optics.dart) (`resolveGlassFaceOptics`, `resolveEffectiveGlassThickness`, `ResolvedGlassFaceOptics`).
- **Shaders:** [`shaders/liquid_glass_render.frag`](../shaders/liquid_glass_render.frag) (`uFace` slots 54..57, `uFaceExtra` slots 58..61) and [`shaders/lightweight_glass.frag`](../shaders/lightweight_glass.frag) (`uFace` slots 39..42).
- **Luma-range face transform** (active when `uFace.y > uFace.x`, strictly no-op otherwise):
  1. Maps backdrop Rec. 709 luminance `l = dot(c, LUMA_WEIGHTS)` linearly into `[faceBlack, faceWhite]` while scaling chroma by `faceChroma`.
  2. Applies the SDR luminance ceiling `faceMaxLuma` (`uFace.z`) **before** mixing the signed white/black fill (`faceFillAlpha`, `uFace.w`), with `faceWhite == faceMaxLuma == 0.97` in Light Mode so bright backdrops stay luminous (`~249/255` on white) while faint grey text and grouped card edges keep a continuous non-zero luminance slope instead of flat-clipping (`#588`), and dark glass over vivid color blocks compresses cleanly into smoked dark glass (`maxLuma: 0.60 → 0.35`).
  3. Applies large-surface edge bleed (`bleedStrength`, `bleedSign`) scaling linearly from `h = 64 pt` to `h = 160 pt`.
- **Directional `blurFill` blend (`frostAt()`):** When `uFace` is active (`shaders/liquid_glass_render.frag`), `frostAt()` composites the refracted backdrop with the `8.0 pt` blur cloud using CoreAnimation's normal blend (`effectiveFrostOpacity`) followed by directional `Lighten` (`0.90` in Light Mode) or `Darken` (`0.75` in Dark Mode). In Light Mode, dark article headlines and sharp high-contrast thumbnails are lifted smoothly toward the blur cloud while vivid saturated surfaces and bright rim refractions stay crisp at zero extra GPU taps.
- **Size-adaptive scaling (`LiquidGlassSettings.sizeAdaptive`):**
  - **iOS 27:** Constant `8.0 pt` blur radius across all sizes (matching live iOS 27.0 `inputBlurFillBlurRadius = 8.0` and preserving `GlassBackdropGroup`'s `all_filters_equal` cache), with `effectiveFrostOpacity` ramping from `0.50` (light) / `0.65` (dark) at `h ≤ 64 pt` up to `1.0` at `h ≥ 160 pt` (unlocking the zero-`FrostRows` / single-pass 1–4 tap fast path on large cards as well as overlay platters). Small/medium controls (`h ≤ 64 pt`) use dynamic-IIR 4-row bracketing Voronoi-mass ghost disks in `frostAt()` (`16` taps at 2× DPR, `20` taps at 3× DPR, `< 0.35/255` mean RGB delta vs 45-tap reference).
  - **iOS 26:** Resolves to single-pass full-shape frost (`effectiveFrostOpacity = 1.0`, zero `FrostRows`, 1-tap flat interior / 4-tap inward-clamped bilinear bevel read in `frostAt()`), while standalone large platters (`h > 64 pt`) deepen frost up to `+35%`, quantized in `0.5 pt` steps (`quantizeSigmaHalfPt`).
  - **Compact bevel cap (`h < 44 pt`):** Caps effective bevel thickness at `max(8.0, 0.75 * h)` in both the geometry matte and render pass so small pills never over-bend their center.
  - **Shadow attenuation & zero-VRAM analytical shadows:** Eases drop-shadow opacity from `1.0` (`h ≤ 64 pt`) to `0.55` (`h ≥ 160 pt`). Single non-blended uniform-radius shapes (`LiquidRoundedSuperellipse`, `LiquidRoundedRectangle`, circular `LiquidOval`, symmetric vertical shapes with `blurSigma ≥ 1 pt` on superellipses) render Light-mode shadows via Impeller's closed-form analytical `RRectBlurContents` (`drawRRect` + `MaskFilter.blur`) clipped strictly outside `_shapePath(shapes)` with a cached `PathFillType.evenOdd` stencil mask — eliminating `saveLayer`s, offscreen Gaussian blur passes, and ~170–215 MB of scrolling Light-mode shadow VRAM while falling back cleanly to geometry-matte shadows for blended metaballs, 1D jelly squash, and asymmetric corners.
- **Luma-bracketed tinting (`applyGlassColorBracketed`):** Replaces clipping additive luminance shifts on saturated tints with perceptual dark-to-bright luma bracketing.
- **Clear glass presets:** `LiquidGlassSettings.ios26Clear`, `LiquidGlassSettings.ios27Clear`, and `LiquidGlassSettings.clear(context)` (mapping to `UIGlassEffect.Style.clear`, distinct from `GlassBodyMode.clear`).

### 2. Tree-Scoped Two-Read Hoisted Backdrops
- **API:** [`lib/src/renderer/glass_backdrop_group.dart`](../lib/src/renderer/glass_backdrop_group.dart) (`GlassBackdropGroup.hoisted`, `GlassBackdropHoistSlot`, `GlassBackdropGroupOptOut`) — wired automatically in `GlassScaffold`.
- **Mechanism:** Non-overlapping chrome and scrolling list surfaces in `overlay` with pure-translation transforms relative to the hoist host lift their Pass-1 frost/blur layer into one shared `_HoistContainerLayer` tagged with `frostKey` (**copy #1**) and share `glassKey` across Pass-2 render shaders (**copy #2**), cutting `N` surfaces from `N + 1` full-screen Impeller framebuffer copies down to **2** with zero global static registries. `_HoistContainerLayer.addToScene()` synchronizes moving Pass-1 translations, `FrostRows` phase offsets, straddling viewport clips, and simultaneous peer overlap checks before scene submission (eliminating post-frame repaints on scrolling `GlassBackdropGroup.hoisted` lists) while detaching off-screen `ListView` `cacheExtent` Pass-1 layers until re-entry. Far off-screen surfaces (`> 96 pt` outside clipping viewports) are culled prior to `toImageSync` matte allocation and `BackdropFilterLayer` creation. Overlapping overlays, scaled/rotated widgets, and `backerColor` surfaces fall back safely.

### 3. Cached Normal-Weighted Metaball SDF & Platter Gradients
- **Shaders:** [`shaders/sdf.glsl`](../shaders/sdf.glsl) and [`shaders/liquid_glass_geometry_blended.frag`](../shaders/liquid_glass_geometry_blended.frag).
- **Formulas (baked once per layout change into `uGeometryTexture`):**
  - Order-independent `O(N)` 2-nearest normal-weighted smooth union: `k_ij = k * (1 - dot(n_i, n_j)) / 2` so facing surfaces bridge cleanly while parallel edges never bulge.
  - Rounder-box refraction gradient (`r_grad = min(5/3 * r, shortestSide / 2)`) with `gradientOvalization = 0.5` on large regular platters (`h > 64 pt`).
  - Saddle-safe unnormalized neck gradients so refraction fades smoothly to `0` across metaball necks without a seam.

### 4. Frame-Driven Content-Aware Sampling & Native Control Metrics
- **[`GlassContentAwareScope`](../lib/widgets/shared/glass_content_aware_scope.dart) (`sampleOnFrame: true`):** Self-chaining post-frame throttled sampling (`WidgetsBindingObserver` pause when backgrounded, zero idle timers, single downscaled capture shared across registered controls, premultiplied alpha compositing over `backgroundColor`).
- **Native UIKit control metrics (`v1.23.0`):** `GlassSwitch` `63×28 pt`, `GlassTabBar.bottom` `barHeight: 62 pt` / `horizontalPadding: 21 pt` / `GlassTabBarExtraButton.size: 62 pt` / `primaryColor` active tab tint, `GlassMenu` `menuWidth: 250 pt`, `GlassModalSheet` `halfSize: 0.525` + adaptive scrim (`0x2B000000` light / `0x6D000000` dark), and untinted prominent `GlassButton` / `GlassIconButton` defaulting to `CupertinoTheme.primaryColor` (neutral muted glass when disabled).

---

## Planned Follow-Up Specifications

The subsections below provide implementation briefs for the remaining items linked from [`ROADMAP.md`](ROADMAP.md).

### GlassEditMenu *(Shipped in `v1.27.0`)*
- **Apple equivalent:** `UIEditMenuInteraction`
- **Target files:** `lib/widgets/overlays/glass_edit_menu.dart` (exported via [`lib/liquid_glass_widgets.dart`](../lib/liquid_glass_widgets.dart)).
- **API shape:**
  - Drop-in `CupertinoTextField(contextMenuBuilder: GlassEditMenu.builder)` and `SelectableRegion` integration.
  - `GlassEditMenu.buttonItems(...)` and declarative `GlassEditMenu(anchors:, items:)`.
- **Geometry & Motion:**
  - `44 pt` tall (`r = 22 pt`) horizontal glass capsule (`_UIEditMenuListView`, `15 pt` regular labels, `16 pt` cell padding, `18 pt` vertical hairline dividers between actions) positioned `15 pt` above (or auto-flipped below) the selection anchor rect, clamped inside safe areas and above keyboard `viewInsets`.
  - Circular `36 × 36 pt` (`r = 18 pt`) tinted chevron buttons (`_UIEditMenuPageButton`) for horizontal pagination (`GlassEditMenuOverflowMode.paginate`) or spring-morphing into a trailing-aligned `250 pt` (`r = 32 pt`) vertical menu (`_UIContextMenuListView`, `42 pt` rows, `17 pt` labels) with `Escape` collapse.
  - Spring show/hide (`ω ≈ 22.8 rad/s` open, `19.1 rad/s` close, `ζ = 0.85`), respecting `MediaQuery.disableAnimations`.
- **Requirements:** Full RTL layout, keyboard navigation, semantics, and `premium` / `standard` / `minimal` quality tiers.

### Arrowed GlassPopover *(Shipped in `v1.29.0`)*
- **Apple equivalent:** `UIPopoverPresentationController` (`_UIPopoverGlassBackground` / `GlassPopoverView`)
- **Files:** [`lib/widgets/overlays/glass_popover.dart`](../lib/widgets/overlays/glass_popover.dart), [`lib/widgets/overlays/shared/glass_popover_internal.dart`](../lib/widgets/overlays/shared/glass_popover_internal.dart), [`lib/src/widgets/overlays/arrowed_popover_layout.dart`](../lib/src/widgets/overlays/arrowed_popover_layout.dart), [`lib/src/engine/liquid_shape.dart`](../lib/src/engine/liquid_shape.dart), [`lib/src/engine/render_liquid_glass_geometry.dart`](../lib/src/engine/render_liquid_glass_geometry.dart), [`lib/src/engine/liquid_glass_blend_group.dart`](../lib/src/engine/liquid_glass_blend_group.dart), [`shaders/sdf.glsl`](../shaders/sdf.glsl), [`shaders/liquid_glass_geometry_blended.frag`](../shaders/liquid_glass_geometry_blended.frag).
- **API shape:** Opt-in `GlassPopover(showArrow: true, arrowEdge: ...)` with RTL-aware `GlassPopoverArrowEdge` (`top`, `bottom`, `leading`, `trailing`), preserving the existing trigger-morphing `GlassPopover` (`showArrow: false`) as the `1.x` default.
- **Measured iOS 27.0 Calibration & Implementation:**
  - Live iOS 27.0 iPhone 18 Pro simulator captures of non-adapting `UIPopoverPresentationController` and SwiftUI `.buttonStyle(.glass).popover(...)` confirmed: `32.0 pt` body corner radius (`RMSE = 0.43 pt`), `13.0 pt` arrow height (`0.0 pt` tip-to-anchor gap), `10.0 pt` safe-area margin, `5.5:6` flank slope, `2.713 pt` tip radius, `2.6 pt` concave root fillet, `gradientOvalization = 0` (`CASDFLayer` single integral glass surface), deeper `12.0 pt` popover frost cloud (`~10 pt` Dark / `7–9 pt` Light measured blur sigma vs. `8.0 pt` control baseline), wide soft Light-mode shadow (`sigma = 16 pt` / `blurRadius = 27 pt`, `offset = (0, 8)`, `alpha ≈ 0.11` post-attenuation, `RMSE = 0.87 LSB` live vs. Flutter Impeller), and stationary visible trigger with full-frost arrow-tip-anchored scale (`0.01 ↔ 1.0`, wrapped in `LiquidGlassSelfScaleScope` with `blurRampDuration: Duration.zero` by default) + opacity springs (`stiffness = 331.90, damping = 29.15` open / `stiffness = 283.97, damping = 28.65` dismiss).
  - `LiquidArrowedRoundedSuperellipse` encodes a 2-slot cached SDF (`RawShapeType.squircle` body + `RawShapeType.popoverArrow` smooth-capped rounded wedge `type = 4.0` in `shaders/sdf.glsl` using the existing 7-float `uShapeData` stride with zero extra uniforms, smooth-union `blend = 14.0 pt`, `0.091 pt` RMSE vs. live Retina silhouette) on `premium` with unit-alpha single-shadow caching (zero per-frame `toImageSync` churn across visibility fades), and returns `this` from `toOutlinedBorder()` so `standard`, `minimal`, and `platformViewBackdrop` preserve the exact continuous single-contour arrow cutout.
  - Auto-placement evaluates `above → below → right → left` inside safe bounds when `arrowEdge` is `null` (and flips `preferred → opposite → cross-axis` when an explicit `arrowEdge` cannot fit while `autoAdjustToScreen` is `true`, strictly locking when `autoAdjustToScreen` is `false`), clamps `arrowCenter` inside the body's straight run, and re-anchors via `didChangeMetrics()` on rotation, resize, or keyboard inset changes.

### Back-Button Long-Press Navigation History Menu *(Shipped)*
- **Apple equivalent:** `UINavigationBar` back-button long-press history menu
- **Files:** [`lib/widgets/surfaces/glass_navigation_shell.dart`](../lib/widgets/surfaces/glass_navigation_shell.dart), [`lib/widgets/surfaces/glass_navigation_stack.dart`](../lib/widgets/surfaces/glass_navigation_stack.dart), [`lib/widgets/surfaces/glass_pinned_bar_chrome.dart`](../lib/widgets/surfaces/glass_pinned_bar_chrome.dart), [`lib/widgets/surfaces/glass_app_bar.dart`](../lib/widgets/surfaces/glass_app_bar.dart), [`lib/widgets/surfaces/shared/glass_nav_pinned_host.dart`](../lib/widgets/surfaces/shared/glass_nav_pinned_host.dart).
- **Implementation:**
  - Holding the pinned back button for `600 ms` triggers `HapticFeedback.selectionClick()` and opens an anchored `GlassMenu` listing ancestor routes nearest-first, while single taps continue to pop with zero delay.
  - Supports continuous drag / slide-to-select (`GlassMenuController.glideTo` / `endGlide` with a `10 pt` deadband) without lifting the finger, popping directly to the selected route via `Navigator.popUntil` while keeping `GlassNavigationPath` synchronized.
  - Resolves titles from `backHistoryTitleBuilder`, `GlassNavBarRegistration.routeTitle` (auto-extracted from `GlassAppBar.pinned` `Text`/`RichText` titles and `GlassNavigationTitleScope` `.navigationTitle(...)`), and `CupertinoRouteTransitionMixin.title` (`GlassPageRoute` / `CupertinoPageRoute`), falling back cleanly when no ancestor carries a title or when `onBack` is overridden. `GlassNavigationStack` attaches a `GlassNavigationHistoryObserver` automatically; standalone `GlassNavigationShell` uses registered pinned routes or an optional `historyObserver`.

### Two-Layer IndicatorLensOptics on GlassSegmentedControl *(Shipped in `v1.24.0`)*
- **Apple equivalent:** `UISegmentedControl` lifted `_UILiquidLensViewLargeVariantSpec` (`132 × 44 pt` on iOS 27.0 Build 24A434)
- **Files:** [`lib/widgets/interactive/glass_segmented_control.dart`](../lib/widgets/interactive/glass_segmented_control.dart), [`lib/src/widgets/interactive/segmented_control_internal.dart`](../lib/src/widgets/interactive/segmented_control_internal.dart), [`lib/src/widgets/interactive/scrollable_segment_content.dart`](../lib/src/widgets/interactive/scrollable_segment_content.dart), [`lib/widgets/surfaces/shared/tab_bar_types.dart`](../lib/widgets/surfaces/shared/tab_bar_types.dart), [`lib/utils/indicator_lens.dart`](../lib/utils/indicator_lens.dart).
- **Measured Calibration & Implementation:**
  - Live iOS 27.0 UIKit dumps confirmed `UISegmentedControl` shares `_UILiquidLensViewLargeVariantSpec` with `UITabBar` (`contentDisplacement: -17.5`, `contentBevel: 11.2`, `backdropDisplacement: 9.0`, `backdropBevel: 36.0`, `ovalization: 0.5`, `1.0×` label scale) while scaling `ClearGlassView`'s outer rim displacement and chromatic band proportionally to the `44 pt` capsule height (`aberration: 1.7`, `aberrationBand: 8.8`, i.e. `44 / 70` of `UITabBar`).
  - Added `IndicatorLensOptics.segmentedControl` and wired dual-layer `LensContentWarp` across fixed horizontal, fixed vertical (`Axis.vertical`), RTL, and `.scrollable` `GlassSegmentedControl` with unclipped interactive hit-testing/focus/semantics, zero resting `saveLayer`s, and total rim fetches bounded at `≤ 25 taps/pixel`.

### Per-Pixel Quadratic Dark Glass Face Curve *(Shipped in `v1.28.0`)*
- **Apple equivalent:** CoreAnimation iOS 27.0 `UIGlassEffect(style: .regular)` dark `glassFace` luminance roll-off (`44..200+ pt`, including `UIMenu` and undimmed `UISheetPresentationController`)
- **Files:** [`shaders/liquid_glass_render.frag`](../shaders/liquid_glass_render.frag), [`shaders/lightweight_glass.frag`](../shaders/lightweight_glass.frag), [`lib/src/engine/glass_face_optics.dart`](../lib/src/engine/glass_face_optics.dart).
- **Factorial Verification:** Probing live iOS 27.0 `UIGlassEffect(style: .regular)` across full-bleed uniform grey backgrounds (`0..1`), a single wide platter spanning 9 vertical grey stripes (`L_avg = 0.50`), and a 50/50 black/white split backdrop confirmed `0 LSB` delta between uniform and split geometry in both Dark and Light mode (ruling out widget-wide averaged `backdropLuma` modulation of `uFace` on bare regular glass; discrete foreground brightness adaptation remains handled by `GlassContentAwareScope`). Dark `UIMenu` (`118 / 115 / 47` over `255 / 128 / 20`) and undimmed medium `UISheetPresentationController` (`121 / 118 / 51`) match bare large glass (`121 / 117 / 49`) with no separate overlay scrim.
- **Model:** For `ios27Dark` (`faceBlack = 0.125`, `faceWhite = 1.125`, `faceChroma = 1.30`, `faceMaxLuma` ramping linearly from `0.60` for `h <= 64 pt` to `0.35` for `h >= 104 pt`), both `liquid_glass_render.frag` and `lightweight_glass.frag` (PATH A) evaluate `lifted = mappedL + (rgb - L) * chroma` unclamped above `1.0` (matching CoreAnimation's extended-range pass so bright saturated hues do not desaturate prior to compression), scale uniformly by `targetL / max(mappedL, 0.001)` where `targetL = faceBlack + (faceWhite - faceBlack) * L * mix(1.0, faceMaxLuma, L)`, and then clamp to `[0, 1]`. This requires zero extra uniforms or `RepaintBoundary` readbacks, reproduces the non-monotonic dark platter peak around `L = 0.75` (`129/255` vs. `121/255` on white at `h >= 104 pt`), preserves `faceMaxLuma`'s `0.60 -> 0.35` contract across `bleedTarget` and Standard PATH B dark smoke, and dissolves continuously to identity as `presence -> 0` (grey RMSE drops from `16.27–26.77 LSB` to `0.28–0.59 LSB` for `44–80 pt` and `1.12–1.52 LSB` for `104–120 pt`). Light mode stays pinned to `faceWhite = faceMaxLuma = 0.97` to preserve `#588` faint ghost contrast over white pages.

### Clear Button Style and Native Button Size Presets *(Shipped in `v1.28.0`)*
- **Apple equivalent:** `UIButton.Configuration.clearGlass()` & `UIButton.Configuration.Size`
- **Files:** [`lib/types/glass_button_style.dart`](../lib/types/glass_button_style.dart), [`lib/types/glass_button_size.dart`](../lib/types/glass_button_size.dart), [`lib/src/types/glass_button_size_metrics.dart`](../lib/src/types/glass_button_size_metrics.dart), [`lib/widgets/interactive/glass_button.dart`](../lib/widgets/interactive/glass_button.dart), [`lib/widgets/interactive/glass_icon_button.dart`](../lib/widgets/interactive/glass_icon_button.dart).
- **Summary:**
  - `GlassButtonStyle.clear` routes directly to appearance-invariant `LiquidGlassSettings.clear` (`bodyMode: GlassBodyMode.clear`), with calibrated iOS 27 additive lift and symmetric rim optics, automatic layer isolation inside grouped frosted layers, and a translucent solid-mode fallback.
  - `GlassButtonSize` (`mini`, `small`, `medium`, `large`) maps to live iOS 27.0 heights (`28 / 28 / 34 / 50 pt`), horizontal padding, typography, icon sizes, stadium capsule defaults for `GlassButton.custom`, and locale-aware vertical padding for tall scripts on compact presets (`size` on `GlassButton` / `GlassButton.custom`, `buttonSize` on `GlassIconButton`).

### Vibrant Label Compositing
- **Apple equivalent:** UIKit glass label `vibrantColorMatrix` compositing
- **Target files:** Investigatory — `lib/src/engine/`, [`shaders/liquid_glass_render.frag`](../shaders/liquid_glass_render.frag), [`lib/widgets/interactive/glass_button.dart`](../lib/widgets/interactive/glass_button.dart), [`lib/widgets/surfaces/glass_app_bar.dart`](../lib/widgets/surfaces/glass_app_bar.dart).
- **Goal:** Match native UIKit's subtle backdrop-tinted label vibrancy (`0.69 * (1.5 * c - 1.4 * l) + labelColor`) so dark glyphs on colorful glass pick up muted backdrop hues instead of flat `#000000`.
- **Constraint:** Must not introduce an extra per-label `BackdropFilter` pass and must degrade gracefully across Impeller, Skia, and Web Wasm. Evaluate either a lightweight shared blend/color-filter strategy or cached glyph-mask compositing inside the glass pass for static bar items.

### Single-Pass Full-Shape Frost for iOS 26 Style *(Shipped in `v1.25.0`)*
- **Apple equivalent:** CoreAnimation iOS 26 heavy-blur `glassBackground` frost pass (without iOS 27's directional ghost pass)
- **Files:** [`lib/src/engine/glass_face_optics.dart`](../lib/src/engine/glass_face_optics.dart), [`lib/src/engine/liquid_glass_layer.dart`](../lib/src/engine/liquid_glass_layer.dart), [`shaders/liquid_glass_render.frag`](../shaders/liquid_glass_render.frag).
- **Implementation:** `GlassStyle.ios26` (`ios26Light` / `ios26Dark`) resolves `effectiveFrostOpacity = 1.0` so Pass 1b blurs the full shape directly (skipping `FrostRows` odd-row clip tessellation) and `frostAt()` executes a full-resolution 1-tap flat-interior / 4-tap inward-clamped bilinear bevel read (`-90%` fragment texture fetches vs 36 taps, measured `-74.7%` raster / 120 Hz locked on scrolling hoisted cards and `-34.3%` to `-40.5%` raster on unhoisted large cards on physical iPhone 16 Pro). `GlassStyle.ios27` small/medium controls retain interleaved ghost optics (upgraded to 16/20-tap Voronoi disks), while large iOS 27 cards (`h ≥ 160 pt`) also ramp to `1.0`.

### Zero-Boilerplate Lazy Shader Initialization
- **Target files:** [`lib/liquid_glass_setup.dart`](../lib/liquid_glass_setup.dart), [`lib/src/engine/shaders.dart`](../lib/src/engine/shaders.dart), [`lib/src/engine/multi_shader_builder.dart`](../lib/src/engine/multi_shader_builder.dart).
- **Goal (2.0 ergonomics candidate):** Automatically trigger asynchronous shader compilation on the first glass widget mount (rendering the calibrated lightweight/solid frame until ready and swapping seamlessly on completion) so basic apps can drop `GlassContainer` / `GlassButton` directly into a widget tree without mandatory `await LiquidGlassWidgets.initialize()`. Retain `LiquidGlassWidgets.initialize()` as the recommended startup pre-warm API for zero first-frame transition.
