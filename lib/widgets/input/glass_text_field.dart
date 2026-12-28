import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import '../../src/renderer/liquid_glass_renderer.dart';
import '../../src/types/glass_interaction_behavior.dart';
import '../../types/glass_quality.dart';
import '../../types/glass_surface_style.dart';
import '../overlays/glass_edit_menu.dart';
import '../overlays/glass_text_magnifier.dart';
import '../shared/adaptive_glass.dart';
import '../shared/glass_focus_region.dart';
import '../shared/glass_solid_surface.dart';
import '../../theme/glass_theme_helpers.dart';
import '../../theme/glass_theme.dart';

/// A glass text field widget following Apple's input field design.
///
/// [GlassTextField] provides a text input field with glass morphism effect,
/// matching iOS design patterns with customizable styling.
///
/// ## Usage Modes
///
/// ### Grouped Mode (default)
/// ```dart
/// AdaptiveLiquidGlassLayer(
///   settings: LiquidGlassSettings(...),
///   child: Column(
///     children: [
///       GlassTextField(
///         placeholder: 'Email',
///         keyboardType: TextInputType.emailAddress,
///       ),
///       GlassTextField(
///         placeholder: 'Password',
///         obscureText: true,
///       ),
///     ],
///   ),
/// )
/// ```
///
/// ### Standalone Mode
/// ```dart
/// GlassTextField(
///   useOwnLayer: true,
///   settings: LiquidGlassSettings(...),
///   placeholder: 'Search...',
///   prefixIcon: Icon(Icons.search, size: 20, color: Colors.white70),
/// )
/// ```
///
/// ## Customization Examples
///
/// ### With prefix and suffix icons:
/// ```dart
/// GlassTextField(
///   placeholder: 'Search',
///   prefixIcon: Icon(Icons.search, size: 20, color: Colors.white70),
///   suffixIcon: Icon(Icons.clear, size: 20, color: Colors.white70),
///   onSuffixTap: () => controller.clear(),
/// )
/// ```
///
/// ### Multiline text area:
/// ```dart
/// GlassTextField(
///   placeholder: 'Enter your message...',
///   maxLines: 5,
///   minLines: 3,
/// )
/// ```
class GlassTextField extends StatefulWidget {
  /// Creates a glass text field.
  const GlassTextField({
    super.key,
    this.groupId = EditableText,
    this.controller,
    this.focusNode,
    this.undoController,
    this.placeholder,
    this.prefixIcon,
    this.suffixIcon,
    this.onSuffixTap,
    this.suffixSemanticLabel,
    this.obscureText = false,
    this.obscuringCharacter = '•',
    this.keyboardType,
    this.textInputAction,
    this.maxLines = 1,
    this.minLines,
    this.expands = false,
    this.maxLength,
    this.maxLengthEnforcement,
    this.enabled = true,
    this.readOnly = false,
    this.showCursor,
    this.autofocus = false,
    this.onChanged,
    this.onEditingComplete,
    this.onSubmitted,
    this.onTap,
    this.onTapOutside,
    this.onTapUpOutside,
    this.onLineCountChanged,
    this.inputFormatters,
    this.textCapitalization = TextCapitalization.none,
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
    this.textStyle,
    this.placeholderStyle,
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    this.iconSpacing = 12.0,
    this.iconAlignment = CrossAxisAlignment.center,
    this.height,
    this.minHeight,
    this.maxHeight,
    this.bottom,
    this.shape = const LiquidRoundedRectangle(borderRadius: 10),
    this.settings,
    this.useOwnLayer = false,
    this.quality,
    this.surfaceStyle,
    this.color,
    // ── iOS 26 interaction ────────────────────────────────────────────────────────────
    this.interactionBehavior = GlassInteractionBehavior.full,
    this.pressScale = 1.03,
    this.glowColor,
    this.glowRadius = 1.5,
  })  : assert(
          height == null || (minHeight == null && maxHeight == null),
          'height is mutually exclusive with minHeight / maxHeight. '
          'Use either height for a fixed size, or minHeight/maxHeight for '
          'a constrained range.',
        ),
        assert(obscuringCharacter.length == 1),
        assert(maxLines == null || maxLines > 0),
        assert(minLines == null || minLines > 0),
        assert(
          maxLines == null || minLines == null || maxLines >= minLines,
          "minLines can't be greater than maxLines",
        ),
        assert(
          !expands || (maxLines == null && minLines == null),
          'minLines and maxLines must be null when expands is true.',
        ),
        assert(
          !obscureText || maxLines == 1,
          'Obscured fields cannot be multiline.',
        ),
        assert(maxLength == null || maxLength > 0);

  /// Creates a glass text field styled specifically for search, matching
  /// the compact layout and visuals of [GlassSearchBar].
  const GlassTextField.search({
    super.key,
    this.groupId = EditableText,
    this.controller,
    this.focusNode,
    this.undoController,
    this.placeholder,
    this.prefixIcon,
    this.suffixIcon,
    this.onSuffixTap,
    this.suffixSemanticLabel,
    this.keyboardType = TextInputType.text,
    this.textInputAction = TextInputAction.search,
    this.enabled = true,
    this.readOnly = false,
    this.showCursor,
    this.autofocus = false,
    this.onChanged,
    this.onEditingComplete,
    this.onSubmitted,
    this.onTap,
    this.onTapOutside,
    this.onTapUpOutside,
    this.inputFormatters,
    this.textCapitalization = TextCapitalization.none,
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
    this.textStyle,
    this.placeholderStyle,
    this.padding = const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    this.iconSpacing = 8.0,
    this.height = 44.0,
    this.shape = const LiquidRoundedRectangle(borderRadius: 22),
    this.settings,
    this.useOwnLayer = false,
    this.quality,
    this.surfaceStyle,
    this.color,
    this.interactionBehavior = GlassInteractionBehavior.full,
    this.pressScale = 1.03,
    this.glowColor,
    this.glowRadius = 1.5,
  })  : obscureText = false,
        obscuringCharacter = '•',
        maxLines = 1,
        minLines = 1,
        expands = false,
        maxLength = null,
        maxLengthEnforcement = null,
        onLineCountChanged = null,
        iconAlignment = CrossAxisAlignment.center,
        minHeight = null,
        maxHeight = null,
        bottom = null;

