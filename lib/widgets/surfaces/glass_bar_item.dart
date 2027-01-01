import 'package:flutter/widgets.dart';

import '../../src/renderer/liquid_glass_renderer.dart';
import '../overlays/glass_menu.dart';
import '../overlays/glass_modal_sheet.dart';
import 'glass_navigation_shell.dart';
import 'glass_vertical_bar.dart';

/// How an item's glass background is drawn.
///
/// Mirrors the two booleans iOS 26 added to `UIBarButtonItem`:
/// `sharesBackground` (default `YES`) and `hidesSharedBackground` (default
/// `NO`). Their four combinations describe three distinct results, which are
/// the first three values here; [own] is [none] for content that is itself
/// glass.
///
/// Both are documented as being ignored for an item inside an explicit group
/// of more than one; the equivalent here is that [GlassBarItemBackground.shared]
/// is the only value that lets an item join its neighbours.
enum GlassBarItemBackground {
  /// The item joins one glass capsule with its neighbours.
  ///
  /// `sharesBackground = YES` — the default, and the only value that groups.
  shared,

  /// The item gets a glass capsule of its own, sharing with nothing.
  ///
  /// `sharesBackground = NO`. A lone icon in its own capsule is the circular
  /// button iOS 26 draws for a single bar item.
  separate,

  /// No glass is drawn behind the item at all.
  ///
  /// `hidesSharedBackground = YES`. For content that carries its own shape —
  /// a profile photo, a coloured badge — where a capsule behind it would read
  /// as a second, competing surface.
  none,

  /// The item's content is itself a glass surface.
  ///
  /// `hidesSharedBackground = YES`, as [none] — but the pinned chrome fades
  /// and blurs ordinary content under opacity and image-filter layers, and a
  /// glass surface painted under either has no backdrop to sample. An [own]
  /// item dissolves through its surface's own visibility instead, the channel
  /// `GlassMaterialize` uses. Two such items matched across a route change
  /// take turns rather than cross-fading, since each would sample the other.
  /// For a capsule built from `GlassButton.custom`; plain content stays
  /// [none].
  own,
}

/// Visual style of a pinned bar item.
///
/// Mirrors UIKit's `UIBarButtonItem.Style` (`.plain` / `.prominent`) and
/// SwiftUI's `.buttonStyle(.glass)` / `.buttonStyle(.glassProminent)` (as
/// applied by `ToolbarItem(placement: .confirmationAction)`).
enum GlassBarItemStyle {
  /// Standard adaptive glass bar item (the default).
  plain,

  /// Prominent accent-tinted glass bar item for primary and confirmation
  /// actions (for example, `"Done"`, `"Save"`, or a confirmation checkmark).
  ///
  /// Automatically resolves `background` to [GlassBarItemBackground.separate]
  /// when omitted so the item stands in its own capsule rather than merging
  /// with plain neighbours. Floods the capsule with `tintColor` — or the
  /// ambient `CupertinoTheme.of(context).primaryColor` (resolved for the active
  /// brightness) when `tintColor` is null — using [GlassBodyMode.clear] at
  /// translucent prominent opacity, styles text labels in `FontWeight.w600`,
  /// and automatically flips the foreground icon or text to high-contrast white
  /// or black based on luminance.
  ///
  /// When `enabled` is `false`, the accent fill reverts to neutral bar glass
  /// with a dimmed foreground, matching native iOS 26/27 so an unavailable
  /// primary action does not dominate the bar.
  ///
  /// Matches `GlassButton(style: GlassButtonStyle.prominent)` and native
  /// iOS 26/27 `UIBarButtonItem.Style.prominent` by defaulting to the app's
  /// accent colour when untinted and reverting to neutral glass when disabled.
  prominent,
}

/// Whether an item moves into iPhone Duo's vertical bar strip.
///
/// Mirrors SwiftUI's `ToolbarItem.axisBehavior(_:)`. Only read where a
/// [GlassNavigationShell] has resolved a strip; see [GlassVerticalBar].
enum GlassBarItemAxisBehavior {
  /// The system decides, as natively: icons go vertical, and text and custom
  /// content stay behind in a horizontal capsule at the top-trailing corner of
  /// the content, beside the title.
  ///
  /// [GlassBarItem.icon], icon-backed [GlassBarItem.menu], and
  /// [GlassBarItem.sheet] go vertical; [GlassBarItem.text],
  /// [GlassBarItem.custom], and custom-child [GlassBarItem.menu] (`child != null`)
  /// stay horizontal.
  automatic,

