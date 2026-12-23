import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';

import '../../src/renderer/liquid_glass_renderer.dart';
import '../../src/widgets/overlays/glass_menu_scope.dart';
import '../../theme/glass_theme.dart';
import '../../types/glass_quality.dart';
import '../shared/glass_accessibility_scope.dart';
import '../shared/glass_focus_region.dart';
import '../surfaces/glass_tab_bar.dart' show GlassSegment;
import 'glass_segmented_control.dart';

/// Presentation style for [GlassPalettePicker].
///
/// Mirrors SwiftUI's `PickerStyle.palette`:
/// - [automatic]: renders as an inline horizontal swatch/icon palette row when
///   placed inside a `GlassMenu` or `GlassContextMenu`, and automatically falls
///   back to [GlassSegmentedControl] when placed standalone outside a menu.
/// - [palette]: always renders the horizontal swatch/icon palette row (ideal
///   inside `GlassPopover`, `GlassColorWell`, `GlassModalSheet`, or toolbars).
/// - [segmented]: always renders as a [GlassSegmentedControl].
enum GlassPaletteStyle {
  /// Palette row inside `GlassMenu` / `GlassContextMenu`; segmented control
  /// outside menus.
  automatic,

  /// Always render the horizontal swatch/icon palette row.
  palette,

  /// Always render as a [GlassSegmentedControl].
  segmented,
}

/// An option inside a [GlassPalettePicker].
///
/// Use [GlassPaletteOption.color] for circular colour swatches (tag colours,
/// highlighters, theme accents), [GlassPaletteOption.icon] for SF-Symbol /
/// Cupertino icon palettes (text alignment, view modes, quick tools), or
/// [GlassPaletteOption.custom] for arbitrary cell content.
@immutable
class GlassPaletteOption<T> {
  /// Creates a circular colour swatch option.
  const GlassPaletteOption.color({
    required this.value,
    required Color this.color,
    required this.semanticLabel,
    this.enabled = true,
  })  : icon = null,
        builder = null;

  /// Creates an icon palette option.
  const GlassPaletteOption.icon({
    required this.value,
    required IconData this.icon,
    required this.semanticLabel,
    this.color,
    this.enabled = true,
  }) : builder = null;

  /// Creates a custom palette option rendered via [builder].
  const GlassPaletteOption.custom({
    required this.value,
    required Widget Function(BuildContext context, bool isSelected)
        this.builder,
    required this.semanticLabel,
    this.enabled = true,
  })  : color = null,
        icon = null;

  /// The value represented by this option.
  final T value;

  /// Swatch colour (for [GlassPaletteOption.color]) or optional explicit icon
  /// tint (for [GlassPaletteOption.icon]).
  final Color? color;

  /// Icon glyph for [GlassPaletteOption.icon].
  final IconData? icon;

  /// Custom cell widget builder for [GlassPaletteOption.custom].
  final Widget Function(BuildContext context, bool isSelected)? builder;

  /// Accessibility label announced by VoiceOver / TalkBack and used as the
  /// segment tooltip/label in segmented fallback mode.
  final String semanticLabel;

  /// Whether this option can be selected. Disabled options render dimmed and
  /// are skipped by taps, keyboard selection, and menu finger-scrubbing.
  final bool enabled;

  bool get _isColorSwatch => icon == null && builder == null && color != null;
}