  // ===========================================================================
  // Text Field Properties
  // ===========================================================================

  /// The group identifier for the [TapRegion] wrapping the text field.
  ///
  /// Forwarded to [CupertinoTextField.groupId]. Defaults to [EditableText].
  final Object groupId;

  /// Controls the text being edited.
  ///
  /// If null, a controller will be created internally.
  final TextEditingController? controller;

  /// Controls the focus state of the text field.
  ///
  /// If null, a focus node will be created internally.
  final FocusNode? focusNode;

  /// Controls the undo/redo history of the text field.
  ///
  /// Forwarded to [CupertinoTextField.undoController].
  final UndoHistoryController? undoController;

  /// Placeholder text shown when the field is empty.
  final String? placeholder;

  /// Widget displayed at the start of the field.
  final Widget? prefixIcon;

  /// Widget displayed at the end of the field.
  final Widget? suffixIcon;

  /// Callback when suffix icon is tapped.
  final VoidCallback? onSuffixTap;

  /// What tapping the suffix icon does, announced by screen readers (for
  /// example "Clear text").
  ///
  /// Used only when [onSuffixTap] is set: the suffix is then exposed as a
  /// button of its own. An icon has no text, so without a label the button is
  /// announced by its role alone.
  final String? suffixSemanticLabel;

  /// Whether to obscure the text (for passwords).
  final bool obscureText;

  /// Character used for obscuring text if [obscureText] is `true`.
  ///
  /// Forwarded to [CupertinoTextField.obscuringCharacter]. Must be a single
  /// character; defaults to `'•'`.
  final String obscuringCharacter;

  /// The type of keyboard to display.
  final TextInputType? keyboardType;

  /// The action button on the keyboard.
  final TextInputAction? textInputAction;

  /// Maximum number of lines for the text field.
  ///
  /// Defaults to `1` for single-line input. Pass `null` to allow the field to
  /// grow without an upper line limit (required when [expands] is `true`).
  final int? maxLines;

  /// Minimum number of lines for the text field.
  final int? minLines;

  /// Whether this field expands to fill its parent's height.
  ///
  /// Forwarded to [CupertinoTextField.expands]. When `true`, [minLines] and
  /// [maxLines] must both be `null`. Defaults to `false`.
  final bool expands;

  /// Maximum number of characters allowed.
  final int? maxLength;

  /// Determines how the [maxLength] limit should be enforced.
  ///
  /// Forwarded to [CupertinoTextField.maxLengthEnforcement].
  final MaxLengthEnforcement? maxLengthEnforcement;

  /// Whether the text field is enabled.
  final bool enabled;

  /// Whether the text field is read-only.
  final bool readOnly;

  /// Whether to show the cursor.
  ///
  /// Forwarded to [CupertinoTextField.showCursor]. Defaults to `!readOnly`.
  final bool? showCursor;

  /// Whether the text field should auto-focus.
  final bool autofocus;

  /// Called when the text changes.
  final ValueChanged<String>? onChanged;

  /// Called when the user submits editable content (e.g. pressing the keyboard
  /// "done" action).
  ///
  /// Forwarded to [CupertinoTextField.onEditingComplete].
  final VoidCallback? onEditingComplete;

  /// Called when the user submits the text.
  final ValueChanged<String>? onSubmitted;

  /// Called for the first tap in a series of taps on the text field.
  ///
  /// Forwarded to [CupertinoTextField.onTap].
  final GestureTapCallback? onTap;

  /// Input formatters for the text field.
  final List<TextInputFormatter>? inputFormatters;

  /// Configures how the platform keyboard capitalizes text.
  ///
  /// Forwarded to [CupertinoTextField.textCapitalization]. Defaults to
  /// [TextCapitalization.none] to preserve existing behavior.
  final TextCapitalization textCapitalization;

  /// Autofill hints forwarded to [CupertinoTextField.autofillHints] (for example
  /// `[AutofillHints.username]`, `[AutofillHints.email]`, or
  /// `[AutofillHints.password]`).
  ///
  /// Defaults to an empty list (`const <String>[]`), matching
  /// [CupertinoTextField]. Pass `null` to explicitly disable autofill.
  final Iterable<String>? autofillHints;

  /// Whether to enable automatic text correction.
  ///
  /// Forwarded to [CupertinoTextField.autocorrect]. Defaults to `true`.
  final bool autocorrect;

  /// Whether to allow the platform to automatically format dashes.
  ///
  /// Forwarded to [CupertinoTextField.smartDashesType]. Defaults to
  /// [SmartDashesType.disabled] when [obscureText] is `true`, and
  /// [SmartDashesType.enabled] otherwise.
  final SmartDashesType? smartDashesType;