  /// The item stays in the horizontal capsule even where its kind would go
  /// vertical.
  horizontalOnly,

  /// The item goes vertical even where its kind would stay horizontal.
  ///
  /// For [GlassBarItem.custom] or short [GlassBarItem.text] content that works
  /// squeezed to the strip's 48pt width — an unread count, a small avatar, or
  /// a brief label. It is laid out at that width and whatever height it asks
  /// for.
  verticalPreferred,
}

/// Relative priority controlling which pinned navigation-bar items remain
/// visible when horizontal space is constrained.
///
/// Mirrors UIKit's `UIBarButtonItem.VisibilityPriority` (`low`, `standard`,
/// `high`) and SwiftUI's `ToolbarItemVisibilityPriority`. Items with lower
/// priority collapse into the bar's trailing `•••` overflow menu before items
/// with higher priority.
///
/// Within a single priority tier, items closest to the centre of the bar are
/// evicted first from whichever cluster (leading or trailing) is currently
/// wider, breaking ties in favour of the trailing cluster. The automatic back
/// button is always preserved.
enum GlassBarItemVisibilityPriority {
  /// Collapsed first when horizontal bar space is constrained.
  ///
  /// Passive [GlassBarItem.custom] items (those without an `onTap` callback)
  /// are omitted when they overflow at this priority because they cannot be
  /// represented as menu actions.
  low,

  /// Default preservation priority for pinned bar items.
  standard,

  /// Preserved longest among evictable items when horizontal bar space is
  /// constrained.
  high,

  /// Locked in place and never collapsed into the trailing `•••` overflow menu,
  /// mirroring SwiftUI's `ToolbarItemPlacement.topBarPinnedTrailing`.
  ///
  /// Reserve for critical primary actions (such as confirmation or compose
  /// buttons) that must remain directly tappable regardless of viewport width.
  pinned,
}

/// A single item in a pinned navigation-bar cluster.
///
/// Mirrors UIKit's `UIBarButtonItem`: items are declared as **data**, and the
/// system owns their placement. There is deliberately no way to offset or
/// reposition a cluster — iOS 26 provides no such API either, and the only
/// lever it does provide (splitting the shared background) is modelled by
/// [GlassBarItem.spacer].
///
/// That constraint is what makes custom content simple: a custom widget is an
/// *item*, so the cluster measures and lays itself out around it. A screen
/// never has to tell the bar to make room.
///
/// ```dart
/// GlassAppBar.pinned(
///   title: const Text('Repository'),
///   actions: [
///     GlassBarItem.icon(icon: const Icon(CupertinoIcons.add), id: 'add', onTap: _add),
///     GlassBarItem.custom(child: UnreadPill(count: 3), onTap: _openInbox),
///   ],
/// )
/// ```
sealed class GlassBarItem {
  /// Const base constructor for the sealed hierarchy.
  const GlassBarItem();

  /// An icon button inside the pinned cluster.
  ///
  /// [id] mirrors `UIBarButtonItem.identifier`: items that share an [id]
  /// across two routes are treated as the *same* item during a navigation
  /// transition, so the item stays put while everything around it morphs.
  /// When [id] is null, items are matched positionally from the trailing
  /// edge — the same heuristic UIKit documents as its default.
  ///
  /// Set `style` to [GlassBarItemStyle.prominent] for a confirmation or
  /// primary icon button (for example, a checkmark); its `background`
  /// automatically defaults to [GlassBarItemBackground.separate].
  const factory GlassBarItem.icon({
    required Widget icon,
    required VoidCallback onTap,
    Object? id,
    String? label,
    bool enabled,
    GlassBarItemBackground? background,
    GlassBarItemStyle style,
    Color? tintColor,
    GlassBarItemAxisBehavior axisBehavior,
    GlassBarItemVisibilityPriority visibilityPriority,
  }) = GlassBarIconItem;

