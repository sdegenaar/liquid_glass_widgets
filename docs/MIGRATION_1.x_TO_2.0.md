# Migration Guide: Upgrading from 1.x to 2.0.0

`liquid_glass_widgets` `2.0.0` completes the transition to native iOS 26 / iOS 27 HIG defaults, migrates to Flutter `>=3.50.0` (`cupertino_ui`), and removes transitional `1.x` shims that were deprecated during the `1.x` release cycle.

Every replacement below is **already available in `1.37.0+`**, so you can adopt all of them incrementally on `1.x` before bumping to `2.0.0`.

---

## Summary of Breaking Changes

| 1.x API / Behaviour | 2.0.0 Replacement / New Default | Available in 1.x? |
|---|---|---|
| Flutter `>=3.41.0` (`package:flutter/cupertino.dart`) | Flutter `>=3.50.0` (`cupertino_ui`) | Prepare on 1.x |
| `GlassCard` | `GlassContainer.card(...)` | Yes (`@Deprecated` in 1.x) |
| `GlassSheet` | `GlassModalSheet` / `GlassModalSheet.show(...)` | Yes (`@Deprecated` in 1.x) |
| `showGlassActionSheet` | `showGlassConfirmationDialog(...)` | Yes (`@Deprecated` in 1.x) |
| `GlassChip` | `GlassToggle.button(...)` or capsule `GlassButton.custom` | Yes (`@Deprecated` in 1.x) |
| `GlassToast` (`GlassToastPosition`, `GlassToastType`, `GlassToastAction`) | `GlassDialog` or app-level `GlassContainer` banner | Yes (`@Deprecated` in 1.37.0) |
| `GlassStyle.classic`, `GlassThemeData.classic()`, `GlassThemeVariant.classic*`, `GlassThemeSettings.classic*`, `LiquidGlassSettings.classic*` | `GlassStyle.ios27` (default) or `GlassStyle.ios26` (+ `ios27*` / `ios26*` presets) | Yes (`@Deprecated` in 1.37.0) |
| `GlassNavBarRegistration.presentSheet` | Hoisted `GlassBarItem.sheet` presents out of the shell capsule directly | Yes (`@Deprecated` in 1.x) |
| Content containers default to `GlassSurfaceStyle.glass` | `GlassSurfaceStyle.solid` default for cards, grouped lists, date pickers, and `GlassModalSheet` content (`#514`) | Opt-in on 1.x today |
| `GlassAppBar.pinned(...)` is a named constructor | `GlassAppBar(...)` uses pinned `GlassBarItem` clusters by default; widget-based leading/actions moves to a legacy constructor | Opt-in on 1.x today |
| Lone `GlassBarItemBackground.shared` item is `46 pt` | Unified to `44 pt` on both sides, matching the back button and native iOS 26/27 | — |
| `GlassTabBar.bottom` stretches full width for 2–3 tabs | Intrinsic compact capsule width by default for `<= 3` tabs (matches native `UITabBar`) | Opt-in via `tabWidth:` on 1.x |
| Manual body spacing for `GlassScaffold` bars | Automatic live safe-area publishing into `GlassScaffold.body` (`#503`) | — |

---

## Step-by-Step Upgrade Checklist

### 1. Replace Deprecated `1.x` Widgets and Styles

Run `flutter analyze` on `1.37.0+` to locate every deprecated symbol in your app and migrate them one by one:

#### `GlassCard` → `GlassContainer.card`
```dart
// BEFORE (1.x)
GlassCard(
  padding: const EdgeInsets.all(16),
  child: const MyContent(),
)

// AFTER (1.37+ / 2.0)
GlassContainer.card(
  padding: const EdgeInsets.all(16),
  child: const MyContent(),
)
```

#### `GlassSheet` → `GlassModalSheet`
```dart
// BEFORE (1.x)
GlassSheet.show(
  context: context,
  builder: (context) => const MySheetBody(),
);

// AFTER (1.37+ / 2.0)
GlassModalSheet.show(
  context: context,
  detents: const {GlassSheetDetent.fitted}, // or {medium, large}
  builder: (context) => const MySheetBody(),
);
```

#### `showGlassActionSheet` → `showGlassConfirmationDialog`
```dart
// BEFORE (1.x)
showGlassActionSheet(
  context: context,
  title: 'Delete Draft?',
  actions: [
    GlassActionSheetAction(
      label: 'Delete',
      isDestructive: true,
      onPressed: _delete,
    ),
  ],
);

// AFTER (1.37+ / 2.0)
showGlassConfirmationDialog(
  context: context,
  morphFrom: anchor, // Optional GlassMorphAnchor for source-anchored iOS 26/27 popover
  title: 'Delete Draft?',
  actions: [
    GlassConfirmationDialogAction(
      label: 'Delete',
      isDestructive: true,
      onPressed: _delete,
    ),
  ],
);
```