  /// Whether to allow the platform to automatically format quotes.
  ///
  /// Forwarded to [CupertinoTextField.smartQuotesType]. Defaults to
  /// [SmartQuotesType.disabled] when [obscureText] is `true`, and
  /// [SmartQuotesType.enabled] otherwise.
  final SmartQuotesType? smartQuotesType;

  /// Whether to show input suggestions as the user types.
  ///
  /// Forwarded to [CupertinoTextField.enableSuggestions]. Defaults to `true`.
  final bool enableSuggestions;

  /// Strut style used for the vertical layout of the text.
  ///
  /// Forwarded to [CupertinoTextField.strutStyle].
  final StrutStyle? strutStyle;

  /// How the text should be aligned horizontally.
  ///
  /// Forwarded to [CupertinoTextField.textAlign]. Defaults to [TextAlign.start].
  final TextAlign textAlign;

  /// How the text should be aligned vertically.
  ///
  /// Forwarded to [CupertinoTextField.textAlignVertical].
  final TextAlignVertical? textAlignVertical;

  /// The directionality of the text.
  ///
  /// Forwarded to [CupertinoTextField.textDirection].
  final TextDirection? textDirection;

  /// How thick the cursor will be.
  ///
  /// Forwarded to [CupertinoTextField.cursorWidth]. Defaults to `2.0`.
  final double cursorWidth;

  /// How tall the cursor will be.
  ///
  /// Forwarded to [CupertinoTextField.cursorHeight].
  final double? cursorHeight;

  /// How rounded the corners of the cursor should be.
  ///
  /// Forwarded to [CupertinoTextField.cursorRadius]. Defaults to
  /// `Radius.circular(2.0)`.
  final Radius cursorRadius;

  /// Whether the cursor will animate from fully transparent to fully opaque
  /// during each cursor blink.
  ///
  /// Forwarded to [CupertinoTextField.cursorOpacityAnimates]. Defaults to `true`.
  final bool cursorOpacityAnimates;

  /// The color of the cursor.
  ///
  /// Forwarded to [CupertinoTextField.cursorColor].
  final Color? cursorColor;

  /// Controls how tall the selection highlight boxes are computed to be.
  ///
  /// Forwarded to [CupertinoTextField.selectionHeightStyle].
  final ui.BoxHeightStyle? selectionHeightStyle;

  /// Controls how wide the selection highlight boxes are computed to be.
  ///
  /// Forwarded to [CupertinoTextField.selectionWidthStyle].
  final ui.BoxWidthStyle? selectionWidthStyle;

  /// The appearance of the keyboard (iOS only).
  ///
  /// Forwarded to [CupertinoTextField.keyboardAppearance].
  final Brightness? keyboardAppearance;

  /// Configures padding to edges surrounding a [Scrollable] when the field
  /// scrolls into view.
  ///
  /// Forwarded to [CupertinoTextField.scrollPadding]. Defaults to
  /// `EdgeInsets.all(20.0)`.
  final EdgeInsets scrollPadding;

  /// Determines the way that drag start behavior is handled.
  ///
  /// Forwarded to [CupertinoTextField.dragStartBehavior]. Defaults to
  /// [DragStartBehavior.start].
  final DragStartBehavior dragStartBehavior;

  /// Whether to enable user interface affordances for changing the text
  /// selection.
  ///
  /// Forwarded to [CupertinoTextField.enableInteractiveSelection]. Defaults to
  /// `!readOnly || !obscureText`.
  final bool? enableInteractiveSelection;

  /// Whether this field selects all text when it receives focus.
  ///
  /// Forwarded to [CupertinoTextField.selectAllOnFocus].
  final bool? selectAllOnFocus;

  /// Optional custom text selection handle and toolbar controls.
  ///
  /// Forwarded to [CupertinoTextField.selectionControls]. When `null` (the
  /// default), [CupertinoTextField] uses Cupertino selection handles. On
  /// Android inside a Material app, pass `materialTextSelectionHandleControls`
  /// (from `package:flutter/material.dart`) for native Material handles.
  final TextSelectionControls? selectionControls;

  /// The [ScrollController] used when vertically scrolling the input.
  ///
  /// Forwarded to [CupertinoTextField.scrollController].
  final ScrollController? scrollController;

  /// The [ScrollPhysics] used when vertically scrolling the input.
  ///
  /// Forwarded to [CupertinoTextField.scrollPhysics].
  final ScrollPhysics? scrollPhysics;

  /// Configuration of handler for media content inserted via the system input
  /// method.
  ///
  /// Forwarded to [CupertinoTextField.contentInsertionConfiguration].
  final ContentInsertionConfiguration? contentInsertionConfiguration;

  /// The content will be clipped (or not) according to this option.
  ///
  /// Forwarded to [CupertinoTextField.clipBehavior]. Defaults to
  /// [Clip.hardEdge].
  final Clip clipBehavior;

  /// Restoration ID to save and restore the state of the text field.
  ///
  /// Forwarded to [CupertinoTextField.restorationId].
  final String? restorationId;

  /// Whether this field supports stylus handwriting input (Apple Pencil
  /// Scribble on iPadOS / Android stylus handwriting).
  ///
  /// Forwarded to [CupertinoTextField.stylusHandwritingEnabled]. Defaults to
  /// [EditableText.defaultStylusHandwritingEnabled].
  final bool stylusHandwritingEnabled;