/// A horizontal swatch or icon picker calibrated to iOS 27's SwiftUI
/// `Picker.pickerStyle(.palette)` and `UIMenu(.displayAsPalette)`.
///
/// Inside a `GlassMenu`, `GlassPullDownButton`, or `GlassContextMenu`,
/// [GlassPalettePicker] renders a compact `54 pt` horizontal row of colour
/// swatches or icon buttons directly over the host menu's glass platter with
/// **zero nested `BackdropFilter`s**, matching native iOS 27's `8 pt`-radius
/// translucent selection plate (`42 × 38 pt` / `38 × 38 pt`) and supporting
/// continuous press-and-slide finger scrubbing with per-swatch haptics.
///
/// Outside a menu, `style: GlassPaletteStyle.automatic` (the default) mirrors
/// SwiftUI by falling back to a [GlassSegmentedControl]. Pass
/// `style: GlassPaletteStyle.palette` to render the swatch/icon palette row
/// directly inside a `GlassPopover`, `GlassColorWell`, `GlassModalSheet`, or
/// inline toolbar.
///
/// ## Usage
///
/// ```dart
/// GlassMenu(
///   trigger: const Icon(CupertinoIcons.ellipsis_circle),
///   items: [
///     GlassPalettePicker<Color>(
///       title: 'Tag Color',
///       value: _tagColor,
///       onChanged: (c) => setState(() => _tagColor = c),
///       options: const [
///         GlassPaletteOption.color(
///           value: CupertinoColors.systemRed,
///           color: CupertinoColors.systemRed,
///           semanticLabel: 'Red',
///         ),
///         GlassPaletteOption.color(
///           value: CupertinoColors.systemOrange,
///           color: CupertinoColors.systemOrange,
///           semanticLabel: 'Orange',
///         ),
///         GlassPaletteOption.color(
///           value: CupertinoColors.systemYellow,
///           color: CupertinoColors.systemYellow,
///           semanticLabel: 'Yellow',
///         ),
///         GlassPaletteOption.color(
///           value: CupertinoColors.systemGreen,
///           color: CupertinoColors.systemGreen,
///           semanticLabel: 'Green',
///         ),
///         GlassPaletteOption.color(
///           value: CupertinoColors.systemBlue,
///           color: CupertinoColors.systemBlue,
///           semanticLabel: 'Blue',
///         ),
///       ],
///     ),
///     GlassMenuItem(
///       title: 'Rename',
///       icon: CupertinoIcons.pencil,
///       onTap: _rename,
///     ),
///   ],
/// )
/// ```
class GlassPalettePicker<T> extends StatefulWidget
    implements PreferredSizeWidget {
  /// Creates an iOS 27 Liquid Glass palette picker.
  const GlassPalettePicker({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
    this.title,
    this.style = GlassPaletteStyle.automatic,
    this.closeMenuOnSelect = true,
    this.rowHeight = _kDefaultRowHeight,
    this.swatchSize = _kDefaultSwatchSize,
    this.iconSize = _kDefaultIconSize,
    this.wrap = false,
    this.crossAxisCount,
    this.enableHaptics = true,
    this.padding,
    this.quality,
    this.settings,
  })  : assert(rowHeight > 0, 'rowHeight must be positive'),
        assert(swatchSize > 0, 'swatchSize must be positive'),
        assert(iconSize > 0, 'iconSize must be positive'),
        assert(
          crossAxisCount == null || crossAxisCount > 0,
          'crossAxisCount must be positive',
        );

  /// Live iOS 27.0 `_UICollectionViewOrthogonalScrollView` palette row height.
  static const double _kDefaultRowHeight = 54.0;

  /// Live iOS 27.0 `_UIContextMenuHeaderView` height above a titled palette.
  static const double _kHeaderHeight = 28.0;

  /// Live iOS 27.0 colour swatch circle diameter (`26 × 26 pt`).
  static const double _kDefaultSwatchSize = 26.0;

  /// Live iOS 27.0 palette SF-Symbol icon size (`20–21 pt`).
  static const double _kDefaultIconSize = 20.0;

  /// The selectable options rendered in reading order (automatically mirrored
  /// in RTL).
  final List<GlassPaletteOption<T>> options;

  /// Currently selected value, or `null` if no option is selected.
  final T? value;

  /// Called when the user selects an enabled option. When `null`, the picker is
  /// disabled.
  final ValueChanged<T>? onChanged;

  /// Optional compact section header rendered above the palette row in iOS 27's
  /// `13 pt` secondary label style (e.g. `'Tag Color'` or `'Alignment'`).
  final String? title;

  /// Controls whether the picker adapts automatically to menu vs. standalone
  /// contexts, or forces palette / segmented presentation.
  ///
  /// Defaults to [GlassPaletteStyle.automatic].
  final GlassPaletteStyle style;

  /// Whether selecting an option dismisses an enclosing `GlassMenu` or
  /// `GlassContextMenu`.
  ///
  /// Defaults to `true` (matching native iOS 27 `UIMenu(.displayAsPalette)`).
  /// Set to `false` to keep the menu open for live previewing.
  final bool closeMenuOnSelect;

  /// Height of each palette row in logical pixels.
  ///
  /// Defaults to `54.0`, calibrated against live iOS 27.0.
  final double rowHeight;

  /// Diameter of circular colour swatches in logical pixels.
  ///
  /// Defaults to `26.0`, calibrated against live iOS 27.0.
  final double swatchSize;

  /// Point size of icons for [GlassPaletteOption.icon] options.
  ///
  /// Defaults to `20.0`, calibrated against live iOS 27.0.
  final double iconSize;

  /// When `false` (default, matching iOS 27's orthogonal palette strip), up to
  /// 5 options distribute evenly across the available width and longer lists
  /// scroll horizontally cleanly. When `true`, options wrap into multiple rows
  /// (useful inside `GlassPopover` or `GlassColorWell` grids).
  final bool wrap;

  /// Optional fixed number of columns per row when [wrap] is `true`.
  final int? crossAxisCount;

  /// Whether to trigger subtle selection haptics on swatch tap and continuous
  /// finger-scrubbing transitions.
  ///
  /// Defaults to `true`.
  final bool enableHaptics;

  /// Optional padding around the palette content.
  ///
  /// Defaults to [EdgeInsets.zero] (both `GlassMenu` and `GlassContextMenu`
  /// already provide `12 pt` horizontal platter inset).
  final EdgeInsetsGeometry? padding;

  /// Rendering quality forwarded to [GlassSegmentedControl] when rendered in
  /// segmented mode. Ignored in palette mode (zero nested glass passes).
  final GlassQuality? quality;

  /// Glass settings forwarded to [GlassSegmentedControl] when rendered in
  /// segmented mode. Ignored in palette mode.
  final LiquidGlassSettings? settings;

  @override
  Size get preferredSize {
    final headerHeight = title != null ? _kHeaderHeight : 0.0;
    if (wrap && options.isNotEmpty) {
      final cols = crossAxisCount ?? 5;
      final rows = (options.length / cols).ceil().clamp(1, 20);
      return Size.fromHeight(headerHeight + rows * rowHeight);
    }
    return Size.fromHeight(headerHeight + rowHeight);
  }

  @override
  State<GlassPalettePicker<T>> createState() => _GlassPalettePickerState<T>();
}

