import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import '../../theme/glass_theme.dart';
import '../../src/renderer/liquid_glass_renderer.dart';

import '../../types/glass_quality.dart';
import '../../types/glass_surface_style.dart';
import '../interactive/glass_button.dart';
import '../overlays/glass_edit_menu.dart';
import '../overlays/glass_text_magnifier.dart';
import '../shared/glass_solid_surface.dart';
import '../../src/utils/glass_localizations.dart';
import 'glass_text_field.dart';

/// A glass morphism search bar following Apple's iOS 26 design patterns.
///
/// [GlassSearchBar] provides a sophisticated search field with pill shape,
/// animated clear button, and optional cancel button that slides in from the
/// right. It matches iOS's UISearchBar appearance and behavior with glass
/// morphism effects.
///
/// ## Key Features
///
/// - **Pill-Shaped Glass**: Rounded search field with glass effect
/// - **Animated Clear Button**: Appears/fades when text is entered
/// - **Cancel Button**: Optional slide-in cancel button (iOS pattern)
/// - **Search Icon**: Leading search icon with customizable color
/// - **Auto-focus Support**: Can auto-focus on appearance
/// - **Dual Mode**: Grouped or standalone rendering
///
/// ## Usage
///
/// ### Basic Usage
/// ```dart
/// String query = '';
///
/// GlassSearchBar(
///   placeholder: 'Search',
///   onChanged: (value) {
///     setState(() => query = value);
///   },
/// )
/// ```
///
/// ### With Cancel Button
/// ```dart
/// GlassSearchBar(
///   placeholder: 'Search messages',
///   showsCancelButton: true,
///   onCancel: () {
///     // Clear search and dismiss keyboard
///   },
/// )
/// ```
///
/// ### Within LiquidGlassLayer (Grouped Mode)
/// ```dart
/// AdaptiveLiquidGlassLayer(
///   settings: LiquidGlassSettings(
///     thickness: 30,
///     blur: 8,
///     refractiveIndex: 1.59,
///   ),
///   child: Column(
///     children: [
///       GlassSearchBar(
///         placeholder: 'Search',
///         onChanged: (value) => _performSearch(value),
///       ),
///       // Search results...
///     ],
///   ),
/// )
/// ```
///
/// ### Standalone Mode
/// ```dart
/// GlassSearchBar(
///   placeholder: 'Search',
///   useOwnLayer: true,
///   settings: LiquidGlassSettings(
///     thickness: 30,
///     blur: 8,
///   ),
///   onChanged: (value) => _performSearch(value),
/// )
/// ```
///
/// ### Custom Styling
/// ```dart
/// GlassSearchBar(
///   placeholder: 'Search products...',
///   searchIconColor: Colors.blue,
///   clearIconColor: Colors.blue,
///   cancelButtonColor: Colors.blue,
///   textStyle: TextStyle(fontSize: 18, color: Colors.white),
///   height: 48,
/// )
/// ```
class GlassSearchBar extends StatefulWidget {
  /// Creates a glass search bar.
  const GlassSearchBar({
    super.key,
    this.groupId = EditableText,
    this.controller,
    this.focusNode,
    this.undoController,
    this.placeholder = 'Search',
    this.onChanged,
    this.onEditingComplete,
    this.onSubmitted,
    this.onTap,
    this.onTapOutside,
    this.onTapUpOutside,
    this.onCancel,
    this.showsCancelButton = false,
    this.cancelButtonAlwaysVisible = false,
    this.autofocus = false,
    this.enabled = true,
    this.readOnly = false,
    this.showCursor,
    this.keyboardType = TextInputType.text,
    this.textInputAction = TextInputAction.search,
    this.textCapitalization = TextCapitalization.none,
    this.inputFormatters,
    this.autofillHints = const <String>[],
    this.autocorrect = true,
    this.smartDashesType,
    this.smartQuotesType,
    this.enableSuggestions = true,
    this.strutStyle,
    this.textAlign = TextAlign.start,
    this.textAlignVertical,
    this.textDirection,
    this.cursorWidth = 2.0,
    this.cursorHeight,
    this.cursorRadius = const Radius.circular(2.0),
    this.cursorOpacityAnimates = true,
    this.cursorColor,
    this.selectionHeightStyle,
    this.selectionWidthStyle,
    this.keyboardAppearance,
    this.scrollPadding = const EdgeInsets.all(20.0),
    this.dragStartBehavior = DragStartBehavior.start,
    this.enableInteractiveSelection,
    this.selectAllOnFocus,
    this.selectionControls,
    this.scrollController,
    this.scrollPhysics,
    this.contentInsertionConfiguration,
    this.clipBehavior = Clip.hardEdge,
    this.restorationId,
    this.stylusHandwritingEnabled =
        EditableText.defaultStylusHandwritingEnabled,
    this.enableIMEPersonalizedLearning = true,
    this.contextMenuBuilder = GlassEditMenu.adaptiveBuilder,
    this.spellCheckConfiguration,
    this.magnifierConfiguration = GlassTextMagnifier.adaptiveConfiguration,
    this.searchIconColor,
    this.clearIconColor,
    this.cancelButtonColor,
    this.cancelIcon,
    this.cancelIconSize = 24,
    this.textStyle,
    this.placeholderStyle,
    this.height = 44.0,
    this.settings,
    this.useOwnLayer = false,
    this.quality,
    this.surfaceStyle,
    this.color,
    this.clearButtonSemanticLabel,
    this.cancelButtonSemanticLabel,
  });