  /// Whether to enable the IME to update personalized data such as typing
  /// history and user dictionary data.
  ///
  /// Forwarded to [CupertinoTextField.enableIMEPersonalizedLearning]. Defaults
  /// to `true`.
  final bool enableIMEPersonalizedLearning;

  /// Builds the text selection / edit context menu for this field.
  ///
  /// Defaults to [GlassEditMenu.adaptiveBuilder], which preserves Apple's
  /// native [SystemContextMenu] on iOS 16+ (avoiding the paste permission
  /// prompt and keeping Writing Tools / AutoFill) and renders [GlassEditMenu]
  /// on Android, Desktop, Web, and older iOS.
  ///
  /// Pass [GlassEditMenu.builder] to force the Flutter Liquid Glass edit menu
  /// on every platform, or `null` to disable the context menu entirely.
  final EditableTextContextMenuBuilder? contextMenuBuilder;

  /// Configuration that details how spell check should be performed.
  ///
  /// Forwarded to [CupertinoTextField.spellCheckConfiguration].
  final SpellCheckConfiguration? spellCheckConfiguration;

  /// Configuration for the text selection magnifier loupe shown while dragging
  /// the caret or selection handles on mobile touch platforms.
  ///
  /// Defaults to [GlassTextMagnifier.adaptiveConfiguration], rendering an
  /// iOS 27 Liquid Glass refraction loupe (`115 × 85 pt`, `1.25×` magnification,
  /// zero flat blue border) instead of Flutter's legacy iOS 18
  /// [CupertinoTextMagnifier]. Pass [TextMagnifierConfiguration.disabled] to
  /// disable magnification.
  final TextMagnifierConfiguration? magnifierConfiguration;

  /// Called when the user taps outside the text field.
  ///
  /// Defaults to unfocusing the field, which dismisses the keyboard.
  final TapRegionCallback? onTapOutside;

  /// Called when a tap up is detected outside the text field's [TapRegion].
  ///
  /// Forwarded to [CupertinoTextField.onTapUpOutside].
  final TapRegionCallback? onTapUpOutside;

  /// Called when the number of rendered text lines changes.
  ///
  /// The callback receives the current line count after layout. This is
  /// the **rendered** line count (accounting for text wrapping), not the
  /// number of `\n` characters in the text.
  ///
  /// Fires on initial build and on every subsequent change. Does NOT fire
  /// when the line count stays the same.
  ///
  /// Useful for animating the surrounding container’s height or shape
  /// (e.g. reducing `borderRadius` as lines increase):
  ///
  /// ```dart
  /// GlassTextField(
  ///   maxLines: 6,
  ///   onLineCountChanged: (lines) {
  ///     setState(() => _lines = lines);
  ///   },
  /// )
  /// ```
  final ValueChanged<int>? onLineCountChanged;

  // ===========================================================================
  // Style Properties
  // ===========================================================================

  /// The style of the text being edited.
  final TextStyle? textStyle;

  /// The style of the placeholder text.
  final TextStyle? placeholderStyle;

  /// Padding inside the text field.
  ///
  /// Defaults to 16px horizontal, 12px vertical.
  final EdgeInsetsGeometry padding;

  /// Spacing between the icons and the text field.
  ///
  /// Defaults to 12.
  final double iconSpacing;

  /// Shape of the text field.
  ///
  /// Defaults to [LiquidRoundedRectangle] with 10px border radius.
  final LiquidShape shape;

  /// Vertical alignment of prefix and suffix icons.
  ///
  /// Controls where icons are positioned when the field spans multiple lines:
  ///
  /// - [CrossAxisAlignment.center] — icons centered vertically (default)
  /// - [CrossAxisAlignment.start] — icons pinned to top
  /// - [CrossAxisAlignment.end] — icons pinned to bottom
  ///
  /// For single-line fields this has no visible effect.
  /// Defaults to [CrossAxisAlignment.center] (preserves existing behaviour).
  ///
  /// ```dart
  /// // Pin icons to bottom — common in chat message composers:
  /// GlassTextField(
  ///   maxLines: 6,
  ///   iconAlignment: CrossAxisAlignment.end,
  ///   suffixIcon: Icon(Icons.send),
  /// )
  /// ```
  final CrossAxisAlignment iconAlignment;

  // ===========================================================================
  // Size Properties
  // ===========================================================================

  /// Fixed height of the text field.
  ///
  /// If non-null, the field is wrapped in a `SizedBox` with this height.
  /// Mutually exclusive with [minHeight] / [maxHeight].
  ///
  /// Set to `44` to match [GlassSearchBar.height] for visual parity in
  /// single-line mode.
  final double? height;

  /// Minimum height constraint.
  ///
  /// When set alongside [maxHeight], wraps the field in a `ConstrainedBox`.
  /// The field grows from [minHeight] up to [maxHeight] as lines are added.
  final double? minHeight;

  /// Maximum height constraint.
  ///
  /// When set, the field will not grow beyond this height and will scroll
  /// internally once the content exceeds the available space.
  final double? maxHeight;

