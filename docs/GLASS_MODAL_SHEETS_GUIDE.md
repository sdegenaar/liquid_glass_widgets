# Complete Guide to GlassModalSheet (Ultimate Edition)

This is the ultimate, 101% recursive technical reference for the `GlassModalSheet` widget. It documents every parameter, architectural decision, gesture logic, and internal communication protocol. No information is omitted.

---

## 1. Core Lifecycle & Navigation
Settings for the primary content and the sheet's basic behavior.

| Parameter | Type | Default | What it does (Technical Detail) |
| :--- | :--- | :--- | :--- |
| `child` | `Widget` | **Required** | The primary payload widget. Wrapped in a `RepaintBoundary` and `Material` for performance and consistent elevation rendering. |
| `builder` | `WidgetBuilder` | **Required** | (In `show`) Deferred builder to ensure `BuildContext` is available for theme lookups inside the sheet. |
| `initialState` | `GlassSheetState` | `half` | Sets the initial `ValueNotifier<GlassSheetState>` value. Triggers haptic feedback immediately on mount if `peek` or `hidden`. |
| `mode` | `GlassSheetMode` | `dismissible` | Logic gate for the state machine. `dismissible` allows `resolveTarget` to include `hidden`. `persistent` clamps `minState` to `peek`. |
| `controller` | `GlassModalSheetController?` | `null` | A synchronization bridge. Attaches to `_GlassModalSheetState` to provide imperative access to the underlying `AnimationController`. |
| `onStateChanged` | `ValueChanged?` | `null` | Emits when `_currentState` changes. Fired *after* state update but *before* snap animation completes. |
| `padding` | `EdgeInsetsGeometry?` | `null` | Insets the content and counts toward its fitted height. The drag handle overlays the top 44 logical pixels. |
| `barrierColor` | `Color?` | `null` | (In `show`) Optional scrim color for the modal barrier. When `null`, resolves brightness-aware (`0x2B000000` light / `0x6D000000` dark under `ios26` / `ios27`, or `GlassDefaults.barrierColor` / `black54` under `classic`). |
| `isDismissible` | `bool` | `true` | (In `show`) Controls `barrierDismissible`. If `true`, the `Scaffold` background triggers `snapToState(GlassSheetState.hidden)`. |
| `useRootNavigator` | `bool` | `false` | (In `show`) If true, pushes the modal onto the top-level `Navigator`, bypassing local navigation stacks. |
| `barrierLabel` | `String?` | `null` | (In `show`) Accessibility label for the modal barrier. When `null`, uses `CupertinoLocalizations.modalBarrierDismissLabel` if the app provides one, else `'Dismiss'`. |
| `canDismiss` | `bool Function()?` | `null` | Asked before the sheet hides (swipe down, barrier tap, drag-handle screen-reader tap, or the controller's `snapToState(hidden)`); returning `false` settles it back at its detent. `show` answers it from the route, so a `PopScope(canPop: false)` inside the sheet keeps it open and receives `onPopInvokedWithResult(false, null)`. |
| `morphFrom` | `GlassMorphAnchor?` | `null` | (In `show`) Presents by morphing out of a `GlassMorphTrigger` instead of sliding up. The anchor both locates the trigger and empties it for the duration. |
| `morphFromRect` | `Rect?` | `null` | (In `show`) For triggers that can't be wrapped — an explicit global rect. The trigger stays painted, so the anchor blob is suppressed and the droplet blooms from the rect's centre. Mutually exclusive with `morphFrom`. |
| `morphSpeed` | `MorphSpeed` | `normal` | (In `show`) Spring profile for the morph. `normal` is the 375 ms iOS 26 native-parity profile. Also sizes the route transition so the page stays mounted for the whole morph. |
| `morphFollowsFingerSideways` | `bool` | `true` | (In `show`) Whether a morphed sheet being swiped away follows the finger left and right, as iOS 26 does. `false` keeps the swipe-away on the vertical axis: the card only falls and shrinks. |
| `sheetAnimationStyle` | `AnimationStyle?` | `null` | (In `show`) Customizes the slide presentation's `duration`, `reverseDuration`, `curve`, and `reverseCurve` (defaults to 500 ms `Curves.easeOutQuart` each way). Ignored while a morph (`morphFrom` / `morphFromRect`) is running, which uses its own spring; still applies when the morph falls back to the slide. |
| `sizing` | `GlassSheetSizing` | `automatic` | Mirrors SwiftUI `.presentationSizing(_:)` on regular-width viewports (`>= 600 pt`, iPadOS / macOS / desktop): `GlassSheetSizing.form` (`580 × 660 pt`), `GlassSheetSizing.page` (`52 pt` H / `32 pt` V margins capped at `928 pt`), `GlassSheetSizing.fitted` / `fittedWith(...)` (shrink-wraps both axes), or `GlassSheetSizing.fixed(width:, height:)`. Presents as a centred floating card (`32 pt` corners) for single-stop modals or a width-capped bottom sheet when explicit multi-stop detents are supplied, respecting `placement` (`center`/`leading`/`trailing`, RTL-aware) and `morphFrom` transitions. Falls back to full-width bottom sheets on compact widths (`< 600 pt`). |

---

### Fit a bottom sheet to its content

Pass `detents: const {GlassSheetDetent.fitted}` to `GlassModalSheet.show`, an
embedded `GlassModalSheet`, or `GlassModalSheetScaffold`. The sheet's height
follows its content. It is never taller than `fullSize`; `halfSize` has no
effect. A scrollable body handles longer content. Include any safe-area or
keyboard padding your content needs.

`GlassSheetDetent.fitted` must be the only detent, in
`GlassSheetMode.dismissible`. The sheet opens at its fitted height for any
`initialState` except `hidden`, and reports `GlassSheetState.half`.

```dart
GlassModalSheet.show<void>(
  context: context,
  detents: const {GlassSheetDetent.fitted},
  builder: (context) {
    final scroll = ScrollControllerProvider.of(context)!;
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        controller: scroll.controller,
        physics: scroll.physics,
        padding: const EdgeInsets.fromLTRB(20, 44, 20, 16),
        child: const Text('Your changes have been saved.'),
      ),
    );
  },
);
```

For a fitted sheet that is always opaque, add
`surfaceStyle: GlassSurfaceStyle.solid`. The sheet stays opaque while it
slides in, moves, resizes and slides out. With `morphFrom`, the droplet starts
as glass and the opaque fill fades in as it grows:

```dart
GlassModalSheet.show<void>(
  context: context,
  detents: const {GlassSheetDetent.fitted},
  surfaceStyle: GlassSurfaceStyle.solid,
  builder: (context) => const MySheetBody(),
);
```

The drag handle overlays the top of the content and keeps the sheet at least
44 logical pixels tall while it shows. For a larger minimum height, wrap the
content in a `ConstrainedBox`:

```dart
builder: (context) => ConstrainedBox(
  constraints: const BoxConstraints(minHeight: 240),
  child: const MySheetBody(),
),
```

### Sizing on iPadOS and macOS (`GlassSheetSizing`)

Pass `sizing:` to `GlassModalSheet.show` (mirroring SwiftUI `.presentationSizing(_:)`) to size modals idiomatically on regular-width viewports (`>= 600 pt`, iPadOS / macOS / desktop) while keeping full-width bottom sheets on compact phones (`< 600 pt`):

```dart
GlassModalSheet.show<void>(
  context: context,
  sizing: GlassSheetSizing.form, // 580 × 660 pt centred floating card (32 pt corners)
  // Alternatives:
  // - GlassSheetSizing.page (52 pt H / 32 pt V margins, max 928 pt wide)
  // - GlassSheetSizing.fitted / GlassSheetSizing.fittedWith(maxWidth: 480)
  // - GlassSheetSizing.fixed(width: 460, height: 520)
  builder: (context) => const AccountSettingsForm(),
);
```

- **Single-stop modals** (default `detents: null` or a single detent) render as a centred floating card with `32 pt` continuous corners, honouring `placement` (`center` / `leading` / `trailing`, RTL-aware) and `morphFrom` droplet transitions.
- **Explicit multi-stop detents** (e.g. `{GlassSheetDetent.medium, GlassSheetDetent.large}`) keep bottom-anchored sheet behaviour capped to the resolved `sizing` width.

## 2. Mastering Content & Interaction (The Pro Way)
To make your content feel integrated with the "Liquid Glass" system, use these advanced techniques.

### 2.1. Scrolling Synchronization
If you have a list inside the sheet, you MUST use the provided scroll controller for a seamless experience:
```dart
final scrollData = ScrollControllerProvider.of(context);
return ListView(
  controller: scrollData?.controller, // Syncs list scrolling with sheet dragging
  physics: scrollData?.physics,       // Ensures smooth snapping
  children: [...],
);
```

### 2.2. Reactive UI (Morphing UI)
You can animate your own widgets based on how much the sheet is open:
```dart
final state = GlassModalSheetStateProvider.of(context);
final progress = state?.progress ?? 0.0; // 0.0 (Peek) to 1.0 (Full)

return Opacity(
  opacity: progress, // Fade in content as the sheet expands
  child: MyComplexWidget(),
);
```

### 2.3. Smart Silence (`suppressInteractionOnChildren`)
When you have buttons or cards inside the sheet:
- `false` (Default): Touching a button will also trigger the sheet's "squeeze" scale effect. Good for a very fluid, "jiggly" feel.
- `true`: Touching a button will only trigger the button's own effect. The sheet stays stable. **Recommended for complex forms and Maps-style UI.**

### 2.4. Communication with InteractionNotification
You can control the sheet's behavior from deep within the widget tree. Children can dispatch a notification to tell the sheet "I am being touched, don't jitter!".

```dart
// Children (Buttons/Sliders) can do this to silence the sheet's scale effects
InteractionNotification(event).dispatch(context);
```

*Internal Logic:* When `suppressInteractionOnChildren` is `true`, the sheet listens for this notification. If caught, it sets `_suppressScalingForSession = true`, forcing the `interactionScale` to `1.0` and `stretch` to `0.0` for the remainder of the pointer session.

### 2.5. Solid Controls & Chips Inside Sheets (`1.x` Opt-In)
Because `GlassModalSheet` already renders its own refractive glass surface, nesting glass-mode controls (`GlassToggle.button`, `GlassButton`, `GlassIconButton`, `GlassTextField`, `GlassSearchBar`, `GlassTextArea`, `GlassPasswordField`, or `GlassPicker`) directly inside a sheet can cause double-refraction distortion and allocate per-control backdrop shader layers during sheet drags.

A sheet with `surfaceStyle: GlassSurfaceStyle.solid` does this for you: it publishes `GlassSurfaceStyle.solid` to its content. A glass sheet publishes nothing. To get solid controls on a glass sheet in `1.x`, wrap dense sheet content in `InheritedGlassSurfaceStyle(surfaceStyle: GlassSurfaceStyle.solid, ...)`:

```dart
GlassModalSheet.show(
  context: context,
  builder: (sheetContext) => InheritedGlassSurfaceStyle(
    surfaceStyle: GlassSurfaceStyle.solid,
    child: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            GlassToggle.button(label: 'All', value: true, onChanged: (_) {}),
            GlassToggle.button(label: 'Favorites', value: false, onChanged: (_) {}),
            GlassToggle.button(label: 'Recent', value: false, onChanged: (_) {}),
          ],
        ),
        const SizedBox(height: 16),
        GlassButton.custom(
          onTap: () => Navigator.of(sheetContext).pop(),
          child: const Text('Apply'),
        ),
      ],
    ),
  ),
);
```

- Every descendant input, picker, chip, and button whose `surfaceStyle` is `null` (the default) automatically inherits `GlassSurfaceStyle.solid` — rendering zero-shader `tertiarySystemFill` wells/buttons instead of allocating per-control glass layers.
- Individual controls inside the sheet can still opt back into glass explicitly by passing `surfaceStyle: GlassSurfaceStyle.glass`.
- `GlassSwitch`, `GlassSlider`, and `GlassSegmentedControl` only lift into glass while touched or dragged, so they work cleanly inside a solid-scoped sheet as well.
- Wrapping `GlassModalSheet` content in `InheritedGlassSurfaceStyle(surfaceStyle: GlassSurfaceStyle.solid)` is scheduled to become the default in `2.0.0` (see `docs/ROADMAP.md`).

---

## 3. Advanced Geometry & Morphing
This is where you configure the physical shape-shifting "Apple Maps" effect.

### Dimensions & Gaps
| Parameter | Type | Default | What it does (Technical Logic) |
| :--- | :--- | :--- | :--- |
| `halfSize` | `double` | `0.525` | `(x > 1.0 ? x / screenHeight : x)`. Resolves to absolute pixels if > 1.0, otherwise fraction. |
| `fullSize` | `double?` | `null` | If `null`, defaults to `(screenHeight - 90) / screenHeight` to mimic iOS system page sheets. |
| `peekSize` | `double` | `90.0` | Minimum visible height. `> 1.0` = absolute pixels; `≤ 1.0` = fraction of screen height. In `persistent` mode, this is the floor for all gestures. |
| `horizontalMargin` | `double` | `8.0` | Base side margin. Lerps to `0.0` during the last 20% of the expansion to `full`. |
| `peekHorizontalMargin`| `double?` | `null` | If provided, margin lerps from this value to `horizontalMargin` during Peek→Half transition. |
| `bottomMargin` | `double` | `8.0` | Base bottom margin. In `full` state, lerps to `-extraHeight` to hide the bottom rounded edge. |
| `peekBottomMargin` | `double?` | `null` | Distance from bottom in Peek state. Allows "Floating Pill" look. |
| `peekWidth` | `double?` | `null` | If set, `hPad` is calculated as `(screenWidth - peekWidth) / 2`. Morphs to full width on expansion. |

### Corner Rounding (Border Radius)
*Tip: Null values trigger `GlassThemeHelpers.resolveAdaptiveRadius`, which fetches system-level corner radius values (e.g., iPhone 15 Pro Max = 53.0).*

| Parameter | Type | Default | What it does (Technical Logic) |
| :--- | :--- | :--- | :--- |
| `topBorderRadius` | `double?` | `null` | Radius for Half state. Multiplied by `interactionScale` during touch. |
| `bottomBorderRadius` | `double?` | `null` | Radius for Half state. Lerps to `bottomRadiusFull` during expansion. |
| `peekTopBorderRadius` | `double?` | `null` | Specific top radius for Peek. Morphs to `topBorderRadius` via `Curves.easeOut`. |
| `peekBottomRadius` | `double?` | `null` | Specific bottom radius for Peek. Morphs to `bottomBorderRadius`. |
| `fullTopBorderRadius` | `double?` | `46.0` | Target radius for `full` state. Usually smaller than `adaptive` for a tighter look. |
| `fullBottomBorderRadius`| `double?` | `null` | Target bottom radius for `full`. Defaults to `bottomBorderRadius` if null. |

### Morphing from a Trigger (Liquid Morph Engine)

`GlassModalSheet.show(morphFrom:)` swaps the slide-up entrance for the iOS 26 `glassEffectID` morph: the trigger empties, a glass droplet detaches and inflates along a J-curve, and lands exactly on the sheet's resting frame. Dismissing reverses it.

Wrap the trigger in a `GlassMorphTrigger` and hand its anchor to `show()`:

```dart
GlassMorphTrigger(
  builder: (context, anchor) => GlassButton(
    onTap: () => GlassModalSheet.show(
      context: context,
      morphFrom: anchor,
      builder: (context) => const MySheetBody(),
    ),
    child: const Icon(CupertinoIcons.add),
  ),
)
```

Everything after the morph is unchanged — detents, drag, snap, and the controller all behave exactly as they do for a slide-presented sheet. Only the presentation differs.

**Why the wrapper.** A `GlobalKey` can locate the trigger but not hide it, and nothing in Flutter lets one widget hide another it doesn't own. A trigger that keeps painting while the droplet inflates on top of it reads as a duplicated button rather than a morph — so `GlassMorphTrigger` owns the key *and* the opacity. The child paints nothing while the sheet is presented, and is restored the instant the droplet is caught, displaced by the spring's closing momentum so it visibly takes the hit. Use `morphFromRect` when the trigger can't be wrapped: the morph still runs, but the anchor blob is suppressed and the droplet blooms from the rect's centre instead of stretching a teardrop out of it.

**What it lands on.** The droplet aims at the *initial detent's* resting frame, resolved through `SheetGeometry.positionForState` — the same call the sheet's own render metrics use — and takes on that detent's surface, so a glass `medium` sheet hands off to glass and an opaque `large` sheet hands off to colour. A `surfaceStyle: GlassSurfaceStyle.solid` sheet hands off to colour at any detent: its droplet is glass, and the opaque fill fades in as it grows. At the settled instant the droplet and the sheet occupy the identical frame, and the real sheet (mounted underneath the whole time, never inserted late) takes over.

**Which dismissals morph back.** All of them. A dismissal that leaves the sheet at rest — barrier tap, close button, back gesture, `Navigator.pop()`, or `controller.snapToState(hidden)` — morphs back from the sheet's *current* resting detent frame (matching its live margins, bottom offset, corner radii, and fill even after dragging `half` → `full` or `half` → `peek`). A swipe morphs from wherever the finger let go, and the release hands that exact frame to the morph rather than snapping back to the resting one first. A swipe released short of the dismiss threshold springs back to the detent, full size and centred, carrying the finger's release momentum into the spring.

**How a swipe behaves.** Below the lowest detent the sheet follows the finger on both axes and shrinks with the vertical travel. The curve is measured off iOS 26 (cursor-tracked through iPhone Mirroring) and normalised by the *card's* height, so a small panel shrinks faster per pixel than a tall sheet:

- **The shrink pivots at the grabbed point**, carried down with the fall, so the content under your finger stays under your finger. The gain is 0.64 of scale per card height dragged — below 1.0, the fall always outruns the shrink, so the card's underside never lifts into view.
- **One damped travel drives both fall and scale**: 1:1 to 0.48 of the card's height, then rubber-banding toward a 0.33 scale floor — a long drag parks the card near the bottom instead of posting it off screen. The sheet's own position keeps tracking 1:1 underneath, so the dismiss threshold is unaffected.
- **The sideways axis opens once the dismissal is under way** (`kTouchSlop` of travel past the detent — before that a wobble belongs to the jelly-follow stretch), anchored at the crossing. The card then chases the finger through a stiff critically-damped tracking spring — fast sweeps visibly trail, slow drags read as 1:1 — toward a positional target: free while the card has room, pinned at the screen edge with a few points of give. Resistance follows where the card *is*, not how far the finger has moved.

**Only morphed sheets do this.** The interactive shrink belongs to the presentation, not to the detents — the same split iOS draws between its zoom transition and `UISheetPresentationController`, whose detents "resize from one edge while the other three remain fixed" and so cannot express it. A sheet presented without `morphFrom` keeps the plain slide-away dismissal unchanged.

**When it falls back.** The teardrop neck is an Impeller-only SDF metaball blend, and a morph without it — two glass shapes and no bridge — reads worse than the slide it replaces. So the sheet presents with its ordinary `SlideTransition` on Skia/web (`ImageFilter.isShaderFilterSupported == false`), in `GlassQuality.minimal`, and under `platformViewBackdrop`. Reduce Motion is handled by the engine itself, which swaps in its instant spring.

Leave `morphFrom` / `morphFromRect` null and nothing about the presentation changes.

---

## 4. Visual Glass Effects & Material States
Configure the realism of the glass and how it turns into a solid color.

| Parameter | Type | Default | What it does (Simple Terms) |
| :--- | :--- | :--- | :--- |
| `settings` | `LiquidGlassSettings?` | `null` | Main glass material recipe (blur, thickness, lighting). |
| `quality` | `GlassQuality?` | `null` (`premium` on `ios27`/`ios26`, `standard` on `classic`) | Rendering engine: Premium, Standard, or Minimal (auto-caps to `standard` on Skia/Web). |
| `surfaceStyle` | `GlassSurfaceStyle` | `glass` | `glass`: glass that turns opaque toward the large detent, as the rows below describe. `solid`: opaque at every detent and while it moves, in `expandedColor` / `expandedDarkColor`. `fillThreshold`, `fillTransition` and the per-state overrides then do not change the surface. |
| `expandedColor` | `Color?` | `null` | Solid background color used in Full state when opaque, and at every detent when `surfaceStyle` is `solid`. Defaults to `#F2F2F7` (white in `GlassStyle.classic`). |
| `expandedDarkColor` | `Color?` | `null` | `expandedColor` in dark mode. Defaults to `expandedColor`, then `#1C1C1E`. |
| `fillThreshold` | `double` | `0.60` | At what point (0 to 1) the glass starts turning into a solid color. |
| `fillTransition` | `GlassFillTransition` | `fade` | `fade` takes 200 ms, `gradual` follows drag distance, and `instant` switches immediately. |
| `forceSpecularRim` | `bool` | `false` | **Critical for Web/Skia**: Forces the shiny edge highlight. |

### Per-State Overrides
- `peekSettings`: Custom glass material specifically for the `peek` state.
- `halfSettings`: Custom glass material specifically for the `half` state.
- `fullSettings`: Custom glass material specifically for the `full` state.

---

## 5. Interaction & Tactile Feedback
| Parameter | Type | Default | What it does (Simple Terms) |
| :--- | :--- | :--- | :--- |
| `interactionScale` | `double` | `1.01` | How much the sheet "squeezes" on touch. |
| `enableInteractionGlow` | `bool` | `true` | Dynamic light glow following your touch point. |
| `enableSaturationGlow` | `bool` | `true` | Saturation pulse on the entire sheet background on touch. |
| `glowColor` | `Color?` | `null` | Custom color for the tactile glare. |
| `glowRadius` | `double` | `1.5` | Size of the touch glare effect. |

---

## 6. Headers, Polish & Content
| Parameter | Type | Default | What it does (Simple Terms) |
| :--- | :--- | :--- | :--- |
| `showDragIndicator` | `bool` | `true` | Toggle the horizontal grab handle at the top. |
| `dragIndicatorColor` | `Color?` | `null` | Custom color for the grab handle bar. |
| `dragIndicatorWidth` | `double?` | `null` (`60.0` on `ios27`; `36.0` on `ios26`/`classic`) | Width of the grab handle pill in logical pixels. |
| `dragIndicatorHeight` | `double?` | `null` (`4.0` on `ios27`; `5.0` on `ios26`/`classic`) | Thickness of the grab handle pill in logical pixels. |
| `dragIndicatorTopPadding` | `double?` | `null` (`6.0` on `ios27`; `5.0` on `ios26`/`classic`) | Gap between the sheet's top edge and the grab handle pill. |
| `dragIndicatorSemanticLabel` | `String?` | `null` | Screen-reader label for the grab handle. Defaults to `'Drag handle'`; pass a localized string. |
| `dragIndicatorSemanticHint` | `String?` | `null` | Screen-reader hint for the grab handle. Defaults to `'Swipe down to dismiss'`; pass a localized string. |
| `enableTopFade` | `bool` | `false` | Gradient fade-out at the top edge in Full state. |
| `topFadeHeight` | `double` | `40.0` | Depth of the top fade-out zone. |
| `maintainContentGlass` | `bool` | `true` | Keep items glassy even if background becomes solid. |
| `fullStateContentSettings` | `Settings?` | `null` | Glass look for inner items specifically in Full state. |

---

## 7. Physics & Drag Mechanics
| Parameter | Type | Default | What it does (Technical Logic) |
| :--- | :--- | :--- | :--- |
| `stretch` | `double` | `0.5` | Multiplier for the rubber-band effect when dragging beyond the 1.0 (Full) or 0.0 (Hidden/Peek) bounds. |
| `resistance` | `double` | `0.08` | Exponential decay factor for dragging. Higher = more force needed to move off-state. |
| `minDetentResistance` | `double?` | `null` | Resistance below the smallest detent only. `null` uses `resistance`. `0` stops the drag at the smallest detent, so a `persistent` sheet used as always-visible chrome cannot be pulled under the screen edge. |
| `snapThreshold` | `double` | `0.4` | Percentage of the distance between two states (e.g. Half to Full) needed to trigger a snap. |
| `velocityThreshold` | `double` | `700.0` | Points per second. If drag ends with velocity > this, we jump states regardless of position. |
| `enablePeek` | `bool?` | `null` | Logic override. If `null`, derived from `mode` (`persistent` = true). |

---

## 8. The Brain: Inside SheetSnapshot & Geometry
The internal "Mechanics" engine uses these concepts to decide where to snap.

### SheetSnapshot (Current State Data)
- `state`: The current `GlassSheetState` enum.
- `position`: Vertical position (0.0 at screen bottom, 1.0 at screen top).
- `velocity`: Movement speed in pixels/second (signed: positive is upwards).
- `screenSize`: Cached `Size` used for fraction-to-pixel conversions.
- `expandProgress`: Computed getter: `(pos - halfPos) / (fullPos - halfPos)`.

### The Gesture Arena
The `GestureArena` coordinates between the sheet and its scrollable children:
1. **Handle Drag**: Triggered if touch starts in the top 44px of the sheet. Bypass scroll logic.
2. **Content Drag**: Triggered if touch starts on sheet background.
3. **Scroll Redirection**: 
   - If `state == full`: 
     - Swipe Up: Always scrolls the list (`GesturePhase.scrolling`).
     - Swipe Down: If `scrollController.offset > 0`, scrolls list. If at `0.0`, claims gesture for sheet (`GesturePhase.contentDrag`).
   - If `state != full`: Sheet always claims the gesture.

### The Physics Simulation
The sheet uses a `SpringSimulation` for all snapping:
- `mass: 1.0`
- `stiffness: 220.0`
- `damping: 30.0`
This creates the signature "Liquid" snap that feels firm yet bouncy.

---

## 9. Render Metrics & Logic (The Math)
Every frame, `_calculateMetrics` computes the visual state based on `_currentPosition`.

### Layer Opacity Transition
This applies to the default `surfaceStyle: GlassSurfaceStyle.glass`. A `solid` sheet skips it: its fill is opaque in `expandedColor` at every position, and its glass effects are set to zero under the fill, so the premium renderer skips its glass pass.
- **Below Half**: Lerps between `peekSettings` and `halfSettings`.
- **Above Half**: 
  - With `GlassFillTransition.fade` (default), crossing `fillThreshold` starts a 200 ms ease-in-out fade. To avoid flicker, the fade reverses from its current opacity only when expansion drops below `fillThreshold - 0.04` or returns to half. Reduce Motion skips the fade.
  - `GlassFillTransition.gradual` follows a `Curves.easeInOutCubic` curve starting at `fillThreshold` and reaches full opacity shortly before the large detent.
  - If `GlassFillTransition.instant`: Opacity snaps from 0.0 to 1.0 at exactly `fillThreshold`.

### Geometric Lerping
- `hPad`: side margin. Lerps to 0 during expansion.
- `effectiveBottom`: bottom margin. Lerps to `-extraHeight` (negative) to hide the bottom rounding of the sheet under the screen edge.
- `effectiveHeight`: Total widget height. Calculated as `targetVisualHeight - effectiveBottom`.

---

## 10. Performance & Rendering Tiers
The system uses an adaptive resolution engine to ensure 120fps on ProMotion displays while falling back gracefully on low-end hardware.

| Quality | Tech Behind It | Performance Impact | Best Used For |
| :--- | :--- | :--- | :--- |
| **Minimal** | `BackdropFilter` | Very Low | Legacy Skia/Web where custom shaders are slow. Uses basic RRect clipping. |
| **Standard** | `LiquidGlass` Shader | Low | Optimized fragment shader. Handles blur and tint in one pass. |
| **Premium** | `LiquidSuperellipse` | Medium-High | Deeply math-heavy. Uses `RoundedSuperellipseBorder` for "Squircle" edges. |

### The Quality Priority Chain (5 Levels)
Resolved via `GlassThemeHelpers.resolveQuality` in this order:
1. **Widget Explicit**: `GlassModalSheet(quality: ...)` wins unconditionally.
2. **Inherited Ancestor**: `AdaptiveLiquidGlassLayer(quality: ...)` in the tree.
3. **Adaptive Ceiling**: `GlassAdaptiveScope` (if present) caps the result (e.g., downscales Premium to Standard on old phones).
4. **Theme Quality**: `GlassThemeData.qualityFor(context)`.
5. **Widget Fallback**: `GlassModalSheet` defaults to `premium` under `GlassStyle.ios27` / `ios26` (auto-capped to `standard` on Skia/Web) and `standard` under `GlassStyle.classic`.

### The Settings Priority Chain (5 Levels)
Resolved via `GlassThemeHelpers.resolveSettings`:
1. **Widget Explicit**: `settings:` parameter.
2. **Inherited Ancestor**: Settings from nearest `AdaptiveLiquidGlassLayer`.
3. **Global Override**: `LiquidGlassWidgets.globalSettings`.
4. **Theme Data**: Brightness-aware settings from `GlassTheme` (`GlassThemeData.ios27` / `ios26`).
5. **Absolute Default**: Style-calibrated `LiquidGlassSettings.ios27Light` / `ios27Dark` (or `ios26Light` / `ios26Dark`).

---

## 11. Adaptive Radius Resolution Table
When `topBorderRadius` or `bottomBorderRadius` is `null`, the sheet automatically adapts to the device's physical screen curvature.

| Device Type / Context | Resolved Radius | Trigger Logic |
| :--- | :--- | :--- |
| **Desktop / Home Button iPhone** | `0.0` | `bottomSafeArea == 0` |
| **iPhone Pro Max (Island)** | `64.0` | `height >= 900` or `topSafeArea >= 59` |
| **iPhone Pro / Base (Island)**| `50.0` | `height >= 800` or `topSafeArea >= 54` |
| **iPhone with Notch** | `44.0` | Standard iOS SafeArea |
| **Android (Gesture Nav)** | `28.0` | `bottomSafeArea > 0` on Android |
| **Theme Override** | `theme.radius` | Custom value set in `GlassThemeData` |

---

## 12. Under the Hood: Layout Optimizations
To maintain 120fps during complex morphing animations, the sheet implements several "Silent" optimizations:

- **RepaintBoundaries**: 
  - Content Payload
  - Handle Zone (Grab Bar)
  - Scaffold Background
  This ensures that moving the sheet doesn't force a rebuild/repaint of the complex background map or the internal list content.
- **Focus Bridge**: Uses a `Focus` widget with a `GlobalObjectKey(widget.child)`. When a text field inside the sheet is focused, the bridge automatically triggers `snapToState(GlassSheetState.full)` to prevent the keyboard from obscuring the input.
- **Metrics Jitter Filter**: In `didChangeMetrics`, the sheet compares the new `physicalSize` with the cached one to ignore system "spam" calls that don't actually change the window dimensions.

---

## 13. The Internal Rendering Stack
The `_SheetLayout` builds a complex stack of 4 distinct glass-aware layers to achieve its high-fidelity look.

```mermaid
graph TD
    A["Scaffold Background (e.g. Map)"] --> B["Interaction Listener"]
    B --> C["Positioned Box (Dynamic Metrics)"]
    C --> D["LiquidStretch (Rubber-banding)"]
    D --> E["Layer 1: Background Shadow & Solid Color"]
    D --> F["Layer 2: AdaptiveGlass (Backdrop Blur)"]
    D --> G["Layer 3: GlassGlow (Tactile Glare)"]
    G --> H["Layer 4: AdaptiveLiquidGlassLayer (Content Glass)"]
    H --> I["ClipPath (RoundedSuperellipse Clipping)"]
    I --> J["Primary Content Payload"]
    I --> K["Drag Handle (Handle Zone)"]
```

### Layer Breakdown:
1. **Physical Container**: A `DecoratedBox` that provides the `BoxShadow` and the `expandedColor`. It uses `RoundedSuperellipseBorder` for consistent curvature.
2. **Backdrop Layer**: Uses `AdaptiveGlass` with `useOwnLayer: true`. This layer is responsible for the actual "frosted" look of the sheet's background. It fades out as the sheet becomes solid.
3. **Tactile Layer**: `GlassGlow` tracks the user's pointer. If `enableInteractionGlow` is on, it draws a radial gradient at the touch point, clipped to the sheet's shape.
4. **Content Layer**: `AdaptiveLiquidGlassLayer` ensures that widgets *inside* the sheet can also have glassy properties (if `maintainContentGlass` is true), even if the sheet's background is solid.

### Geometric Precision:
- **`_RadiusClipper`**: A custom `ClipPath` that uses the `RoundedSuperellipseBorder` logic to ensure that the content clipping perfectly matches the shader-drawn background borders, preventing sub-pixel "bleeding" or gaps.
- **Adaptive Insets**: The `extraHeight` calculation (`mqPadding.bottom + topRadiusBase`) ensures that in `full` state, the sheet's bottom rounding is pushed exactly far enough below the screen to look like a perfectly flat edge.

---

## 14. LiquidGlassSettings (Internal Material Recipe)
| Parameter | Type | Default | What it does |
| :--- | :--- | :--- | :--- |
| `blur` | `double` | `10.0` | Frosting intensity. Lerps to `0.0` in solid state. |
| `thickness` | `double` | `10.0` | Depth of the glass. Affects how much the rim catches light. |
| `refractiveIndex` | `double` | `0.15` | Edge highlight intensity. Specifically tuned for iOS 26. |
| `chromaticAberration`| `double` | `0.0` | Rainbow fringing. Disabled by default for sheet performance. |
| `saturation` | `double` | `1.2` | Background color boost. Pulses during touch interaction. |
| `lightIntensity` | `double` | `0.7` | Brightness of the specular rim (top/left highlight). |
| `lightAngle` | `double` | `2.356` | 135 degrees (upper-left). Standard iOS lighting. |
| `ambientStrength` | `double` | `0.4` | Baseline brightness of the glass surface. |
| `glassColor` | `Color` | `0x1FFFFFFF`| 12% White tint (iOS 26 standard). |

---

## 15. Advanced Scoping: Inherited Widgets
The sheet provides two critical data providers to its subtree.

### `ScrollControllerProvider`
Allows children (like `ListView`) to synchronize their scroll state with the sheet's drag state.
- `controller`: The `ScrollController` managed by the sheet.
- `physics`: 
  - `_ClampingTopScrollPhysics`: Used in `full` state. Bounces at the bottom, but clamps at the top to allow "pull-down-to-resize" gestures.
  - `NeverScrollableScrollPhysics`: Used in non-full states to prevent list scrolling from interfering with sheet dragging.

### `GlassModalSheetStateProvider`
Provides real-time telemetry to children.
- `state`: Current `GlassSheetState`.
- `progress`: 0.0 to 1.0 (from current min state to full).
- `isExpanded`: Boolean shorthand for `progress > 0.9`.

---

## 16. Accessibility & Semantics
- **Drag Handle**: Wrapped in `Semantics` with label "Drag handle" and hint "Swipe down to dismiss". Localize them with `dragIndicatorSemanticLabel` / `dragIndicatorSemanticHint`.
- **Barrier**: Announces `barrierLabel`, falling back to `CupertinoLocalizations.modalBarrierDismissLabel`, then "Dismiss".
- **Focus Bridge**: Uses a `Focus` widget to automatically snap the sheet to `full` state if a child (like a `TextField`) gains focus.
- **Haptics**:
  - `selectionClick()`: Fired on initial touch.
  - `lightImpact()`: Fired when snapping to `peek` or `hidden`.
  - `mediumImpact()`: Fired when snapping to `half` or `full`.

---

## 17. The Frozen State (Interaction Lock)
When the user touches the sheet background and pulls up, the sheet "freezes" its bottom edge to prevent visual gaps. This is tracked by the `FrozenState` class:
- `bottomScale`: The scale factor at the moment of freeze.
- `heightAtFreeze`: The physical height of the sheet when the gesture claimed the arena.
This ensures that the "squeeze" effect feels anchored to the user's thumb.

---

## 18. Hot Reload & Adaptive Layout
- **didUpdateWidget**: If `halfSize` or `fullSize` changes (during development), the sheet automatically re-snaps to its current state using a spring animation to reflect new dimensions.
- **didChangeMetrics**: The sheet listens to window size changes (keyboard opening, orientation change). It recalculates its `_screenSize` and re-snaps to maintain its relative position.

---

## 19. The Controller (Programmatic Logic)
The `GlassModalSheetController` provides imperative control over the sheet's state without requiring a rebuild of the parent widget.

- `snapToState(state, {animate = true, velocity = 0.0})`: Programmatically moves the sheet to a specific state.
- `value`: (Getter/Setter) Directly sets the position fraction (0.0 to 1.0). Setting this jumps the sheet without animation.
- `currentState`: Returns the current `GlassSheetState`.
- `isAttached`: Boolean indicating if the controller is currently linked to a living `GlassModalSheet`.

---

## 20. Data Types & Enums Reference

### GlassSheetState
- `hidden`: Completely off-screen.
- `peek`: Minimal visible state (e.g., a "Now Playing" bar).
- `half`: The default middle-ground state.
- `full`: Max expansion (usually screen height minus safe area).

### GlassSheetMode
- `dismissible`: The user can swipe the sheet down to the `hidden` state.
- `persistent`: The sheet is "locked" to the screen. Swiping down stops at the `peek` state.

### GlassQuality
- `minimal`: Uses `BackdropFilter`. Best for performance on low-end web/skia.
- `standard`: Single-pass lightweight fragment shader (default on Skia/Web and `GlassStyle.classic`).
- `premium`: High-fidelity multi-pass Impeller pipeline (default on `GlassStyle.ios27` / `ios26`).

### GlassFillTransition
- `fade` (default) blends the glass and expanded color over 200 ms in either direction, even during a fast swipe.
- `instant`: Background color snaps to `expandedColor` at the `fillThreshold`.
- `gradual`: Background color lerps from transparent to `expandedColor` as you pull up.

---

## 21. GlassModalSheetScaffold (Hit-Through Navigation)
For a true "Apple Maps" experience where you can interact with the background while the sheet is open, use `GlassModalSheetScaffold` instead of `GlassModalSheet.show()`.

```dart
return GlassModalSheetScaffold(
  background: MyInteractiveMap(), // This remains interactive!
  sheetChild: MySheetContent(),   // The glass sheet on top
  initialState: GlassSheetState.peek,
  mode: GlassSheetMode.persistent,
  // ... other GlassModalSheet parameters ...
);
```

### Why use the Scaffold?
- **Hit-Through Interaction**: Unlike `show()` which pushes a new route (blocking everything behind), the Scaffold places both the background and the sheet in the same stack.
- **Persistent UI**: Ideal for "Now Playing" bars or persistent search bars that should never be fully dismissed.
- **Performance**: Avoids the overhead of route transitions when simply changing the sheet's state.

---

## 22. The Golden Rendering Constants
Deep within the `_calculateMetrics` engine, these hardcoded values ensure the "Liquid" feel:

- **Apple Maps Speed (`0.15`)**: Morphing (margins, radii) between `peek` and `half` is compressed into the first 15% of movement. This creates that "snappy" feeling when pulling a mini-player up.
- **Bottom Sync Threshold (`0.90`)**: At 90% expansion, the sheet starts a specialized sync to hide its bottom rounding. By the time it reaches 100%, the bottom is exactly `-extraHeight` pixels below the screen.
- **Fill hysteresis (`0.04`)** The default fade uses separate thresholds for expanding and collapsing. With the default `fillThreshold` of `0.60`, the fill fades in at 60% expansion and fades out below 56%.
- **Velocity Snapping (`700.0`)**: Any flick faster than 700 pixels/sec ignores position logic and forces a jump to the next logical state in the direction of the flick.

---

## 23. The Recipe Book: 10 Masterclass Scenarios

### 1. The Classic iOS Modal
```dart
GlassModalSheet.show(
  context: context,
  initialState: GlassSheetState.half,
  mode: GlassSheetMode.dismissible,
  builder: (context) => MyContent(),
);
```

### 2. The Always-on Music Player
```dart
GlassModalSheet.show(
  context: context,
  initialState: GlassSheetState.peek,
  mode: GlassSheetMode.persistent,
  peekSize: 80, // Height of the mini-player
  builder: (context) => MiniPlayer(),
);
```

### 3. Apple Maps Morphing Pill (Floating)
```dart
GlassModalSheet.show(
  context: context,
  mode: GlassSheetMode.persistent,
  peekWidth: 340,         // Width of the floating pill
  peekSize: 72,          // Height of the pill
  peekBottomMargin: 32,  // Distance from bottom
  peekTopBorderRadius: 36,
  peekBottomRadius: 36,
  builder: (context) => SearchInput(),
);
```

### 4. Hero Section (Ultra-High-Fidelity)
```dart
GlassModalSheet.show(
  context: context,
  quality: GlassQuality.premium,
  forceSpecularRim: true,
  settings: LiquidGlassSettings(
    blur: 40,
    chromaticAberration: 0.06,
    saturation: 1.8,
  ),
  builder: (context) => HeroBanner(),
);
```

### 5. Settings List (Minimalist)
```dart
GlassModalSheet.show(
  context: context,
  horizontalMargin: 0,
  bottomMargin: 0,
  topBorderRadius: 16,
  quality: GlassQuality.minimal,
  builder: (context) => SettingsList(),
);
```

### 6. Gradual Dark Transition
```dart
GlassModalSheet.show(
  context: context,
  fillThreshold: 0.4,
  fillTransition: GlassFillTransition.gradual,
  expandedColor: CupertinoColors.black,
  builder: (context) => DarkUI(),
);
```

### 7. Interactive Map Overlay (Smart Silence)
```dart
GlassModalSheet.show(
  context: context,
  suppressInteractionOnChildren: true, // Buttons won't jiggle the sheet
  builder: (context) => InteractiveMenu(),
);
```

### 8. Programmatic Task Flow
```dart
final controller = GlassModalSheetController();
// ...
onComplete: () => controller.snapToState(GlassSheetState.full);
```

### 9. Responsive Scroll Sync
```dart
final scroll = ScrollControllerProvider.of(context);
return ListView(
  controller: scroll?.controller,
  physics: scroll?.physics,
  children: [...],
);
```

### 10. Persistent Security Alert
```dart
GlassModalSheet.show(
  context: context,
  mode: GlassSheetMode.persistent,
  isDismissible: false,
  barrierColor: const Color(0xDD000000),
  builder: (context) => SecurityPrompt(),
);
```