  // ===========================================================================
  // Search Bar Properties
  // ===========================================================================

  /// Mirrors [GlassTextField.groupId].
  final Object groupId;

  /// Controls the text being edited.
  ///
  /// If null, a controller will be created internally.
  final TextEditingController? controller;

  /// Optional focus node for the search field.
  ///
  /// Providing a [FocusNode] gives you programmatic control over keyboard
  /// focus independently of [autofocus]:
  ///
  /// - `focusNode.requestFocus()` — open keyboard at any moment.
  /// - `focusNode.unfocus()` — dismiss keyboard without clearing text.
  /// - `focusNode.addListener(...)` — react to focus changes in your own code.
  ///
  /// **Lifecycle:** the caller is responsible for disposing the node.
  /// The widget will never dispose a caller-provided [FocusNode].
  ///
  /// If null, an internal node is created and disposed automatically.
  final FocusNode? focusNode;

  /// Mirrors [GlassTextField.undoController].
  final UndoHistoryController? undoController;

  /// Placeholder text shown when the field is empty.
  ///
  /// Defaults to 'Search'.
  final String placeholder;

  /// Called when the search text changes.
  final ValueChanged<String>? onChanged;

  /// Mirrors [GlassTextField.onEditingComplete].
  final VoidCallback? onEditingComplete;

  /// Called when the user submits the search.
  final ValueChanged<String>? onSubmitted;

  /// Mirrors [GlassTextField.onTap].
  final GestureTapCallback? onTap;

  /// Called when the user taps outside the search bar row.
  ///
  /// Taps on the search bar's own cancel button are ignored. When null (the
  /// default), tapping outside unfocuses the search field.
  final TapRegionCallback? onTapOutside;

  /// Mirrors [GlassTextField.onTapUpOutside].
  final TapRegionCallback? onTapUpOutside;

  /// Called when the cancel button is tapped.
  ///
  /// If [showsCancelButton] is true and this callback is provided,
  /// the cancel button will be shown.
  final VoidCallback? onCancel;

  /// Whether to show the cancel button.
  ///
  /// When true, the cancel button slides in from the right when the search
  /// bar is focused, matching iOS behavior. Set [cancelButtonAlwaysVisible]
  /// to keep it visible even without focus.
  ///
  /// Defaults to false.
  final bool showsCancelButton;

  /// With [showsCancelButton] set to `true`, keeps the cancel button in place
  /// whether or not the field has focus — for a search bar that is a mode (the
  /// field appears when search is switched on and [onCancel] is the way out),
  /// so the way out never disappears with the keyboard.
  ///
  /// Has no effect unless [showsCancelButton] is also `true`.
  ///
  /// Defaults to false: the iOS behaviour, cancel with focus only.
  final bool cancelButtonAlwaysVisible;

  /// Whether the search field should auto-focus.
  ///
  /// Defaults to false.
  final bool autofocus;

  /// Whether the search field is enabled.
  ///
  /// Defaults to true.
  final bool enabled;

  /// Mirrors [GlassTextField.readOnly]. Defaults to `false`.
  final bool readOnly;

  /// Mirrors [GlassTextField.showCursor].
  final bool? showCursor;

  /// Mirrors [GlassTextField.keyboardType]. Defaults to [TextInputType.text].
  final TextInputType? keyboardType;

  /// Mirrors [GlassTextField.textInputAction]. Defaults to
  /// [TextInputAction.search].
  final TextInputAction? textInputAction;