class _GlassPalettePickerState<T> extends State<GlassPalettePicker<T>>
    implements GlassMenuGlideTarget {
  static const double _kMinCellWidth = 42.0;
  static const double _kPlateHeight = 38.0;
  static const double _kPlateRadius = 8.0;

  GlassMenuScope? _menuScope;
  GlassMenuGlideRegistry? _registeredRegistry;
  late List<GlobalKey> _cellKeys;
  late List<FocusNode> _cellFocusNodes;
  final List<FocusNode> _pendingDisposeFocusNodes = [];
  int? _hoveredIndex;
  int? _pressedIndex;

  @override
  void initState() {
    super.initState();
    _cellKeys = List<GlobalKey>.generate(
      widget.options.length,
      (_) => GlobalKey(),
    );
    _cellFocusNodes = List<FocusNode>.generate(
      widget.options.length,
      (_) => FocusNode(),
    );
  }

  @override
  void didUpdateWidget(covariant GlassPalettePicker<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldLen = _cellFocusNodes.length;
    final newLen = widget.options.length;
    if (newLen > oldLen) {
      _cellKeys.addAll(
        List<GlobalKey>.generate(newLen - oldLen, (_) => GlobalKey()),
      );
      _cellFocusNodes.addAll(
        List<FocusNode>.generate(newLen - oldLen, (_) => FocusNode()),
      );
    } else if (newLen < oldLen) {
      _cellKeys.removeRange(newLen, oldLen);
      // Defer disposal until after finalizeTree() detaches removed Focus
      // widgets, while also draining in dispose() if unmounted this frame.
      final retired = _cellFocusNodes.sublist(newLen, oldLen);
      _cellFocusNodes.removeRange(newLen, oldLen);
      _pendingDisposeFocusNodes.addAll(retired);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        for (final node in retired) {
          if (_pendingDisposeFocusNodes.remove(node)) {
            node.dispose();
          }
        }
      });
    }
    if (_hoveredIndex != null && !_isInteractiveOption(_hoveredIndex!)) {
      _hoveredIndex = null;
    }
    if (_pressedIndex != null && !_isInteractiveOption(_pressedIndex!)) {
      _pressedIndex = null;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _menuScope = GlassMenuScope.maybeOf(context);
    final nextRegistry =
        (_menuScope?.isInteractive ?? false) ? _menuScope?.glideRegistry : null;
    if (!identical(_registeredRegistry, nextRegistry)) {
      _registeredRegistry?.unregister(this);
      _registeredRegistry = nextRegistry;
      _registeredRegistry?.register(this);
    }
  }

  @override
  void dispose() {
    _registeredRegistry?.unregister(this);
    _registeredRegistry = null;
    for (final node in _cellFocusNodes) {
      node.dispose();
    }
    for (final node in _pendingDisposeFocusNodes) {
      node.dispose();
    }
    _pendingDisposeFocusNodes.clear();
    super.dispose();
  }

  void _moveFocus(int fromIndex, int delta) {
    final count = widget.options.length;
    if (count == 0) return;
    final dir =
        Directionality.of(context) == TextDirection.rtl ? -delta : delta;
    for (var step = 1; step <= count; step++) {
      final candidate = (fromIndex + dir * step) % count;
      final normalized = candidate < 0 ? candidate + count : candidate;
      if (_isInteractiveOption(normalized)) {
        _cellFocusNodes[normalized].requestFocus();
        return;
      }
    }
  }

  bool get _isEnabled => widget.onChanged != null;

  bool _isInteractiveOption(int index) {
    if (!_isEnabled || index < 0 || index >= widget.options.length) {
      return false;
    }
    return widget.options[index].enabled;
  }

  void _selectIndex(int index, {bool fireHaptic = true}) {
    if (!_isInteractiveOption(index)) return;
    final option = widget.options[index];
    if (fireHaptic && widget.enableHaptics) {
      HapticFeedback.selectionClick();
    }
    widget.onChanged?.call(option.value);
    if (widget.closeMenuOnSelect && _menuScope != null) {
      _menuScope!.closeMenu();
    }
  }

  // ── GlassMenuGlideTarget ──────────────────────────────────────────────────

  @override
  bool handleGlidePosition(Offset globalPosition) {
    if (!mounted || !_isEnabled) return false;

    int? hitIndex;
    bool insideRow = false;
    final selfBox = context.findRenderObject() as RenderBox?;
    if (selfBox != null && selfBox.hasSize) {
      final local = selfBox.globalToLocal(globalPosition);
      insideRow = selfBox.paintBounds.contains(local);
    }

    if (insideRow) {
      for (var i = 0; i < _cellKeys.length; i++) {
        final ctx = _cellKeys[i].currentContext;
        if (ctx == null) continue;
        final box = ctx.findRenderObject() as RenderBox?;
        if (box == null || !box.hasSize) continue;
        final local = box.globalToLocal(globalPosition);
        if (box.paintBounds.contains(local)) {
          if (_isInteractiveOption(i)) {
            hitIndex = i;
          }
          break;
        }
      }
    }

    if (_hoveredIndex != hitIndex) {
      setState(() => _hoveredIndex = hitIndex);
      if (hitIndex != null && widget.enableHaptics) {
        HapticFeedback.selectionClick();
      }
    }
    return insideRow;
  }

  @override
  bool commitGlideSelection() {
    final idx = _hoveredIndex;
    if (idx == null || !_isInteractiveOption(idx)) return false;
    _selectIndex(idx, fireHaptic: false);
    return true;
  }

  @override
  void clearGlideSelection() {
    if (_hoveredIndex != null && mounted) {
      setState(() => _hoveredIndex = null);
    }
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  bool get _resolveAsSegmented {
    return switch (widget.style) {
      GlassPaletteStyle.palette => false,
      GlassPaletteStyle.segmented => true,
      GlassPaletteStyle.automatic => _menuScope == null,
    };
  }

  @override
  Widget build(BuildContext context) {
    if (widget.options.isEmpty) {
      return const SizedBox.shrink();
    }

    if (_resolveAsSegmented) {
      return _buildSegmentedFallback(context);
    }

    final isDark = GlassTheme.brightnessOf(context) == Brightness.dark;
    final reduceMotion = GlassAccessibilityData.of(context).reduceMotion;
    final effectivePadding = widget.padding ?? EdgeInsets.zero;

    final titleColor =
        isDark ? const Color(0x8CFFFFFF) : const Color(0x8C000000);

    return Padding(
      padding: effectivePadding,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.title != null)
            SizedBox(
              height: GlassPalettePicker._kHeaderHeight,
              child: Align(
                alignment: AlignmentDirectional.bottomStart,
                child: Padding(
                  padding: const EdgeInsetsDirectional.only(
                    start: 12.0,
                    end: 12.0,
                    bottom: 2.0,
                  ),
                  child: Text(
                    widget.title!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.0,
                      fontWeight: FontWeight.w500,
                      letterSpacing: -0.08,
                      color: titleColor,
                      decoration: TextDecoration.none,
                    ),
                  ),
                ),
              ),
            ),
          _buildPaletteLayout(
            context,
            isDark: isDark,
            reduceMotion: reduceMotion,
          ),
        ],
      ),
    );
  }

  Widget _buildPaletteLayout(
    BuildContext context, {
    required bool isDark,
    required bool reduceMotion,
  }) {
    if (widget.wrap) {
      return LayoutBuilder(
        builder: (context, constraints) {
          final count = widget.options.length;
          final double maxWidth = constraints.hasBoundedWidth
              ? constraints.maxWidth
              : math.min(count, widget.crossAxisCount ?? 5) * _kMinCellWidth;
          final int cols = widget.crossAxisCount ??
              math.max(1, (maxWidth / _kMinCellWidth).floor());
          final int rowCount = (count / cols).ceil();
          final double cellWidth = maxWidth / cols;

          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (int row = 0; row < rowCount; row++)
                SizedBox(
                  height: widget.rowHeight,
                  child: Row(
                    children: [
                      for (int col = 0; col < cols; col++)
                        if (row * cols + col < count)
                          SizedBox(
                            width: cellWidth,
                            height: widget.rowHeight,
                            child: _buildCell(
                              context,
                              row * cols + col,
                              cellWidth: cellWidth,
                              isDark: isDark,
                              reduceMotion: reduceMotion,
                            ),
                          )
                        else
                          SizedBox(width: cellWidth),
                    ],
                  ),
                ),
            ],
          );
        },
      );
    }

    return SizedBox(
      height: widget.rowHeight,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final count = widget.options.length;
          final bool hasWidth =
              constraints.hasBoundedWidth && constraints.maxWidth.isFinite;
          final double availableWidth =
              hasWidth ? constraints.maxWidth : count * _kMinCellWidth;
          final bool needsScroll =
              hasWidth && (count * _kMinCellWidth) > availableWidth + 0.5;

          if (!needsScroll) {
            final double cellWidth = availableWidth / count;
            return Row(
              children: [
                for (int i = 0; i < count; i++)
                  Expanded(
                    child: _buildCell(
                      context,
                      i,
                      cellWidth: cellWidth,
                      isDark: isDark,
                      reduceMotion: reduceMotion,
                    ),
                  ),
              ],
            );
          }

          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (int i = 0; i < count; i++)
                  SizedBox(
                    width: _kMinCellWidth,
                    height: widget.rowHeight,
                    child: _buildCell(
                      context,
                      i,
                      cellWidth: _kMinCellWidth,
                      isDark: isDark,
                      reduceMotion: reduceMotion,
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildCell(
    BuildContext context,
    int index, {
    required double cellWidth,
    required bool isDark,
    required bool reduceMotion,
  }) {
    final option = widget.options[index];
    final bool enabled = _isEnabled && option.enabled;
    final bool isSelected = widget.value == option.value;
    final bool isHovered = _hoveredIndex == index;
    final bool isPressed = _pressedIndex == index;
    final bool highlighted = isSelected || isHovered || isPressed;

    // Measured live iOS 27.0 palette selection plate:
    // 42 × 38 pt (color) / 38 × 38 pt (icon), 8 pt continuous radius.
    final double plateWidth = math.min(
      cellWidth - 2.0,
      option._isColorSwatch ? 42.0 : 38.0,
    );
    final double plateHeight = math.min(widget.rowHeight - 8.0, _kPlateHeight);

    final Color plateColor;
    if (isHovered || isPressed) {
      plateColor = isDark ? const Color(0x24FFFFFF) : const Color(0x1C000000);
    } else if (isSelected) {
      plateColor = isDark ? const Color(0x1AFFFFFF) : const Color(0x14000000);
    } else {
      plateColor = const Color(0x00000000);
    }

    final Widget glyph = _buildGlyph(
      context,
      option,
      isSelected: isSelected,
      isDark: isDark,
    );

    final Widget scaledGlyph = reduceMotion
        ? glyph
        : AnimatedScale(
            scale: (isHovered || isPressed) ? 1.06 : 1.0,
            duration: const Duration(milliseconds: 120),
            curve: Curves.easeOutCubic,
            child: glyph,
          );

    final Widget plate = SizedBox(
      width: plateWidth,
      height: plateHeight,
      child: DecoratedBox(
        decoration: ShapeDecoration(
          color: highlighted ? plateColor : const Color(0x00000000),
          shape: RoundedSuperellipseBorder(
            borderRadius: BorderRadius.circular(_kPlateRadius),
          ),
        ),
        child: Center(child: scaledGlyph),
      ),
    );

    final Widget cellContent = Opacity(
      opacity: enabled ? 1.0 : 0.38,
      child: Center(child: plate),
    );

    return KeyedSubtree(
      key: _cellKeys[index],
      child: CallbackShortcuts(
        bindings: enabled
            ? <ShortcutActivator, VoidCallback>{
                const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
                    _moveFocus(index, 1),
                const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
                    _moveFocus(index, -1),
              }
            : const <ShortcutActivator, VoidCallback>{},
        child: GlassFocusRegion(
          focusNode: _cellFocusNodes[index],
          enabled: enabled,
          isButton: true,
          tracksSelection: true,
          isSelected: isSelected,
          semanticLabel: option.semanticLabel,
          shape: const LiquidRoundedSuperellipse(borderRadius: _kPlateRadius),
          onKeyboardActivate: enabled ? () => _selectIndex(index) : null,
          semanticOnTap: enabled ? () => _selectIndex(index) : null,
          child: MouseRegion(
            cursor:
                enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
            onEnter:
                enabled ? (_) => setState(() => _hoveredIndex = index) : null,
            onExit: (_) {
              if (_hoveredIndex == index) {
                setState(() => _hoveredIndex = null);
              }
            },
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown:
                  enabled ? (_) => setState(() => _pressedIndex = index) : null,
              onTapUp: enabled
                  ? (_) {
                      if (_pressedIndex == index) {
                        setState(() => _pressedIndex = null);
                      }
                    }
                  : null,
              onTapCancel: () {
                if (_pressedIndex == index) {
                  setState(() => _pressedIndex = null);
                }
              },
              onTap: enabled
                  ? () {
                      if (_registeredRegistry?.pointerUpHandled ?? false) {
                        return;
                      }
                      _registeredRegistry?.markTapHandled();
                      _selectIndex(index);
                    }
                  : null,
              child: cellContent,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildGlyph(
    BuildContext context,
    GlassPaletteOption<T> option, {
    required bool isSelected,
    required bool isDark,
  }) {
    if (option.builder != null) {
      return option.builder!(context, isSelected);
    }
    if (option.icon != null) {
      final Color iconColor = option.color ??
          (isDark ? CupertinoColors.white : const Color(0xFF000000));
      return Icon(
        option.icon,
        size: widget.iconSize,
        color: iconColor,
      );
    }
    return CustomPaint(
      size: Size.square(widget.swatchSize),
      painter: _PaletteSwatchPainter(
        color: option.color!,
        isDark: isDark,
      ),
    );
  }

  Widget _buildSegmentedFallback(BuildContext context) {
    final isDark = GlassTheme.brightnessOf(context) == Brightness.dark;
    int selectedIndex =
        widget.options.indexWhere((o) => o.value == widget.value);
    if (selectedIndex < 0) selectedIndex = 0;

    final segments = <GlassSegment>[
      for (final option in widget.options)
        GlassSegment(
          semanticLabel: option.semanticLabel,
          tooltip: option.semanticLabel,
          enabled: _isEnabled && option.enabled,
          icon: option.builder != null
              ? option.builder!(context, widget.value == option.value)
              : option.icon != null
                  ? Icon(
                      option.icon,
                      size: widget.iconSize,
                      color: option.color,
                    )
                  : CustomPaint(
                      size: Size.square(math.min(widget.swatchSize, 20.0)),
                      painter: _PaletteSwatchPainter(
                        color: option.color!,
                        isDark: isDark,
                      ),
                    ),
        ),
    ];

    final control = GlassSegmentedControl(
      segments: segments,
      selectedIndex: selectedIndex,
      onSegmentSelected: (index) => _selectIndex(index),
      quality: widget.quality,
      settings: widget.settings,
    );

    if (widget.title == null) return control;

    final titleColor =
        isDark ? const Color(0x99FFFFFF) : const Color(0x99000000);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.only(start: 4.0, bottom: 6.0),
          child: Text(
            widget.title!,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13.0,
              fontWeight: FontWeight.w500,
              color: titleColor,
              decoration: TextDecoration.none,
            ),
          ),
        ),
        control,
      ],
    );
  }
}

/// Paints a single circular colour swatch with an optional micro-checkerboard
/// backing for translucent colours and a hairline contrast ring for very light
/// or very dark swatches.
class _PaletteSwatchPainter extends CustomPainter {
  const _PaletteSwatchPainter({
    required this.color,
    required this.isDark,
  });

  final Color color;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = math.min(size.width, size.height) * 0.5;
    final center = Offset(size.width * 0.5, size.height * 0.5);
    final rect = Rect.fromCircle(center: center, radius: radius);

    if (color.a < 0.995) {
      canvas.save();
      canvas.clipPath(Path()..addOval(rect));
      _paintCheckerboard(canvas, rect, isDark: isDark, cellSize: 4.5);
      canvas.drawCircle(center, radius, Paint()..color = color);
      canvas.restore();
    } else {
      canvas.drawCircle(center, radius, Paint()..color = color);
    }

    // Subtle hairline border so near-white swatches in Light mode or near-black
    // swatches in Dark mode remain crisply defined against the platter.
    final luma = color.r * 0.2126 + color.g * 0.7152 + color.b * 0.0722;
    final needsContrastRim =
        (!isDark && luma > 0.80) || (isDark && luma < 0.16) || color.a < 0.45;
    if (needsContrastRim) {
      canvas.drawCircle(
        center,
        radius - 0.25,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.5
          ..color = isDark ? const Color(0x40FFFFFF) : const Color(0x24000000),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _PaletteSwatchPainter oldDelegate) =>
      color != oldDelegate.color || isDark != oldDelegate.isDark;
}

void _paintCheckerboard(
  Canvas canvas,
  Rect rect, {
  required bool isDark,
  required double cellSize,
}) {
  final lightCell = Paint()
    ..color = isDark ? const Color(0xFF636366) : const Color(0xFFFFFFFF);
  final darkCell = Paint()
    ..color = isDark ? const Color(0xFF3A3A3C) : const Color(0xFFD1D1D6);
  canvas.drawRect(rect, lightCell);
  final cols = (rect.width / cellSize).ceil();
  final rows = (rect.height / cellSize).ceil();
  for (var row = 0; row < rows; row++) {
    for (var col = 0; col < cols; col++) {
      if ((row + col).isOdd) {
        canvas.drawRect(
          Rect.fromLTWH(
            rect.left + col * cellSize,
            rect.top + row * cellSize,
            cellSize,
            cellSize,
          ),
          darkCell,
        );
      }
    }
  }
}
