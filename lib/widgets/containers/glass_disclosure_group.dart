import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';

import '../../src/renderer/liquid_glass_renderer.dart';
import '../../types/glass_quality.dart';
import '../../types/glass_surface_style.dart';
import '../shared/glass_accessibility_scope.dart';
import '../shared/glass_focus_region.dart';
import '../shared/glass_solid_surface.dart';
import 'glass_container.dart';
import 'glass_divider.dart';
import 'glass_list_tile.dart';

/// A collapsible disclosure accordion group rendered with liquid glass styling,
/// providing direct parity with SwiftUI's `DisclosureGroup`.
///
/// [GlassDisclosureGroup] presents a header row with an interactive title, optional
/// leading icon, and an animated disclosure chevron. Tapping toggles the visibility
/// of its child rows with a smooth curve-driven height transition.
///
/// ## Modes
///
/// 1. **Grouped mode** (default constructor): Designed for placement inside
///    [GlassGroupedSection] or [GlassContainer.card]. Shares the outer glass platter.
/// 2. **Standalone mode** ([GlassDisclosureGroup.standalone]): Manages its own
///    independent [GlassContainer] layer with superellipse curvature.
///
/// ## Usage
///
/// ```dart
/// GlassGroupedSection(
///   header: const Text('PREFERENCES'),
///   children: [
///     GlassDisclosureGroup(
///       leading: const Icon(CupertinoIcons.bell),
///       title: const Text('Notifications'),
///       initiallyExpanded: true,
///       children: [
///         GlassListTile(
///           title: const Text('Allow Alerts'),
///           trailing: CupertinoSwitch(value: true, onChanged: (v) {}),
///         ),
///         GlassListTile(
///           title: const Text('Show Previews'),
///           subtitle: const Text('When Unlocked'),
///           trailing: GlassListTile.chevron,
///         ),
///       ],
///     ),
///   ],
/// )
/// ```
class GlassDisclosureGroup extends StatefulWidget {
  /// Creates a [GlassDisclosureGroup] designed to be nested inside
  /// a [GlassGroupedSection] or [GlassContainer.card].
  const GlassDisclosureGroup({
    super.key,
    required this.title,
    required this.children,
    this.subtitle,
    this.leading,
    this.trailing,
    this.isExpanded,
    this.initiallyExpanded = false,
    this.onExpansionChanged,
    this.contentPadding = const EdgeInsets.symmetric(
      horizontal: 16,
      vertical: 12,
    ),
    this.childrenPadding,
    this.animationDuration = const Duration(milliseconds: 250),
    this.animationCurve = Curves.easeInOutCubic,
    this.spring,
    this.enableHaptics = true,
    this.showDividers = true,
    this.titleStyle,
    this.subtitleStyle,
    this.leadingIconColor,
    this.headerBuilder,
  })  : _useOwnLayer = false,
        _settings = null,
        _quality = null,
        surfaceStyle = null,
        color = null,
        shape = null;

  /// Creates a standalone [GlassDisclosureGroup] that renders inside its
  /// own independent [GlassContainer.card].
  const GlassDisclosureGroup.standalone({
    super.key,
    required this.title,
    required this.children,
    this.subtitle,
    this.leading,
    this.trailing,
    this.isExpanded,
    this.initiallyExpanded = false,
    this.onExpansionChanged,
    this.contentPadding = const EdgeInsets.symmetric(
      horizontal: 16,
      vertical: 12,
    ),
    this.childrenPadding,
    this.animationDuration = const Duration(milliseconds: 250),
    this.animationCurve = Curves.easeInOutCubic,
    this.spring,
    this.enableHaptics = true,
    this.showDividers = true,
    this.titleStyle,
    this.subtitleStyle,
    this.leadingIconColor,
    this.headerBuilder,
    LiquidGlassSettings? settings,
    GlassQuality? quality,
    this.surfaceStyle,
    this.color,
    this.shape,
  })  : _useOwnLayer = true,
        _settings = settings,
        _quality = quality;

  /// Primary title widget displayed in the disclosure header.
  final Widget title;

  /// Optional subtitle widget displayed under [title].
  final Widget? subtitle;

  /// Optional leading widget (e.g. an [Icon] or [CircleAvatar]).
  final Widget? leading;

  /// Optional custom trailing widget.
  ///
  /// If null, an animated iOS-style rotating chevron is displayed.
  final Widget? trailing;