  /// A text button inside the pinned cluster, mirroring
  /// `UIBarButtonItem(title:style:target:action:)` and SwiftUI toolbar text
  /// buttons (`Button("Done") { ... }`).
  ///
  /// Renders single-line Cupertino navigation-bar typography (`17pt`,
  /// `CupertinoColors.label` for [GlassBarItemStyle.plain], or
  /// `FontWeight.w600` with luminance-adapted white/black contrast for
  /// [GlassBarItemStyle.prominent]) inside a pill-shaped glass capsule padded
  /// by `GlassNavPinnedMetrics.textHorizontalPadding` and at least as wide as
  /// the capsule's height so short labels never narrow below a circle.
  ///
  /// Set `style` to [GlassBarItemStyle.prominent] for confirmation actions
  /// such as `"Done"` or `"Save"` — `background` automatically resolves to
  /// [GlassBarItemBackground.separate] and the capsule floods with `tintColor`
  /// (or `CupertinoTheme.of(context).primaryColor` when omitted).
  ///
  /// In iPhone Duo's vertical bar strip ([GlassVerticalBar]), text items stay
  /// in the horizontal title row by default
  /// ([GlassBarItemAxisBehavior.automatic]), matching native iOS 27.1. Set
  /// `axisBehavior` to [GlassBarItemAxisBehavior.verticalPreferred] to place a
  /// short label in the 48pt vertical strip; if it overflows into the strip's
  /// `•••` menu, `label` (falling back to `title`) supplies the menu entry
  /// title.
  ///
  /// Leave `label` null when screen readers should announce `title` directly;
  /// supply `label` to replace `title` with a more descriptive accessible name
  /// (for example, `title: 'Edit'`, `label: 'Edit contacts'`).
  const factory GlassBarItem.text({
    required String title,
    required VoidCallback onTap,
    Object? id,
    String? label,
    bool enabled,
    GlassBarItemBackground? background,
    GlassBarItemStyle style,
    Color? tintColor,
    TextStyle? textStyle,
    GlassBarItemAxisBehavior axisBehavior,
    GlassBarItemVisibilityPriority visibilityPriority,
  }) = GlassBarTextItem;

  /// An arbitrary widget inside the pinned cluster.
  ///
  /// Equivalent to `UIBarButtonItem(customView:)`. The widget is measured at
  /// its intrinsic width during layout and the capsule sizes itself around it,
  /// so it participates in the pinned morph exactly like an icon does — it
  /// stays put while the page slides, and animates between routes.
  ///
  /// Constrained to the cluster's height; give the child its own padding if it
  /// needs breathing room. Supply [id] to keep it matched across routes.
  ///
  /// [onTap] is optional here, unlike on [GlassBarItem.icon]: a custom view is
  /// as often a status readout as it is a button, and one that handles its own
  /// gestures wants the cluster to stay out of the way. When [onTap] is
  /// omitted (or `null`), the slot is passive — it adds no outer button
  /// semantics, focus stop, or tap recognizer around [child], and is excluded
  /// from the vertical strip's overflow menu. Leave [label] `null` when
  /// [child] provides its own accessible semantics (such as a button or
  /// tooltip); supply [label] to name a passive readout as a single semantic
  /// node (replacing [child]'s own text semantics).
  const factory GlassBarItem.custom({
    required Widget child,
    VoidCallback? onTap,
    Object? id,
    String? label,
    bool enabled,
    GlassBarItemBackground? background,
    GlassBarItemStyle style,
    Color? tintColor,
    GlassBarItemAxisBehavior axisBehavior,
    GlassBarItemVisibilityPriority visibilityPriority,
  }) = GlassBarCustomItem;

