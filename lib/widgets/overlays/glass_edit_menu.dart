import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';

import '../../src/renderer/glass_backdrop_group.dart';
import '../../src/renderer/liquid_glass_renderer.dart';
import '../../src/widgets/overlays/overlay_escape_scope.dart';
import '../../src/widgets/overlays/overlay_scroll_boundary.dart';
import '../../theme/glass_theme.dart';
import '../../theme/glass_theme_helpers.dart';
import '../../types/glass_quality.dart';
import '../../utils/glass_spring.dart';
import '../shared/adaptive_glass.dart';
import '../shared/glass_accessibility_scope.dart';

/// Controls how [GlassEditMenu] handles actions that exceed the horizontal
/// pill's maximum width.
enum GlassEditMenuOverflowMode {
  /// Displays a trailing circular overflow chevron (`›` in LTR, `‹` in RTL)
  /// that smoothly morphs the `44 pt` horizontal pill into a trailing-aligned
  /// `250 pt` vertical Liquid Glass menu platter (`_UIContextMenuListView`,
  /// `32 pt` corner radius, `42 pt` rows, `17 pt` labels), matching iOS 26/27
  /// `UIEditMenuInteraction`.
  menu,

  /// Splits overflowing items across horizontal pages navigated with circular
  /// `‹` and `›` chevrons inside the `44 pt` pill.
  paginate,
}

/// An action item displayed inside a [GlassEditMenu].
///
/// Maps to a `UIAction` / `UIMenuElement` inside UIKit's `UIEditMenuInteraction`
/// and bridges cleanly from Flutter's [ContextMenuButtonItem] via
/// [GlassEditMenuItem.fromContextMenuButtonItem].
@immutable
class GlassEditMenuItem {
  /// Creates a [GlassEditMenuItem].
  const GlassEditMenuItem({
    required this.label,
    required this.onPressed,
    this.icon,
    this.type,
    this.isDestructive = false,
    this.enabled = true,
    this.semanticLabel,
  });

  /// Creates a [GlassEditMenuItem] from a Flutter [ContextMenuButtonItem].
  ///
  /// Resolves localized system labels via
  /// [CupertinoTextSelectionToolbarButton.getButtonLabel] when
  /// [ContextMenuButtonItem.label] is null, assigns matching [CupertinoIcons]
  /// glyphs for the vertical overflow menu, and marks
  /// [ContextMenuButtonType.delete] as destructive.
  factory GlassEditMenuItem.fromContextMenuButtonItem(
    BuildContext context,
    ContextMenuButtonItem item,
  ) {
    final resolvedLabel =
        CupertinoTextSelectionToolbarButton.getButtonLabel(context, item);
    return GlassEditMenuItem(
      label: resolvedLabel,
      onPressed: item.onPressed,
      icon: _defaultIconForType(item.type),
      type: item.type,
      isDestructive: item.type == ContextMenuButtonType.delete,
      enabled: item.onPressed != null,
    );
  }

  /// Visible text label shown in the horizontal pill and vertical overflow menu.
  final String label;

  /// Callback executed when this item is tapped.
  ///
  /// When null, the item is rendered disabled.
  final VoidCallback? onPressed;

  /// Optional icon shown trailing on expanded vertical overflow rows.
  final Widget? icon;

  /// Optional Flutter [ContextMenuButtonType] identifying standard editing
  /// commands.
  final ContextMenuButtonType? type;

  /// Whether this action is destructive (e.g. Delete), rendered in red.
  final bool isDestructive;

  /// Whether this item responds to taps. Defaults to `true`.
  final bool enabled;

  /// Optional accessibility label announced by screen readers in place of
  /// [label].
  final String? semanticLabel;

  /// Whether this item is interactive (`enabled` and [onPressed] is non-null).
  bool get isInteractive => enabled && onPressed != null;

  static Widget? _defaultIconForType(ContextMenuButtonType type) {
    final IconData? iconData = switch (type) {
      ContextMenuButtonType.cut => CupertinoIcons.scissors,
      ContextMenuButtonType.copy => CupertinoIcons.doc_on_doc,
      ContextMenuButtonType.paste => CupertinoIcons.doc_on_clipboard,
      ContextMenuButtonType.selectAll => CupertinoIcons.selection_pin_in_out,
      ContextMenuButtonType.delete => CupertinoIcons.trash,
      ContextMenuButtonType.lookUp => CupertinoIcons.book,
      ContextMenuButtonType.searchWeb => CupertinoIcons.search,
      ContextMenuButtonType.share => CupertinoIcons.share,
      ContextMenuButtonType.liveTextInput => CupertinoIcons.viewfinder,
      ContextMenuButtonType.custom => null,
    };
    return iconData == null ? null : Icon(iconData, size: 18);
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is GlassEditMenuItem &&
          runtimeType == other.runtimeType &&
          label == other.label &&
          onPressed == other.onPressed &&
          icon == other.icon &&
          type == other.type &&
          isDestructive == other.isDestructive &&
          enabled == other.enabled &&
          semanticLabel == other.semanticLabel;

  @override
  int get hashCode => Object.hash(
        label,
        onPressed,
        icon,
        type,
        isDestructive,
        enabled,
        semanticLabel,
      );
}

/// An iOS 26/27 Liquid Glass text-selection and contextual edit menu matching
/// UIKit's `UIEditMenuInteraction`.
///
/// Renders as a `44 pt` floating stadium Liquid Glass capsule anchored `15 pt`
/// above the selection (automatically flipping below when near the top safe
/// area), calibrated against live iOS 27 `_UIEditMenuListView` /
/// `_UIContextMenuListView`, with circular `36 × 36 pt` pagination (`‹` / `›`)
/// or overflow chevron that spring-morphs into a trailing-aligned `250 pt`
/// vertical Liquid Glass menu platter.
///
/// ## Drop-in usage with text fields
///
/// [GlassTextField], [GlassTextArea], [GlassPasswordField], [GlassSearchBar],
/// and [GlassTabBar.searchable] use [GlassEditMenu.adaptiveBuilder] by default:
/// on iOS 16+ it preserves Apple's native [SystemContextMenu] (avoiding the
/// iOS paste permission prompt and keeping Writing Tools / AutoFill), while
/// rendering [GlassEditMenu] on Android, macOS, Windows, Linux, and Web.
///
/// Pass [GlassEditMenu.builder] explicitly to force the Flutter Liquid Glass
/// edit bar on every platform (including iOS), or use
/// [GlassEditMenu.selectableRegionBuilder] on `SelectionArea` /
/// `SelectableRegion` (where `SystemContextMenu` is unavailable):
///
/// ```dart
/// CupertinoTextField(
///   contextMenuBuilder: GlassEditMenu.builder,
/// )
///
/// SelectionArea(
///   contextMenuBuilder: GlassEditMenu.selectableRegionBuilder,
///   child: const Text('Select any part of this paragraph.'),
/// )
/// ```
///
/// ## Declarative usage
///
/// ```dart
/// GlassEditMenu(
///   anchors: TextSelectionToolbarAnchors(primaryAnchor: Offset(180, 220)),
///   items: [
///     GlassEditMenuItem(label: 'Cut', onPressed: _cut),
///     GlassEditMenuItem(label: 'Copy', onPressed: _copy),
///     GlassEditMenuItem(label: 'Paste', onPressed: _paste),
///   ],
/// )
/// ```
class GlassEditMenu extends StatefulWidget {
  /// Creates a declarative [GlassEditMenu] anchored to [anchors].
  const GlassEditMenu({
    super.key,
    required this.anchors,
    required List<GlassEditMenuItem> items,
    this.overflowMode = GlassEditMenuOverflowMode.menu,
    this.settings,
    this.quality,
    this.maxWidth,
    this.menuWidth = kDefaultMenuWidth,
    this.verticalGap = kDefaultVerticalGap,
    this.edgePadding = kDefaultEdgePadding,
    this.semanticLabel,
    this.onDismiss,
  })  : _items = items,
        _buttonItems = null,
        _extraItems = const <GlassEditMenuItem>[];