  /// Optional widget displayed below the text area, inside the same glass card.
  ///
  /// Use this to build a "rich composer" layout — a text input on top with an
  /// action bar, attachment strip, or formatting toolbar below, all sharing one
  /// glass surface.
  ///
  /// The panel inherits the frosted-well darkening of the surrounding glass
  /// card. Callers can add a [Divider] between the text area and the panel if
  /// a visual separator is desired.
  ///
  /// ```dart
  /// GlassTextField(
  ///   maxLines: 5,
  ///   bottom: Padding(
  ///     padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
  ///     child: Row(
  ///       children: [
  ///         IconButton(icon: Icon(Icons.attach_file), onPressed: _attach),
  ///         const Spacer(),
  ///         IconButton(icon: Icon(Icons.send), onPressed: _send),
  ///       ],
  ///     ),
  ///   ),
  /// )
  /// ```
  ///
  /// Not available on [GlassTextField.search] (single-line; `bottom` is
  /// always `null` there).
  final Widget? bottom;

  // ===========================================================================
  // Glass Effect Properties
  // ===========================================================================

  /// Glass effect settings (only used when [useOwnLayer] is true).
  final LiquidGlassSettings? settings;

  /// Whether to create its own layer or use grouped glass.
  final bool useOwnLayer;

  /// Rendering quality for the glass effect.
  ///
  /// Defaults to [GlassQuality.standard], which uses backdrop filter rendering.
  /// This works reliably in all contexts, including scrollable lists.
  ///
  /// Use [GlassQuality.premium] for shader-based glass in static layouts only.
  final GlassQuality? quality;

  /// How the field's surface is painted.
  ///
  /// If null (the default), inherits from the nearest ancestor
  /// [InheritedGlassSurfaceStyle] (such as a `solid` `GlassContainer.card` or
  /// `GlassGroupedSection`), falling back to [GlassSurfaceStyle.glass].
  ///
  /// - [GlassSurfaceStyle.glass]: Renders the field with [AdaptiveGlass],
  ///   directional [GlassGlow], and press-scale feedback.
  /// - [GlassSurfaceStyle.solid]: Renders a flat recessed well
  ///   ([resolveGlassSolidWellColor] by default, or [color] when provided)
  ///   with zero shader or backdrop-filter overhead. [settings],
  ///   [useOwnLayer], [quality], [interactionBehavior], [pressScale],
  ///   [glowColor], and [glowRadius] are ignored.
  final GlassSurfaceStyle? surfaceStyle;

  /// Explicit fill color override for [GlassSurfaceStyle.solid] fields.
  ///
  /// If null, a solid field uses [resolveGlassSolidWellColor] (`#1E767680` in
  /// light mode, `#3D767680` in dark mode — matching iOS `tertiarySystemFill`).
  /// Ignored when the resolved surface style is [GlassSurfaceStyle.glass]
  /// (use [LiquidGlassSettings.glassColor] in [settings] to tint glass).
  final Color? color;

  // ── iOS 26 interaction ────────────────────────────────────────────────────

  /// Controls which press-interaction effects are active on this field.
  ///
  /// Mirrors the API on [GlassTabBar] for
  /// a consistent developer experience across all glass surfaces:
  ///
  /// | Value | Glow | Scale-on-focus |
  /// |---|---|---|
  /// | `none` | ✗ | ✗ |
  /// | `glowOnly` | ✓ | ✗ |
  /// | `scaleOnly` | ✗ | ✓ |
  /// | `full` *(default)* | ✓ | ✓ |
  ///
  /// **Glow** — the iOS 26-style directional spotlight that tracks the touch
  /// position across the glass surface.
  ///
  /// **Scale** — the subtle press-bounce animation (`pressScale`) that fires
  /// when the user presses down on the field, then springs back on release,
  /// matching iOS 26 touch feedback.
  ///
  /// Defaults to [GlassInteractionBehavior.full], preserving the existing
  /// visual behaviour.
  final GlassInteractionBehavior interactionBehavior;

  /// Scale factor applied when the field is pressed.
  ///
  /// Only active when [interactionBehavior] includes scale
  /// ([GlassInteractionBehavior.scaleOnly] or [GlassInteractionBehavior.full]).
  ///
  /// A value of `1.03` means the field grows 3% when pressed.
  /// Defaults to `1.03`.
  final double pressScale;

  /// Colour of the directional glow.
  ///
  /// Only active when [interactionBehavior] includes glow. If null, falls back
  /// to a soft `Colors.white` at ~12% opacity — visibly lighter than
  /// [GlassButton]'s `white24` to match the iOS 26 input look.
  final Color? glowColor;

  /// Spread radius of the directional glow relative to the field's dimensions.
  ///
  /// A value of `1.5` means the glow spreads 150% of the field's shorter
  /// dimension, creating a wide, diffuse ambient highlight across the surface.
  ///
  /// Defaults to `1.5`.
  final double glowRadius;

  @override
  State<GlassTextField> createState() => _GlassTextFieldState();
}

class _GlassTextFieldState extends State<GlassTextField> {
  late FocusNode _focusNode;
  // Tracks whether _focusNode was created by us (true) or provided externally.
  bool _ownsNode = false;
  final List<FocusNode> _pendingDisposeFocusNodes = [];
  bool _isPressed = false;
  int _currentLineCount = 0;
  TextEditingController? _effectiveController;

  /// Current rendered line count.
  ///
  /// Access via a `GlobalKey<_GlassTextFieldState>`.
  int get lineCount => _currentLineCount;

  final GlobalKey _textFieldKey = GlobalKey();

  /// Updates the press state that drives the scale animation.
  ///
  /// Pointer up / cancel are delivered to every target of the pointer-down hit
  /// test, including one that was disposed in between, so this is a no-op once
  /// the state is unmounted.
  void _setPressed(bool pressed) {
    if (!mounted) return;
    final effectivePressed = widget.enabled ? pressed : false;
    if (_isPressed == effectivePressed) return;
    setState(() => _isPressed = effectivePressed);
  }