  /// A trigger that opens a [GlassMenu] pull-down, mirroring
  /// `UIBarButtonItem.menu` and SwiftUI's `Menu { ... } label: { ... }` inside
  /// a toolbar.
  ///
  /// Supply **either** [icon] (for a standard square icon slot, such as an
  /// ellipsis) **or** [child] (for a custom trigger widget — such as a `Row`
  /// with an icon, active model/project label, and chevron). Exactly one of
  /// [icon] or [child] must be provided.
  ///
  /// When [child] is used, the trigger is measured at its intrinsic width
  /// during layout and constrained to the cluster's height (matching
  /// [GlassBarItem.custom] — give [child] its own horizontal padding if it
  /// needs breathing room inside a glass capsule), stays in the horizontal
  /// title row by default under [GlassBarItemAxisBehavior.automatic], and
  /// collapses its [menuItems] into the trailing `•••` overflow menu when
  /// horizontal bar space is constrained.
  ///
  /// ```dart
  /// GlassBarItem.menu(
  ///   id: 'model_selector',
  ///   child: Padding(
  ///     padding: const EdgeInsets.symmetric(horizontal: 12),
  ///     child: Row(
  ///       mainAxisSize: MainAxisSize.min,
  ///       children: [
  ///         const Icon(CupertinoIcons.sparkles, size: 16),
  ///         const SizedBox(width: 6),
  ///         Text(selectedModel),
  ///         const SizedBox(width: 4),
  ///         const Icon(CupertinoIcons.chevron_down, size: 14),
  ///       ],
  ///     ),
  ///   ),
  ///   menuItems: [
  ///     GlassMenuItem(title: 'Gemini 3', onTap: () => _select('Gemini 3')),
  ///     GlassMenuItem(title: 'Gemini 3 Pro', onTap: () => _select('Gemini 3 Pro')),
  ///   ],
  /// )
  /// ```
  ///
  /// The whole capsule morphs into the menu rather than just the item's slot,
  /// matching iOS 26's `GlassEffectContainer` behaviour and
  /// [GlassButtonGroupItem.menu]. Only the first menu item in a cluster opens
  /// a menu; a second is treated as a plain item.
  ///
  /// [menuItems] takes [GlassMenuItem] and [GlassMenuDivider] widgets — the
  /// same contract as [GlassMenu.items]. An open menu is dismissed if
  /// navigation starts underneath it.
  ///
  /// [menuSettings] is the glass of the menu panel. When null, the menu takes
  /// the glass of the capsule it morphs out of.
  ///
  /// Leave [label] `null` when [child] contains descriptive text that screen
  /// readers should announce directly; supply [label] to name an [icon]
  /// trigger or override a complex [child]'s accessible name.
  const factory GlassBarItem.menu({
    Widget? icon,
    Widget? child,
    required List<Widget> menuItems,
    GlassMenuAlignment? menuAlignment,
    double menuWidth,
    double? menuHeight,
    LiquidGlassSettings? menuSettings,
    Object? id,
    String? label,
    GlassBarItemBackground? background,
    GlassBarItemStyle style,
    Color? tintColor,
    GlassBarItemAxisBehavior axisBehavior,
    bool useRootOverlay,
    GlassBarItemVisibilityPriority visibilityPriority,
  }) = GlassBarMenuItem;

  /// An icon whose tap presents a `GlassModalSheet` that morphs out of the
  /// capsule, mirroring the iOS 26 bar button that grows into a sheet.
  ///
  /// [onPresent] is handed the [GlassMorphAnchor] of the capsule this item
  /// sits in; pass it to `GlassModalSheet.show(morphFrom:)` and the capsule
  /// empties, stretches into the sheet, and is poured back on dismissal. It is
  /// the capsule rather than the icon's own slot for the reason
  /// [GlassBarItem.menu] morphs the whole capsule: on screen the cluster is one
  /// control, and a droplet crawling out of a hole in it reads as a second
  /// object arriving.
  ///
  /// The anchor is the capsule actually on screen: the route's own where the
  /// bar draws in-route, and the hoisted copy under a `GlassNavigationShell`.
  /// A presentation hands the chrome back to its route, but the shell keeps
  /// this capsule through the sheet — the morph has emptied it, so nothing of
  /// it is drawn above the sheet, and the droplet has somewhere to come home
  /// to. It is the group's own box where the group draws no glass
  /// ([GlassBarItemBackground.none] and [GlassBarItemBackground.own]).
  ///
  /// [onPresent] may take its time — measure the sheet's content, await a
  /// fetch: the shell keeps the capsule on the strength of the tap until a
  /// route is presented over this one, and lets go only if that presentation
  /// arrives without the morph.
  ///
  /// Dismiss the sheet before navigating, as an open [GlassMenu] is dismissed
  /// for you.
  const factory GlassBarItem.sheet({
    required Widget icon,
    required void Function(GlassMorphAnchor? anchor) onPresent,
    Object? id,
    String? label,
    bool enabled,
    GlassBarItemBackground? background,
    GlassBarItemStyle style,
    Color? tintColor,
    GlassBarItemAxisBehavior axisBehavior,
    GlassBarItemVisibilityPriority visibilityPriority,
  }) = GlassBarSheetItem;