  /// Creates a [GlassEditMenu] from Flutter [ContextMenuButtonItem]s, matching
  /// [CupertinoAdaptiveTextSelectionToolbar.buttonItems].
  ///
  /// Optional [extraItems] are appended after [buttonItems].
  const GlassEditMenu.buttonItems({
    super.key,
    required this.anchors,
    required List<ContextMenuButtonItem> buttonItems,
    List<GlassEditMenuItem> extraItems = const <GlassEditMenuItem>[],
    this.overflowMode = GlassEditMenuOverflowMode.menu,
    this.settings,
    this.quality,
    this.maxWidth,
    this.menuWidth = kDefaultMenuWidth,
    this.verticalGap = kDefaultVerticalGap,
    this.edgePadding = kDefaultEdgePadding,
    this.semanticLabel,
    this.onDismiss,
  })  : _items = null,
        _buttonItems = buttonItems,
        _extraItems = extraItems;

  /// Creates a [GlassEditMenu] wired to an [EditableTextState].
  GlassEditMenu.editableText({
    super.key,
    required EditableTextState editableTextState,
    List<GlassEditMenuItem> extraItems = const <GlassEditMenuItem>[],
    this.overflowMode = GlassEditMenuOverflowMode.menu,
    this.settings,
    this.quality,
    this.maxWidth,
    this.menuWidth = kDefaultMenuWidth,
    this.verticalGap = kDefaultVerticalGap,
    this.edgePadding = kDefaultEdgePadding,
    this.semanticLabel,
    this.onDismiss,
  })  : anchors = editableTextState.contextMenuAnchors,
        _items = null,
        _buttonItems = editableTextState.contextMenuButtonItems,
        _extraItems = extraItems;

  /// Creates a [GlassEditMenu] wired to a [SelectableRegionState].
  GlassEditMenu.selectable({
    super.key,
    required SelectableRegionState selectableRegionState,
    List<GlassEditMenuItem> extraItems = const <GlassEditMenuItem>[],
    this.overflowMode = GlassEditMenuOverflowMode.menu,
    this.settings,
    this.quality,
    this.maxWidth,
    this.menuWidth = kDefaultMenuWidth,
    this.verticalGap = kDefaultVerticalGap,
    this.edgePadding = kDefaultEdgePadding,
    this.semanticLabel,
    this.onDismiss,
  })  : anchors = selectableRegionState.contextMenuAnchors,
        _items = null,
        _buttonItems = selectableRegionState.contextMenuButtonItems,
        _extraItems = extraItems;

  /// Height of the resting horizontal Liquid Glass edit pill (`44 pt`,
  /// calibrated against iOS 27 `_UIEditMenuListView`).
  static const double kPillHeight = 44.0;

  /// Corner radius of the resting stadium pill (`22 pt`).
  static const double kPillRadius = kPillHeight / 2.0;

  /// Default width of the expanded vertical overflow menu (`250 pt`, matching
  /// iOS 27 `_UIContextMenuListView`).
  static const double kDefaultMenuWidth = 250.0;

  /// Corner radius of the expanded vertical overflow menu (`32 pt`, matching
  /// iOS 27 `_UIContextMenuListView` and `GlassMenu`).
  static const double kMenuBorderRadius = 32.0;

  /// Default vertical separation between the selection anchor and the menu
  /// (`15 pt`).
  static const double kDefaultVerticalGap = 15.0;

  /// Default horizontal safe-area edge margin (`8 pt`).
  static const double kDefaultEdgePadding = 8.0;

  /// Default maximum horizontal pill width before paginating or overflowing
  /// (`356 pt`, matching iOS 27 so `Cut | Copy | Paste | Select All >` fits
  /// cleanly on standard iPhone widths).
  static const double kDefaultMaxPillWidth = 356.0;

  /// Adaptive `contextMenuBuilder` recommended as the default for editable
  /// text fields.
  ///
  /// When [SystemContextMenu.isSupportedByField] returns `true` (native iOS
  /// 16+ editable fields), delegates to [SystemContextMenu.editableText] so
  /// users get native OS Liquid Glass, Apple Intelligence Writing Tools,
  /// AutoFill, and zero paste permission prompts. Everywhere else (Android,
  /// macOS, Windows, Linux, Web, iOS < 16), renders [GlassEditMenu].
  static Widget adaptiveBuilder(
    BuildContext context,
    EditableTextState editableTextState,
  ) {
    if (SystemContextMenu.isSupportedByField(editableTextState)) {
      return SystemContextMenu.editableText(
        editableTextState: editableTextState,
      );
    }
    return GlassEditMenu.editableText(editableTextState: editableTextState);
  }