  /// Wraps [child] in a [GlassGlow] sensor only when [interactionBehavior]
  /// includes glow. Skips the widget entirely otherwise — zero allocation cost.
  Widget _wrapWithGlow(Widget child, bool isDark) {
    if (!widget.interactionBehavior.hasGlow) return child;
    return GlassGlow(
      enabled: widget.enabled,
      clipper: ShapeBorderClipper(shape: widget.shape),
      glowColor: widget.glowColor ??
          (isDark ? const Color(0x1FFFFFFF) : const Color(0x1F000000)),
      glowRadius: widget.glowRadius,
      child: child,
    );
  }

  @override
  void initState() {
    super.initState();
    if (widget.focusNode != null) {
      _focusNode = widget.focusNode!;
      _ownsNode = false;
    } else {
      _focusNode = FocusNode();
      _ownsNode = true;
    }

    _initController();

    // Schedule initial line count measurement after first layout.
    if (widget.onLineCountChanged != null) {
      _scheduleLineCountCheck();
    }
  }

  void _initController() {
    _effectiveController = widget.controller;
    _effectiveController?.addListener(_onControllerChange);
  }

  void _onControllerChange() {
    if (widget.onLineCountChanged != null) {
      _scheduleLineCountCheck();
    }
  }

  @override
  void didUpdateWidget(GlassTextField oldWidget) {
    super.didUpdateWidget(oldWidget);
    // If the external focusNode reference changed, rewire ownership.
    // GlassFocusRegion.observe handles its own listener — we only manage
    // node creation/disposal here.
    if (!identical(oldWidget.focusNode, widget.focusNode)) {
      // Defer disposal until after child GlassFocusRegion.observe and
      // CupertinoTextField / EditableText detach during this frame;
      // dispose() drains immediately if unmounted before post-frame.
      if (_ownsNode) {
        final retired = _focusNode;
        _pendingDisposeFocusNodes.add(retired);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (_pendingDisposeFocusNodes.remove(retired)) {
            retired.dispose();
          }
        });
      }

