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
import 'glass_text_field.dart';

/// A multi-line glass text area.
///
/// [GlassTextArea] optimizes [GlassTextField] for multi-line input.
/// It exposes all standard text field and glass configuration options.
class GlassTextArea extends StatelessWidget {
  /// Creates a glass text area.
  const GlassTextArea({
    super.key,
    this.groupId = EditableText,
    this.controller,
    this.focusNode,
    this.undoController,
    this.placeholder,
    this.minLines = 3,
    this.maxLines = 5,
    this.expands = false,
    this.maxLength,
    this.maxLengthEnforcement,
    this.keyboardType = TextInputType.multiline,
    this.onChanged,
    this.onEditingComplete,
    this.onSubmitted,
    this.onTap,
    this.onLineCountChanged,
    this.enabled = true,
    this.readOnly = false,
    this.showCursor,
    this.autofocus = false,
    this.textInputAction = TextInputAction.newline,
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
    this.padding = const EdgeInsets.all(16),
    this.iconAlignment = CrossAxisAlignment.center,
    this.height,
    this.minHeight,
    this.maxHeight,
    this.bottom,
    // Glass properties
    this.settings,
    this.useOwnLayer = false,
    this.quality,
    this.surfaceStyle,
    this.color,
    this.shape = const LiquidRoundedRectangle(borderRadius: 10),
    // ── iOS 26 interaction ────────────────────────────────────────────────────────────
    this.interactionBehavior = GlassInteractionBehavior.full,
    this.pressScale = 1.03,
    this.glowColor,
    this.glowRadius = 1.5,
    this.onTapOutside,
    this.onTapUpOutside,
  });

  /// Mirrors [GlassTextField.groupId].
  final Object groupId;

  /// Controls the text.
  final TextEditingController? controller;

  /// Controls focus.
  final FocusNode? focusNode;

  /// Mirrors [GlassTextField.undoController].
  final UndoHistoryController? undoController;

  /// Placeholder text.
  final String? placeholder;

  /// Minimum lines. Pass `null` alongside [maxLines] when [expands] is `true`.
  final int? minLines;

  /// Maximum lines. Pass `null` for unbounded growth or when [expands] is `true`.
  final int? maxLines;

  /// Mirrors [GlassTextField.expands].
  final bool expands;

  /// Mirrors [GlassTextField.maxLength].
  final int? maxLength;

  /// Mirrors [GlassTextField.maxLengthEnforcement].
  final MaxLengthEnforcement? maxLengthEnforcement;

  /// Mirrors [GlassTextField.keyboardType]. Defaults to [TextInputType.multiline].
  final TextInputType? keyboardType;

  /// Text change callback.
  final ValueChanged<String>? onChanged;

  /// Mirrors [GlassTextField.onEditingComplete].
  final VoidCallback? onEditingComplete;

  /// Submit callback.
  final ValueChanged<String>? onSubmitted;

  /// Mirrors [GlassTextField.onTap].
  final GestureTapCallback? onTap;

  /// Enabled state.
  final bool enabled;

  /// Read-only state.
  final bool readOnly;

  /// Mirrors [GlassTextField.showCursor].
  final bool? showCursor;

  /// Autofocus state.
  final bool autofocus;

  /// Action button.
  final TextInputAction? textInputAction;

  /// Input formatters.
  final List<TextInputFormatter>? inputFormatters;

  /// Configures how the platform keyboard capitalizes text.
  ///
  /// Mirrors [GlassTextField.textCapitalization]. Defaults to
  /// [TextCapitalization.none].
  final TextCapitalization textCapitalization;

  /// Autofill hints forwarded to [GlassTextField.autofillHints].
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

  /// Text style.
  final TextStyle? textStyle;

  /// Placeholder style.
  final TextStyle? placeholderStyle;

  /// Padding. Defaults to EdgeInsets.all(16).
  final EdgeInsetsGeometry padding;

  /// Glass settings.
  final LiquidGlassSettings? settings;

  /// Own layer toggle.
  final bool useOwnLayer;

  /// Quality setting.
  final GlassQuality? quality;

  /// How the area's surface is painted. Mirrors [GlassTextField.surfaceStyle].
  final GlassSurfaceStyle? surfaceStyle;

  /// Explicit fill color override for [GlassSurfaceStyle.solid] fields.
  /// Mirrors [GlassTextField.color].
  final Color? color;

  /// Shape setting.
  final LiquidShape shape;