  /// Drop-in `contextMenuBuilder` that always renders [GlassEditMenu] for an
  /// [EditableTextState] across all platforms (including iOS).
  static Widget builder(
    BuildContext context,
    EditableTextState editableTextState,
  ) {
    return GlassEditMenu.editableText(editableTextState: editableTextState);
  }

  /// Drop-in `contextMenuBuilder` for `SelectionArea` and [SelectableRegion].
  static Widget selectableRegionBuilder(
    BuildContext context,
    SelectableRegionState selectableRegionState,
  ) {
    return GlassEditMenu.selectable(
      selectableRegionState: selectableRegionState,
    );
  }

  /// Anchor points describing the selection bounds in overlay coordinates.
  final TextSelectionToolbarAnchors anchors;

  /// Explicit menu items when constructed via the default constructor.
  final List<GlassEditMenuItem>? _items;

  /// Raw Flutter button items resolved lazily in `build` for localization.
  final List<ContextMenuButtonItem>? _buttonItems;

  /// Additional items appended after [_buttonItems].
  final List<GlassEditMenuItem> _extraItems;

  /// How items exceeding the horizontal pill width are revealed.
  ///
  /// Defaults to [GlassEditMenuOverflowMode.menu].
  final GlassEditMenuOverflowMode overflowMode;

  /// Optional glass optical overrides for the edit pill and overflow menu.
  final LiquidGlassSettings? settings;

  /// Rendering quality tier override (`premium` / `standard` / `minimal`).
  ///
  /// When null, follows [GlassThemeHelpers.nativeStyleQuality] capped by any
  /// enclosing [GlassAdaptiveScope].
  final GlassQuality? quality;

  /// Optional maximum horizontal width of the `44 pt` pill before paginating
  /// or showing the circular overflow chevron.
  ///
  /// Always further clamped to the available viewport safe width. Defaults to
  /// `min(356 pt, viewportSafeWidth)`.
  final double? maxWidth;

  /// Width of the expanded vertical overflow menu platter. Defaults to `250 pt`.
  final double menuWidth;

  /// Vertical gap between the selection anchor and the menu edge.
  /// Defaults to `15 pt`.
  final double verticalGap;

  /// Minimum margin between the menu and viewport safe edges.
  /// Defaults to `8 pt`.
  final double edgePadding;

  /// Optional accessibility label for the edit menu container.
  /// Defaults to `'Edit menu'`.
  final String? semanticLabel;

  /// Optional callback invoked when Escape is pressed while not expanded in
  /// vertical menu mode (in expanded mode, Escape collapses back to the pill).
  final VoidCallback? onDismiss;

  @override
  State<GlassEditMenu> createState() => _GlassEditMenuState();
}

class _GlassEditMenuState extends State<GlassEditMenu>
    with TickerProviderStateMixin {
  // Native UIEditMenuInteraction show spring: ω₀ = 22.8 rad/s, ζ = 0.85
  // stiffness = ω₀² = 519.84, damping = 2 * ζ * ω₀ = 38.76
  static const SpringDescription _kShowSpring = SpringDescription(
    mass: 1.0,
    stiffness: 519.84,
    damping: 38.76,
  );

  static const double _kItemHorizontalPadding = 16.0;
  static const double _kPillOuterInset = 4.0;
  static const double _kMinItemWidth = 44.0;
  static const double _kChevronButtonSize = 36.0;
  static const double _kChevronSlotWidth = 44.0;
  static const double _kDividerWidth = 1.0;
  static const double _kVerticalRowHeight = 42.0;
  static const double _kVerticalMenuPadding = 10.0;

  late final SingleSpringController _openController;
  late final SingleSpringController _expandController;

  bool _didStartOpen = false;
  bool _isExpanded = false;
  int _pageIndex = 0;
  int? _scrubSlot;

  @override
  void initState() {
    super.initState();
    _openController = SingleSpringController(
      vsync: this,
      spring: _kShowSpring,
      initialValue: 0.0,
    );
    _expandController = SingleSpringController(
      vsync: this,
      spring: GlassSpring.snappy(duration: const Duration(milliseconds: 340)),
      initialValue: 0.0,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_didStartOpen) {
      _didStartOpen = true;
      final reduceMotion = GlassAccessibilityData.of(context).reduceMotion;
      if (reduceMotion) {
        _openController.setValue(1.0);
      } else {
        _openController.animateTo(1.0);
      }
    }
  }

  @override
  void didUpdateWidget(GlassEditMenu oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.overflowMode != widget.overflowMode &&
        widget.overflowMode == GlassEditMenuOverflowMode.paginate &&
        _isExpanded) {
      _collapseMenu(immediate: true);
    }
  }

  @override
  void dispose() {
    _openController.dispose();
    _expandController.dispose();
    super.dispose();
  }

  List<GlassEditMenuItem> _resolveItems(BuildContext context) {
    if (widget._items != null) return widget._items!;
    final raw = widget._buttonItems ?? const <ContextMenuButtonItem>[];
    return <GlassEditMenuItem>[
      for (final item in raw)
        GlassEditMenuItem.fromContextMenuButtonItem(context, item),
      ...widget._extraItems,
    ];
  }

  void _expandMenu() {
    if (_isExpanded) return;
    HapticFeedback.selectionClick();
    setState(() => _isExpanded = true);
    if (GlassAccessibilityData.of(context).reduceMotion) {
      _expandController.setValue(1.0);
    } else {
      _expandController.animateTo(1.0);
    }
  }

  void _collapseMenu({bool immediate = false}) {
    if (!_isExpanded) return;
    setState(() => _isExpanded = false);
    if (immediate || GlassAccessibilityData.of(context).reduceMotion) {
      _expandController.setValue(0.0);
    } else {
      _expandController.animateTo(0.0);
    }
  }

  void _handleEscape() {
    if (_isExpanded) {
      _collapseMenu();
    } else {
      widget.onDismiss?.call();
    }
  }

  void _invokeItem(GlassEditMenuItem item) {
    if (!item.isInteractive) return;
    HapticFeedback.selectionClick();
    item.onPressed?.call();
  }