  /// Splits the shared glass background, mirroring SwiftUI's
  /// `ToolbarSpacer(.fixed)` and UIKit's `UIBarButtonItem.fixedSpace`.
  ///
  /// Items on either side of a spacer render in separate glass capsules, the
  /// standard gap apart. Across a route transition each capsule follows its
  /// items, matched by `id` where they have one, and a capsule that only one
  /// route has buds out of the one beside it, or merges back into it.
  const factory GlassBarItem.spacer() = GlassBarSpacer;
}

/// An item that renders content and can be tapped.
///
/// The shared supertype of [GlassBarIconItem], [GlassBarTextItem],
/// [GlassBarCustomItem], [GlassBarMenuItem], and [GlassBarSheetItem], so the
/// cluster can match, measure and lay out all kinds uniformly.
sealed class GlassBarActionItem extends GlassBarItem {
  /// Const base constructor.
  const GlassBarActionItem({
    required this.onTap,
    this.id,
    this.label,
    this.enabled = true,
    GlassBarItemBackground? background,
    this.style = GlassBarItemStyle.plain,
    this.tintColor,
    this.axisBehavior = GlassBarItemAxisBehavior.automatic,
    this.visibilityPriority = GlassBarItemVisibilityPriority.standard,
  })  : assert(
          style != GlassBarItemStyle.prominent ||
              background != GlassBarItemBackground.shared,
          'GlassBarItemStyle.prominent items render in their own tinted glass '
          'capsule and cannot use GlassBarItemBackground.shared. Omit '
          '`background` (which defaults to GlassBarItemBackground.separate for '
          'prominent items) or pass GlassBarItemBackground.separate.',
        ),
        background = background ??
            (style == GlassBarItemStyle.prominent
                ? GlassBarItemBackground.separate
                : GlassBarItemBackground.shared);

  /// The tap handler for items that do not want one, mirroring
  /// `GlassButtonGroupItem.menu`.
  static void _noOp() {}

  /// Called when the item is tapped.
  ///
  /// Never null: an icon or text button in a navigation bar that does nothing
  /// is a bug, so [GlassBarItem.icon] and [GlassBarItem.text] require one.
  /// Passive [GlassBarItem.custom] content gets an internal no-op instead,
  /// keeping every reader of it callable. [GlassBarItem.menu] does the same —
  /// its tap opens the menu, which the cluster drives directly.
  final VoidCallback onTap;

  /// Identity used to match this item against items on other routes.
  ///
  /// See [GlassBarItem.icon] for the matching rules.
  final Object? id;

  /// Optional semantic label.
  ///
  /// On passive [GlassBarItem.custom] items, a non-empty [label] names the
  /// slot as a single semantic node (replacing the child's own text
  /// semantics); leave it `null` when the child provides its own semantics.
  /// On [GlassBarItem.text] items, a non-empty [label] replaces the visible
  /// `title` for assistive technologies; leave it `null` to read `title`.
  final String? label;

  /// Whether the item responds to taps. Disabled items render dimmed.
  final bool enabled;

  /// How this item's glass background is drawn.
  ///
  /// Defaults to [GlassBarItemBackground.shared] for [GlassBarItemStyle.plain]
  /// items (so neighbours form one capsule) and
  /// [GlassBarItemBackground.separate] for [GlassBarItemStyle.prominent] items
  /// (so a prominent action stands in its own tinted capsule).
  final GlassBarItemBackground background;

  /// Visual prominence of this item.
  ///
  /// Defaults to [GlassBarItemStyle.plain]. Set to
  /// [GlassBarItemStyle.prominent] for primary or confirmation actions
  /// (`UIBarButtonItem.Style.prominent` / `.buttonStyle(.glassProminent)`).
  final GlassBarItemStyle style;

  /// Tints the entire glass capsule with this colour, matching iOS 26's
  /// `.tint()` modifier on a bar button.
  ///
  /// Supports `CupertinoDynamicColor`, resolved against the active
  /// `BuildContext`. When non-null on an enabled glass item, the capsule body
  /// floods with this colour via [GlassBodyMode.clear] and automatically flips
  /// the foreground icon and text to high-contrast white or black based on the
  /// colour's luminance.
  ///
  /// For [GlassBarItemStyle.prominent] items, [tintColor] overrides the
  /// default `CupertinoTheme.of(context).primaryColor` fill (and [background]
  /// already defaults to [GlassBarItemBackground.separate]).
  ///
  /// **Only effective for [GlassBarItemBackground.separate] items.** A shared
  /// capsule is a single glass mesh — tinting one slot while leaving others
  /// clear is not supported. In debug mode, setting [tintColor] on a
  /// [GlassBarItemBackground.shared] item asserts.
  final Color? tintColor;

