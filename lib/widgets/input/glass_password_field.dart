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
import '../shared/glass_solid_surface.dart';
import 'glass_text_field.dart';

/// A secure glass text field for password entry.
///
/// [GlassPasswordField] wraps [GlassTextField] with a built-in visibility toggle.
/// It exposes all standard text field and glass configuration options.
class GlassPasswordField extends StatefulWidget {
  /// Creates a glass password field.
  const GlassPasswordField({
    super.key,
    this.groupId = EditableText,
    this.controller,
    this.focusNode,
    this.undoController,
    this.placeholder = 'Password',
    this.obscuringCharacter = '•',
    this.maxLength,
    this.maxLengthEnforcement,
    this.onChanged,
    this.onEditingComplete,
    this.onSubmitted,
    this.onTap,
    this.enabled = true,
    this.readOnly = false,
    this.showCursor,
    this.autofocus = false,
    this.textInputAction,
    this.inputFormatters,
    this.autofillHints = const <String>[],
    this.autocorrect = false,
    this.smartDashesType,
    this.smartQuotesType,
    this.enableSuggestions = false,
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
    this.width,
    // Glass properties
    this.settings,
    this.useOwnLayer = false,
    this.quality,
    this.surfaceStyle,
    this.color,
    this.shape = const LiquidRoundedRectangle(borderRadius: 10),
    // ── iOS 26 interaction ────────────────────────────────────────────────
    this.interactionBehavior = GlassInteractionBehavior.full,
    this.pressScale = 1.03,
    this.glowColor,
    this.glowRadius = 1.5,
    this.onTapOutside,
    this.onTapUpOutside,
    this.showPasswordSemanticLabel = 'Show password',
    this.hidePasswordSemanticLabel = 'Hide password',
  });

  /// Mirrors [GlassTextField.groupId].
  final Object groupId;

  /// Controls the text being edited.
  final TextEditingController? controller;

  /// Controls the focus state.
  final FocusNode? focusNode;

  /// Mirrors [GlassTextField.undoController].
  final UndoHistoryController? undoController;

  /// Placeholder text.
  final String placeholder;

  /// Mirrors [GlassTextField.obscuringCharacter]. Defaults to `'•'`.
  final String obscuringCharacter;

  /// Mirrors [GlassTextField.maxLength].
  final int? maxLength;

  /// Mirrors [GlassTextField.maxLengthEnforcement].
  final MaxLengthEnforcement? maxLengthEnforcement;

  /// Called when text changes.
  final ValueChanged<String>? onChanged;

  /// Mirrors [GlassTextField.onEditingComplete].
  final VoidCallback? onEditingComplete;

  /// Called when submitted.
  final ValueChanged<String>? onSubmitted;

  /// Mirrors [GlassTextField.onTap].
  final GestureTapCallback? onTap;

  /// Whether the field is enabled.
  final bool enabled;

  /// Whether the field is read-only.
  final bool readOnly;

  /// Mirrors [GlassTextField.showCursor].
  final bool? showCursor;

  /// Whether to autofocus.
  final bool autofocus;

  /// Action button on keyboard.
  final TextInputAction? textInputAction;

  /// Input formatters.
  final List<TextInputFormatter>? inputFormatters;

  /// Autofill hints forwarded to [GlassTextField.autofillHints] (for example
  /// `[AutofillHints.password]` or `[AutofillHints.newPassword]`).
  final Iterable<String>? autofillHints;

  /// Whether to enable automatic text correction. Defaults to `false`.
  final bool autocorrect;

  /// Mirrors [GlassTextField.smartDashesType].
  final SmartDashesType? smartDashesType;

  /// Mirrors [GlassTextField.smartQuotesType].
  final SmartQuotesType? smartQuotesType;

  /// Whether to show input suggestions. Defaults to `false`.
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

  /// Style for the text.
  final TextStyle? textStyle;

  /// Style for the placeholder.
  final TextStyle? placeholderStyle;

  /// Padding inside the field.
  final EdgeInsetsGeometry padding;

  /// Optional fixed width.
  final double? width;

  /// Glass settings.
  final LiquidGlassSettings? settings;

  /// Whether to use its own layer (true) or grouped (false).
  final bool useOwnLayer;

  /// Rendering quality.
  final GlassQuality? quality;

  /// How the field's surface is painted. Mirrors [GlassTextField.surfaceStyle].
  final GlassSurfaceStyle? surfaceStyle;

  /// Explicit fill color override for [GlassSurfaceStyle.solid] fields.
  /// Mirrors [GlassTextField.color].
  final Color? color;

  /// Shape of the field.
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

  /// Screen reader label of the eye button while the password is hidden.
  ///
  /// Pass a localized string; the default is English.
  final String showPasswordSemanticLabel;

  /// Screen reader label of the eye button while the password is shown.
  ///
  /// Pass a localized string; the default is English.
  final String hidePasswordSemanticLabel;

  @override
  State<GlassPasswordField> createState() => _GlassPasswordFieldState();
}

class _GlassPasswordFieldState extends State<GlassPasswordField> {
  bool _obscureText = true;

  @override
  Widget build(BuildContext context) {
    final effectiveSurfaceStyle = widget.surfaceStyle ??
        InheritedGlassSurfaceStyle.maybeOf(context) ??
        GlassSurfaceStyle.glass;
    final isSolid = effectiveSurfaceStyle == GlassSurfaceStyle.solid;

    return GlassTextField(
      groupId: widget.groupId,
      controller: widget.controller,
      focusNode: widget.focusNode,
      undoController: widget.undoController,
      placeholder: widget.placeholder,
      obscureText: _obscureText,
      obscuringCharacter: widget.obscuringCharacter,
      maxLines: 1,
      maxLength: widget.maxLength,
      maxLengthEnforcement: widget.maxLengthEnforcement,
      keyboardType: TextInputType.visiblePassword,
      textInputAction: widget.textInputAction,
      enabled: widget.enabled,
      readOnly: widget.readOnly,
      showCursor: widget.showCursor,
      autofocus: widget.autofocus,
      inputFormatters: widget.inputFormatters,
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
      textStyle: widget.textStyle,
      placeholderStyle: widget.placeholderStyle,
      padding: widget.padding,
      settings: widget.settings,
      useOwnLayer: widget.useOwnLayer,
      quality: isSolid ? null : widget.quality,
      surfaceStyle: widget.surfaceStyle,
      color: widget.color,
      shape: widget.shape,
      prefixIcon: Icon(
        CupertinoIcons.lock_fill,
        size: 20,
        color: CupertinoColors.secondaryLabel.resolveFrom(context),
      ),
      suffixIcon: Icon(
        _obscureText ? CupertinoIcons.eye_slash_fill : CupertinoIcons.eye_fill,
        size: 20,
        color: CupertinoColors.secondaryLabel.resolveFrom(context),
      ),
      // GlassTextField makes the tappable suffix a button node; naming it
      // there keeps one node instead of a button nested in a button.
      suffixSemanticLabel: _obscureText
          ? widget.showPasswordSemanticLabel
          : widget.hidePasswordSemanticLabel,
      onSuffixTap: () {
        setState(() {
          _obscureText = !_obscureText;
        });
      },
      onChanged: widget.onChanged,
      onEditingComplete: widget.onEditingComplete,
      onSubmitted: widget.onSubmitted,
      onTap: widget.onTap,
      interactionBehavior: widget.interactionBehavior,
      pressScale: widget.pressScale,
      glowColor: widget.glowColor,
      glowRadius: widget.glowRadius,
      onTapOutside: widget.onTapOutside,
      onTapUpOutside: widget.onTapUpOutside,
    );
  }
}