  List<double> _measureItemWidths(
    BuildContext context,
    List<GlassEditMenuItem> items,
    TextStyle labelStyle,
    double maxItemWidth,
  ) {
    final textDirection = Directionality.of(context);
    final textScaler = MediaQuery.textScalerOf(context);
    // Merge ambient DefaultTextStyle (e.g. CupertinoSystemText / SF Pro on iOS)
    // so TextPainter measures the exact font glyphs rendered by Text.
    final effectiveStyle = DefaultTextStyle.of(context).style.merge(labelStyle);
    final widths = <double>[];
    for (final item in items) {
      final painter = TextPainter(
        text: TextSpan(text: item.label, style: effectiveStyle),
        maxLines: 1,
        textDirection: textDirection,
        textScaler: textScaler,
      )..layout(maxWidth: maxItemWidth);
      final natural =
          painter.width.ceilToDouble() + _kItemHorizontalPadding * 2 + 1.0;
      painter.dispose();
      widths.add(natural.clamp(_kMinItemWidth, maxItemWidth));
    }
    return widths;
  }

  /// Splits [items] into horizontal pages fitting within [maxPillWidth].
  ///
  /// When [overflowToMenu] is `true`, only the first page is needed (if all
  /// items don't fit, the first page reserves space for the trailing overflow
  /// chevron). When `false`, greedy pagination reserves leading/trailing
  /// chevron widths as needed so every page fits strictly inside [maxPillWidth].
  _EditMenuLayoutPlan _planPages({
    required List<GlassEditMenuItem> items,
    required List<double> widths,
    required double maxPillWidth,
    required bool overflowToMenu,
  }) {
    // Check if everything fits on a single page with zero chevrons.
    final totalAll = _kPillOuterInset * 2 +
        widths.fold<double>(0.0, (sum, w) => sum + w) +
        math.max(0, items.length - 1) * _kDividerWidth;
    if (totalAll <= maxPillWidth || items.length <= 1) {
      final singleWidth = math.min(totalAll, maxPillWidth);
      return _EditMenuLayoutPlan(
        pages: <List<int>>[List<int>.generate(items.length, (i) => i)],
        pageWidths: <double>[singleWidth],
        hasOverflow: false,
      );
    }

    if (overflowToMenu) {
      // Fit as many items as possible alongside the circular trailing overflow
      // chevron (no divider before the circular button, matching iOS 27).
      final budget = math.max(
        _kMinItemWidth,
        maxPillWidth - _kPillOuterInset - _kChevronSlotWidth,
      );
      final firstPage = <int>[];
      var used = 0.0;
      for (var i = 0; i < items.length; i++) {
        final divider = firstPage.isEmpty ? 0.0 : _kDividerWidth;
        if (firstPage.isEmpty || used + divider + widths[i] <= budget) {
          firstPage.add(i);
          used += divider + widths[i];
        } else {
          break;
        }
      }
      final pillWidth = math.min(
        maxPillWidth,
        _kPillOuterInset + used + _kChevronSlotWidth,
      );
      return _EditMenuLayoutPlan(
        pages: <List<int>>[firstPage],
        pageWidths: <double>[pillWidth],
        hasOverflow: true,
      );
    }

    // Greedy horizontal pagination.
    final pages = <List<int>>[];
    final pageWidths = <double>[];
    var cursor = 0;
    while (cursor < items.length) {
      final isFirst = pages.isEmpty;
      final leadingReserve = isFirst ? _kPillOuterInset : _kChevronSlotWidth;

      // Test if all remaining items fit on this final page (no trailing chevron).
      var remainingSum = 0.0;
      for (var i = cursor; i < items.length; i++) {
        if (i > cursor) remainingSum += _kDividerWidth;
        remainingSum += widths[i];
      }
      if (leadingReserve + remainingSum + _kPillOuterInset <= maxPillWidth) {
        pages.add(
          List<int>.generate(items.length - cursor, (i) => cursor + i),
        );
        pageWidths.add(leadingReserve + remainingSum + _kPillOuterInset);
        break;
      }

      // Otherwise reserve space for the trailing chevron as well.
      const trailingReserve = _kChevronSlotWidth;
      final budget = math.max(
        _kMinItemWidth,
        maxPillWidth - leadingReserve - trailingReserve,
      );
      final page = <int>[];
      var used = 0.0;
      while (cursor < items.length) {
        final divider = page.isEmpty ? 0.0 : _kDividerWidth;
        if (page.isEmpty || used + divider + widths[cursor] <= budget) {
          page.add(cursor);
          used += divider + widths[cursor];
          cursor++;
        } else {
          break;
        }
      }
      pages.add(page);
      pageWidths.add(
        math.min(maxPillWidth, leadingReserve + used + trailingReserve),
      );
    }

    return _EditMenuLayoutPlan(
      pages: pages,
      pageWidths: pageWidths,
      hasOverflow: pages.length > 1,
    );
  }

  double _computeVerticalMenuHeight(
    List<GlassEditMenuItem> items,
    double maxHeight,
  ) {
    final height =
        _kVerticalMenuPadding * 2 + items.length * _kVerticalRowHeight;
    return height.clamp(GlassEditMenu.kPillHeight, maxHeight);
  }