  /// Mirrors [GlassTextField.textCapitalization]. Defaults to
  /// [TextCapitalization.none].
  final TextCapitalization textCapitalization;

  /// Mirrors [GlassTextField.inputFormatters].
  final List<TextInputFormatter>? inputFormatters;

  /// Mirrors [GlassTextField.autofillHints].
  final Iterable<String>? autofillHints;

  /// Whether to enable automatic text correction. Defaults to `true`.
  final bool autocorrect;

  /// Mirrors [GlassTextField.smartDashesType].
  final SmartDashesType? smartDashesType;

  /// Mirrors [GlassTextField.smartQuotesType].
  final SmartQuotesType? smartQuotesType;

  /// Whether to show input suggestions. Defaults to `true`.
  final bool enableSuggestions;

  /// Mirrors [GlassTextField.strutStyle].
  final StrutStyle? strutStyle;

  /// Mirrors [GlassTextField.textAlign].
  final TextAlign textAlign;

  /// Mirrors [GlassTextField.textAlignVertical].
  final TextAlignVertical? textAlignVertical;

  /// Mirrors [GlassTextField.textDirection].
  final TextDirection? textDirection;

  /// Mirrors [GlassTextField.cursorWidth].
  final double cursorWidth;

  /// Mirrors [GlassTextField.cursorHeight].
  final double? cursorHeight;

  /// Mirrors [GlassTextField.cursorRadius].
  final Radius cursorRadius;

  /// Mirrors [GlassTextField.cursorOpacityAnimates].
  final bool cursorOpacityAnimates;

  /// Mirrors [GlassTextField.cursorColor].
  final Color? cursorColor;

  /// Mirrors [GlassTextField.selectionHeightStyle].
  final ui.BoxHeightStyle? selectionHeightStyle;

  /// Mirrors [GlassTextField.selectionWidthStyle].
  final ui.BoxWidthStyle? selectionWidthStyle;

  /// Mirrors [GlassTextField.keyboardAppearance].
  final Brightness? keyboardAppearance;

  /// Mirrors [GlassTextField.scrollPadding].
  final EdgeInsets scrollPadding;

  /// Mirrors [GlassTextField.dragStartBehavior].
  final DragStartBehavior dragStartBehavior;

  /// Mirrors [GlassTextField.enableInteractiveSelection].
  final bool? enableInteractiveSelection;

  /// Mirrors [GlassTextField.selectAllOnFocus].
  final bool? selectAllOnFocus;

  /// Optional custom text selection handle and toolbar controls.
  /// Mirrors [GlassTextField.selectionControls].
  final TextSelectionControls? selectionControls;

  /// Mirrors [GlassTextField.scrollController].
  final ScrollController? scrollController;

  /// Mirrors [GlassTextField.scrollPhysics].
  final ScrollPhysics? scrollPhysics;

  /// Mirrors [GlassTextField.contentInsertionConfiguration].
  final ContentInsertionConfiguration? contentInsertionConfiguration;

  /// Mirrors [GlassTextField.clipBehavior].
  final Clip clipBehavior;

  /// Mirrors [GlassTextField.restorationId].
  final String? restorationId;

  /// Mirrors [GlassTextField.stylusHandwritingEnabled].
  final bool stylusHandwritingEnabled;

  /// Mirrors [GlassTextField.enableIMEPersonalizedLearning].
  final bool enableIMEPersonalizedLearning;

  /// Optional custom text selection / edit menu builder.
  /// Mirrors [GlassTextField.contextMenuBuilder].
  final EditableTextContextMenuBuilder? contextMenuBuilder;

  /// Mirrors [GlassTextField.spellCheckConfiguration].
  final SpellCheckConfiguration? spellCheckConfiguration;

  /// Optional custom text selection magnifier configuration.
  /// Mirrors [GlassTextField.magnifierConfiguration].
  final TextMagnifierConfiguration? magnifierConfiguration;

  // ===========================================================================
  // Style Properties
  // ===========================================================================

  /// Color of the search icon.
  ///
  /// Defaults to white with 60% opacity.
  final Color? searchIconColor;

  /// Color of the clear button icon.
  ///
  /// Defaults to white with 60% opacity.
  final Color? clearIconColor;

  /// Color of the cancel (×) icon.
  ///
  /// Defaults to white with 90% opacity.
  final Color? cancelButtonColor;

  /// Custom icon widget for the cancel button.
  ///
  /// When non-null, replaces the default [CupertinoIcons.xmark] glyph inside
  /// the glass dismiss pill. The widget is rendered as-is, so it should carry
  /// its own color and size. When null, [cancelButtonColor] and
  /// [cancelIconSize] apply to the default × icon.
  final Widget? cancelIcon;

