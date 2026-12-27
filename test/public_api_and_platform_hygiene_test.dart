// Guards the 1.x public API freeze and web/Wasm platform hygiene.
//
// 1. Verifies that `lib/liquid_glass_widgets.dart` exports the exact frozen
//    1.x export surface (no accidental public API additions or removals).
// 2. Verifies that no file under `lib/` imports `dart:io` directly outside the
//    conditional-import boundary `lib/src/renderer/_env_io.dart`.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  group('1.x public API & platform hygiene guards', () {
    test('lib/ has no unguarded dart:io imports outside _env_io.dart', () {
      final libDir = Directory('lib');
      expect(libDir.existsSync(), isTrue);

      final offenders = <String>[];
      final dartIoPattern = RegExp(r'''^\s*import\s+['"]dart:io['"]''');

      for (final entity in libDir.listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final normalized = entity.path.replaceAll('\\', '/');
        if (normalized == 'lib/src/renderer/_env_io.dart') continue;

        final lines = entity.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          if (dartIoPattern.hasMatch(lines[i])) {
            offenders.add('$normalized:${i + 1}: ${lines[i].trim()}');
          }
        }
      }

      expect(
        offenders,
        isEmpty,
        reason: 'Direct dart:io imports break Flutter Web / Wasm builds. '
            'Route platform-specific calls through conditional imports.',
      );
    });

    test('lib/liquid_glass_widgets.dart matches frozen 1.x export surface', () {
      final entryPoint = File('lib/liquid_glass_widgets.dart');
      expect(entryPoint.existsSync(), isTrue);

      final source = entryPoint.readAsStringSync();
      // Strip single-line comments before matching export directives so
      // comments on `show`/`hide` lines do not affect canonicalization.
      final stripped = source.replaceAll(RegExp(r'//[^\n]*'), '');
      final exports = RegExp(r'export\s+[^;]+;')
          .allMatches(stripped)
          .map((m) => m.group(0)!.replaceAll(RegExp(r'\s+'), ' ').trim())
          .toList()
        ..sort();

      const expectedExports = <String>[
        "export 'constants/glass_defaults.dart';",
        "export 'constants/glass_shadow.dart';",
        "export 'liquid_glass_setup.dart';",
        "export 'src/engine/liquid_shape.dart';",
        "export 'src/renderer/glass_backdrop_group.dart' show GlassBackdropGroup;",
        "export 'src/renderer/liquid_glass_renderer.dart' show AnchorStretchSettings, GlassBodyMode, GlassLensModel, LiquidGlassSettings, PlatformViewGlassMode, LiquidGlassLayer, LiquidGlassBlendGroup, GlassGlow, debugPaintLiquidGlassGeometry;",
        "export 'src/types/glass_interaction_behavior.dart';",
        "export 'src/widgets/overlays/modal_theme_capture.dart' show GlassInternalCupertinoTheme, GlassInternalGlassTheme;",
        "export 'theme/glass_interaction_settings.dart';",
        "export 'theme/glass_theme.dart';",
        "export 'theme/glass_theme_data.dart';",
        "export 'theme/glass_theme_settings.dart';",
        "export 'types/glass_button_size.dart';",
        "export 'types/glass_button_style.dart';",
        "export 'types/glass_quality.dart';",
        "export 'types/glass_quality_change_reason.dart';",
        "export 'types/glass_specular_sharpness.dart';",
        "export 'types/glass_style.dart';",
        "export 'types/glass_surface_style.dart';",
        "export 'types/interaction_notification.dart';",
        "export 'utils/glass_morph_controller.dart' show GlassMorphController, MorphSpeed, MorphStyle, LiquidMorphState, MorphPhase;",
        "export 'utils/glass_performance_monitor.dart' show GlassPerformanceMonitor;",
        "export 'utils/glass_spring.dart';",
        "export 'utils/indicator_jelly.dart' show IndicatorJelly, IndicatorJellyPhysics;",
        "export 'utils/indicator_lens.dart' show IndicatorLensOptics;",
        "export 'widgets/containers/glass_card.dart';",
        "export 'widgets/containers/glass_container.dart';",
        "export 'widgets/containers/glass_disclosure_group.dart';",
        "export 'widgets/containers/glass_divider.dart';",
        "export 'widgets/containers/glass_grouped_section.dart';",
        "export 'widgets/containers/glass_list_tile.dart';",
        "export 'widgets/containers/glass_reorderable_list.dart';",
        "export 'widgets/containers/glass_stepper.dart';",
        "export 'widgets/containers/glass_swipe_actions.dart';",
        "export 'widgets/containers/sliver_glass_grouped_section.dart';",
        "export 'widgets/effects/glass_materialize.dart';",
        "export 'widgets/effects/progressive_blur.dart' hide RenderProgressiveBlur;",
        "export 'widgets/feedback/glass_progress_indicator.dart';",
        "export 'widgets/input/glass_date_picker.dart';",
        "export 'widgets/input/glass_form_field.dart';",
        "export 'widgets/input/glass_password_field.dart';",
        "export 'widgets/input/glass_picker.dart';",
        "export 'widgets/input/glass_search_bar.dart';",
        "export 'widgets/input/glass_text_area.dart';",
        "export 'widgets/input/glass_text_field.dart';",
        "export 'widgets/interactive/glass_badge.dart';",
        "export 'widgets/interactive/glass_button.dart';",
        "export 'widgets/interactive/glass_button_group.dart';",
        "export 'widgets/interactive/glass_chip.dart';",
        "export 'widgets/interactive/glass_color_well.dart';",
        "export 'widgets/interactive/glass_edit_button.dart';",
        "export 'widgets/interactive/glass_icon_button.dart';",
        "export 'widgets/interactive/glass_page_control.dart';",
        "export 'widgets/interactive/glass_palette_picker.dart';",
        "export 'widgets/interactive/glass_pull_down_button.dart';",
        "export 'widgets/interactive/glass_segmented_control.dart';",
        "export 'widgets/interactive/glass_slider.dart';",
        "export 'widgets/interactive/glass_switch.dart';",
        "export 'widgets/interactive/glass_toggle.dart';",
        "export 'widgets/interactive/liquid_glass_scope.dart' show LiquidGlassScope, GlassBackgroundSource;",
        "export 'widgets/overlays/glass_action_sheet.dart';",
        "export 'widgets/overlays/glass_confirmation_dialog.dart';",
        "export 'widgets/overlays/glass_context_menu.dart';",
        "export 'widgets/overlays/glass_dialog.dart';",
        "export 'widgets/overlays/glass_edit_menu.dart';",
        "export 'widgets/overlays/glass_full_screen_cover.dart';",
        "export 'widgets/overlays/glass_menu.dart';",
        "export 'widgets/overlays/glass_menu_item.dart';",
        "export 'widgets/overlays/glass_modal_sheet.dart' show GlassModalSheet, GlassSheetState, GlassSheetMode, GlassSheetDetent, GlassSheetPlacement, GlassFillTransition, GlassModalSheetController, GlassMorphTrigger, GlassMorphAnchor, GlassModalSheetScaffold, GlassModalSheetStateProvider, SheetStateInfo, ScrollControllerProvider;",
        "export 'widgets/overlays/glass_popover.dart';",
        "export 'widgets/overlays/glass_sheet.dart';",
        "export 'widgets/overlays/glass_text_magnifier.dart';",
        "export 'widgets/overlays/glass_tip.dart';",
        "export 'widgets/overlays/glass_toast.dart';",
        "export 'widgets/shared/adaptive_glass.dart';",
        "export 'widgets/shared/adaptive_liquid_glass_layer.dart';",
        "export 'widgets/shared/animated_glass_indicator.dart' show AnimatedGlassIndicator;",
        "export 'widgets/shared/glass_accessibility_scope.dart';",
        "export 'widgets/shared/glass_adaptive_scope.dart';",
        "export 'widgets/shared/glass_content_aware_scope.dart';",
        "export 'widgets/shared/glass_edit_scope.dart';",
        "export 'widgets/shared/glass_interaction_silence.dart';",
        "export 'widgets/shared/glass_isolation_scope.dart';",
        "export 'widgets/shared/glass_motion_scope.dart';",
        "export 'widgets/shared/glass_page.dart' show GlassPage, GlassStatusBarStyle, GlassPageTransitionClip, GlassPageRoute, GlassPageTransitionsBuilder;",
        "export 'widgets/shared/glass_scroll_edge_effect.dart';",
        "export 'widgets/shared/glass_solid_surface.dart';",
        "export 'widgets/shared/glass_swipe_action_scope.dart';",
        "export 'widgets/shared/inherited_liquid_glass.dart';",
        "export 'widgets/shared/lightweight_liquid_glass.dart';",
        "export 'widgets/surfaces/glass_app_bar.dart';",
        "export 'widgets/surfaces/glass_bar_item.dart';",
        "export 'widgets/surfaces/glass_large_title.dart';",
        "export 'widgets/surfaces/glass_navigation_shell.dart' show GlassNavigationHistoryObserver, GlassNavigationShell, GlassNavigationShellState, GlassNavBarRegistration;",
        "export 'widgets/surfaces/glass_navigation_stack.dart';",
        "export 'widgets/surfaces/glass_pinned_bar_chrome.dart';",
        "export 'widgets/surfaces/glass_scaffold.dart';",
        "export 'widgets/surfaces/glass_tab_bar.dart';",
        "export 'widgets/surfaces/glass_toolbar.dart';",
        "export 'widgets/surfaces/glass_vertical_bar.dart';",
        "export 'widgets/surfaces/shared/glass_nav_pinned_host.dart' show GlassNavPinnedMetrics;",
        "export 'widgets/surfaces/shared/glass_search_bar_config.dart';",
        "export 'widgets/surfaces/shared/tab_bar_searchable_controller.dart';",
      ];

      expect(
        exports,
        equals(expectedExports),
        reason: '1.x public export surface changed unexpectedly. Update this '
            'snapshot intentionally only for approved API changes.',
      );
    });
  });
}