  @override
  Widget build(BuildContext context) {
    final items = _resolveItems(context);
    if (items.isEmpty) return const SizedBox.shrink();

    final isDark = GlassTheme.brightnessOf(context) == Brightness.dark;
    final textDirection = Directionality.of(context);
    final isRtl = textDirection == TextDirection.rtl;
    final mediaSize = MediaQuery.sizeOf(context);
    final mediaPadding = MediaQuery.paddingOf(context);
    final viewInsets = MediaQuery.viewInsetsOf(context);

    final safeHorizontal = mediaPadding.left + mediaPadding.right;
    final availableScreenWidth = math.max(
      _kMinItemWidth,
      mediaSize.width - safeHorizontal - widget.edgePadding * 2,
    );
    final maxPillWidth = math.min(
      widget.maxWidth ?? GlassEditMenu.kDefaultMaxPillWidth,
      availableScreenWidth,
    );
    final effectiveMenuWidth = math.min(widget.menuWidth, availableScreenWidth);

    final topLimit = mediaPadding.top + widget.edgePadding;
    final bottomLimit = mediaSize.height -
        math.max(mediaPadding.bottom, viewInsets.bottom) -
        widget.edgePadding;
    final maxMenuHeight = math.max(
      GlassEditMenu.kPillHeight,
      bottomLimit - topLimit,
    );

    final labelColor =
        isDark ? CupertinoColors.label.darkColor : CupertinoColors.label.color;
    final destructiveColor = isDark
        ? CupertinoColors.systemRed.darkColor
        : CupertinoColors.systemRed.color;
    final dividerColor =
        isDark ? const Color(0x22FFFFFF) : const Color(0x18000000);
    final highlightColor =
        isDark ? const Color(0x22FFFFFF) : const Color(0x14000000);
    final chevronFillColor =
        isDark ? const Color(0x1AFFFFFF) : const Color(0x0E000000);

    final pillLabelStyle = DefaultTextStyle.of(context).style.merge(
          TextStyle(
            fontSize: 15.0,
            fontWeight: FontWeight.w400,
            letterSpacing: -0.24,
            color: labelColor,
            decoration: TextDecoration.none,
          ),
        );

    final maxItemWidth = math.max(
      _kMinItemWidth,
      maxPillWidth - _kChevronSlotWidth - _kPillOuterInset,
    );
    final itemWidths =
        _measureItemWidths(context, items, pillLabelStyle, maxItemWidth);
    final overflowToMenu =
        widget.overflowMode == GlassEditMenuOverflowMode.menu;
    final plan = _planPages(
      items: items,
      widths: itemWidths,
      maxPillWidth: maxPillWidth,
      overflowToMenu: overflowToMenu,
    );

    final safePage = _pageIndex.clamp(0, plan.pages.length - 1);
    final pageIndices = plan.pages[safePage];
    final pillWidth = plan.pageWidths[safePage];
    final showLeadingChevron = !overflowToMenu && safePage > 0;
    final showTrailingChevron =
        overflowToMenu ? plan.hasOverflow : safePage < plan.pages.length - 1;

    final verticalHeight = _computeVerticalMenuHeight(items, maxMenuHeight);

    final effectiveQuality = GlassThemeHelpers.resolveQuality(
      context,
      widgetQuality: widget.quality,
      fallback: GlassThemeHelpers.nativeStyleQuality(context),
    );
    final effectiveSettings = GlassThemeHelpers.resolveSettings(
      context,
      explicit: widget.settings,
      isOverlayPlatter: true,
      quality: effectiveQuality,
    );

    final reduceMotion = GlassAccessibilityData.of(context).reduceMotion;
    final Widget pillContent = _buildPillContent(
      items: items,
      itemWidths: itemWidths,
      pageIndices: pageIndices,
      pillWidth: pillWidth,
      labelStyle: pillLabelStyle,
      destructiveColor: destructiveColor,
      dividerColor: dividerColor,
      highlightColor: highlightColor,
      chevronFillColor: chevronFillColor,
      labelColor: labelColor,
      showLeadingChevron: showLeadingChevron,
      showTrailingChevron: showTrailingChevron,
      overflowToMenu: overflowToMenu,
      isRtl: isRtl,
      reduceMotion: reduceMotion,
      onPrevPage: () {
        HapticFeedback.selectionClick();
        setState(() {
          _scrubSlot = null;
          _pageIndex = math.max(0, safePage - 1);
        });
      },
      onNextOrOverflow: () {
        if (overflowToMenu) {
          setState(() => _scrubSlot = null);
          _expandMenu();
        } else {
          HapticFeedback.selectionClick();
          setState(() {
            _scrubSlot = null;
            _pageIndex = math.min(plan.pages.length - 1, safePage + 1);
          });
        }
      },
    );

    final Widget verticalContent = _buildVerticalMenuContent(
      items: items,
      labelColor: labelColor,
      destructiveColor: destructiveColor,
      highlightColor: highlightColor,
      reduceMotion: reduceMotion,
    );

    return OverlayScrollNotificationBoundary(
      child: OverlayEscapeScope(
        active: _isExpanded || widget.onDismiss != null,
        onDismiss:
            (_isExpanded || widget.onDismiss != null) ? _handleEscape : null,
        child: ListenableBuilder(
          listenable: Listenable.merge(<Listenable>[
            _openController,
            _expandController,
          ]),
          builder: (context, _) {
            final openT = _openController.value;
            final expandT = _expandController.value.clamp(0.0, 1.0);
            final scale = lerpDouble(0.84, 1.0, openT)!.clamp(0.5, 1.12);
            final visibility = openT.clamp(0.0, 1.0);

            final currentWidth =
                lerpDouble(pillWidth, effectiveMenuWidth, expandT)!;
            final currentHeight = lerpDouble(
              GlassEditMenu.kPillHeight,
              verticalHeight,
              expandT,
            )!;
            final currentRadius = lerpDouble(
              GlassEditMenu.kPillRadius,
              GlassEditMenu.kMenuBorderRadius,
              expandT,
            )!;

            final Widget body;
            if (expandT <= 0.001) {
              body = pillContent;
            } else if (expandT >= 0.999) {
              body = verticalContent;
            } else {
              final pillOpacity = (1.0 - expandT * 2.0).clamp(0.0, 1.0);
              final menuOpacity = ((expandT - 0.35) / 0.65).clamp(0.0, 1.0);
              final morphAlignment =
                  isRtl ? Alignment.topLeft : Alignment.topRight;
              body = Stack(
                fit: StackFit.expand,
                clipBehavior: Clip.hardEdge,
                children: [
                  if (pillOpacity > 0.0)
                    Opacity(
                      opacity: pillOpacity,
                      child: ClipRect(
                        child: OverflowBox(
                          alignment: morphAlignment,
                          minWidth: pillWidth,
                          maxWidth: pillWidth,
                          minHeight: GlassEditMenu.kPillHeight,
                          maxHeight: GlassEditMenu.kPillHeight,
                          child: pillContent,
                        ),
                      ),
                    ),
                  if (menuOpacity > 0.0)
                    Opacity(
                      opacity: menuOpacity,
                      child: ClipRect(
                        child: OverflowBox(
                          alignment: morphAlignment,
                          minWidth: effectiveMenuWidth,
                          maxWidth: effectiveMenuWidth,
                          minHeight: 0.0,
                          maxHeight: verticalHeight,
                          child: verticalContent,
                        ),
                      ),
                    ),
                ],
              );
            }

            return CustomSingleChildLayout(
              delegate: _GlassEditMenuLayoutDelegate(
                anchors: widget.anchors,
                topLimit: topLimit,
                bottomLimit: bottomLimit,
                leftLimit: mediaPadding.left + widget.edgePadding,
                rightLimit:
                    mediaSize.width - mediaPadding.right - widget.edgePadding,
                verticalGap: widget.verticalGap,
                pillWidth: pillWidth,
                expandT: expandT,
                isRtl: isRtl,
              ),
              child: TextFieldTapRegion(
                child: Semantics(
                  container: true,
                  explicitChildNodes: true,
                  label: widget.semanticLabel ?? 'Edit menu',
                  child: Transform.scale(
                    scale: scale,
                    child: GlassBackdropGroup(
                      enabled: false,
                      child: GlassMaterializeScope(
                        glassProgress: visibility,
                        contentOpacity: visibility,
                        contentSigma: (1.0 - visibility) * 2.0,
                        child: SizedBox(
                          width: currentWidth,
                          height: currentHeight,
                          child: AdaptiveGlass(
                            shape: LiquidRoundedSuperellipse(
                              borderRadius: currentRadius,
                            ),
                            settings: effectiveSettings,
                            quality: effectiveQuality,
                            useOwnLayer: true,
                            child: body,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildPillContent({
    required List<GlassEditMenuItem> items,
    required List<double> itemWidths,
    required List<int> pageIndices,
    required double pillWidth,
    required TextStyle labelStyle,
    required Color destructiveColor,
    required Color dividerColor,
    required Color highlightColor,
    required Color chevronFillColor,
    required Color labelColor,
    required bool showLeadingChevron,
    required bool showTrailingChevron,
    required bool overflowToMenu,
    required bool isRtl,
    required bool reduceMotion,
    required VoidCallback onPrevPage,
    required VoidCallback onNextOrOverflow,
  }) {
    // Build logical slot list first so we know exact per-slot widths before
    // constructing children (avoiding Flexible's equal-share width cap that
    // would otherwise truncate longer labels like "Select All" even when
    // shorter neighbors leave plenty of room).
    final logicalSlots = <({
      double width,
      bool enabled,
      bool isChevron,
      VoidCallback onTap,
    })>[];
    if (showLeadingChevron) {
      logicalSlots.add((
        width: _kChevronSlotWidth,
        enabled: true,
        isChevron: true,
        onTap: onPrevPage,
      ));
    }
    for (final itemIndex in pageIndices) {
      final item = items[itemIndex];
      logicalSlots.add((
        width: itemWidths[itemIndex],
        enabled: item.isInteractive,
        isChevron: false,
        onTap: () => _invokeItem(item),
      ));
    }
    if (showTrailingChevron) {
      logicalSlots.add((
        width: _kChevronSlotWidth,
        enabled: true,
        isChevron: true,
        onTap: onNextOrOverflow,
      ));
    }

    // Resolve exact visual left/width for each slot so the pill row, sliding
    // capsule highlight, and horizontal finger-scrub hit testing agree 1:1 in
    // both LTR & RTL.
    final leadingInset = showLeadingChevron ? 0.0 : _kPillOuterInset;
    final trailingInset = showTrailingChevron ? 0.0 : _kPillOuterInset;
    final itemDividerCount = math.max(0, pageIndices.length - 1);
    final dividerTotal = itemDividerCount * _kDividerWidth;
    final rawSlotsWidth =
        logicalSlots.fold<double>(0.0, (sum, s) => sum + s.width);
    final availableForSlots = math.max(
      1.0,
      pillWidth - leadingInset - trailingInset - dividerTotal,
    );
    final scale = rawSlotsWidth > availableForSlots
        ? availableForSlots / rawSlotsWidth
        : 1.0;

    final slotRects = <({double left, double width})>[];
    var cursor = leadingInset;
    for (var i = 0; i < logicalSlots.length; i++) {
      final hasLeadingDivider =
          i > 0 && !logicalSlots[i].isChevron && !logicalSlots[i - 1].isChevron;
      if (hasLeadingDivider) cursor += _kDividerWidth;
      final w = logicalSlots[i].width * scale;
      final visualLeft = isRtl ? math.max(0.0, pillWidth - cursor - w) : cursor;
      slotRects.add((left: visualLeft, width: w));
      cursor += w;
    }

    final children = <Widget>[];
    final suppressButtonHighlight = _scrubSlot != null;

    void addDivider() {
      children.add(
        Container(
          width: _kDividerWidth,
          height: 18.0,
          color: dividerColor,
        ),
      );
    }

    var slotIdx = 0;
    if (showLeadingChevron) {
      final w = logicalSlots[slotIdx++].width * scale;
      children.add(
        SizedBox(
          width: w,
          child: _EditMenuChevronButton(
            icon: isRtl
                ? CupertinoIcons.chevron_right
                : CupertinoIcons.chevron_left,
            color: labelColor,
            fillColor: chevronFillColor,
            highlightColor: highlightColor,
            semanticLabel: 'Previous',
            suppressHighlight: suppressButtonHighlight,
            reduceMotion: reduceMotion,
            onTap: onPrevPage,
          ),
        ),
      );
    } else {
      children.add(const SizedBox(width: _kPillOuterInset));
    }

    for (var i = 0; i < pageIndices.length; i++) {
      if (i > 0) addDivider();
      final itemIndex = pageIndices[i];
      final item = items[itemIndex];
      final w = logicalSlots[slotIdx++].width * scale;
      children.add(
        SizedBox(
          width: w,
          child: _EditMenuPillButton(
            item: item,
            labelStyle: item.isDestructive
                ? labelStyle.copyWith(color: destructiveColor)
                : labelStyle,
            highlightColor: highlightColor,
            suppressHighlight: suppressButtonHighlight,
            reduceMotion: reduceMotion,
            onTap: () => _invokeItem(item),
          ),
        ),
      );
    }

    if (showTrailingChevron) {
      final w = logicalSlots[slotIdx++].width * scale;
      children.add(
        SizedBox(
          width: w,
          child: _EditMenuChevronButton(
            icon: isRtl
                ? CupertinoIcons.chevron_left
                : CupertinoIcons.chevron_right,
            color: labelColor,
            fillColor: chevronFillColor,
            highlightColor: highlightColor,
            semanticLabel: overflowToMenu ? 'More actions' : 'Next',
            suppressHighlight: suppressButtonHighlight,
            reduceMotion: reduceMotion,
            onTap: onNextOrOverflow,
          ),
        ),
      );
    } else {
      children.add(const SizedBox(width: _kPillOuterInset));
    }

    int? hitSlot(Offset localPosition) {
      if (localPosition.dy < -28.0 ||
          localPosition.dy > GlassEditMenu.kPillHeight + 28.0 ||
          localPosition.dx < 0.0 ||
          localPosition.dx > pillWidth) {
        return null;
      }
      for (var i = 0; i < slotRects.length; i++) {
        final r = slotRects[i];
        if (localPosition.dx >= r.left &&
            localPosition.dx <= r.left + r.width + _kDividerWidth) {
          return logicalSlots[i].enabled ? i : null;
        }
      }
      return null;
    }

    void updateScrub(Offset localPosition) {
      final next = hitSlot(localPosition);
      if (next == _scrubSlot) return;
      if (next != null) HapticFeedback.selectionClick();
      setState(() => _scrubSlot = next);
    }

    final activeScrub = _scrubSlot != null && _scrubSlot! < slotRects.length
        ? slotRects[_scrubSlot!]
        : null;

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onHorizontalDragStart: (d) => updateScrub(d.localPosition),
      onHorizontalDragUpdate: (d) => updateScrub(d.localPosition),
      onHorizontalDragCancel: () {
        if (_scrubSlot != null) setState(() => _scrubSlot = null);
      },
      onHorizontalDragEnd: (_) {
        final idx = _scrubSlot;
        if (idx != null) setState(() => _scrubSlot = null);
        if (idx != null &&
            idx < logicalSlots.length &&
            logicalSlots[idx].enabled) {
          logicalSlots[idx].onTap();
        }
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (activeScrub != null)
            AnimatedPositioned(
              duration: reduceMotion
                  ? Duration.zero
                  : const Duration(milliseconds: 110),
              curve: Curves.easeOutCubic,
              left: activeScrub.left + 3.0,
              width: math.max(0.0, activeScrub.width - 6.0),
              top: 3.0,
              bottom: 3.0,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: highlightColor,
                    borderRadius: BorderRadius.circular(20.0),
                  ),
                ),
              ),
            ),
          Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: children,
          ),
        ],
      ),
    );
  }

  Widget _buildVerticalMenuContent({
    required List<GlassEditMenuItem> items,
    required Color labelColor,
    required Color destructiveColor,
    required Color highlightColor,
    required bool reduceMotion,
  }) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(_kVerticalMenuPadding),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final item in items)
            _EditMenuVerticalRow(
              item: item,
              labelColor: labelColor,
              destructiveColor: destructiveColor,
              highlightColor: highlightColor,
              reduceMotion: reduceMotion,
              onTap: () => _invokeItem(item),
            ),
        ],
      ),
    );
  }
}

@immutable
class _EditMenuLayoutPlan {
  const _EditMenuLayoutPlan({
    required this.pages,
    required this.pageWidths,
    required this.hasOverflow,
  });

  final List<List<int>> pages;
  final List<double> pageWidths;
  final bool hasOverflow;
}

class _GlassEditMenuLayoutDelegate extends SingleChildLayoutDelegate {
  const _GlassEditMenuLayoutDelegate({
    required this.anchors,
    required this.topLimit,
    required this.bottomLimit,
    required this.leftLimit,
    required this.rightLimit,
    required this.verticalGap,
    required this.pillWidth,
    required this.expandT,
    required this.isRtl,
  });

  final TextSelectionToolbarAnchors anchors;
  final double topLimit;
  final double bottomLimit;
  final double leftLimit;
  final double rightLimit;
  final double verticalGap;
  final double pillWidth;
  final double expandT;
  final bool isRtl;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      constraints.loosen();

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final primary = anchors.primaryAnchor;
    final secondary = anchors.secondaryAnchor ?? primary;

    final availableAbove = primary.dy - topLimit;
    final availableBelow = bottomLimit - secondary.dy;

    final double rawY;
    final bool fitsAbove = childSize.height + verticalGap <= availableAbove;
    final bool fitsBelow = childSize.height + verticalGap <= availableBelow;
    if (fitsAbove) {
      rawY = primary.dy - verticalGap - childSize.height;
    } else if (fitsBelow || availableBelow > availableAbove) {
      rawY = secondary.dy + verticalGap;
    } else {
      rawY = primary.dy - verticalGap - childSize.height;
    }

    final maxY = math.max(topLimit, bottomLimit - childSize.height);
    final y = rawY.clamp(topLimit, maxY);

    final anchorX = fitsAbove ? primary.dx : secondary.dx;
    final maxPillX = math.max(leftLimit, rightLimit - pillWidth);
    final pillLeft = (anchorX - pillWidth / 2.0).clamp(leftLimit, maxPillX);
    final pillRight = pillLeft + pillWidth;

    final maxX = math.max(leftLimit, rightLimit - childSize.width);
    final centeredX = (anchorX - childSize.width / 2.0).clamp(leftLimit, maxX);
    // Match iOS 27: when expanding out of the trailing `>` chevron into the
    // 250 pt vertical menu, pin the trailing edge to the pill's trailing edge
    // (LTR: right edge, RTL: left edge), clamped to safe screen margins.
    final trailingAlignedX =
        (isRtl ? pillLeft : pillRight - childSize.width).clamp(leftLimit, maxX);
    final x = lerpDouble(centeredX, trailingAlignedX, expandT)!;

    return Offset(x, y);
  }

  @override
  bool shouldRelayout(_GlassEditMenuLayoutDelegate oldDelegate) =>
      anchors != oldDelegate.anchors ||
      topLimit != oldDelegate.topLimit ||
      bottomLimit != oldDelegate.bottomLimit ||
      leftLimit != oldDelegate.leftLimit ||
      rightLimit != oldDelegate.rightLimit ||
      verticalGap != oldDelegate.verticalGap ||
      pillWidth != oldDelegate.pillWidth ||
      expandT != oldDelegate.expandT ||
      isRtl != oldDelegate.isRtl;
}

class _EditMenuInteractiveRegion extends StatefulWidget {
  const _EditMenuInteractiveRegion({
    required this.enabled,
    required this.semanticLabel,
    required this.onTap,
    required this.builder,
    this.suppressHighlight = false,
    this.reduceMotion = false,
  });