  /// The list of child widgets revealed when expanded.
  final List<Widget> children;

  /// Controlled expansion state.
  ///
  /// When non-null, the widget operates in strict controlled mode: user taps
  /// and programmatic calls ([GlassDisclosureGroupState.toggle],
  /// [GlassDisclosureGroupState.expand],
  /// [GlassDisclosureGroupState.collapse]) invoke [onExpansionChanged] without
  /// mutating local state or starting animations. The parent owns the expansion
  /// state and drives transitions by updating [isExpanded]. When
  /// [onExpansionChanged] is null in controlled mode, tapping the header is a
  /// no-op and does not fire haptics.
  final bool? isExpanded;

  /// Initial expansion state when [isExpanded] is null.
  ///
  /// Defaults to `false`.
  final bool initiallyExpanded;

  /// Callback invoked when the expansion state changes.
  final ValueChanged<bool>? onExpansionChanged;

  /// Padding for the header row.
  ///
  /// Defaults to `EdgeInsets.symmetric(horizontal: 16, vertical: 12)` matching iOS list insets.
  final EdgeInsetsGeometry contentPadding;

  /// Padding around the expanded children container.
  ///
  /// Defaults to a 20pt leading indent, matching native `DisclosureGroup`.
  /// The header divider is never indented.
  final EdgeInsetsGeometry? childrenPadding;

  /// Duration of the expansion and collapse animation.
  ///
  /// Defaults to 250 milliseconds.
  final Duration animationDuration;

  /// Easing curve for the expansion and collapse animation.
  ///
  /// Defaults to [Curves.easeInOutCubic]. Ignored when [spring] is provided.
  final Curve animationCurve;

  /// Optional spring physics for the expansion and collapse animation.
  ///
  /// When provided, expansion and collapse are driven by an authentic iOS
  /// spring physics simulation via [SpringSimulation] rather than [animationCurve].
  final SpringDescription? spring;

  /// Whether to trigger subtle haptic feedback when toggling expansion.
  ///
  /// Defaults to `true`.
  final bool enableHaptics;

  /// Whether to automatically insert [GlassDivider]s between adjacent expanded children.
  ///
  /// Defaults to `true`.
  final bool showDividers;

  /// Custom text style for [title].
  final TextStyle? titleStyle;

  /// Custom text style for [subtitle].
  final TextStyle? subtitleStyle;

  /// Tint applied to [leading] icon.
  final Color? leadingIconColor;

  /// Optional custom builder for the entire header row.
  final Widget Function(
    BuildContext context,
    bool isExpanded,
    VoidCallback toggle,
  )? headerBuilder;

  /// How the standalone card is painted ([GlassDisclosureGroup.standalone] only).
  ///
  /// If null, inherits from the nearest ancestor [InheritedGlassSurfaceStyle],
  /// falling back to [GlassSurfaceStyle.glass].
  ///
  /// - [GlassSurfaceStyle.glass]: Renders a 12pt superellipse glass card.
  /// - [GlassSurfaceStyle.solid]: Renders a flat opaque 26pt superellipse card
  ///   matching native iOS inset-grouped lists, and clips children to the
  ///   card's corners.
  final GlassSurfaceStyle? surfaceStyle;

  /// Explicit fill color override for a solid standalone card
  /// ([GlassDisclosureGroup.standalone] only).
  final Color? color;

  /// Custom shape for the standalone card ([GlassDisclosureGroup.standalone] only).
  ///
  /// If null, uses [GlassContainer.card]'s default shape: a 12pt superellipse
  /// for [GlassSurfaceStyle.glass], 26pt for [GlassSurfaceStyle.solid].
  final LiquidShape? shape;

  final bool _useOwnLayer;
  final LiquidGlassSettings? _settings;
  final GlassQuality? _quality;

  @override
  State<GlassDisclosureGroup> createState() => GlassDisclosureGroupState();
}