  /// Size of the cancel (×) icon in logical pixels.
  ///
  /// Defaults to `24`, matching the visual weight of the search and clear icons.
  final double cancelIconSize;

  /// Screen reader label of the clear (×) button inside the field.
  ///
  /// Defaults to the app's [CupertinoLocalizations.clearButtonLabel].
  final String? clearButtonSemanticLabel;

  /// Screen reader label of the cancel button beside the field.
  ///
  /// Defaults to the app's [CupertinoLocalizations.cancelButtonLabel].
  final String? cancelButtonSemanticLabel;

  /// The style of the search text.
  final TextStyle? textStyle;

  /// The style of the placeholder text.
  final TextStyle? placeholderStyle;

  /// Height of the search bar.
  ///
  /// Defaults to 44 (iOS standard).
  final double height;

  // ===========================================================================
  // Glass Effect Properties
  // ===========================================================================

  /// Glass effect settings (only used when [useOwnLayer] is true).
  final LiquidGlassSettings? settings;

  /// Whether to create its own layer or use grouped glass.
  ///
  /// Defaults to false (grouped mode).
  final bool useOwnLayer;

  /// Rendering quality for the glass effect.
  ///
  /// Defaults to [GlassQuality.standard], which uses the lightweight fragment
  /// shader. This works reliably in all contexts, including scrollable lists.
  ///
  /// Use [GlassQuality.premium] for full-pipeline shader with texture capture
  /// and chromatic aberration (Impeller only) in static layouts.
  final GlassQuality? quality;

  /// How the search field's surface is painted.
  ///
  /// If null (the default), inherits from the nearest ancestor
  /// [InheritedGlassSurfaceStyle] (such as a `solid` `GlassContainer.card` or
  /// `GlassGroupedSection`), falling back to [GlassSurfaceStyle.glass].
  final GlassSurfaceStyle? surfaceStyle;

  /// Explicit fill color override for a [GlassSurfaceStyle.solid] search field.
  ///
  /// If null, uses [resolveGlassSolidWellColor] (`#1E767680` in light mode,
  /// `#3D767680` in dark mode — matching iOS `tertiarySystemFill`).
  final Color? color;

  @override
  State<GlassSearchBar> createState() => _GlassSearchBarState();
}

class _GlassSearchBarState extends State<GlassSearchBar> {
  late TextEditingController _controller;
  late FocusNode _focusNode;
  bool _ownsController = false;
  bool _ownsFocusNode = false;
  final List<TextEditingController> _pendingDisposeControllers = [];
  final List<FocusNode> _pendingDisposeFocusNodes = [];
  bool _hasText = false;
  bool _lastHasFocus = false;

  /// Derived from the flags and the focus, so a change of
  /// [GlassSearchBar.showsCancelButton] or
  /// [GlassSearchBar.cancelButtonAlwaysVisible] after mount applies too.
  bool get _showCancelButton =>
      widget.showsCancelButton &&
      (widget.cancelButtonAlwaysVisible || _focusNode.hasFocus);

  @override
  void initState() {
    super.initState();
    if (widget.controller != null) {
      _controller = widget.controller!;
    } else {
      _controller = TextEditingController();
      _ownsController = true;
    }
    if (widget.focusNode != null) {
      _focusNode = widget.focusNode!;
    } else {
      _focusNode = FocusNode();
      _ownsFocusNode = true;
    }

    _hasText = _controller.text.isNotEmpty;
    _lastHasFocus = _focusNode.hasFocus;
    _controller.addListener(_onTextChanged);
    _focusNode.addListener(_onFocusChanged);
  }