  final bool enabled;
  final String semanticLabel;
  final VoidCallback onTap;
  final bool suppressHighlight;
  final bool reduceMotion;
  final Widget Function(BuildContext context, bool highlighted) builder;

  @override
  State<_EditMenuInteractiveRegion> createState() =>
      _EditMenuInteractiveRegionState();
}

class _EditMenuInteractiveRegionState
    extends State<_EditMenuInteractiveRegion> {
  bool _pressed = false;
  bool _hovered = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.enabled;
    final highlighted = enabled &&
        !widget.suppressHighlight &&
        (_pressed || _hovered || _focused);
    final pressedScale =
        enabled && _pressed && !widget.suppressHighlight ? 0.96 : 1.0;
    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.semanticLabel,
      excludeSemantics: true,
      onTap: enabled ? widget.onTap : null,
      child: FocusableActionDetector(
        enabled: enabled,
        onShowHoverHighlight: (v) => setState(() => _hovered = v),
        onShowFocusHighlight: (v) => setState(() => _focused = v),
        mouseCursor:
            enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
        actions: enabled
            ? <Type, Action<Intent>>{
                ActivateIntent: CallbackAction<ActivateIntent>(
                  onInvoke: (_) {
                    widget.onTap();
                    return null;
                  },
                ),
                ButtonActivateIntent: CallbackAction<ButtonActivateIntent>(
                  onInvoke: (_) {
                    widget.onTap();
                    return null;
                  },
                ),
              }
            : const <Type, Action<Intent>>{},
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: enabled ? (_) => setState(() => _pressed = true) : null,
          onTapUp: enabled ? (_) => setState(() => _pressed = false) : null,
          onTapCancel: enabled ? () => setState(() => _pressed = false) : null,
          onTap: enabled ? widget.onTap : null,
          child: AnimatedScale(
            scale: pressedScale,
            duration: widget.reduceMotion
                ? Duration.zero
                : const Duration(milliseconds: 100),
            curve: Curves.easeOutCubic,
            child: widget.builder(context, highlighted),
          ),
        ),
      ),
    );
  }
}