/// State for [GlassDisclosureGroup] providing programmatic toggle capabilities.
class GlassDisclosureGroupState extends State<GlassDisclosureGroup>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  CurvedAnimation? _curvedAnimation;
  late Animation<double> _heightFactor;
  late Animation<double> _chevronTurns;

  bool _isExpanded = false;
  bool _isPressed = false;
  bool _reduceMotion = false;
  final ValueNotifier<bool> _isFocused = ValueNotifier(false);

  /// Whether the disclosure group is currently expanded.
  bool get isExpanded => _isExpanded;

  @override
  void initState() {
    super.initState();
    _isExpanded = widget.isExpanded ?? widget.initiallyExpanded;

    _controller = AnimationController(
      duration: widget.animationDuration,
      vsync: this,
      value: _isExpanded ? 1.0 : 0.0,
    );

    _initAnimation();
  }

  void _initAnimation() {
    _curvedAnimation?.dispose();
    _curvedAnimation = null;
    if (widget.spring != null) {
      _heightFactor = _controller;
      _chevronTurns = Tween<double>(begin: 0.0, end: 0.25).animate(_controller);
    } else {
      final curvedAnimation = CurvedAnimation(
        parent: _controller,
        curve: widget.animationCurve,
        reverseCurve: widget.animationCurve.flipped,
      );
      _curvedAnimation = curvedAnimation;
      _heightFactor = curvedAnimation;
      _chevronTurns =
          Tween<double>(begin: 0.0, end: 0.25).animate(curvedAnimation);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = GlassAccessibilityData.of(context).reduceMotion;
  }

  @override
  void didUpdateWidget(covariant GlassDisclosureGroup oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.animationDuration != oldWidget.animationDuration) {
      _controller.duration = widget.animationDuration;
    }
    if (widget.spring != oldWidget.spring ||
        widget.animationCurve != oldWidget.animationCurve) {
      _initAnimation();
    }
    if (widget.isExpanded != null && widget.isExpanded != _isExpanded) {
      // Parent-driven change: don't echo back through onExpansionChanged
      // (it would fire during build and loop into the parent's setState).
      _setExpanded(widget.isExpanded!, notify: false);
    }
  }

  @override
  void dispose() {
    _curvedAnimation?.dispose();
    _curvedAnimation = null;
    _controller.dispose();
    _isFocused.dispose();
    super.dispose();
  }

  /// Toggles the disclosure group expansion state.
  void toggle() {
    _handleUserExpansion(!_isExpanded);
  }

  /// Programmatically expands the disclosure group.
  void expand() {
    if (!_isExpanded) {
      _handleUserExpansion(true);
    }
  }

  /// Programmatically collapses the disclosure group.
  void collapse() {
    if (_isExpanded) {
      _handleUserExpansion(false);
    }
  }

  void _handleUserExpansion(bool next) {
    if (_isExpanded == next) return;
    if (widget.isExpanded != null) {
      // Controlled mode: the parent owns the expansion state. Notify it
      // without mutating local state or starting animations; didUpdateWidget
      // drives the transition when the parent updates `isExpanded`.
      final onExpansionChanged = widget.onExpansionChanged;
      if (onExpansionChanged != null) {
        if (widget.enableHaptics) {
          HapticFeedback.selectionClick();
        }
        onExpansionChanged(next);
      }
      return;
    }
    _setExpanded(next, notify: true);
  }

  void _setExpanded(bool expanded, {bool notify = true}) {
    if (_isExpanded == expanded) return;

    if (notify && widget.enableHaptics) {
      HapticFeedback.selectionClick();
    }

    setState(() {
      _isExpanded = expanded;
      final target = _isExpanded ? 1.0 : 0.0;
      if (_reduceMotion) {
        _controller.value = target;
      } else if (widget.spring != null) {
        _controller
            .animateWith(
          SpringSimulation(widget.spring!, _controller.value, target, 0.0),
        )
            .whenCompleteOrCancel(() {
          if (mounted &&
              !_controller.isAnimating &&
              (_isExpanded ? 1.0 : 0.0) == target) {
            _controller.value = target;
          }
        });
      } else {
        if (_isExpanded) {
          _controller.forward();
        } else {
          _controller.reverse();
        }
      }
    });

    if (notify) widget.onExpansionChanged?.call(_isExpanded);
  }

  @override
  Widget build(BuildContext context) {
    final stateValue = _semanticStateValue(context);
    final Widget header = widget.headerBuilder != null
        ? Semantics(
            button: true,
            expanded: _isExpanded,
            value: stateValue,
            child: widget.headerBuilder!(context, _isExpanded, toggle),
          )
        : _buildDefaultHeader(context, stateValue);

    final effectiveSurfaceStyle = widget.surfaceStyle ??
        InheritedGlassSurfaceStyle.maybeOf(context) ??
        GlassSurfaceStyle.glass;

    // The rows of a closed group stay built (clipped to zero height), so
    // keep them out of keyboard focus and the semantics tree: Tab would
    // otherwise stop on rows that cannot be seen, Space or Enter would
    // activate them, and screen readers would still traverse hidden children.
    final childrenWidgets = ExcludeSemantics(
      excluding: !_isExpanded,
      child: ExcludeFocus(
        excluding: !_isExpanded,
        child: _buildChildren(context, effectiveSurfaceStyle),
      ),
    );

    final expandedContent = AnimatedBuilder(
      animation: _controller.view,
      builder: (context, child) {
        return ClipRect(
          child: Align(
            alignment: Alignment.topCenter,
            heightFactor: _heightFactor.value.clamp(0.0, 1.0),
            child: child,
          ),
        );
      },
      child: childrenWidgets,
    );

    Widget group = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        header,
        expandedContent,
      ],
    );

    if (widget._useOwnLayer) {
      group = GlassContainer.card(
        shape: widget.shape,
        settings: widget._settings,
        quality: widget._quality,
        useOwnLayer: widget._settings != null,
        surfaceStyle: effectiveSurfaceStyle,
        color: widget.color,
        clipBehavior: effectiveSurfaceStyle == GlassSurfaceStyle.solid
            ? Clip.antiAlias
            : Clip.none,
        padding: EdgeInsets.zero,
        child: group,
      );
    }

    return group;
  }

  /// The open or closed state as the header's semantics value, on iOS
  /// only: VoiceOver there reads no `expanded` flag (macOS and Android do).
  /// The words are Flutter's localized ones, which [CupertinoExpansionTile]
  /// puts in its hint. Here they are the value instead: VoiceOver reads a
  /// value right after the label, as the control's state, and still reads it
  /// when hints are turned off, while a hint comes last and can be off.
  String? _semanticStateValue(BuildContext context) {
    if (defaultTargetPlatform != TargetPlatform.iOS) return null;
    final localizations = Localizations.of<CupertinoLocalizations>(
        context, CupertinoLocalizations);
    if (localizations == null) return null;
    // CupertinoLocalizations names these after the change: collapsedHint is
    // "Expanded" and expandedHint is "Collapsed".
    return _isExpanded
        ? localizations.collapsedHint
        : localizations.expandedHint;
  }

  Widget _buildDefaultHeader(BuildContext context, String? stateValue) {
    final dynamicLabelColor =
        CupertinoTheme.of(context).textTheme.textStyle.color ??
            CupertinoColors.label;

    final effectiveTitleStyle = widget.titleStyle ??
        TextStyle(
          color: dynamicLabelColor,
          fontSize: 16,
          fontWeight: FontWeight.w500,
        );

    final effectiveSubtitleStyle = widget.subtitleStyle ??
        TextStyle(
          color: CupertinoColors.secondaryLabel.resolveFrom(context),
          fontSize: 13,
          fontWeight: FontWeight.w400,
        );

    Widget? leadingWidget = widget.leading;
    if (leadingWidget != null && widget.leadingIconColor != null) {
      leadingWidget = IconTheme(
        data: IconThemeData(color: widget.leadingIconColor),
        child: leadingWidget,
      );
    }

    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final chevronTurns = isRtl
        ? Tween<double>(begin: 0.0, end: -0.25).animate(_heightFactor)
        : _chevronTurns;

    Widget trailingWidget = widget.trailing ??
        RotationTransition(
          turns: chevronTurns,
          child: SizedBox(
            width: 14,
            height: 18,
            child: CustomPaint(
              painter: _DisclosureChevronPainter(
                color: CupertinoColors.label.resolveFrom(context),
                isRtl: isRtl,
              ),
            ),
          ),
        );

    // The title and subtitle wrap, as a SwiftUI DisclosureGroup label and a
    // GlassListTile do, so they stay whole at large text sizes.
    Widget titleColumn = widget.subtitle != null
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              DefaultTextStyle(
                style: effectiveTitleStyle,
                child: widget.title,
              ),
              // No gap: SwiftUI stacks title and subtitle with natural line
              // heights only.
              DefaultTextStyle(
                style: effectiveSubtitleStyle,
                child: widget.subtitle!,
              ),
            ],
          )
        : DefaultTextStyle(
            style: effectiveTitleStyle,
            child: widget.title,
          );

    final row = Row(
      children: [
        if (leadingWidget != null) ...[
          SizedBox(
            width: 24,
            height: 24,
            child: Center(child: leadingWidget),
          ),
          const SizedBox(width: 12),
        ],
        Expanded(child: titleColumn),
        const SizedBox(width: 8),
        trailingWidget,
      ],
    );

    // One node for the header: its title and subtitle, the button role, the
    // expanded state and the tap. It takes keyboard focus (highlighted like
    // a pressed row, as a focused GlassListTile is) and toggles with Space
    // or Enter.
    return GlassFocusRegion(
      enabled: true,
      isFocusedNotifier: _isFocused,
      isButton: true,
      semanticValue: stateValue,
      semanticOnTap: toggle,
      onKeyboardActivate: toggle,
      child: Semantics(
        expanded: _isExpanded,
        child: GestureDetector(
          // The tap lives on the focus region's node with the label.
          excludeFromSemantics: true,
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => setState(() => _isPressed = true),
          onTapUp: (_) => setState(() => _isPressed = false),
          onTapCancel: () => setState(() => _isPressed = false),
          onTap: toggle,
          child: ValueListenableBuilder<bool>(
            valueListenable: _isFocused,
            builder: (context, isFocused, child) => AnimatedContainer(
              duration: _reduceMotion
                  ? Duration.zero
                  : const Duration(milliseconds: 150),
              color: _isPressed || isFocused
                  ? CupertinoColors.systemGrey4
                      .resolveFrom(context)
                      .withValues(alpha: 0.18)
                  : CupertinoColors.transparent,
              padding: widget.contentPadding,
              child: child,
            ),
            child: row,
          ),
        ),
      ),
    );
  }

  Widget _buildChildren(
    BuildContext context,
    GlassSurfaceStyle effectiveSurfaceStyle,
  ) {
    if (widget.children.isEmpty) {
      return const SizedBox.shrink();
    }

    final double endIndent =
        effectiveSurfaceStyle == GlassSurfaceStyle.solid ? 16.0 : 0.0;
    final processedChildren = <Widget>[];

    for (var i = 0; i < widget.children.length; i++) {
      final currentChild = widget.children[i];
      processedChildren.add(currentChild);

      final isLastChild = i == widget.children.length - 1;
      if (!isLastChild && widget.showDividers) {
        final nextChild = widget.children[i + 1];
        if (currentChild is GlassDivider || nextChild is GlassDivider) continue;

        double indent = 16.0;
        if (currentChild is GlassListTile && currentChild.leading != null) {
          indent = 56.0;
        } else if (currentChild is GlassDisclosureGroup &&
            currentChild.leading != null) {
          indent = 52.0;
        }

        processedChildren.add(
          GlassDivider(indent: indent, endIndent: endIndent),
        );
      }
    }

    // Native SwiftUI indents disclosed content ~20pt from the row inset.
    Widget rows = Padding(
      padding:
          widget.childrenPadding ?? const EdgeInsetsDirectional.only(start: 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: processedChildren,
      ),
    );

    // Divider separating header from expanded children (aligned with the
    // header title, not indented with the children).
    if (widget.showDividers) {
      final double headerDividerIndent = widget.leading != null ? 52.0 : 16.0;
      rows = Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GlassDivider(indent: headerDividerIndent, endIndent: endIndent),
          rows,
        ],
      );
    }

    final Widget content = rows;

    return content;
  }
}

/// Bold, rounded chevron (pointing right in LTR, left in RTL) matching the
/// SF Symbols `chevron.right` weight SwiftUI uses for `DisclosureGroup`.
class _DisclosureChevronPainter extends CustomPainter {
  const _DisclosureChevronPainter({
    required this.color,
    this.isRtl = false,
  });

  final Color color;
  final bool isRtl;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final cx = size.width / 2;
    final cy = size.height / 2;
    final path = isRtl
        ? (Path()
          ..moveTo(cx + 2.6, cy - 5.2)
          ..lineTo(cx - 2.6, cy)
          ..lineTo(cx + 2.6, cy + 5.2))
        : (Path()
          ..moveTo(cx - 2.6, cy - 5.2)
          ..lineTo(cx + 2.6, cy)
          ..lineTo(cx - 2.6, cy + 5.2));
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_DisclosureChevronPainter old) =>
      old.color != color || old.isRtl != isRtl;
}
