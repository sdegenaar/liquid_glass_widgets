<div align="center">

# Liquid Glass Widgets

**Apple's iOS 27 & iOS 26 Liquid Glass for Flutter — calibrated against CoreAnimation, built for 120 Hz across all 6 platforms, with zero third-party dependencies.**

[![pub package](https://img.shields.io/pub/v/liquid_glass_widgets.svg?label=pub.dev&labelColor=333940&logo=dart)](https://pub.dev/packages/liquid_glass_widgets)
[![pub points](https://img.shields.io/pub/points/liquid_glass_widgets?label=pub%20points&labelColor=333940)](https://pub.dev/packages/liquid_glass_widgets/score)
[![likes](https://img.shields.io/pub/likes/liquid_glass_widgets?label=likes&labelColor=333940)](https://pub.dev/packages/liquid_glass_widgets/score)
![Flutter](https://img.shields.io/badge/Flutter-%E2%89%A53.41-02569B?logo=flutter&logoColor=white)
[![CI](https://github.com/sdegenaar/liquid_glass_widgets/actions/workflows/ci.yml/badge.svg)](https://github.com/sdegenaar/liquid_glass_widgets/actions/workflows/ci.yml)
[![codecov](https://codecov.io/gh/sdegenaar/liquid_glass_widgets/graph/badge.svg)](https://codecov.io/gh/sdegenaar/liquid_glass_widgets)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](https://opensource.org/licenses/MIT)

<br>

<img src="docs/assets/readme/hero_showcase.webp" width="880" alt="Four flagship iOS 27.0 Simulator captures of Liquid Glass Widgets: OLED Dark Mode Apple Podcasts with floating mini-player and searchable GlassTabBar, Wanderlust Kyoto dark luxury travel hero with compact GlassPageControl, Sunset Coral Liquid Timetable Clear Crystal AdaptiveGlass.cutout scroll-merging bridge, and Takt Braun Alabaster Light Mode rotary timer dial with prominent vermilion Liquid Glass Start pill and animated mechanical GlassTabBar icons">

<sub>Captured live on iOS 27.0 Simulator (<code>GlassStyle.ios27</code>, Impeller Metal) from <a href="example/lib/apple_podcasts/apple_podcasts_demo.dart">Apple Podcasts</a>, <a href="example/lib/wanderlust/wanderlust_demo.dart">Wanderlust</a>, <a href="example/lib/demos/timetable_liquid_merge_demo.dart">Liquid Timetable</a>, and <a href="example/lib/takt/takt_demo.dart">Takt</a>.</sub>

</div>

---

## Contents

- [Live in Motion (iOS 27.0 Simulator)](#live-in-motion-ios-270-simulator)
- [Why `liquid_glass_widgets`?](#why-liquid_glass_widgets)
- [Quick Start](#quick-start)
- [Widget Tour](#widget-tour)
  - [Glass, Blend Groups, and Keynote Optics](#glass-blend-groups-and-keynote-optics) · [GPU Cutouts and Scroll Merging (`AdaptiveGlass.cutout`)](#gpu-cutouts-and-scroll-merging-adaptiveglasscutout)
  - [Lifted Controls and Solid Lists](#lifted-controls-and-solid-lists) · [Floating Tab Bar](#floating-tab-bar) · [Pinned Navigation and Bars](#pinned-navigation-and-bars)
  - [Menus, Palettes, and Date Picker](#menus-palettes-and-date-picker) · [Sheets, Popovers, TipKit, and Dialogs](#sheets-popovers-tipkit-and-dialogs)
- [1:1 Native Apple Reference Apps](#11-native-apple-reference-apps)
- [Measured Against Native iOS 27.0](#measured-against-native-ios-270)
- [Performance (120 Hz ProMotion)](#performance-120-hz-promotion)
- [Platforms and Accessibility](#platforms-and-accessibility) · [AI Coding Agent Skill](#ai-coding-agent-skill) · [Showcase Apps and Docs](#showcase-apps-and-docs)

---

## Live in Motion (iOS 27.0 Simulator)

<div align="center">

<table>
  <tr>
    <td align="center" width="33%">
      <img src="docs/assets/readme/alabaster_dunes_reel.webp" width="250" alt="Alabaster Dunes slow-motion iOS 27 motion reel: crystal droplet refracting desert dunes, slow metaball merge into the 3-action pill and compose orb, horizontal scrub lens, and Alabaster Day to Obsidian Night light-angle sweep">
      <br><sub><strong>Alabaster Dunes Keynote Optics</strong><br>Slow-motion droplet refraction, metaball orb fusion &amp; Day ↔ Night sweep</sub>
    </td>
    <td align="center" width="33%">
      <img src="docs/assets/readme/motion_reel.webp" width="250" alt="Wanderlust travel app live iOS 27 motion reel: hero pager glide, accent GlassPalettePicker menu, slow-motion curved-rim GlassTabBar refraction and scroll-to-minimize over photography, sort menu, tab switching, and graphical booking calendar">
      <br><sub><strong>Wanderlust Luxury Travel App</strong><br>Hero parallax, inline accent palettes, floating tabs, menus &amp; booking</sub>
    </td>
    <td align="center" width="33%">
      <img src="docs/assets/readme/timetable_merge_reel.webp" width="250" alt="Sunset Coral Liquid Timetable slow-motion iOS 27 motion reel: AdaptiveGlass.cutout GPU SDF smooth boolean subtraction pulling dark and clear crystal glass slabs across a refracting coral-gold liquid neck during scroll">
      <br><sub><strong>Liquid Timetable (<code>AdaptiveGlass.cutout</code>)</strong><br>Sunset Coral slow-motion GPU SDF smooth boolean scroll-merging bridge</sub>
    </td>
  </tr>
</table>

<br>

<table>
  <tr>
    <td align="center" width="50%">
      <img src="docs/assets/readme/tab_bar_refraction_reel.webp" width="400" alt="Ultra-slow macro close-up of Dark Mode GlassTabBar on iOS 27.0 Simulator: colorful travel photography refracting through the curved dark liquid glass rim, followed by a slow finger drag lifting the magnifying crystal lens with prismatic dispersion as white outline icons seamlessly bend and morph into magnified blue filled active icons across Explore, Saved, and Trips">
      <br><sub><strong>Slow-Motion <code>GlassTabBar</code> Macro Refraction (Dark)</strong><br>Curved-rim photography refraction &amp; lifted crystal lens (<code>LensContentWarp</code>) bending outline → filled icons across <em>Explore → Saved → Trips</em></sub>
    </td>
    <td align="center" width="50%">
      <img src="docs/assets/readme/takt_tab_bar_reel.webp" width="400" alt="Macro close-up of Takt's Braun Alabaster Light Mode GlassTabBar on iOS 27.0 Simulator: pastel workout bento cards and a curved 12 dial crown refracting behind the frosted pill as the lifted prismatic crystal lens sweeps across four custom 120 Hz mechanical icons (Timer vermilion arc, Routines popping bento tile, Clock 360° hands, and Settings CNC-fluted knob)">
      <br><sub><strong>Takt Animated Braun Icons &amp; Prismatic Lens (Light)</strong><br>Pastel bento &amp; curved dial refraction paired with custom 120 Hz mechanical tab icons across <em>Routines → Clock → Settings → Timer</em></sub>
    </td>
  </tr>
</table>

</div>

---

## Why `liquid_glass_widgets`?

- **Calibrated to live iOS 27 & iOS 26 (`GlassStyle.ios27` / `ios26`).** Snell's-law optical refraction, dark quadratic luminance curves, lifted magnifying lenses, `13 pt` SDF-filleted popover pointers, scroll-under hairline bars, and teardrop spring physics tuned pixel-by-pixel against live iOS 27.0 Simulator captures.
- **Real GPU SDF geometry & optical primitives.** Merge neighbouring controls with `LiquidGlassBlendGroup` metaballs, carve live refracting cutouts and scroll-merging bridges with `AdaptiveGlass.cutout`, and frost scroll edges at half-resolution with `ProgressiveBlur`.
- **65+ drop-in Cupertino widgets, zero boilerplate.** Shaders compile lazily on first mount and upgrade in place with zero subtree remounts. Drop widgets straight into any `CupertinoApp` or `MaterialApp`.
- **120 Hz ProMotion & `67 KB` Metal shaders.** Measured on physical iPhone 16 Pro at **~2.0 ms** raster (`0` missed frames) on `GlassScaffold` chrome and **2.5–2.7 ms** on hoisted scrolling glass lists — while resting switches, sliders, and segmented controls mount **0 active shaders**.
- **True 6-platform support & real Flutter compositing.** Full Impeller `premium` glass on iOS, Android, and macOS; lightweight `standard` shader on Web (CanvasKit/Wasm), Windows, and Linux; shader-free `minimal` and opaque `GlassSurfaceStyle.solid` cards — and glass works cleanly inside `Opacity`, `ShaderMask`, and over `PlatformView`s.
- **Accessibility, keyboard, RTL & AI skill included.** Bridges native iOS `UIAccessibility.isReduceTransparencyEnabled` (zero third-party deps) alongside Reduce Motion, Increase Contrast, and iOS On/Off switch labels, with ≥ 44 pt touch targets, VoiceOver/TalkBack roles, full keyboard traversal, RTL mirroring, iPadOS/macOS multi-window support (`GlassSheetSizing`, `GlassWindowActivityScope`), and an official [`SKILL.md`](skills/liquid-glass-widgets-usage/SKILL.md).

---

## Quick Start

```bash
flutter pub add liquid_glass_widgets
```

Requires **Flutter ≥ 3.41.0** (Dart ≥ 3.5.0). Zero setup required — drop `GlassScaffold` straight into `runApp`:

```dart
import 'package:flutter/cupertino.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

void main() => runApp(const CupertinoApp(home: WanderlustQuickStart()));

class WanderlustQuickStart extends StatefulWidget {
  const WanderlustQuickStart({super.key});
  @override
  State<WanderlustQuickStart> createState() => _WanderlustQuickStartState();
}

class _WanderlustQuickStartState extends State<WanderlustQuickStart> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    return GlassScaffold(
      background: const DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF0A1929), Color(0xFF1B3B6F), Color(0xFF2B194D)],
          ),
        ),
      ),
      appBar: const GlassAppBar(title: Text('WANDERLUST')),
      bottomBar: GlassTabBar.bottom(
        selectedIndex: _tab,
        onTabSelected: (i) => setState(() => _tab = i),
        tabs: const [
          GlassTab(icon: Icon(CupertinoIcons.compass_fill), label: 'Explore'),
          GlassTab(icon: Icon(CupertinoIcons.heart_fill), label: 'Saved'),
          GlassTab(icon: Icon(CupertinoIcons.bag_fill), label: 'Trips'),
        ],
      ),
      body: Center(
        child: GlassButton.custom(
          useOwnLayer: true,
          size: GlassButtonSize.large,
          style: GlassButtonStyle.prominent,
          onTap: () {},
          child: const Text('Reserve Stay'),
        ),
      ),
    );
  }
}
```

<details>
<summary><strong>Optional startup pre-warm, global theming (<code>LiquidGlassWidgets.wrap</code>), <code>MaterialApp</code> &amp; Flutter 3.50+ <code>cupertino_ui</code></strong></summary>

<br>

- **Zero first-frame shader transition on iOS/macOS + global theme (`GlassStyle.ios27` / `ios26` / `minimal`):**
  ```dart
  void main() async {
    WidgetsFlutterBinding.ensureInitialized();
    await LiquidGlassWidgets.initialize(); // optional startup pre-warm
    runApp(LiquidGlassWidgets.wrap(
      theme: const GlassThemeData.ios27(), // or .ios26() / .minimal()
      child: const MyApp(),
    ));
  }
  ```
- **`MaterialApp` brightness bridging:** Pass `brightnessResolver: Theme.maybeBrightnessOf` so glass follows your `ThemeMode`, and wrap `MaterialApp.builder` in a transparent `Material` if you don't mount a Material `Scaffold`:
  ```dart
  runApp(LiquidGlassWidgets.wrap(
    brightnessResolver: Theme.maybeBrightnessOf,
    child: MaterialApp(
      builder: (context, child) =>
          Material(type: MaterialType.transparency, child: child!),
      home: const WanderlustQuickStart(),
    ),
  ));
  ```
- **Flutter 3.50+ `package:cupertino_ui`:** Add `builder: (context, child) => CupertinoUiCompatibilityBridge(child: child!)` (from `package:cupertino_ui`) to `CupertinoApp`.

</details>

---

## Widget Tour

Every major iOS 26 / 27 component maps 1:1 to its native Apple equivalent:

| Widget | Apple / SwiftUI Equivalent | What It Does |
|---|---|---|
| [`GlassContainer`](#glass-blend-groups-and-keynote-optics), `LiquidGlassBlendGroup` | `UIGlassEffect`, `UIGlassContainerEffect` | Regular, clear, and tinted glass surfaces plus real GPU metaball shape merging |
| [`AdaptiveGlass.cutout`](#gpu-cutouts-and-scroll-merging-adaptiveglasscutout), `AdaptiveGlass.grouped` | Custom SDF glass geometry | Smooth GPU boolean subtraction (`smoothMax`) for refracting cutouts & scroll-merging bridges |
| [`GlassButton`](#glass-blend-groups-and-keynote-optics), `GlassIconButton`, `GlassToggle.button` | `UIButton.Configuration.glass()`, `Toggle(.button)` | Filled, prominent, and `.clear` glass buttons in 4 native sizes (`mini`–`large`) |
| [`GlassColorWell`](#menus-palettes-and-date-picker), `GlassPalettePicker` | `UIColorWell` / `ColorPicker`, `Picker(.palette)` | Chromatic-ring swatch trigger and inline horizontal swatch/icon palette rows |
| [`GlassSwitch`](#lifted-controls-and-solid-lists), `GlassSlider`, `GlassSegmentedControl` | `UISwitch`, `UISlider`, `UISegmentedControl` | Interactive controls whose thumbs and pills lift into magnifying crystal lenses |
| [`GlassGroupedSection`](#lifted-controls-and-solid-lists), `SliverGlassGroupedSection`, `GlassSwipeActions` | `List(.insetGrouped)`, `.swipeActions()` | Shader-free `solid` or glass grouped lists with transparent iOS 27 swipe actions |
| [`GlassTabBar`](#floating-tab-bar) (`.bottom`, `.searchable`, `.minimizable`) | `UITabBar`, `TabView` | Floating lens tab bar with search morph, scroll-to-minimize, and `bottomAccessory` |
| [`GlassNavigationShell`](#pinned-navigation-and-bars), `GlassAppBar.pinned`, `GlassToolbar` | `UINavigationBar`, `UIToolbar`, `NavigationStack` | Pinned chrome across pushes, scroll-under hairline blur, back history, half-res `ProgressiveBlur` |
| [`GlassMenu`](#menus-palettes-and-date-picker), `GlassPullDownButton`, `GlassContextMenu` | `UIMenu`, `UIContextMenuInteraction` | Teardrop-morphed menus with submenus, glide selection, inline palettes, and row lift |
| [`GlassDatePicker`](#menus-palettes-and-date-picker), `GlassEditMenu`, `GlassTextMagnifier` | `UIDatePicker`, `UIEditMenuInteraction`, `UITextLoupe` | Compact/graphical/wheel pickers, 44 pt liquid edit pill, and 1.25× selection loupe |
| [`GlassModalSheet`](#sheets-popovers-tipkit-and-dialogs), `GlassPopover`, `GlassTip`, `GlassDialog` | `UISheetPresentationController`, `UIPopover`, `TipKit`, `UIAlertController` | Droplet-morphed multi-detent sheets, 13 pt arrowed popovers, non-blocking TipKit tips, and 320 pt alerts |

---

### Glass, Blend Groups, and Keynote Optics

<div align="center">
<img src="docs/assets/readme/section_glass_buttons.webp" width="860" alt="Three Alabaster Dunes iOS 27.0 Simulator captures: resting Alabaster Day clear crystal toolbar pill and compose orb, active touch droplet refracting the dune crest while the compose orb metaball-merges into the 3-action pill, and moonlit Obsidian Night crystal droplet with grazing specular rim lighting">
</div>

`GlassContainer`, `GlassButton`, and `AdaptiveGlass.grouped` share the same CoreAnimation-calibrated Impeller shader across regular (`ios27Light` / `ios27Dark`), crystal-clear (`LiquidGlassSettings.ios27Clear`), and prominent tinted surfaces. Place neighbouring elements inside `AdaptiveLiquidGlassLayer` (`blendAmount: 40`) or `LiquidGlassBlendGroup` so droplets, buttons, and pills physically fuse with liquid mercury necks and grazing specular rims.

```dart
// Shared GPU metaball layer (as in Alabaster Dunes)
AdaptiveLiquidGlassLayer(
  quality: GlassQuality.premium,
  blendAmount: 40,
  settings: LiquidGlassSettings.ios27Clear,
  child: Stack(
    children: [
      Positioned(
        left: 22,
        bottom: 12,
        width: 192,
        height: 55,
        child: AdaptiveGlass.grouped(
          shape: const LiquidRoundedSuperellipse(borderRadius: 27.5),
          quality: GlassQuality.premium,
          child: const ActionPillIcons(),
        ),
      ),
      Positioned(
        right: 22 + dragDeltaX,
        bottom: 12,
        width: 55,
        height: 55,
        child: AdaptiveGlass.grouped(
          shape: const LiquidOval(),
          quality: GlassQuality.premium,
          child: const Icon(CupertinoIcons.square_pencil),
        ),
      ),
    ],
  ),
)
```

---

### GPU Cutouts and Scroll Merging (`AdaptiveGlass.cutout`)

<div align="center">
<img src="docs/assets/readme/section_cutout_merge.webp" width="860" alt="Three Sunset Coral Liquid Timetable iOS 27.0 Simulator captures showing AdaptiveGlass.cutout GPU SDF smooth boolean subtraction: separated Dark Liquid Glass header and schedule slabs at rest, mid-scroll coral-amber liquid glass bridge refracting the golden Product Design badge, and warm rose-peach Light Liquid Glass mid-merge bridge">
</div>

Register `AdaptiveGlass.cutout` inside an `AdaptiveLiquidGlassLayer` / `LiquidGlassBlendGroup` to smoothly subtract shapes directly in the GPU SDF geometry pass (`smoothMax(dPos, -dCut, blend)`). Carved edges get full 3D dome normals, Snell's-law refraction, chromatic dispersion, and exact iso-contour frost clipping — ideal for scroll-merging sheets, dynamic island notches, and sculptural cutaways.

```dart
AdaptiveLiquidGlassLayer(
  quality: GlassQuality.premium,
  blendAmount: 36,
  child: Stack(
    children: [
      AdaptiveGlass.grouped(
        shape: const LiquidRoundedSuperellipse(borderRadius: 38),
        quality: GlassQuality.premium,
        child: const SizedBox.expand(),
      ),
      Positioned(
        left: -24,
        top: bridgeY,
        width: cutoutWidth,
        height: gapHeight,
        child: AdaptiveGlass.cutout(
          shape: const LiquidRoundedSuperellipse(borderRadius: 38),
        ),
      ),
    ],
  ),
)
```

---

### Lifted Controls and Solid Lists

<div align="center">
<img src="docs/assets/readme/section_controls.webp" width="660" alt="Left: Wanderlust Light Mode Filters GlassModalSheet with GlassSlider, GlassSegmentedControl, GlassStepper, GlassToggle.button chips, and GlassSwitch. Right: Wanderlust Detail page with Amenities chips and shader-free GlassSurfaceStyle.solid GlassGroupedSection disclosures">
</div>

`GlassSwitch`, `GlassSlider`, and `GlassSegmentedControl` rest at **0 active shaders** and lift into two-layer magnifying crystal lenses (`LensContentWarp`) on touch. For dense scrolling lists, pass `surfaceStyle: GlassSurfaceStyle.solid` to `GlassGroupedSection` or `SliverGlassGroupedSection` — child disclosures, tiles, badges, and `GlassSwipeActions` adapt automatically at zero shader cost.

```dart
GlassSlider(value: maxPrice, min: 300, max: 2500, onChanged: onPriceChanged)
GlassSegmentedControl(
  segments: const [
    GlassSegment(label: 'Any'),
    GlassSegment(label: 'Family'),
    GlassSegment(label: 'Retreat'),
  ],
  selectedIndex: stayType,
  onSegmentSelected: onStayTypeChanged,
)
GlassStepper(value: guests.toDouble(), min: 1, max: 10, onChanged: onGuestsChanged)
GlassSwitch(value: instantBook, onChanged: onInstantBookChanged)

GlassGroupedSection(
  surfaceStyle: GlassSurfaceStyle.solid,
  children: [
    GlassDisclosureGroup(
      leading: const Icon(CupertinoIcons.clock),
      title: const Text('Check-in & check-out'),
      children: [const Text('Check-in from 3:00 PM, check-out by 11:00 AM.')],
    ),
  ],
)
```

---

### Floating Tab Bar

<div align="center">
<img src="docs/assets/readme/section_tab_bar.webp" width="660" alt="Left: Apple Music dark GlassTabBar.searchable with floating Now Playing glass pill refracting red artwork. Right: Wanderlust warm Ivory Light Mode feed with GlassTabBar.minimizable and trailing Concierge circle button refracting colorful travel photography">
</div>

`GlassTabBar` covers all four native iOS 26/27 placements — `.bottom`, `.inline`, `.searchable` (morphing search pill), and `.minimizable` (scroll-to-collapse like Apple Music) — with `bottomAccessory` capsules, `trailingButton` / `extraButton` circles, detached `GlassTab(role: GlassTabRole.prominent)` tabs, lifted magnifying lens drag-to-select (see the [slow-motion Dark & Light macro refraction reels](#live-in-motion-ios-270-simulator) above for both the outline-to-fill icon warp and custom 120 Hz mechanical icons), badges, RTL mirroring, and `adaptiveBrightness: true`.

```dart
GlassScaffold(
  body: CustomScrollView(controller: scrollController, slivers: ...),
  bottomBar: GlassTabBar.minimizable(
    tabs: const [
      GlassTab(label: 'Explore', icon: Icon(CupertinoIcons.compass), activeIcon: Icon(CupertinoIcons.compass_fill)),
      GlassTab(label: 'Saved', icon: Icon(CupertinoIcons.heart), activeIcon: Icon(CupertinoIcons.heart_fill)),
      GlassTab(label: 'Trips', icon: Icon(CupertinoIcons.bag), activeIcon: Icon(CupertinoIcons.bag_fill)),
    ],
    selectedIndex: index,
    onTabSelected: (i) => setState(() => index = i),
    minimizeController: minimizeController,
    scrollController: scrollController,
    trailingButton: GlassTabBarTrailingButton(
      icon: const Icon(CupertinoIcons.sparkles),
      label: 'Concierge',
      onTap: openConcierge,
    ),
  ),
)
```

---

### Pinned Navigation and Bars

<div align="center">
<img src="docs/assets/readme/section_navigation.webp" width="860" alt="Three iOS 27 screens: Apple Mail Inbox with GlassNavigationShell pinned back, Select, overflow, and floating bottom search and compose chrome, Wanderlust Maple Garden Ryokan dark detail page with concentric Reserve bar, and Wanderlust adaptive Light Mode Concierge chat">
</div>

Pair `GlassNavigationShell` with `GlassAppBar.pinned` so back buttons and actions stay pinned and gel-morph across route pushes, nested tabbed navigators, and in-place state updates; collapse lower-priority items into an overflow menu via `GlassBarItem.visibilityPriority` (locking critical actions with `.pinned`); bind `GlassAppBar(scrollController:)` for frame-0 iOS 27 scroll-under blur, 1-physical-pixel hairlines, and optional scroll-to-minimize (`minimizationBehavior`); and soften edges with half-resolution `ProgressiveBlur`.

```dart
GlassNavigationShell(
  child: GlassScaffold(
    appBar: GlassAppBar.pinned(
      scrollController: scrollController,
      title: const Text('Mailboxes'),
      actions: [
        GlassBarItem.text(
          title: 'Edit',
          visibilityPriority: GlassBarItemVisibilityPriority.high,
          onTap: toggleEdit,
        ),
      ],
    ),
    body: ...,
  ),
)
```

---

### Menus, Palettes, and Date Picker

<div align="center">
<img src="docs/assets/readme/section_menus_pickers.webp" width="860" alt="Three iOS 27 Wanderlust screens: Dark sort GlassPullDownButton with inline GlassPalettePicker view-mode icons, Light Mode profile menu with Accent Colour swatch GlassPalettePicker over a crisp blurred GlassAppBar, and Reserve modal sheet with graphical GlassDatePicker and GlassStepper controls">
</div>

`GlassPullDownButton` and `GlassMenu` grow out of their triggers with teardrop spring physics, nested submenus, leading selection checkmarks (`GlassMenuItem.isChecked`), continuous finger-scrubbing, and inline `GlassPalettePicker<T>` swatch/icon rows (`0` nested `BackdropFilter`s). Text fields gain `GlassEditMenu` and the `1.25×` `GlassTextMagnifier` loupe, while `GlassDatePicker` covers `.compact`, `.graphical`, and `.wheel` modes.

```dart
GlassPullDownButton(
  icon: const Icon(CupertinoIcons.person_crop_circle),
  menuWidth: 256,
  items: [
    GlassPalettePicker<Color>(
      title: 'Accent Colour',
      value: accent,
      onChanged: onAccentChanged,
      options: accentSwatches,
    ),
    const GlassMenuDivider(),
    GlassMenuItem(
      title: isDark ? 'Light Appearance' : 'Dark Appearance',
      icon: Icon(isDark ? CupertinoIcons.sun_max_fill : CupertinoIcons.moon_fill),
      onTap: toggleBrightness,
    ),
    GlassMenuItem(
      title: 'Concierge',
      icon: const Icon(CupertinoIcons.sparkles),
      onTap: openConcierge,
    ),
  ],
)

GlassDatePicker.graphical(
  initialDateTime: checkIn,
  minimumDate: DateTime.now(),
  tintColor: accent,
  onDateTimeChanged: onDateChanged,
)
```

---

### Sheets, Popovers, TipKit, and Dialogs

<div align="center">
<img src="docs/assets/readme/section_overlays_tips.webp" width="860" alt="Four iOS 27 overlay captures: Wanderlust non-blocking TipKit GlassTip pointing at the favorite heart, Alabaster Dunes 13 pt SDF-filleted arrowed GlassPopover folder picker, Alabaster Dunes orb-morphed frosted GlassModalSheet field note composer, and Wanderlust 320 pt Reservation Confirmed GlassDialog">
</div>

- **`GlassTip` & `GlassTip.inline`:** TipKit parity with non-blocking hit-through scrolling/tapping (`GlassTipBackgroundInteraction.enabled`), root-overlay mounting above nav chrome, and inline `TipView` cards.
- **Arrowed `GlassPopover(showArrow: true)`:** Single integral `13 pt` SDF-filleted glass pointer with automatic screen-edge flipping (`GlassPopoverArrowEdge`), compact-width adaptation (`compactAdaptation`), and arrow-tip springs.
- **`GlassModalSheet.show(morphFrom:)`:** Continuous droplet morph from any `GlassMorphTrigger` (including grouped glass inside `LiquidGlassBlendGroup`) into `peek`, `half`, `full`, or `fitted` detents, iPadOS/macOS `GlassSheetSizing` (`.form`, `.page`, `.fitted`, `.fixed`), `PopScope` support, and optional `GlassSurfaceStyle.solid`.
- **`GlassDialog.show` & `showGlassConfirmationDialog`:** Calibrated `320 pt` alerts and `240 pt` trigger-anchored confirmation popovers.

```dart
// Non-blocking TipKit popover tip
GlassTip(
  isVisible: showTip,
  arrowEdge: GlassPopoverArrowEdge.top,
  icon: const Icon(CupertinoIcons.heart_fill),
  title: 'Save this stay',
  message: 'Keep it in Saved and we will watch the price for you.',
  onDismiss: dismissTip,
  child: GlassIconButton(
    useOwnLayer: true,
    icon: const Icon(CupertinoIcons.heart),
    onPressed: toggleFavorite,
  ),
)

// Droplet-morphed fitted modal sheet
GlassMorphTrigger(
  builder: (context, anchor) => GlassIconButton(
    useOwnLayer: true,
    icon: const Icon(CupertinoIcons.slider_horizontal_3),
    onPressed: () => GlassModalSheet.show<void>(
      context: context,
      morphFrom: anchor,
      detents: const {GlassSheetDetent.fitted},
      builder: (_) => const FilterSheetBody(),
    ),
  ),
)
```

<details>
<summary><strong>Full 65+ Exported Widget &amp; Primitive Index</strong></summary>

<br>

| Category | Exported Symbols (`package:liquid_glass_widgets/liquid_glass_widgets.dart`) |
|---|---|
| **Containers & Lists** | `GlassContainer` · `GlassContainer.card` · `GlassGroupedSection` · `SliverGlassGroupedSection` · `GlassListTile` · `GlassDivider` · `GlassDisclosureGroup` · `GlassReorderableList` · `GlassStepper` · `GlassSwipeActions` · `GlassSwipeActionScope` |
| **Interactive Controls** | `GlassButton` · `GlassIconButton` · `GlassToggle.button` · `GlassSwitch` · `GlassSlider` · `GlassSegmentedControl` (`.scrollable`) · `GlassPullDownButton` · `GlassButtonGroup` · `GlassBadge` · `GlassPageControl` · `GlassEditButton` · `GlassEditScope` |
| **Inputs & Pickers** | `GlassTextField` · `GlassTextArea` · `GlassPasswordField` · `GlassSearchBar` · `GlassPicker` · `GlassPalettePicker` · `GlassColorWell` · `GlassFormField` · `GlassDatePicker` (`.compact` / `.graphical` / `.wheel`) · `GlassMultiDatePicker` |
| **Surfaces & Navigation** | `GlassScaffold` · `GlassPage` · `GlassPageRoute` · `GlassPageTransitionsBuilder` · `GlassAppBar` (`.pinned`) · `GlassBarItem` · `GlassLargeTitle` · `GlassTabBar` (`.bottom` / `.inline` / `.searchable` / `.minimizable`) · `GlassTabBarExtraButton` · `GlassTabBarTrailingButton` · `GlassToolbar` · `GlassNavigationShell` · `GlassNavigationHistoryObserver` · `GlassNavigationStack` · `GlassNavigationLink` · `GlassPinnedBarChrome` · `GlassVerticalBar` · `GlassScrollEdgeEffect` |
| **Overlays & Modals** | `GlassModalSheet` (`GlassSheetSizing`) · `GlassModalSheetScaffold` · `GlassMorphTrigger` · `GlassDialog` · `showGlassConfirmationDialog` · `GlassMenu` (`GlassMenuItem`, `GlassMenuDivider`, `GlassMenuLabel`) · `GlassPopover` (`GlassPopoverArrowEdge`, `GlassPresentationAdaptation`) · `GlassTip` (`.inline`) · `GlassContextMenu` · `GlassEditMenu` (`GlassEditMenuItem`) · `GlassTextMagnifier` · `GlassFullScreenCover` |
| **Feedback & Effects** | `GlassProgressIndicator` · `GlassMaterialize` · `GlassMaterializeTransition` · `ProgressiveBlur` · `GlassGlow` |
| **Theming & GPU Primitives** | `GlassTheme` · `GlassBackdropGroup` (`.hoisted`) · `AdaptiveGlass` (`.grouped` / `.cutout` / `.vibrancy`) · `AdaptiveLiquidGlassLayer` · `LiquidGlassLayer` · `LiquidGlassBlendGroup` · `LiquidGlassScope` · `GlassBackgroundSource` · `GlassContentAwareScope` · `GlassIsolationScope` · `GlassAccessibilityScope` · `GlassWindowActivityScope` · `GlassAdaptiveScope` · `GlassMotionScope` · `GlassInteractionSilence` · `IndicatorLensOptics` · `IndicatorJellyPhysics` |

</details>

---

## 1:1 Native Apple Reference Apps

Every major Apple iOS 26/27 interaction pattern is recreated as a runnable reference app inside [`example/`](example/) — using only `liquid_glass_widgets` and standard Flutter widgets:

<div align="center">

<img src="docs/assets/readme/section_apple_apps.webp" width="880" alt="Four 1:1 native Apple iOS 27.0 reference apps built in Flutter with Liquid Glass Widgets: Apple Mail Inbox with pinned back, Select, overflow, and floating bottom search and compose chrome, Apple Music with searchable tab bar and floating Now Playing pill, Apple Podcasts with high-contrast cards and Light GlassTabBar refraction, and Apple Lock Screen crystal glass keypad">

<sub>Apple Mail · Apple Music · Apple Podcasts · Apple Lock Screen — all runnable directly from <a href="example/"><code>example/</code></a> (plus Apple Messages &amp; Apple News).</sub>

</div>

---

## Measured Against Native iOS 27.0

Every interactive lens and glass surface is tuned side-by-side against native iOS 27.0 UIKit/SwiftUI across **`GlassQuality.premium`** (Impeller default for floating chrome, overlays & lifted lenses) and **`GlassQuality.standard`** (lightweight shader for Web, Desktop, Skia & dense body surfaces):

<div align="center">

**Light Mode — Native iOS 27.0 vs. Flutter Premium vs. Flutter Standard**

<img src="docs/assets/ios27_parity_light.webp" width="860" alt="iOS 27 Light Mode side-by-side comparison — Native iOS 27.0 SwiftUI/UIKit vs Flutter Premium vs Flutter Standard">

<br><br>

**Dark Mode — Native iOS 27.0 vs. Flutter Premium vs. Flutter Standard**

<img src="docs/assets/ios27_parity_dark.webp" width="860" alt="iOS 27 Dark Mode side-by-side comparison — Native iOS 27.0 SwiftUI/UIKit vs Flutter Premium vs Flutter Standard">

</div>

> **Apple HIG Design Rule:** Reserve refractive glass for floating navigation chrome, controls, and overlays; pass `surfaceStyle: GlassSurfaceStyle.solid` to scrolling cards and grouped sections (`GlassGroupedSection`, `SliverGlassGroupedSection`, `GlassContainer.card`) so rows render at zero shader cost while switches, sliders, and segmented controls retain their lifted glass lenses on touch.

---

## Performance (120 Hz ProMotion)

Measured on physical **iPhone 16 Pro** (`iOS 27`, 120 Hz ProMotion, Flutter profile mode) — full Light + Dark tables and reproducible `flutter drive` commands live in **[`docs/PERFORMANCE.md`](docs/PERFORMANCE.md)**:

| Scenario (`GlassStyle.ios27`) | Light Raster avg | Dark Raster avg | Missed Frames | Notes |
|---|---:|---:|---:|---|
| `GlassScaffold` chrome over scrolling feed | **2.03 ms** | **1.95 ms** | **0** *(120 Hz)* | 2-read hoisted backdrop group |
| Hoisted scrolling glass card list | **2.69 ms** | **2.54 ms** | **0** *(120 Hz)* | `-83.8%` raster vs unhoisted |
| Resting `GlassSwitch` / `GlassSlider` / `GlassSegmentedControl` | **0 shaders** | **0 shaders** | **0** | Lens layer mounts only while touched |
| Compiled Metal geometry shader (`v1.30+`) | **67 KB** | **67 KB** | — | `33.5×` smaller; half-res & off-strip-skipping `ProgressiveBlur` (`v1.32+`) + auto-scaled morph mattes |

- **Automatic 90 / 120 / 144 Hz scaling:** Animating morph mattes scale inversely above `60 Hz` before settling to crisp native DPR at rest, and `GlassAdaptiveScope` (`adaptiveQuality: true`, optional `adaptToDisplayRefreshRate: true`) normalizes frame windows automatically.

---

## Platforms and Accessibility

| Platform | Renderer | Glass Tiers & Highlights |
|---|---|---|
| **iOS** | Impeller (Metal) | Full `premium` + `standard` + `minimal` + `solid`; calibrated on iOS 27.0 & 26, iPadOS `GlassSheetSizing`, and native `UIAccessibility.isReduceTransparencyEnabled` |
| **Android** | Impeller (Vulkan / GLES) | Full `premium` + `standard` + `minimal` + `solid`; deferred GLES warm-up under `GlassWarmUpMode.auto` |
| **macOS** | Impeller (Metal) | Full `premium` + `standard` + `minimal` + `solid`; calibrated inactive-window `GlassWindowActivityScope`, `GlassSheetSizing`, VoiceOver & keyboard navigation |
| **Web** | CanvasKit / Wasm | Single-exit Wasm `standard` shader + `ClipOval` clipping + `minimal` + `solid` |
| **Windows & Linux** | Impeller / Skia | HLSL/ANGLE & SkSL validated `standard` shader + `minimal` + `solid` |
| **Compositing & PlatformViews** | All platforms | Works inside `Opacity` / `SliverOpacity` / `ShaderMask`; `platformViewBackdrop: true` & `PlatformViewGlassMode.passthrough` for Maps, WebViews & Video |

- **Accessibility & RTL:** Honours system Reduce Motion, Increase Contrast / Reduce Transparency, and iOS On/Off switch labels automatically, with ≥ 44 pt touch/semantic targets, VoiceOver/TalkBack roles & heading levels, full `Tab` / Arrow / `Escape` keyboard navigation, and mirrored RTL layouts. See [`docs/PLATFORM_SUPPORT.md`](docs/PLATFORM_SUPPORT.md).

---

## AI Coding Agent Skill

Building with **Antigravity**, **Cursor**, **Claude Code**, or **GitHub Copilot**? Install the official skill so your assistant generates idiomatic, zero-hallucination `liquid_glass_widgets` code:

- **Dart Skills CLI (recommended):**
  ```bash
  dart run skills@ get
  ```
- **Antigravity / Gemini CLI:**
  ```bash
  mkdir -p .agents/skills/liquid-glass-widgets-usage
  curl -sSL https://raw.githubusercontent.com/sdegenaar/liquid_glass_widgets/main/skills/liquid-glass-widgets-usage/SKILL.md \
    -o .agents/skills/liquid-glass-widgets-usage/SKILL.md
  ```
- **Claude Code:** Save [`skills/liquid-glass-widgets-usage/SKILL.md`](skills/liquid-glass-widgets-usage/SKILL.md) to `.claude/skills/liquid-glass-widgets-usage/SKILL.md`.
- **Cursor:** Copy [`skills/liquid-glass-widgets-usage/SKILL.md`](skills/liquid-glass-widgets-usage/SKILL.md) to `.cursor/rules/liquid-glass.mdc`.
- **Other IDEs:** See [`skills/README.md`](skills/README.md).

---

## Showcase Apps and Docs

Run the unified **Demos & Widget Catalog** (`cd example && flutter run`) or launch any flagship showcase or Apple reference app directly:

| App | Run Command |
|---|---|
| **Unified Catalog (All Showcases + Widgets)** | `cd example && flutter run` |
| **Takt (Braun Timer, Routines & Animated Tab Icons)** | `cd example && flutter run -t lib/takt/takt_demo.dart` |
| **Wanderlust (Flagship Luxury Travel App)** | `cd example && flutter run -t lib/wanderlust/wanderlust_demo.dart` |
| **Alabaster Dunes (WWDC Keynote Optics & Metaballs)** | `cd example && flutter run -t lib/demos/alabaster_dunes_demo.dart` |
| **Liquid Timetable (`AdaptiveGlass.cutout` Scroll Merge)** | `cd example && flutter run -t lib/demos/timetable_liquid_merge_demo.dart` |
| **Apple Mail (Pinned Chrome & Gel Morphs)** | `cd example && flutter run -t lib/apple_mail/apple_mail_demo.dart` |
| **Apple Music (Searchable & Minimizable Bar)** | `cd example && flutter run -t lib/apple_music/apple_music_demo.dart` |
| **Apple Podcasts (Mini-Player & Scroll Collapse)** | `cd example && flutter run -t lib/apple_podcasts/apple_podcasts_demo.dart` |
| **Apple Messages (Teardrop Menus & Edit Bars)** | `cd example && flutter run -t lib/apple_messages/apple_messages_demo.dart` |
| **Apple News** | `cd example && flutter run -t lib/apple_news/apple_news_demo.dart` |
| **Apple Lock Screen (Crystal Keypad)** | `cd example && flutter run -t lib/apple_lockscreen/keypad_lock_screen_demo.dart` |

<details>
<summary><strong>Documentation Guides &amp; Focused Component Demos</strong></summary>

<br>

| Guide | What It Covers |
|---|---|
| **[Performance & Benchmarks](docs/PERFORMANCE.md)** | iPhone 16 Pro Light/Dark benchmarks, 120 Hz tuning & GPU architecture |
| **[Architecture & Engineering Design](docs/ARCHITECTURE.md)** | 5-layer architecture, GPU shaders, and provenance standards |
| **[iOS 26 & 27 Optics Spec](docs/IOS26_27_OPTICS_SPEC.md)** | CoreAnimation `glassFace` optical laws, GPU invariants & calibration specs |
| **[Platform Support Matrix](docs/PLATFORM_SUPPORT.md)** | Renderer tiers, PlatformViews, and cross-platform shader compatibility |
| **[Liquid Morph Engine](docs/LIQUID_MORPH_ENGINE.md)** | Spring physics & custom teardrop/droplet morph integration |
| **[Modal Sheets Guide](docs/GLASS_MODAL_SHEETS_GUIDE.md)** | Full `GlassModalSheet` API, fitted detents, solid style & scroll sync |
| **[Navigation & Pinned Chrome](docs/GLASS_NAVIGATION_TRANSITION.md)** | `GlassNavigationShell`, `GlassAppBar.pinned`, bezel clips & iPhone Duo bars |
| **[Adaptive Quality Calibration](docs/ADAPTIVE_QUALITY.md)** | `GlassAdaptiveScope` 90/120/144 Hz scaling, persistence & diagnostics |
| **[Progressive Blur](docs/PROGRESSIVE_BLUR.md)** & **[Popover Blur Ramp](docs/POPOVER_BLUR_RAMP.md)** | Variable blur overlays and popover ramp optics |
| **[Roadmap](docs/ROADMAP.md)** & **[Migration Guides](docs/MIGRATION_1.x_TO_2.0.md)** | Planned milestones, `2.0.0` roadmap, [1.x → 2.0](docs/MIGRATION_1.x_TO_2.0.md) & [0.x → 1.0](docs/MIGRATION_0.x_TO_1.0.md) upgrade guides |

20+ focused single-widget demos also live in [`example/lib/demos/`](example/lib/demos/) (`alabaster_dunes_demo.dart`, `timetable_liquid_merge_demo.dart`, `indicator_parity_demo.dart`, `glass_modal_sheet_demo.dart`, `glass_menu_demo.dart`, `minimizable_bar_demo.dart`, `searchable_bar_demo.dart`, `tab_bar_menu_demo.dart`, `nav_bar_patterns_demo.dart`, `lists_pickers_and_nav_demo.dart`, and more).

</details>

---

## Credits and License

**Zero third-party `pubspec.yaml` dependencies.** Built exclusively on the Flutter SDK (`flutter: sdk: flutter`).

Special thanks to **Tim Lehmann** ([whynotmake.it](https://github.com/whynotmake-it)) and the [whynotmake-it](https://github.com/whynotmake-it/flutter_liquid_glass) team:
- [`liquid_glass_renderer`](https://github.com/whynotmake-it/flutter_liquid_glass/tree/main/packages/liquid_glass_renderer) (MIT License): Pioneered the foundational fragment shader pipeline, blend group tracking, and texture capture architecture maintained in-tree in [`lib/src/engine/`](lib/src/engine/).
- [`motor`](https://github.com/whynotmake-it/rivership/tree/main/packages/motor) (MIT License): Designed the `CupertinoMotion` spring physics model adapted in [`lib/utils/glass_spring.dart`](lib/utils/glass_spring.dart).

See [`THIRD_PARTY_NOTICES`](THIRD_PARTY_NOTICES) and [`lib/src/engine/ATTRIBUTION.md`](lib/src/engine/ATTRIBUTION.md) for complete notices. Contributions are welcome — see [`AGENTS.md`](AGENTS.md). Licensed under **MIT** ([`LICENSE`](LICENSE)), except [`shaders/progressive_blur.frag`](shaders/progressive_blur.frag), which is under the Flutter Authors' BSD-style license (section 3 of [`THIRD_PARTY_NOTICES`](THIRD_PARTY_NOTICES)).