      if (widget.focusNode != null) {
        // Caller is providing an external node — adopt it.
        _focusNode = widget.focusNode!;
        _ownsNode = false;
      } else {
        // Caller removed the external node — create a fresh internal one.
        _focusNode = FocusNode();
        _ownsNode = true;
      }
    }
    // If the external controller reference changed, rewire the listener.
    if (!identical(oldWidget.controller, widget.controller)) {
      _effectiveController?.removeListener(_onControllerChange);
      _initController();
      if (widget.controller == null) {
        _latestText = '';
      }
      if (widget.onLineCountChanged != null) {
        _scheduleLineCountCheck();
      }
    } else if (oldWidget.onLineCountChanged == null &&
        widget.onLineCountChanged != null) {
      _scheduleLineCountCheck();
    }
    // If disabled, cancel any in-flight press so the spring always returns.
    if (!widget.enabled && _isPressed) {
      _isPressed = false;
    }
  }

  @override
  void dispose() {
    if (_ownsNode) _focusNode.dispose();
    for (final node in _pendingDisposeFocusNodes) {
      node.dispose();
    }
    _pendingDisposeFocusNodes.clear();
    _effectiveController?.removeListener(_onControllerChange);
    super.dispose();
  }

  // ── Line count tracking ──────────────────────────────────────────────────

  // Guard state: track (text, width) rather than size.
  // Tracking only `size` was the bug: when the outer container has a fixed
  // `height` (e.g. `SizedBox(height: 46)`), the inner TextField RenderBox
  // size stays constant even as lines change — the size guard exited early
  // and `onLineCountChanged` silently stopped firing after the first call.
  // Tracking text + width is the minimal correct guard: size.width changing
  // means available wrapping space changed; text changing means content
  // changed. Either is enough to warrant a re-measurement.
  String _latestText = '';
  String _lastMeasuredText = '';
  double _lastMeasuredWidth = 0.0;
  bool _lineCheckScheduled = false;

  /// Schedules a line count measurement for the next frame.
  ///
  /// Debounced: both `onChanged` and the controller listener call this on
  /// every keystroke — the flag ensures only one callback is queued per frame.
  void _scheduleLineCountCheck() {
    if (_lineCheckScheduled) return;
    _lineCheckScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _lineCheckScheduled = false;
      if (!mounted) return;
      _measureLineCount();
    });
  }

  /// Measures the TextField's rendered height and infers line count.
  /// Fires [onLineCountChanged] only when the count actually changes.
  void _measureLineCount() {
    final renderBox =
        _textFieldKey.currentContext?.findRenderObject() as RenderBox?;
    if (renderBox == null || !renderBox.hasSize) return;

    final size = renderBox.size;
    if (size.width <= 0) return;

    final currentText = _effectiveController?.text ?? _latestText;

    // Guard: skip only when both text AND available width are unchanged.
    // We intentionally do NOT guard on size.height — a fixed outer height
    // (e.g. height: 46) keeps the RenderBox height constant while the number
    // of rendered lines may still change as the user types.
    if (currentText == _lastMeasuredText && size.width == _lastMeasuredWidth) {
      return;
    }
    _lastMeasuredText = currentText;
    _lastMeasuredWidth = size.width;

    // Use MediaQuery textScaler for accurate line height calculation.
    final textScaler = MediaQuery.textScalerOf(context);
    final isDark = GlassTheme.brightnessOf(context) == Brightness.dark;

    final defaultTextStyle = TextStyle(
      color: isDark
          ? const Color.fromRGBO(255, 255, 255, 0.9)
          : const Color.fromRGBO(0, 0, 0, 0.9),
      fontSize: 16,
      height: 1.2,
    );
    final effectiveStyle = defaultTextStyle.merge(widget.textStyle);
    final fontSize = effectiveStyle.fontSize ?? 16.0;
    final effectiveLineHeight =
        textScaler.scale(fontSize) * (effectiveStyle.height ?? 1.2);

    final lineCount =
        (size.height / effectiveLineHeight).round().clamp(1, 9999);

    if (lineCount != _currentLineCount) {
      _currentLineCount = lineCount;
      widget.onLineCountChanged?.call(lineCount);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = GlassTheme.brightnessOf(context) == Brightness.dark;
    final effectiveSurfaceStyle = widget.surfaceStyle ??
        InheritedGlassSurfaceStyle.maybeOf(context) ??
        GlassSurfaceStyle.glass;
    final isSolid = effectiveSurfaceStyle == GlassSurfaceStyle.solid;

    final defaultTextStyle = TextStyle(
      color: isSolid
          ? (isDark
              ? CupertinoColors.label.darkColor
              : CupertinoColors.label.color)
          : (isDark
              ? const Color.fromRGBO(255, 255, 255, 0.9)
              : const Color.fromRGBO(0, 0, 0, 0.9)),
      fontSize: 16,
      height: 1.2,
    );

    final defaultPlaceholderStyle = TextStyle(
      color: isSolid
          ? (isDark
              ? CupertinoColors.placeholderText.darkColor
              : CupertinoColors.placeholderText.color)
          : (isDark
              ? const Color.fromRGBO(255, 255, 255, 0.5)
              : const Color.fromRGBO(0, 0, 0, 0.5)),
      fontSize: 16,
    );

    // In expanding mode, stretch the Row so CupertinoTextField(expands: true)
    // receives tight height constraints while prefix/suffix icons stay aligned
    // at their intrinsic size. In fixed-height mode (non-expanding), force
    // CrossAxisAlignment.center so icon position is immune to text scaling.
    // In dynamic-height mode, respect the caller's iconAlignment as-is.
    final effectiveIconAlignment = widget.expands
        ? CrossAxisAlignment.stretch
        : (widget.height != null
            ? CrossAxisAlignment.center
            : widget.iconAlignment);

    Widget alignAccessory(Widget child) {
      if (!widget.expands) return child;
      final alignment = switch (widget.iconAlignment) {
        CrossAxisAlignment.start => Alignment.topCenter,
        CrossAxisAlignment.end => Alignment.bottomCenter,
        _ => Alignment.center,
      };
      return Align(alignment: alignment, child: child);
    }

    // Build the icon + text row.
    final rowContent = Row(
      crossAxisAlignment: effectiveIconAlignment,
      children: [
        // Prefix icon
        if (widget.prefixIcon != null) ...[
          alignAccessory(widget.prefixIcon!),
          SizedBox(width: widget.iconSpacing),
        ],

        // Text field
        Expanded(
          child: CupertinoTextField(
            key: _textFieldKey,
            groupId: widget.groupId,
            controller: widget.controller,
            focusNode: _focusNode,
            undoController: widget.undoController,
            obscureText: widget.obscureText,
            obscuringCharacter: widget.obscuringCharacter,
            keyboardType: widget.keyboardType,
            textInputAction: widget.textInputAction,
            maxLines: widget.maxLines,
            minLines: widget.minLines,
            expands: widget.expands,
            maxLength: widget.maxLength,
            maxLengthEnforcement: widget.maxLengthEnforcement,
            enabled: widget.enabled,
            readOnly: widget.readOnly,
            showCursor: widget.showCursor,
            autofocus: widget.autofocus,
            onChanged: (value) {
              _latestText = value;
              widget.onChanged?.call(value);
              if (widget.onLineCountChanged != null) {
                _scheduleLineCountCheck();
              }
            },
            onEditingComplete: widget.onEditingComplete,
            onSubmitted: widget.onSubmitted,
            onTap: widget.onTap,
            onTapOutside: widget.onTapOutside ??
                (event) => FocusManager.instance.primaryFocus?.unfocus(),
            onTapUpOutside: widget.onTapUpOutside,
            inputFormatters: widget.inputFormatters,
            textCapitalization: widget.textCapitalization,
            autofillHints: widget.autofillHints,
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
            style: defaultTextStyle.merge(widget.textStyle),
            placeholder: widget.placeholder,
            placeholderStyle:
                defaultPlaceholderStyle.merge(widget.placeholderStyle),
            padding: EdgeInsets.zero,
            decoration: null,
          ),
        ),

        // Suffix icon
        if (widget.suffixIcon != null) ...[
          SizedBox(width: widget.iconSpacing),
          // Its own button node while tappable, so the tap is not merged
          // into the field and a screen reader can reach it. A Semantics
          // inside the icon (as GlassPasswordField sets) merges into it. The
          // wrapper stays in the tree when the tap goes away so a suffix that
          // animates (GlassSearchBar's clear button) is not remounted.
          alignAccessory(
            Semantics(
              container: widget.onSuffixTap != null,
              button: widget.onSuffixTap != null ? true : null,
              enabled: widget.onSuffixTap != null ? widget.enabled : null,
              label: widget.onSuffixTap != null
                  ? widget.suffixSemanticLabel
                  : null,
              child: GestureDetector(
                onTap: widget.enabled ? widget.onSuffixTap : null,
                child: widget.suffixIcon,
              ),
            ),
          ),
        ],
      ],
    );

    // Fixed-height mode (non-expanding): strip vertical padding and center the
    // row so that placeholder text stays vertically centred regardless of
    // system font scale. Expanding and dynamic/constrained-height modes use
    // full padding without Align so tight height constraints propagate to
    // CupertinoTextField(expands: true).
    final resolvedPadding = widget.padding.resolve(Directionality.of(context));
    Widget textFieldContent = widget.height != null && !widget.expands
        ? Padding(
            padding: EdgeInsets.only(
              left: resolvedPadding.left,
              right: resolvedPadding.right,
            ),
            child: Align(alignment: Alignment.center, child: rowContent),
          )
        : Padding(padding: widget.padding, child: rowContent);

    // Bottom panel: wrap in a Column when caller provides an action bar,
    // attachment strip, etc. — all sharing the same glass surface.
    //
    // The text area is Flexible (Expanded when expands: true) so the bottom
    // panel always gets its natural height first and the text area takes
    // whatever space remains within the height / maxHeight constraint.
    if (widget.bottom != null) {
      textFieldContent = Column(
        mainAxisSize: widget.expands ? MainAxisSize.max : MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          widget.expands
              ? Expanded(child: textFieldContent)
              : Flexible(child: textFieldContent),
          widget.bottom!,
        ],
      );
    }

    Widget surfaceWidget;
    if (isSolid) {
      assert(() {
        if (widget.settings != null || widget.quality != null) {
          debugPrint(
            'GlassTextField: `settings` / `quality` have no effect when '
            '`surfaceStyle` is GlassSurfaceStyle.solid (a solid field is a '
            'flat recessed well and does not use the glass shader).',
          );
        }
        return true;
      }());

      surfaceWidget = DecoratedBox(
        decoration: ShapeDecoration(
          color: widget.color ?? resolveGlassSolidWellColor(context),
          shape: widget.shape,
        ),
        child: textFieldContent,
      );
    } else {
      // Inherit quality from parent layer if not explicitly set
      final effectiveQuality = GlassThemeHelpers.resolveQuality(
        context,
        widgetQuality: widget.quality,
      );

      // Apply glass effect
      // iOS 26: wrap in GlassGlow only when interactionBehavior includes glow.
      // _wrapWithGlow skips the widget entirely when glow is suppressed,
      // saving 3 widget/render-object allocations — same pattern as GlassTabBar.bottom.
      surfaceWidget = AdaptiveGlass(
        shape: widget.shape,
        settings: GlassThemeHelpers.resolveSettings(
          context,
          explicit: widget.settings,
        ),
        quality: effectiveQuality,
        useOwnLayer: widget.useOwnLayer,
        child: _wrapWithGlow(textFieldContent, isDark),
      );

      // GlassGlowLayer is now automatically provided by GlassGlow internally.

      // iOS 26: animate scale on press — field squishes/inflates on tap, springs back on release.
      // Only active when interactionBehavior includes scale.
      if (widget.interactionBehavior.hasScale) {
        surfaceWidget = AnimatedScale(
          scale: _isPressed ? widget.pressScale : 1.0,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          child: surfaceWidget,
        );

        // Wrap with Listener to capture pointer down/up state for the bounce animation.
        // The Listener stays in the pointer-down hit test path, so the matching
        // up / cancel can arrive after the field has been disposed (e.g. the
        // press popped the route) — guard every callback with `mounted`.
        surfaceWidget = Listener(
          onPointerDown: (_) => _setPressed(true),
          onPointerUp: (_) => _setPressed(false),
          onPointerCancel: (_) => _setPressed(false),
          child: surfaceWidget,
        );
      }
    }

    // ── Focus ring (keyboard navigation) ─────────────────────────────────────
    // GlassFocusRegion.observe() listens to _focusNode internally and paints
    // the ring without creating a FocusableActionDetector — preserving
    // CupertinoTextField's full ownership of the focus lifecycle.
    //
    final shapeRadius = widget.shape.toBorderRadius();
    final ShapeBorder ringShape = shapeRadius != null
        ? RoundedRectangleBorder(borderRadius: shapeRadius)
        : RoundedRectangleBorder(borderRadius: BorderRadius.circular(22));

    // Semantics: declare as a text field so screen readers announce correctly.
    // CupertinoTextField's own semantics handle editing actions/value/cursor.
    return Semantics(
      textField: true,
      enabled: widget.enabled,
      readOnly: widget.readOnly,
      child: Opacity(
        opacity: widget.enabled ? 1.0 : 0.5,
        child: GlassFocusRegion.observe(
          focusNode: _focusNode,
          shape: ringShape,
          child: _wrapWithConstraints(surfaceWidget),
        ),
      ),
    );
  }

  /// Wraps [child] in height constraints when [height], [minHeight], or
  /// [maxHeight] is specified. Returns [child] unchanged otherwise.
  Widget _wrapWithConstraints(Widget child) {
    if (widget.height != null) {
      return SizedBox(height: widget.height, child: child);
    }
    if (widget.minHeight != null || widget.maxHeight != null) {
      return ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: widget.minHeight ?? 0,
          maxHeight: widget.maxHeight ?? double.infinity,
        ),
        child: child,
      );
    }
    return child;
  }
}