  /// Controls which press-interaction effects are active.
  ///
  /// Mirrors [GlassTextField.interactionBehavior] — see that field for details.
  /// Defaults to [GlassInteractionBehavior.full].
  final GlassInteractionBehavior interactionBehavior;

  /// Scale factor applied when the field is pressed.
  ///
  /// Mirrors [GlassTextField.pressScale]. Defaults to `1.03`.
  final double pressScale;

  /// Colour of the directional glow. Mirrors [GlassTextField.glowColor].
  final Color? glowColor;

  /// Spread radius of the glow. Mirrors [GlassTextField.glowRadius].
  final double glowRadius;

  /// Called when user taps outside. Mirrors [GlassTextField.onTapOutside].
  final TapRegionCallback? onTapOutside;

  /// Called when a tap up is detected outside. Mirrors
  /// [GlassTextField.onTapUpOutside].
  final TapRegionCallback? onTapUpOutside;

  /// Called when rendered line count changes. Mirrors [GlassTextField.onLineCountChanged].
  final ValueChanged<int>? onLineCountChanged;

  /// Vertical alignment of prefix/suffix icons. Mirrors [GlassTextField.iconAlignment].
  final CrossAxisAlignment iconAlignment;

  /// Fixed height. Mirrors [GlassTextField.height].
  final double? height;

  /// Minimum height constraint. Mirrors [GlassTextField.minHeight].
  final double? minHeight;

  /// Maximum height constraint. Mirrors [GlassTextField.maxHeight].
  final double? maxHeight;

  /// Optional bottom panel. Mirrors [GlassTextField.bottom].
  final Widget? bottom;

  @override
  Widget build(BuildContext context) {
    return GlassTextField(
      groupId: groupId,
      controller: controller,
      focusNode: focusNode,
      undoController: undoController,
      placeholder: placeholder,
      minLines: minLines,
      maxLines: maxLines,
      expands: expands,
      maxLength: maxLength,
      maxLengthEnforcement: maxLengthEnforcement,
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      onChanged: onChanged,
      onEditingComplete: onEditingComplete,
      onSubmitted: onSubmitted,
      onTap: onTap,
      enabled: enabled,
      readOnly: readOnly,
      showCursor: showCursor,
      autofocus: autofocus,
      inputFormatters: inputFormatters,
      textCapitalization: textCapitalization,
      autofillHints: autofillHints,
      autocorrect: autocorrect,
      smartDashesType: smartDashesType,
      smartQuotesType: smartQuotesType,
      enableSuggestions: enableSuggestions,
      strutStyle: strutStyle,
      textAlign: textAlign,
      textAlignVertical: textAlignVertical,
      textDirection: textDirection,
      cursorWidth: cursorWidth,
      cursorHeight: cursorHeight,
      cursorRadius: cursorRadius,
      cursorOpacityAnimates: cursorOpacityAnimates,
      cursorColor: cursorColor,
      selectionHeightStyle: selectionHeightStyle,
      selectionWidthStyle: selectionWidthStyle,
      keyboardAppearance: keyboardAppearance,
      scrollPadding: scrollPadding,
      dragStartBehavior: dragStartBehavior,
      enableInteractiveSelection: enableInteractiveSelection,
      selectAllOnFocus: selectAllOnFocus,
      selectionControls: selectionControls,
      scrollController: scrollController,
      scrollPhysics: scrollPhysics,
      contentInsertionConfiguration: contentInsertionConfiguration,
      clipBehavior: clipBehavior,
      restorationId: restorationId,
      stylusHandwritingEnabled: stylusHandwritingEnabled,
      enableIMEPersonalizedLearning: enableIMEPersonalizedLearning,
      contextMenuBuilder: contextMenuBuilder,
      spellCheckConfiguration: spellCheckConfiguration,
      magnifierConfiguration: magnifierConfiguration,
      textStyle: textStyle,
      placeholderStyle: placeholderStyle,
      padding: padding,
      settings: settings,
      useOwnLayer: useOwnLayer,
      quality: quality,
      surfaceStyle: surfaceStyle,
      color: color,
      shape: shape,
      iconAlignment: iconAlignment,
      height: height,
      minHeight: minHeight,
      maxHeight: maxHeight,
      onLineCountChanged: onLineCountChanged,
      bottom: bottom,
      interactionBehavior: interactionBehavior,
      pressScale: pressScale,
      glowColor: glowColor,
      glowRadius: glowRadius,
      onTapOutside: onTapOutside,
      onTapUpOutside: onTapUpOutside,
    );
  }
}