  /// Whether this item moves into iPhone Duo's vertical bar strip.
  ///
  /// Defaults to [GlassBarItemAxisBehavior.automatic]. Only read where a
  /// [GlassNavigationShell] has resolved a strip.
  final GlassBarItemAxisBehavior axisBehavior;

  /// Relative priority used when a horizontal pinned navigation bar runs out
  /// of width and collapses items into its trailing `•••` overflow menu.
  ///
  /// Defaults to [GlassBarItemVisibilityPriority.standard]. Lower-priority
  /// items overflow before higher-priority items. Passive [GlassBarItem.custom]
  /// items (no `onTap` callback) are only dropped when set to
  /// [GlassBarItemVisibilityPriority.low]; at [GlassBarItemVisibilityPriority.standard]
  /// or [GlassBarItemVisibilityPriority.high] they remain in place.
  final GlassBarItemVisibilityPriority visibilityPriority;

  /// Whether this item goes into the vertical strip where there is one.
  ///
  /// Resolves [GlassBarItemAxisBehavior.automatic] by kind: icons, icon-backed
  /// menus, and sheets go vertical; text, custom content, and custom-child
  /// menus stay in the horizontal row.
  bool get goesVertical => switch (axisBehavior) {
        GlassBarItemAxisBehavior.verticalPreferred => true,
        GlassBarItemAxisBehavior.horizontalOnly => false,
        GlassBarItemAxisBehavior.automatic => switch (this) {
            GlassBarCustomItem() ||
            GlassBarTextItem() ||
            GlassBarMenuItem(child: != null) =>
              false,
            _ => true,
          },
      };

  /// Whether this item has an active tap action of its own.
  ///
  /// True for [GlassBarItem.icon], [GlassBarItem.text], [GlassBarItem.menu],
  /// and [GlassBarItem.sheet], as well as [GlassBarItem.custom] when an
  /// [onTap] callback was supplied. False for a passive [GlassBarItem.custom],
  /// which lets its child handle its own gestures and semantics without the
  /// cluster wrapping it in a button.
  bool get hasTap => this is! GlassBarCustomItem || !identical(onTap, _noOp);

  /// The widget rendered inside the cluster.
  Widget get content;
}

/// An icon item in a pinned navigation-bar cluster.
///
/// Created via [GlassBarItem.icon].
final class GlassBarIconItem extends GlassBarActionItem {
  /// Creates an icon item. Prefer [GlassBarItem.icon].
  const GlassBarIconItem({
    required this.icon,
    required super.onTap,
    super.id,
    super.label,
    super.enabled,
    super.background,
    super.style,
    super.tintColor,
    super.axisBehavior,
    super.visibilityPriority,
  });

  /// The icon widget, typically an [Icon].
  ///
  /// Size and colour are applied by the enclosing cluster.
  final Widget icon;

  @override
  Widget get content => icon;
}

/// A text item in a pinned navigation-bar cluster.
///
/// Created via [GlassBarItem.text].
final class GlassBarTextItem extends GlassBarActionItem {
  /// Creates a text item. Prefer [GlassBarItem.text].
  const GlassBarTextItem({
    required this.title,
    required super.onTap,
    super.id,
    super.label,
    super.enabled,
    super.background,
    super.style,
    super.tintColor,
    this.textStyle,
    super.axisBehavior,
    super.visibilityPriority,
  });

  /// The visible label displayed inside the bar capsule.
  final String title;

  /// Optional style merged onto the bar's default typography.
  ///
  /// When null, inherits `17pt` (`-0.41` letter spacing, active theme font
  /// family) with `FontWeight.w400` for [GlassBarItemStyle.plain] and
  /// `FontWeight.w600` for [GlassBarItemStyle.prominent].
  final TextStyle? textStyle;

  @override
  Widget get content => Text(
        title,
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.ellipsis,
        style: textStyle,
      );
}

/// A custom-content item in a pinned navigation-bar cluster.
///
/// Created via [GlassBarItem.custom].
final class GlassBarCustomItem extends GlassBarActionItem {
  /// Creates a custom item. Prefer [GlassBarItem.custom].
  const GlassBarCustomItem({
    required this.child,
    VoidCallback? onTap,
    super.id,
    super.label,
    super.enabled,
    super.background,
    super.style,
    super.tintColor,
    super.axisBehavior,
    super.visibilityPriority,
  }) : super(onTap: onTap ?? GlassBarActionItem._noOp);

