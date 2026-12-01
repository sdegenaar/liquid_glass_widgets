<div align="center">

# Liquid Glass Widgets

Bring Apple's **iOS 27 & iOS 26 Liquid Glass** design system to Flutter — with CoreAnimation-calibrated shader refraction, two-layer lifted lenses, physics-driven liquid morphing, and **zero third-party dependencies**.

[![pub package](https://img.shields.io/pub/v/liquid_glass_widgets.svg?label=pub.dev&labelColor=333940&logo=dart)](https://pub.dev/packages/liquid_glass_widgets)
[![pub points](https://img.shields.io/pub/points/liquid_glass_widgets?label=pub%20points&labelColor=333940)](https://pub.dev/packages/liquid_glass_widgets/score)
[![likes](https://img.shields.io/pub/likes/liquid_glass_widgets?label=likes&labelColor=333940)](https://pub.dev/packages/liquid_glass_widgets/score)
[![CI](https://github.com/sdegenaar/liquid_glass_widgets/actions/workflows/ci.yml/badge.svg)](https://github.com/sdegenaar/liquid_glass_widgets/actions/workflows/ci.yml)
[![codecov](https://codecov.io/gh/sdegenaar/liquid_glass_widgets/graph/badge.svg)](https://codecov.io/gh/sdegenaar/liquid_glass_widgets)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](https://opensource.org/licenses/MIT)

<p>
  <a href="#quick-start">Quick Start</a> ·
  <a href="#native-ios-27-comparison">iOS 27 Parity</a> ·
  <a href="#widget-catalog">Widget Catalog</a> ·
  <a href="#performance--backdrop-grouping">Performance</a> ·
  <a href="#ai-coding-agent-skill">AI Skill</a> ·
  <a href="#documentation">Docs</a>
</p>

<img src="docs/assets/hero_ios27_showcase.webp" width="860" alt="iOS 27 Liquid Glass showcase — Light Mode lifted controls (segmented control, switch, slider, tab bar), Dark Mode Apple Mail liquid sheet morphs and pinned chrome, and Dark Mode Apple Music tab bar refraction and scroll-to-minimize">

<sub>Captured on iOS 27.0 Simulator (Impeller Metal, <code>GlassStyle.ios27</code>) · Left: lifted control lenses · Center: Apple Mail liquid morphs &amp; pinned chrome · Right: Apple Music refraction &amp; scroll-to-minimize.</sub>

</div>

---

## Why `liquid_glass_widgets`?

- **iOS 27 & iOS 26 Calibrated Optics (`GlassStyle.ios27` / `ios26`)** — Custom GLSL fragment shaders implementing paraxial lens refraction (`GlassLensModel.paraxial`), CoreAnimation luma-range face optics, directional `Lighten`/`Darken` frost blending, chromatic rim dispersion, two-layer lifted lenses (`IndicatorLensOptics`) on `GlassTabBar` and `GlassSegmentedControl`, and lifted crystal paraxial lenses on `GlassSwitch` and `GlassSlider`.
- **120 Hz Performance Budget** — Scoped 2-read backdrop hoisting (`GlassBackdropGroup.hoisted`, wired automatically in `GlassScaffold`) collapses `N` floating bars from `N + 1` Impeller framebuffer copies down to **2** (measured **-31.3% dark raster time** and **-21.0% CPU** on iPhone 16 Pro at 120 Hz), while resting switches, sliders, and segmented controls hold **0 active shader layers**.
- **60+ First-Party Cupertino Widgets** — Complete navigation, form, list, picker, menu, sheet, and dialog system including `GlassScaffold`, `GlassTabBar` (`.bottom`, `.inline`, `.searchable`, `.minimizable`), `GlassAppBar.pinned`, `GlassModalSheet`, `GlassMenu`, `GlassDatePicker`, and `GlassSurfaceStyle.solid` for zero-shader scrolling cards.
- **Physics-Driven Liquid Morph Engine** — Spring-based teardrop and droplet morphs for `GlassMenu`, `GlassPullDownButton`, `GlassPopover`, `showGlassConfirmationDialog(morphFrom:)`, and `GlassModalSheet.show(morphFrom:)`, plus order-independent `O(N)` normal-weighted SDF metaball blending (`LiquidGlassBlendGroup`).
- **Every Platform, Zero Runtime Dependencies** — Pure Flutter SDK (`flutter: sdk: flutter`). Runs full multi-pass Impeller refraction on iOS, Android, and macOS, with single-pass lightweight shaders (`GlassQuality.standard`) and shader-free frosted fallbacks (`GlassQuality.minimal`) on Skia, Web (CanvasKit/Wasm), Windows, and Linux.
- **Native Accessibility, Keyboard & RTL** — Honours Reduce Motion, Increase Contrast, and iOS On/Off switch labels (`I`/`O`), provides 44 pt minimum semantic/touch targets, VoiceOver/TalkBack heading & switch/radio roles, full keyboard Tab/Space/Enter/Arrow navigation, and RTL layouts.

---

## Native iOS 27 Comparison

Controls and floating chrome are calibrated directly against live iOS 27.0 (`UIKit` / `SwiftUI`) across both rendering tiers:

- **`GlassQuality.premium` (Impeller — default for chrome, overlays & active lenses)**: Multi-pass 3D paraxial refraction, two-layer lifted content magnification (`lens_content_warp.frag`), chromatic bevel dispersion, and CoreAnimation luma-range frost. `GlassSwitch`, `GlassSlider`, and `GlassSegmentedControl` mount their lens shader only while pressed or dragged.
- **`GlassQuality.standard` (Lightweight shader — Skia, Web & dense surfaces)**: Single-pass fragment shader with meniscus rim absorption, directional `rimLight`, and hairline contours. Indicator lenses skip backdrop blur to keep frame times flat on Skia and Web, and refract an optional wallpaper source via `LiquidGlassScope`.

<div align="center">

**Light Mode — Lifted Lenses (`Native iOS 27.0` vs. `Flutter Premium` vs. `Flutter Standard`)**

<img src="docs/assets/ios27_parity_light.webp" width="900" alt="iOS 27 Light Mode side-by-side comparison — Native iOS 27.0 SwiftUI/UIKit vs Flutter Premium Impeller vs Flutter Standard lightweight shader">

<br><br>

**Dark Mode — Lifted Lenses (`Native iOS 27.0` vs. `Flutter Premium` vs. `Flutter Standard`)**

<img src="docs/assets/ios27_parity_dark.webp" width="900" alt="iOS 27 Dark Mode side-by-side comparison — Native iOS 27.0 SwiftUI/UIKit vs Flutter Premium Impeller vs Flutter Standard lightweight shader">

<br>

<sub>Side-by-side iOS 27.0 Simulator captures of the parity harness with all four interactive lenses lifted simultaneously (top app bar differs by column because it hosts harness toggles). Minor visual differences remain on the Standard tier where multi-pass backdrop refraction is intentionally omitted; appearance varies by OS version and backdrop content.</sub>

</div>

---

## Quick Start

### 1. Install

```bash
flutter pub add liquid_glass_widgets
```

Or add to `pubspec.yaml` (requires **Flutter ≥ 3.41.0**, **Dart ≥ 3.5.0**):

```yaml
dependencies:
  liquid_glass_widgets: ^1.24.0
  cupertino_icons: ^1.0.8
```

### 2. Initialize & Wrap

Call `LiquidGlassWidgets.initialize()` in `main()` to preload shader bytecode asynchronously off the GPU thread, then wrap your app with `LiquidGlassWidgets.wrap()`:

```dart
import 'package:flutter/cupertino.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await LiquidGlassWidgets.initialize();
  runApp(LiquidGlassWidgets.wrap(child: const MyApp()));
}
```

### 3. Build Your First iOS 27 Screen

Use `GlassScaffold` for each screen — it wires up the background, 2-read hoisted backdrop group, status bar, bar isolation, and scroll-edge effects automatically:

```dart
class MyHomePage extends StatefulWidget {
  const MyHomePage({super.key});
  @override
  State<MyHomePage> createState() => _MyHomePageState();
}

class _MyHomePageState extends State<MyHomePage> {
  int _tab = 0;
  int _range = 0;
  bool _notifications = true;

  @override
  Widget build(BuildContext context) {
    return GlassScaffold(
      appBar: GlassAppBar(title: const Text('Settings')),
      bottomBar: GlassTabBar.bottom(
        selectedIndex: _tab,
        onTabSelected: (i) => setState(() => _tab = i),
        tabs: const [
          GlassTab(icon: Icon(CupertinoIcons.slider_horizontal_3), label: 'Controls'),
          GlassTab(icon: Icon(CupertinoIcons.layers_alt_fill), label: 'Surfaces'),
          GlassTab(icon: Icon(CupertinoIcons.sparkles), label: 'Lenses'),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        children: [
          // Scrolling cards stay opaque (GlassSurfaceStyle.solid) — zero shader cost,
          // while interactive controls inside keep their lifted iOS 27 glass lenses.
          GlassGroupedSection(
            surfaceStyle: GlassSurfaceStyle.solid,
            header: const Text('PREFERENCES'),
            children: [
              Padding(
                padding: const EdgeInsets.all(12),
                child: GlassSegmentedControl(
                  segments: const [
                    GlassSegment(label: 'Day'),
                    GlassSegment(label: 'Week'),
                    GlassSegment(label: 'Month'),
                  ],
                  selectedIndex: _range,
                  onSegmentSelected: (i) => setState(() => _range = i),
                ),
              ),
              MergeSemantics(
                child: GlassListTile(
                  title: const Text('Notifications'),
                  trailing: GlassSwitch(
                    value: _notifications,
                    onChanged: (v) => setState(() => _notifications = v),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
```

<details>
<summary><strong>Using <code>MaterialApp</code> or Flutter 3.50+ <code>package:cupertino_ui</code>?</strong></summary>

<br>

- **`MaterialApp`**: Pass `brightnessResolver: Theme.maybeBrightnessOf` so glass widgets follow your `ThemeMode`, and wrap `MaterialApp.builder` in a transparent `Material` if you don't mount a Material `Scaffold`:
  ```dart
  runApp(LiquidGlassWidgets.wrap(
    brightnessResolver: Theme.maybeBrightnessOf,
    child: MaterialApp(
      builder: (context, child) =>
          Material(type: MaterialType.transparency, child: child!),
      home: const MyHomePage(),
    ),
  ));
  ```
- **Flutter 3.50+ `package:cupertino_ui`**: Add Flutter's bridge to `CupertinoApp.builder` so `CupertinoTheme` and localizations propagate into SDK-Cupertino packages:
  ```dart
  builder: (context, child) => CupertinoUiCompatibilityBridge(child: child!),
  ```

</details>

### Choose the Right Surface

| Scenario | Recommended Widget |
|---|---|
| Screen with app bar and/or tab bar | **`GlassScaffold`** — manages background, hoisted chrome, bar isolation & scroll edges |
| Custom layout without a standard scaffold | **`GlassPage`** — lower-level screen & wallpaper wrapper |
| Inset-grouped Settings / form cards | **`GlassGroupedSection(surfaceStyle: GlassSurfaceStyle.solid)`** with `GlassListTile` |
| Floating glass panel / card | **`GlassContainer.card`** or **`GlassContainer`** |
| Shared settings across a group of floating buttons | **`AdaptiveLiquidGlassLayer`** or **`GlassBackdropGroup`** |

---

## Glass vs. Content — Design Philosophy

On iOS 26 and iOS 27, **glass is reserved for the floating navigation and control layer** above your content, while scrolling list cards and content rows remain opaque:

| Use Glass For | Keep Opaque (`GlassSurfaceStyle.solid`) |
|---|---|
| Navigation bars (`GlassAppBar`), tab bars (`GlassTabBar`), toolbars (`GlassToolbar`) | Inset-grouped list cards (`GlassGroupedSection`, `GlassContainer.card`) |
| Floating actions (`GlassButton`, `GlassIconButton`, `GlassPullDownButton`) | List rows (`GlassListTile`), feed items, media cells |
| Overlays (`GlassModalSheet`, `GlassDialog`, `GlassMenu`, `GlassPopover`) | Buttons, toggles & text fields inside solid cards (auto-inherited) |
| Active lifted lenses (`GlassSwitch`, `GlassSlider`, `GlassSegmentedControl`) | Full-screen backgrounds |

> **Composition Rule — Glass is a Platter, Not a Wrapper:** Do not nest refractive `GlassButton`, `GlassIconButton`, or `GlassToggle.button` widgets inside a `glass`-mode container (nested controls automatically switch to vibrancy fills via `InheritedLiquidGlass.avoidsRefraction` to avoid double-refraction artifacts). Pass `surfaceStyle: GlassSurfaceStyle.solid` to scrolling cards and sections — child buttons, toggles, pickers, and text fields inherit `solid` automatically while `GlassSwitch`, `GlassSlider`, and `GlassSegmentedControl` preserve their full lifted glass lens on touch. (`GlassSurfaceStyle.glass` remains the `1.x` default; `solid` becomes the default on cards and sections in `2.0.0`.)

---

## Signature Interactions & Navigation

<div align="center">

<img src="docs/assets/hero_ios27_interactions.webp" width="660" alt="iOS 27 Dark Mode interactions — lifted smoked-glass control lenses with chromatic rim dispersion and Apple Messages frosted teardrop GlassMenu popovers">

<sub>Left: Dark Mode lifted lenses on <code>GlassSegmentedControl</code>, <code>GlassSwitch</code>, <code>GlassSlider</code>, and <code>GlassTabBar</code> · Right: <code>GlassMenu</code> teardrop spring physics and live scrolling refraction in Apple Messages.</sub>

</div>

### Liquid Morph Sheets & Menus

Wrap any trigger in `GlassMorphTrigger` and pass its `anchor` to `GlassModalSheet.show(morphFrom:)` (or `showGlassConfirmationDialog(morphFrom:)`) for a continuous droplet morph. Pass `detents: const {GlassSheetDetent.fitted}` to size a sheet to its content, and `surfaceStyle: GlassSurfaceStyle.solid` for an always-opaque sheet:

```dart
GlassMorphTrigger(
  builder: (context, anchor) => GlassIconButton(
    icon: const Icon(CupertinoIcons.square_pencil),
    onPressed: () => GlassModalSheet.show<void>(
      context: context,
      morphFrom: anchor,
      detents: const {GlassSheetDetent.fitted},
      builder: (context) => const ComposeSheetBody(),
    ),
  ),
)
```

> Deep dive: [`docs/LIQUID_MORPH_ENGINE.md`](docs/LIQUID_MORPH_ENGINE.md) · [`docs/GLASS_MODAL_SHEETS_GUIDE.md`](docs/GLASS_MODAL_SHEETS_GUIDE.md)

### Scroll-to-Minimize Tab Bar (`GlassTabBar.minimizable`)

Mirrors SwiftUI's `.tabBarMinimizeBehavior(_:)`, collapsing the floating tab bar into the active tab circle on scroll (and sliding `bottomAccessory` inline, just like Apple Music):

```dart
final _scroll = ScrollController();
final _minimize = GlassTabBarMinimizeController(
  behavior: GlassBarMinimizeBehavior.onScrollDown, // .automatic, .never, .onScrollUp
);

GlassScaffold(
  body: ListView.builder(controller: _scroll, itemBuilder: ...),
  bottomBar: GlassTabBar.minimizable(
    tabs: _tabs,
    selectedIndex: _index,
    onTabSelected: (i) => setState(() => _index = i),
    minimizeController: _minimize,
    scrollController: _scroll,
    onMinimizedTabTap: _minimize.expand,
  ),
)
```

### Pinned Navigation Chrome & Content-Aware Brightness

- **Pinned Chrome & Gel Morphs (`GlassNavigationShell` + `GlassAppBar.pinned`)**: Wrap your app routes in `GlassNavigationShell` so `GlassAppBar.pinned` keeps bar chrome pinned across pushes, morphs matching `GlassBarItem` identifiers, clips routes to the iPhone bezel superellipse via `GlassPageTransitionsBuilder`, and adapts to iPhone Duo vertical side-bars (`GlassVerticalBar`). See [`docs/GLASS_NAVIGATION_TRANSITION.md`](docs/GLASS_NAVIGATION_TRANSITION.md).
- **Content-Aware Brightness**: Set `contentAwareBrightness: true` on `GlassScaffold` and `adaptiveBrightness: true` on `GlassTabBar.bottom` to flip foreground icons/labels dynamically using WCAG contrast ratios with dual-threshold hysteresis. For live video or carousels, `GlassContentAwareScope(sampleOnFrame: true)` samples on active frames and pauses automatically when backgrounded.

---

## Widget Catalog

All 60+ public widgets and scopes are exported from `package:liquid_glass_widgets/liquid_glass_widgets.dart`:

| Category | Exported Widgets & Primitives |
|---|---|
| **Containers & Lists** | `GlassContainer` · `GlassContainer.card` · `GlassGroupedSection` · `GlassListTile` · `GlassDivider` · `GlassDisclosureGroup` · `GlassReorderableList` · `GlassStepper` · `GlassSwipeActions` · `GlassSwipeActionScope` |
| **Interactive Controls** | `GlassButton` · `GlassIconButton` · `GlassToggle.button` · `GlassSwitch` · `GlassSlider` · `GlassSegmentedControl` (`.scrollable`) · `GlassPullDownButton` · `GlassButtonGroup` · `GlassBadge` · `GlassPageControl` · `GlassEditButton` · `GlassEditScope` |
| **Inputs & Pickers** | `GlassTextField` · `GlassTextArea` · `GlassPasswordField` · `GlassSearchBar` · `GlassPicker` · `GlassFormField` · `GlassDatePicker` (`.compact` / `.graphical` / `.wheel`) · `GlassMultiDatePicker` |
| **Surfaces & Navigation** | `GlassScaffold` · `GlassPage` · `GlassPageRoute` · `GlassPageTransitionsBuilder` · `GlassAppBar` (`.pinned`) · `GlassBarItem` · `GlassLargeTitle` · `GlassTabBar` (`.bottom` / `.inline` / `.searchable` / `.minimizable`) · `GlassTabBarExtraButton` · `GlassTabBarTrailingButton` · `GlassToolbar` · `GlassNavigationShell` · `GlassNavigationStack` · `GlassNavigationLink` · `GlassPinnedBarChrome` · `GlassVerticalBar` · `GlassScrollEdgeEffect` |
| **Overlays & Modals** | `GlassModalSheet` · `GlassModalSheetScaffold` · `GlassMorphTrigger` · `GlassDialog` · `showGlassConfirmationDialog` · `GlassMenu` (`GlassMenuItem`, `GlassMenuDivider`, `GlassMenuLabel`) · `GlassPopover` · `GlassContextMenu` · `GlassFullScreenCover` |
| **Feedback & Effects** | `GlassProgressIndicator` · `GlassToast` · `GlassMaterialize` · `GlassMaterializeTransition` · `ProgressiveBlur` · `GlassGlow` |
| **Layers, Scopes & Optics** | `GlassTheme` · `GlassBackdropGroup` (`.hoisted`) · `AdaptiveGlass` · `AdaptiveLiquidGlassLayer` · `LiquidGlassLayer` · `LiquidGlassBlendGroup` · `LiquidGlassScope` · `GlassBackgroundSource` · `GlassContentAwareScope` · `GlassIsolationScope` · `GlassAccessibilityScope` · `GlassAdaptiveScope` · `GlassMotionScope` · `GlassInteractionSilence` · `IndicatorLensOptics` · `IndicatorJellyPhysics` |

---

## Theming, `GlassStyle` & Quality Tiers

All widgets default to **`GlassStyle.ios27`**. Switch presets or customize light/dark variants app-wide via `LiquidGlassWidgets.wrap()`:

```dart
runApp(LiquidGlassWidgets.wrap(
  child: const MyApp(),
  theme: const GlassThemeData.ios27(),   // default — iOS 27 paraxial lens & frost
  // theme: const GlassThemeData.ios26(), // iOS 26 directional rim & refraction
  // theme: const GlassThemeData.minimal(), // shader-free calibrated BackdropFilter
));
```

Use `LiquidGlassSettings.clear(context)` (resolving `ios27Clear` or `ios26Clear`) for Apple's `UIGlassEffect.Style.clear` appearance over rich media, `GlassThemeVariant` + `GlassThemeSettings` for partial overrides, and `GlassSpecularSharpness` (`.soft`, `.medium`, `.sharp`) for specular highlight tightness.

**Override priority (highest wins):** Widget `settings:` / `quality:` → `GlassPage(themeOverride:)` / local `GlassTheme` → `LiquidGlassWidgets.wrap(theme:)`.

### Quality Tiers

| Tier | Renderer | Best For |
|---|---|---|
| **`GlassQuality.premium`** | Multi-pass Impeller GLSL (3D paraxial refraction, frost, chromatic dispersion, `lens_content_warp.frag`) | **Default for floating chrome, overlays & active lifted lenses** on Impeller. Caps to `standard` on Skia/Web. |
| **`GlassQuality.standard`** | Single-pass lightweight GLSL (`lightweight_glass.frag`, `interactive_indicator.frag`) | **Default for standalone body glass** and all Skia / Web / Desktop builds. |
| **`GlassQuality.minimal`** | Shader-free `BackdropFilter` + Rec. 709 saturation + rim stroke | Pair with `const GlassThemeData.minimal()` on ultra-constrained GPUs or renderers without custom shaders. |
| **`GlassSurfaceStyle.solid`** | Native opaque Cupertino surfaces (`0` shaders, `0` blur passes) | Scrolling inset-grouped cards (`GlassGroupedSection`), list tiles, and always-opaque modal sheets. |

<details>
<summary><strong>Optional Wallpaper Refraction on Skia and Web (<code>LiquidGlassScope</code>)</strong></summary>

<br>

On Skia and Web (`GlassQuality.standard`), indicator lenses can sample and refract a wallpaper image without Impeller's backdrop texture capture:
- **`GlassScaffold` / `GlassPage`**: Passing `background:` wires `LiquidGlassScope` and `GlassBackgroundSource` automatically.
- **Custom layout**: Wrap your `Stack` in `LiquidGlassScope` and mark the backdrop with `GlassBackgroundSource`:
  ```dart
  LiquidGlassScope(
    child: Stack(
      children: [
        Positioned.fill(
          child: GlassBackgroundSource(child: Image.asset('assets/wallpaper.jpg')),
        ),
        Center(
          child: GlassSegmentedControl(
            segments: const [GlassSegment(label: 'Day'), GlassSegment(label: 'Week')],
            selectedIndex: 0,
            onSegmentSelected: (_) {},
            quality: GlassQuality.standard,
          ),
        ),
      ],
    ),
  )
  ```

</details>

---

## Performance & Backdrop Grouping

1. **2-Read Hoisted Backdrop Grouping (`GlassBackdropGroup.hoisted`)**: On Impeller, every ungrouped `BackdropFilter` triggers a full-screen framebuffer copy. `GlassScaffold` automatically mounts `GlassBackdropGroup.hoisted` between your body and floating chrome — hoisting Pass-1 frost into one shared container and sharing Pass-2 backdrop reads so `N` non-overlapping floating surfaces cost **2 total framebuffer copies** instead of `N + 1` (measured **-31.3% dark raster time** and **-21.0% CPU** on iPhone 16 Pro at 120 Hz). Wrap custom floating button rows in `GlassBackdropGroup(child: Row(...))` or opt overlapping overlays out with `GlassBackdropGroup(enabled: false, child: ...)`.
2. **Order-Independent `O(N)` SDF Metaball Blending**: `LiquidGlassBlendGroup` precomputes cached geometry mattes using a single literal-indexed `O(N)` 2-nearest normal-weighted smooth union so facing edges merge seamlessly while parallel edges stay bulge-free.
3. **Lazy-Mounted Interactive Lenses**: `GlassSwitch`, `GlassSlider`, and `GlassSegmentedControl` hold **0 active shader layers at rest**, mounting their lifted optical lens only while pressed or dragged.
4. **Adaptive Runtime Quality (`adaptiveQuality: true`, `@experimental`)**: `GlassAdaptiveScope` benchmarks real raster frame timings and steps down (`premium` → frost-off → `standard` → `minimal`) under thermal throttling. See [`docs/ADAPTIVE_QUALITY.md`](docs/ADAPTIVE_QUALITY.md).
5. **Debug GPU Budget Monitor & Gyroscope Specular**: `GlassPerformanceMonitor` logs actionable diagnostics in debug/profile builds (`0` cost in release) if `premium` glass exceeds frame budgets. Feed gyroscope or scroll streams into `GlassMotionScope(stream: ...)` to animate specular highlight angles.

---

## Platform Support & PlatformViews

| Platform | Renderer | Active Pipeline |
|---|---|---|
| **iOS** | Impeller (Metal) | Full 16-shape precompiled `.metallib` shaders, paraxial refraction, chromatic dispersion |
| **Android (Vulkan / GLES)** | Impeller (Vulkan / GLES) | Full Vulkan pipeline (8-shape GLES variant to avoid driver stalls); async shader preload |
| **macOS** | Impeller (Metal) | Full 16-shape precompiled `.metallib` shaders, keyboard traversal & focus rings |
| **Web (CanvasKit / Wasm)** | Skia / SkWasm | Single-pass `GlassQuality.standard` shader + optional `LiquidGlassScope` refraction |
| **Windows & Linux** | Skia / Impeller | `GlassQuality.standard` default; async preload avoids first-frame stalls |

**Rendering glass over Maps, WebViews, or Video (`PlatformView`)**:
- For modal overlays above a native `PlatformView`, pass `platformViewBackdrop: true` on `GlassModalSheet`, `GlassMenu`, or `GlassPopover` to route safely around hybrid-composition capture limitations.
- For floating bars over a `PlatformView` where native transparency is desired instead of a solid fallback fill, set `platformViewMode: PlatformViewGlassMode.passthrough` on `LiquidGlassSettings`.
- See [`docs/PLATFORM_SUPPORT.md`](docs/PLATFORM_SUPPORT.md) for the complete platform and PlatformView matrix.

---

## Accessibility, Keyboard & RTL

System accessibility preferences work out of the box with zero extra configuration:

| Capability | Built-In Behaviour |
|---|---|
| **Reduce Motion** | Spring, morph, and jelly physics snap cleanly to their destination |
| **Increase Contrast / Reduce Transparency** | Replaces custom shaders with high-contrast frosted panels (`GlassAccessibilityScope(reduceTransparency: true)` available for manual override) |
| **On/Off Switch Labels** | `GlassSwitch` renders native `I`/`O` track glyphs when `MediaQuery.onOffSwitchLabelsOf(context)` is enabled |
| **Screen Readers & Tap Targets** | Level-1 headings on `GlassAppBar` / `GlassLargeTitle`, `AXSwitch` / `AXRadioButton` traits on macOS & iOS (`GlassListTile.semanticsChecked`, `GlassToggle.button(semanticsInMutuallyExclusiveGroup:)`), `GlassSlider.semanticFormatterCallback`, and ≥ 44 pt semantic/touch targets |
| **Keyboard & RTL** | Full Tab traversal, Space/Enter activation, Arrow-key adjustment on `GlassSlider` & `GlassSegmentedControl`, RTL mirroring, and per-label `textDirection` on `GlassToggle.button` |

> **Note on Reduce Transparency:** Until Flutter exposes a dedicated `AccessibilityFeatures.reduceTransparency` flag ([flutter/flutter#190318](https://github.com/flutter/flutter/issues/190318)), the library maps `MediaQuery.highContrastOf(context)` automatically and supports explicit override via `GlassAccessibilityScope(reduceTransparency: true, ...)`.

---

## AI Coding Agent Skill

Building with **Antigravity**, **Cursor**, **Claude Code**, or **GitHub Copilot**? Install the official skill so your assistant writes idiomatic `liquid_glass_widgets` code instead of hallucinating APIs or hand-rolling `BackdropFilter` stacks:

- **Antigravity / Gemini CLI**:
  ```bash
  mkdir -p .agents/skills/liquid-glass-widgets
  curl -sSL https://raw.githubusercontent.com/sdegenaar/liquid_glass_widgets/main/skills/liquid-glass-widgets/SKILL.md \
    -o .agents/skills/liquid-glass-widgets/SKILL.md
  ```
- **Claude Code**: Save [`skills/liquid-glass-widgets/SKILL.md`](skills/liquid-glass-widgets/SKILL.md) to `.claude/skills/liquid-glass-widgets/SKILL.md`.
- **Cursor**: Copy [`skills/liquid-glass-widgets/SKILL.md`](skills/liquid-glass-widgets/SKILL.md) to `.cursor/rules/liquid-glass.mdc`.
- **Other IDEs**: See [`skills/README.md`](skills/README.md).

---

## Showcase Apps & Demos

Explore full iOS 27 reference apps and isolated component demos inside [`example/`](example/):

| Showcase App | Run Command |
|---|---|
| **Widget Catalog (iOS 27 / iOS 26)** | `cd example && flutter run` |
| **Apple Mail (Pinned Chrome & Morphs)** | `cd example && flutter run -t lib/apple_mail/apple_mail_demo.dart` |
| **Apple Music (Searchable & Minimizable Bar)** | `cd example && flutter run -t lib/apple_music/apple_music_demo.dart` |
| **Apple Podcasts** | `cd example && flutter run -t lib/apple_podcasts/apple_podcasts_demo.dart` |
| **Apple Messages (Teardrop Menus)** | `cd example && flutter run -t lib/apple_messages/apple_messages_demo.dart` |
| **Apple News** | `cd example && flutter run -t lib/apple_news/apple_news_demo.dart` |
| **Apple Lock Screen** | `cd example && flutter run -t lib/apple_lockscreen/keypad_lock_screen_demo.dart` |
| **Wanderlust (Travel Showcase)** | `cd example/showcase && flutter pub get && flutter run` |

<details>
<summary><strong>15 Focused Component Demos (<code>example/lib/demos/</code>)</strong></summary>

<br>

| Demo | Run Command (from `example/`) |
|---|---|
| `indicator_parity_demo.dart` — all 4 lifted lens controls side-by-side | `flutter run -t lib/demos/indicator_parity_demo.dart` |
| `glass_modal_sheet_demo.dart` — peek / half / full / fitted + droplet morph | `flutter run -t lib/demos/glass_modal_sheet_demo.dart` |
| `glass_menu_demo.dart` — all 9 teardrop menu alignments | `flutter run -t lib/demos/glass_menu_demo.dart` |
| `minimizable_bar_demo.dart` — scroll-to-minimize & `bottomAccessory` | `flutter run -t lib/demos/minimizable_bar_demo.dart` |
| `searchable_bar_demo.dart` — morphing searchable bottom bar | `flutter run -t lib/demos/searchable_bar_demo.dart` |
| `tab_bar_menu_demo.dart` — native pull-down menus on tab bars | `flutter run -t lib/demos/tab_bar_menu_demo.dart` |
| `glass_tab_bar_bottom_demo.dart` — lifted tab bar lens masking | `flutter run -t lib/demos/glass_tab_bar_bottom_demo.dart` |
| `glass_tab_bar_scrollable_demo.dart` — scrollable inline tab bar | `flutter run -t lib/demos/glass_tab_bar_scrollable_demo.dart` |
| `bottom_bar_tab_width_demo.dart` — `tabWidth` layout patterns | `flutter run -t lib/demos/bottom_bar_tab_width_demo.dart` |
| `nav_bar_patterns_demo.dart` — `GlassAppBar.pinned` & nested nav morphs | `flutter run -t lib/demos/nav_bar_patterns_demo.dart` |
| `content_aware_brightness_demo.dart` — WCAG light/dark bar adaptation | `flutter run -t lib/demos/content_aware_brightness_demo.dart` |
| `color_fidelity_demo.dart` — `LiquidGlassSettings.clear` vs regular glass | `flutter run -t lib/demos/color_fidelity_demo.dart` |
| `quality_comparison_demo.dart` — Premium vs Standard vs Minimal | `flutter run -t lib/demos/quality_comparison_demo.dart` |
| `lists_pickers_and_nav_demo.dart` — swipe actions, reorder, pickers, nav stack | `flutter run -t lib/demos/lists_pickers_and_nav_demo.dart` |
| `shape_debug_demo.dart` — superellipse & custom `GlassButton` shapes | `flutter run -t lib/demos/shape_debug_demo.dart` |

</details>

---

## Documentation

| Guide | What It Covers |
|---|---|
| **[Architecture & Engineering Design](docs/ARCHITECTURE.md)** | 5-layer architecture, GPU shaders, and provenance standards |
| **[iOS 26 & 27 Optics & Parity Spec](docs/IOS26_27_OPTICS_SPEC.md)** | CoreAnimation `glassFace` optical laws, GPU invariants & parity briefs |
| **[Platform Support Matrix](docs/PLATFORM_SUPPORT.md)** | Renderer tiers, PlatformViews, and cross-platform shader compatibility |
| **[Liquid Morph Engine](docs/LIQUID_MORPH_ENGINE.md)** | Spring physics & custom teardrop/droplet morph integration |
| **[Modal Sheets Guide](docs/GLASS_MODAL_SHEETS_GUIDE.md)** | Full `GlassModalSheet` API, fitted detents, solid style & scroll sync |
| **[Navigation & Pinned Chrome](docs/GLASS_NAVIGATION_TRANSITION.md)** | `GlassNavigationShell`, `GlassAppBar.pinned`, bezel clips & iPhone Duo bars |
| **[Adaptive Quality Calibration](docs/ADAPTIVE_QUALITY.md)** | `GlassAdaptiveScope` benchmarks, cold-start persistence & diagnostics |
| **[Progressive Blur](docs/PROGRESSIVE_BLUR.md)** & **[Popover Blur Ramp](docs/POPOVER_BLUR_RAMP.md)** | Variable blur overlays and popover ramp optics |
| **[Roadmap](docs/ROADMAP.md)** | Planned milestones and `2.0.0` roadmap |
| **[Migration Guide (0.x → 1.0)](docs/MIGRATION_0.x_TO_1.0.md)** | Breaking changes and upgrade path from `0.x` |
| **[AI Agent Skill](skills/liquid-glass-widgets/SKILL.md)** & **[Contributor Guide](AGENTS.md)** | Consumer AI skill & repository contribution/shader guidelines |

---

## Testing & Known Limitations

```bash
flutter test                       # Unit, widget & golden tests
flutter test --exclude-tags golden # Fast unit & widget suite (4,800+ tests)
flutter test --tags golden         # macOS Impeller golden tests
```

- **`cupertino_icons`**: Keep `cupertino_icons: ^1.0.8` in your app's `pubspec.yaml` so Cupertino icons do not render as `?` boxes.
- **Custom `GlassScaffold` backgrounds**: `GlassScaffold.backgroundColor` sets both the fallback background and the scroll-edge fade tint; pass it explicitly when using a dark custom `background:` image if you want a custom fade color.
- **Native `PlatformView` capture**: Impeller's `BackdropFilter` cannot directly refract native `UiKitView` / `AndroidView` textures — use `platformViewBackdrop: true` on overlays or `PlatformViewGlassMode.passthrough` on bars (see [Platform Support](docs/PLATFORM_SUPPORT.md)).

---

## Dependencies, Credits & License

**Zero third-party `pubspec.yaml` dependencies.** Built exclusively on the Flutter SDK (`flutter: sdk: flutter`).

Special thanks to **Tim Lehmann** ([whynotmake.it](https://github.com/whynotmake-it)) and the [whynotmake-it](https://github.com/whynotmake-it/flutter_liquid_glass) team:
- [`liquid_glass_renderer`](https://github.com/whynotmake-it/flutter_liquid_glass/tree/main/packages/liquid_glass_renderer) (MIT License): Pioneered the foundational fragment shader pipeline, blend group tracking, and texture capture architecture maintained in-tree in [`lib/src/engine/`](lib/src/engine/).
- [`motor`](https://github.com/whynotmake-it/rivership/tree/main/packages/motor) (MIT License): Designed the `CupertinoMotion` spring physics model adapted in [`lib/utils/glass_spring.dart`](lib/utils/glass_spring.dart).

See [`THIRD_PARTY_NOTICES`](THIRD_PARTY_NOTICES) and [`lib/src/engine/ATTRIBUTION.md`](lib/src/engine/ATTRIBUTION.md) for complete notices. Contributions are welcome — see [`AGENTS.md`](AGENTS.md). Licensed under **MIT** ([`LICENSE`](LICENSE)).
