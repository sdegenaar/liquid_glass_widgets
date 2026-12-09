import 'package:flutter/cupertino.dart';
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
    this.controller,
    this.focusNode,
    this.placeholder = 'Password',
    this.onChanged,
    this.onSubmitted,
    this.enabled = true,
    this.readOnly = false,
    this.autofocus = false,
    this.textInputAction,
    this.inputFormatters,
    this.autofillHints = const <String>[],
    this.autocorrect = false,
    this.enableSuggestions = false,
    this.selectionControls,
    this.contextMenuBuilder = GlassEditMenu.adaptiveBuilder,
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
    this.showPasswordSemanticLabel = 'Show password',
    this.hidePasswordSemanticLabel = 'Hide password',
  });

  /// Controls the text being edited.
  final TextEditingController? controller;

  /// Controls the focus state.
  final FocusNode? focusNode;

  /// Placeholder text.
  final String placeholder;

  /// Called when text changes.
  final ValueChanged<String>? onChanged;

  /// Called when submitted.
  final ValueChanged<String>? onSubmitted;

  /// Whether the field is enabled.
  final bool enabled;

  /// Whether the field is read-only.
  final bool readOnly;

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

  /// Whether to show input suggestions. Defaults to `false`.
  final bool enableSuggestions;

  /// Optional custom text selection handle and toolbar controls.
  /// Mirrors [GlassTextField.selectionControls].
  final TextSelectionControls? selectionControls;

  /// Optional custom text selection / edit menu builder.
  /// Mirrors [GlassTextField.contextMenuBuilder].
  final EditableTextContextMenuBuilder? contextMenuBuilder;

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
      controller: widget.controller,
      focusNode: widget.focusNode,
      placeholder: widget.placeholder,
      obscureText: _obscureText,
      maxLines: 1,
      keyboardType: TextInputType.visiblePassword,
      textInputAction: widget.textInputAction,
      enabled: widget.enabled,
      readOnly: widget.readOnly,
      autofocus: widget.autofocus,
      inputFormatters: widget.inputFormatters,
      autofillHints: widget.autofillHints,
      autocorrect: widget.autocorrect,
      enableSuggestions: widget.enableSuggestions,
      selectionControls: widget.selectionControls,
      contextMenuBuilder: widget.contextMenuBuilder,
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
      onSubmitted: widget.onSubmitted,
      interactionBehavior: widget.interactionBehavior,
      pressScale: widget.pressScale,
      glowColor: widget.glowColor,
      glowRadius: widget.glowRadius,
      onTapOutside: widget.onTapOutside,
    );
  }
}
