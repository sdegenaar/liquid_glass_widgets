# Roadmap: 1.x → 2.0

> Last updated: 2027-01-02 (v1.37.0)

This document tracks planned and future work for `liquid_glass_widgets` post-1.0.
The guiding principle remains: **fewer, better widgets that map 1:1 to real iOS components**.

For historical version notes, see [`CHANGELOG.md`](../CHANGELOG.md). For CoreAnimation optical equations and detailed implementation briefs for the items below, see [`IOS26_27_OPTICS_SPEC.md`](IOS26_27_OPTICS_SPEC.md).

---

## Current Status (1.37.0)

| Criterion | Status | Notes |
|---|---|---|
| No known P0/P1 bugs | ✅ Clear | No open crash reports |
| Dartdoc complete on all public API | ✅ Done | `public_member_api_docs` + zero-warning `dart doc --dry-run` enforced in CI |
| Test coverage ≥ 90% | ✅ Done | ~92% line coverage (5,700+ unit/widget + Impeller pixel suites + goldens, all under global `LeakTesting`) |
| No `Icons.*` (Material) in `lib/` | ✅ Done | Zero hits — fully `CupertinoIcons` |
| No hardcoded `Colors.*` in `lib/` | ✅ Done | All replaced with `CupertinoColors` or explicit hex `Color` literals |
| `material.dart` imports in `lib/` | ✅ Done | Zero files (`cupertino_ui` migration staged on `feat/flutter-3.50-migration` for 2.0) |
| Light mode + dark mode | ✅ Done | `GlassTheme.brightnessOf` is the single brightness authority |
| RTL layout verified | ✅ Done | `EdgeInsetsDirectional` / `AlignmentDirectional` audit complete; RTL tab bar & menu gestures verified |
| Keyboard / Tab focus / Enter-Space | ✅ Done | Single-node semantics; `GlassFocusRegion`, focus ring, semantics across all widget families, macOS/iOS VoiceOver roles, 44 pt tap targets, heading levels, and `GlassSlider` arrow-key stepping (`#563`–`#571`, `#574`) |
| `docs/PLATFORM_SUPPORT.md` | ✅ Done | Refreshed for `v1.21+`, `GlassStyle.ios27`/`ios26`, `GlassSurfaceStyle.solid`, `PlatformViewGlassMode.passthrough`, HLSL/Wasm shaders, and Flutter 3.50 desktop Impeller defaults |
| Navigation transition morph | ✅ Done (1.1.0) | `GlassNavigationShell` + `GlassAppBar.pinned` (#221) |
| Scroll-to-minimize | ✅ Done (1.1.0) | `GlassTabBarMinimizeController`, all four behaviour cases (#228) |
| Native gel morph | ✅ Done (1.2.0) | Capsule reshapes natively on push/pop; swell, bounce, glyph blur (#243) |
| Platform view glass passthrough | ✅ Done (1.2.0) | `PlatformViewGlassMode.passthrough` (#247) |
| `GlassBodyMode` adaptive vs clear | ✅ Done (1.4.0) | `Glass.regular` / `Glass.clear` parity (#269) |
| Rec.709 luminance weights | ✅ Done (1.4.2) | All shader + Dart paths corrected from BT.601 |
| Shader-level touch specular | ✅ Done (1.5.0) | `uTouchPosition`/`uTouchIntensity` uniforms + `_TouchSpecularBridge` |
| Vibrancy fill for nested glass | ✅ Done (1.5.0) | `AdaptiveGlass.vibrancy()` / `_VibrancyFill`; zero BackdropFilter |
| Continuous swipe & glide-to-select | ✅ Done (1.7.0/1.10.0) | `GlassMenu` and `GlassPullDownButton` slide selection & external glide |
| iOS 27 material shaders | ✅ Done (1.8.0) | `LiquidGlassSettings.ios27Light`/`ios27Dark` (frost, rimShade, rimLight, paraxial lens) |
| Impeller shared backdrops | ✅ Done (1.9.0) | `GlassBackdropGroup` (shared backdrop reads, cutting GPU time 23.6 → 9.3ms) |
| iPhone Duo vertical bar strip | ✅ Done (1.9.0/1.11.0) | `GlassVerticalBar`, display occlusion cutouts, lens tracking, and popovers |
| Layered submenus | ✅ Done (1.11.0) | `GlassMenuItem.submenu` with native card recession and liquid droplet morph |
| `GlassStepper` & popover blur ramp | ✅ Done (1.13.0) | Native two-button stepper capsule and `GlassPopover.blurRamp` |
| Liquid droplet morph & `GlassMaterialize` | ✅ Done (1.14.0) | `morphFrom` / `morphFromRect` on sheets, dialogs, action sheets & popovers; blur-to-sharp materialize |
| Contacts app HIG benchmark | ✅ Done (1.15.0) | `GlassSwipeActions`, `GlassDisclosureGroup`, `GlassEditScope` / `GlassReorderableList`, `GlassContextMenu`, `GlassFullScreenCover`, `GlassDatePicker`, `GlassNavigationStack` |
| `GlassSurfaceStyle.solid` cards, sheets & controls | ✅ Done (1.15.0–1.22.0) | Shader-free inset-grouped cards (`GlassContainer.card`, `GlassGroupedSection`, `GlassDisclosureGroup.standalone`), always-opaque `GlassModalSheet(surfaceStyle: .solid)` (#544), and automatic `InheritedGlassSurfaceStyle` wells/surfaces across all inputs, `GlassPicker`, `GlassToggle.button` (#545), `GlassBadge` (#554), `GlassChip`, `GlassButton`, and `GlassIconButton` (only container default flip awaits 2.0) |
| `GlassStyle` presets & iOS 26/27 alignment | ✅ Done (1.17.0) | `GlassStyle.ios27` (default), `GlassStyle.ios26`, and `GlassStyle.classic` across platters, tab bars, interactive lenses, menus, sheets, and 320 pt alerts |
| CoreAnimation `glassFace`, directional `blurFill` & clear presets | ✅ Done (1.23.0) | `uFace`/`uFaceExtra` luma-range face optics (`glass_face_optics.dart`), size-adaptive frost/bevel/shadow scaling, directional `Lighten`/`Darken` `blurFill`, luma-bracketed tints, and `LiquidGlassSettings.ios26Clear`/`ios27Clear`/`clear(context)` ([spec](IOS26_27_OPTICS_SPEC.md)) |
| Two-read hoisted backdrops & `O(N)` SDF metaballs | ✅ Done (1.23.0) | `GlassBackdropGroup.hoisted` (`N + 1` → `2` full-screen copies in `GlassScaffold`), cached order-independent `O(N)` normal-weighted metaball SDFs + `5/3 × r` platter gradients, and frame-driven `GlassContentAwareScope(sampleOnFrame: true)` ([spec](IOS26_27_OPTICS_SPEC.md)) |
| Native iOS 26/27 control metrics, rim outline & prominent tinting | ✅ Done (1.23.0) | `GlassSwitch` `63×28`, `GlassTabBar` `62 pt` / `21 pt` + `primaryColor` active tint, `GlassMenu` `250 pt`, `GlassModalSheet` `halfSize: 0.525` + adaptive scrim, iOS 27.2 light-mode rim outline contrast (`#562`), first-frame `LightweightLiquidGlass` shader uptake (`#572`), press-lift dispose guard (`#573`), untinted prominent `GlassButton`/`GlassIconButton` accent default, disabled `GlassSlider` dimming & `GlassSegmentedControl.enabled` |
| SegmentedControl lifted lens, hoisting perf & overlay polish | ✅ Done (1.24.0) | Two-layer `IndicatorLensOptics.segmentedControl` + `GlassSwitch` pinch parity (`#579`), full-shape frost fast path (`frostOpacity >= 1.0`), iOS 27 `GlassAppBar` / `GlassNavigationShell` / standalone bar hoisting, zero-alloc render uniforms, nested-subpass `BackdropKey` fix (`#583`), nested-`Navigator` menu hoisting isolation (`#576`), `GlassModalSheet` corner clip (`#543`), `GlassGroupedSection.color` (`#561`), and `GlassQuality.minimal` overlay legibility + `minimalOpacity` (`#557`, `#582`) |
| 120 Hz hoisted scroll, zero-VRAM Light shadows, Voronoi frost, Flutter 3.50+ hw bilinear & root-overlay menus | ✅ Done (1.25.0) | Conditional Flutter `>=3.50.0` `FilterQuality.low` hardware bilinear sampling, single-pass iOS 26 & large iOS 27 card frost, 4-row 16/20-tap Voronoi ghost kernels, zero-VRAM analytical `RRectBlur` Light-mode drop shadows (`-49%` to `-51%` scrolling VRAM), zero-repaint moving hoisted lists + `cacheExtent` pruning + repaint-storm fix + `96 pt` off-screen culling + [`docs/PERFORMANCE.md`](PERFORMANCE.md) (`#586`), and `useRootOverlay` on `GlassMenu` / `GlassPullDownButton` / `GlassBarItem.menu` / `GlassButtonGroupItem.menu` (`#580`) |
| Vulkan Adreno 830 SDF, `UiKitView` live blur, Light highlight preservation, `ImageFilterLayer` subpass alignment & scrollable segment semantics | ✅ Done (1.25.1) | Shared Vulkan `sceneSDF` loop (`#590`), plain `ImageFilter.blur` + frost sigma promotion for `platformViewBackdrop: true` (`#589`, `#592`), Light-mode `faceWhite == faceMaxLuma` highlight preservation (`#588`, `#592`), pre-filter subpass alignment for `LiquidGlassRenderObject`, `GlassEffect` capture path, touch specular glow, and `ProgressiveBlur` under `RenderTransform(filterQuality != null)` / `showCupertinoSheet` (`#591`, `#595`), and `GlassSegmentedControl.scrollable` screen-reader semantics & native-lens `alwaysIncludeSemantics` (`#597`, `#598`) |
| `Escape`-key overlay dismissal, nested-pass `ProgressiveBlur` & 2 px tap-stride shader | ✅ Done (1.25.2) | `OverlayEscapeScope` for `GlassPopover`, `GlassMenu`, `GlassPullDownButton`, and bar menus (`#602`), `findEnclosingBackdropPassRect()` pass-origin alignment for `ProgressiveBlur` inside `GlassModalSheet` / `BackdropFilter` / `ShaderMask` / translucent `Opacity` / saveLayer clips (`#594`, `#603`), and 2 px max tap-stride `ProgressiveBlur` shader aligned with Flutter Authors' BSD-3-Clause license (`#601`, `#604`) |
| `Opacity` / `SliverOpacity` glass alignment, sharp-edge blur stride & Impeller CI gate | ✅ Done (1.25.3) | Direct-canvas `paintLiquidGlassInOpacityPass` for `RenderOpacity` / `RenderSliverOpacity` / `RenderAnimatedOpacityMixin` (`#607`, `#613`), `ProgressiveBlur` sharp-edge tap-stride fix (`#608`), and enforced `impellerc` shader validation + 29 `test/renderer/` suites in CI (`#614`) |
| Menu open edge warp, lazy sliver grouped sections, iOS 27 drag jelly & Android GLES preload deferral | ✅ Done (1.26.0) | `GlassMenu` `LensingSDFLayer`-calibrated opening edge refraction & reveal timing (`#593`, `#612`), `SliverGlassGroupedSection.builder` / `.fixedExtent` (`#599`, `#610`), `GlassModalSheet.show(morphFollowsFingerSideways:)` (`#611`), re-calibrated iOS 27 `IndicatorJellyPhysics.native` drag flattening + point-velocity scaling + non-stacking opt-in `dragVelocityThinning` (`#585`, `#609`), and deferred Android shader preload under `GlassWarmUpMode.auto` + `MultiShaderBuilder` in-flight dedup + bounded GLES `sdf.glsl` loop (`#616`, `#617`) |
| Rounded-clip `ProgressiveBlur`, multiline `GlassMenu` sizing & unified iOS 27 menu open morph | ✅ Done (1.26.1) | Separable Lamé corner & enclosing clip clamping in `ProgressiveBlur` + `BackdropPassProvider` pass tracking on `GlassQuality.standard` (`#619`, `#620`), cached `TextPainter` pre-measurement for short `maxLines > 1` `GlassMenuItem` rows (`#513`, `#621`), and unified iOS 27 `computeOpeningPlatterGeometry` scale/bounds-height/drift spring + `hasPrevPlatter` overshoot-tail C⁰ continuity (`#622`) |
| `GlassTextMagnifier`, `GlassEditMenu`, back-button history menu, `PopScope` sheet guard & `#629` glow perf | ✅ Done (1.27.0) | iOS 27 `GlassTextMagnifier` (`115 × 85 pt`, `1.25×`, edge-only native lens warp, `#627`), `GlassEditMenu` (`44 pt` pill + `250 pt` vertical overflow morph + horizontal scrub/pagination, `#624`, `#628`), back-button long-press history menu + `GlassNavigationHistoryObserver` (`#626`), `GlassModalSheet` `PopScope` / `canDismiss` + localizable semantics (`#625`), `GlassNavPinnedHost` debug overlap warning (`#244`), and `GlassIconButton.glowRadius` + bounded clipped `GlassGlowLayer` blur (`#629`) |
| `GlassButtonStyle.clear`, `GlassButtonSize`, iOS 27 dark quadratic `glassFace`, pressed-state paint hygiene, scrollable pill sizing & scope swap fix | ✅ Done (1.28.0) | `GlassButtonStyle.clear` & native `GlassButtonSize` (`mini` / `small` / `medium` / `large`, `#635`), per-pixel extended-range quadratic dark `glassFace` curve replacing the flat SDR post-lift cap across `44..200+ pt` (`#640`), analytical press-glow blur + systemic pressed-state GPU/paint hygiene & regression suite (`#631`), `GlassSegmentedControl.scrollable` dual-style sizing with stateless sizers (`#633`, `#634`), same-frame `GlassContentAwareContent` swap & `GlobalKey` reparenting fix (`#638`), and conditional Windows `unzip` CI guard (`#641`) |
| Arrowed `GlassPopover`, pinned bar horizontal overflow (`visibilityPriority`) & Web CanvasKit `LiquidOval` clipping | ✅ Done (1.29.0) | iOS 27 calibrated arrowed `GlassPopover` (`showArrow` / `arrowEdge`, `LiquidArrowedRoundedSuperellipse`, integral `13 pt` SDF-filleted glass pointer, preference-ordered auto-flip, unit-alpha shadow caching, live `didChangeMetrics` re-anchor, and SwiftUI full-frost spring parity, `#645`), `GlassBarItem.visibilityPriority` & priority-ordered horizontal overflow `GlassMenu` collapsing in `GlassNavPinnedHost` with bounded `TextPainter` caching (`#244`, `#643`), and Web CanvasKit `ClipOval` + `OvalBorder` shadow routing + `LightweightLiquidGlass` compositing clip preservation (`#644`) |
| `GlassTip`, `GlassPalettePicker`, `GlassColorWell`, lazy shader init, `#650` shader/120 Hz perf & `#654` transparent solid swipe slots | ✅ Done (1.30.0) | TipKit-calibrated `GlassTip` & `GlassTip.inline` (`#516`, `#648`), `GlassPalettePicker<T>` & `GlassColorWell` (`#651`), zero-boilerplate lazy shader compilation across all 6 shaders (`#649`), `33.5×` smaller Metal geometry shader (`67 KB`) + on-demand `LightweightLiquidGlass` compositing + 90/120/144 Hz matte/adaptive scaling (`#650`, `#652`, `#653`), and transparent `GlassSwipeActions` solid slots with opt-in `slotBackgroundColor`, `#3A3A3C` elevated dark highlight & `InheritedGlassSurfaceStyle.solidColor` (`#654`, `#655`) |
| iOS 27 large-title handover & toolbar morph parity, `GlassTab.semanticsIdentifier`, hoist-move fix, macOS/1x/2x hairlines, date picker i18n/RTL & solid-sheet / press-scale perf | ✅ Done (1.31.0) | Live iOS 27.0-calibrated large-title collapse handover (`#660`, `#668`) and navigation toolbar morph (`#661`, `#671`), `GlassTab.semanticsIdentifier` across all tab bar modes (`#669`, `#670`), moving `GlassBackdropHoistSlot` compositing fix (`#672`), even macOS & 1x/2x hairline outlines (`#658`, `#659`, `#664`), `GlassDatePicker` localization / RTL / 44 pt touch targets (`#657`, `#667`), resting solid `GlassModalSheet` fast path (`#662`, `#666`), and blend-group press-scale geometry matte reuse (`#663`, `#665`) |
| `AdaptiveGlass.cutout`, `GlassAppBar.scrollController`, half-res & clipped `ProgressiveBlur`, leak fixes & flagship README overhaul | ✅ Done (1.32.0) | GPU SDF smooth boolean `AdaptiveGlass.cutout` + blended silhouette frost/blur clipping (`#681`, `#683`), `GlassAppBar.scrollController` & overlay scroll isolation (`#676`, `#682`), adaptive minimal-quality blur degradation (`#674`, `#675`), half-resolution & off-strip `ProgressiveBlur` (`#678`–`#680`, `#688`), pinned cluster & sheet slide-curve leak fixes (`#689`, `#690`), `GlassMorphTrigger` grouped-glass hiding (`#686`), first-tap keyboard focus fix (`#684`, `#687`), Android GLES upright lifted tabs (`#677`), `GlassTabBarTrailingButton` semantics (`#685`), and unified Wanderlust / Alabaster Dunes / Retina README refresh (`#691`) |
| iOS 26/27 optics calibration, Dark frost pass removal, refresh-rate recovery & fork compatibility | ✅ Done (1.32.1) | Live UIKit calibration for iOS 26 clarity/dome (`#698`), iOS 27 regular & clear rim refraction (`#694`, `#695`), single-pass iOS 27 Dark frost (`#696`), `GlassAdaptiveScope` refresh-rate state preservation (`#700`, `#701`), and `TargetPlatform`-fork-safe `GlassTextMagnifier` (`#697`, `#699`) |
| Custom `GlassBarItem.menu(child:)`, adaptive scroll-edge blur shedding & full-package zero-leak audit | ✅ Done (1.33.0) | `GlassBarItem.menu(child:)` intrinsic custom triggers (`#709`, `#710`), `GlassAdaptiveScope` `.blur` → `.soft` priority shedding (`#702`, `#703`), 4-batch full-library memory/GPU/lifecycle leak fixes (`#704`–`#707`), global opt-out `LeakTesting`, zero-warning `dart doc` + format CI gates, stress/accessibility matrices, `GlassDatePicker.compact` AX5 Dynamic Type fix & Impeller memory soak test (`#708`) |
| Full control pass-through parity, Takt Braun showcase & Dark/Light macro README visuals | ✅ Done (1.34.0) | All Flutter 3.41+ non-decoration `CupertinoTextField` parameters across `GlassTextField` / `.search` / `GlassTextArea` / `GlassPasswordField` / `GlassSearchBar` / `GlassTabBar.searchable` (`#714`, `#715`), full `CustomScrollView` / `SliverReorderableList` & `CupertinoDatePicker` pass-through + year-bounded `_MonthYearWheel` and pre-1900 paging fix (`#716`), `GlassTabBar.minimizable` pre-layout `ScrollController` swap fix, standalone Takt Braun Timer & Routines showcase app, and refreshed hero & Dark/Light macro tab bar reels (`#713`) |
| Metal buffer budget, Dark curved-rim AA, dialog/menu/list/large-title parity & library hardening | ✅ Done (1.35.0) | All fragment shaders ≤ 12 Metal constant buffers + CI guardrails (`#719`, `#732`), Dark Mode curved-rim anti-aliasing (`#718`, `#732`), `GlassDialogAction.isCancel` & `Escape` dismissal (`#722`), `GlassListTile` disabled/link/checkbox & `GlassDisclosureGroup` hardening (`#720`), `GlassContextMenu(waitForLongPress:)` & ambient typography (`#723`), `GlassLargeTitle` safe-area/remount/detached inline title + Duo strip support (`#721`), and hardening across `GlassSlider` (`#726`), `GlassModalSheet` (`#727`), `GlassTabBar` (`#728`), inputs/buttons (`#729`), accessibility/theme/progress (`#730`), and `GlassSegmentedControl` (`#731`) |
| Arrowed confirmation popovers, unselected segmented control, `GlassBarWrapper`, foldable live sheets & touch/optical polish | ✅ Done (1.36.0) | `showGlassConfirmationDialog(showArrow:, arrowEdge:)` (`#738`), `GlassSegmentedControl.noSelection` (`#739`), `GlassBarWrapper` & transparent wrapper unwrapping (`#744`, `#750`, `#753`), live foldable `GlassModalSheet.show(anchorPoint:, anchorPointBuilder:)` (`#748`, `#752`), scroll-view touch delay & sheet/menu pointer handoff (`#745`, `#747`), standard-quality & platform-view press-light calibration (`#742`, `#746`), `GlassFillTransition.fade` default & editable-only sheet focus expand (`#734`, `#737`), `ProgressiveBlur` rounded transition corner masking (`#741`, `#751`), disabled opacity & declined-drag reconciliation (`#736`, `#740`), and `liquid-glass-widgets-usage` skill rename (`#743`, `#749`) |
| Native iOS `reduceTransparency`, nested-navigator & in-place bar morphs, iPadOS/macOS parity, iOS 27 controls & pre-2.0 bridge | ✅ Done (1.37.0) | Zero-dependency Swift `LiquidGlassWidgetsPlugin` for `UIAccessibility.isReduceTransparencyEnabled` (works automatically even without `GlassAccessibilityScope`), nested-navigator & in-place pinned bar morphs (`animateInPlaceChanges`), live-calibrated `GlassSheetSizing` (`.form`/`.page`/`.fitted`/`.fixed`), `GlassPopover.compactAdaptation`, live macOS 27 `GlassWindowActivityScope`, `GlassBarItemVisibilityPriority.pinned`, `GlassTabRole.prominent`, `GlassAppBar` scroll-to-minimize, pre-2.0 deprecations (`GlassToast`, `GlassStyle.classic`) + `docs/MIGRATION_1.x_TO_2.0.md`, and community iOS 27 refinements (`#755`–`#762`: `60 × 4 pt` grabber, `GlassSwitch` drag hold, light accessibility rim, `GlassMenuItem.isChecked` + `42 pt` rows, `44 pt` pinned slots / `13 pt` gap / `26 pt` icons, `10 pt` `GlassAppBar` overhang, `backButtonColor`, `CupertinoTextThemeData` chrome typography) |
| Bezel page clipping & Flutter 3.50 shaders | ✅ Done (1.17.1–1.17.4) | `GlassPageTransitionClip` superellipse transition clipping (#451) and single-exit `main()` HLSL/ANGLE/`impellerc` validation (#190809) |
| Upstream migration PRs | ✅ Done | PR #1 ([#13162](https://github.com/flutter/packages/pull/13162)) and PR #2 ([#13163](https://github.com/flutter/packages/pull/13163)) staged in `flutter/packages` |
| `reduceTransparency` native detection | ✅ iOS / ⏳ Upstream | Bridged natively on iOS via `LiquidGlassWidgetsPlugin` (`UIAccessibility.isReduceTransparencyEnabled`); falls back to `highContrast` on non-iOS while awaiting [Flutter #190318](https://github.com/flutter/flutter/issues/190318) |

---

## SwiftUI & Apple HIG Parity (Roadmap to 2.0)

Based on a systematic evaluation of modern SwiftUI and Apple HIG components against `liquid_glass_widgets` (Google / Flutter team gap analysis), the following gaps and deprecations guide ongoing development for the 2.0 release line. The standard iOS Contacts app benchmark is used as the baseline for system component completeness.

### High-Priority Gaps (Contacts App Benchmark)

Features appearing in standard iOS system flows (e.g. stock Contacts app) prioritized for implementation:

| SwiftUI Feature | Proposed Liquid Glass API | Status | Description |
|---|---|---|---|
| `.swipeActions()` | `GlassSwipeActions` / `GlassListTile.swipeActions` | ✅ Complete (1.15.0) | Swipe-to-delete, call, message actions on list items and grouped rows. |
| `DisclosureGroup` | `GlassDisclosureGroup` | ✅ Complete (1.15.0) | Collapsible accordion / disclosure section within `GlassGroupedSection` and `.standalone`. |
| `EditButton` + `ForEach` | `GlassEditScope` / `GlassEditButton` / `GlassReorderableList` / `GlassListTile.editing` | ✅ Complete (1.15.0) | Full edit mode with ambient scope, delete confirmation badges, reorder handles, and grouped lists. |
| `.contextMenu()` | `GlassContextMenu` / `GlassContextMenuAction` | ✅ Complete (1.15.0) | Long-press / secondary click with row lift, progressive backdrop blur, elevated platter, glide selection, and preview builder. |
| `.fullScreenCover()` | `showGlassFullScreenCover` / `GlassFullScreenCover` | ✅ Complete (1.15.0) | Full-viewport modal presentation with spring slide-up, interactive swipe-to-dismiss, elastic resistance, and `GlassFullScreenCoverBar`. |
| `DatePicker` / `MultiDatePicker` | `GlassDatePicker` / `GlassMultiDatePicker` | ✅ Complete (1.15.0) | Liquid glass date/time picker with compact pill, inline graphical month calendar, 3D wheel, multi-date selection, and modal sheet. |
| `NavigationStack` + `Link` + `Title` | `GlassNavigationStack` / `GlassNavigationLink` | ✅ Complete (1.15.0) | Declarative typed-route navigation stack with `GlassNavigationPath`, typed destination mapping, chevron link rows, and `.navigationTitle` semantics. |

### Medium-Priority Gaps (1:1 SwiftUI & Apple HIG iOS 26/27)

- [x] **`showGlassConfirmationDialog` (`.confirmationDialog()`)** — modern iOS 26/27 confirmation dialog superseding legacy `showGlassActionSheet`. Anchors and morphs as a calibrated `240 pt` floating Liquid Glass popover platter directly from its source trigger (`morphFrom` / `morphFromRect`, omitting the Cancel button by default since outside tap dismisses), falling back to the centered `320 pt` platter with Cancel (`1.17.0`) when unanchored. `showGlassActionSheet` is now `@Deprecated`.
- [x] **`GlassToggle.button` (`Toggle(.button)`)** — pressed/unpressed Liquid Glass capsule toggle button. Native SwiftUI primitive superseding Material-style `GlassChip` and horizontal filter strips (`GlassChip` now `@Deprecated` for `2.0.0`).
- [ ] **`GlassWheelPicker` (`Picker(.wheel)`)** — iOS-style rotating drum / wheel picker in glass.
- [ ] **`GlassInlinePicker` (`Picker(.inline)`)** — inline embedded picker (e.g. wheel or checkmark rows directly inside a form section).
- [ ] **`GlassNavigationLinkPicker` (`Picker(.navigationLink)`)** — navigation-link-style drill-down picker, common in Settings-style UIs. *(Note: `Picker(.menu)` is already covered by `GlassPullDownButton` + `GlassMenuItem.semanticsSelected`.)*
- [x] **`GlassPalettePicker` (`Picker(.palette)` — [spec](IOS26_27_OPTICS_SPEC.md#glasspalettepicker-and-glasscolorwell-shipped-in-v1300))** — horizontal `54 pt` swatch/icon palette row inside `GlassMenu` / `GlassContextMenu` with `8 pt`-radius iOS 27 selection plates, continuous slide-to-select scrubbing, zero nested `BackdropFilter`s, and automatic `GlassSegmentedControl` fallback outside menus (plus explicit `GlassPaletteStyle.palette` for popovers/sheets); pairs naturally with `GlassColorWell`.
- [x] **`GlassPopover` compact adaptation (`.presentationCompactAdaptation(.popover)`)** — shipped via `GlassPopover.compactAdaptation` (`GlassPresentationAdaptation.automatic`, `.popover`, `.none`, `.sheet`), adapting popovers into `GlassModalSheet` below `600 pt` when `.sheet` is selected while keeping compact phone popovers anchored by default.
- [x] **`GlassModalSheet` presentation sizing (`.presentationSizing()`)** — shipped via `GlassSheetSizing` (`automatic`, `form` `580 × 660 pt`, `page` `928 pt` max width, `fitted` / `fittedWith`, `fixed`), live-calibrated on iPadOS 27 Simulator across vertically centred `32 pt` floating cards and width-capped bottom detent sheets, threading through `GlassSheetPlacement` and `morphFrom` transitions.
- [ ] **`GlassRefreshable` (`.refreshable()`)** — pull-to-refresh control matching `UIRefreshControl` / SwiftUI `.refreshable()`.
- [ ] **`GlassGauge` (`Gauge`)** — radial, linear, and capacity gauges (`.accessoryCircular`, `.linearCapacity`, etc.).
- [ ] **`GlassOutlineGroup` (`OutlineGroup`)** — hierarchical recursive tree wrapper built atop `GlassDisclosureGroup`.
- [ ] **`GlassRenameButton` (`RenameButton`)** — low-priority convenience action for triggering inline title rename focus.
- [ ] **`.matchedGeometryEffect()`** — versatile hero morphing API for arbitrary shared-element glass transformations (investigatory).

*(Excluded as non-iOS: `Picker(.radioGroup)` is macOS-only in SwiftUI and not part of iOS/iPadOS HIG; Material-style `Chip` and standalone `FilterBar` classes have no UIKit/SwiftUI equivalent and are composed in SwiftUI via horizontal `ScrollView` + `Toggle(.button)` / `Button`.)*

---

## Post-1.0 Candidates

Ideas under consideration. None committed.

### New Widgets

- [ ] `GlassSplitView` (`NavigationSplitView`) — proper `UISplitViewController` equivalent with adaptive
  columns, swipe-to-collapse, and navigation state (iPadOS, macOS, and iPhone Duo inner display). Scoped as Low Priority.
  **Large scope — requires dedicated planning before implementation.**
- [x] `GlassColorWell` (`ColorPicker` / `UIColorWell` — [spec](IOS26_27_OPTICS_SPEC.md#glasspalettepicker-and-glasscolorwell-shipped-in-v1300)) — circular iOS 27 chromatic-ring swatch (`28 pt` conic spectrum ring, `2 pt` neutral gap, `18 pt` inner swatch with alpha checkerboard) inside a `44 pt` circular glass platter (or bare ring under `GlassSurfaceStyle.solid`), pairing directly with an arrowed `GlassPopover(showArrow: true)` via `popoverBuilder` or custom `onPressed`.
- [x] `GlassTip` (TipKit `.popoverTip(_:arrowEdge:)` / `TipView`, context: #516 — [spec](IOS26_27_OPTICS_SPEC.md#glasstip-tipkit)) — calibrated against live iOS 27.0 TipKit with `GlassTip` (non-blocking hit-through `.popoverTip` in root overlay over app chrome via `LiquidArrowedRoundedSuperellipse`, `GlassTipBackgroundInteraction`, `GlassTipController`, and `50 pt` capsule `GlassTipAction` buttons) and `GlassTip.inline` (`24 pt` `TipView` card with optional `arrowEdge` and `InheritedGlassSurfaceStyle` support).
- [x] `GlassEditMenu` (`UIEditMenuInteraction` — [spec](IOS26_27_OPTICS_SPEC.md#glasseditmenu)) — `44 pt` horizontal pill text-selection / contextual edit bar calibrated against live iOS 27 (`CupertinoTextField(contextMenuBuilder: GlassEditMenu.builder)` + `SelectionArea` + `GlassEditMenu.adaptiveBuilder` default across `GlassTextField`/`GlassTextArea`/`GlassPasswordField`/`GlassSearchBar`/`GlassTabBar.searchable`) with circular `36 × 36 pt` pagination/overflow chevron, trailing-aligned `250 pt` vertical menu morph, horizontal finger-scrub, and auto-flip above/below selection rect.
- [x] Arrowed `GlassPopover` (`UIPopoverPresentationController` — [spec](IOS26_27_OPTICS_SPEC.md#arrowed-glasspopover)) — opt-in `showArrow` / `arrowEdge` (`GlassPopoverArrowEdge`) mode calibrated against live iOS 27.0 with an integral `13 pt` SDF-filleted glass pointer (`LiquidArrowedRoundedSuperellipse`, `5.5:6` slope, `2.713 pt` tip radius, `2.6 pt` concave root fillet), `32 pt` body radius, `above → below → right → left` auto-placement with `10 pt` safe-area margin, arrow-tip scale/opacity springs keeping the trigger visible, and soft wide popover shadow.
- [x] `GlassAppBar` / `GlassNavigationShell` back-button long-press navigation history menu ([spec](IOS26_27_OPTICS_SPEC.md#back-button-long-press-navigation-history-menu)) — `600 ms` hold on the pinned back button opens a `GlassMenu` listing ancestor `Navigator` route titles with continuous slide-to-pop (`GlassNavigationHistoryObserver`, `backHistoryTitleBuilder`, `enableBackButtonHistoryMenu`).

### Enhancements

- [x] **`GlassModalSheet` morphed close-origin after detent change (follow-up to #507)** — when a `morphFrom` sheet opened at `half` is dragged to `full` or `peek` and dismissed at rest (close button, barrier tap, or `Navigator.pop`), frame 1 of the close droplet morph starts from the sheet's live detent (`controller.currentState`, matching live detent margins, bottom offset, corner radii, and fill) instead of the initial `restingState`.
- [x] **`GlassThemeData.minimal(...)` convenience constructor (follow-up to #517)** — added `const GlassThemeData.minimal({style, interaction, brightness})` pairing `GlassThemeVariant.minimalLight` and `GlassThemeVariant.minimalDark`, matching `.ios27()`, `.ios26()`, and `.classic()` symmetry.
- [ ] **Continued iOS 26 / iOS 27 optical & interaction refinement** — iterative tuning passes building on the `1.17.0`–`1.32.0` CoreAnimation optical alignment across dynamic transitions, edge-case backdrops, and remaining interactive controls.
- [x] **Re-calibrate `GlassMenu` opening morph and vertical drift (`#622`)** — unified `computeOpeningPlatterGeometry` against live 60 fps iOS 27.0 `UIMenu` captures and `MagicMorphView` #1 `CALayer.presentation()` traces across 2-, 5-, and 10-item `round` & `pill` downward and upward menus: shared `ω₀ = 18.0, ζ = 0.74` scale and square-to-target bounds-height spring paired with traced `MM1 ty` (`25.5 / 44.0 / 39.5 pt`) and `hasPrevPlatter` overshoot-tail C⁰ continuity.
- [x] **Extend two-layer `IndicatorLensOptics` (`LensContentWarp`) to `GlassSegmentedControl` (follow-up to #541 — [spec](IOS26_27_OPTICS_SPEC.md#two-layer-indicatorlensoptics-on-glasssegmentedcontrol))** — measured live iOS 27.0 `UISegmentedControl` lifted `_UILiquidLensViewLargeVariantSpec` (`132 × 44 pt`), added `IndicatorLensOptics.segmentedControl` (`aberration: 1.7`, `aberrationBand: 8.8`), and wired dual-layer `LensContentWarp` with unclipped hit-testing/focus/semantics across fixed horizontal, vertical, RTL, and `.scrollable` `GlassSegmentedControl`.
- [x] **Per-pixel quadratic dark `glassFace` curve (`#640`, replacing the averaged-`backdropLuma` hypothesis — [spec](IOS26_27_OPTICS_SPEC.md#per-pixel-quadratic-dark-glass-face-curve-shipped-in-v1280))** — factorial live iOS 27.0 probing (`uniform` vs. 9-stripe vs. 50/50 split backdrops) confirmed bare `UIGlassEffect(style: .regular)` is strictly per-pixel (`0 LSB` ambient delta); implemented the extended-range quadratic luminance roll-off directly in both fragment shaders (`liquid_glass_render.frag` and `lightweight_glass.frag` PATH A) across all heights (`44..200+ pt`) with zero extra uniforms or readbacks.
- [x] **`GlassButtonStyle.clear` & native `GlassButtonSize` presets (`#635` — [spec](IOS26_27_OPTICS_SPEC.md#clear-button-style-and-native-button-size-presets-shipped-in-v1280))** — added first-class `GlassButtonStyle.clear` (`UIButton.Configuration.clearGlass()`, appearance-invariant `LiquidGlassSettings.clear`) and `GlassButtonSize` (`mini`, `small`, `medium`, `large`, `28 / 28 / 34 / 50 pt`) presets with locale-aware vertical padding on compact presets (`size` on `GlassButton` / `GlassButton.custom`, `buttonSize` on `GlassIconButton`).
- [ ] **Vibrant label compositing (`vibrantColorMatrix`) for glass chrome labels ([spec](IOS26_27_OPTICS_SPEC.md#vibrant-label-compositing))** — investigatory optical polish matching UIKit's backdrop-tinted vibrancy on dark button and bar-item glyphs without introducing extra per-label `BackdropFilter` passes (must stay portable across Impeller, Skia, and Web Wasm).
- [ ] **Two-blur frost pass for `GlassStyle.ios26` ([spec](IOS26_27_OPTICS_SPEC.md#two-blur-frost-pass-for-ios-26-style))** — optional GPU fill-rate optimisation specifically for `GlassStyle.ios26`, evaluating a dual-sigma frost pass (heavy blur + edge-weighted shallow blur fading to `0` at `h/2`) with a single `4`-tap bilinear sample in the render shader instead of the interleaved odd-row `ClipPath` + `frostAt()` ghost loop (leaving `GlassStyle.ios27` untouched).
- [x] **Zero-boilerplate lazy shader initialization ([spec](IOS26_27_OPTICS_SPEC.md#zero-boilerplate-lazy-shader-initialization))** — lazily compiles fragment shaders on first mount across all six shaders with calibrated frame-0 glass fallbacks and zero Element subtree remounts so apps work cleanly without mandatory `await LiquidGlassWidgets.initialize()`, while preserving `initialize()` pre-warming, in-flight deduplication, and Android `GlassWarmUpMode.auto` GLES safety.
- [x] **Scroll-driven glass materialisation (#534)** — `GlassAppBar` / `GlassAppBar.pinned` now support `GlassAppBarSurfaceStyle` (`automatic`, `transparent`, `fullBlur`), `automaticSurfaceVisibility`, `surfaceAppearanceExtent`, `backdropBlurSigma`, `backdropTint`, `bottomBorder`, and `notificationPredicate` with automatic `GlassScaffold` coordination and Reduce Transparency fallback.
- [ ] **`GlassAppBar` Phase 3 compact search icon** — when `GlassLargeTitle.searchBar`
  and `GlassAppBar.largeTitleController` are in use and `searchBarCollapseProgress == 1.0`,
  show a compact search affordance that re-expands on tap. Blocked by: `GlassAppBar`
  currently implements `ObstructingPreferredSizeWidget` with a fixed `preferredSize`;
  Phase 3 requires dynamic height, touching the layout contract with `CupertinoPageScaffold`.
  Phases 1 + 2 (shipped 0.19.6) deliver 90% of the value; Phase 3 is a polish milestone.
- [x] **Deprecate `GlassSheet` in favour of `GlassModalSheet`** — `GlassModalSheet` already implements both modal (`GlassSheetMode.dismissible`) and Maps-style persistent (`GlassSheetMode.persistent` + `GlassModalSheetScaffold` hit-through background interaction, matching SwiftUI `.sheet()` + `.presentationBackgroundInteraction(.enabled)`) presentation with detents. `GlassSheet` is now `@Deprecated` (with `GlassInteractionSilence` extracted to its own shared widget) ahead of removal in `2.0.0`.
- [ ] **iPadOS floating tab bar customisation (`TabViewCustomization`)** — tab reordering for regular-width / iPadOS floating tab bars and sidebars (compact iPhone bottom tab bars reserve long-press drag for the lifted magnifying indicator lens).
- [ ] **`GlassNavigationTransition` pinning as default** — the `.pinned` constructor
  is the transition vehicle; `GlassBarItem` has reached parity with the widget API
  (pinned `leading` and per-item backgrounds landed in 1.2, `GlassBarItem.spacer()`
  in 1.10, and `GlassBarItem.text` / `GlassBarItemStyle.prominent` in `1.21.0`),
  unblocking the major-release flip to make the data-driven API the plain
  `GlassAppBar` in 2.0.0.
- [x] **Unify lone & shared bar-item sizing (`#759`)** — collapsed lone and shared horizontal bar-item slots from 46pt to 44pt (with native 13pt inter-icon gap, 26pt icons, and 30pt offset back chevron matching iOS 27 `UINavigationBar`). *(Native iOS 26/27 control defaults — `GlassSwitch` 63×28, `GlassTabBar` 62pt / 21pt + accent selected tint, `GlassModalSheet` `halfSize: 0.525` + adaptive scrim, and `GlassMenu` 250pt — shipped in `1.23.0`.)*

### Platform Edge Cases

- [x] **CanvasKit Web circular clipping** — `LiquidOval` now clips via `ClipOval`
  (and casts light-mode drop shadows via `ShapeDecoration(shape: OvalBorder())`)
  on `kIsWeb`, avoiding oversized `circular(9999)` radii on CanvasKit while
  preserving the `ClipRRect(borderRadius: 9999)` Flutter #177551 iOS
  PlatformView workaround off-web.
- [ ] **`platformViewBackdrop` quality cliff** — when `platformViewBackdrop: true`,
  rendering is capped at `_FrostedFallback` regardless of requested quality tier.
  The `platformViewBackdrop` dartdoc explains this, but the long-term fix is upstream:
  make `RepaintBoundary`/`ImageFilter` capture include hybrid-composed PlatformViews.

### Accessibility

- [x] **`reduceTransparency` native detection (iOS)** — Bridged natively on iOS via
  `LiquidGlassWidgetsPlugin` (`UIAccessibility.isReduceTransparencyEnabled` +
  `UIAccessibility.reduceTransparencyStatusDidChangeNotification`) with zero third-party
  dependencies. Non-iOS platforms and headless tests continue to fall back cleanly to
  `MediaQuery.highContrastOf(context)` while awaiting upstream engine support
  ([Flutter #190318](https://github.com/flutter/flutter/issues/190318)).

### Documentation and pub.dev

- [x] **Refresh `docs/PLATFORM_SUPPORT.md`** — updated from `0.25.x` baseline for `v1.21+`, `GlassStyle.ios27`/`ios26`, `PlatformViewGlassMode.passthrough`, single-exit HLSL/Wasm shaders, and Flutter 3.50 desktop Impeller defaults.
- [x] **Migration guide (`docs/MIGRATION_1.x_TO_2.0.md`)** — step-by-step upgrade guide covering `cupertino_ui` / Flutter 3.50+, `GlassSurfaceStyle.solid` default flips, `GlassAppBar.pinned` as default, and retired `1.x` symbols.
- [ ] **Widget catalogue page** — README or docs/ page with screenshots of every
  widget in both quality modes.
- [x] **Screenshots** — 4 calibrated iOS 27 WebP screenshots (`screenshots/*.webp`) configured in `pubspec.yaml` for the pub.dev listing.
- [ ] **Analysis score** — ensure 160/160 pub points.
- [ ] **Dedicated documentation site** (GitHub Pages or similar).
- [ ] **Live web demo of the example app** — GitHub Pages build, clearly labelled as a standard-quality preview (web has no Impeller, so no premium refraction). Community PRs welcome.
- [ ] **Figma/Sketch component library** matching the widget catalogue.
- [ ] **VS Code / IntelliJ snippet pack** for common widget patterns.

---

## Semver Commitment (from 1.0.0)

- **Patch** (1.0.x / 1.1.x): Bug fixes only.
- **Minor** (1.x.0): New widgets, new parameters, non-breaking additions.
- **Major** (2.0.0): Breaking changes (widget removal, parameter rename, behaviour change, SDK floor bump).

### Pre-2.0 Bridge Checklist (Final `1.x` Minor Before `2.0.0`)

Before cutting `2.0.0`, ship a bridge `1.x` minor so every retiring API has its 1:1 Apple replacement and `@Deprecated` analyzer guidance in place:

- [x] Ship **`GlassBarItem` text / `.prominent`** item styles (unblocks `GlassAppBar.pinned` becoming default `GlassAppBar`).
- [x] Ship **`showGlassConfirmationDialog`** with source-anchor popover support and mark `showGlassActionSheet` `@Deprecated`.
- [x] Ship **`GlassToggle.button`** (native SwiftUI replacement before deprecating `GlassChip`) and mark `GlassChip` and `GlassSheet` `@Deprecated`.
- [x] Add remaining `@Deprecated('... Will be removed in 2.0.0.')` annotations across `GlassToast` and `GlassStyle.classic` (+ `classic*` theme/settings presets) right before `2.0.0`. (`GlassCard`, `GlassNavBarRegistration.presentSheet`, `showGlassActionSheet`, `GlassChip`, `GlassSheet`, `GlassToast`, and `GlassStyle.classic` + `classic*` presets are now all `@Deprecated` in `1.x`; `GlassTabBar(isScrollable: true)` was already removed in `1.0.0`.)

### Deprecations & Consolidations Scheduled for 2.0.0

The following symbols and patterns are scheduled for removal or consolidation in 2.0.0:

- `GlassCard` — **already `@Deprecated` in 1.x** in favour of `GlassContainer.card(...)`; `2.0.0` removes the standalone `GlassCard` class (`GlassContainer` is the single surface primitive).
- `GlassNavBarRegistration.presentSheet` — **already `@Deprecated` in 1.x** (hoisted sheet items present directly out of the hoisted capsule); removed in `2.0.0`.
- `GlassSheet` — **now `@Deprecated` in 1.x**; superseded by `GlassModalSheet` (`GlassSheetMode.dismissible` / `GlassSheetMode.persistent` + `GlassModalSheetScaffold`), matching SwiftUI's single `.sheet()` API.
- `showGlassActionSheet` — **already `@Deprecated` in 1.x**; legacy ActionSheet API superseded by source-anchored `showGlassConfirmationDialog` (`.confirmationDialog()`). Removed in `2.0.0`.
- `GlassChip` — **now `@Deprecated` in 1.x**; Material-ism with no UIKit/SwiftUI counterpart, superseded by `GlassToggle.button` (`Toggle(.button)`) and capsule-style `GlassButton.custom`. *(Note: `GlassChip` remains available and inherits `InheritedGlassSurfaceStyle` throughout `1.x` until removal in `2.0.0`.)*
- `GlassTabBar(isScrollable: true)` — native `UITabBar` / `TabView` is never horizontally scrollable; superseded by composing `GlassToggle.button` / capsule `GlassButton` in a horizontal `ScrollView`.
- `GlassToast` — **now `@Deprecated` in 1.x**; non-standard Android/Material pattern; not part of native Apple HIG (which uses Dynamic Island, banners, or alerts).
- `GlassStyle.classic`, `GlassThemeData.classic()`, `GlassThemeVariant.classicLight` / `classicDark`, `GlassThemeSettings.classicLight` / `classicDark`, and `LiquidGlassSettings.classic*` — **now `@Deprecated` in 1.x**; introduced in 1.17.0 as a 1-line migration bridge for the pre-calibration `1.x` look when `GlassThemeData()` flipped to `GlassStyle.ios27` by default. Removed in 2.0.0 so `GlassStyle` only represents Apple OS eras (`ios26`, `ios27`, etc.).

### SDK, Dependency & Behaviour Changes Scheduled for 2.0.0

- **Flutter `>=3.50.0` & standalone `cupertino_ui` migration** — unpark `feat/flutter-3.50-migration` to migrate all 71 `package:flutter/cupertino.dart` imports (deprecated in Flutter 3.50) to standalone `cupertino_ui` alongside raising the minimum Flutter SDK constraint.
- **`GlassAppBar.pinned` becomes the plain `GlassAppBar`**, demoting the widget-based `leading`/`actions` constructor to a legacy mode.
- **`GlassSurfaceStyle.solid` becomes the default for cards, grouped lists, date pickers, and `GlassModalSheet` content (#514)** — `GlassContainer.card`, `GlassGroupedSection`, `SliverGlassGroupedSection`, `GlassReorderableList.grouped`, `GlassDisclosureGroup.standalone`, `GlassDatePicker`, and `GlassMultiDatePicker` flip their default `surfaceStyle` from `GlassSurfaceStyle.glass` to `GlassSurfaceStyle.solid` (flat opaque `#FFFFFF` / `#1C1C1E` cards with 26pt continuous corners, matching native `.insetGrouped` lists), and `GlassModalSheet` wraps its content in `InheritedGlassSurfaceStyle(surfaceStyle: GlassSurfaceStyle.solid)` so nested chips, buttons, and inputs don't double-refract or allocate per-control Vulkan textures during sheet drags (#514). **Automatic child inheritance is already implemented (`1.16.0+`):** because `GlassButton`, `GlassButton.custom`, `GlassIconButton`, `GlassChip`, `GlassTextField`, `GlassTextField.search`, `GlassSearchBar`, `GlassTextArea`, `GlassPasswordField`, and `GlassPicker` already default to `surfaceStyle: null` and read `InheritedGlassSurfaceStyle`, `1.x` apps can opt in today by wrapping `GlassModalSheet` content in `InheritedGlassSurfaceStyle(surfaceStyle: GlassSurfaceStyle.solid, child: ...)` (documented in `docs/GLASS_MODAL_SHEETS_GUIDE.md` and `skills/liquid-glass-widgets-usage/SKILL.md`), and flipping those enclosing containers in `2.0.0` automatically switches nested controls inside solid cards and sheets to `GlassSurfaceStyle.solid`, while standalone floating controls on a page canvas remain `glass`. `GlassContainer()` itself stays glass-first; pass `surfaceStyle: GlassSurfaceStyle.glass` to keep the glass look.
- **Compact intrinsic width default for 2–3 tab `GlassTabBar.bottom`** — native iOS 27 `UITabBar` renders a centered compact floating capsule (`~196 pt` wide / `~94 pt` per cell for 2 tabs) rather than stretching full width. In `1.x`, `tabWidth: null` is documented as *"fill all available space"* (callers wanting native compact width today can pass e.g. `tabWidth: 94`); changing the default width when `tabs.length <= 3` is deferred to `2.0.0` to avoid breaking existing layouts, `extraButton` / `bottomAccessory` alignment, and golden tests.
- **Unified automatic safe-area handling in `GlassScaffold` & navigation chrome (context: #503)** — publish full live app-bar and bottom-bar occupancy through `GlassScaffold.body`'s `MediaQuery` so `ListView` and `SliverSafeArea` clear bars automatically without manual spacers. Design notes from `#503` to get right in `2.0.0`: (1) measure custom bars in the same layout pass (no `addPostFrameCallback` 1-frame jump); (2) preserve `CupertinoPageScaffold`'s `removeViewInsets(removeBottom: true)` and `viewPadding >= padding` invariant when the soft keyboard opens; (3) account for `GlassToolbar`'s internal bottom `SafeArea` on iOS (`+34pt` on Face ID devices) and preserve `0` outer padding on `GlassTabBar.inline`; (4) keep independent `left`/`right` safe insets in `GlassNavPinnedHost` for asymmetric landscape cutouts and iPhone Duo; and (5) align `GlassModalSheet` top inset stripping (`MediaQuery.removePadding(removeTop: true)`) with its overlay drag indicator.