  /// The widget rendered inside the cluster, measured at its intrinsic width.
  final Widget child;

  @override
  Widget get content => child;
}

/// A pull-down menu item in a pinned navigation-bar cluster.
///
/// Created via [GlassBarItem.menu].
final class GlassBarMenuItem extends GlassBarActionItem {
  /// Creates a menu item. Prefer [GlassBarItem.menu].
  ///
  /// Exactly one of [icon] or [child] must be provided.
  const GlassBarMenuItem({
    this.icon,
    this.child,
    required this.menuItems,
    this.menuAlignment,
    this.menuWidth = 250,
    this.menuHeight,
    this.menuSettings,
    super.id,
    super.label,
    super.background,
    super.style,
    super.tintColor,
    super.axisBehavior,
    this.useRootOverlay = false,
    super.visibilityPriority,
  })  : assert(
          (icon != null) != (child != null),
          'GlassBarItem.menu requires exactly one of `icon` or `child`.',
        ),
        super(onTap: GlassBarActionItem._noOp);

  /// The icon widget for an icon-backed menu trigger, typically an [Icon]
  /// (conventionally an ellipsis).
  ///
  /// Size and colour are applied by the enclosing cluster inside a fixed
  /// square icon slot. Mutually exclusive with [child].
  final Widget? icon;

  /// An arbitrary trigger widget measured at its intrinsic width, such as a
  /// `Row` combining an icon, label, and chevron.
  ///
  /// Constrained to the cluster's cross-axis extent (matching
  /// [GlassBarCustomItem.child]); supply horizontal padding inside [child] if
  /// it needs breathing room inside a glass capsule. Mutually exclusive with
  /// [icon].
  final Widget? child;

  /// The menu's contents: [GlassMenuItem] and [GlassMenuDivider] widgets.
  final List<Widget> menuItems;

  /// Where the menu expands relative to the capsule.
  ///
  /// Defaults to auto-detection from the capsule's screen position.
  final GlassMenuAlignment? menuAlignment;

  /// Width of the expanded menu panel, in logical pixels.
  final double menuWidth;

  /// Optional fixed height for the menu panel, in logical pixels.
  final double? menuHeight;

  /// Glass settings of the menu panel.
  ///
  /// Defaults to the glass of the capsule the menu morphs out of.
  final LiquidGlassSettings? menuSettings;

  /// Whether to render the menu in the root [Overlay] instead of the nearest
  /// enclosing [Overlay]. Forwarded to [GlassMenu.useRootOverlay].
  final bool useRootOverlay;

  @override
  Widget get content => child ?? icon!;
}

/// A sheet-presenting item in a pinned navigation-bar cluster.
///
/// Created via [GlassBarItem.sheet].
final class GlassBarSheetItem extends GlassBarActionItem {
  /// Creates a sheet item. Prefer [GlassBarItem.sheet].
  const GlassBarSheetItem({
    required this.icon,
    required this.onPresent,
    super.id,
    super.label,
    super.enabled,
    super.background,
    super.style,
    super.tintColor,
    super.axisBehavior,
    super.visibilityPriority,
  }) : super(onTap: GlassBarActionItem._noOp);

  /// The icon widget, typically an [Icon].
  ///
  /// Size and colour are applied by the enclosing cluster.
  final Widget icon;

  /// Called on tap with the anchor of the capsule this item sits in.
  ///
  /// Read at tap time, so a bar that moves between the pinned chrome and its
  /// route hands out the anchor that is actually on screen.
  ///
  /// Null when no capsule can be resolved — a bar that renders the items
  /// itself and offers no anchor of its own. `GlassModalSheet.show` takes a
  /// null `morphFrom` and presents the way it always did, so the tap still
  /// does its job and only the morph is lost.
  final void Function(GlassMorphAnchor? anchor) onPresent;

  @override
  Widget get content => icon;
}

/// A glass-background break in a pinned cluster.
///
/// Created via [GlassBarItem.spacer].
final class GlassBarSpacer extends GlassBarItem {
  /// Creates a spacer. Prefer [GlassBarItem.spacer].
  const GlassBarSpacer();
}