  @override
  void didUpdateWidget(covariant GlassSearchBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.controller, widget.controller)) {
      _controller.removeListener(_onTextChanged);
      if (_ownsController) {
        final retired = _controller;
        // Defer disposal until after child GlassTextField / CupertinoTextField
        // detach during this frame; dispose() drains if unmounted immediately.
        _pendingDisposeControllers.add(retired);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (_pendingDisposeControllers.remove(retired)) {
            retired.dispose();
          }
        });
      }
      if (widget.controller != null) {
        _controller = widget.controller!;
        _ownsController = false;
      } else {
        _controller = TextEditingController();
        _ownsController = true;
      }
      _hasText = _controller.text.isNotEmpty;
      _controller.addListener(_onTextChanged);
    }

    if (!identical(oldWidget.focusNode, widget.focusNode)) {
      _focusNode.removeListener(_onFocusChanged);
      if (_ownsFocusNode) {
        final retired = _focusNode;
        _pendingDisposeFocusNodes.add(retired);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (_pendingDisposeFocusNodes.remove(retired)) {
            retired.dispose();
          }
        });
      }
      if (widget.focusNode != null) {
        _focusNode = widget.focusNode!;
        _ownsFocusNode = false;
      } else {
        _focusNode = FocusNode();
        _ownsFocusNode = true;
      }
      _lastHasFocus = _focusNode.hasFocus;
      _focusNode.addListener(_onFocusChanged);
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_onTextChanged);
    _focusNode.removeListener(_onFocusChanged);
    if (_ownsFocusNode) _focusNode.dispose();
    if (_ownsController) _controller.dispose();
    for (final node in _pendingDisposeFocusNodes) {
      node.dispose();
    }
    _pendingDisposeFocusNodes.clear();
    for (final controller in _pendingDisposeControllers) {
      controller.dispose();
    }
    _pendingDisposeControllers.clear();
    super.dispose();
  }

  void _onTextChanged() {
    final hasText = _controller.text.isNotEmpty;
    if (hasText != _hasText) setState(() => _hasText = hasText);
  }

  void _onFocusChanged() {
    final hasFocus = _focusNode.hasFocus;
    if (hasFocus != _lastHasFocus) {
      _lastHasFocus = hasFocus;
      if (widget.showsCancelButton && !widget.cancelButtonAlwaysVisible) {
        setState(() {});
      }
    }
  }

  void _handleTapOutside(PointerDownEvent event) {
    final RenderBox? renderBox = context.findRenderObject() as RenderBox?;
    if (renderBox != null) {
      final Offset localPosition = renderBox.globalToLocal(event.position);
      if (renderBox.paintBounds.contains(localPosition)) {
        // Tap was inside the search bar row (e.g., on the cancel button), do nothing.
        return;
      }
    }
    if (widget.onTapOutside != null) {
      widget.onTapOutside!(event);
    } else {
      _focusNode.unfocus();
    }
  }

  void _handleClear() {
    if (!widget.enabled || widget.readOnly) return;
    _controller.clear();
    widget.onChanged?.call('');
  }

  void _handleCancel() {
    if (!widget.readOnly) {
      _controller.clear();
    }
    _focusNode.unfocus();
    widget.onCancel?.call();
    if (!widget.readOnly) {
      widget.onChanged?.call('');
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = GlassTheme.brightnessOf(context) == Brightness.dark;
    final effectiveSurfaceStyle = widget.surfaceStyle ??
        InheritedGlassSurfaceStyle.maybeOf(context) ??
        GlassSurfaceStyle.glass;
    final isSolid = effectiveSurfaceStyle == GlassSurfaceStyle.solid;

    final solidIconColor = isDark
        ? CupertinoColors.secondaryLabel.darkColor
        : CupertinoColors.secondaryLabel.color;
    final searchIconColor = widget.searchIconColor ??
        (isSolid
            ? solidIconColor
            : (isDark ? const Color(0x99FFFFFF) : const Color(0x99000000)));
    final clearIconColor = widget.clearIconColor ??
        (isSolid
            ? solidIconColor
            : (isDark ? const Color(0x99FFFFFF) : const Color(0x99000000)));
    final cancelButtonColor = widget.cancelButtonColor ??
        (isSolid
            ? (isDark
                ? CupertinoColors.label.darkColor
                : CupertinoColors.label.color)
            : (isDark ? const Color(0xE6FFFFFF) : const Color(0xE6000000)));

    final bool canClear = _hasText && widget.enabled && !widget.readOnly;

    return Row(
      children: [
        // Search field
        Expanded(
          child: GlassTextField.search(
            groupId: widget.groupId,
            controller: _controller,
            focusNode: _focusNode,
            undoController: widget.undoController,
            placeholder: widget.placeholder,
            prefixIcon: Icon(
              CupertinoIcons.search,
              size: 20,
              color: searchIconColor,
            ),
            // AnimatedSwitcher cross-fades and scales the × in/out as the
            // user types — identical mechanism to _SearchPill for consistency.
            // No AnimationController needed; the bool setState drives it.
            suffixIcon: RepaintBoundary(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 180),
                transitionBuilder: (child, animation) => FadeTransition(
                  opacity: animation,
                  child: ScaleTransition(scale: animation, child: child),
                ),
                child: canClear
                    ? Icon(
                        CupertinoIcons.clear_circled_solid,
                        key: const ValueKey('clear'),
                        size: 18,
                        color: clearIconColor,
                      )
                    : const SizedBox.shrink(key: ValueKey('empty')),
              ),
            ),
            onSuffixTap: canClear ? _handleClear : null,
            suffixSemanticLabel: widget.clearButtonSemanticLabel ??
                glassCupertinoLocalizationsOf(context).clearButtonLabel,
            keyboardType: widget.keyboardType,
            textInputAction: widget.textInputAction,
            textCapitalization: widget.textCapitalization,
            inputFormatters: widget.inputFormatters,
            autofillHints: widget.autofillHints,
            onChanged: widget.onChanged,
            onEditingComplete: widget.onEditingComplete,
            onSubmitted: widget.onSubmitted,
            onTap: widget.onTap,
            autofocus: widget.autofocus,
            enabled: widget.enabled,
            readOnly: widget.readOnly,
            showCursor: widget.showCursor,
            autocorrect: widget.autocorrect,
            smartDashesType: widget.smartDashesType,
            smartQuotesType: widget.smartQuotesType,
            enableSuggestions: widget.enableSuggestions,
            strutStyle: widget.strutStyle,
            textAlign: widget.textAlign,
            textAlignVertical: widget.textAlignVertical,
            textDirection: widget.textDirection,
            cursorWidth: widget.cursorWidth,
            cursorHeight: widget.cursorHeight,
            cursorRadius: widget.cursorRadius,
            cursorOpacityAnimates: widget.cursorOpacityAnimates,
            cursorColor: widget.cursorColor,
            selectionHeightStyle: widget.selectionHeightStyle,
            selectionWidthStyle: widget.selectionWidthStyle,
            keyboardAppearance: widget.keyboardAppearance,
            scrollPadding: widget.scrollPadding,
            dragStartBehavior: widget.dragStartBehavior,
            enableInteractiveSelection: widget.enableInteractiveSelection,
            selectAllOnFocus: widget.selectAllOnFocus,
            selectionControls: widget.selectionControls,
            scrollController: widget.scrollController,
            scrollPhysics: widget.scrollPhysics,
            contentInsertionConfiguration: widget.contentInsertionConfiguration,
            clipBehavior: widget.clipBehavior,
            restorationId: widget.restorationId,
            stylusHandwritingEnabled: widget.stylusHandwritingEnabled,
            enableIMEPersonalizedLearning: widget.enableIMEPersonalizedLearning,
            contextMenuBuilder: widget.contextMenuBuilder,
            spellCheckConfiguration: widget.spellCheckConfiguration,
            magnifierConfiguration: widget.magnifierConfiguration,
            onTapOutside: _handleTapOutside,
            onTapUpOutside: widget.onTapUpOutside,
            textStyle: widget.textStyle,
            placeholderStyle: widget.placeholderStyle,
            height: widget.height,
            shape: LiquidRoundedRectangle(
              borderRadius: widget.height / 2,
            ),
            settings: widget.settings,
            useOwnLayer: widget.useOwnLayer,
            quality: widget.quality,
            surfaceStyle: widget.surfaceStyle,
            color: widget.color,
          ),
        ),

        // Cancel button — text style (iOS Spotlight / Messages pattern).
        // Note: GlassTabBar.searchable uses a glass ×‑icon button instead;
        // the two patterns are intentionally different — each matches the iOS
        // convention for its context (standalone screen vs. bottom bar).
        AnimatedSize(
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeInOutCubic,
          child: AnimatedOpacity(
            opacity: _showCancelButton ? 1.0 : 0.0,
            duration: const Duration(milliseconds: 180),
            child: _showCancelButton
                ? Padding(
                    padding: const EdgeInsetsDirectional.only(start: 10),
                    child: GlassButton(
                      onTap: _handleCancel,
                      enabled: widget.enabled,
                      label: widget.cancelButtonSemanticLabel ??
                          glassCupertinoLocalizationsOf(context)
                              .cancelButtonLabel,
                      width: widget.height,
                      height: widget.height,
                      shape: const LiquidOval(),
                      settings: widget.settings,
                      useOwnLayer: widget.useOwnLayer,
                      quality: widget.quality,
                      icon: widget.cancelIcon ??
                          Icon(
                            CupertinoIcons.xmark,
                            color: cancelButtonColor,
                            size: widget.cancelIconSize,
                          ),
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ),
      ],
    );
  }
}
