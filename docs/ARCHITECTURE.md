# Architecture & Engineering Design

`liquid_glass_widgets` is a comprehensive, production-grade implementation of the Apple iOS 26 & 27 Liquid Glass design system for Flutter. Built on pure Flutter framework primitives with **zero third-party runtime package dependencies**, it combines physical optics shaders, gesture physics, adaptive runtime performance scaling, and a complete suite of 60+ Cupertino components.

---

## High-Level Architecture

The architecture is strictly organized into five decoupled layers:

```mermaid
graph TD
    classDef l4 fill:#2d3748,stroke:#4a5568,stroke-width:2px,color:#fff;
    classDef l3 fill:#1a365d,stroke:#2b6cb0,stroke-width:2px,color:#fff;
    classDef l2 fill:#22543d,stroke:#38a169,stroke-width:2px,color:#fff;
    classDef l1 fill:#744210,stroke:#d69e2e,stroke-width:2px,color:#fff;
    classDef l0 fill:#4a154b,stroke:#b83280,stroke-width:2px,color:#fff;

    L4["<b>Layer 4: Cupertino Component Library (lib/widgets/)</b><br/>60+ iOS 26/27 Widgets: GlassButton, GlassToggle, GlassModalSheet, GlassTabBar, GlassScaffold, GlassMenu..."]:::l4
    L3["<b>Layer 3: Theming, Accessibility & Quality (lib/theme/, lib/types/)</b><br/>GlassThemeData, GlassQuality auto-degradation, GlassAccessibilityScope, Content-Aware Luminance"]:::l3
    L2["<b>Layer 2: Engine Scopes & Dissolution (lib/src/renderer/)</b><br/>GlassMaterializeScope, LiquidGlassSelfScaleScope, UniformValues, InteractionNotification"]:::l2
    L1["<b>Layer 1: Foundational Rendering Engine (lib/src/engine/)</b><br/>LiquidGlassLayer, RenderLiquidGlassGeometry, LiquidGlassBlendGroup, LiquidGlassSettings, Stretch"]:::l1
    L0["<b>Layer 0: Impeller Shaders (shaders/)</b><br/>liquid_glass_render.frag, liquid_glass_geometry_blended.frag, progressive_blur.frag..."]:::l0

    L4 --> L3
    L4 --> L2
    L3 --> L2
    L2 --> L1
    L1 --> L0
```

---

## Architectural Layers

### Layer 0: GPU & Shaders (`shaders/`)
Custom GLSL fragment programs executed directly on Impeller (Metal / Vulkan) and Skia:
* **`liquid_glass_geometry_blended.frag`**: Pre-computes signed distance field (SDF) geometry mattes using order-independent `O(N)` normal-weighted metaball unions and `5/3 × r` platter gradients, encoding true surface normals (V1 encoding) into an offscreen render texture.
* **`liquid_glass_render.frag`**: Reads the geometry texture and applies CoreAnimation-calibrated luma-range face optics (`uFace` / `uFaceExtra`), directional `Lighten`/`Darken` `blurFill` frost blending, physical glass refraction, chromatic aberration (RGB channel dispersion), meniscus edge darkening, Rec. 709 saturation boost, and luma-bracketed specular tints.
* **`lens_content_warp.frag`**: Low-tap (`≤ 25` taps/pixel) two-layer lifted indicator lens content refraction (used by `GlassTabBar` and `GlassSegmentedControl` via `IndicatorLensOptics`).
* **`lightweight_glass.frag`** & **`interactive_indicator.frag`**: Single-pass `GlassQuality.standard` shaders for Skia, Web (CanvasKit/Wasm), Windows, Linux, and dense surfaces, mirroring CoreAnimation face optics and optional wallpaper refraction.
* **`progressive_blur.frag`**: Multi-tap progressive variable gaussian blur for overlay backdrops.
* **Cross-Platform Shader Portability**: Compiled with explicit `layout(location)` uniform bindings for Impeller and literal array index loop unrolling for strict Windows SkSL / SPIR-V / HLSL / Web Wasm compliance.

> For the detailed CoreAnimation optical laws, compositing architecture, and planned follow-up specs, see [`IOS26_27_OPTICS_SPEC.md`](IOS26_27_OPTICS_SPEC.md). For morph transition physics, see [`LIQUID_MORPH_ENGINE.md`](LIQUID_MORPH_ENGINE.md).