class _EditMenuPillButton extends StatelessWidget {
  const _EditMenuPillButton({
    required this.item,
    required this.labelStyle,
    required this.highlightColor,
    required this.onTap,
    this.suppressHighlight = false,
    this.reduceMotion = false,
  });

  final GlassEditMenuItem item;
  final TextStyle labelStyle;
  final Color highlightColor;
  final bool suppressHighlight;
  final bool reduceMotion;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final interactive = item.isInteractive;
    return _EditMenuInteractiveRegion(
      enabled: interactive,
      semanticLabel: item.semanticLabel ?? item.label,
      suppressHighlight: suppressHighlight,
      reduceMotion: reduceMotion,
      onTap: onTap,
      builder: (context, highlighted) => Container(
        height: GlassEditMenu.kPillHeight,
        constraints: const BoxConstraints(minWidth: 44.0),
        padding: const EdgeInsets.all(3.0),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: highlighted ? highlightColor : null,
            borderRadius: BorderRadius.circular(19.0),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 13.0),
            child: Center(
              widthFactor: 1.0,
              child: Opacity(
                opacity: interactive ? 1.0 : 0.4,
                child: Text(
                  item.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: labelStyle,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _EditMenuChevronButton extends StatelessWidget {
  const _EditMenuChevronButton({
    required this.icon,
    required this.color,
    required this.fillColor,
    required this.highlightColor,
    required this.semanticLabel,
    required this.onTap,
    this.suppressHighlight = false,
    this.reduceMotion = false,
  });

  final IconData icon;
  final Color color;
  final Color fillColor;
  final Color highlightColor;
  final String semanticLabel;
  final bool suppressHighlight;
  final bool reduceMotion;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return _EditMenuInteractiveRegion(
      enabled: true,
      semanticLabel: semanticLabel,
      suppressHighlight: suppressHighlight,
      reduceMotion: reduceMotion,
      onTap: onTap,
      builder: (context, highlighted) => SizedBox(
        width: _GlassEditMenuState._kChevronSlotWidth,
        height: GlassEditMenu.kPillHeight,
        child: Center(
          child: Container(
            width: _GlassEditMenuState._kChevronButtonSize,
            height: _GlassEditMenuState._kChevronButtonSize,
            decoration: BoxDecoration(
              color: highlighted ? highlightColor : fillColor,
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Icon(
                icon,
                size: 16.0,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _EditMenuVerticalRow extends StatelessWidget {
  const _EditMenuVerticalRow({
    required this.item,
    required this.labelColor,
    required this.destructiveColor,
    required this.highlightColor,
    required this.onTap,
    this.reduceMotion = false,
  });

  final GlassEditMenuItem item;
  final Color labelColor;
  final Color destructiveColor;
  final Color highlightColor;
  final bool reduceMotion;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final interactive = item.isInteractive;
    final fg = item.isDestructive ? destructiveColor : labelColor;
    return _EditMenuInteractiveRegion(
      enabled: interactive,
      semanticLabel: item.semanticLabel ?? item.label,
      reduceMotion: reduceMotion,
      onTap: onTap,
      builder: (context, highlighted) => Container(
        height: _GlassEditMenuState._kVerticalRowHeight,
        padding: const EdgeInsetsDirectional.symmetric(horizontal: 18.0),
        decoration: BoxDecoration(
          color: highlighted ? highlightColor : null,
          borderRadius: BorderRadius.circular(20.0),
        ),
        child: Opacity(
          opacity: interactive ? 1.0 : 0.4,
          child: Row(
            children: [
              Expanded(
                child: Text(
                  item.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 17.0,
                    fontWeight: FontWeight.w400,
                    letterSpacing: -0.41,
                    color: fg,
                    decoration: TextDecoration.none,
                  ),
                ),
              ),
              if (item.icon != null) ...[
                const SizedBox(width: 12.0),
                IconTheme(
                  data: IconThemeData(size: 18.0, color: fg),
                  child: item.icon!,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
