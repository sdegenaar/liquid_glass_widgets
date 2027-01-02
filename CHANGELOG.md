# 1.37.0

Adds native iOS Reduce Transparency detection, nested-navigator and in-place morph support in `GlassNavigationShell`, iPadOS/macOS `GlassSheetSizing`, `GlassPopover` compact adaptation, inactive-window glass dimming (`GlassWindowActivityScope`), iOS 27 prominent tabs, navigation-bar scroll minimization, pinned bar item overflow locks, `GlassMenuItem.isChecked`, and `backButtonColor`, refines iOS 27 control metrics and Cupertino typography across menus, sheets, switches, and navigation bars, and adds the pre-2.0 deprecation bridge and migration guide.

## Features

- **Native iOS Reduce Transparency detection (#763):** `GlassAccessibilityScope` (and zero-boilerplate `AdaptiveGlass` / `GlassAppBar` surfaces even without an enclosing scope) now reads `UIAccessibility.isReduceTransparencyEnabled` natively on iOS with live system-toggle updates and startup pre-warming in `LiquidGlassWidgets.initialize()`, so Increase Contrast no longer falsely disables glass on iOS while non-iOS platforms continue falling back cleanly to high-contrast detection.
- **Nested-navigator & root-modal support in `GlassNavigationShell` (#763):** Multi-tab apps with per-tab nested `Navigator`s (such as `CupertinoTabScaffold` or `go_router`'s `StatefulShellRoute`) now pair route transitions strictly within the active navigator and automatically hand pinned chrome back beneath `useRootNavigator: true` dialogs, sheets, and pushed root routes.
- **In-place pinned bar morphs (`GlassNavigationShell.animateInPlaceChanges`, #763):** Mutating a settled route's `GlassAppBar.pinned` actions or leading items via `setState` (such as toggling Edit or Select mode) now morphs smoothly in place while keeping buttons immediately tappable and open bar menus alive, collapsing to an instant swap under Reduce Motion or `animateInPlaceChanges: false`.
- **iPadOS / macOS sheet sizing (`GlassSheetSizing`, #763):** Added `sizing` across `GlassModalSheet`, `GlassModalSheet.show()`, `GlassModalSheetScaffold`, and `GlassModalSheet.restingWidthOf()` (`automatic`, `form`, `page`, `fitted` / `fittedWith`, and `fixed`), calibrated to live iPadOS 27 floating cards (`580 × 660 pt` form, `928 pt`-capped page, and shrink-wrapped fitted cards) with RTL-aware `placement`, bottom-docked multi-stop detent width caps, and matching `morphFrom` transitions.
- **Popover compact adaptation (`GlassPopover.compactAdaptation`, #763):** Added `GlassPresentationAdaptation` (`automatic`, `popover`, `none`, `sheet`) so popovers can opt into adapting to a bottom `GlassModalSheet` on compact viewports (`< 600 pt`) while staying anchored popovers on regular viewports (preserving `1.x` popover defaults under `.automatic`).
- **Inactive-window glass dimming (`GlassWindowActivityScope`, #763):** Added `GlassWindowActivityScope` (mirroring SwiftUI's `@Environment(\.appearsActive)`) to collapse glass specular highlights and drop shadows and soften the face veil when a desktop or multi-window host loses focus (calibrated to macOS 27), with an explicit `appearsActive` override for custom hosts and tests.
- **iOS 27 prominent tabs, nav-bar scroll minimization & pinned overflow lock (#763):** Added `GlassTab(role: GlassTabRole.prominent)` to detach a prominent tab into a standalone trailing circular glass button (`62 × 62 pt`) across `GlassTabBar.bottom` and `GlassTabBar.minimizable`, `minimizationBehavior` / `minimizationRestoration` / `minimized` on `GlassAppBar` and `GlassAppBar.pinned` (synchronized with hoisted `GlassNavigationShell` chrome), and `GlassBarItemVisibilityPriority.pinned` to keep critical bar items out of horizontal `•••` overflow menus.
- **Menu checkmarks & iOS 27 row metrics (`GlassMenuItem.isChecked`, #758):** Added `GlassMenuItem.isChecked` to render a leading checkmark with automatic per-list row indentation and selected semantics across `GlassMenu`, `GlassPullDownButton`, and `GlassContextMenu`, and calibrated menu spacing to native iOS 27 `UIMenu` metrics (`42 pt` rows, `10 pt` vertical padding, contiguous rows).
- **Custom pinned back-button colour (`backButtonColor`, #761):** Added `backButtonColor` (with `CupertinoDynamicColor` support) on `GlassAppBar.pinned`, `GlassPinnedBarChrome`, and `GlassNavBarRegistration` so the automatic back chevron can adapt over light or dark content without spurious cross-fades across shared-colour routes.

## Bug Fixes

- **iOS 27 pinned-bar capsule, scroll-under surface & grabber metrics (#755, #759, #760):** Matched native iOS 27 `UINavigationBar` capsule height (`44 pt` slots with `13 pt` inter-icon gap, `26 pt` bar icons, and `30 pt` offset back chevron with seamless gap hit-testing), extended `GlassAppBar`'s scroll-under surface to `54 pt` below the status bar without shifting content, and updated `GlassModalSheet`'s default iOS 27 grabber to `60 × 4 pt` (`6 pt` top inset; `36 × 5 pt` preserved for `ios26`/`classic`).
- **`CupertinoTextThemeData` navigation typography (#762):** Resolved `GlassLargeTitle`, `GlassAppBar`, `GlassBarItem.text`, and `GlassFullScreenCoverBar` / `GlassFullScreenCoverBarButton` typography from `CupertinoTheme.of(context).textTheme` (`CupertinoSystemDisplay` with `+0.38` tracking for large titles, isolating from `MaterialApp` body fonts, backfilling partial `inherit: false` overrides, and re-measuring large-title collapse height on `textScaler` and style changes).
- **`GlassSwitch` drag track color & light-mode accessibility outline (#756, #757):** Kept `GlassSwitch`'s track colour held during thumb drags until release (with a `350 ms` release fade, respecting Reduce Motion) and added a `1 px` dark hairline contour on light-mode accessibility-fallback glass surfaces so controls stay clearly bounded over light backgrounds (including inside inactive `GlassWindowActivityScope` windows).

## Deprecations & Docs

- **Pre-2.0 deprecation bridge & migration guide (#763):** Marked `GlassToast` (and its helper types) and `GlassStyle.classic` (+ `GlassThemeData.classic()`, `GlassThemeVariant.classic*`, `GlassThemeSettings.classic*`, and `LiquidGlassSettings.classic*`) as `@Deprecated` for removal in `2.0.0`, and published `docs/MIGRATION_1.x_TO_2.0.md`.

Thanks to [@DFelten](https://github.com/DFelten) (#755, #756, #757, #758, #759, #760, #761) and [@imariman](https://github.com/imariman) (#762) for their PRs.

# 1.36.0

Adds arrowed confirmation popovers, unselected `GlassSegmentedControl` state, `GlassBarWrapper`, and live foldable `GlassModalSheet` re-layout, refines scroll-view touch gestures, standard-quality press highlights, and modal-sheet background fades, and fixes progressive-blur transition corners and skill auto-import naming.

## Features

- **Arrowed confirmation popovers (`showGlassConfirmationDialog`, #738):** Added opt-in `showArrow` and `arrowEdge` parameters for anchored confirmation dialogs so wide rows and buttons can present clear of the trigger with an automatic directional pointer that flips cleanly near screen edges.
- **Unselected state in `GlassSegmentedControl` (#739):** Added `GlassSegmentedControl.noSelection` (`-1`) across fixed and scrollable controls so segmented controls can start or reset without an active pill, snapping directly onto the first tapped segment.
- **Wrapped bars in `GlassScaffold` (`GlassBarWrapper`, #744, #750, #753):** Added `GlassBarWrapper` (plus automatic unwrapping of `PreferredSize`, `KeyedSubtree`, and `ProxyWidget`) so wrapping `GlassAppBar`, `GlassTabBar`, or `GlassToolbar` in transparent `Material` or theme ancestors preserves automatic scroll-edge handling, dynamic bar sizing, and height fallbacks.
- **Live foldable `GlassModalSheet` re-layout and `anchorPoint` controls (#748, #752):** `GlassModalSheet.show()` now re-evaluates half-folded display bounds live across fold, unfold, and rotation changes without remounting child state or losing `morphFrom` button transitions, and adds `anchorPoint` and `anchorPointBuilder` (plus `anchorPoint` on `GlassModalSheet.restingWidthOf`).

## Bug Fixes

- **Scroll-view touch handling & sheet/menu pointer coordination (#745, #747):** Controls inside scroll views (`GlassSegmentedControl`, `GlassMenu`, `GlassPullDownButton`) now yield immediate swipes to the enclosing scrollable and claim held touches after the native 150 ms delay, and sliding through a menu inside a `GlassModalSheet` keeps the sheet still.
- **Pressed `GlassButton` highlights across quality tiers & platform views (#742, #746):** Removed the washed-out white flash on pressed `GlassButton`s in `GlassQuality.standard`, calibrated dark-mode ambient press light to match native iOS 27, and prevented dark edge overlays on tinted, prominent, or `platformViewBackdrop` buttons.
- **`GlassModalSheet` background fade & editable-only focus auto-expand (#734, #737):** `GlassModalSheet` now defaults to a 200 ms `GlassFillTransition.fade` when crossing `fillThreshold` (respecting Reduce Motion) and only auto-expands when a writable text field inside the sheet gains focus.
- **Progressive blur transition corners, disabled opacity & declined drags (#736, #740, #741, #751):** Preserved exterior backdrops outside rounded route-transition corners under `GlassScrollEdgeStyle.blur`, eliminated disabled double-dimming in `GlassIconButton` and outer save-layer opacity in `GlassSegmentedControl`, and settled dragged segmented-control pills back when the host declines a selection.
- **Agent skill naming for `dart run skills@ get` (#743, #749):** Renamed the consumer skill to `skills/liquid-glass-widgets-usage/SKILL.md` (`name: liquid-glass-widgets-usage`) so Dart's skills CLI imports it automatically.

Thanks to [@imariman](https://github.com/imariman) (#736, #737, #738, #739, #740), [@DFelten](https://github.com/DFelten) (#745, #746, #747), and [@MSTAT-Lseng](https://github.com/MSTAT-Lseng) (#734) for their PRs, and to [@Vincen-dev](https://github.com/Vincen-dev) (#741), [@sLm-s](https://github.com/sLm-s) (#742), [@Attempt3035](https://github.com/Attempt3035) (#743), [@umbrella22](https://github.com/umbrella22) (#744), and [@anderscheow](https://github.com/anderscheow) (#748) for their bug reports and feature requests.

# 1.35.0

Fixes iOS 15–17 Simulator Metal constant-buffer limits and iOS 27 Dark Mode curved-rim aliasing, adds cancel-action ordering, `Escape` dismissal, detached large titles, disabled/link/checkbox list tiles, and `waitForLongPress` context menus, and hardens interaction, accessibility, and viewport edge cases across the library.

## Features

- **`GlassDialog` cancel-action ordering and `Escape` dismissal (#722):** Added `GlassDialogAction.isCancel` to order cancel buttons per Apple HIG (leading when side-by-side, bottom when stacked) and dismiss on `Escape` when enabled and not composing IME text.
- **`GlassListTile` disabled, link, and checkbox semantics (#720):** Added `enabled`, `semanticsLink`, and `semanticsMutuallyExclusive` on `GlassListTile` (and `isLink` / `mutuallyExclusiveChecked` on `GlassFocusRegion`) while keeping child state mounted across transitions and excluding collapsed `GlassDisclosureGroup` semantics.
- **`GlassContextMenu(waitForLongPress:)` and ambient typography (#723):** Added opt-in `waitForLongPress` to preserve slower taps on wrapped triggers, enforced single-choice action execution and covering-route safety, preserved ambient `MaterialApp` / `CupertinoTheme` fonts with live Light/Dark reactivity, and fixed custom-preview clamping on narrow and landscape viewports.
- **Detached inline titles and safe-area insets in `GlassLargeTitle` (#721):** Added `GlassLargeTitleController(showInlineTitleWhenDetached:)` to keep `GlassAppBar` and iPhone Duo vertical-bar titles visible over loading or empty states, added horizontal safe-area insets in landscape, and reset `collapseProgress` cleanly when remounting a `CustomScrollView`.

## Bug Fixes

- **iOS 15–17 Simulator Metal constant-buffer budget (#719, #732):** Packed shader uniforms so every fragment shader stays within iOS 15–17 Simulator's Metal constant-buffer limit (≤ 12 buffers), fixing `GlassQuality.premium` crashes on older simulators without stepping down to `.standard`.
- **iOS 27 Dark Mode curved-rim aliasing over high-contrast text (#718, #732):** Smoothed exterior rim refraction along curved corners and kept Dark Mode outer rim lighting cleanly anti-aliased along the outer edge, eliminating white speckling over white-on-black text while preserving colored backdrop rimbleed.
- **Navigation, sheet, slider, and segmented-control hardening (#726, #727, #728, #731):** Delivered `onChangeEnd` on mid-drag disable and guarded degenerate bounds in `GlassSlider`; snapped `GlassModalSheet` back on pointer cancel and removed only its own route when covered (plus guarding mid-touch detent switches to fitted); guarded `GlassTabBar` 1-tab drags, narrow center anchors, mid-touch shrinks, collapsed search focus, and disabled bottom accessories; and fixed `GlassSegmentedControl` mid-drag mutations, disabled segments, RTL flicks, and smooth in-place remeasurement.
- **Input, interactive, accessibility, and theme hardening (#729, #730):** Guarded `GlassDatePicker` narrow/landscape viewports, `GlassPullDownButton` narrow truncation, and disabled interactions across `GlassButton`, `GlassGlow`, `GlassSearchBar`, and `GlassTextField`; observed live system Reduce Motion changes in `GlassAccessibilityScope`; hardened `GlassProgressIndicator` for `NaN`, dynamic colors, and Reduce Motion; and preserved `LiquidGlassSettings` across `GlassThemeSettings.applyTo` and isolated `AdaptiveGlass.grouped` layers.

Thanks to [@imariman](https://github.com/imariman) (#720, #721, #722, #723, #726, #727, #728, #729, #730, #731) for all ten control, surface, overlay, and accessibility PRs, and to [@itsji10dra](https://github.com/itsji10dra) (#719) and [@VinsonGuo](https://github.com/VinsonGuo) (#718) for the detailed bug reports.

# 1.34.0

Adds full Flutter 3.41+ native parameter pass-through across text inputs, `GlassReorderableList`, and `GlassDatePicker`, fixes pre-layout tab-bar `ScrollController` swaps and pre-1900 calendar paging, and introduces the Takt Braun showcase app with refreshed Dark/Light README visuals.

## Features

- **Full `CupertinoTextField` pass-through in text inputs (#714, #715):** `GlassTextField`, `GlassTextField.search`, `GlassTextArea`, `GlassPasswordField`, `GlassSearchBar`, and `GlassTabBar.searchable` (`GlassSearchBarConfig`) now forward all Flutter 3.41+ non-decoration `CupertinoTextField` options — covering cursor styling (`cursorOpacityAnimates`, `cursorColor`, `cursorWidth`, `cursorHeight`, `cursorRadius`, `showCursor`), alignment and layout (`textAlign`, `expands`, nullable `maxLines`), selection/IME/undo/scroll controllers, and editing callbacks (`onEditingComplete`, `onTap`, `onTapUpOutside`) — while preserving glass-owned decoration, padding, and prefix/suffix layout.
- **Native scroll, reorder, and date-picker parameter parity (#716):** `GlassReorderableList` and `GlassReorderableList.grouped` now forward `controller`, `onReorderStart`, `onReorderEnd`, extent, and `CustomScrollView` scroll/clip/restoration options so reorderable lists integrate cleanly with `GlassAppBar(scrollController:)` and `GlassTabBar.minimizable(scrollController:)`. `GlassDatePicker`, `GlassMultiDatePicker`, and `showGlassDatePicker` add `minimumYear`, `maximumYear`, `selectableDayPredicate`, `dateOrder`, `showDayOfWeek`, `showTimeSeparator`, and `changeReportingBehavior` across graphical, compact, and wheel styles, including year-bounded month/year header wheels.

## Bug Fixes

- **`GlassTabBar.minimizable` per-tab `ScrollController` switching (#713):** Guarded bottom-whitening and scroll-minimization listeners against pre-layout `ScrollPosition`s when swapping per-tab `ScrollController`s inside an `AnimatedSwitcher`, preventing null `maxScrollExtent` errors during tab transitions.
- **Pre-1900 calendar paging in `GlassDatePicker` & `GlassMultiDatePicker` (#716):** Re-anchored graphical and multi-date calendar page indices to year `1` so dates prior to 1900 display and page accurately instead of clamping to January 1900.

## Showcase & Documentation

- **Takt Braun Timer & Routines demo and README refresh (#713):** Added the standalone Takt showcase app (`example/lib/takt/`) with four custom 120 Hz mechanical `GlassTabBar` icons, a draggable rotary timer dial, pastel routine bento cards, a live running-timer `bottomAccessory`, and an analog clock — plus refreshed `README.md` and `pub.dev` hero and Dark/Light macro tab bar refraction visuals.

Thanks to [@yuanzhihong1](https://github.com/yuanzhihong1) (#714) for requesting full non-decoration `CupertinoTextField` pass-through across `GlassTextField` and its wrappers.

# 1.33.0

Adds custom trigger widget support for `GlassBarItem.menu`, prioritizes shedding scroll-edge blur before stepping down glass quality in `GlassAdaptiveScope`, fixes `GlassDatePicker.compact` overflow under large Dynamic Type, and hardens resource and GPU memory lifecycle across the entire library.

## Features

- **Custom trigger widgets in `GlassBarItem.menu` (#709, #710):** Added an optional `child` parameter (mutually exclusive with `icon`) for rich pull-down triggers such as an icon, label, and chevron row — mirroring SwiftUI's `Menu { ... } label: { ... }` toolbar pattern. Triggers measure intrinsically across `GlassAppBar.pinned`, `GlassPinnedBarChrome`, and `GlassNavigationShell`, inherit tinted and prominent contrast, stay horizontal by default on iPhone Duo, collapse into `•••` on overflow, and morph the full capsule into `GlassMenu` while keeping existing `icon:` call sites compatible.

## Performance & Reliability

- **Shed `GlassScrollEdgeStyle.blur` before lowering glass quality (#702, #703):** Under sustained raster pressure, `GlassAdaptiveScope` now switches active `GlassScrollEdgeStyle.blur` edges to `.soft` first — preserving `premium` or `standard` glass when edge blur is the bottleneck, avoiding `minimal ↔ standard` oscillation on recovery, and rebuilding only the edge overlays.
- **Full-package memory, GPU & lifecycle leak fixes (#704–#708):** Eliminated animation, timer, listener, shader, clip-layer, baked-shadow, and captured-texture leaks across transient overlays, modal sheets, navigation surfaces, tab bars, GPU glass layers, scopes, inputs, and interactive controls during mid-animation dismissal, route pops, controller swaps, quality downgrades, and app pause/resume. All 5,400+ tests now run under global `LeakTesting` by default.

## Bug Fixes

- **`GlassDatePicker.compact` Dynamic Type & narrow-width layout (#708):** Compact date and time pills now wrap cleanly and grow vertically from their 36 pt baseline under large accessibility text scaling (2.0×–3.0× AX5) or narrow containers without overflowing horizontally.

Thanks to [@yuanzhihong1](https://github.com/yuanzhihong1) (#709) for requesting custom `GlassBarItem.menu` triggers and [@addmine1127](https://github.com/addmine1127) (#702) for proposing independent scroll-edge blur adaptation.

# 1.32.1

Calibrates iOS 27 regular and clear rim refraction and iOS 26 clarity, dome refraction, and tone against live UIKit, removes a redundant Dark Mode backdrop pass, fixes `GlassAdaptiveScope` recovery after display refresh-rate changes, and fixes `GlassTextMagnifier` builds on Flutter forks that extend `TargetPlatform`.

## Performance

- **Eliminated redundant frost-weight backdrop pass in iOS 27 Dark Mode (#696):** Set `LiquidGlassSettings.ios27Dark.frostWeight` (and `GlassThemeSettings.ios27Dark.frostWeight`) to `1.0`, removing an extra `BackdropFilterLayer` / color-matrix pass on Dark iOS 27 frosted surfaces while bringing high-contrast content closer to native iOS 27 brightness. `ios27Light` keeps `frostWeight: 2.0` to preserve bright frosted clarity over dense black-on-white typography.

## Bug Fixes

- **iOS 26 live Liquid Glass clarity, refraction, and tone parity (#698):** Calibrated `LiquidGlassSettings.ios26Light` and `LiquidGlassSettings.ios26Dark` (`GlassStyle.ios26`) directly against live iOS 26.0 UIKit — replacing the over-blurred `14 pt` backdrop with crisp size-adaptive low blur (`2.5–7.0 pt`), matching iOS 26's deeper spherical dome refraction, subtle exterior rim pickup, and balanced Light/Dark face tone while removing the extra frost-weight backdrop pass in both modes.
- **iOS 27 background rim refraction parity (#694):** Calibrated iOS 27 frosted glass (`GlassTabBar`, buttons, and size-adaptive platters on `GlassQuality.premium`) to match native iOS 27 UIKit rim refraction depth, curvature, contrast, and subtle exterior rim color pickup in both Light and Dark modes, while keeping custom presets unchanged.
- **iOS 27 clear glass edge refraction parity (#695):** Calibrated `LiquidGlassSettings.ios27Clear` (`GlassButtonStyle.clear` and custom clear glass surfaces on `GlassQuality.premium`) to adapt rim refraction width and curvature smoothly across control heights from compact `mini` buttons to large platters in both Light and Dark modes, while keeping `ios26Clear` and explicit thickness overrides unchanged.
- **`GlassAdaptiveScope` recovery after display refresh-rate changes (#700):** Preserves active quality, `frostStep` state, warm-up progress, and cooldown timing when the display's refresh rate changes (such as 60 ↔ 120 Hz) instead of resetting monitoring state. Fixes degraded scopes staying stuck at reduced quality or frost-off even after frame times recover, and avoids spurious quality-change callbacks.
- **Builds on Flutter forks with extra `TargetPlatform` values (#697, #699):** Replaced exhaustive `switch (defaultTargetPlatform)` checks in `GlassTextMagnifier` so apps build cleanly on SDK forks that extend `TargetPlatform` (such as OpenHarmony). Non-iOS/Android platforms return `null` by default (matching desktop and web) and can opt in via `GlassTextMagnifier.configuration(mobileOnly: false)` or a custom `magnifierConfiguration`.

Thanks to [@erenmalkoc](https://github.com/erenmalkoc) (#699), [@isfk](https://github.com/isfk) (#697), and [@AlexDochioiu](https://github.com/AlexDochioiu) (#700) for their fixes and detailed bug reports.

# 1.32.0

Adds `AdaptiveGlass.cutout` for GPU-carved glass geometry, `GlassAppBar.scrollController` and adaptive minimal-quality blur fallback, half-resolution and off-strip `ProgressiveBlur` speedups, production layer and animation leak fixes, and a unified flagship showcase and README refresh.

## Features

- **Smooth boolean glass cutouts (`AdaptiveGlass.cutout`, #681, #683):** Carves smooth notches, portals, and scroll-merging bridges out of sibling shapes inside `AdaptiveLiquidGlassLayer` / `LiquidGlassBlendGroup` on Impeller (`GlassQuality.premium`), preserving refraction, chromatic aberration, specular rims, and tight frost clipping. Degrades cleanly to a pass-through child on non-Impeller backends and `GlassQuality.minimal`.
- **`GlassAppBar.scrollController` & overlay scroll isolation (#676, #682):** Binds `GlassAppBar` and `GlassAppBar.pinned` directly to a `ScrollController` (auto-using `largeTitleController.scrollController`) so scroll-under blur restores immediately over kept-alive tabs and ignores nested or overlay scrollables (`GlassMenu`, `GlassPopover`, `GlassTip`, `GlassEditMenu`).
- **Adaptive scroll-edge & `GlassAppBar` blur degradation (#674, #675):** Stepping down to `GlassQuality.minimal` via `GlassAdaptiveScope` automatically switches `GlassScrollEdgeStyle.blur` to `.soft` and drops `GlassAppBar` scroll-under blur without remounting scroll content.

## Performance

- **Half-resolution & off-strip `ProgressiveBlur` (#680, #688):** Blurs the strong portion of a strip at half resolution (Flutter 3.50+) and skips fragments outside mid-screen strips (such as bars docked above the keyboard), cutting `ProgressiveBlur` GPU time by roughly 50–63% with identical output.

## Bug Fixes

- **Pinned cluster & modal sheet leak fixes (#689, #690):** Disposes reused glyph blur and scale layers when a pinned navigation bar cluster tears down mid-morph, and caches and disposes `GlassModalSheet.show`'s slide `CurvedAnimation` with its route instead of allocating a new curve per frame.
- **First tap preserved after keyboard input (#684, #687):** Keeps the focus ring mounted so tapping a `GlassSearchBar` clear button or `GlassTextField` immediately after hardware keyboard input no longer drops the first tap.
- **`GlassMorphTrigger` grouped-glass hiding (#686):** Dematerializes `AdaptiveGlass.grouped` children when a trigger empties so no ghost silhouette stays behind morphing `GlassModalSheet` or confirmation dialog overlays.
- **Interaction, rendering, and accessibility fixes (#676, #677, #678, #679, #681, #685):** Defaulted `GlassIconButton.interactionScale` to `null` for iOS 26/27 press growth parity, stabilized arrowed `GlassPopover` trigger state across open/dismiss, preserved circular clipping after closing `GlassTabBarTrailingButton.menu`, fixed inverted lifted tab labels/icons on Android OpenGL ES, eliminated `ProgressiveBlur` screen-edge lines and transparent-layer double drawing, and gave `GlassTabBarTrailingButton` its own screen-reader semantics node.

## Showcase & Documentation

- **Flagship showcase & README refresh (#691):** Unified Wanderlust into `example/lib/wanderlust/`, added the Alabaster Dunes keynote showcase and Sunset Coral Liquid Timetable preset, and refreshed `README.md` and `pub.dev` visuals with live iOS 27.0 Simulator captures and Retina slow-motion reels.

Thanks to [@Ahmadre](https://github.com/Ahmadre) (#678, #679, #680, #688), [@joafc96](https://github.com/joafc96) (#689, #690), [@robooo](https://github.com/robooo) (#685), [@wangchaohao123](https://github.com/wangchaohao123) (#677), [@addmine1127](https://github.com/addmine1127) (#674), [@yuanzhihong1](https://github.com/yuanzhihong1) (#676), and [@jgheab](https://github.com/jgheab) (#684) for their fixes, optimizations, and bug reports.

# 1.31.0

Calibrates large-title inline reveal and navigation toolbar button morphs against live iOS 27 UIKit/SwiftUI, adds `GlassTab.semanticsIdentifier` for UI test automation, fixes moving glass-chrome hoist assertions, macOS and 1x/2x hairline outlines, and `GlassDatePicker` localization/RTL/tap targets, and accelerates resting solid `GlassModalSheet` and press-scale tab bar rendering.

## Features

- **`GlassTab.semanticsIdentifier` (#669, #670):** Added an optional per-tab identifier for UI test automation (Android `resource-id`, iOS `accessibilityIdentifier`), set on the tab's own semantics node in `GlassTabBar.bottom`, `.inline`, `.searchable`, `.minimizable`, and the vertical bar. It is never announced, and tabs without one are unchanged.
- **Animated inline bar title reveal on large-title collapse (#660):** `GlassAppBar` and `GlassLargeTitle` paired with `GlassLargeTitleController` now coordinate native iOS 27 spring reveal/dismiss transitions (opacity fade, upward glide, and blur sharpen on the inline title paired with a smooth handover cross-dissolve on the large title) with scroll-threshold hysteresis, reduce-motion support, and zero compositing overhead once settled.
- **iOS 27-calibrated navigation toolbar morph & button reveal (#661):** Tuned `GlassNavigationShell` / `GlassAppBar.pinned` toolbar button morphs against live iOS 27 UIKit/SwiftUI — replacing the exaggerated bounce with a damped morph spring, capping horizontal capsule swell on wide multi-button and text pills, smoothly scaling and sharpening entering/exiting items (`0.20 ↔ 1.00`), and blooming budding separate capsules smoothly out of their partner instead of popping out at full size.

## Bug Fixes

- **Glass chrome during page transitions (#672):** Fixed a rendering assertion when moving glass app bars or tab bars during navigation while preserving their per-frame backdrop synchronization.
- **Even iOS 27 hairline outline on macOS and 1x / 2x displays (#658, #659, #664):** Fixed dashed hairline outlines on macOS Impeller (`GlassQuality.premium`) and dotted outlines along curved edges on 1x and 2x displays (`premium` and `standard`), while preserving crisp 3x outline width and position.
- **`GlassDatePicker` localization, RTL layout, and 44 pt touch targets (#657):** Added optional `timeLabel`, `previousMonthLabel`, and `nextMonthLabel` parameters (including month navigation labels on `GlassMultiDatePicker`), localized `AM` / `PM` via `CupertinoLocalizations`, mirrored calendar navigation and disclosure chevrons in RTL while keeping digital times left-to-right, and enlarged time `−`/`+`, `AM`/`PM`, and month chevron touch areas to at least `44 × 44 pt`.

## Performance

- **Solid `GlassModalSheet` fast path (#662):** Resting sheets with `surfaceStyle: GlassSurfaceStyle.solid` now bypass the unused glass shell, glow, opacity, and redundant superellipse clips across all quality tiers — compositing an opaque fill, optional light-mode drop shadow, and a single contour clip while preserving child scroll state across detents and morphs. Also skips starting the pointer-down saturation glow animation on solid sheets and omits the empty specular-rim clip on unlit minimal glass surfaces.
- **Reduced GPU matte rebuilds during press-scale animations (#663, #665):** Uniform paint-only press scales inside blend groups (such as `GlassTabBar` taps) now reuse the cached geometry matte within a sub-pixel accuracy bound instead of rasterizing a new texture on every frame, settling cleanly once at rest without re-baking shadows during motion. On `GlassTabBar.minimizable`, a tap builds the bar matte up to `10` times instead of `37`, lowering transient GPU memory during tab switches.

Thanks to [@Ahmadre](https://github.com/Ahmadre) (#658, #659) for the macOS and sub-3x hairline outline fix, [@joafc96](https://github.com/joafc96) (#663) for the press-scale geometry matte optimization, [@yuanzhihong1](https://github.com/yuanzhihong1) (#662) for profiling and reporting solid modal sheet scrolling performance on Android, [@skaiya-ai](https://github.com/skaiya-ai) (#657) for reporting the `GlassDatePicker` localization, RTL, and touch-target issues, [@AlexT15-al](https://github.com/AlexT15-al) (#660, #661) for requesting native iOS large-title collapse reveal and toolbar morph calibration, [@egemenatik-codeway](https://github.com/egemenatik-codeway) (#669, #670) for adding `GlassTab.semanticsIdentifier`, and [@JI4JUN](https://github.com/JI4JUN) (#672) for fixing the moving hoist-slot compositing assertion.

# 1.30.0

Adds TipKit-calibrated `GlassTip` / `GlassTip.inline`, `GlassPalettePicker` and `GlassColorWell`, zero-boilerplate lazy shader initialization, a `33.5×` smaller Metal geometry shader with high-refresh-rate adaptive scaling, and transparent solid-surface swipe slots.

## Features

- **`GlassTip` & `GlassTip.inline` (TipKit parity, #516):** Added `GlassTip` (`GlassTipAction`, `GlassTipController`, `GlassTipBackgroundInteraction`) calibrated to live iOS 27 TipKit with root-overlay arrowed glass presentation, non-blocking hit-through background interaction, and live scroll/metrics re-anchoring. `GlassTip.inline` embeds a `TipView` card directly in layout flow with optional directional arrow and automatic `GlassSurfaceStyle.solid` inheritance.
- **`GlassPalettePicker` & `GlassColorWell`:** Added `GlassPalettePicker<T>` (`GlassPaletteOption.color`, `.icon`, `.custom`) for horizontal colour-swatch and icon rows inside `GlassMenu` and `GlassContextMenu` with continuous slide-to-select scrubbing and automatic `GlassSegmentedControl` fallback outside menus (`GlassPaletteStyle`). Added `GlassColorWell`, an iOS 27 chromatic-ring swatch trigger with alpha checkerboard support and built-in arrowed `GlassPopover` pairing via `popoverBuilder`.
- **Zero-boilerplate lazy shader initialization:** Glass widgets now compile shaders lazily on first mount and display a calibrated translucent fallback while loading, upgrading in place without remounting child subtrees or losing state. `LiquidGlassWidgets.initialize()` remains available as an optional startup pre-warm to avoid the first-frame transition on iOS and macOS.

## Performance & Bug Fixes

- **Compact geometry shader & on-demand lightweight compositing (#650):** Unified the blended SDF geometry shader across Metal, Vulkan, OpenGL ES, and SkSL, reducing the compiled Metal shader by `33.5×` (`2.29 MB` → `67 KB`) and extending early-out fast paths to multi-shape `GlassMenu` and `GlassModalSheet` morphs with zero visual change. Restored on-demand compositing for zero-blur and ancestor-blurred `GlassQuality.standard` surfaces while preserving shape clip integrity.
- **High-refresh-rate (90 / 120 / 144 Hz) morph scaling & adaptive budgets (#650):** Scaled animating geometry-matte resolution for displays above `60 Hz` to keep fast morphs smooth without visual lag before settling to native DPR at rest. Normalized `GlassAdaptiveScope` frame windows automatically for high-refresh displays, added opt-in `adaptToDisplayRefreshRate` on `GlassAdaptiveScope` / `GlassAdaptiveScopeConfig`, and added `GlassPerformanceMonitor.configureForRefreshRate()`.
- **Transparent `GlassSwipeActions` slot in solid surfaces (#654):** Removed the hard-coded `#000000` / `#F2F2F7` backing painted behind open swipe rows and platters in `GlassSurfaceStyle.solid` surfaces so revealed actions show the real enclosing card, elevated sheet, or custom scaffold background. Added opt-in `slotBackgroundColor` on `GlassSwipeActions` and `swipeSlotBackgroundColor` on `GlassListTile` (supporting `CupertinoDynamicColor`), improved elevated dark swiped-row contrast (`#3A3A3C`), and preserved custom solid card hues when swiped.

Thanks to [@goweii](https://github.com/goweii) (#650) for the shader size and high-refresh-rate analysis and [@yuanzhihong1](https://github.com/yuanzhihong1) (#654) for reporting the solid swipe-slot issue.

# 1.29.0

Adds directional arrowed `GlassPopover` presentation calibrated to live iOS 27 (`showArrow` / `arrowEdge`), priority-based horizontal overflow collapsing for pinned navigation bars (`GlassBarItem.visibilityPriority`), and fixes Web CanvasKit `LiquidOval` circular clipping and `LightweightLiquidGlass` shape clip preservation.

## Features

- **Arrowed `GlassPopover` (`showArrow` / `arrowEdge`, #645):** Added opt-in directional arrow presentation to `GlassPopover` via `showArrow: true`, `arrowEdge` (`GlassPopoverArrowEdge`: `top`, `bottom`, `leading`, `trailing`), and `LiquidArrowedRoundedSuperellipse`. Renders a single integral `13 pt` filleted glass pointer across `premium`, `standard`, `minimal`, and `platformViewBackdrop`, auto-places and flips cleanly around constrained screen edges (`autoAdjustToScreen`), re-anchors live across viewport rotation or resize, and animates from the arrow tip at full frost while keeping the trigger visible.
- **Pinned navigation bar `visibilityPriority` and horizontal overflow (#244, #643):** Added `GlassBarItemVisibilityPriority` (`low`, `standard`, `high`) to `GlassBarItem` (`icon`, `text`, `custom`, `menu`, `sheet`), defaulting to `standard`. When horizontal pinned clusters exceed the available bar width in `GlassNavPinnedHost`, lower-priority items collapse into a single trailing `•••` overflow menu (preserving the automatic back button and reading order), while passive `GlassBarItem.custom` items without `onTap` stay in place unless marked `low`.

## Bug Fixes

- **Web CanvasKit `LiquidOval` circular clipping & `LightweightLiquidGlass` clip preservation (#644):** Routed `LiquidOval` clipping through `ClipOval` and light-mode drop shadows through `ShapeDecoration(shape: OvalBorder())` on Web (`kIsWeb`), fixing CanvasKit circular clipping while keeping the Flutter #177551 `ClipRRect` PlatformView workaround off-web. Also fixed a compositing mismatch in `LightweightLiquidGlass` where zero-blur, ancestor-blurred, or shader-loading frames could drop shape clips around child content.

# 1.28.0

Adds `GlassButtonStyle.clear` and native `GlassButtonSize` presets, matches iOS 27 dark glass's per-pixel quadratic luminance curve across all surface heights, eliminates offscreen press-glow blurs across interactive controls, and fixes scrollable segmented control label sizing and same-frame `GlassContentAwareContent` swaps.

## Features

- **`GlassButtonStyle.clear` & `GlassButtonSize` presets (#635):** Added `GlassButtonStyle.clear` matching iOS 26/27 `UIButton.Configuration.clearGlass()` across Light and Dark appearances, with automatic layer isolation inside grouped frosted layers and a translucent solid-mode fallback. Added `GlassButtonSize` (`mini`, `small`, `medium`, `large`) with native heights (`28`, `28`, `34`, and `50 pt`), padding, typography, icon sizes, stadium capsule defaults for `GlassButton.custom`, and locale-aware vertical padding for tall scripts on compact presets, exposed via `size` on `GlassButton` / `GlassButton.custom` and `buttonSize` on `GlassIconButton`.

## Performance & Bug Fixes

- **iOS 27 dark glass luminance curve (#640):** Updated `GlassStyle.ios27` dark surfaces (both `GlassQuality.premium` and backdrop-sampled `GlassQuality.standard`) to apply iOS 27's per-pixel quadratic luminance roll-off across small controls, the `64–104 pt` size transition, and large platters (`GlassMenu`, `GlassModalSheet`, dialogs, and cards) in extended range before clamping. Fixes dark glass appearing overly dark over bright backdrops while keeping saturated hues vibrant on mixed and split backgrounds with no extra backdrop readbacks.
- **Pressed-state GPU and paint hygiene (#631, follow-up to #629):** Replaced offscreen blur filters for interactive press glows with analytical shader falloff clamped to each control's layout bounds, and removed redundant pressed shadows, unused glow layers, and extra opacity layers across `GlassSwitch`, `GlassSlider`, indicator pills, and `GlassTabBar.searchable`. Also clipped press glows inside `GlassTabBar.searchable` pills and `GlassTextField`, and honored explicit `GlassButton.glowBlurRadius` overrides when `glowRadius` is `null`.
- **`GlassSegmentedControl.scrollable` pill width fits the selected label (#633, #634):** Sized each scrollable segment to the wider of its selected and unselected label styles so segment widths stay stable when the selection moves or the list re-grids, preventing ellipsized or empty pills when the selected style is wider (thanks @jfhair).
- **Same-frame `GlassContentAwareContent` swap (#638):** Fixed a spurious debug assertion when swapping or reparenting `GlassContentAwareContent` inside the same `GlassContentAwareScope` during a single frame (such as tab, route, or layout-mode switches), while still asserting when multiple content regions remain mounted simultaneously.

# 1.27.0

Adds the iOS 27 Liquid Glass text selection loupe (`GlassTextMagnifier`), contextual edit menu (`GlassEditMenu`), back-button long-press navigation history menu, `PopScope` and localized screen-reader support for `GlassModalSheet`, and fixes an oversized `GlassIconButton` press-glow blur.

## Features

- **`GlassTextMagnifier` (#627):** Added an iOS 27 Liquid Glass text selection loupe (`115 × 85 pt`, `1.25×` magnification, edge refraction, subtle chromatic dispersion, specular rim, and zero flat blue outline), wired as the default `magnifierConfiguration` across all glass text inputs via `GlassTextMagnifier.adaptiveConfiguration` and usable on any `CupertinoTextField`, `EditableText`, or `SelectableRegion`.
- **`GlassEditMenu` & `GlassEditMenuItem` (#624, #628):** Added an iOS 27 `44 pt` Liquid Glass text-selection and contextual edit menu with auto-flip placement, horizontal finger-scrub, pagination (`GlassEditMenuOverflowMode.paginate`), and a spring-morphed `250 pt` vertical overflow menu (`GlassEditMenuOverflowMode.menu`, `Escape` collapse). Wired via `GlassEditMenu.adaptiveBuilder` across all glass text inputs (preserving native iOS 16+ `SystemContextMenu` to avoid paste prompts while upgrading Android, Desktop, and Web to Liquid Glass).
- **Back-button long-press navigation history menu (#626):** Holding the pinned back button opens an anchored `GlassMenu` of ancestor routes with continuous slide-to-select and `Navigator.popUntil` (keeping `GlassNavigationPath` in sync). Titles resolve from `GlassAppBar.pinned`, `.navigationTitle(...)`, `CupertinoPageRoute.title`, or `backHistoryTitleBuilder`, with `GlassNavigationHistoryObserver` available for standalone `GlassNavigationShell` stacks with unpinned routes.
- **Localizable `GlassModalSheet` screen-reader strings (#625):** `GlassModalSheet.show` gains `barrierLabel` (falling back to `CupertinoLocalizations.modalBarrierDismissLabel` when available), and `GlassModalSheet`, `GlassModalSheet.show`, and `GlassModalSheetScaffold` gain `dragIndicatorSemanticLabel` and `dragIndicatorSemanticHint`.

## Bug Fixes

- **Fixed `GlassIconButton` oversized press glow and bounded clipped glow blur (#629):** `GlassIconButton.glowRadius` now defaults to `null` (matching `GlassButton` and `GlassToggle` for the native `1.6×` specular glow) instead of passing `20` as a shorter-side multiplier. Clipped `GlassGlowLayer` passes also bound oversized glow draws to the clip rect inflated by `3σ`, preventing huge offscreen blur allocations on Impeller Vulkan even for large custom `glowRadius` values.
- **`GlassModalSheet.show` respects `PopScope` (#625):** Swipe-down, barrier tap, and drag-handle dismissal no longer close a sheet whose content has `PopScope(canPop: false)`; the sheet settles back at its detent and invokes `onPopInvokedWithResult(false, null)`. `GlassModalSheet` and `GlassModalSheetScaffold` expose the same guard as `canDismiss`.
- **Debug overlap warning for pinned navigation bar clusters (#244):** `GlassNavPinnedHost` now reports a deduplicated `FlutterError` in debug builds when settled leading and trailing clusters exceed the available bar width (zero overhead in release builds).

## Documentation

- **Adaptive quality cold-start persistence & dartdoc fixes (#515):** Updated `docs/ADAPTIVE_QUALITY.md` to recommend expiring persisted `initialQuality` verdicts by timestamp and app version, and corrected stale `initialQuality` default descriptions on `GlassAdaptiveScopeConfig` and `LiquidGlassWidgets.wrap`.

Thanks to [@Muneersahel](https://github.com/Muneersahel) (#625) for `PopScope` and localization support, [@jfhair](https://github.com/jfhair) (#629) for the `GlassIconButton` glow benchmarks and diagnosis, [@JakeThomson](https://github.com/JakeThomson) (#244) for reporting pinned-bar overlap, and [@almazfm](https://github.com/almazfm) (#515) for flagging the adaptive quality persistence docs.

# 1.26.1

Fixes progressive-blur edge darkening inside rounded modal sheets and clips, removes extra bottom spacing on short multiline `GlassMenu` rows, and aligns `GlassMenu` opening morph and vertical drift with iOS 27.

## Bug Fixes

- **Fixed `GlassScaffold(edgeStyle: .blur)` edge darkening inside `GlassModalSheet` and rounded clips (#619, #620):** `ProgressiveBlur` now keeps its sampling within the strip's outer edges and enclosing `ClipRSuperellipse`, `ClipRRect`, or `ClipRect` bounds (including nested rounded clips) without adding an offscreen `saveLayer`, preventing dark barriers or bright exterior backgrounds from bleeding into rounded top or bottom corners across `GlassSurfaceStyle.solid` and `GlassQuality.standard`. Also fixes `ProgressiveBlur` gradient alignment inside `GlassQuality.standard` glass surfaces. Thanks to [@yuanzhihong1](https://github.com/yuanzhihong1) for reporting this issue.
- **Fixed `GlassMenu` over-counting short `maxLines > 1` rows (#513, #621):** Menu rows with `maxLines > 1` whose title fits on fewer lines are now measured at their actual available text width and cached per open cycle, eliminating empty bottom tails while keeping the hover pill, slide-to-select hit targets, and nested submenu cards aligned from frame 1. Thanks to [@almazfm](https://github.com/almazfm) for reporting and analysing this issue.
- **Calibrated `GlassMenu` opening morph and drift to match iOS 27 (#622):** Aligns opening scale, vertical drift, and subtle spring settle across short, medium, and tall menus (downward and upward, round and pill triggers). Medium 5-item menus no longer overshoot ~20 pt too far mid-open, short menus gain native's crisp early bounce, tall menus peak earlier and settle cleanly into place, and mid-overshoot dismissal stays continuous with no snap.

# 1.26.0

Adds iOS 27 opening edge refraction for `GlassMenu`, `SliverGlassGroupedSection` for lazy grouped lists, stronger iOS 27 tab-bar drag flattening, vertical-only morphed sheet dismissal, and deferred Android shader preloading.

## Features

- **`GlassMenu` opening edge refraction (#593, #612):** Menu items now fold subtly along the curved glass rim while opening on `GlassQuality.premium` (Impeller), with earlier row reveal and blur clear matching iOS 27. Skipped on close, nested submenus, opaque surfaces, reduced motion, and reduced transparency, with zero overhead once settled.
- **`SliverGlassGroupedSection` for lazy inset-grouped lists (#599, #610):** Adds `.builder` and `.fixedExtent` sliver counterparts to `GlassGroupedSection` for `CustomScrollView`, keeping headers, footers, separators, rounded corner clipping, and `GlassListTile` interactions while building only visible rows. `GlassSurfaceStyle.solid` uses no shader pass; `GlassSurfaceStyle.glass` keeps the backdrop bounded to the viewport.
- **`morphFollowsFingerSideways` on `GlassModalSheet.show` (#611):** Pass `false` to keep a morphed sheet's swipe-away dismissal strictly vertical instead of following the finger sideways. Defaults to `true`.
- **Stronger iOS 27 drag jelly and opt-in `dragVelocityThinning` (#585, #609):** Recalibrated `IndicatorJellyPhysics.native` against live iOS 27 drags so fast scrubs visibly flatten out of the box (including wide 2-tab bars via point-speed scaling) while still relaxing on long steady drags. Added opt-in `dragVelocityThinning` (`0.0`–`0.5`, default `0.0`) as a non-stacking floor that preserves reversal bulge.

## Bug Fixes

- **Deferred Android shader preloading and lighter OpenGL ES geometry shader (#616, #617):** Under `GlassWarmUpMode.auto`, `LiquidGlassWidgets.initialize()` now defers shader preloading on native Android to first widget mount to avoid blocking OpenGL ES image decoding on Flutter `3.50+` (pass `GlassWarmUpMode.always` to opt back in; iOS/macOS unchanged). `GlassWarmUpMode.never` now skips all six shaders, concurrent `MultiShaderBuilder` loads are deduplicated, and the OpenGL ES SDF path uses a bounded loop instead of unrolling all shape slots.

Thanks to [@simplenotezy](https://github.com/simplenotezy) (#611) for `morphFollowsFingerSideways`, [@yuanzhihong1](https://github.com/yuanzhihong1) (#585, #599) and [@AlexT15-al](https://github.com/AlexT15-al) (#593) for the feature requests, and [@jaksy9](https://github.com/jaksy9) (#616) for the Android OpenGL ES report and minimal repro.

# 1.25.3

A targeted bug-fix release fixing offset/clipped glass under `Opacity` and `FadeTransition`, removing faint sharp-edge stripes in `ProgressiveBlur`, and tightening CI shader and renderer checks.

## Bug Fixes

- **Fixed offset / clipped premium glass inside `FadeTransition`, `Opacity`, and `SliverOpacity` (#607, #613):** When an ancestor opacity was below `1.0`, premium glass surfaces on Impeller could draw shifted away from their child or clipped along an edge (for example during fade-out controls or `SlideTransition` + `FadeTransition` animations). Glass now stays aligned and fades cleanly in place with no jump at full opacity and no extra repaints.
- **Fixed faint stripes near the sharp edge of `ProgressiveBlur` (#608):** Taps near where text returns to focus are no longer spaced wider than before `1.25.2`, while larger blurs remain capped at 2 device pixels apart.

## Other

- **Hardened CI shader and Impeller renderer checks (#614):** Enforced `impellerc` shader compilation alongside `glslangValidator` and enabled the `test/renderer/` suites across CI (including `--enable-impeller` on macOS).

Thanks to [@sLm-s](https://github.com/sLm-s) (#607) for the minimal repro and analysis, and to [@Ahmadre](https://github.com/Ahmadre) (#608) for the `ProgressiveBlur` stride fix.

# 1.25.2

A targeted bug-fix release adding `Escape`-key dismissal to `GlassPopover` and `GlassMenu` overlays, fixing `ProgressiveBlur` inside `GlassModalSheet` and other nested compositor passes, eliminating grid aliasing in `ProgressiveBlur` at larger blur radii, and aligning `shaders/progressive_blur.frag` with upstream `flutter/packages` (`cupertino_ui`).

## Bug Fixes

- **Escape closes `GlassPopover` and `GlassMenu` (and `GlassPullDownButton`, `GlassBarItem.menu`, `GlassButtonGroupItem.menu`) (#602):** The `OverlayPortal` overlays now handle `DismissIntent` the way a barrier tap does, as routes already did. The open overlay takes focus and hands it back on close, unless focus sits in a text field outside it, so typing is never interrupted. `barrierDismissible: false` and `showDismissBarrier: false` keep the overlay open, an open submenu closes before its menu, and a popover inside a dialog closes before the dialog.
- **Fixed misaligned / non-tapering `ProgressiveBlur` (`GlassScrollEdgeStyle.blur`) inside `GlassModalSheet`, `BackdropFilter`, `ShaderMask`, translucent `Opacity`, and `Clip.antiAliasWithSaveLayer` passes (#594, #603):** `_RenderProgressiveBlur` previously passed root screen-space `origin` into `uRegionOriginPx`, causing `FlutterFragCoord() - uRegionOriginPx` to clamp to uniform maximum blur at the top edge (and zero blur at the bottom edge) whenever an enclosing compositor pass shifted `FlutterFragCoord()` to the sheet/pass origin. Extracted `findEnclosingBackdropPassRect()` (recognizing `RenderBackdropFilter`, own-layer `LiquidGlassRenderObject`, `RenderShaderMask`, translucent `RenderOpacity` / `RenderAnimatedOpacityMixin`, `Clip.antiAliasWithSaveLayer`, and `RenderTransform(filterQuality != null)`), updated `ProgressiveBlur` to express `uRegionOriginPx` in the enclosing pass's physical coordinates, and added composite-time pass reconciliation.
- **Fixed faint repeated copies of text and thin lines near the strong edge of `ProgressiveBlur` at larger `maxSigma` values ([flutter/flutter#197664](https://github.com/flutter/flutter/issues/197664), #601, #604):** Blur taps are now capped at 2 device pixels apart (`kMaxStride = 2.0`), with tap count following the blur radius up to `kMaxTaps = 128` per side.

## Other

- **`shaders/progressive_blur.frag` license alignment (#601, #604):** `shaders/progressive_blur.frag` is now under the Flutter Authors' BSD-3-Clause license, matching its upstream copy in `flutter/packages` (`cupertino_ui`). The license text is in `THIRD_PARTY_NOTICES` (section 3).

Thanks to [@Ahmadre](https://github.com/Ahmadre) (#601, #602) for the `ProgressiveBlur` shader/license alignment and `Escape`-key overlay dismissal, and to [@yuanzhihong1](https://github.com/yuanzhihong1) (#594) for the report and detailed screenshots.

# 1.25.1

A targeted bug-fix release restoring Android Impeller Vulkan glass on Adreno 830, fixing live blur over iOS `UiKitView` PlatformViews, preserving highlight contrast on iOS 26/27 light glass over white backdrops, aligning glass/glow/blur inside `ImageFilterLayer` transforms such as `showCupertinoSheet`, and fixing `GlassSegmentedControl.scrollable` screen-reader semantics.

## Bug Fixes

- **Restored premium glass rendering on Android Impeller Vulkan / Adreno 830 (`shaders/sdf.glsl`) (#590):** Uses a compile-time-bounded loop with literal-indexed `shapeAt()` lookup under `#ifdef VULKAN` so `sceneSDF` shares a single `getShapeSDFGrad` call across all 16 shape slots instead of inlining 80 copies across finite-difference taps — keeping the geometry shader well within mobile Vulkan drivers' pipeline link budget while leaving Metal, SkSL, Web, and GLES untouched.
- **Fixed displaced/shrunken premium glass under `Transform` / `ScaleTransition` with non-null `filterQuality` (including Flutter's `showCupertinoSheet` / `CupertinoSheetRoute`) (#591, #595):** `RenderTransform` with `filterQuality != null` paints its subtree into an unscaled `ImageFilterLayer` subpass while still applying its scale to `getTransformTo(null)`. `LiquidGlassRenderObject`, `RenderLiquidGlassLayer` (including touch specular glow and `GlassEffect`'s captured-backdrop path), and `ProgressiveBlur` now detect enclosing `ImageFilterLayer` transforms, express pass transforms and nested `enclosingBackdropPassRect` coordinates in the transform child's pre-filter subpass space, and isolate those subtrees from outer `GlassBackdropGroup` boundaries via `opensRenderPassBelow`.
- **`GlassSegmentedControl.scrollable` screen-reader semantics & native-lens VoiceOver/TalkBack visibility (#597, #598):** Each segment now exposes a single button node named once, with its selected state and tap action (matching the fixed control), instead of reading labels twice (`"Day, Day"`) or concatenating `semanticLabel` with visible text (`"10 AM, 10AM"`). Excludes the control-wide drag/tap `RawGestureDetector` from semantics so it no longer adds an unnamed tap target over the strip, and sets `alwaysIncludeSemantics: true` on the native-lens `Opacity(0.0)` interactive layer so segments remain visible to screen readers under `GlassQuality.premium` on Impeller.
- **`platformViewBackdrop: true` live blur over iOS `UiKitView` on iOS 26 / 27 presets (`AdaptiveGlass` / `_FrostedFallback`) (#589, #592):** Uses a plain `ImageFilter.blur` (skipping the `ImageFilter.compose` saturation wrapper that iOS `platform_view_layer_conversion.mm` drops over `UiKitView`, `flutter/flutter#138443`) and promotes `frost * frostOpacity` into the backdrop blur sigma (`4.0 pt` for `ios27Light`, `5.2 pt` for `ios27Dark`, `11.48 pt` for `ios26Light`), restoring live frosted blur over native maps, WebViews, and video without manual setting overrides.
- **iOS 27 & iOS 26 light glass highlight preservation over white backdrops (`glass_face_optics.dart`) (#588, #592):** Aligns `faceWhite` with `faceMaxLuma` (`0.97`) in Light Mode so frost-lifted grey text and grouped card edges on white pages keep a continuous non-zero luminance slope (`~247/238–239` over `#8E8E93` and `~247/234–236` over `#464646`, matching iOS 27 Notes) instead of flat-clipping all inputs above `0.857` luma to a uniform `243/255` fill.

Thanks to [@LiuDongCai](https://github.com/LiuDongCai) (#590) for the Vulkan fix, to [@jfhair](https://github.com/jfhair) (#597, #598) for the scrollable segmented control accessibility fix, and to [@sLm-s](https://github.com/sLm-s) (#588, #589, #591) for the detailed bug reports, root-cause analyses, and minimal repros.

# 1.25.0

A major GPU, memory, and scrolling performance release — cutting Light-mode GPU memory by up to 51% on scrolling glass lists and locking hoisted glass lists to 120 Hz on physical iPhone 16 Pro hardware, with no breaking changes and no visual regressions.

## Features

- **`useRootOverlay` on `GlassMenu`, `GlassPullDownButton`, `GlassBarItem.menu`, and `GlassButtonGroupItem.menu` (#580):** Portals the menu into the root `Overlay` instead of the nearest one, so a menu whose trigger lives inside a nested `Navigator` or a clipped pane can expand over outer chrome — a sidebar pane's app bar, a hosted route's tab bar — instead of being confined to that navigator's box. The morph still runs: the portal's overlay child lands in the root theater while the trigger stays where it is on screen, and the panel is measured against the target overlay so it still grows out of the capsule. Defaults to `false`, which keeps the nearest overlay and every existing call site unchanged. `GlassBarItem.menu` forwards it through `GlassNavigationShell`'s hoisted chrome, through an in-route `GlassAppBar.pinned` (`GlassButtonGroupItem.menu`), and through the overflow capsule a bar folds its items into.

## Performance

- **Hardware bilinear backdrop sampling on Flutter `>=3.50.0` (#586):** Automatically enables Impeller hardware bilinear filtering (`FilterQuality.low`) on `ImageFilter.shader` and captured glass backdrops when running on Flutter `3.50+` (keeping full compatibility with Flutter `>=3.41.0` via automatic fallback). Cuts backdrop texture fetches by **75%** on clear glass, lifted tab-bar / segmented-control lenses (`12 → 3 taps/px`), and curved glass rims (`4 → 1 tap/px`), while upgrading `LensContentWarp` and `ProgressiveBlur` to smooth hardware bilinear sampling.
- **Single-pass frost for `GlassStyle.ios26` and large iOS 27 cards (`h >= 160 pt`) (#586):** Removes odd-row clip tessellation and drops fragment reads from `36 → 1` tap/px on flat interiors (1–4 on curved bevels) across all iOS 26 surfaces and large iOS 27 cards, while keeping small and medium iOS 27 controls (`h <= 64 pt`) and explicit caller overrides untouched.
- **Tighter iOS 27 frost kernels on small & medium controls (#586):** Replaces the 27/33-tap 5-row ghost blur kernels with 4-row Voronoi-weighted disks (**16 taps** at 2× DPR, **20 taps** at 3× DPR — **40% fewer texture reads** at 3× with `< 0.35/255` mean RGB difference).
- **Zero-VRAM analytical Light-mode drop shadows (#586):** Single uniform-radius glass surfaces (`GlassContainer.card`, buttons, bars, dialogs, menus, popovers) now render Light-mode drop shadows via Impeller's analytical rounded-rect blur clipped outside the glass shape — eliminating per-card `saveLayer` blur passes and baked shadow textures (cutting Light-mode scrolling VRAM by **~170–213 MB** to match Dark mode). Multi-shape blended metaballs and asymmetric sheets keep exact geometry-matte shadows.
- **Zero-repaint scrolling hoisted lists & off-screen culling (#586):** Moving surfaces inside `GlassBackdropGroup.hoisted` now sync Pass-1 frost in lockstep during compositing with zero post-frame repaints, detach off-screen `ListView` `cacheExtent` frost layers until re-entry, eliminate full-group repaint storms as list cards mount or unmount, and skip matte/shadow/backdrop work for far off-screen surfaces (`> 96 pt` outside clipping viewports).
- **Measured on physical iPhone 16 Pro (120 Hz ProMotion, `flutter drive --profile`) (#586):**
  - **Scrolling hoisted card lists (`GlassBackdropGroup.hoisted`):** **-84%** raster and **-77%** GPU on iOS 27 (`16.5 → 2.7 ms` light, `15.7 → 2.5 ms` dark, **462/437 → 0 missed frames**, 120 Hz locked); **-73% to -74%** raster on iOS 26 (**142/179 → 0 missed frames**, 120 Hz locked).
  - **Unhoisted glass card lists:** **-30% to -64%** raster (`24.5 → 8.9 ms` large Light iOS 27, `20.0 → 9.6 ms` large Dark iOS 27), dropping Light-mode missed 60 Hz frames from **636–723 → 0** and Dark-mode from **659–757 → 0–2**.
  - **Light-mode GPU memory (VRAM):** **-49% to -51%** (**171–213.5 MB saved**) on scrolling card lists (`347–418 MB → 172–208 MB`), matching Dark mode.

Thanks to [@VinsonGuo](https://github.com/VinsonGuo) (#580) for the contribution.

# 1.24.0

## Features

- **Native iOS 26 / 27 lifted lens optics on `GlassSegmentedControl` & `GlassSegmentedControl.scrollable` (`indicatorLens`, `IndicatorLensOptics.segmentedControl`) (#579):** Extends the two-layer `LensContentWarp` + native backdrop warp pipeline (`#541`, `#556`) to fixed horizontal, fixed vertical (`Axis.vertical`), RTL, and `.scrollable` `GlassSegmentedControl`. Calibrated directly against a live iOS 27.0 `UISegmentedControl` (`132 × 44 pt` lifted `_UILiquidLensViewLargeVariantSpec`), keeping the same content warp (`-17.5 / 11.2 pt`), backdrop warp (`+9.0 / 36.0 pt`), and `0.5` ovalization as `UITabBar` while scaling the outer chromatic rim band proportionally to the `44 pt` capsule height (`aberration: 1.7`, `aberrationBand: 8.8`). Keeps interactive hit-testing, hover/focus rings, keyboard `Tab` focus, and VoiceOver semantics unclipped and single-node, with zero resting `saveLayer` passes or idle shaders; pass `indicatorLens: IndicatorLensOptics.disabled` to opt out.
- **Custom solid fill color on `GlassGroupedSection` (`color`) & dynamic Cupertino color resolution (#561, #582):** Exposes `GlassGroupedSection.color` for `GlassSurfaceStyle.solid` sections (mirroring `GlassContainer.card` and `GlassDisclosureGroup.standalone`) and resolves `CupertinoDynamicColor` overrides (such as `CupertinoColors.secondarySystemGroupedBackground`) in `resolveGlassSolidSurfaceColor` against `GlassTheme.brightnessOf`, high contrast, and `CupertinoUserInterfaceLevel` across both `CupertinoApp` and `MaterialApp` trees.
- **Configurable `GlassQuality.minimal` opacity floor (`GlassAdaptiveScopeConfig.minimalOpacity`, `GlassAdaptiveScope.minimalOpacity`) (#557, #582):** Adds an optional `0.0–1.0` minimum frosted tint opacity floor enforced across all non-`GlassBodyMode.clear` minimal surfaces in scope (including widgets with explicit per-widget `settings:`), compositing over a brightness-matched neutral base (`#1C1C1E` dark / `#F8F8F8` light) so dark-mode text never white-washes.

## Performance

- **Full-shape frost fast path for overlay platters (`frostOpacity >= 1.0`) (#583):** When a frosted surface renders at full cloud opacity (all iOS 26 / iOS 27 overlay platters — `GlassModalSheet`, `GlassDialog`, `GlassMenu`, `GlassPopover`, `GlassActionSheet`, `GlassToast`), Pass 1b skips building and GPU-tessellating the hundreds of 1-px odd-row `FrostRows` clip rectangles (`~600–1,200` rects per frame during `GlassModalSheet` drags at 3× DPR) and blurs the full shape directly, matching `liquid_glass_render.frag`'s `uFrost.x >= 1.0` fast path with zero shader edits.
- **Scoped Pass-1 / Pass-2 hoisting for iOS 27 `GlassAppBar`, `GlassNavigationShell`, and standalone bars (#583):** Under default `GlassStyle.ios27`, `GlassAppBar` now joins `GlassScaffold`'s single 2-copy hoisted `GlassBackdropGroup` at scroll offset `0` (while its scroll-under blur surface is inactive) and seamlessly isolates into a local hoisted `GlassBackdropGroup` right above `GlassAppBarScrollUnderSurface` while scrolled — without remounting child state — so app bar buttons always share 1 Pass-1 + 1 Pass-2 copy instead of paying `N` separate full-screen Impeller copies. Standalone `GlassAppBar`, `GlassTabBar`, and `GlassNavigationShell` pinned bar chrome also provision scoped local hoist slots automatically.
- **Zero-allocation render uniforms & single render-tree walk per paint (#583):** Eliminates duplicate `getTransformTo(null)` (`3× → 1×`) and `enclosingBackdropPassRect()` (`2× → 1×`) tree walks per paint in `RenderLiquidGlassLayer`, caches `ResolvedGlassFaceOptics` by `(settings, shortestSide)` on both Premium and Standard render objects, and writes all 62 render-shader float uniforms directly with zero per-frame `List<double>` or closure allocations at 120 Hz.

## Bug Fixes

- **`GlassMenu` / `GlassPopover` blurred foreground inside nested `Navigator`s under `GlassScaffold` (#576, #582):** Matches `RenderGlassBackdropGroupBoundary.backdropKey` against each member's inherited `BackdropKey` in `enclosingBackdropGroup` (and stops the walk at disabled boundaries) so `OverlayPortal` subtrees reparented across group boundaries never join or hoist Pass-1 frost into an unrelated outer `GlassScaffold`'s `GlassBackdropHoistSlot` (which paints on top of `body`), and wraps `GlassMenu` and `GlassPopover` floating overlays in `GlassBackdropGroup(enabled: false)` so popups always sample the live surface behind them.
- **Hoisted `GlassBackdropGroup` Pass-1 layer retention & single-member Pass-2 `glassKey` gating (#578, #582):** Retains hoisted Pass-1 `ClipPathLayer` subtrees across steady repaints (detaching leaf layers cleanly on inline↔hoisted mode changes) instead of discarding them with `oldLayer: null`, and gates Pass-2 shared `glassKey` binding on `hoistedCount >= 2` (repainting members when crossing `1 ↔ 2`) so a single hoisted surface does not pay an unshared full-screen keyed copy.
- **`GlassAppBar` / `GlassBackdropGroup` buttons inside `GlassModalSheet` sampling wrong vertical backdrop coordinates on Impeller (#583):** Prevents `RenderLiquidGlassLayer` from binding a keyed `BackdropKey` (Pass 1 or Pass 2) when nested inside an enclosing `BackdropFilter` or `LiquidGlassLayer` offscreen pass (`enclosingBackdropPassRect() != null`), avoiding Impeller's nested-subpass double-offset bug while preserving full Pass-1/Pass-2 hoisting on all root-pass surfaces.
- **`GlassModalSheet` corner clipping for nested `GlassAppBar` blur and glow (#543, #582):** Explicitly clips the sheet's solid fill, `GlassGlow`, and content (including nested `GlassAppBar` / `BackdropFilter` layers) with an unconditional `ClipRSuperellipse(clipBehavior: Clip.antiAlias)` (or `ClipRRect` when `platformViewBackdrop: true`) tracking the sheet's live top and bottom corner radii across detents without remounting child state or clipping outer drop shadows.
- **`GlassQuality.minimal` overlay legibility & iOS 26 / 27 frost-to-blur parity (#557, #582):** Applies a semantic minimal-quality contrast and blur floor (`>= 0.82` light / `>= 0.72` charcoal-backed dark, `>= 14 pt` blur, `>= 18 pt` on alert platters) to all text-bearing overlay platters (`GlassDialog`, `GlassConfirmationDialog`, `GlassMenu`, `GlassContextMenu`, `GlassPopover`, `GlassActionSheet`, `GlassToast`, `GlassModalSheet`) and runs `_withoutNativeMaterial` on `_FrostedFallback` so iOS 26 / 27 presets preserve frosted blur instead of dropping to `0.6 pt` blur when `GlassAdaptiveScope` degrades to `minimal`.
- **`GlassSwitch` iOS 27 lifted lens vertical pinch parity (`shaders/liquid_glass_render.frag`) (#579):** Increases compact thumb vertical pinch (`pinchPx.y` `15.5 → 29.5 pt`, preserving `15.5 pt` horizontal end-cap moat) using a separable `absCentered.y` ramp so the refracted track inside the lifted crystal lens stays straight across the capsule shoulders (eliminating inward edge curl) and matches live iOS 27.0 `UISwitchModernVisualElement` height (`~21.3 pt`).

# 1.23.0

## Features

- **CoreAnimation `glassFace` optical model, luma-bracketed tints & size-adaptive optics (`LiquidGlassSettings.sizeAdaptive`) (#559):**
  - Empirically calibrated against live iOS 27.0 (`CABackdropLayer` / `glassBackground` archive on iPhone 18 Pro, `h = 30–160 pt`) and iOS 26.5 CoreAnimation face laws.
  - Adds `uFace` and `uFaceExtra` to `liquid_glass_render.frag` (and mirrors `uFace` into `lightweight_glass.frag` for Web/Skia/Desktop `GlassQuality.standard`), applying CoreAnimation's luminance range mapping, SDR max-luma ceiling applied prior to face fill mixing so light-mode text and card edges are never flat-clipped (including iOS 27 dark mode's exact `0.60 → 0.35` cap across `64–104 pt`), perimeter edge bleed for large platters (`h > 64 pt`), compact-pill bevel scaling (`h < 44 pt`), large-platter drop-shadow attenuation (`1.0 → 0.55` across `64–160 pt`), live-calibrated iOS 27 blur-fill frost (`frost: 8.0`, `frostOpacity: 0.50` light / `0.65` dark on controls `≤ 64 pt` with CoreAnimation directional Lighten `0.90` / Darken `0.75` `blurFill` blending so dark text on light cards stays ghostly while colorful cards and bright rim refractions shine vividly, ramping smoothly to `0.88` on large platters `≥ 160 pt` while preserving `1.0` on overlay platters), and quantized `0.5 pt` frost scaling on standalone large iOS 26 surfaces (keeping iOS 27 and shared `GlassBackdropGroup` frost sigma constant to preserve Impeller's single-pass blur cache). Resolves both washed-out dark-mode glass over bright backdrops and overly opaque light-mode tab bar frost across `GlassStyle.ios26` and `GlassStyle.ios27`.
  - Adds luma-bracketed chromatic tinting (`applyGlassColorBracketed` in `render.glsl`), preventing saturated glass tints from clipping toward cyan/yellow over bright highlights while preserving `GlassBodyMode.clear` and custom/classic settings bit-for-bit.
- **Clear glass presets (`LiquidGlassSettings.ios26Clear`, `ios27Clear`, `clear(context)`) (#559):** Adds `UIGlassEffect.Style.clear` presets calibrated directly to iOS 26.5 (`blur: 1.8`, no frost veil or shadow) and live iOS 27.0 (`blur: 0.75`, `saturation: 1.06`, deep paraxial edge refraction, zero drop shadow).
- **Scoped 2-read hoisted `GlassBackdropGroup` (`GlassBackdropGroup.hoisted`, `GlassBackdropHoistSlot`) (#559):** Adds a tree-scoped Pass-1 frost hoist slot (automatically wired into `GlassScaffold` between body content and floating chrome, and directly available via `GlassBackdropGroup.hoisted(backdrop:, overlay:)`) plus a shared Pass-2 `glassKey` on `RenderGlassBackdropGroupBoundary`. Non-overlapping glass layers with pure translation hoist Pass 1 blur/frost into one shared container (1 framebuffer copy) and share `glassKey` on Pass 2 (1 framebuffer copy), reducing an entire screen of `N` glass surfaces from `N + 1` full-screen copies to `2` with zero global static registries (measured `-31.3%` Dark raster time and `-21.0%` CPU load on physical iPhone 16 Pro at 120 Hz).
- **Order-independent `O(N)` 2-nearest normal-weighted SDF metaball union & CoreAnimation corner gradients (`sdf.glsl`, `liquid_glass_geometry_blended.frag`) (#559):** Upgrades cached multi-shape geometry blending to track the two closest shapes and their analytical outward normals in a single literal-indexed `O(N)` pass, weighting smooth union by `0.5 * (1 - dot(n1, n2))` so facing edges form silky metaball necks while parallel edges stay bulge-free, and clamping saddle-point gradient divisors for seam-free neck refraction. Single native frosted platters additionally compute their cached surface normal from CoreAnimation's rounder `5/3 × r` box blended with `gradientOvalization = 0.5` above `66 pt` (`0` extra per-frame GPU cost).
- **Control-level `enabled` on `GlassSegmentedControl` & `GlassSegmentedControl.scrollable` (#559):** Adds `bool enabled = true` blocking taps, drags, scrolling, and keyboard activation while dimming the resting control to 50% opacity.
- **Lifecycle-aware & optional frame-driven sampling on `GlassContentAwareScope` (`sampleOnFrame`) (#559):** Pauses sampling automatically when the app leaves `AppLifecycleState.resumed`, adds opt-in `sampleOnFrame: true` (throttled persistent frame callback with zero idle timers for video/carousels), and composites premultiplied alpha accurately over `backgroundColor` in `computeVerdict`.
- **`GlassListTile` checked radio semantics (`GlassListTile.semanticsChecked`) (#563):** Reports a tappable row as a checked or unchecked item of a mutually exclusive group, in place of the button role, without changing visuals, so a checkmark list tells VoiceOver on macOS which row is chosen (`AXRadioButton`, `AXValue` 1 or 0). macOS gives the button role precedence over radio button and reports no selected state, so a selected flag around the row did not reach VoiceOver there. On iOS and macOS the checked row is also reported as selected, as Flutter's radio buttons are. `null` (the default) keeps the button.
- **`GlassSlider.semanticFormatterCallback` (#568):** Formats the value a screen reader announces, and the values an increment or decrement reaches, as Material's `Slider.semanticFormatterCallback` does. The value was always a percentage of the range, so a 0.5x to 2x speed slider at 1x read "33%". `null` (the default) keeps the percentage.
- **`GlassToggle.button` as one option of a mutually exclusive set (`semanticsInMutuallyExclusiveGroup`) & `GlassButton.isChecked` (#571):** A toggle that is one of a set where exactly one is on, such as a choice chip, reads as a radio button of a mutually exclusive group, checked or not, in place of a switch, without changing visuals. iOS reads a toggled node outside such a group as a switch, which says nothing of the other options, and macOS read no state at all (see below). On iOS and macOS the checked toggle is also reported as selected, as Flutter's radio buttons are, since iOS reads a radio button's selected trait rather than its checked state. `false` (the default) keeps the switch. `GlassButton.isChecked` carries the radio state for any button.
- **`GlassToggle.button` label direction (`textDirection`) (#571):** Gives the label its own direction, such as right-to-left for a name the user typed in Arabic or Hebrew in a left-to-right app, on screen and for screen readers. The icon and the padding keep the ambient direction. `null` (the default) keeps the ambient `Directionality`.

## Changes

- **Native iOS 26 / iOS 27 default control metrics (#575):**
  - `GlassSwitch` defaults to `width: 63.0, height: 28.0` (was `58.0 × 26.0`), matching native `UISwitch` dimensions and its calibrated lifted-lens geometry.
  - `GlassTabBar.bottom`, `.searchable`, and `.minimizable` default to `barHeight: 62.0` (was `64.0`) and `horizontalPadding: 21.0` (was `20.0`), `GlassTabBarExtraButton` defaults to `size: 62.0`, and the selected tab icon and label tint with `CupertinoTheme.of(context).primaryColor` under `GlassStyle.ios26` / `GlassStyle.ios27` (matching native `UITabBar`; `GlassStyle.classic` and explicit `selectedIconColor` / `selectedLabelColor` overrides are unchanged).
  - `GlassMenu` (and menu-backed `GlassPullDownButton`, `GlassButtonGroup`, `GlassBarItem.menu`, and `GlassTabBarExtraButton.menu`) defaults to `menuWidth: 250.0` (was `200.0`), matching native `UIMenu`.
  - `GlassModalSheet` defaults to `halfSize: 0.525` (was `0.45`), matching live iOS 26 / iOS 27 floating `.medium` sheet height (~52.5% of screen height on Face ID iPhones) while keeping `showDragIndicator: true`, and `GlassModalSheet.show` uses brightness-aware barrier scrims (`0x2B000000` light / `0x6D000000` dark) under `GlassStyle.ios26` / `GlassStyle.ios27` matching UIKit's dark-mode sheet dimming.
- **`GlassSwitch` has no English default name (#564):** Without `semanticLabel` the switch no longer names itself "Switch". VoiceOver and TalkBack already announce it as a switch, so the fallback was read twice ("Switch, switch button") and never localized. A switch with no label of its own takes its name from what surrounds it: `MergeSemantics` around a `GlassListTile` (without `onTap`) with a trailing `GlassSwitch` reads as one switch named by the tile's title.
- **`GlassSlider` has no English default name (#568):** Without `label` the slider no longer names itself "Slider". It was English in every language, and VoiceOver and TalkBack already announce the role ("adjustable"). A slider with no label now reads like a `UISlider` or SwiftUI `Slider` without one: its value and its role. `label` is documented as the screen reader name it is.
- **`GlassToggle.button` label wraps (#571):** A label wider than the space the toggle gets now wraps onto more lines, centred, and the capsule grows to fit, as a SwiftUI button's label does; before, it was cut to one line with an ellipsis, so at large accessibility text sizes a label such as "Recently Added" read "Recently Ad…". A label that fits, and a toggle in an unbounded horizontal scroll view, stay on one line. A toggle with an explicit `height` keeps one line with an ellipsis.

## Bug Fixes

- **`GlassModalSheet` exact spring-settle on detent snaps (#575):** Passes `snapToEnd: true` to `SpringSimulation` in detent snaps so overdamped springs settle to the exact detent coordinate (`progress == 1.0`) rather than parking slightly short within simulation tolerance.
- **`GlassScaffold` native `GlassTabBar` bottom scroll edge parity (#559):** Suppresses the automatic opaque soft `bottomEdgeFade` behind `GlassTabBar` under `GlassStyle.ios26` and `GlassStyle.ios27` (matching native `UITabBar` where scrolling cards pass at full colour and contrast through the floating glass bar and its rim refractions). Explicit `bottomEdgeFade: true`, non-soft `edgeStyle` (`.blur` / `.hard`), custom `bottomEdgeFadeExtent`, non-tab bottom bars (`GlassToolbar`), and `GlassStyle.classic` remain unchanged.
- **Untinted `GlassButton(style: GlassButtonStyle.prominent)` & `GlassIconButton(style: GlassButtonStyle.prominent)` (#559):** In glass mode, enabled untinted prominent buttons now default to `CupertinoTheme.of(context).primaryColor` with Rec. 709 luminance-contrasted foregrounds (eliminating illegible white-on-white light-mode pills), and disabled prominent buttons revert to neutral glass pills with dimmed foregrounds (matching `GlassBarItemStyle.prominent`, `GlassToggle.button`, and UIKit).
- **Disabled `GlassSlider` thumb & track dimming (#559):** `GlassSlider(onChanged: null)` now dims its resting thumb and track to 50% opacity (matching native disabled `UISlider`).
- **`GlassMenu` mid-screen horizontal auto-centering (#559):** Centers menus horizontally on their trigger whenever neither left-edge nor right-edge alignment fits inside the viewport, before applying safe-area clamping.
- **`GlassDisclosureGroup` header text at large text sizes (#566):** The default header cut its title and subtitle to one line each with an ellipsis, so at large accessibility text sizes they read "Advanced…" / "Rarely neede…". They now wrap, as a SwiftUI `DisclosureGroup` label and `GlassListTile` do. A `title` or `subtitle` `Text` with its own `maxLines` and `overflow` still applies them.
- **`GlassDisclosureGroup` header on iOS VoiceOver and from the keyboard (#567):** iOS VoiceOver reads no `expanded` flag, so the header read "button" whether the group was open or closed; on iOS it now carries the state as its value, in the app's language (`CupertinoLocalizations`' "Collapsed" / "Expanded", the words `CupertinoExpansionTile` puts in its hint; as a value they are read right after the title, and also with VoiceOver's hints turned off). macOS and Android keep reading the expanded flag. The default header is now a focusable control: Tab stops on it, it shows the pressed highlight while focused, and Space or Enter opens and closes the group (calling `onExpansionChanged`). The rows of a closed group, which stay built at zero height, no longer take keyboard focus, so Tab no longer stops on rows that cannot be seen and Space or Enter no longer activates them.
- **`GlassSwitch` reads as a switch on macOS (#564):** The switch's semantics node was also a button, and macOS gives `button` its role before the switch role and then reports no on/off state, so VoiceOver on the Mac read "button" whether the switch was on or off. It is now a switch only (`AXSwitch` with `AXValue` 1 or 0); iOS and Android read it as before.
- **`GlassSwitch` 44 pt tap target (#565):** The default 63 x 28 pt switch reported its semantics node, and took touches, only over its track, under the 44 x 44 pt minimum (`iOSTapTargetGuideline`) that VoiceOver, Voice Control, Switch Control and fingers rely on. Its semantics node is now at least 44 x 44 pt everywhere, centred on the track, without changing its layout size, its look or its focus ring. Its touch area extends to 44 pt only as far as the parent's bounds allow, because a hit test stops at the parent: a parent that is already 44 pt tall gives the full area, and one no taller than the track, such as the row a `GlassListTile` puts its trailing widget in, gives none beyond it. A touch or drag that starts beside the track works as one on it does, and the corners beside the round track ends now take touches too. A switch of 44 pt or more keeps its own size as its target.
- **`GlassSlider` change callbacks for screen-reader adjustments and the end of a drag (#569):** A VoiceOver or TalkBack increment or decrement called `onChanged` only, so an app that saves the value in `onChangeEnd` lost every change made with a screen reader; it now reports `onChangeStart`, `onChanged` and `onChangeEnd`, as Flutter's `Slider` does. `onChangeEnd` at the end of a drag reported the value from the slider's last build, not the drag's last value, when the last move and the lift arrived with no frame in between; it now reports the last value `onChanged` reported.
- **`GlassSlider` arrow keys (#570):** A focused slider took keyboard focus but ignored the arrow keys, so it could not be moved from a hardware keyboard (a Mac, an iPad with a keyboard, Full Keyboard Access). Up and the trailing arrow (Right, or Left in a right-to-left layout) now increase it by one step, Down and the leading arrow decrease it, and each press reports `onChangeStart`, `onChanged` and `onChangeEnd`, as Flutter's `Slider` does. The step is the one a screen reader uses: one division, or a tenth of the range. Under `NavigationMode.directional` only Left and Right adjust it, and Up and Down still move focus.
- **`GlassToggle.button` and `GlassButton(isToggled:)` read their on/off state on macOS (#571):** The toggle's semantics node was also a button, and macOS gives `button` its role before the switch role and then reports no on/off state, so VoiceOver on the Mac read "button" whether the toggle was on or off. A toggled button now reads as a switch with its state on every platform; iOS and Android already read it as a switch, so nothing changes there.
- **`GlassToggle.button` 44 pt tap target (#571):** The 34 pt capsule (and a narrow one, such as a one-letter weekday, under 44 pt wide) reported its semantics node, and took touches, only over itself, under the 44 x 44 pt minimum (`iOSTapTargetGuideline`) that VoiceOver, Voice Control, Switch Control and fingers rely on. Its semantics node is now at least 44 x 44 pt, centred on the capsule, without changing its layout size or its look. Its touch area extends to 44 pt only as far as the parent's bounds allow, because a hit test stops at the parent: a toggle in a row no taller than the capsule takes touches only over the capsule's height. A toggle of 44 pt or more keeps its own size as its target.
- **Searchable and minimizable tab bar press lift after dispose (#573):** A pointer up or cancel that arrives after a pill's `PressAmbientLift` has left the tree (for example when the press swaps the pill out or pops the route) no longer throws `AnimationController.reverse() called after AnimationController.dispose()` (in release builds, `Null check operator used on a null value` from `AnimationController.stop`). The press `Listener` stays in the pointer-down hit test path, so its callbacks now check `mounted` before driving the lift, as `GlassTextField` does since #549.
- **`GlassModalSheet`, `GlassSheet`, and `GlassSegmentedControl` pointer callbacks after dispose:** Guards raw `Listener` callbacks with `mounted` checks so pointer move, up, or cancel events arriving after unmount never drive a disposed `AnimationController` or call `setState()` after dispose.
- **`GlassLargeTitle` and `GlassAppBar` titles for screen readers (#574):** The large title was plain text, so VoiceOver's headings rotor could not find the page's title, and the bar title's `header` flag reached macOS but not iOS, which gives the header trait only to a node with a heading level. Both are now level-1 headings (`header` with `headingLevel: 1`), on every `GlassAppBar` title. With a `largeTitleController`, both titles were also in the semantics tree from halfway through the collapse on, and the large title stayed there after it had faded out behind the bar, so VoiceOver read the title twice and stopped on one that could not be seen. Exactly one is read now: the large title until the bar title starts to fade in, halfway through the collapse, and the bar title from then on. Nothing changes on screen.
- **Standard glass on the first screen without an awaited `initialize()` (#572):** A `LightweightLiquidGlass` surface built before the lightweight shader program had loaded painted the shader-less fallback, a flat wash of its `glassColor`, and kept it until something unrelated rebuilt it. On native platforms, in an app that starts `LiquidGlassWidgets.initialize()` without awaiting it, or never calls it, every Standard-quality surface on the first screen lost its blur and rim, and a selected `GlassToggle.button` or other prominent tinted button read as untinted glass (in dark mode, a dark fill behind dark text). The surface now rebuilds once the shared shader exists. `LightweightLiquidGlass.preWarm()` and `GlassEffect.preWarm()` now return the load in flight to a caller that comes during the load, so every surface mounted in the same frame waits for it; before, a second `GlassEffect` (such as a second `GlassSwitch` thumb) returned at once and never took the shader.
- **iOS 27.2 light-mode rim outline contrast on white and near-white backdrops (#562):** Raises `rimShadeEnds` on `LiquidGlassSettings.ios27Light` and `GlassThemeSettings.ios27Light` from `0.2` to `0.3`, changes the surface hairline angular falloff from `cos^3.5` to `cos²` in `liquid_glass_render.frag` (preserving `cos^3.5` for `isClearIndicator`) and `lightweight_glass.frag`, and sharpens the Standard-path light-mode edge anti-aliasing, half-point hairline (`shadeWeight: 0.314`), and additive `nativeRimLight` so light glass controls keep crisp separation over white and near-white backdrops.

## Documentation

- **Added `docs/IOS26_27_OPTICS_SPEC.md` and refreshed `docs/ROADMAP.md` (#575):** Documents the CoreAnimation-calibrated optical architecture, GPU/shader invariants, and planned post-`1.23.0` parity specifications.

Thanks to [@Hamdym12](https://github.com/Hamdym12) (#562), [@imariman](https://github.com/imariman) (#563–#572, #574), and [@fryette](https://github.com/fryette) (#573) for their contributions.

# 1.22.0

## Features

- **`GlassBadge` solid surface style (`surfaceStyle`) (#554):** Adds `surfaceStyle` to `GlassBadge` and `GlassBadge.dot`. When `GlassSurfaceStyle.solid` is set explicitly or inherited from an ancestor `InheritedGlassSurfaceStyle` (such as a solid card, grouped section, or solid `GlassModalSheet`), badges render as crisp flat iOS notification pills or status dots with zero `AdaptiveLiquidGlassLayer` / shader overhead, resolving `CupertinoDynamicColor` values against `GlassTheme.brightnessOf` and `MediaQuery.maybeHighContrastOf`.
- **`GlassToggle.button` (`Toggle(.button)`) & `GlassButton.isToggled` (#545):** Adds `GlassToggle.button`, the native iOS 26/27 Liquid Glass capsule toggle button mirroring SwiftUI's `Toggle(...).toggleStyle(.button)` (calibrated against iOS 27.2 Simulator: 34 pt compact pill height, 44 pt icon-only min width, clear refractive glass when off → prominent tinted glass when on with automatic Rec. 709 luminance contrast, muted neutral glass pill when disabled-on, haptic selection click, keyboard Space/Enter activation, single-node `toggled` semantics, and automatic `GlassSurfaceStyle.solid` inheritance via `InheritedGlassSurfaceStyle`). Also adds `bool? isToggled` to `GlassButton` and `GlassButton.custom` forwarding toggle semantics to `GlassFocusRegion`.
- **iOS 26/27 confirmation dialog (`showGlassConfirmationDialog`, `GlassConfirmationDialogAction`) (#542):** Mirrors SwiftUI's `.confirmationDialog()` and UIKit's `UIAlertController(preferredStyle: .actionSheet)` calibrated against iOS 27.2. When anchored to a source control via `morphFrom` (`GlassMorphTrigger`) or `morphFromRect`, liquid-morphs into a `240 pt` floating Liquid Glass popover platter with a clear dismiss barrier (omitting Cancel by default, auto-flipping/clamping inside safe areas, and retracting back with trigger recoil on dismiss); when unanchored, presents the `320 pt` centered platter with stacked `48 pt` capsule actions and a Cancel button by default. Supports destructive, prominent primary (`Return`-key activation), custom `tintColor` / `foregroundColor`, disabled (`onPressed: null`), and `dismissOnPress` actions with live theme and brightness updates.
- **`GlassModalSheet` surface style (`surfaceStyle`) (#544):** Adds `surfaceStyle` to `GlassModalSheet`, `GlassModalSheetScaffold`, and `GlassModalSheet.show`. `GlassSurfaceStyle.solid` makes the sheet opaque at every detent and at every moment: while it is dragged, slides in or out, or resizes as a `GlassSheetDetent.fitted` sheet. With `morphFrom`, the droplet starts as glass and the opaque fill fades in as it grows, as for a large sheet. It is filled with `expandedColor` / `expandedDarkColor` (default `#F2F2F7` light, white in `GlassStyle.classic`, `#1C1C1E` dark), its glass effects are set to zero under the fill, so the premium renderer skips its glass pass, and it publishes `GlassSurfaceStyle.solid` to its content so nested buttons, chips, and inputs render solid. The default, `GlassSurfaceStyle.glass`, keeps today's glass that turns opaque toward the large detent.
- **`GlassModalSheet` resistance below the smallest detent (`minDetentResistance`) (#553):** Adds `minDetentResistance` to `GlassModalSheet`, `GlassModalSheetScaffold`, and `GlassModalSheet.show`. `null` (the default) keeps today's behaviour, where `resistance` applies on both sides. `0` stops a downward drag at the smallest detent, so a `GlassSheetMode.persistent` sheet used as always-visible chrome can no longer be pulled under the screen edge. Resistance above the largest detent is unaffected.
- **Native iOS 26 / 27 tab-bar lens optics for `GlassTabBar.bottom`, `.inline`, `.searchable`, and `.minimizable` (`indicatorLens`, `IndicatorLensOptics`) (#541, #556):** While the lens is lifted it now bends what is under it the way `UITabBar`'s `_UILiquidLensView` does, with values read from UIKit (the archived lens layer tree, and its displacement maps rendered over a position-encoded ramp). The selected items, each magnified on its own centre, are drawn inside the lens through a warp of their own (`lens_content_warp.frag`), so an icon or label crossing the rim folds back into a mirrored, compressed band while preserving the unbroken 360° outer glass hairline. The bar and the page behind the lens get a separate, gentler outward warp clamped cleanly to the capsule silhouette, and the glass splits red from blue across the outer 14 pt into smooth spectral fringes (keeping dark-mode fringes translucent over colourful backdrops). Needs Impeller and `GlassQuality.premium`; elsewhere the lens keeps its single-pass refraction. Every value is tunable through `IndicatorLensOptics`, and `IndicatorLensOptics.disabled` opts out.

## Changes

- **`GlassTabBar.magnification` defaults to `1.16` (#541)** (was `1.15`), the scale UIKit gives every selected item while the lens is lifted.

## Bug Fixes

- **Disabled `GlassButton` Impeller Metal glass preservation (#545):** In `GlassSurfaceStyle.glass` mode, disabled buttons now dim only their interior content (`Opacity(opacity: 0.5)`) inside `AdaptiveGlass` rather than wrapping the glass shader in an ancestor `Opacity` `saveLayer`, preventing disabled glass buttons and toggles from losing their refractive pill surface on Impeller Metal.
- **`GlassTextField` press callbacks after dispose (#549):** A pointer up or cancel that arrives after the field has left the tree (for example when the press itself pops the route or swaps the field out) no longer throws `setState() called after dispose()`. The press `Listener` stays in the pointer-down hit test path, so its callbacks now check `mounted` before updating the press-scale state.
- **`GlassModalSheet` persistent sheet dipping below its smallest detent on a fast fling (#550):** In `GlassSheetMode.persistent` the snap spring is now clamped at the smallest detent, so a hard downward fling no longer carries the sheet below it (and, flung hard enough, below the screen edge) before settling. A release from a rubber-band drag below the detent still springs back as before; `GlassSheetMode.dismissible` sheets are unchanged.
- **`GlassSwitch` under Reduce Motion (#551):** With `GlassAccessibilityData.reduceMotion` (system Reduce Motion, or a `GlassAccessibilityScope` override) the switch no longer plays its 380 ms thumb travel, press bloom, or overshoot settle. Taps, drags, cancelled drags, and external `value` changes all land on the next frame; value reporting, the disabled state, and semantics are unchanged. Previously the flag only suppressed haptics.
- **`GlassTabBar` badge halo cut at the track edge (#552):** A `GlassBadge` on a tab paints a soft halo that reaches past the top of the tab track, and the lens masks sliced it in a straight line. The inverse `JellyClipper` mask now extends past the track (it only has to cut the lens out), and the unselected icon layer no longer uses a `saveLayer` while the lens moves, since that layer is bounded by the track and cropped the overflow again. The lens side keeps its existing clip.
- **Native lens rim optics, single-pass fallback flicker, and GPU pass efficiency (#556):** Hardened `lens_content_warp.frag` and `liquid_glass_render.frag` to eliminate bottom-rim glyph ghosting, curved-corner unselected-glyph bleed, dark-mode opaque grey halos, and single-pass `isBarIndicator` light/dark probe flickering over bright artwork; eliminated a redundant offscreen `saveLayer` during active 120 Hz drags (`Clip.none` while warping), resting `1/255` overdraw, and idle inner-shadow mounting while cutting shader SDF evaluations and texture fetches.

## Deprecations

- **`showGlassActionSheet` (`GlassActionSheetAction`, `GlassActionSheetStyle`) is deprecated in favour of `showGlassConfirmationDialog` (#542):** Legacy action sheet APIs remain functional in `1.x` and will be removed in `2.0.0`.
- **`GlassChip` (#545):** Marked `@Deprecated` in favour of `GlassToggle.button` (for selectable/filter toggles) and capsule-shaped `GlassButton.custom` (for pill actions). Will be removed in `2.0.0`.
- **`GlassSheet` (#545):** Marked `@Deprecated` in favour of `GlassModalSheet` (`GlassModalSheet.show` with `GlassSheetMode.dismissible` or `GlassSheetMode.persistent`). Extracted `GlassInteractionSilence` into its own non-deprecated shared widget (`lib/widgets/shared/glass_interaction_silence.dart`, exported from `liquid_glass_widgets.dart` and re-exported from `glass_sheet.dart` with zero breaking changes). Will be removed in `2.0.0`.

## Documentation

- **Refreshed `docs/PLATFORM_SUPPORT.md` (#546):** Updated platform matrices, all 6 fragment shaders, Flutter 3.50 desktop Impeller defaults, `GlassStyle`, `GlassSurfaceStyle.solid`, `PlatformViewGlassMode.passthrough`, and shader compatibility rules.

Thanks to [@Hamdym12](https://github.com/Hamdym12) (#541), [@ahey](https://github.com/ahey) (#544), and [@NAVEGA-APP](https://github.com/NAVEGA-APP) (#549–#553) for their contributions.

# 1.21.0

## Features

- **`GlassAppBar` iOS 27 scroll-under blur surface (`GlassAppBarSurfaceStyle`) (#534, #539):** Adds `surfaceStyle` (`automatic`, `transparent`, `fullBlur`), `automaticSurfaceVisibility`, `surfaceAppearanceExtent`, `backdropBlurSigma`, `backdropTint`, `bottomBorder`, and `notificationPredicate` to `GlassAppBar` and `GlassAppBar.pinned`. Under `GlassStyle.ios27`, `automatic` (default) stays transparent at scroll offset `0` and fades in a full-width blurred bar with a 1 px hairline bottom border as content scrolls behind it — coordinating automatically with `GlassScaffold` and respecting Reduce Transparency (`GlassStyle.ios26` and `GlassStyle.classic` remain transparent). Pass `surfaceStyle: GlassAppBarSurfaceStyle.transparent` (or use `const GlassThemeData.ios26()`) to keep the iOS 26 borderless bar on `ios27`.
- **`GlassDialogAction` prominent primary styling, `tintColor`, `foregroundColor`, and Return-key activation (#536, #538):** On `GlassStyle.ios27` and `GlassStyle.ios26`, enabled non-destructive `isPrimary: true` actions now fill with `tintColor ?? CupertinoTheme.of(context).primaryColor` (bridging Material `colorScheme.primary` automatically), auto-contrasted white/black text, native press/hover feedback, and hardware `Return`/`Enter` activation when a single primary action is present. Adds optional `tintColor` and `foregroundColor` (supporting `CupertinoDynamicColor`) across all `GlassStyle` presets, reverting disabled actions to the neutral capsule and keeping destructive primary actions neutral with Semibold red text.
- **`GlassBarItem.text` and `GlassBarItemStyle.prominent` (#535):** Adds text-label pinned bar items (`GlassBarItem.text`) and `GlassBarItemStyle.prominent` across all `GlassBarItem` factories, flooding enabled prominent capsules with `tintColor ?? CupertinoTheme.of(context).primaryColor` and auto-contrasted foregrounds, reverting disabled items to neutral glass, and smoothly morphing plain ↔ prominent capsules across route transitions.
- **Content-fitted modal sheets (`GlassSheetDetent.fitted`) (#528):** Pass `detents: const {GlassSheetDetent.fitted}` to `GlassModalSheet`, `GlassModalSheetScaffold`, or `GlassModalSheet.show` for a dismissible sheet whose height dynamically follows its content (capped at `fullSize`), preserving frame stability through drags, springs, slides, morphs, and iPhone Duo vertical bar alignment. Reports `GlassSheetState.half` internally so existing `onStateChanged` handlers and sheets are unchanged.

## Bug Fixes

- **`showGlassDatePicker` desktop/iPad width (`maxWidth`), header accent, and narrow-viewport layout (#537):** Caps modal picker width to `400` px by default on wide viewports (`maxWidth: null` to opt out), tints header `Cancel`/`Done` actions with `tintColor` / `primaryColor`, and fixes narrow-viewport `RenderFlex` overflows in `GlassDatePicker.compact` and `.graphical`.
- **Live theme & brightness updates in open modals (#529, #532):** Captures only subtree-local `GlassTheme` / `CupertinoTheme` overrides below the target `Navigator` / `Overlay`, keeps open modal brightness synced live with `GlassTheme.brightnessOf`, and makes `GlassTheme` an `InheritedTheme` so Flutter's own `showDialog` preserves overrides.
- **`GlassPopover` reopen after close (#533):** Resets `GlassMorphController` when an intrinsic-height `GlassPopover` finishes closing so subsequent opens are never blocked.

Thanks to [@ahey](https://github.com/ahey) (#528) and [@yohom](https://github.com/yohom) (#533) for their contributions, and to [@yuanzhihong1](https://github.com/yuanzhihong1) (#534, #536) for the detailed feature proposals.

# 1.20.0

## Features

- **Native iOS 26 / 27 selection jelly for `GlassTabBar` and `GlassSegmentedControl` (`indicatorJelly`, `IndicatorJellyPhysics`) (#523, #530):** The indicator now moves like the native `UITabBar` lens instead of squashing into a tall, narrow blob. On a tap the edge facing the destination is pulled ahead while the lens thins; on landing the pill squishes from the trailing side (≈0.95× after one tab, ≈0.8× after four), bulges, and settles in ≈0.75 s without a rebound while preserving native outer edge overhang. During drags an acceleration-driven oscillator fitted to `_UILiquidLensView` stretches on speed-up, relaxes at steady speed, and bulges vertically on deceleration or direction reversal while keeping the top/bottom refractive pinch intact. The resting pill and the selected-icon mask follow the same shape. Every value is tunable through `IndicatorJellyPhysics`, and `IndicatorJellyPhysics.disabled` keeps the classic squash.
- **`GlassThemeData.minimal(...)` convenience constructor (#517 follow-up):** Adds `const GlassThemeData.minimal({style, interaction, brightness})` pairing `GlassThemeVariant.minimalLight` and `GlassThemeVariant.minimalDark` for shader-free `GlassQuality.minimal` theming across light and dark modes (matching `.ios27()`, `.ios26()`, and `.classic()`).

## Bug Fixes

- **`GlassModalSheet` under a `MediaQuery` that isn't the window's size (#525, #526):** The sheet now measures its detents, progress, snap targets and expand-first scroll gate against the `MediaQuery` height it rests by, and converts drags into its own layout pixels. Where the two differed — one side of a half-folded display presented by `show()`, or a page laid out at one width and scaled to the screen — the sheet rested by one height and judged itself by the other: a two-detent sheet at full couldn't scroll its content, a resting half-only sheet with a pixel `halfSize` couldn't either, and drags rubber-banded or fell behind the finger.
- **`GlassMenu` & morph overlays settling after slow frames (#522):** Advance `GlassMorphController.phaseElapsedSeconds` to its settled state when `AnimationController` stops on a slow frame (such as cold shader compilation with `GlassWarmUpMode.never`), preventing `GlassMenu` from getting stuck as a blurred round bubble with hidden rows.
- **Premium glass morphs (#520):** Refresh the backdrop clip when the glass shape changes without a layout change, preventing a second contour at the frosted corners of an expanded `GlassMenu`.
- **`GlassQuality.standard` morph overlays on Impeller:** Gate `LiquidGlassBlendGroup` creation in `GlassModalSheet`, `GlassMenu`, and `GlassPopover` morph overlays strictly on `GlassQuality.premium`, preventing missing-`InheritedGeometryRenderLink` assertions when morphing with `GlassQuality.standard` on Impeller.
- **`GlassModalSheet` morphed close-origin after detent change (#507 follow-up):** When a `morphFrom` sheet opened at `half` is dragged to `full` or `peek` and dismissed at rest (barrier tap, close button, or `Navigator.pop`), frame 1 of the closing droplet morph now starts from the sheet's live resting detent (matching its active margins, bottom offset, corner radii, and fill) instead of snapping back to the initial `restingState`.

## Performance

- **Scrolling & bar chrome (`GlassScaffold`, `GlassTabBar`, `GlassAppBar`, `GlassToolbar`, `GlassScrollEdgeEffect`):** Shares backdrop reads across top and bottom bar chrome and progressive blur strips, removes idle `saveLayer` clipping from resting `GlassTabBar` indicators, and caches scroll-edge mask strips to reduce per-frame compositor passes while scrolling.
- **Sheets & menus (`GlassModalSheet`, `GlassMenu`, `GlassContextMenu`):** Pre-builds sheet content outside drag animations, removes unused fade masks and per-item `Opacity` layers during menu morphs, and unmounts `GlassContextMenu`'s offstage measurement pass after layout — reducing UI rebuilds and offscreen passes during drags and open/close transitions.
- **Shaders & GPU workload:** Reduces texture fetches and shader ALU work across the glass, indicator, geometry, and progressive blur shaders (skipping frost sampling on outer hairlines, using isotropic frost kernels and hardware filtering where safe, and taking a single-tap path across flat interiors) while preserving visual fidelity.
- **Memory, readbacks & idle overhead:** Avoids duplicate geometry matte allocations on standalone `useOwnLayer` surfaces, tightens shadow clip bounds, crops `GlassContentAwareScope` luminance reads to control bounds instead of full-screen snapshots, skips unnecessary geometry rebuilds on no-op relayouts, lazily allocates spring/animation tickers so resting controls hold zero active tickers, and narrows `MediaQuery` dependencies so keyboard animations do not rebuild unrelated widgets.
- **Adaptive quality (`GlassAdaptiveScope` / `GlassQualityAdapter`):** Fixes frost-step synchronization when stepping quality up or down, shortens initial warmup so slower devices adapt sooner, and keeps `GlassFrostBudget` in sync with blended glass groups.

## Documentation

- **`GlassModalSheet` solid content opt-in (`1.x`) (#514):** Documented wrapping dense controls, chips, and inputs inside `GlassModalSheet` in `InheritedGlassSurfaceStyle(surfaceStyle: GlassSurfaceStyle.solid, child: ...)` in `docs/GLASS_MODAL_SHEETS_GUIDE.md` and `skills/liquid-glass-widgets/SKILL.md`.

Thanks to [@Hamdym12](https://github.com/Hamdym12) (#523), [@jfhair](https://github.com/jfhair) (#525, #526), and [@yugai](https://github.com/yugai) (#520) for their contributions, and to [@AlexDochioiu](https://github.com/AlexDochioiu) (#522) and [@almazfm](https://github.com/almazfm) (#514) for their detailed reports.

# 1.19.0

## Features

- **`GlassThemeVariant.minimalLight` and `GlassThemeVariant.minimalDark` (#517):** Adds brightness-matched minimal-quality theme variants using iOS 27's neutral tints (`#F8F8F8` at 53% in light mode, white at 12% in dark mode) while leaving `GlassThemeVariant.minimal` unchanged.
- **`GlassDialog` and `GlassDialog.show` overrides (`shape`, `actionShape`, `actionTextStyle`) (#512, #518):** Adds optional shape and action typography overrides (all `null` by default to keep native `ios26`/`ios27` and `classic` defaults) while preserving role colors and side-by-side vs. stacked label measurement.
- **`GlassPopoverController` and `GlassPopover.controller` (#511, #518):** Adds programmatic `open()`, `close()`, `toggle()`, and `isOpen` control for `GlassPopover` (mirroring `GlassMenuController`), with idempotent transitions and mid-close blur continuity.
- **`GlassSearchBar.cancelButtonAlwaysVisible` (#510, #518):** Keeps the cancel button visible without focus when `showsCancelButton: true` (for modal search flows), applies post-mount flag changes dynamically, and forwards `enabled` to the cancel button.
- **`GlassChip.enabled` (#509, #518):** Adds optional `bool? enabled` across both `glass` and `solid` styles — `null` preserves handler-derived defaults, `true` without handlers draws an inert full-strength informational pill read as static text, and `false` disables both `onTap` and `onDeleted` at 50% opacity.
- **Text input & selection controls (`autofillHints`, `autocorrect`, `enableSuggestions`, `selectionControls`) (#505):** Forwards all four parameters to `CupertinoTextField` across `GlassTextField`, `GlassPasswordField`, `GlassTextArea`, and `GlassSearchBar` (`GlassPasswordField` defaults `autocorrect` and `enableSuggestions` to `false`).
- **`GlassSwipeActions` `enabled` & `backgroundColor` (`GlassListTile.swipeBackgroundColor`) (#505):** Adds `enabled` (default `true`) and `backgroundColor` (resolving `CupertinoDynamicColor`; pass `Color(0x00000000)` to suppress the backing highlight).
- **`GlassTabBarExtraButton.selected` and `GlassButton.isSelected` (#505):** Allows destination extra buttons in `GlassTabBar.bottom` and `GlassTabBar.searchable` to announce selection, adopt `selectedIconColor`, and suppress the main tab pill's indicator when active.

## Bug Fixes

- **`GlassModalSheet` post-handoff hit-testing with `morphFrom` (#507):** Clears the morph blob clipper once the open morph hands off so taps and drags above the initial detent (e.g. after dragging `half` → `full`) hit the sheet instead of the modal barrier.
- **`GlassSheet.show` top safe-area bound (#508):** Bounds tall content-sized sheets below the top status bar / Dynamic Island so their content scrolls cleanly regardless of `useSafeArea` (which continues to govern the bottom inset).
- **`GlassMenu` on premium tab bars (#504, #506):** Excludes fully dematerialized grouped triggers from the shared `LiquidGlassBlendGroup` geometry matte while the menu is open, removing the lingering circular glass rim on Impeller.
- **`GlassSwipeActions` drag arena & child state (#505):** Stops claiming horizontal drags when disabled, empty, or dragging toward an empty side so ancestor horizontal scrollables (`PageView`, horizontal `ListView`) swipe freely without remounting `child`.
- **`GlassTabBar` keyboard `Tab` focus & RTL order (#505):** Excludes the magnified indicator overlay from keyboard focus so `Tab` visits each tab once in reading order (right-to-left in RTL).
- **`GlassNavigationShell` & `GlassAppBar.pinned` in `IndexedStack` / `StatefulShellRoute.indexedStack` (#505):** Ignores pinned bar registrations in offstage/muted branches and re-resolves when a tab returns onstage.

Thanks to [@almazfm](https://github.com/almazfm) (#507–#512, #517) and [@yugai](https://github.com/yugai) (#504, #506) for their contributions.

# 1.18.0

## Features

- **`GlassButton` and `GlassIconButton` solid surface & glass tint support (`surfaceStyle`, `color`, `tintColor`, `GlassIconButton.iconColor`, `GlassIconButton.style`) (PR #495):** Both buttons (including `GlassButton.custom`) now accept `surfaceStyle`, `color`, and `tintColor` (resolving `CupertinoDynamicColor`), and `GlassIconButton` adds `iconColor`, `style`, and continuous superellipse `roundedSquare` corners. In `GlassSurfaceStyle.solid` mode (explicit or auto-inherited inside a solid `GlassContainer.card` / `GlassGroupedSection`), buttons render shader-free `tertiarySystemFill` (`filled`), `primaryColor` (`prominent`), or borderless (`transparent`) surfaces while preserving press stretch, keyboard focus, contrast-aware foregrounds/press highlights, and `GlassMaterialize` transitions. In `glass` mode, `tintColor` tints `filled` and `prominent` glass bodies while keeping active `GlassStyle` refraction, frost, and rim light.
- **`GlassPullDownButton` intrinsic capsule width, recursive submenu selection, and `GlassMenu` passthroughs (PR #494):** `GlassPullDownButton.buttonWidth` is now `double?` (`null` by default, resolving to `44.0` for icon-only buttons and intrinsic capsule width for labeled buttons without clipping). `onSelected` now recurses into nested `GlassMenuItem.submenu` items, and `GlassPullDownButton` forwards `menuPadding` (defaulting to `EdgeInsets.symmetric(horizontal: 12)` so clamped menus keep a safe screen-edge margin), `menuBorderRadius`, `morphSpeed`, `controller`, and `onClose` to `GlassMenu`.
- **`GlassPopover` morph speed & platform-view backdrop support (`morphSpeed`, `platformViewBackdrop`) (PR #494):** `GlassPopover` now accepts `morphSpeed` (`MorphSpeed.normal` default) and `platformViewBackdrop` (`false` default), and renders its overlay through `AdaptiveLiquidGlassLayer`.
- **iOS 27 `GlassMorphController` & `LiquidMorphState` morph channels (PR #494):** Exposes `triggerPushDx` / `triggerPushDy`, `triggerImpactScale`, `triggerWidthProgress`, `platterScale`, `platterOpacity`, `contentOpacity`, `contentBlurSigma`, and `isPlatterActive` on `LiquidMorphState`, plus `GlassMorphController.speed` setter, `speedMultiplier`, `phaseElapsedSeconds`, `phaseStartTriggerWidth`, `openStartProgress`, `closeStartProgress`, `recoilHalfTravelPx`, `verticalOnlyRecoil`, and `GlassMorphController.computeCornerRadius` for custom morphing widgets.

## Bug Fixes

- **`GlassPageRoute` and `GlassPageTransitionsBuilder` rounded transition shadow (PR #496):** Uses the sliding card's superellipse shadow during horizontal transitions instead of Cupertino's rectangular edge gradient, removing the straight shadow visible above and below rounded leading corners while preserving Flutter's Cupertino edge shadow when the resolved corner radius is `0`. Thanks to [@wow-sven](https://github.com/wow-sven) for the fix (#496).
- **iOS 27 Liquid Morph open, teardrop close, and recoil parity (`GlassMenu`, `GlassPullDownButton`, `GlassPopover`, `GlassModalSheet`, `GlassMorphTrigger`, `GlassContextMenu`) (PR #494):** Calibrated open (`ω₀ = 17.0 rad/s, ζ ≈ 0.76`) and close (`ω₀ = 18.0 rad/s, ζ ≈ 0.86`) springs and trajectories against 60 fps native iOS 27 captures — `GlassMenu` inflates as a near-circular bubble that relaxes into its resting superellipse while rows resolve from soft blur to crisp text; `GlassMenu` and `GlassPopover` retract into `trigger.center` as a single concave teardrop with softened content fade, height-adapted droplet envelopes across short to tall platters, outer-edge non-overshoot clamping, and C⁰ mid-flight open/close reversals; wide triggers contract in place on open and splash horizontally (`+1.6%` at `~400 ms`) on close; triggers ride an immediate parallel `~183 ms` catch recoil (`GlassContextMenu` upgraded to matching iOS 27 spring physics with Reduce Motion support); and expanded `submenu` stacks collapse coherently with the root platter.
- **Impeller overlay backdrop & blend-group compositing (`GlassMenu`, `GlassPopover`, `GlassModalSheet`, `GlassContextMenu`) (PR #494):** Eliminated ancestor fractional `Opacity` (`saveLayer`) wrappers over `AdaptiveLiquidGlassLayer` and `useOwnLayer: true` platters, removed duplicate nested `LiquidGlassBlendGroup` passes on premium Impeller layers, and kept underlying glass triggers suppressed until platter handoff so `BackdropFilter` never double-tints or blurs the resting button during close.

# 1.17.5

## Bug Fixes

- **`GlassDialog`, `showGlassActionSheet`, and `GlassQuality.standard` / `minimal` materialize transitions (PR #491, #492):** Eliminates the fade-in backdrop blur pop by dissolving alert platters and `standard` / `minimal` glass without an ancestor `OpacityLayer`, preserves child focus/state across transitions, and calibrates `GlassQuality.standard` alert legibility on `ios26` / `ios27`.
- **`GlassTabBar.searchable` right-edge anchor during parent resize (PR #488):** Animates the search pill's right inset and width so the pill stays anchored to its trailing edge while a parent container resizes or reverses mid-transition. Thanks to [@wow-sven](https://github.com/wow-sven) for the fix (#488).
- **`GlassTabBar.searchable` input retention and keyboard-lifted hit targets (PR #489):** Retains the `CupertinoTextField` input client, selection, and composing state across compact/expanded transitions, and keeps search dismiss controls tappable above the keyboard when a bottom accessory is mounted. Thanks to [@wow-sven](https://github.com/wow-sven) for the fix (#489).

# 1.17.4

## Features

- **`GlassSwitch` disabled state (`GlassSwitch.onChanged` is now `ValueChanged<bool>?`) (#485, #486):** Passing `onChanged: null` disables the switch — rendering it at 50% group opacity (matching `UISwitch` and `CupertinoSwitch`), ignoring touch, drag, and keyboard input without lifting into a glass lens, reporting disabled state to assistive technology, and still sliding the thumb on programmatic `value` updates. Direct callers should update `switchWidget.onChanged(v)` to `switchWidget.onChanged?.call(v)`.

## Bug Fixes

- **`LiquidVerticalRoundedRectangle` corner radii in `GlassQuality.standard` (PR #487):** Preserves independent top and bottom corner radii in the Standard glass renderer (`LightweightLiquidGlass`) instead of applying the larger `effectiveRadius` to all four corners. Thanks to [@wow-sven](https://github.com/wow-sven) for the fix (#487).
- **Flutter 3.50.0 / Windows HLSL & Web ANGLE shader single-exit `main()` (`flutter/flutter#190809`):** Refactored `void main()` across all five fragment shaders (`progressive_blur.frag`, `lightweight_glass.frag`, `interactive_indicator.frag`, `liquid_glass_render.frag`, and `liquid_glass_geometry_blended.frag`) to eliminate early/multiple `return;` statements alongside `sampler2D` texture sampling — silencing all four `impellerc` warnings on Flutter `3.50.0` (`flutter build web --wasm`, Windows, and mobile) and preventing `d3dcompiler_47.dll` (FXC) HLSL compilation failures on Windows Direct3D and Chrome ANGLE with zero visual or GPU performance regressions.
- **Shader CI & test guards (`scripts/validate_shaders.sh`, `test/shaders/single_return_main_test.dart`):** Extended shader validation to enforce single-exit `main()` statically, run Flutter's `impellerc` multi-target runtime stage check (failing on any `[WARNING]`) alongside `glslangValidator`, and guard against regressions in `flutter test` across all platforms.

# 1.17.3

## Features

- **Disabled dialog actions (`GlassDialogAction.onPressed` is now `VoidCallback?`) (PR #480):** Passing `null` keeps an action in place while ignoring input and reporting disabled state to assistive technology (`tertiaryLabel` on `ios27` / `ios26`; dimmed `GlassButton` on `classic`). Direct callers should update `action.onPressed()` to `action.onPressed?.call()`. Thanks to [@ncosgray](https://github.com/ncosgray) for the contribution (#478, #480).
- **`GlassTextField` and `GlassTextArea` text capitalization (`textCapitalization`) (PR #477):** Forwards `TextCapitalization` (default `none`) to the underlying `CupertinoTextField`. Thanks to [@RuslanTsitser](https://github.com/RuslanTsitser) for the contribution (#477).

## Bug Fixes

- **iOS 26 / 27 lifted lens contours, `GlassTabBar` platter physics, and `GlassSegmentedControl` parity (PR #481):** Calibrated `GlassTabBar` lifted magnification (`1.15×`), press-lift/overdrag platter motion, and solid-pill foreground contrast during drag; refined lifted indicator perimeter contours and dark-mode interior clarity across `GlassTabBar`, `GlassSegmentedControl`, `GlassSwitch`, and `GlassSlider`; and aligned `GlassSegmentedControl` resting `ios26` appearance with `ios27`.
- **`GlassDialog` and `showGlassActionSheet` content scrolling, keyboard avoidance, and semantics (PR #479):** Scrolls tall headers while keeping actions pinned, re-centers above the keyboard, adds `alertDialog` / `dialog` route semantics and accessibility-scale label wrapping, and fixes `MaterialApp` text styling. Thanks to [@ncosgray](https://github.com/ncosgray) for the fix (#478, #479).
- **`GlassMenu` and `GlassPopover` modal barrier semantics (PR #470):** Blocks background page semantics while an overlay is open without detaching the overlay from the semantics tree, and retains `GlassPopover` across open/close cycles. Thanks to [@imariman](https://github.com/imariman) for the fix (#470, #471).
- **`GlassNavigationShell` pinned chrome behind open page `GlassMenu` barriers (PR #476):** Places pinned top and bottom bars behind open page menu barriers for both hit-testing and assistive traversal. Thanks to [@imariman](https://github.com/imariman) for the fix (#472, #476).
- **`GlassPicker.showSheet` selection result, semantics, and `MaterialApp` styling (PR #474):** Returns the picked item via a Cancel / title / Done header, exposes the wheel as a single adjustable semantics node, and applies Cupertino `DefaultTextStyle` in both `GlassPicker.showSheet` and `showGlassDatePicker` under `MaterialApp`. Thanks to [@imariman](https://github.com/imariman) for the fix (#473, #474).

# 1.17.2

## Features

- **`GlassChip` solid surface support (`GlassChip.surfaceStyle`, `GlassChip.color`):** `GlassChip` now accepts `surfaceStyle` and `color`, automatically inheriting `GlassSurfaceStyle.solid` inside solid cards/sections to render a zero-shader pill well with keyboard focus and single-line ellipsis clamping.

## Bug Fixes

- **Improved `GlassQuality.standard` visual parity (`GlassTabBar`, `GlassSegmentedControl`, `GlassSwitch`, `GlassSlider`, `AdaptiveGlass`):** Upgraded standard-tier surfaces and lifted indicator pills across `classic`, `ios26`, and `ios27` (Skia, Web, and standard quality) with meniscus rim shading, directional specular highlights, and inner lens depth; tuned `GlassTabBar` lifted pill height on `standard`; and fixed `GlassSwitch` press-hold bloom deflating across parent rebuilds.
- **`GlassSegmentedControl` `GlassStyle.ios27` resting appearance:** Calibrated the Light Mode track fill, removed resting Light Mode indicator shadow bleed across the track border, and aligned default unselected label weight and contrast with native iOS 27.
- **`GlassNavigationShell` pinned chrome over fullscreen dialogs and sheets (PR #466):** Fixed newly pushed `fullscreenDialog` routes (and routes pushed over modal sheets) keeping the previous route's pinned bar items instead of showing their own. Thanks to [@veloce](https://github.com/veloce) for the fix (#466).
- **Linear interactive back-swipe parallax (`GlassPageRoute`, `GlassPageTransitionsBuilder`) (PR #468):** Keeps the underlying route's delegated parallax linear with the finger during interactive swipe-back while preserving the Cupertino curve for non-interactive transitions, and aligns `GlassPageTransitionsBuilder` with the `500 ms` Cupertino duration. Thanks to [@yohom](https://github.com/yohom) for the fix (#468).

# 1.17.1

## Features

- **`GlassMenuItem` checked radio semantics (`GlassMenuItem.semanticsChecked`) (PR #462):** Reports a menu row as a checked or unchecked item of a mutually exclusive group (`AXRadioButton` on macOS VoiceOver) without changing visuals. Thanks to [@imariman](https://github.com/imariman) for the contribution (#462).
- **Rounded page clipping during navigation transitions (`GlassPage`, `GlassScaffold`, `GlassNavigationStack`, `GlassPageRoute`, `GlassPageTransitionsBuilder`, `GlassPageTransitionClip`) (#451):** Clips transitioning pages with a continuous superellipse corner radius (adaptive to the active iPhone display bezel radius by default, or configurable via `transitionCornerRadius`) and card-edge shadow during push, pop, and interactive swipe-back gestures. Thanks to [@Vincen-dev](https://github.com/Vincen-dev) for suggesting the feature (#451).

## Bug Fixes

- **`GlassSwitch`, `GlassSlider`, and `GlassSegmentedControl` lifted lens & theme quality defaults:** Kept theme-level `GlassThemeVariant.quality` at `null` so body widgets (`GlassButton`, `GlassCard`, `GlassPage`) default to `GlassQuality.standard` without hitting the 16-shape layer limit, while `GlassSwitch`, `GlassSlider`, and `GlassSegmentedControl` default to `GlassQuality.premium` in `ios27`/`ios26` (`standard` in `classic`) even inside `GlassGroupedSection` / `GlassContainer`.
- **`GlassTabBar` and `AnimatedGlassIndicator` pill rendering:** Fixed right-edge frost bleed on `GlassTabBar.searchable` when the search bar is collapsed and eliminated stair-stepped edge pixelation inside lifted indicator pills while preserving the concave lens pinch.
- **iOS 27 `GlassQuality.standard` rim and corner outlines:** Added native iOS 27 rim light and light-mode rim shade to the lightweight shader and aligned the widget clip with the shader's rounded-rect SDF for smooth, continuous corner outlines.
- **`GlassMenu`, `GlassPullDownButton`, and `GlassPopover` liquid morph parity (#453):** Restored native iOS 26/27 open and close morph physics for `GlassQuality.premium` — immediate trigger handoff, pill-to-droplet open contour, full J-curve overshoot on open, symmetric ~350 ms close spring, and smooth trigger-anchored contraction and trigger re-materialization on close. Thanks to [@denweeLabs](https://github.com/denweeLabs) for reporting (#453).
- **`GlassFullScreenCoverBar`, `GlassFullScreenCoverBarButton`, and `GlassEditButton` default quality:** Default to `GlassQuality.premium` in `GlassStyle.ios27` and `GlassStyle.ios26` so full-screen cover and edit toolbar buttons preserve native material optics.
- **`GlassSegmentedControl` active-lens text and icon contrast (`activeSelectedColor`):** Phase-locked the selected segment's text and icon color to the indicator's glass-bloom phase (`thickness: 0.0 → 0.15`) across fixed and `.scrollable` modes so high-contrast inverted resting pills (e.g. a dark pill in Light Mode or a white pill in Dark Mode) smoothly transition to the ambient label color (or an explicit `activeSelectedColor`) while the solid pill dissolves into the clear glass lens.

# 1.17.0

## Breaking & Behavior Changes (Upgrading from ≤ 1.16.x)

- **Default style is now `GlassStyle.ios27` (with or without a `GlassTheme`):** All surfaces, tab bars, overlays, and interactive lenses now default to **`GlassStyle.ios27`** (`LiquidGlassSettings.ios27Light` / `ios27Dark` and `LiquidGlassSettings.ios27Indicator`). To keep the classic `v1.x` look globally, wrap your app in `GlassTheme(data: const GlassThemeData.classic(), child: ...)` (or `const GlassThemeData.ios26()` for iOS 26.0).
- **`AnimatedGlassIndicator` (`GlassTabBar` & `GlassSegmentedControl` pill) defaults to `ios27Indicator` when `indicatorSettings` is omitted:** Pass `indicatorSettings: LiquidGlassSettings.classicIndicator` to use the classic spherical pill on an individual widget without a global `GlassThemeData.classic()`.
- **`GlassDialog` and `showGlassActionSheet` use the native 320 pt centered floating platter in `ios27` / `ios26`:** Renders a 320 pt platter with 34 pt continuous corners, leading-aligned header, and 48 pt capsule action buttons (`GlassStyle.classic` preserves the 280 pt dialog and bottom-docked action sheet).
- **`GlassQuality.premium` defaults on `ios27` / `ios26` and `GlassPage` quality inheritance:** Transient overlays (`GlassDialog`, `showGlassActionSheet`, `GlassMenu`, `GlassPopover`, `GlassToast`), `GlassScaffold.bodyOverlays`, and hero controls (`GlassSwitch`, `GlassSlider`, `GlassSegmentedControl`) now default to `GlassQuality.premium` in `ios27`/`ios26` (`classic` keeps `standard`). An ambient `AdaptiveLiquidGlassLayer` or `GlassPage` that omits `quality:` no longer forces `GlassQuality.standard` onto premium-default descendants.
- **`GlassTabBar` sizing and `GlassModalSheet` / `GlassSheet` defaults follow active `GlassStyle`:** `GlassTabBar.iconSize` and `magnification` are now `double?` (`27.5` pt / `1.25` in `ios27`/`ios26` vs `24.0` pt / `1.15` in `classic`). `GlassModalSheet` and `GlassSheet` default to `38.0` pt top corners (was `32.0`), `8.0` pt floating margins, `#24000000` barrier dimming, and `#F2F2F7` light-mode full-detent fill in `ios27`/`ios26`.

## Features

- **Unified 3-tier `GlassStyle` theming (`GlassStyle.ios27`, `GlassStyle.ios26`, `GlassStyle.classic`):**
  - Added `enum GlassStyle { classic, ios26, ios27 }`, `const GlassThemeData.ios27()`, `const GlassThemeData.ios26()`, `const GlassThemeData.classic()`, `GlassThemeVariant.indicatorSettings` (`GlassThemeData.indicatorSettingsFor`), and `LiquidGlassSettings` presets (`classicLight`, `classicDark`, `classicTabBar`, `classicIndicator`, `ios26Light`, `ios26Dark`, `ios26Indicator`, `ios27Light`, `ios27Dark`, `ios27Indicator`, plus `classic(context)` / `ios26(context)` / `ios27(context)`).
  - Calibrated `GlassTabBar`, `GlassSegmentedControl`, `AnimatedGlassIndicator`, `GlassSwitch` (adding `thumbShadow`), and `GlassSlider` to match native UIKit platters, resting wells, lifted lens refraction/dispersion, and specular rim shading; `GlassSwitch` and `GlassSlider` lazy-mount their shader layer only while pressed or dragged.
  - Calibrated `GlassMenu`, `GlassMenuItem`, `GlassMenuDivider`, `GlassMenuLabel`, `GlassPullDownButton` (adding `settings` and capsule trigger default for non-square sizes), `GlassContextMenu`, `GlassModalSheet` / `GlassModalSheetScaffold` (adding `quality`), `GlassSheet`, `GlassDialog`, and `showGlassActionSheet` across `ios27`, `ios26`, and `classic`.
  - Added a live `iOS 27` / `iOS 26` style switcher to the `example/` showcase app.
- **`GlassButton` pressed base light color (`GlassButton.pressLightColor`, `GlassGlowColors.pressLight`) (PR #457):** Tints the ambient press lift and native sheen over colored surfaces (including `GlassTabBar.searchable`). Thanks to [@Nixxx19](https://github.com/Nixxx19) for the contribution (#457).
- **`GlassMenu`, `GlassPullDownButton`, and `GlassMenuItem` accessibility & surface overrides (PRs #455, #458, #460, #461):**
  - Added `GlassMenuItem.semanticsSelected` (`bool?`) for picker selection state (#455) and `GlassMenuItem.semanticLabel` (`String?`) to override spoken row labels (#461).
  - Added `GlassMenu.menuSemanticLabel` and `GlassPullDownButton.menuSemanticLabel` (`String?`) and kept open menu panels in the semantics tree as a named route scope (#458).
  - Added `GlassMenu.opaqueColor` (`Color?`) and `GlassMenu.border` (`BorderSide?`) for Reduce Transparency fills and Increase Contrast borders (#460).
  - Thanks to [@imariman](https://github.com/imariman) for the contributions (#455, #458, #460, #461).
- **`GlassSwitch` iOS On/Off Labels and RTL mirroring (PR #459):** Draws the native `I` and `O` track glyphs when `MediaQuery.onOffSwitchLabelsOf(context)` is enabled (`onLabelColor`, `offLabelColor`) and mirrors thumb travel, drag direction, and track labels in `TextDirection.rtl`. Thanks to [@imariman](https://github.com/imariman) for the contribution (#459).

## Bug Fixes

- **Theme & modal inheritance:** `GlassThemeData()` and `GlassThemeData.simple()` no longer overwrite the active `GlassStyle` tab bar platter when unmodified; ambient `AdaptiveLiquidGlassLayer` scopes without explicit `settings` no longer mask `GlassThemeData` for nested overlays; and all modal/overlay presenters (`GlassModalSheet.show`, `GlassSheet.show`, `GlassDialog.show`, `showGlassActionSheet`, `GlassToast.show`, `showGlassFullScreenCover`, `GlassPicker.showSheet`, `GlassDatePicker`) preserve the caller's ambient `GlassTheme` and `CupertinoTheme`.
- **Consistent 3-tier `GlassStyle` & `GlassQuality` resolution:** `GlassDialog` (`quality` now `GlassQuality?`, forwarding `barrierColor`), `GlassActionSheet`, `GlassPopover`, `GlassToast`, `GlassToolbar`, `GlassBadge`, `GlassPicker`, `GlassProgressIndicator`, `GlassStepper`, `GlassChip`, `GlassPasswordField` (`quality` now `GlassQuality?`), `GlassListTile.standalone` (honouring `settings`), and tinted `GlassBarItem` capsules now resolve settings and quality from the active `GlassTheme` and translate `ios26`/`ios27` frost parameters onto `GlassQuality.standard` shaders.
- **Visual & transition fixes:** Fixed `GlassSwitch` and `GlassSlider` resting thumb shadow clipping and perimeter rim hairline, `GlassSegmentedControl(useOwnLayer: true)` theme resolution, `GlassModalSheet` half-to-full frost/rim interpolation, and `CupertinoDynamicColor` resolution in `GlassMenuItem`, `GlassMenuDivider`, and `GlassMenuLabel`.

# 1.16.1

## Features

- **Custom menu glass for bar and button-group menus (`GlassBarItem.menu`, `GlassButtonGroupItem.menu`) (PR #450):** Both now accept `menuSettings` (`LiquidGlassSettings?`), forwarded to the `GlassMenu` panel across `GlassNavigationShell`, `GlassPinnedBarChrome`, and `GlassButtonGroup` so menus can use a thicker, more readable material than the button they morph out of. Defaults to `null` (inherits the button's glass).

  Thanks to [@veloce](https://github.com/veloce) for the contribution (#450).

## Bug Fixes

- **Swipe actions with long labels no longer shrink (`GlassSwipeActions`, `GlassSwipeAction`) (PR #449):** Action buttons with labels wider than `buttonDiameter` now stretch into capsules to fit their single-line `Text` label at full size instead of scaling down via `FittedBox`. Open actions are capped at 75% of the row width (truncating the longest labels equally with an ellipsis), and when open actions exceed `fullSwipeThreshold`, full-swipe triggers after pulling slightly past their open width.

  Thanks to [@veloce](https://github.com/veloce) for the fix (#449).

# 1.16.0

## Features

- **Solid surface style for inputs, pickers, and standalone disclosure groups (`GlassTextField`, `GlassSearchBar`, `GlassTextArea`, `GlassPasswordField`, `GlassPicker`, `GlassDisclosureGroup.standalone`):**
  - `GlassTextField` (and `GlassTextField.search`), `GlassSearchBar`, `GlassTextArea`, `GlassPasswordField`, and `GlassPicker` now accept `surfaceStyle` (`GlassSurfaceStyle?`) and `color` (`Color?`). When `surfaceStyle` is `null`, they automatically inherit `InheritedGlassSurfaceStyle` from an enclosing `GlassContainer.card` or `GlassGroupedSection` (falling back to `GlassSurfaceStyle.glass`).
  - In `GlassSurfaceStyle.solid` mode, inputs and pickers render a flat, shader-free iOS `tertiarySystemFill` well (`kGlassSolidWellLight` `#1E767680` in light mode, `kGlassSolidWellDark` `#3D767680` in dark mode, via `resolveGlassSolidWellColor`) using a `DecoratedBox` with zero `AdaptiveGlass`, `BackdropFilter`, `GlassGlow`, or `pressScale` overhead, and use native `CupertinoColors.label` / `CupertinoColors.placeholderText` / `CupertinoColors.secondaryLabel` typography contrast (`GlassSurfaceStyle.glass` colors remain unchanged).
  - `GlassDisclosureGroup.standalone` now accepts `surfaceStyle`, `color`, and `shape`, delegating to `GlassContainer.card` (with 26pt continuous corners and 16pt divider `endIndent` in `solid` mode).

## Bug Fixes

- **Controls inside solid `GlassContainer.card` / `GlassGroupedSection` retain full visual quality (`avoidsRefraction: false`):** `GlassContainer._buildSolid` now sets `avoidsRefraction: false` on its `InheritedLiquidGlass` scope so `GlassSwitch`, `GlassSlider`, and `GlassSegmentedControl` inside a solid card keep their full glass thumb/pill shader instead of degrading to a static vibrancy box.
- **`GlassPicker` grouped-mode `settings` warning:** `GlassPicker` with `useOwnLayer: false` now resolves ambient/theme settings via `GlassThemeHelpers.resolveSettings` (with `LiquidGlassSettings(blur: 8)` as the standalone fallback) and logs a debug warning if explicit `settings` are passed while `useOwnLayer: false`.

# 1.15.1

## Bug Fixes

- **`GlassModalSheet` content stays hidden until `morphFrom`:** Sheet content now scales, clips, and fades in continuously inside the expanding Liquid Glass droplet during `morphFrom` / `morphFromRect` transitions, and nested glass controls inside the sheet preserve their glass settings and backdrop alignment across the morph handoff.

- **Dark-mode `GlassContextMenu` platter blur:** Dark-mode context menu platters now match light-mode frost density so underlying content does not bleed through.

# 1.15.0

## Features

- **Swipe actions (`GlassSwipeActions`, `GlassSwipeAction`, `GlassSwipeController`, `GlassSwipeActionScope`):** iOS-style leading and trailing swipe actions with spring physics (`GlassSpring.snappy()`), rubber-band overscroll damping, full-swipe execution (`fullSwipeThreshold`), mutual exclusion across rows via `GlassSwipeActionScope`, and both `tintedGlass` and `solidVibrancy` styles. `GlassListTile` adds `leadingSwipeActions`, `trailingSwipeActions`, `swipeActionStyle`, and `onDismissed`.

- **Disclosure accordion sections (`GlassDisclosureGroup`):** Collapsible list sections with rotating chevron (RTL-aware), spring or curve expansion, controlled/uncontrolled `isExpanded` state, automatic divider interleaving inside `GlassGroupedSection`, and `GlassDisclosureGroup.standalone` for standalone glass cards.

- **Edit Mode & reorderable lists (`GlassEditScope`, `GlassEditController`, `GlassEditButton`, `GlassReorderableList`):** Ambient list editing modeled on SwiftUI's `EditButton` and `ForEach`. `GlassReorderableList` and `GlassReorderableList.grouped` support grabber drag or press-and-hold reorder with native lift shadow and split card edges. `GlassListTile` adds `isEditing`, `canDelete`/`onDelete` (with animated slide-in delete confirmation), `canInsert`/`onInsert`, `canReorder`/`reorderIndex`, and `canSelect`/`isSelected`/`onSelectedChanged`. `GlassReorderableList.grouped` and `GlassGroupedSection` take `dividerIndent` (and `dividerEndIndent` on the list) to match native row insets.
  - **Behavior change:** `GlassListTile.leading` is now a 28pt *minimum* width (so row text lines up with the default 56pt divider inset); a larger leading widget, e.g. a 44pt avatar, keeps its size.

- **Context menus (`GlassContextMenu`, `GlassContextMenuAction`, `showGlassContextMenu`):** Long-press and secondary-click context menus with touch-and-hold row lift, custom preview cards (`previewBuilder`), glide-to-select with selection haptics, and retract-to-source dismissal. Available as `GlassContextMenu`, the `.glassContextMenu()` widget extension, `showGlassContextMenu`, or directly on `GlassListTile` (`contextMenuActions`, `contextMenuPreviewBuilder`).

- **Full-screen covers (`GlassFullScreenCover`, `GlassFullScreenCoverBar`, `showGlassFullScreenCover`):** Edge-to-edge modal presentation with interactive swipe-down dismissal, progressive top-corner rounding, rubber-band overscroll resistance, and `GlassFullScreenCoverBar` with glass Done/Cancel (`GlassFullScreenCoverBarButton`) or close buttons. Also available via the `.glassFullScreenCover()` extension.

- **Date and time pickers (`GlassDatePicker`, `GlassMultiDatePicker`, `showGlassDatePicker`):** Supports `.compact` (glass pills opening anchored calendar/wheel popovers), `.graphical` (inline paged month calendar with expandable month/year wheel), and `.wheel` styles across `date`, `time`, and `dateAndTime` modes, plus multi-date selection (`GlassMultiDatePicker`) and optional `monthNames`, `weekdayNames`, and `dateFormatter` localization overrides.

- **Declarative navigation stack (`GlassNavigationStack`, `GlassNavigationLink`, `GlassNavigationPath`):** Value-based and builder-based declarative routing synchronized bidirectionally with native swipe-back gestures and `GlassNavigationShell` pinned chrome. Includes the `.navigationTitle()` widget extension, which automatically drives enclosing or descendant `GlassAppBar` / `GlassAppBar.pinned` titles (when `title` is null) via `GlassNavigationTitleScope`.

- **iOS 27 theme presets (`GlassThemeData.ios27`):** Added `const GlassThemeData.ios27()`, `GlassThemeSettings.ios27Light` / `ios27Dark`, and `GlassThemeVariant.ios27Light` / `ios27Dark`, plus `shadowElevation` and `shadow` overrides on `GlassThemeSettings` and explicit horizontal leading-inset forwarding on `GlassAppBar.pinned(padding:)`.

- **Solid card surfaces (`GlassSurfaceStyle`, `GlassContainer.card`):** Added `enum GlassSurfaceStyle { glass, solid }` and `GlassContainer.card` (plus `surfaceStyle` on `GlassGroupedSection`, `GlassReorderableList.grouped`, `GlassDatePicker`, and `GlassMultiDatePicker`). `GlassSurfaceStyle.solid` bypasses the glass shader to render a flat, opaque inset-grouped card (`#FFFFFF` light, `#1C1C1E` dark, and `#2C2C2E` inside elevated modal sheets/covers). `solid` ignores `settings`, `quality` and `useOwnLayer`. Defaults to `glass` in 1.x, so nothing changes unless you opt in; the default flips to `solid` for list sections, date pickers and `GlassContainer.card` in 2.0.0 (see `docs/ROADMAP.md`).

- **Example demo:** Added `example/lib/demos/lists_pickers_and_nav_demo.dart` ("Lists, Pickers & Nav") showcasing swipe actions, context menus, disclosure groups, edit/reorder, date pickers, full-screen covers, and `GlassNavigationStack`.

## Deprecations

- **`GlassCard` is deprecated in favour of `GlassContainer.card`:** `GlassCard` forwards to `GlassContainer.card` with identical defaults and renders identically; it will be removed in 2.0.0. Migration is a rename (see `docs/MIGRATION_0.x_TO_1.0.md`).

## Bug Fixes

- **Automatic `useOwnLayer` fallback for `AdaptiveGlass` outside of `LiquidGlassLayer`:** `AdaptiveGlass` now detects when no ancestor `LiquidGlassLayer` is present and provisions its own layer (`effectiveUseOwnLayer = true`) instead of asserting when `GlassQuality.premium` is requested.

# 1.14.2

## Features

- **Hold adaptive quality measurement during heavy app work (PR #445):** `GlassAdaptiveScope.holdMeasurement()` returns a `GlassMeasurementHold` that suspends Phase 2 warm-up and Phase 3 runtime frame-timing measurement while open (plus `GlassAdaptiveScope.settleFramesAfterHold` frames after the last nested hold is released), preventing CPU/GPU-heavy app tasks such as on-device model loading from falsely demoting capable devices.

  Thanks to [@almazfm](https://github.com/almazfm) for the contribution (#445).

## Bug Fixes

- **`ProgressiveBlur` did not repaint when an ancestor moved its retained layer (PR #444):** `_RenderProgressiveBlur` now mixes in `TransformTrackingRenderObjectMixin` and marks itself for paint when its global transform changes, preventing misplaced or missing blur regions after route transitions or animated ancestor transforms over a `RepaintBoundary`.

  Thanks to [@almazfm](https://github.com/almazfm) for the fix (#444).

- **Open `GlassMenuItem.submenu` cards stayed stale when `GlassMenu.items` changed (PR #443):** Open submenu levels now track their parent row's `sourceIndex` and rebuild their header and child rows in `didUpdateWidget`, allowing live parent titles and updated submenu checkmarks to update in place while the submenu card is open.

  Thanks to [@almazfm](https://github.com/almazfm) for the fix (#443).

- **`GlassDialog` two-action row clipped long or large-scale labels (PR #442):** `GlassDialog` now measures two-action labels with `TextPainter` against half the dialog width (accounting for `DefaultTextStyle`, `Directionality`, and `MediaQuery.textScalerOf`) and stacks the actions vertically when either label does not fit on one line, matching native iOS alert layout.

  Thanks to [@almazfm](https://github.com/almazfm) for the fix (#442).

- **`GlassButton` press highlight bled outside the button shape when `blur: 0` (PR #441):** The ambient base light overlay in `GlassButton` is now clipped directly to `ShapeBorderClipper(shape: widget.shape)` so buttons without a blur layer do not show a rectangular press highlight around rounded or circular shapes.

  Thanks to [@almazfm](https://github.com/almazfm) for the fix (#441).

# 1.14.1

## Bug Fixes

- **Standalone premium glass buttons and pinned navigation bar buttons had clipped, flattened edges:** Standalone `useOwnLayer` glass surfaces without `rimShade` or `frost` now reserve the full outer anti-aliasing border so circular buttons are not clipped at their top, bottom, left, and right poles, and shared navigation bar items now use a half-height (`23pt`) corner radius so single-item shared buttons are true circles.

- **`GlassBarItem.menu`, `GlassButtonGroupItem.menu`, and `GlassPullDownButton` menus ran off screen and could not scroll (PR #440):** These menus and their `GlassMenuItem.submenu` cards now enable `autoAdjustToScreen: true` by default so long menus stop at the screen edge and scroll.

  Thanks to [@veloce](https://github.com/veloce) for the fix (#440).

- **Tab-bar icon masking alignment (PR #439):** `JellyClipper` now matches `AnimatedGlassIndicator` by applying the 4px track inset before dividing into tabs, preventing unselected icon fragments from refracting beside the active icon during press and drag interactions.

  Thanks to [@xuwucv](https://github.com/xuwucv) for the report and fix (#439).

- **Glass moved by layout was drawn at its previous position for one frame (PR #438, fixes #418):** Premium glass translated by layout (such as during a window resize or scroll) now updates its composite position in the same frame instead of lagging by one frame.

  Thanks to [@erikjara](https://github.com/erikjara) for the report (#418) and the fix (#438).

## Performance

- **Layout-only moves of premium glass no longer rebuild the geometry matte:** Translating an entire glass layer no longer schedules a follow-up repaint or re-rasterizes its local-space geometry matte, while shapes or groups that move *within* a layer now rebuild the matte in the same frame.

# 1.14.0

## Features

- **Configurable button size for `GlassAppBar.pinned` (PR #433, fixes #425):** `GlassAppBar.pinned` and `GlassPinnedBarChrome` now accept an optional `buttonSize` (`double?`, default `44.0`), sizing standalone bar buttons (the automatic back button and `separate` / `own` / `none` items) to `buttonSize`, scaling shared multi-item capsules proportionally (`buttonSize + 2.0`), and forwarding `toolbarHeight` to the pinned host so buttons are vertically centered and custom items (e.g. a 48×48 `GlassButton` with `GlassBarItemBackground.own`) are never squeezed to 44pt. `buttonSize` is ignored in iPhone Duo's vertical strip, which keeps its native metrics; in the upright status-row layout the chrome keeps its 44pt row and is not re-centred for a larger `buttonSize`.

  **Behaviour note:** a `GlassAppBar.pinned` bar's in-route buttons are no longer capped at the toolbar height, so a shared multi-item capsule drawn in-route now measures 46pt like the pinned copy, where it was previously clamped to 44pt (a 2pt jump at hand-over). Custom items inside a capsule are likewise held to the capsule's height in-route, as they already were when pinned.

  Thanks to [@AlexT15-al](https://github.com/AlexT15-al) for the feature request (#425).

- **Modal sheet animation style (PR #427):** `GlassModalSheet.show` accepts an optional `sheetAnimationStyle` to customize the slide's duration and curve in each direction while keeping the morph spring.

  Thanks to [@JakeThomson](https://github.com/JakeThomson) for the contribution (#427).

- **Status-row navigation bars on iPhone Duo upright inner display (PR #426, fixes #368):** Pinned `GlassAppBar` and `GlassNavigationShell` chrome now sit beside the corner status cluster in the status bar's row when iPhone Duo is held upright, with `GlassScaffold` starting content below the status bar.

  Thanks to [@JakeThomson](https://github.com/JakeThomson) for the contribution (#426, fixes #368).

## Bug Fixes

- **`GlassBarItem.custom` without `onTap` wrapped its child in an unlabelled button (PR #434, fixes #432):** Omitting `onTap` defaulted to a no-op callback that still wrapped the slot in a button, so a custom child that was already a button exposed two nested buttons to screen readers and keyboard navigation. Omitting `onTap` on `GlassBarItem.custom` or `GlassButtonGroupItem` now leaves the slot passive — no outer button semantics, focus stop, tap recognizer, or strip overflow entry — and a `label` on a passive slot names it as a single node.

  Thanks to [@veloce](https://github.com/veloce) for the bug report (#432).

- **`GlassMenu` mouse hover pill (PR #430):** The `selectionColor` highlight pill now follows a resting mouse pointer across menu rows and clears when the pointer exits, giving visible hover feedback on light glass where the white item wash was invisible.

  Thanks to [@Ahmadre](https://github.com/Ahmadre) for the fix (#430).

- **Offstage pinned bar resize assertion (PR #429):** `GlassPinnedBarChrome` now removes its in-route `OverlayPortal` strip while its route is offstage, preventing `size == theater.size` assertions when rotating or unfolding iPhone Duo under a full-screen route.

  Thanks to [@JakeThomson](https://github.com/JakeThomson) for the fix (#429).

- **Locked modal sheet outside-tap dismissal (PR #428):** `GlassModalSheetScaffold` now accepts `barrierDismissible` (wired from `GlassModalSheet.show(isDismissible:)`), keeping non-dismissible sheets open when tapping outside.

  Thanks to [@JakeThomson](https://github.com/JakeThomson) for the fix (#428).

# 1.13.0

## Features

- **Dialogs and sheets on a half-folded iPhone Duo (PR #411):** Half folded, native alerts and sheets present into one side of the fold; `GlassDialog` and `GlassModalSheet` stayed centred across it. The iOS plugin now also reports the fold, `UIView.reservedRegions(kind: .division)`, and `GlassNavigationShell` publishes it with the cutouts as a hinge in `MediaQuery.displayFeatures`, so dialogs present into a side through `DisplayFeatureSubScreen`. `GlassModalSheet` presents into the same side as a card with its margins and a horizontal bar, and `GlassModalSheet.restingWidthOf` measures that side.

  Thanks to [@JakeThomson](https://github.com/JakeThomson) for the contribution (#411, part of #368).

- **Modal sheet route settings (PR #419):** `GlassModalSheet.show` accepts optional `routeSettings`, allowing callers to provide a route name and arguments for navigation observers and sheet content.

  Thanks to [@leoluobuqi](https://github.com/leoluobuqi) for the contribution (#419).

## Bug Fixes

- **The vertical bar strip jumped into the content during a presentation (PR #420, fixes #422):** On iPhone Duo, presenting anything over a screen hands its chrome back to the route, which draws the strip itself. It placed the strip against the bar's own box, so a bar laid out clear of the strip, under a `SafeArea` say, drew its back button and items a strip's width into the content until the presentation ended. The strip is now placed across against the screen, or the sheet, that its `GlassVerticalBar` spans.

  Thanks to [@JakeThomson](https://github.com/JakeThomson) for the fix (#420).

- **Menus from the vertical bar strip covered its status cluster (PR #421, fixes #423):** On iPhone Duo, a `GlassMenu` opened from the strip was centred on its item, as a popover is, so a tall one rose over the clock and the status icons at the top of the strip. Natively a menu covers its item with their edges aligned and grows away from the nearer of the top and bottom of the screen, and stops level with the strip's first control. `GlassMenu` now does the same.

  Thanks to [@JakeThomson](https://github.com/JakeThomson) for the fix (#421).

# 1.12.0

## Features

- **Opt-in scroll edge pointer absorption (PR #413):** `GlassScrollEdgeEffect` and `GlassScaffold` can absorb touches in their fade zones when `absorbPointer` (`edgeFadeAbsorbsPointers` on `GlassScaffold`) is enabled; defaults to `false`.

  Thanks to [@yohom](https://github.com/yohom) for the contribution (#413).

## Bug Fixes

- **Anti-aliased premium pill and curved silhouettes (PR #415):** Fixed stair-stepping artifacts on curved glass silhouettes (notably `GlassTabBar`'s indicator pill during drags) by extending the geometry matte's coverage fade to full transparency and filtering transformed mattes bilinearly.

  Thanks to [@gbahry](https://github.com/gbahry) for the fix (#415).

## Performance

- **Morph spring early settle & frame savings (PR #417):** `GlassMorphController` now uses an optimized settling tolerance so springs complete once motion is visually imperceptible. Eliminates trailing rebuild and repaint ticks across `GlassMenu`, `GlassPopover`, and modal sheets, reducing frame draw overhead by ~30%.

  Thanks to [@Ahmadre](https://github.com/Ahmadre) for the contribution (#417).

# 1.11.1

## Bug Fixes

- **`GlassBackdropGroup` dropped `backerColor` on members after the first (fixes #412):** Surfaces with a visible `backerColor` now take an isolated backdrop read so their dimming pad is preserved, while members without a backer continue sharing the group's backdrop read.

- **Engine lifecycle hardening (PR #410):** Fragment shaders are no longer reloaded on every rebuild. Blend groups release their group link on dispose and follow `renderLink` changes when reparented. Removing a glass shape from a layer repaints its matte, so no ghost of it remains. Duplicate shape registrations on detached render objects are prevented, and the native picture recorded for an asynchronous geometry cache is released as soon as it is rendered.

- **Fragment shaders are now disposed:** `MultiShaderBuilder` disposes the shaders it creates when it unmounts, and the ones it replaces when its keys change (after the frame that last used them), instead of leaving them to the garbage collector.

# 1.11.0

## Features

- **Layered `GlassMenu` submenus (PR #386):** `GlassMenuItem.submenu` opens a native iOS-style card over its parent. The parent recedes to 0.971× and dims its rows to 50%; the full-width card's bold header repeats the source row's icon and title with a downward chevron and sits on that row. Selecting the header, or tapping or gliding onto the exposed parent, collapses one level. Submenus nest, only the top card is interactive or exposed to semantics, and Reduce Motion makes transitions instant. The card's rows arrive with its material while the parent rows it covers cross-fade away, and closing reverses this; the fade drives the glass visibility channel, so the card keeps blurring its backdrop. `GlassMenu.onLevelChanged` reports the depth and the whole stack's extent so an owner can make room for a card that overhangs the parent, and `GlassMenu.maxStackHeight` constrains the stack, scrolling a card that would not otherwise fit. `GlassMenuController.submenuDepth` reports the current depth.

  Thanks to [@F1orian](https://github.com/F1orian) for the contribution (#386).

- **`stripRowTop` on `GlassPinnedBarChrome` and `GlassNavBarRegistration` (fixes #398, PR #399):** In iPhone Duo's vertical bar strip, the items that stay horizontal were always pinned in the row `GlassAppBar` draws its title in, so beside a bespoke header lower down they sat a row above it. `stripRowTop` puts that row where the bar's own header is.

  Thanks to [@JakeThomson](https://github.com/JakeThomson) for the contribution (#399).

- **`GlassVerticalBar.disabled` keeps a subtree's bars horizontal (fixes #400, PR #401):** In a list/detail split on iPhone Duo the strip belongs to the column against it, as with `UISplitViewController`, and the other column keeps horizontal bars. Wrap that column in `GlassVerticalBar.disabled`. A pinned bar inside it draws its chrome in-route rather than handing it to the shell, which would pin it against the window, in the strip.

  Thanks to [@JakeThomson](https://github.com/JakeThomson) for the contribution (#401).

- **`GlassModalSheet.restingWidthOf` (fixes #402, PR #403):** The width a sheet rests at, for content measured before the sheet is presented. In iPhone Duo's vertical bar strip layout a window 800pt wide or more lays every detent out as a card the display's shorter side wide, so content measured at the screen's width less the margins gained a wrapped row the sheet's height did not allow for.

  Thanks to [@JakeThomson](https://github.com/JakeThomson) for the contribution (#403).

- **The vertical `GlassTabBar` shows its labels under a finger (fixes #406, PR #407):** In iPhone Duo's vertical bar strip the tab bar is icons only, as natively, so its tabs had no visible names. Touching it now behaves as UIKit's does: the capsule swells, then after a short hold grows into a labelled form with each label beneath its icon, and the indicator lifts into a lens that follows the finger and selects the tab under it on release. A drag shows the labels at once. `GlassTabBar.indicatorSettings` now reaches the vertical bar's lens.

  Thanks to [@JakeThomson](https://github.com/JakeThomson) for the contribution (#407).

## Bug Fixes

- **`GlassTabBar.searchable` in iPhone Duo's vertical bar strip (fixes #392, PR #393):** With `GlassSearchBarConfig.showPill` false the strip still ended the capsule with a search slot; it now leaves search out, as a native `TabView` without its search tab does. `GlassTabBar.searchable` and `GlassTabBar.minimizable` also take `passthroughOverPlatformView`, which only the internal layout accepted, so a bar over a map no longer has to drive that layout directly, which kept it horizontal in the strip.

  Thanks to [@JakeThomson](https://github.com/JakeThomson) for the fix (#393).

- **Vertical `GlassTabBar` asserted outside a `GlassScaffold` (fixes #394, PR #395):** In iPhone Duo's vertical bar strip, the tab bar's capsule, search field and ✕ relied on the `GlassScaffold` around them for a glass layer, so at `GlassQuality.premium` a bar placed any other way failed the `renderLink != null` assertion. Each now brings its own layer, as the horizontal bar does; under a `GlassScaffold` nothing changes.

  Thanks to [@JakeThomson](https://github.com/JakeThomson) for the fix (#395).

- **`GlassPinnedBarChrome` builder can now tell the package draws the strip (fixes #396, PR #397):** On iPhone Duo, a `GlassPinnedBarChrome` the shell has not hoisted, such as one in a nested navigator, draws the vertical bar strip itself, but `builder` still got `hoisted: false`, so a bar drawing its own capsules from it showed the back button and actions twice. The new `GlassPinnedBarChromeData.inStrip` is true whenever the chrome is laid out for the strip, which the package draws whatever `hoisted` says.

  Thanks to [@JakeThomson](https://github.com/JakeThomson) for the fix (#397).

- **iPhone Duo's vertical bar strip now follows the status cluster (fixes #404, PR #405):** The strip's first control sat at a height measured on the 27.1 simulator, so on a device, where the cluster grows with live activities and goes with the status bar, the controls no longer lined up with it. The strip's ends now come from the regions UIKit reserves for the cluster and the camera, `UIView.reservedRegions(kind: .occlusion)`, read by a small iOS plugin and updated as they change. `GlassVerticalBar.resolve` takes them as cutout `displayFeatures`, which is where Flutter will report them once it does on iOS (flutter/flutter#193025).

  Thanks to [@JakeThomson](https://github.com/JakeThomson) for the fix (#405).

- **iPhone Duo's vertical bar strip in Split View (fixes #408, PR #409):** The strip was only found where the top inset was zero and one side was inset, so in Split View the app fell back to horizontal bars. The left-hand app gets no inset for its strip at all, only `UITraitCollection.verticalBarEdge`, which the iOS plugin now reports; the shell keeps an 84pt strip on that edge and insets the content for it. Below a status bar along the top, the strip and the title row start beneath it.

  Thanks to [@JakeThomson](https://github.com/JakeThomson) for the fix (#409).

- **Submenu card touch glow was opaque white:** A layered submenu card defaulted its interaction glow to fully opaque white, so the highlight under a finger blew out the card's rows. It now uses the same theme-aware specular colour as the root menu (white at `GlassDefaults.specularLightAlpha` in dark mode, black at `GlassDefaults.specularDarkAlpha` in light mode). An explicit `GlassMenu.glowColor` still wins.

- **`GlassPullDownButton` dropped item properties when `onSelected` was set:** Wrapping each `GlassMenuItem` to report the selection rebuilt it with only a few fields, so `submenu`, `height`, `titleStyle`, `subtitleStyle`, `iconColor`, `iconSize`, `maxLines`, `enablePressScale`, `closeDelay`, `isPressed` and `isSelected` were lost. A submenu row in a pull-down button showed no chevron and opened nothing. All properties are now forwarded.

# 1.10.0

## Features

- **`GlassBarItem.spacer()` multi-capsule rendering (#245, PR #390):** A spacer now splits a pinned bar's run of shared items into separate capsules, as `ToolbarSpacer(.fixed)` does natively, where it used to assert. Across a transition each capsule follows its items, matched by `id` and otherwise by position, rather than one capsule morphing into another. A capsule the destination adds beside one buds out of it through a liquid bridge, as on iOS 27, and one it drops merges back in.

  Thanks to [@JakeThomson](https://github.com/JakeThomson) for the contribution (#390).

- **External slide-to-select on `GlassMenu` (discussion #369, PR #384):** Added `glideTo(Offset)`, `endGlide()`, and `cancelGlide()` to `GlassMenuController`. Enables external gesture recognizers (such as a long-press on an outer card) to drive menu item highlighting, selection haptics, and activation without needing direct touch ownership.

  Thanks to [@F1orian](https://github.com/F1orian) for the contribution (#384).

- **Dynamic sheet appearance with `expandedDarkColor` (PR #385):** Added optional `expandedDarkColor` parameter to `GlassModalSheet` and `GlassModalSheet.show` so presented full-height sheets and morph droplets dynamically follow system light/dark appearance switches while open.

  Thanks to [@DFelten](https://github.com/DFelten) for the contribution (#385).

- **Accessibility semantic label overrides (PR #387):** Added optional `semanticLabel` parameters across `GlassPicker`, `GlassMenu`, `GlassPopover`, `GlassTextField`, `GlassChip`, `GlassPasswordField`, `GlassSearchBar`, and `GlassSearchBarConfig` to allow custom screen reader announcements.

  Thanks to [@Ahmadre](https://github.com/Ahmadre) for the contribution (#387).

## Bug Fixes

- **Tinted `GlassBarItem` dropped the bar's `buttonSettings` (fixes #372, PR #389):** A `GlassBarItem` with a `tintColor` built its capsule's settings from scratch, so under `LiquidGlassSettings.ios27Light` it lost the outline, rim light and shadow the untinted capsules beside it kept. The tint now replaces only the body colour of the bar's button settings, hoisted and in-route.

  Thanks to [@JakeThomson](https://github.com/JakeThomson) for the fix (#389).

- **`LiquidGlassSettings.ios27Dark` over bright backdrops (fixes #373, PR #388):** From mid-grey up, `ios27Dark` lifted the backdrop and drew a light rim where the native dark material darkens it and keeps a dark outline, and over a white page it stayed white where native greys to about 184. The new `bodyShade` term pulls a bright backdrop down by its luminance squared, outline included; `ios27Dark` sets it to `0.28` and raises `rimShade` to `1`.

  Thanks to [@JakeThomson](https://github.com/JakeThomson) for the fix (#388).

- **Screen reader, dynamic type, and Reduce Motion pass (PR #387):** Exposed missing button semantics and dismiss actions on menu/popover barriers and plain triggers; prevented chip delete buttons from merging into name text; allowed `GlassPicker` to grow with large system fonts; and honored Reduce Motion across toasts, page controls, and searchable tabs.

  Thanks to [@Ahmadre](https://github.com/Ahmadre) for the contribution (#387).

- **Controlled `GlassSwitch` state synchronization (PR #383):** Fixed visual state desynchronization when `widget.value` is unchanged or rejected by the parent. Reconciles the position controller to authoritative `widget.value` after gestures and settles thickness bloom correctly.

  Thanks to [@sbezhuk](https://github.com/sbezhuk) for the fix (#383).

- **One screen-reader node per control (issue #381):** Every interactive control now surfaces as a single semantics node carrying its label, role, state, tap and focus. Previously `GlassFocusRegion` split its focus semantics into a second node — unlabelled on switches, icon buttons, tabs, steppers and button groups (an extra TalkBack stop), and a repeat of the visible text on segments, chips and menu rows (read twice by VoiceOver). The drag detectors on `GlassSegmentedControl` and `GlassSwitch`, and the inner detector on `GlassListTile`, no longer add unlabelled scroll/tap nodes either.
  - An explicit label (`GlassButton.label`, `GlassSegment.semanticLabel`, `GlassMenuItem.title`, …) now replaces the control's visible text instead of being announced alongside it, as `GlassButton.label` documents.
  - `GlassMenuItem.subtitle` is announced as the row's value; `GlassListTile.onLongPress` is reachable by screen readers.
  - `GlassChip`'s delete button defaults to "Remove ‹label›" instead of being unnamed.
  - `canRequestFocus: false` is now honoured; it was silently overridden, so such controls still took keyboard focus.

  Thanks to [@cosmeao](https://github.com/cosmeao) for the detailed report and reproduction (#381).

---

For `1.9.0` and earlier history see [CHANGELOG_ARCHIVE.md](https://github.com/sdegenaar/liquid_glass_widgets/blob/main/CHANGELOG_ARCHIVE.md) or the [GitHub Releases page](https://github.com/sdegenaar/liquid_glass_widgets/releases).