#### `GlassChip` → `GlassToggle.button`
```dart
// BEFORE (1.x)
GlassChip(
  label: 'Favorites',
  selected: _favoritesOnly,
  onSelected: (v) => setState(() => _favoritesOnly = v),
)

// AFTER (1.37+ / 2.0)
GlassToggle.button(
  label: 'Favorites',
  value: _favoritesOnly,
  onChanged: (v) => setState(() => _favoritesOnly = v),
)
```

#### `GlassToast` → Native Apple HIG Patterns
`GlassToast` was an Android/Material snackbar pattern without a native iOS/iPadOS Liquid Glass counterpart. Replace blocking notifications with `GlassDialog.show`, and non-blocking inline feedback with a `GlassMaterialize`-wrapped `GlassContainer` pill positioned at the top or bottom of your layout.

#### `GlassStyle.classic` → `GlassStyle.ios27` / `GlassStyle.ios26`
Remove `GlassThemeData.classic()` and any `classicLight` / `classicDark` / `classicTabBar` / `classicIndicator` preset references. `GlassThemeData()` (defaulting to `GlassStyle.ios27`) and `GlassThemeData.ios26()` provide calibrated iOS 27 and iOS 26 optics.

---

### 2. Prepare for `GlassSurfaceStyle.solid` Content Defaults (`#514`)

In `2.0.0`, content-layer containers switch their default `surfaceStyle` from `GlassSurfaceStyle.glass` to `GlassSurfaceStyle.solid`, matching Apple's HIG rule that Liquid Glass belongs exclusively to the floating navigation and control layer:

- `GlassContainer.card`
- `GlassGroupedSection` & `SliverGlassGroupedSection`
- `GlassReorderableList.grouped`
- `GlassDisclosureGroup.standalone`
- `GlassDatePicker` & `GlassMultiDatePicker`
- `GlassModalSheet` content (publishes `InheritedGlassSurfaceStyle(surfaceStyle: GlassSurfaceStyle.solid)` so nested inputs, buttons, and toggles inside sheets do not double-refract during drags)

**To opt in on `1.x` today:**
- Pass `surfaceStyle: GlassSurfaceStyle.solid` on cards, grouped sections, and date pickers.
- Wrap `GlassModalSheet` content in `InheritedGlassSurfaceStyle(surfaceStyle: GlassSurfaceStyle.solid, child: ...)`.

**To keep refractive glass on a specific surface in `2.0.0`:**
- Pass `surfaceStyle: GlassSurfaceStyle.glass` explicitly on that container. `GlassContainer()` (the base constructor) remains glass by default.

---

### 3. Adopt `GlassAppBar.pinned` and `GlassNavigationShell`

In `2.0.0`, data-driven `GlassBarItem` clusters (`GlassAppBar.pinned`) become the default `GlassAppBar(...)` constructor so every screen automatically gets native iOS 26/27 pinned chrome, gel morph transitions, in-place action morphs, and back-button long-press history menus.

Migrate widget-based `GlassAppBar(leading: ..., actions: [...])` bars to `GlassAppBar.pinned(leading: [GlassBarItem...], actions: [GlassBarItem...])` inside a `GlassNavigationShell` now on `1.x`.

Also note two subtle geometry refinements landing in `2.0.0`:
- Lone `GlassBarItemBackground.shared` items unify to `44 pt` (matching the back button) instead of `46 pt`.
- `GlassTabBar.bottom` with `<= 3` tabs defaults to native compact capsule width (roughly `94 pt` per tab) when `tabWidth` is omitted; pass an explicit `tabWidth` if you want full-width stretching.

---

### 4. Automatic Safe-Area Publishing in `GlassScaffold` (`#503`)

In `2.0.0`, `GlassScaffold` publishes live top app-bar and bottom bar occupancy through `GlassScaffold.body`'s `MediaQuery.padding`, so `ListView` and `SliverSafeArea` clear floating bars automatically without manual top/bottom spacer padding. When upgrading to `2.0.0`, remove duplicate manual `padding: EdgeInsets.only(top: ..., bottom: ...)` spacers that were added solely to clear `GlassAppBar` or `GlassTabBar`.

---

### 5. Flutter `>=3.50.0` & `cupertino_ui`

`2.0.0` raises the minimum Flutter SDK constraint to `>=3.50.0` and migrates internal imports from the deprecated `package:flutter/cupertino.dart` barrel to standalone `cupertino_ui`. Ensure your app targets Flutter `>=3.50.0` before upgrading to `2.0.0`.