### Layer 1: Foundational Rendering Engine (`lib/src/engine/`)
Houses the core rendering engine originally developed by **Tim Lehmann** ([`whynotmake.it`](https://github.com/whynotmake-it)) and licensed under the MIT License:
* **Upstream Baseline**: `liquid_glass_renderer` v0.2.0-dev.4.
* **In-Tree Maintenance & Enhancements**:
  1. **Pure Flutter SDK**: Stripped external dependencies (`flutter_shaders`, `equatable`, `logging`) to ensure zero runtime supply-chain overhead.
  2. **Android Vulkan Compositing Guard**: Fixed race condition during cold boot where initial frames painted prior to compositing bits resolution (`markNeedsCompositingBitsUpdate`).
  3. **Android Warm-up Bounds Protection**: Added bounds validation guards preventing NaN/Infinity crashes on zero-size layout warm-ups.
  4. **Impeller Picture Caching**: The geometry matte is rasterized once with `toImageSync` and reused while the shape holds still; `GlassEffect` captures the backdrop with `toImageSync` during an interaction. Resting premium glass still reads the live backdrop through `BackdropFilterLayer`s.
  5. **Windows SkSL / SPIR-V Compatibility**: Validated via `glslangValidator`.

### Layer 2: First-Party Engine Scopes (`lib/src/renderer/`)
First-party rendering extensions developed specifically for `liquid_glass_widgets`:
* **`GlassBackdropGroup` & `GlassBackdropGroup.hoisted`**: Tree-scoped shared backdrop reading and Pass-1 frost hoisting (`GlassBackdropHoistSlot`, `GlassBackdropGroupOptOut`) reducing `N` non-overlapping floating chrome surfaces from `N + 1` full-screen Impeller copies down to **2** (wired automatically in `GlassScaffold`).
* **`GlassMaterializeScope`**: An InheritedWidget that threads dissolution state directly into shader uniforms (`effectiveVisibility`), bypassing Flutter's native `Opacity` layer limitations to prevent Impeller backdrop popping during route transitions.
* **`LiquidGlassSelfScaleScope`**: Coordinates UV coordinate behavior between pushed-back ancestor sheets (which require frozen backdrop UVs) and self-scaled interactive controls (which require live transforms).
* **`UniformValues`**: Sequential float uniform serializer for `ui.FragmentShader`.
* **`interaction_notification.dart`** (`lib/types/`): Implements "Smart Silence", allowing nested interactive children to inform parent sheets/surfaces to suppress surface-level scale or specular effects.

### Layer 3: Theming, Accessibility & Quality Pipeline (`lib/theme/`, `lib/types/`, `lib/utils/`)
* **`GlassThemeData`, `GlassThemeSettings` & `GlassStyle`**: App-wide, cascade-inherited styling system supporting design-era presets (`GlassStyle.ios27` default and `GlassStyle.ios26`, plus `@Deprecated` `GlassStyle.classic` for `1.x` backwards compatibility) for surface platters, interactive indicator lenses, inner shadows, and resting selection pills across light and dark modes.
* **Adaptive Quality Engine (`GlassQuality` & `GlassSurfaceStyle`)**:
  - `GlassQuality.premium`: Full Impeller multi-pass refraction, CoreAnimation face optics, chromatic aberration, and dynamic specular glints.
  - `GlassQuality.standard`: Single-pass lightweight shader (`lightweight_glass.frag` / `interactive_indicator.frag`) across Impeller, Skia, Web, and Desktop.
  - `GlassQuality.minimal`: Shader-free frosted `BackdropFilter` + Rec. 709 saturation + specular rim stroke (paired with `GlassThemeData.minimal()`).
  - `GlassSurfaceStyle.solid`: Zero-shader opaque Cupertino card/control surface for scrolling list cards and always-opaque sheets.
  - `GlassAdaptiveScope` auto-downgrades in real time (`premium` → frost-off → `standard` → `minimal`) when frame budget exceedances or thermal throttling are detected.
* **Accessibility & Window Activity (`GlassAccessibilityScope`, `GlassWindowActivityScope`)**:
  - Automatically queries and respects `MediaQuery.reduceMotionOf(context)`, `highContrast`, and native iOS `UIAccessibility.isReduceTransparencyEnabled` (bridged via the zero-dependency Swift `LiquidGlassWidgetsPlugin`, active even without an enclosing scope).
  - `GlassWindowActivityScope` mirrors SwiftUI `@Environment(\.appearsActive)`, attenuating specular highlights, shadows, veil opacity, and saturation on inactive desktop/iPadOS windows against live macOS 27 `NSGlassEffectView` optics.
* **`GlassSpring` (`lib/utils/glass_spring.dart`)**:
  - Pure Flutter physics implementation adapted from Tim Lehmann's `motor` package (`CupertinoMotion` bouncy, snappy, smooth, interactive presets).

### Layer 4: 60+ iOS 26 & 27 Cupertino Glass Components (`lib/widgets/`)
100% first-party Cupertino design system:
* **Interactive Controls**: `GlassButton`, `GlassIconButton`, `GlassToggle.button`, `GlassSwitch`, `GlassSlider`, `GlassSegmentedControl`, `GlassPullDownButton`, `GlassButtonGroup`.
* **Surfaces & Layouts**: `GlassScaffold`, `GlassAppBar`, `GlassTabBar` (bottom, inline, searchable, minimizable), `GlassNavigationShell`, `GlassPinnedBarChrome`.
* **Modals & Overlays**: `GlassDialog`, `showGlassConfirmationDialog`, `GlassModalSheet`, `GlassMenu`, `GlassPopover`.
* **Form Inputs**: `GlassTextField`, `GlassTextArea`, `GlassPasswordField`, `GlassSearchBar`, `GlassPicker`, `GlassFormField`.

---

## Authorship, Attribution & Provenance Standards

To ensure complete transparency, legal clarity, and strict adherence to Google / Flutter open-source third-party standards:

1. **Provenance & Attribution**:
   - All code authored by Tim Lehmann resides exclusively in [`lib/src/engine/`](../lib/src/engine/).
   - Tim Lehmann's MIT license is preserved in [`lib/src/engine/LICENSE`](../lib/src/engine/LICENSE).
   - An extensive patch log and provenance manifest is maintained in [`lib/src/engine/ATTRIBUTION.md`](../lib/src/engine/ATTRIBUTION.md).
2. **Centralized Notices**:
   - Upstream copyrights and licenses for both `liquid_glass_renderer` and `motor` are cataloged in [`THIRD_PARTY_NOTICES`](../THIRD_PARTY_NOTICES).
3. **First-Party Code**:
   - All high-level widgets, theming systems, transition scopes, and adaptive degradation algorithms are authored by Sebastian Degenaar for `liquid_glass_widgets` under the MIT License.
