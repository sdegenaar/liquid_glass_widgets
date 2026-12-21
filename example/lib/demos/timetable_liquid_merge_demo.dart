// Copyright 2026, Sebastian Degenaar for pixel-innovations.com (liquid_glass_widgets)
//
// SPDX-License-Identifier: MIT

/// Liquid Timetable — Real iOS 27 GPU Liquid Glass Scroll-Merge Showcase.
///
/// Inspired by `@Deslinz_`'s viral "liquid scroll merge" timetable concept
/// (and `@appllamaio`'s remix), powered natively by `liquid_glass_widgets`'s
/// Impeller SDF shader pipeline (`AdaptiveLiquidGlassLayer`,
/// `LiquidGlassBlendGroup`, `AdaptiveGlass.grouped`, and `AdaptiveGlass.cutout`):
///
///  * **Real GPU SDF Smooth Boolean Subtraction (`AdaptiveGlass.cutout`)** —
///    A full-bleed edge-to-edge [AdaptiveGlass.grouped] sheet has twin
///    retracting horizontal capsule cutouts smoothly subtracted in
///    `shaders/sdf.glsl` (`smoothMax(dPos, -dCut, blend)`). As you scroll up,
///    the two glass slabs bow toward each other, snap into a central liquid
///    glass bridge with real 3D dome normals, refract and disperse the golden
///    `"Product Design"` pill through the merging neck, and dissolve into a
///    seamless cached sheet with zero geometry rebuilds during Stage 2 list
///    scrolling.
///  * **4 Live Surface Modes** — Opens in authentic iOS 27 **Dark** Liquid
///    Glass ([LiquidGlassSettings.ios27Dark]) and morphs open a [GlassMenu]
///    (with inline [GlassPalettePicker] backdrop swatches, receding viscosity
///    `submenu` card, and continuous swipe-to-select) to switch live to
///    **Clear** crystal optics ([LiquidGlassSettings.ios27Clear] with prismatic
///    chromatic dispersion), sunlit **Light** glass
///    ([LiquidGlassSettings.ios27Light]), or **Matte** (`#FFFFFF` over `#18181A`
///    editorial comparison).
///  * **Cohesive Swipe Actions ([GlassSwipeActions] + [GlassSwipeActionScope])**
///    — Swipe right to **Pin as Next Up** (updating the hero window revealed
///    behind the glass when you scroll back down) or toggle a **Reminder**
///    ([GlassBadge.dot]); swipe left to **Reschedule** ([showGlassDatePicker])
///    or **Skip** with an undo [GlassToast].
///  * **Full Ecosystem Showcase** — Spring-animated tear-off day selector
///    ([SingleSpringController] + [GlassSpring]), Stage 2 condensing week strip,
///    long-press [GlassContextMenu] preview, and a floating `+ New Class`
///    [GlassMorphTrigger] → [GlassModalSheet] with [GlassTextField],
///    [GlassDatePicker.compact], [GlassColorWell] + [GlassPalettePicker], and
///    [GlassSwitch].
///
/// Run directly:
/// ```bash
/// flutter run -t example/lib/demos/timetable_liquid_merge_demo.dart
/// ```
library;

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:flutter/services.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

const String _kTtMode = String.fromEnvironment('TT_MODE');
const String _kTtBackdrop = String.fromEnvironment('TT_BACKDROP');
const int _kTtScroll = int.fromEnvironment('TT_SCROLL');
const bool _kTtReel = bool.fromEnvironment('TT_REEL');

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await LiquidGlassWidgets.initialize();
  final mode = switch (_kTtMode) {
    'clear' => TimetableSurfaceMode.glassClear,
    'light' => TimetableSurfaceMode.glassLight,
    'matte' => TimetableSurfaceMode.editorialMatte,
    _ => TimetableSurfaceMode.glassDark,
  };
  final backdropIdx = _kBackdropPresets
      .indexWhere((p) => p.id == _kTtBackdrop)
      .clamp(0, _kBackdropPresets.length - 1);
  runApp(
    LiquidGlassWidgets.wrap(
      theme: const GlassThemeData.ios27(),
      child: TimetableLiquidMergeApp(
        initialSurfaceMode: mode,
        initialBackdropIndex: _kTtBackdrop.isEmpty ? 0 : backdropIdx,
        initialScroll: _kTtScroll.toDouble(),
        reel: _kTtReel,
      ),
    ),
  );
}

// =============================================================================
// App Shell
// =============================================================================

/// Standalone route-ready wrapper for launching the Liquid Timetable showcase
/// inside an existing [CupertinoApp] (such as `example/lib/main.dart`).
///
/// Owns its local [TimetableSurfaceMode] state and synchronises both
/// [GlassTheme] and [CupertinoTheme] brightness live as the user switches
/// between Dark Glass, Clear Crystal, Light Glass, and Matte Editorial.
class TimetableLiquidMergeDemo extends StatefulWidget {
  /// Creates a route-ready Liquid Timetable showcase screen.
  const TimetableLiquidMergeDemo({
    super.key,
    this.initialSurfaceMode = TimetableSurfaceMode.glassDark,
  });

  /// Initial material presentation mode.
  final TimetableSurfaceMode initialSurfaceMode;

  @override
  State<TimetableLiquidMergeDemo> createState() =>
      _TimetableLiquidMergeDemoState();
}

class _TimetableLiquidMergeDemoState extends State<TimetableLiquidMergeDemo> {
  late TimetableSurfaceMode _surfaceMode = widget.initialSurfaceMode;

  @override
  Widget build(BuildContext context) {
    final brightness = _surfaceMode.isDark ? Brightness.dark : Brightness.light;
    final parentTheme = GlassTheme.maybeOf(context)?.data;
    final localGlassTheme = (parentTheme ?? const GlassThemeData.ios27())
        .copyWith(brightness: brightness);

    return GlassTheme(
      data: localGlassTheme,
      child: CupertinoTheme(
        data: CupertinoThemeData(
          brightness: brightness,
          primaryColor: const Color(0xFFF0544F),
          scaffoldBackgroundColor: _surfaceMode.isDark
              ? const Color(0xFF070A16)
              : const Color(0xFF18181A),
        ),
        child: TimetableLiquidMergePage(
          surfaceMode: _surfaceMode,
          onSurfaceModeChanged: (mode) => setState(() => _surfaceMode = mode),
        ),
      ),
    );
  }
}

/// Root application wrapper for running the Liquid Timetable showcase directly.
class TimetableLiquidMergeApp extends StatefulWidget {
  /// Creates the standalone Liquid Timetable showcase app.
  const TimetableLiquidMergeApp({
    super.key,
    this.initialSurfaceMode = TimetableSurfaceMode.glassDark,
    this.initialBackdropIndex = 0,
    this.initialScroll = 0.0,
    this.reel = false,
  });

  /// Initial material presentation mode.
  final TimetableSurfaceMode initialSurfaceMode;

  /// Initial backdrop preset index.
  final int initialBackdropIndex;

  /// Optional launch-time scroll offset (for mid-merge bridge captures).
  final double initialScroll;

  /// When `true`, plays a scripted liquid scroll-merge reel tour.
  final bool reel;

  @override
  State<TimetableLiquidMergeApp> createState() =>
      _TimetableLiquidMergeAppState();
}

class _TimetableLiquidMergeAppState extends State<TimetableLiquidMergeApp> {
  late TimetableSurfaceMode _surfaceMode = widget.initialSurfaceMode;

  Brightness get _brightness =>
      _surfaceMode.isDark ? Brightness.dark : Brightness.light;

  @override
  Widget build(BuildContext context) {
    final isDark = _brightness == Brightness.dark;
    return GlassTheme(
      data: GlassThemeData.ios27(brightness: _brightness),
      child: CupertinoApp(
        debugShowCheckedModeBanner: false,
        title: 'Liquid Timetable',
        theme: CupertinoThemeData(
          brightness: _brightness,
          primaryColor: const Color(0xFFF0544F),
          scaffoldBackgroundColor:
              isDark ? const Color(0xFF070A16) : const Color(0xFF18181A),
        ),
        home: TimetableLiquidMergePage(
          surfaceMode: _surfaceMode,
          initialBackdropIndex: widget.initialBackdropIndex,
          initialScroll: widget.initialScroll,
          reel: widget.reel,
          onSurfaceModeChanged: (mode) => setState(() => _surfaceMode = mode),
        ),
      ),
    );
  }
}

// =============================================================================
// Domain Models & Presets
// =============================================================================

/// Visual surface modes toggled live from the morphing [GlassMenu].
enum TimetableSurfaceMode {
  /// Refractive iOS 27 Dark Liquid Glass over a luminous ambient aurora canvas.
  glassDark('Dark'),

  /// Crystal-clear iOS 27 `UIGlassEffect.Style.clear` lens with prismatic
  /// chromatic dispersion and deep paraxial edge refraction.
  glassClear('Clear'),

  /// Frosted iOS 27 Light Liquid Glass over a luminous sunlit pastel mesh.
  glassLight('Light'),

  /// High-contrast opaque white slabs over matte `#18181A` charcoal
  /// (`@Deslinz_` / `@appllamaio` editorial comparison).
  editorialMatte('Matte');

  const TimetableSurfaceMode(this.label);

  /// Short human-readable label for the segmented control.
  final String label;

  /// Whether this mode renders real GPU refractive glass over the backdrop.
  bool get isGlass => this != TimetableSurfaceMode.editorialMatte;

  /// Whether this mode uses dark-appearance typography and deep backdrops.
  bool get isDark =>
      this == TimetableSurfaceMode.glassDark ||
      this == TimetableSurfaceMode.glassClear;
}

/// Curated ambient backdrops for the refractive Liquid Glass modes.
@immutable
class _BackdropPreset {
  const _BackdropPreset({
    required this.id,
    required this.name,
    required this.swatchColor,
    required this.darkBase,
    required this.lightBase,
    required this.darkOrbs,
    required this.lightOrbs,
    this.lightAsset,
    this.darkAsset,
  });

  final String id;
  final String name;
  final Color swatchColor;
  final List<Color> darkBase;
  final List<Color> lightBase;
  final List<Color> darkOrbs;
  final List<Color> lightOrbs;
  final String? lightAsset;
  final String? darkAsset;
}

const List<_BackdropPreset> _kBackdropPresets = [
  _BackdropPreset(
    id: 'aurora',
    name: 'Midnight Aurora',
    swatchColor: Color(0xFF4F46E5),
    darkBase: [Color(0xFF070A16), Color(0xFF10172D), Color(0xFF0A0E1B)],
    lightBase: [Color(0xFFDDE8FF), Color(0xFFEBE4FF), Color(0xFFFFEFE6)],
    darkOrbs: [Color(0xFF4F46E5), Color(0xFFF59E0B), Color(0xFF06B6D4)],
    lightOrbs: [Color(0xFF6366F1), Color(0xFFF59E0B), Color(0xFFEC4899)],
  ),
  _BackdropPreset(
    id: 'coral',
    name: 'Sunset Coral',
    swatchColor: Color(0xFFF0544F),
    darkBase: [Color(0xFF160910), Color(0xFF220E19), Color(0xFF0F0A14)],
    lightBase: [Color(0xFFFFE4DF), Color(0xFFFFEBD6), Color(0xFFF4E1FF)],
    darkOrbs: [Color(0xFFF0544F), Color(0xFFF59E0B), Color(0xFF9333EA)],
    lightOrbs: [Color(0xFFF0544F), Color(0xFFFB923C), Color(0xFFA855F7)],
  ),
  _BackdropPreset(
    id: 'ocean',
    name: 'Oceanic Prism',
    swatchColor: Color(0xFF0EA5E9),
    darkBase: [Color(0xFF04101C), Color(0xFF092036), Color(0xFF051320)],
    lightBase: [Color(0xFFD6F3FF), Color(0xFFDCFCE7), Color(0xFFE0E7FF)],
    darkOrbs: [Color(0xFF0EA5E9), Color(0xFF10B981), Color(0xFF6366F1)],
    lightOrbs: [Color(0xFF0284C7), Color(0xFF10B981), Color(0xFF3B82F6)],
  ),
  _BackdropPreset(
    id: 'obsidian',
    name: 'Obsidian Gold',
    swatchColor: Color(0xFFF8D04B),
    darkBase: [Color(0xFF0E0E10), Color(0xFF1A1916), Color(0xFF0C0C0E)],
    lightBase: [Color(0xFFF4F1EA), Color(0xFFEDE8DF), Color(0xFFE7E5E4)],
    darkOrbs: [Color(0xFFF8D04B), Color(0xFF78716C), Color(0xFFEAB308)],
    lightOrbs: [Color(0xFFEAB308), Color(0xFFFB7185), Color(0xFF38BDF8)],
  ),
  _BackdropPreset(
    id: 'dunes',
    name: 'Alabaster Dunes',
    swatchColor: Color(0xFFD5DAE3),
    darkBase: [Color(0xFF0E1015), Color(0xFF1A1E26), Color(0xFF12151B)],
    lightBase: [Color(0xFFE7EBEF), Color(0xFFD5DBE3), Color(0xFFC5CCD6)],
    darkOrbs: [Color(0xFF8E97A8), Color(0xFF475569), Color(0xFFCBD5E1)],
    lightOrbs: [Color(0xFFFFFFFF), Color(0xFF94A3B8), Color(0xFF64748B)],
    lightAsset: 'assets/images/alabaster_dunes.jpg',
    darkAsset: 'assets/images/obsidian_dunes.jpg',
  ),
];

const List<Color> _kAccentSwatches = [
  Color(0xFF2E6BF6),
  Color(0xFF9B51E0),
  Color(0xFFF0544F),
  Color(0xFF27AE60),
  Color(0xFFF5A623),
  Color(0xFF00B4D8),
  Color(0xFFFF4D8D),
];

/// A single timetable class entry.
@immutable
class TimetableEntry {
  /// Creates a timetable class entry.
  const TimetableEntry({
    required this.id,
    required this.title,
    required this.code,
    required this.startMinutes,
    required this.endMinutes,
    required this.room,
    required this.instructor,
    required this.accentColor,
    required this.notes,
    this.reminded = false,
    this.breakLabelBefore,
  });

  /// Stable identifier for keys and swipe/undo operations.
  final String id;

  /// Course name (e.g. `'Product Design'`).
  final String title;

  /// Course code (e.g. `'UE21EC341A'`).
  final String code;

  /// Start time in minutes since midnight.
  final int startMinutes;

  /// End time in minutes since midnight.
  final int endMinutes;

  /// Classroom / lab label (e.g. `'Room 304'`).
  final String room;

  /// Professor / lead instructor shown in the long-press context preview.
  final String instructor;

  /// Leading vertical bar accent color.
  final Color accentColor;

  /// Short session summary shown in the long-press context preview.
  final String notes;

  /// Whether a 15-minute reminder badge is armed for this entry.
  final bool reminded;

  /// Optional centered break divider rendered immediately above this row
  /// (e.g. `'BREAK 15M'`).
  final String? breakLabelBefore;

  /// Formatted start time (`'08:00AM'`).
  String get startTimeLabel => _formatFullTime(startMinutes);

  /// Formatted end time (`'09:00AM'`).
  String get endTimeLabel => _formatFullTime(endMinutes);

  /// Compact range shown inside the `"Next upcoming class"` hero badge
  /// (e.g. `'8-9AM'`).
  String get compactRangeLabel => _formatCompactRange(startMinutes, endMinutes);

  /// Returns a copy with updated fields.
  TimetableEntry copyWith({
    String? title,
    String? code,
    int? startMinutes,
    int? endMinutes,
    String? room,
    String? instructor,
    Color? accentColor,
    String? notes,
    bool? reminded,
    String? breakLabelBefore,
  }) {
    return TimetableEntry(
      id: id,
      title: title ?? this.title,
      code: code ?? this.code,
      startMinutes: startMinutes ?? this.startMinutes,
      endMinutes: endMinutes ?? this.endMinutes,
      room: room ?? this.room,
      instructor: instructor ?? this.instructor,
      accentColor: accentColor ?? this.accentColor,
      notes: notes ?? this.notes,
      reminded: reminded ?? this.reminded,
      breakLabelBefore: breakLabelBefore ?? this.breakLabelBefore,
    );
  }
}

/// Day descriptor for the 7-column week strip.
@immutable
class _DayColumn {
  const _DayColumn(this.weekday, this.dayNumber);

  final String weekday;
  final int dayNumber;
}

const List<_DayColumn> _kWeekDays = [
  _DayColumn('SUN', 4),
  _DayColumn('MON', 5),
  _DayColumn('TUE', 6),
  _DayColumn('WED', 7),
  _DayColumn('THU', 8),
  _DayColumn('FRI', 9),
  _DayColumn('SAT', 10),
];

Map<int, List<TimetableEntry>> _buildInitialSchedule() {
  return {
    0: const [
      TimetableEntry(
        id: 'sun-1',
        title: 'Open Studio Hours',
        code: 'UE21ST100A',
        startMinutes: 10 * 60,
        endMinutes: 12 * 60,
        room: 'Design Loft',
        instructor: 'Studio Fellows',
        accentColor: Color(0xFF00B4D8),
        notes: 'Peer critiques, rapid prototyping, and portfolio review.',
      ),
      TimetableEntry(
        id: 'sun-2',
        title: 'Typography Reading Group',
        code: 'UE21TY204B',
        startMinutes: 13 * 60 + 30,
        endMinutes: 15 * 60,
        room: 'Library 2F',
        instructor: 'Prof. Elena Vance',
        accentColor: Color(0xFF9B51E0),
        notes: 'Optical sizing and variable axis interpolation.',
        breakLabelBefore: 'LUNCH 90M',
      ),
      TimetableEntry(
        id: 'sun-3',
        title: 'Shader Craft Jam',
        code: 'UE21CS418J',
        startMinutes: 16 * 60,
        endMinutes: 17 * 60 + 30,
        room: 'GPU Lab 2',
        instructor: 'Dr. Clara Voss',
        accentColor: Color(0xFFF5A623),
        notes: 'Signed distance fields, smooth unions, and Fresnel lighting.',
      ),
      TimetableEntry(
        id: 'sun-4',
        title: 'Weekly Sprint Planning',
        code: 'UE21PM110S',
        startMinutes: 18 * 60,
        endMinutes: 19 * 60,
        room: 'Atrium',
        instructor: 'Dr. Marcus Chen',
        accentColor: Color(0xFF27AE60),
        notes: 'Milestone scoping and design crit signups.',
      ),
    ],
    1: const [
      TimetableEntry(
        id: 'mon-1',
        title: 'Product Design',
        code: 'UE21EC341A',
        startMinutes: 8 * 60,
        endMinutes: 9 * 60,
        room: 'Room 304',
        instructor: 'Prof. Elena Vance',
        accentColor: Color(0xFF2E6BF6),
        notes:
            'Systems thinking, interaction micro-physics, and visual polish.',
      ),
      TimetableEntry(
        id: 'mon-2',
        title: 'Product Management',
        code: 'UE21EC342AC1',
        startMinutes: 9 * 60,
        endMinutes: 10 * 60 + 15,
        room: 'Room 210',
        instructor: 'Dr. Marcus Chen',
        accentColor: Color(0xFF9B51E0),
        notes: 'Roadmap trade-offs, launch narrative, and retention loops.',
      ),
      TimetableEntry(
        id: 'mon-3',
        title: 'Human Computer Interaction',
        code: 'UE21EC351A',
        startMinutes: 10 * 60 + 30,
        endMinutes: 12 * 60 + 30,
        room: 'Studio B',
        instructor: 'Prof. Maya Lin',
        accentColor: Color(0xFFF0544F),
        notes: 'Direct manipulation, spring kinematics, and Fitts law labs.',
        breakLabelBefore: 'BREAK 15M',
      ),
      TimetableEntry(
        id: 'mon-4',
        title: 'Usability Testing',
        code: 'UE21EC352A',
        startMinutes: 12 * 60 + 45,
        endMinutes: 14 * 60,
        room: 'Lab 108',
        instructor: 'Dr. Jonas Weber',
        accentColor: Color(0xFF27AE60),
        notes:
            'Think-aloud sessions, task completion telemetry, and synthesis.',
      ),
      TimetableEntry(
        id: 'mon-5',
        title: 'Spatial Interfaces',
        code: 'UE21CS410B',
        startMinutes: 14 * 60 + 45,
        endMinutes: 16 * 60,
        room: 'XR Lab 4',
        instructor: 'Prof. Kenji Sato',
        accentColor: Color(0xFFF5A623),
        notes: 'Optical depth cues, glass material ergonomics, and gaze focus.',
        breakLabelBefore: 'LUNCH 45M',
      ),
      TimetableEntry(
        id: 'mon-6',
        title: 'Motion & Shader Craft',
        code: 'UE21CS418A',
        startMinutes: 16 * 60 + 15,
        endMinutes: 17 * 60 + 30,
        room: 'GPU Lab 2',
        instructor: 'Dr. Clara Voss',
        accentColor: Color(0xFF00B4D8),
        notes: 'Impeller fragment pipelines, 120 Hz frame budgets, and SDFs.',
      ),
      TimetableEntry(
        id: 'mon-7',
        title: 'Design Critique',
        code: 'UE21DE499S',
        startMinutes: 18 * 60,
        endMinutes: 19 * 60,
        room: 'Atrium',
        instructor: 'Guest Jury',
        accentColor: Color(0xFFFF4D8D),
        notes: 'Live interactive walkthroughs on hardware.',
      ),
    ],
    2: const [
      TimetableEntry(
        id: 'tue-1',
        title: 'Visual Systems',
        code: 'UE21DE210A',
        startMinutes: 9 * 60,
        endMinutes: 10 * 60 + 30,
        room: 'Studio A',
        instructor: 'Prof. Elena Vance',
        accentColor: Color(0xFFF0544F),
        notes: 'Color luminance calibration, Rec.709 contrast, and elevation.',
      ),
      TimetableEntry(
        id: 'tue-2',
        title: 'Creative Coding',
        code: 'UE21CS302C',
        startMinutes: 10 * 60 + 45,
        endMinutes: 12 * 60 + 15,
        room: 'GPU Lab 1',
        instructor: 'Dr. Clara Voss',
        accentColor: Color(0xFF00B4D8),
        notes: 'Procedural springs, metaball unions, and tactile haptics.',
        breakLabelBefore: 'BREAK 15M',
      ),
      TimetableEntry(
        id: 'tue-3',
        title: 'Design Engineering',
        code: 'UE21CS405A',
        startMinutes: 13 * 60 + 30,
        endMinutes: 15 * 60,
        room: 'Room 412',
        instructor: 'Prof. Kenji Sato',
        accentColor: Color(0xFF2E6BF6),
        notes: 'Bridging Figma intent with production render objects.',
        breakLabelBefore: 'LUNCH 75M',
      ),
      TimetableEntry(
        id: 'tue-4',
        title: 'Accessibility & Assistive UX',
        code: 'UE21HC312A',
        startMinutes: 15 * 60 + 15,
        endMinutes: 16 * 60 + 30,
        room: 'Room 205',
        instructor: 'Dr. Jonas Weber',
        accentColor: Color(0xFF27AE60),
        notes:
            'VoiceOver semantics, Reduce Motion, and high-contrast fallbacks.',
      ),
      TimetableEntry(
        id: 'tue-5',
        title: 'Founder Office Hours',
        code: 'UE21PM399O',
        startMinutes: 17 * 60,
        endMinutes: 18 * 60,
        room: 'Hub 3B',
        instructor: 'Dr. Marcus Chen',
        accentColor: Color(0xFF9B51E0),
        notes: 'Product positioning, storytelling, and launch demos.',
      ),
    ],
    3: const [
      TimetableEntry(
        id: 'wed-1',
        title: 'Mobile Architecture',
        code: 'UE21CS340A',
        startMinutes: 8 * 60 + 30,
        endMinutes: 10 * 60,
        room: 'Room 304',
        instructor: 'Dr. Clara Voss',
        accentColor: Color(0xFF2E6BF6),
        notes: 'Compositor passes, backdrop hoisting, and zero-jank scrolling.',
      ),
      TimetableEntry(
        id: 'wed-2',
        title: 'Information Design',
        code: 'UE21DE315A',
        startMinutes: 10 * 60 + 15,
        endMinutes: 11 * 60 + 45,
        room: 'Studio C',
        instructor: 'Prof. Maya Lin',
        accentColor: Color(0xFFF5A623),
        notes: 'Hierarchy, density control, and progressive disclosure.',
        breakLabelBefore: 'BREAK 15M',
      ),
      TimetableEntry(
        id: 'wed-3',
        title: 'Prototyping Lab',
        code: 'UE21EC355L',
        startMinutes: 13 * 60,
        endMinutes: 15 * 60,
        room: 'Lab 108',
        instructor: 'Prof. Elena Vance',
        accentColor: Color(0xFFFF4D8D),
        notes: 'Hands-on gesture physics and multi-touch micro-interactions.',
        breakLabelBefore: 'LUNCH 75M',
      ),
      TimetableEntry(
        id: 'wed-4',
        title: 'Design Ethics Seminar',
        code: 'UE21HU210S',
        startMinutes: 15 * 60 + 30,
        endMinutes: 16 * 60 + 45,
        room: 'Hall 1',
        instructor: 'Dr. Jonas Weber',
        accentColor: Color(0xFF27AE60),
        notes: 'Calm technology, attention respect, and humane interfaces.',
      ),
    ],
    4: const [
      TimetableEntry(
        id: 'thu-1',
        title: 'GPU Graphics & Optics',
        code: 'UE21CS422A',
        startMinutes: 9 * 60,
        endMinutes: 10 * 60 + 30,
        room: 'GPU Lab 2',
        instructor: 'Dr. Clara Voss',
        accentColor: Color(0xFF00B4D8),
        notes: 'Snell refraction, chromatic dispersion, and paraxial lenses.',
      ),
      TimetableEntry(
        id: 'thu-2',
        title: 'Product Design',
        code: 'UE21EC341B',
        startMinutes: 11 * 60,
        endMinutes: 12 * 60 + 30,
        room: 'Room 304',
        instructor: 'Prof. Elena Vance',
        accentColor: Color(0xFF2E6BF6),
        notes: 'Interactive sheet transitions and scroll-linked choreography.',
        breakLabelBefore: 'BREAK 30M',
      ),
      TimetableEntry(
        id: 'thu-3',
        title: 'Behavioral Research',
        code: 'UE21HC320A',
        startMinutes: 14 * 60,
        endMinutes: 15 * 60 + 30,
        room: 'Room 210',
        instructor: 'Prof. Maya Lin',
        accentColor: Color(0xFF9B51E0),
        notes: 'Diary studies, longitudinal habits, and qualitative synthesis.',
        breakLabelBefore: 'LUNCH 90M',
      ),
      TimetableEntry(
        id: 'thu-4',
        title: 'Sound & Haptics Studio',
        code: 'UE21DE388A',
        startMinutes: 16 * 60,
        endMinutes: 17 * 60 + 15,
        room: 'Audio Lab',
        instructor: 'Prof. Kenji Sato',
        accentColor: Color(0xFFF0544F),
        notes: 'Matching tactile clicks and acoustic cues to spring landings.',
      ),
    ],
    5: const [
      TimetableEntry(
        id: 'fri-1',
        title: 'Capstone Studio',
        code: 'UE21DE490A',
        startMinutes: 9 * 60 + 30,
        endMinutes: 11 * 60 + 30,
        room: 'Atrium',
        instructor: 'Prof. Elena Vance',
        accentColor: Color(0xFFFF4D8D),
        notes: 'Live device demos, frame-timing audits, and polish sprint.',
      ),
      TimetableEntry(
        id: 'fri-2',
        title: 'Product Strategy',
        code: 'UE21PM401A',
        startMinutes: 12 * 60,
        endMinutes: 13 * 60 + 15,
        room: 'Room 210',
        instructor: 'Dr. Marcus Chen',
        accentColor: Color(0xFFF5A623),
        notes: 'Go-to-market showcases and developer community loops.',
        breakLabelBefore: 'BREAK 30M',
      ),
      TimetableEntry(
        id: 'fri-3',
        title: 'Usability Testing',
        code: 'UE21EC352B',
        startMinutes: 14 * 60 + 15,
        endMinutes: 15 * 60 + 45,
        room: 'Lab 108',
        instructor: 'Dr. Jonas Weber',
        accentColor: Color(0xFF27AE60),
        notes: 'A/B motion comfort testing and participant debriefs.',
        breakLabelBefore: 'LUNCH 60M',
      ),
      TimetableEntry(
        id: 'fri-4',
        title: 'Show & Tell Demo Hour',
        code: 'UE21DE499F',
        startMinutes: 16 * 60,
        endMinutes: 17 * 60 + 30,
        room: 'Main Stage',
        instructor: 'All Faculty',
        accentColor: Color(0xFF2E6BF6),
        notes: 'Five-minute lightning demos of the week’s coolest builds.',
      ),
    ],
    6: const [
      TimetableEntry(
        id: 'sat-1',
        title: 'Weekend Maker Lab',
        code: 'UE21MK101S',
        startMinutes: 10 * 60 + 30,
        endMinutes: 12 * 60 + 30,
        room: 'Fab Lab',
        instructor: 'Prof. Kenji Sato',
        accentColor: Color(0xFF27AE60),
        notes: 'Hardware enclosures, sensor prototypes, and companion apps.',
      ),
      TimetableEntry(
        id: 'sat-2',
        title: 'Motion Typography',
        code: 'UE21TY310S',
        startMinutes: 13 * 60 + 30,
        endMinutes: 15 * 60,
        room: 'Studio B',
        instructor: 'Prof. Maya Lin',
        accentColor: Color(0xFF9B51E0),
        notes: 'Kinetic headlines and scroll-coupled optical blur.',
        breakLabelBefore: 'LUNCH 60M',
      ),
      TimetableEntry(
        id: 'sat-3',
        title: 'Open Critique & Coffee',
        code: 'UE21DE199C',
        startMinutes: 15 * 60 + 30,
        endMinutes: 17 * 60,
        room: 'Courtyard',
        instructor: 'Community Mentors',
        accentColor: Color(0xFFF0544F),
        notes: 'Casual feedback circle on side projects and experiments.',
      ),
    ],
  };
}

String _formatFullTime(int totalMinutes) {
  final normalized = ((totalMinutes % 1440) + 1440) % 1440;
  final hour24 = normalized ~/ 60;
  final minute = normalized % 60;
  final isPm = hour24 >= 12;
  final hour12 = hour24 % 12 == 0 ? 12 : hour24 % 12;
  final hh = hour12.toString().padLeft(2, '0');
  final mm = minute.toString().padLeft(2, '0');
  return '$hh:$mm${isPm ? 'PM' : 'AM'}';
}

String _formatCompactRange(int startMinutes, int endMinutes) {
  String compactPart(int totalMinutes, {required bool includeSuffix}) {
    final normalized = ((totalMinutes % 1440) + 1440) % 1440;
    final hour24 = normalized ~/ 60;
    final minute = normalized % 60;
    final isPm = hour24 >= 12;
    final hour12 = hour24 % 12 == 0 ? 12 : hour24 % 12;
    final minStr = minute == 0 ? '' : ':${minute.toString().padLeft(2, '0')}';
    final suffix = includeSuffix ? (isPm ? 'PM' : 'AM') : '';
    return '$hour12$minStr$suffix';
  }

  final startPm = (startMinutes ~/ 60) >= 12;
  final endPm = (endMinutes ~/ 60) >= 12;
  final startStr = compactPart(startMinutes, includeSuffix: startPm != endPm);
  final endStr = compactPart(endMinutes, includeSuffix: true);
  return '$startStr-$endStr';
}

double _smoothstep(double edge0, double edge1, double x) {
  final t = ((x - edge0) / (edge1 - edge0)).clamp(0.0, 1.0);
  return t * t * (3.0 - 2.0 * t);
}

/// Evaluates a [SpringDescription] as a Flutter [Curve] for physics-driven
/// scroll detent settling.
class _SpringCurve extends Curve {
  _SpringCurve(SpringDescription spring, {double durationSeconds = 0.44})
      : _simulation = SpringSimulation(spring, 0.0, 1.0, 0.0),
        _durationSeconds = durationSeconds;

  final SpringSimulation _simulation;
  final double _durationSeconds;

  @override
  double transformInternal(double t) {
    if (t <= 0.0) return 0.0;
    if (t >= 1.0) return 1.0;
    return _simulation.x(t * _durationSeconds).clamp(0.0, 1.0);
  }
}

// =============================================================================
// Main Showcase Page
// =============================================================================

/// Scroll-driven Liquid Timetable showcase page.
class TimetableLiquidMergePage extends StatefulWidget {
  /// Creates the Liquid Timetable page.
  const TimetableLiquidMergePage({
    super.key,
    required this.surfaceMode,
    required this.onSurfaceModeChanged,
    this.initialBackdropIndex = 0,
    this.initialScroll = 0.0,
    this.reel = false,
  });

  /// Active surface presentation mode.
  final TimetableSurfaceMode surfaceMode;

  /// Callback invoked when the user switches surface modes in the inspector.
  final ValueChanged<TimetableSurfaceMode> onSurfaceModeChanged;

  /// Initial backdrop preset index.
  final int initialBackdropIndex;

  /// Optional initial scroll offset (for capturing exact cutout bridge frames).
  final double initialScroll;

  /// When `true`, plays a choreographed scroll-merge motion reel.
  final bool reel;

  @override
  State<TimetableLiquidMergePage> createState() =>
      _TimetableLiquidMergePageState();
}

class _TimetableLiquidMergePageState extends State<TimetableLiquidMergePage>
    with TickerProviderStateMixin {
  static const double _kExpandedHeaderBodyHeight = 148.0;
  static const double _kCondensedHeaderBodyHeight = 64.0;
  static const double _kCondenseDistance =
      _kExpandedHeaderBodyHeight - _kCondensedHeaderBodyHeight; // 84.0 pt
  static const double _kHeroGapHeight = 144.0;
  static const double _kBaseCornerRadius = 38.0;

  late final ScrollController _scrollController;
  // Clamped scroll notifiers keep Stage 2 schedule scrolling (> 235 pt) at
  // ZERO rebuilds across all 6 overlay layers (GPU glass, hero banner, sheet
  // clipper, condensing week strip, progressive blur, and top nav bar).
  final ValueNotifier<double> _mergeScrollOffset = ValueNotifier<double>(0.0);
  final ValueNotifier<double> _condenseProgress = ValueNotifier<double>(0.0);
  final ValueNotifier<double> _scrollUnderProgress = ValueNotifier<double>(0.0);
  final ValueNotifier<bool> _isUserScrolling = ValueNotifier<bool>(false);
  final BackdropKey _edgeBlurBackdropKey = BackdropKey();
  late final AnimationController _ambientController;
  late final SingleSpringController _dayIndicatorSpring;

  late Map<int, List<TimetableEntry>> _scheduleByDay;
  int _selectedDayIndex = 1; // MON 5 — matches the iconic day in the clip.
  final Map<int, String> _pinnedNextIdByDay = {};

  late int _backdropIndex = widget.initialBackdropIndex;
  double _viscosity = 1.0;
  bool _snapToDetent = true;
  bool _isSettlingSnap = false;
  int _nextEntrySerial = 100;

  @override
  void initState() {
    super.initState();
    _scheduleByDay = _buildInitialSchedule();
    _scrollController = ScrollController(
      initialScrollOffset: widget.initialScroll,
    )..addListener(_handleScroll);
    _ambientController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 16),
    );
    _dayIndicatorSpring = SingleSpringController(
      vsync: this,
      spring: GlassSpring.snappy(
        duration: const Duration(milliseconds: 420),
      ),
      initialValue: _selectedDayIndex.toDouble(),
    );
    if (widget.initialScroll > 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _handleScroll();
      });
    }
    if (widget.reel) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _runReel();
      });
    }
  }

  Future<void> _runReel() async {
    Future<void> pause(int ms) =>
        Future<void>.delayed(Duration(milliseconds: ms));
    await pause(1000);
    if (!mounted || !_scrollController.hasClients) return;
    // Ultra-slow crawl (3.6 s) into the peak AdaptiveGlass.cutout liquid neck
    // so viewers clearly watch the twin cutouts bow and refract the golden pill.
    await _scrollController.animateTo(
      98,
      duration: const Duration(milliseconds: 3600),
      curve: Curves.easeInOutSine,
    );
    await pause(900);
    if (!mounted || !_scrollController.hasClients) return;
    // Slowly seal the bridge into a single sheet and condense the week strip.
    await _scrollController.animateTo(
      236,
      duration: const Duration(milliseconds: 2200),
      curve: Curves.easeInOutSine,
    );
    await pause(900);
    if (!mounted || !_scrollController.hasClients) return;
    // Ultra-slow pull back down (3.4 s) through the separating glass neck.
    await _scrollController.animateTo(
      0,
      duration: const Duration(milliseconds: 3400),
      curve: Curves.easeInOutSine,
    );
    await pause(650);
    if (!mounted || !_scrollController.hasClients) return;
    // Switch live to Clear Crystal optics and glide slowly through the
    // prismatic chromatic-dispersion bridge.
    widget.onSurfaceModeChanged(TimetableSurfaceMode.glassClear);
    await pause(550);
    if (!mounted || !_scrollController.hasClients) return;
    await _scrollController.animateTo(
      98,
      duration: const Duration(milliseconds: 3200),
      curve: Curves.easeInOutSine,
    );
    await pause(950);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAmbientAnimation();
  }

  @override
  void didUpdateWidget(TimetableLiquidMergePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.surfaceMode != widget.surfaceMode) {
      _syncAmbientAnimation();
    }
  }

  void _syncAmbientAnimation() {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final shouldAnimate = !reduceMotion &&
        widget.surfaceMode != TimetableSurfaceMode.editorialMatte;
    if (shouldAnimate) {
      if (!_ambientController.isAnimating) {
        _ambientController.repeat();
      }
    } else if (_ambientController.isAnimating) {
      _ambientController.stop();
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_handleScroll);
    _scrollController.dispose();
    _mergeScrollOffset.dispose();
    _condenseProgress.dispose();
    _scrollUnderProgress.dispose();
    _isUserScrolling.dispose();
    _ambientController.dispose();
    _dayIndicatorSpring.dispose();
    super.dispose();
  }

  void _handleScroll() {
    if (!_scrollController.hasClients) return;
    final offset = _scrollController.offset;
    _mergeScrollOffset.value = offset.clamp(-56.0, _kHeroGapHeight);
    _condenseProgress.value =
        ((offset - _kHeroGapHeight) / _kCondenseDistance).clamp(0.0, 1.0);
    _scrollUnderProgress.value =
        ((offset - (_kHeroGapHeight + _kCondenseDistance * 0.65)) / 36.0)
            .clamp(0.0, 1.0);
  }

  List<TimetableEntry> get _activeEntries =>
      _scheduleByDay[_selectedDayIndex] ?? const [];

  TimetableEntry? get _heroEntry {
    final entries = _activeEntries;
    if (entries.isEmpty) return null;
    final pinnedId = _pinnedNextIdByDay[_selectedDayIndex];
    if (pinnedId != null) {
      for (final entry in entries) {
        if (entry.id == pinnedId) return entry;
      }
    }
    return entries.first;
  }

  bool get _isHeroPinned {
    final pinnedId = _pinnedNextIdByDay[_selectedDayIndex];
    return pinnedId != null && _heroEntry?.id == pinnedId;
  }

  // ---------------------------------------------------------------------------
  // Scroll Detent Snap
  // ---------------------------------------------------------------------------

  bool _handleScrollNotification(ScrollNotification notification) {
    if (notification is ScrollStartNotification &&
        notification.dragDetails != null) {
      _isUserScrolling.value = true;
    } else if (notification is ScrollEndNotification) {
      _isUserScrolling.value = false;
    } else if (notification is UserScrollNotification &&
        notification.direction == ScrollDirection.idle) {
      _isUserScrolling.value = false;
    }

    if (!_snapToDetent || _isSettlingSnap) return false;
    if (notification is! ScrollEndNotification) return false;
    if (!_scrollController.hasClients) return false;

    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (reduceMotion) return false;

    final offset = _scrollController.offset;
    if (offset > 6.0 && offset < _kHeroGapHeight - 6.0) {
      final target = offset >= _kHeroGapHeight * 0.45 ? _kHeroGapHeight : 0.0;
      _animateScrollTo(target);
    } else if (offset > _kHeroGapHeight + 8.0 &&
        offset < _kHeroGapHeight + _kCondenseDistance - 8.0) {
      final mid = _kHeroGapHeight + _kCondenseDistance * 0.48;
      final target = offset >= mid
          ? _kHeroGapHeight + _kCondenseDistance
          : _kHeroGapHeight;
      _animateScrollTo(target);
    }
    return false;
  }

  Future<void> _animateScrollTo(double target) async {
    if (!_scrollController.hasClients) return;
    final maxScroll = _scrollController.position.maxScrollExtent;
    final clamped = target.clamp(0.0, maxScroll);
    _isSettlingSnap = true;
    try {
      await _scrollController.animateTo(
        clamped,
        duration: const Duration(milliseconds: 440),
        curve: _SpringCurve(
          GlassSpring.snappy(duration: const Duration(milliseconds: 420)),
        ),
      );
    } finally {
      _isSettlingSnap = false;
    }
  }

  // ---------------------------------------------------------------------------
  // User Actions
  // ---------------------------------------------------------------------------

  void _selectDay(int index) {
    if (index == _selectedDayIndex) return;
    HapticFeedback.selectionClick();
    setState(() => _selectedDayIndex = index);
    _dayIndicatorSpring.animateTo(index.toDouble());
  }

  void _pinEntryAsNext(TimetableEntry entry) {
    HapticFeedback.mediumImpact();
    setState(() {
      _pinnedNextIdByDay[_selectedDayIndex] = entry.id;
    });
    GlassToast.show(
      context,
      message: 'Next up: ${entry.title} (${entry.compactRangeLabel})',
      icon: const Icon(
        CupertinoIcons.bolt_fill,
        color: Color(0xFFF8D04B),
        size: 18,
      ),
      type: GlassToastType.info,
      position: GlassToastPosition.top,
    );
  }

  void _toggleReminder(TimetableEntry entry) {
    HapticFeedback.lightImpact();
    final updated = entry.copyWith(reminded: !entry.reminded);
    setState(() {
      final list = List<TimetableEntry>.from(_activeEntries);
      final idx = list.indexWhere((e) => e.id == entry.id);
      if (idx != -1) {
        list[idx] = updated;
        _scheduleByDay[_selectedDayIndex] = list;
      }
    });
    GlassToast.show(
      context,
      message: updated.reminded
          ? 'Reminder set 15m before ${entry.title}'
          : 'Reminder muted for ${entry.title}',
      icon: Icon(
        updated.reminded
            ? CupertinoIcons.bell_fill
            : CupertinoIcons.bell_slash_fill,
        color: const Color(0xFFF5A623),
        size: 18,
      ),
      type: GlassToastType.neutral,
      position: GlassToastPosition.top,
    );
  }

  Future<void> _rescheduleEntry(TimetableEntry entry) async {
    final now = DateTime.now();
    final initial = DateTime(
      now.year,
      now.month,
      now.day,
      entry.startMinutes ~/ 60,
      entry.startMinutes % 60,
    );
    final duration = math.max(30, entry.endMinutes - entry.startMinutes);

    final picked = await showGlassDatePicker(
      context: context,
      initialDateTime: initial,
      mode: GlassDatePickerMode.time,
      style: GlassDatePickerStyle.wheel,
      minuteInterval: 5,
      title: 'Reschedule ${entry.title}',
      tintColor: entry.accentColor,
    );

    if (!mounted || picked == null) return;

    final newStart = picked.hour * 60 + picked.minute;
    final newEnd = math.min(23 * 60 + 55, newStart + duration);
    setState(() {
      final list = List<TimetableEntry>.from(_activeEntries);
      final idx = list.indexWhere((e) => e.id == entry.id);
      if (idx != -1) {
        list[idx] = entry.copyWith(
          startMinutes: newStart,
          endMinutes: newEnd,
        );
        _scheduleByDay[_selectedDayIndex] = list;
      }
    });
    GlassToast.show(
      context,
      message:
          'Moved ${entry.title} to ${_formatCompactRange(newStart, newEnd)}',
      icon: const Icon(
        CupertinoIcons.clock_fill,
        color: CupertinoColors.activeBlue,
        size: 18,
      ),
      type: GlassToastType.success,
      position: GlassToastPosition.top,
    );
  }

  void _deleteEntry(TimetableEntry entry) {
    final dayIdx = _selectedDayIndex;
    final list = List<TimetableEntry>.from(_scheduleByDay[dayIdx] ?? const []);
    final removedIndex = list.indexWhere((e) => e.id == entry.id);
    if (removedIndex == -1) return;

    HapticFeedback.mediumImpact();
    list.removeAt(removedIndex);
    setState(() {
      _scheduleByDay[dayIdx] = list;
      if (_pinnedNextIdByDay[dayIdx] == entry.id) {
        _pinnedNextIdByDay.remove(dayIdx);
      }
    });

    GlassToast.show(
      context,
      message: 'Skipped ${entry.title}',
      type: GlassToastType.warning,
      position: GlassToastPosition.top,
      action: GlassToastAction(
        label: 'Undo',
        onPressed: () {
          if (!mounted) return;
          setState(() {
            final restoreList =
                List<TimetableEntry>.from(_scheduleByDay[dayIdx] ?? const []);
            final safeIndex = removedIndex.clamp(0, restoreList.length);
            restoreList.insert(safeIndex, entry);
            _scheduleByDay[dayIdx] = restoreList;
          });
        },
      ),
    );
  }

  void _openAddClassSheet(GlassMorphAnchor anchor) {
    final day = _kWeekDays[_selectedDayIndex];
    GlassModalSheet.show<void>(
      context: context,
      morphFrom: anchor,
      initialState: GlassSheetState.half,
      halfSize: 0.62,
      detents: const {GlassSheetDetent.medium, GlassSheetDetent.large},
      suppressInteractionOnChildren: true,
      builder: (sheetContext) => _AddClassSheetContent(
        dayLabel: '${day.weekday} ${day.dayNumber}',
        onClose: () => Navigator.of(sheetContext).pop(),
        onSubmit: ({
          required String title,
          required String room,
          required DateTime startTime,
          required Color accentColor,
          required bool remind,
        }) {
          final startMins = startTime.hour * 60 + startTime.minute;
          final newEntry = TimetableEntry(
            id: 'custom-${_nextEntrySerial++}',
            title: title,
            code: 'UE26LG${_nextEntrySerial}A',
            startMinutes: startMins,
            endMinutes: math.min(23 * 60 + 45, startMins + 75),
            room: room,
            instructor: 'You · Custom Session',
            accentColor: accentColor,
            notes: 'Added live via GlassMorphTrigger modal sheet.',
            reminded: remind,
          );
          setState(() {
            final list = List<TimetableEntry>.from(_activeEntries)
              ..add(newEntry)
              ..sort((a, b) => a.startMinutes.compareTo(b.startMinutes));
            _scheduleByDay[_selectedDayIndex] = list;
          });
          Navigator.of(sheetContext).pop();
          GlassToast.show(
            context,
            message: 'Added $title to ${day.weekday}',
            type: GlassToastType.success,
            position: GlassToastPosition.top,
          );
        },
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Build
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final topPadding = media.padding.top;
    final bottomPadding = media.padding.bottom;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final topSlabHeight = topPadding + _kExpandedHeaderBodyHeight;
    final condensedHeaderHeight = topPadding + _kCondensedHeaderBodyHeight;

    final isDarkSurface = widget.surfaceMode.isDark;
    final isClearGlass = widget.surfaceMode == TimetableSurfaceMode.glassClear;
    final isEditorial =
        widget.surfaceMode == TimetableSurfaceMode.editorialMatte;
    final primaryInk =
        isDarkSurface ? CupertinoColors.white : const Color(0xFF18181A);
    final secondaryInk =
        isDarkSurface ? const Color(0xFFB6BDD0) : const Color(0xFF8A8E99);
    final dividerColor = isDarkSurface
        ? CupertinoColors.white.withValues(alpha: isClearGlass ? 0.14 : 0.11)
        : const Color(0xFFEBECEF);

    final hero = _heroEntry;
    final entries = _activeEntries;
    final preset = _kBackdropPresets[_backdropIndex];

    return CupertinoPageScaffold(
      backgroundColor: isEditorial
          ? const Color(0xFF18181A)
          : (isDarkSurface ? preset.darkBase.first : preset.lightBase.first),
      child: Stack(
        fit: StackFit.expand,
        children: [
          // -----------------------------------------------------------------
          // LAYER 0: Luminous Optical Backdrop + "Next upcoming class" Hero
          // Lives BEHIND Layer 1 so the real GPU Liquid Glass bevels and
          // snapping liquid bridge genuinely refract, bend, and disperse the
          // aurora ribbons and golden "Product Design" pill!
          // -----------------------------------------------------------------
          Positioned.fill(
            child: _AmbientBackdrop(
              surfaceMode: widget.surfaceMode,
              preset: preset,
              animation: _ambientController,
              reduceMotion: reduceMotion,
            ),
          ),
          Positioned(
            top: topSlabHeight,
            left: 0,
            right: 0,
            height: _kHeroGapHeight,
            child: ValueListenableBuilder<double>(
              valueListenable: _mergeScrollOffset,
              builder: (context, offset, _) {
                final progress = (offset / _kHeroGapHeight).clamp(0.0, 1.0);
                final overscroll = (-offset).clamp(0.0, 48.0);
                return _HeroUpcomingBanner(
                  entry: hero,
                  isPinned: _isHeroPinned,
                  mergeProgress: progress,
                  overscroll: overscroll,
                  surfaceMode: widget.surfaceMode,
                  reduceMotion: reduceMotion,
                );
              },
            ),
          ),

          // -----------------------------------------------------------------
          // LAYER 1: Real GPU iOS 27 Liquid Glass Scroll-Merge Surface
          // In Dark, Clear, and Light modes on Impeller: renders directly via
          // AdaptiveLiquidGlassLayer + AdaptiveGlass.grouped + 2x
          // AdaptiveGlass.cutout (GPU SDF smooth subtraction in sdf.glsl).
          // Listens to _mergeScrollOffset (clamped to [-56, 144]) so Stage 2
          // schedule scrolling triggers ZERO glass layer rebuilds.
          // -----------------------------------------------------------------
          Positioned.fill(
            child: IgnorePointer(
              child: ValueListenableBuilder<double>(
                valueListenable: _mergeScrollOffset,
                builder: (context, offset, _) {
                  return _LiquidMergePlatter(
                    scrollOffset: offset,
                    topSlabHeight: topSlabHeight,
                    heroGapHeight: _kHeroGapHeight,
                    baseRadius: _kBaseCornerRadius,
                    viscosity: _viscosity,
                    reduceMotion: reduceMotion,
                    surfaceMode: widget.surfaceMode,
                  );
                },
              ),
            ),
          ),

          // -----------------------------------------------------------------
          // LAYER 2A: Scrollable Timetable Sheet (Swipe Actions + Context Menu)
          // Extended full-screen (top: 0) so once the slabs merge and the week
          // strip condenses, timetable rows glide right behind the top nav bar
          // — melting into the iOS 27 ProgressiveBlur and refracting live
          // through the floating `<` and `✨` Liquid Glass buttons.
          // -----------------------------------------------------------------
          Positioned.fill(
            child: ValueListenableBuilder<double>(
              valueListenable: _mergeScrollOffset,
              builder: (context, offset, child) {
                final clamped = offset.clamp(0.0, _kHeroGapHeight);
                final progress = clamped / _kHeroGapHeight;
                final overscroll = (-offset).clamp(0.0, 56.0);
                // While the slabs are split (0..144 pt), clip rows cleanly to
                // the rising lower slab's rounded superellipse top edge so
                // swipe gestures never spill into the hero window. Once merged
                // (progress >= 1.0), release the clip to 0.0 so rows scroll
                // seamlessly behind the translucent iOS 27 top app bar.
                final topClip = progress >= 1.0
                    ? 0.0
                    : condensedHeaderHeight +
                        _kCondenseDistance +
                        (_kHeroGapHeight - clamped) +
                        overscroll * 0.45;
                final edgeRadius = _kBaseCornerRadius *
                    (1.0 - _smoothstep(0.80, 1.0, progress));

                return ClipPath(
                  clipper: _DynamicSheetClipper(
                    topOffset: topClip,
                    topRadius: edgeRadius,
                  ),
                  child: child,
                );
              },
              child: GlassSwipeActionScope(
                child: NotificationListener<ScrollNotification>(
                  onNotification: _handleScrollNotification,
                  child: CustomScrollView(
                    controller: _scrollController,
                    physics: const BouncingScrollPhysics(
                      parent: AlwaysScrollableScrollPhysics(),
                    ),
                    slivers: [
                      // Combined spacer = condensedHeader + condenseDelta (84)
                      // + heroGap (144) so Product Design sits at
                      // expandedHeader + 144 at rest, reaches expandedHeader at
                      // offset=144 (merged), reaches condensedHeader at
                      // offset=228, and then glides smoothly behind the
                      // progressive-blur iOS 27 app bar.
                      SliverToBoxAdapter(
                        child: GestureDetector(
                          behavior: HitTestBehavior.translucent,
                          onTap: () {
                            if (hero != null && _mergeScrollOffset.value < 40) {
                              _animateScrollTo(_kHeroGapHeight);
                            }
                          },
                          child: SizedBox(
                            height: condensedHeaderHeight +
                                _kCondenseDistance +
                                _kHeroGapHeight,
                          ),
                        ),
                      ),
                      SliverPadding(
                        padding: EdgeInsets.only(
                          top: 12,
                          bottom: bottomPadding + 160,
                        ),
                        sliver: entries.isEmpty
                            ? SliverToBoxAdapter(
                                child: _EmptyDayState(
                                  primaryInk: primaryInk,
                                  secondaryInk: secondaryInk,
                                ),
                              )
                            : SliverList.builder(
                                itemCount: entries.length,
                                itemBuilder: (context, index) {
                                  final entry = entries[index];
                                  final showDivider = index > 0 &&
                                      entry.breakLabelBefore == null;
                                  return _TimetableEntryRow(
                                    key: ValueKey(entry.id),
                                    entry: entry,
                                    isPinned:
                                        _pinnedNextIdByDay[_selectedDayIndex] ==
                                            entry.id,
                                    showTopHairline: showDivider,
                                    primaryInk: primaryInk,
                                    secondaryInk: secondaryInk,
                                    dividerColor: dividerColor,
                                    isDarkSurface: isDarkSurface,
                                    onPinNext: () => _pinEntryAsNext(entry),
                                    onToggleRemind: () =>
                                        _toggleReminder(entry),
                                    onReschedule: () => _rescheduleEntry(entry),
                                    onDelete: () => _deleteEntry(entry),
                                  );
                                },
                              ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // Real iOS 27 progressive scroll-under blur behind the status bar &
          // top nav chrome: completely dormant (0 GPU cost) until rows glide
          // behind the condensed header, then graduates smoothly from razor
          // sharp below the bar to silky frosted mist under the status bar —
          // zero hard cutoff and zero opaque Material dark band.
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: condensedHeaderHeight + 28,
            child: IgnorePointer(
              child: ValueListenableBuilder<double>(
                valueListenable: _scrollUnderProgress,
                builder: (context, scrollUnderT, _) {
                  if (scrollUnderT <= 0.01) return const SizedBox.shrink();

                  if (isEditorial) {
                    return Opacity(
                      opacity: scrollUnderT,
                      child: const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            stops: [0.0, 0.72, 1.0],
                            colors: [
                              Color(0xFAFFFFFF),
                              Color(0xE0FFFFFF),
                              Color(0x00FFFFFF),
                            ],
                          ),
                        ),
                      ),
                    );
                  }

                  final veilColor = isDarkSurface
                      ? preset.darkBase.first
                      : CupertinoColors.white;
                  final topVeilAlpha =
                      (isClearGlass ? 0.16 : (isDarkSurface ? 0.22 : 0.30)) *
                          scrollUnderT;
                  final midVeilAlpha = topVeilAlpha * 0.38;

                  return Stack(
                    fit: StackFit.expand,
                    children: [
                      ProgressiveBlur(
                        maxSigma: 22.0 * scrollUnderT,
                        falloff: 1.5,
                        direction: ProgressiveBlurDirection.topToBottom,
                        backdropKey: _edgeBlurBackdropKey,
                      ),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            stops: const [0.0, 0.62, 1.0],
                            colors: [
                              veilColor.withValues(alpha: topVeilAlpha),
                              veilColor.withValues(alpha: midVeilAlpha),
                              veilColor.withValues(alpha: 0.0),
                            ],
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),

          // -----------------------------------------------------------------
          // LAYER 2B: Pinned Top Nav Bar + Condensing Spring Week Strip
          // Split into two Positioned hosts so when the week strip squashes
          // upward into the nav bar (scroll 144..228 pt), IgnorePointer lets
          // taps/swipes pass directly to timetable rows occupying that band!
          // -----------------------------------------------------------------
          Positioned(
            top: condensedHeaderHeight,
            left: 0,
            right: 0,
            height: _kCondenseDistance,
            child: ValueListenableBuilder<double>(
              valueListenable: _condenseProgress,
              builder: (context, condenseT, _) {
                final stripOpacity =
                    (1.0 - _smoothstep(0.08, 0.78, condenseT)).clamp(0.0, 1.0);
                final stripScaleY = reduceMotion
                    ? 1.0
                    : ui.lerpDouble(
                        1.0,
                        0.50,
                        _smoothstep(0.0, 0.92, condenseT),
                      )!;
                final stripScaleX = reduceMotion
                    ? 1.0
                    : ui.lerpDouble(
                        1.0,
                        0.90,
                        _smoothstep(0.0, 0.92, condenseT),
                      )!;
                final stripTranslateY = reduceMotion
                    ? 0.0
                    : -36.0 * _smoothstep(0.0, 0.95, condenseT);
                final stripBlur = reduceMotion
                    ? 0.0
                    : 10.0 * _smoothstep(0.10, 0.85, condenseT);

                Widget weekStrip = Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
                  child: _WeekCalendarStrip(
                    selectedIndex: _selectedDayIndex,
                    springController: _dayIndicatorSpring,
                    primaryInk: primaryInk,
                    secondaryInk: secondaryInk,
                    isDarkSurface: isDarkSurface,
                    onSelectDay: _selectDay,
                  ),
                );

                if (stripBlur > 0.2 && stripOpacity > 0.01) {
                  weekStrip = ImageFiltered(
                    imageFilter: ui.ImageFilter.blur(
                      sigmaX: stripBlur,
                      sigmaY: stripBlur,
                    ),
                    child: weekStrip,
                  );
                }

                return IgnorePointer(
                  ignoring: stripOpacity < 0.25,
                  child: Opacity(
                    opacity: stripOpacity,
                    child: Transform.translate(
                      offset: Offset(0, stripTranslateY),
                      child: Transform(
                        alignment: Alignment.topCenter,
                        transform: Matrix4.diagonal3Values(
                          stripScaleX,
                          stripScaleY,
                          1.0,
                        ),
                        child: weekStrip,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: condensedHeaderHeight,
            child: ValueListenableBuilder<double>(
              valueListenable: _condenseProgress,
              builder: (context, condenseT, _) {
                return Padding(
                  padding: EdgeInsets.fromLTRB(20, topPadding + 6, 20, 6),
                  child: _TopNavRow(
                    primaryInk: primaryInk,
                    isDarkSurface: isDarkSurface,
                    surfaceMode: widget.surfaceMode,
                    backdropIndex: _backdropIndex,
                    viscosity: _viscosity,
                    snapToDetent: _snapToDetent,
                    scrollOffsetListenable: _mergeScrollOffset,
                    heroGapHeight: _kHeroGapHeight,
                    selectedDay: _kWeekDays[_selectedDayIndex],
                    condenseProgress: condenseT,
                    onBackOrSplit: () {
                      final currentOffset = _scrollController.hasClients
                          ? _scrollController.offset
                          : 0.0;
                      if (currentOffset > 12) {
                        _animateScrollTo(0.0);
                      } else if (Navigator.of(context).canPop()) {
                        Navigator.of(context).pop();
                      } else {
                        _animateScrollTo(_kHeroGapHeight);
                      }
                    },
                    onExpandCalendar: () => _animateScrollTo(_kHeroGapHeight),
                    onSurfaceModeChanged: widget.onSurfaceModeChanged,
                    onBackdropChanged: (idx) =>
                        setState(() => _backdropIndex = idx),
                    onViscosityChanged: (val) =>
                        setState(() => _viscosity = val),
                    onSnapToDetentChanged: (val) =>
                        setState(() => _snapToDetent = val),
                  ),
                );
              },
            ),
          ),

          // -----------------------------------------------------------------
          // LAYER 3: Floating Chrome — Liquid-Morphing "+ New Class" Capsule
          // Floats directly over crisp scrolling rows with a whisper-light
          // progressive blur at the home-indicator edge (sharing the top
          // BackdropKey for a single Impeller backdrop pass) instead of a
          // heavy dark Material scrim, so content visibly refracts through
          // the floating Liquid Glass capsule.
          // -----------------------------------------------------------------
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: bottomPadding + 72,
            child: IgnorePointer(
              child: isEditorial
                  ? const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          stops: [0.0, 0.55, 1.0],
                          colors: [
                            Color(0x00FFFFFF),
                            Color(0xDCFFFFFF),
                            Color(0xFFFFFFFF),
                          ],
                        ),
                      ),
                    )
                  : Stack(
                      fit: StackFit.expand,
                      children: [
                        ProgressiveBlur(
                          maxSigma: 12.0,
                          falloff: 2.0,
                          direction: ProgressiveBlurDirection.bottomToTop,
                          backdropKey: _edgeBlurBackdropKey,
                        ),
                        DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              stops: const [0.0, 0.58, 1.0],
                              colors: isDarkSurface
                                  ? [
                                      preset.darkBase.last
                                          .withValues(alpha: 0.0),
                                      preset.darkBase.last.withValues(
                                        alpha: isClearGlass ? 0.08 : 0.14,
                                      ),
                                      preset.darkBase.last.withValues(
                                        alpha: isClearGlass ? 0.22 : 0.34,
                                      ),
                                    ]
                                  : [
                                      CupertinoColors.white
                                          .withValues(alpha: 0.0),
                                      CupertinoColors.white
                                          .withValues(alpha: 0.14),
                                      CupertinoColors.white
                                          .withValues(alpha: 0.36),
                                    ],
                            ),
                          ),
                        ),
                      ],
                    ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: bottomPadding + 12,
            child: Center(
              child: ValueListenableBuilder<bool>(
                valueListenable: _isUserScrolling,
                builder: (context, scrolling, child) => GlassMaterialize(
                  visible: !scrolling,
                  alignment: Alignment.bottomCenter,
                  child: child!,
                ),
                child: GlassMorphTrigger(
                  builder: (context, anchor) => GlassButton.custom(
                    width: 162,
                    height: 44,
                    useOwnLayer: true,
                    quality: GlassQuality.premium,
                    style: isEditorial
                        ? GlassButtonStyle.prominent
                        : GlassButtonStyle.filled,
                    tintColor: isEditorial ? const Color(0xFF18181A) : null,
                    shape: const LiquidRoundedSuperellipse(borderRadius: 22),
                    onTap: () => _openAddClassSheet(anchor),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          CupertinoIcons.add,
                          size: 17,
                          color:
                              isEditorial ? CupertinoColors.white : primaryInk,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'New Class',
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                            letterSpacing: -0.2,
                            color: isEditorial
                                ? CupertinoColors.white
                                : primaryInk,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// Layer 0: Ambient Backdrop & Hero "Next upcoming class" Window
// =============================================================================

class _AmbientBackdrop extends StatelessWidget {
  const _AmbientBackdrop({
    required this.surfaceMode,
    required this.preset,
    required this.animation,
    required this.reduceMotion,
  });

  final TimetableSurfaceMode surfaceMode;
  final _BackdropPreset preset;
  final Animation<double> animation;
  final bool reduceMotion;

  @override
  Widget build(BuildContext context) {
    if (surfaceMode == TimetableSurfaceMode.editorialMatte) {
      return const ColoredBox(color: Color(0xFF18181A));
    }

    final isDark = surfaceMode.isDark;
    final baseColors = isDark ? preset.darkBase : preset.lightBase;
    final orbColors = isDark ? preset.darkOrbs : preset.lightOrbs;
    final photoAsset = isDark ? preset.darkAsset : preset.lightAsset;

    if (photoAsset != null) {
      return AnimatedBuilder(
        animation: animation,
        builder: (context, child) {
          final phase = reduceMotion ? 0.0 : animation.value * 2.0 * math.pi;
          final dx = reduceMotion ? 0.0 : math.sin(phase) * 7.0;
          final dy = reduceMotion ? 0.0 : math.cos(phase * 0.7) * 5.0;
          return Transform.translate(
            offset: Offset(dx, dy),
            child: Transform.scale(scale: 1.08, child: child),
          );
        },
        child: Image.asset(
          photoAsset,
          key: ValueKey(photoAsset),
          fit: BoxFit.cover,
          width: double.infinity,
          height: double.infinity,
          errorBuilder: (_, __, ___) => CustomPaint(
            painter: _AuroraPainter(
              baseColors: baseColors,
              orbColors: orbColors,
              phase: 0.0,
              isDark: isDark,
            ),
          ),
        ),
      );
    }

    return AnimatedBuilder(
      animation: animation,
      builder: (context, _) {
        final phase = reduceMotion ? 0.0 : animation.value * 2.0 * math.pi;
        return CustomPaint(
          painter: _AuroraPainter(
            baseColors: baseColors,
            orbColors: orbColors,
            phase: phase,
            isDark: isDark,
          ),
        );
      },
    );
  }
}

class _AuroraPainter extends CustomPainter {
  const _AuroraPainter({
    required this.baseColors,
    required this.orbColors,
    required this.phase,
    required this.isDark,
  });

  final List<Color> baseColors;
  final List<Color> orbColors;
  final double phase;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final bgPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: baseColors,
      ).createShader(rect);
    canvas.drawRect(rect, bgPaint);

    void paintOrb(Offset center, double radius, Color color, double alpha) {
      final paint = Paint()
        ..shader = RadialGradient(
          colors: [
            color.withValues(alpha: alpha),
            color.withValues(alpha: alpha * 0.38),
            color.withValues(alpha: 0.0),
          ],
          stops: const [0.0, 0.5, 1.0],
        ).createShader(Rect.fromCircle(center: center, radius: radius));
      canvas.drawCircle(center, radius, paint);
    }

    final alpha = isDark ? 0.68 : 0.52;
    paintOrb(
      Offset(
        size.width * (0.16 + 0.12 * math.sin(phase)),
        size.height * (0.18 + 0.06 * math.cos(phase)),
      ),
      size.width * 0.78,
      orbColors[0],
      alpha,
    );
    paintOrb(
      Offset(
        size.width * (0.86 + 0.08 * math.cos(phase * 0.8)),
        size.height * (0.32 + 0.08 * math.sin(phase * 0.9)),
      ),
      size.width * 0.68,
      orbColors[1],
      alpha * 0.95,
    );
    paintOrb(
      Offset(
        size.width * (0.48 + 0.14 * math.sin(phase * 0.7 + 1.4)),
        size.height * (0.76 + 0.07 * math.cos(phase * 0.6)),
      ),
      size.width * 0.82,
      orbColors[2],
      alpha * 0.9,
    );

    // Subtle crisp optical reference arcs & diagonal luminance ribbons behind
    // the glass so real Snell's-law refraction and prismatic dispersion visibly
    // bend light across every curved bevel and the snapping liquid bridge.
    final arcPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..isAntiAlias = true;
    for (var i = 0; i < 4; i++) {
      final drift = math.sin(phase * 0.5 + i * 1.1) * 14.0;
      final cy = size.height * (0.24 + i * 0.16) + drift;
      arcPaint.shader = LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: [
          orbColors[i % orbColors.length].withValues(alpha: 0.0),
          (isDark ? CupertinoColors.white : orbColors[i % orbColors.length])
              .withValues(alpha: isDark ? 0.18 : 0.22),
          orbColors[(i + 1) % orbColors.length]
              .withValues(alpha: isDark ? 0.28 : 0.26),
          orbColors[i % orbColors.length].withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromLTWH(0, cy - 40, size.width, 80));
      final path = Path()
        ..moveTo(-20, cy + 28)
        ..quadraticBezierTo(
          size.width * 0.5,
          cy - 34 + drift * 0.4,
          size.width + 20,
          cy + 20,
        );
      canvas.drawPath(path, arcPaint);
    }
  }

  @override
  bool shouldRepaint(_AuroraPainter oldDelegate) {
    return oldDelegate.phase != phase ||
        oldDelegate.isDark != isDark ||
        oldDelegate.baseColors != baseColors ||
        oldDelegate.orbColors != orbColors;
  }
}

class _HeroUpcomingBanner extends StatelessWidget {
  const _HeroUpcomingBanner({
    required this.entry,
    required this.isPinned,
    required this.mergeProgress,
    required this.overscroll,
    required this.surfaceMode,
    required this.reduceMotion,
  });

  final TimetableEntry? entry;
  final bool isPinned;
  final double mergeProgress;
  final double overscroll;
  final TimetableSurfaceMode surfaceMode;
  final bool reduceMotion;

  @override
  Widget build(BuildContext context) {
    // In Glass modes, keep the hero headline and golden "Product Design" pill
    // vivid right into the liquid merge (p ~ 0.52..0.82) so the real GPU Liquid
    // Glass bridge and beveled rims genuinely refract and disperse the badge!
    // In Matte mode, dissolve earlier to match the opaque editorial clip.
    final isGlass = surfaceMode.isGlass;
    final meltT = isGlass
        ? _smoothstep(0.38, 0.80, mergeProgress)
        : _smoothstep(0.05, 0.42, mergeProgress);
    final opacity = (1.0 -
            (isGlass
                ? _smoothstep(0.46, 0.82, mergeProgress)
                : _smoothstep(0.14, 0.45, mergeProgress)))
        .clamp(0.0, 1.0);
    if (opacity <= 0.005) return const SizedBox.shrink();

    final blurSigma = reduceMotion ? 0.0 : (isGlass ? 8.0 : 18.0) * meltT;
    final scale = reduceMotion ? 1.0 : (1.0 - 0.05 * meltT);
    final shiftY = reduceMotion ? 0.0 : (-10.0 * meltT + overscroll * 0.18);

    final isLightGlass = surfaceMode == TimetableSurfaceMode.glassLight;
    final titleColor =
        isLightGlass ? const Color(0xFF18181A) : CupertinoColors.white;
    final metaChipBg = isLightGlass
        ? const Color(0xFF18181A).withValues(alpha: 0.10)
        : const Color(0xFF363638).withValues(
            alpha:
                surfaceMode == TimetableSurfaceMode.editorialMatte ? 1.0 : 0.78,
          );
    final metaChipInk =
        isLightGlass ? const Color(0xFF18181A) : CupertinoColors.white;

    Widget content = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 22),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Next upcoming class',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.5,
                    color: titleColor,
                  ),
                ),
              ),
              if (isPinned)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8D04B).withValues(alpha: 0.22),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: const Color(0xFFF8D04B).withValues(alpha: 0.55),
                      width: 0.8,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        CupertinoIcons.bolt_fill,
                        size: 11,
                        color: Color(0xFFF8D04B),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'PINNED',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.7,
                          color: isLightGlass
                              ? const Color(0xFF8C6400)
                              : const Color(0xFFF8D04B),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (entry != null)
            Row(
              children: [
                Flexible(
                  child: _HeroPill(
                    label: entry!.title,
                    background: const Color(0xFFF8D04B),
                    foreground: const Color(0xFF18181A),
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 9),
                _HeroPill(
                  label: entry!.compactRangeLabel,
                  background: metaChipBg,
                  foreground: metaChipInk,
                ),
                const SizedBox(width: 9),
                _HeroPill(
                  label: entry!.room,
                  background: metaChipBg,
                  foreground: metaChipInk,
                ),
              ],
            )
          else
            Text(
              'All clear for today — tap + to add a session',
              style: TextStyle(
                fontSize: 14,
                color: titleColor.withValues(alpha: 0.65),
              ),
            ),
        ],
      ),
    );

    if (blurSigma > 0.15) {
      content = ImageFiltered(
        imageFilter: ui.ImageFilter.blur(
          sigmaX: blurSigma,
          sigmaY: blurSigma,
        ),
        child: content,
      );
    }

    return Transform.translate(
      offset: Offset(0, shiftY),
      child: Transform.scale(
        scale: scale,
        child: Opacity(opacity: opacity, child: content),
      ),
    );
  }
}

class _HeroPill extends StatelessWidget {
  const _HeroPill({
    required this.label,
    required this.background,
    required this.foreground,
    this.fontWeight = FontWeight.w500,
  });

  final String label;
  final Color background;
  final Color foreground;
  final FontWeight fontWeight;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
      decoration: ShapeDecoration(
        color: background,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(11),
        ),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 15,
          fontWeight: fontWeight,
          letterSpacing: -0.2,
          color: foreground,
        ),
      ),
    );
  }
}

// =============================================================================
// Layer 1: Analytical C² Implicit-Contour Vector Liquid Merge Engine
// =============================================================================

/// Exact closed-form smooth-union SDF contour extractor for the liquid scroll
/// merge surface.
///
/// Evaluates a single continuous C² implicit field
/// `F(x, u) = sminCubic(dTop(x, u), dBot(x, u), k)` in local mirror coordinates
/// and traces its exact `F = 0` iso-contour directly into native quadratic-
/// Bezier vector [Path]s (using Chebyshev-clustered sampling around both the
/// outer 38 pt corner arcs and the parabolic teardrop apex):
///
///  * **100% vector-crisp at any DPI**: rendered directly by Impeller/Skia's
///    hardware curve rasterizer — zero `ImageFilter.blur` render-target
///    downsampling, zero 8-bit `ColorFilter.matrix` quantization jaggies, and
///    zero blur/sharpness trade-off.
///  * **Zero `saveLayer` overhead in Editorial mode**: a single `canvas.drawPath`
///    call at 120 Hz.
///  * **Uniform 1.15 pt directional Fresnel rim in Glass modes**: strokes the
///    exact open edge [rimPath] without thickening at teardrop tips or bleeding
///    along vertical screen bezels.
class _LiquidMergeGeometry {
  const _LiquidMergeGeometry({
    required this.surfacePath,
    required this.rimPath,
    required this.rimFade,
    required this.isFullyMerged,
  });

  final Path surfacePath;
  final Path rimPath;
  final double rimFade;
  final bool isFullyMerged;

  static const int _kSamples = 64;

  static void _appendSmoothContour(
    Path path,
    List<Offset> points, {
    bool moveToFirst = false,
  }) {
    if (points.isEmpty) return;
    final first = points.first;
    if (moveToFirst) {
      path.moveTo(first.dx, first.dy);
    } else {
      path.lineTo(first.dx, first.dy);
    }
    if (points.length == 1) return;
    if (points.length == 2) {
      path.lineTo(points[1].dx, points[1].dy);
      return;
    }

    final firstMid = Offset(
      (points[0].dx + points[1].dx) * 0.5,
      (points[0].dy + points[1].dy) * 0.5,
    );
    path.lineTo(firstMid.dx, firstMid.dy);
    for (int i = 1; i < points.length - 1; i++) {
      final p = points[i];
      final next = points[i + 1];
      path.quadraticBezierTo(
        p.dx,
        p.dy,
        (p.dx + next.dx) * 0.5,
        (p.dy + next.dy) * 0.5,
      );
    }
    final last = points.last;
    path.lineTo(last.dx, last.dy);
  }

  static _LiquidMergeGeometry _buildSplitRRects({
    required double w,
    required double h,
    required double yTop,
    required double yBot,
    required double r,
  }) {
    const double bleed = 12.0;
    final rr = r.clamp(0.0, w * 0.45);
    final topRRect = RRect.fromRectAndCorners(
      Rect.fromLTRB(0, -bleed, w, yTop),
      bottomLeft: Radius.circular(rr),
      bottomRight: Radius.circular(rr),
    );
    final botRRect = RRect.fromRectAndCorners(
      Rect.fromLTRB(0, yBot, w, h + bleed),
      topLeft: Radius.circular(rr),
      topRight: Radius.circular(rr),
    );

    final surfacePath = Path()
      ..addRRect(topRRect)
      ..addRRect(botRRect);

    final rimPath = Path()
      ..moveTo(0, yTop - rr)
      ..arcToPoint(
        Offset(rr, yTop),
        radius: Radius.circular(rr),
        clockwise: false,
      )
      ..lineTo(w - rr, yTop)
      ..arcToPoint(
        Offset(w, yTop - rr),
        radius: Radius.circular(rr),
        clockwise: false,
      )
      ..moveTo(0, yBot + rr)
      ..arcToPoint(
        Offset(rr, yBot),
        radius: Radius.circular(rr),
        clockwise: true,
      )
      ..lineTo(w - rr, yBot)
      ..arcToPoint(
        Offset(w, yBot + rr),
        radius: Radius.circular(rr),
        clockwise: true,
      );

    return _LiquidMergeGeometry(
      surfacePath: surfacePath,
      rimPath: rimPath,
      rimFade: 1.0,
      isFullyMerged: false,
    );
  }

  static _LiquidMergeGeometry build({
    required Size size,
    required double topSlabHeight,
    required double heroGapHeight,
    required double baseRadius,
    required double scrollOffset,
    required double viscosity,
    required bool reduceMotion,
  }) {
    final w = size.width;
    final h = size.height;
    final halfW = w * 0.5;
    final clamped = scrollOffset.clamp(0.0, heroGapHeight);
    final p = clamped / heroGapHeight;
    final overscroll = (-scrollOffset).clamp(0.0, 56.0);

    if (p >= 0.997) {
      return _LiquidMergeGeometry(
        surfacePath: Path()..addRect(Offset.zero & size),
        rimPath: Path(),
        rimFade: 0.0,
        isFullyMerged: true,
      );
    }

    final yTop = topSlabHeight;
    final overlap = 10.0 * _smoothstep(0.86, 1.0, p);
    final yBot =
        topSlabHeight + heroGapHeight - clamped + overscroll * 0.45 - overlap;
    final yMid = (yTop + yBot) * 0.5;
    final halfGap = (yBot - yTop) * 0.5;
    final r = (baseRadius * (1.0 - _smoothstep(0.78, 0.98, p)))
        .clamp(0.0, halfW * 0.45);

    if (reduceMotion || p <= 0.002) {
      return _buildSplitRRects(
        w: w,
        h: h,
        yTop: yTop,
        yBot: yBot,
        r: r,
      );
    }

    // 2D capillary smooth-union parameters:
    //  * kV: gentle vertical smooth-union between the two opposing 38 pt cards
    //    keeping symmetry C² across yMid as the gap narrows.
    //  * kH: horizontal capillary fillet radius that pulls the opposing card
    //    centers into broad pre-contact domes (p ~ 0.35..0.56), snaps cleanly
    //    at p ~ 0.57, and rounds the bridge shoulders into sleek horizontal
    //    teardrops (p ~ 0.64..0.80) and soft bezel dimples (p ~ 0.85..0.94).
    //  * dCut(x) = sqrt((halfW - x)^2 + eps^2) - effectiveReach: single C∞
    //    quadratic progression (zero piecewise kinks across the entire scroll).
    final kRamp = _smoothstep(0.0, 0.14, p);
    final dimpleSoften = _smoothstep(0.76, 0.94, p);
    final kV =
        ((30.0 + 28.0 * dimpleSoften) * viscosity * kRamp).clamp(0.0, 78.0);
    final kH = (74.0 * viscosity * kRamp).clamp(0.0, 114.0);
    const double centerEps = 52.0;

    final startReach = centerEps - kH - 14.0;
    final maxReach = math.sqrt(halfW * halfW + centerEps * centerEps) + 22.0;
    final tReach = ((p - 0.04) / 0.89).clamp(0.0, 1.0);
    final viscosityShift = (viscosity - 1.0) * 16.0 * (1.0 - tReach) * tReach;
    final effectiveReach =
        ui.lerpDouble(startReach, maxReach, tReach * tReach)! + viscosityShift;

    // Exact 2D signed distance to the upper 38 pt-cornered card in local mirror
    // coordinates (x in [0, halfW], u = yMid - y; u > 0 moves up into top card).
    double dTop(double x, double u) {
      final qx = r - x;
      final qu = (halfGap + r) - u;
      if (qx > 0.0 && qu > 0.0) {
        return math.sqrt(qx * qx + qu * qu) - r;
      }
      return math.max(qx, qu) - r;
    }

    double sminCubic(double a, double b, double k) {
      if (k <= 0.0001) return math.min(a, b);
      final hVal = math.max(k - (a - b).abs(), 0.0) / k;
      return math.min(a, b) - hVal * hVal * hVal * k * (1.0 / 6.0);
    }

    // Full 2D capillary implicit scalar field:
    // F(x, u) <= 0 inside the unified liquid surface; F(x, u) > 0 in the dark
    // gap / teardrop pockets.
    double field(double x, double u) {
      final fCards = sminCubic(dTop(x, u), dTop(x, -u), kV);
      final dx = halfW - x;
      final dCut = math.sqrt(dx * dx + centerEps * centerEps) - effectiveReach;
      return sminCubic(fCards, dCut, kH);
    }

    // Solves the unique monotone root u >= 0 where field(x, u) == 0.
    double solveU(double x) {
      if (x <= 1e-6) {
        final uCap = math.max(0.0, halfGap + r);
        if (uCap <= 0.0 || field(0.0, 0.0) <= 0.0) return 0.0;
        if (field(0.0, uCap) >= 0.0) return uCap;
        var lo = 0.0;
        var hi = uCap;
        for (int iter = 0; iter < 18; iter++) {
          final mid = (lo + hi) * 0.5;
          if (field(0.0, mid) > 0.0) {
            lo = mid;
          } else {
            hi = mid;
          }
        }
        return (lo + hi) * 0.5;
      }

      if (field(x, 0.0) <= 0.0) return 0.0;
      var lo = 0.0;
      var hi = math.max(0.0, halfGap + r) + 2.0;
      for (int iter = 0; iter < 18; iter++) {
        final mid = (lo + hi) * 0.5;
        if (field(x, mid) > 0.0) {
          lo = mid;
        } else {
          hi = mid;
        }
      }
      return (lo + hi) * 0.5;
    }

    const double bleed = 12.0;
    final centerField = field(halfW, 0.0);

    // -----------------------------------------------------------------------
    // Topology A: Separated cards with smooth opposing center menisci
    // -----------------------------------------------------------------------
    if (centerField > 0.0) {
      final halfXs = List<double>.filled(_kSamples + 1, 0.0);
      final halfUs = List<double>.filled(_kSamples + 1, 0.0);
      for (int i = 0; i <= _kSamples; i++) {
        final s = i / _kSamples;
        final x = halfW * 0.5 * (1.0 - math.cos(math.pi * s));
        halfXs[i] = x;
        halfUs[i] = solveU(x);
      }

      final topEdge = <Offset>[
        for (int i = 0; i <= _kSamples; i++)
          Offset(halfXs[i], yMid - halfUs[i]),
        for (int i = _kSamples - 1; i >= 0; i--)
          Offset(w - halfXs[i], yMid - halfUs[i]),
      ];
      final botEdge = <Offset>[
        for (int i = 0; i <= _kSamples; i++)
          Offset(halfXs[i], yMid + halfUs[i]),
        for (int i = _kSamples - 1; i >= 0; i--)
          Offset(w - halfXs[i], yMid + halfUs[i]),
      ];

      final uWall = halfUs[0];
      final surfacePath = Path()
        ..moveTo(-bleed, -bleed)
        ..lineTo(-bleed, yMid - uWall);
      _appendSmoothContour(surfacePath, topEdge);
      surfacePath
        ..lineTo(w + bleed, yMid - uWall)
        ..lineTo(w + bleed, -bleed)
        ..close();

      surfacePath
        ..moveTo(-bleed, h + bleed)
        ..lineTo(-bleed, yMid + uWall);
      _appendSmoothContour(surfacePath, botEdge);
      surfacePath
        ..lineTo(w + bleed, yMid + uWall)
        ..lineTo(w + bleed, h + bleed)
        ..close();

      final rimPath = Path();
      _appendSmoothContour(rimPath, topEdge, moveToFirst: true);
      _appendSmoothContour(rimPath, botEdge, moveToFirst: true);

      return _LiquidMergeGeometry(
        surfacePath: surfacePath,
        rimPath: rimPath,
        rimFade: 1.0,
        isFullyMerged: false,
      );
    }

    // -----------------------------------------------------------------------
    // Topology B: Connected central bridge with left/right horizontal
    // teardrops -> bezel dimples -> seamless full-screen merge
    // -----------------------------------------------------------------------
    if (field(0.0, 0.0) <= 0.0001) {
      return _LiquidMergeGeometry(
        surfacePath: Path()..addRect(Offset.zero & size),
        rimPath: Path(),
        rimFade: 0.0,
        isFullyMerged: true,
      );
    }

    // Locate the exact teardrop apex xTip in (0, halfW] where field(xTip, 0)==0.
    var xLo = 0.0;
    var xHi = halfW;
    for (int iter = 0; iter < 22; iter++) {
      final mid = (xLo + xHi) * 0.5;
      if (field(mid, 0.0) > 0.0) {
        xLo = mid;
      } else {
        xHi = mid;
      }
    }
    final xTip = (xLo + xHi) * 0.5;
    if (xTip < 0.25) {
      return _LiquidMergeGeometry(
        surfacePath: Path()..addRect(Offset.zero & size),
        rimPath: Path(),
        rimFade: 0.0,
        isFullyMerged: true,
      );
    }

    // Chebyshev clustering concentrates samples near BOTH x=0 (38 pt corner
    // arc) and x=xTip (parabolic teardrop nose) for sub-0.05 px chord accuracy.
    final xs = List<double>.filled(_kSamples, 0.0);
    final us = List<double>.filled(_kSamples, 0.0);
    for (int i = 0; i < _kSamples; i++) {
      final s = i / _kSamples;
      final x = xTip * 0.5 * (1.0 - math.cos(math.pi * s));
      xs[i] = x;
      us[i] = solveU(x);
    }

    final rightTeardrop = <Offset>[
      for (int i = 0; i < _kSamples; i++) Offset(w - xs[i], yMid - us[i]),
      Offset(w - xTip, yMid),
      for (int i = _kSamples - 1; i >= 0; i--) Offset(w - xs[i], yMid + us[i]),
    ];
    final leftTeardropBottomToTop = <Offset>[
      for (int i = 0; i < _kSamples; i++) Offset(xs[i], yMid + us[i]),
      Offset(xTip, yMid),
      for (int i = _kSamples - 1; i >= 0; i--) Offset(xs[i], yMid - us[i]),
    ];

    final uWall = us[0];
    final surfacePath = Path()
      ..moveTo(-bleed, -bleed)
      ..lineTo(w + bleed, -bleed)
      ..lineTo(w + bleed, yMid - uWall);
    _appendSmoothContour(surfacePath, rightTeardrop);
    surfacePath
      ..lineTo(w + bleed, yMid + uWall)
      ..lineTo(w + bleed, h + bleed)
      ..lineTo(-bleed, h + bleed)
      ..lineTo(-bleed, yMid + uWall);
    _appendSmoothContour(surfacePath, leftTeardropBottomToTop);
    surfacePath
      ..lineTo(-bleed, yMid - uWall)
      ..close();

    final rimPath = Path();
    _appendSmoothContour(rimPath, rightTeardrop, moveToFirst: true);
    _appendSmoothContour(rimPath, leftTeardropBottomToTop, moveToFirst: true);

    return _LiquidMergeGeometry(
      surfacePath: surfacePath,
      rimPath: rimPath,
      rimFade: (xTip / 8.0).clamp(0.0, 1.0),
      isFullyMerged: false,
    );
  }
}

/// Renders the liquid scroll-merge surface:
///
///  * **Dark / Clear / Light (Impeller — Real GPU Liquid Glass)**: Uses
///    [AdaptiveLiquidGlassLayer] (`GlassQuality.premium`) with a full-bleed
///    [AdaptiveGlass.grouped] sheet and two retracting horizontal capsule
///    [AdaptiveGlass.cutout] shapes carved via GPU SDF smooth subtraction in
///    `shaders/sdf.glsl`. Produces real Snell's-law refraction of the aurora
///    and golden `"Product Design"` hero pill, chromatic dispersion, iOS 27
///    frost, and directional Fresnel rim highlights.
///  * **Dark / Clear / Light (Non-Impeller Fallback)**: Clips a live
///    [BackdropFilter] to the exact analytical vector silhouette so the hero
///    genuinely blurs through the merging neck without repainting fake aurora.
///  * **Matte**: Direct hardware anti-aliased `#FFFFFF` vector path over
///    `#18181A` charcoal for instant side-by-side comparison.
class _LiquidMergePlatter extends StatelessWidget {
  const _LiquidMergePlatter({
    required this.scrollOffset,
    required this.topSlabHeight,
    required this.heroGapHeight,
    required this.baseRadius,
    required this.viscosity,
    required this.reduceMotion,
    required this.surfaceMode,
  });

  final double scrollOffset;
  final double topSlabHeight;
  final double heroGapHeight;
  final double baseRadius;
  final double viscosity;
  final bool reduceMotion;
  final TimetableSurfaceMode surfaceMode;

  LiquidGlassSettings _settingsForMode() {
    final thicknessScale = 0.85 + 0.15 * viscosity;
    return switch (surfaceMode) {
      TimetableSurfaceMode.glassDark => LiquidGlassSettings.ios27Dark.copyWith(
          thickness: 34.0 * thicknessScale,
          refractiveIndex: 1.28,
          chromaticAberration: 0.22,
          sizeAdaptive: false,
        ),
      TimetableSurfaceMode.glassClear =>
        LiquidGlassSettings.ios27Clear.copyWith(
          glassColor: const Color(0x16090F22),
          thickness: 42.0 * thicknessScale,
          refractiveIndex: 1.32,
          chromaticAberration: 0.52,
          rimLight: 1.15,
          rimShade: 0.96,
          sizeAdaptive: false,
        ),
      TimetableSurfaceMode.glassLight =>
        LiquidGlassSettings.ios27Light.copyWith(
          thickness: 32.0 * thicknessScale,
          refractiveIndex: 1.26,
          chromaticAberration: 0.18,
          shadow: const <BoxShadow>[],
          shadowElevation: 0,
          sizeAdaptive: false,
        ),
      TimetableSurfaceMode.editorialMatte => LiquidGlassSettings.ios27Light,
    };
  }

  @override
  Widget build(BuildContext context) {
    // 1. Editorial Matte comparison: pure crisp #FFFFFF vector path.
    if (surfaceMode == TimetableSurfaceMode.editorialMatte) {
      return ClipRect(
        child: CustomPaint(
          painter: _EditorialMatteMergePainter(
            scrollOffset: scrollOffset,
            topSlabHeight: topSlabHeight,
            heroGapHeight: heroGapHeight,
            baseRadius: baseRadius,
            viscosity: viscosity,
            reduceMotion: reduceMotion,
          ),
          child: const SizedBox.expand(),
        ),
      );
    }

    // 2. Non-Impeller fallback (Skia / Web): real ClipPath + BackdropFilter
    //    plus crisp vector Fresnel rim — never fakes frosted glass by
    //    repainting a copy of the aurora.
    if (!ui.ImageFilter.isShaderFilterSupported) {
      return _BackdropFallbackMergePlatter(
        scrollOffset: scrollOffset,
        topSlabHeight: topSlabHeight,
        heroGapHeight: heroGapHeight,
        baseRadius: baseRadius,
        viscosity: viscosity,
        reduceMotion: reduceMotion,
        surfaceMode: surfaceMode,
      );
    }

    // 3. Impeller (iOS / Android / macOS): 100% REAL GPU Liquid Glass via
    //    AdaptiveLiquidGlassLayer + AdaptiveGlass.grouped + 2x
    //    AdaptiveGlass.cutout smooth boolean subtraction in sdf.glsl!
    final clamped = scrollOffset.clamp(0.0, heroGapHeight);
    final p = clamped / heroGapHeight;
    final overscroll = (-scrollOffset).clamp(0.0, 56.0);
    final isMerged = p >= 0.985;

    final yTop = topSlabHeight;
    final overlap = 10.0 * _smoothstep(0.84, 1.0, p);
    final gapPull = reduceMotion ? 0.0 : 12.0 * _smoothstep(0.32, 0.88, p);
    final yBot =
        topSlabHeight + heroGapHeight - clamped + overscroll * 0.45 - overlap;
    final yMid = (yTop + yBot) * 0.5;
    final gapH = math.max(1.0, (yBot - yTop) - gapPull);
    final halfGap = gapH * 0.5;

    // Corner fillet & capillary bridge radius (~44 pt yields ~38 pt outer
    // corners at rest via smoothSubtraction, tapering to 0 at flush merge).
    final baseBlend = (44.0 * viscosity).clamp(24.0, 62.0);
    final blendK =
        isMerged ? 0.0 : baseBlend * (1.0 - _smoothstep(0.82, 0.985, p));

    return AdaptiveLiquidGlassLayer(
      quality: GlassQuality.premium,
      blendAmount: blendK,
      settings: _settingsForMode(),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final w = constraints.maxWidth;
          final tRet = ((p - 0.06) / 0.89).clamp(0.0, 1.0);
          final viscosityShift = (viscosity - 1.0) * 18.0 * tRet * (1.0 - tRet);
          final xTip = reduceMotion
              ? (isMerged ? -60.0 : w * 0.5 + 88.0)
              : (ui.lerpDouble(w * 0.5 + 88.0, -blendK - 12.0, tRet * tRet)! -
                  viscosityShift);

          const double offscreenAnchor = -160.0;
          final cutoutWidth = math.max(2.0, xTip - offscreenAnchor);
          final capR = math.min(halfGap, cutoutWidth * 0.5);
          final showCutouts = !isMerged && gapH > 1.0 && xTip > -blendK - 6.0;

          return Stack(
            clipBehavior: Clip.none,
            children: [
              // Shape 0 (Positive): full-bleed edge-to-edge Liquid Glass sheet.
              // Top/bottom bleed (-40) hides viewport-edge bevels offscreen
              // while x=0 and x=W meet the cutouts to form lush 38 pt corners.
              Positioned(
                left: 0,
                right: 0,
                top: -40,
                bottom: -40,
                child: AdaptiveGlass.grouped(
                  shape: const LiquidRoundedRectangle(borderRadius: 0),
                  quality: GlassQuality.premium,
                  child: const SizedBox.expand(),
                ),
              ),
              // Shapes 1 & 2 (Cutouts): twin horizontal capsules smoothly
              // subtracted in shaders/sdf.glsl to carve the hero gap, outer
              // 38 pt corners, central liquid glass bridge, slim horizontal
              // teardrops, and final bezel dimples.
              if (showCutouts) ...[
                Positioned(
                  left: offscreenAnchor,
                  top: yMid - halfGap,
                  width: cutoutWidth,
                  height: gapH,
                  child: AdaptiveGlass.cutout(
                    shape: LiquidRoundedRectangle(borderRadius: capR),
                  ),
                ),
                Positioned(
                  left: w - xTip,
                  top: yMid - halfGap,
                  width: cutoutWidth,
                  height: gapH,
                  child: AdaptiveGlass.cutout(
                    shape: LiquidRoundedRectangle(borderRadius: capR),
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

/// Real `ClipPath` + `BackdropFilter` fallback used ONLY on non-Impeller
/// backends (Skia `flutter test` / Web) where GPU SDF smooth subtraction is
/// unavailable.
class _BackdropFallbackMergePlatter extends StatelessWidget {
  const _BackdropFallbackMergePlatter({
    required this.scrollOffset,
    required this.topSlabHeight,
    required this.heroGapHeight,
    required this.baseRadius,
    required this.viscosity,
    required this.reduceMotion,
    required this.surfaceMode,
  });

  final double scrollOffset;
  final double topSlabHeight;
  final double heroGapHeight;
  final double baseRadius;
  final double viscosity;
  final bool reduceMotion;
  final TimetableSurfaceMode surfaceMode;

  @override
  Widget build(BuildContext context) {
    final isDark = surfaceMode.isDark;
    final isClear = surfaceMode == TimetableSurfaceMode.glassClear;
    final sigma = isClear ? 4.0 : (isDark ? 24.0 : 26.0);

    return Stack(
      fit: StackFit.expand,
      children: [
        ClipPath(
          clipper: _LiquidMergePathClipper(
            scrollOffset: scrollOffset,
            topSlabHeight: topSlabHeight,
            heroGapHeight: heroGapHeight,
            baseRadius: baseRadius,
            viscosity: viscosity,
            reduceMotion: reduceMotion,
          ),
          child: BackdropFilter(
            filter: ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: isClear
                      ? const [
                          Color(0x220E162B),
                          Color(0x16090F20),
                          Color(0x240C1326),
                        ]
                      : isDark
                          ? const [
                              Color(0x5E151C30),
                              Color(0x4A101628),
                              Color(0x640B1020),
                            ]
                          : const [
                              Color(0xB8FFFFFF),
                              Color(0xA4F7F8FC),
                              Color(0xB4FFFFFF),
                            ],
                ),
              ),
            ),
          ),
        ),
        CustomPaint(
          painter: _LiquidMergeRimPainter(
            scrollOffset: scrollOffset,
            topSlabHeight: topSlabHeight,
            heroGapHeight: heroGapHeight,
            baseRadius: baseRadius,
            viscosity: viscosity,
            reduceMotion: reduceMotion,
            isDark: isDark,
          ),
        ),
      ],
    );
  }
}

class _LiquidMergePathClipper extends CustomClipper<Path> {
  const _LiquidMergePathClipper({
    required this.scrollOffset,
    required this.topSlabHeight,
    required this.heroGapHeight,
    required this.baseRadius,
    required this.viscosity,
    required this.reduceMotion,
  });

  final double scrollOffset;
  final double topSlabHeight;
  final double heroGapHeight;
  final double baseRadius;
  final double viscosity;
  final bool reduceMotion;

  @override
  Path getClip(Size size) {
    return _LiquidMergeGeometry.build(
      size: size,
      topSlabHeight: topSlabHeight,
      heroGapHeight: heroGapHeight,
      baseRadius: baseRadius,
      scrollOffset: scrollOffset,
      viscosity: viscosity,
      reduceMotion: reduceMotion,
    ).surfacePath;
  }

  @override
  bool shouldReclip(_LiquidMergePathClipper oldClipper) {
    return oldClipper.scrollOffset != scrollOffset ||
        oldClipper.topSlabHeight != topSlabHeight ||
        oldClipper.viscosity != viscosity ||
        oldClipper.reduceMotion != reduceMotion;
  }
}

class _LiquidMergeRimPainter extends CustomPainter {
  const _LiquidMergeRimPainter({
    required this.scrollOffset,
    required this.topSlabHeight,
    required this.heroGapHeight,
    required this.baseRadius,
    required this.viscosity,
    required this.reduceMotion,
    required this.isDark,
  });

  final double scrollOffset;
  final double topSlabHeight;
  final double heroGapHeight;
  final double baseRadius;
  final double viscosity;
  final bool reduceMotion;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final geometry = _LiquidMergeGeometry.build(
      size: size,
      topSlabHeight: topSlabHeight,
      heroGapHeight: heroGapHeight,
      baseRadius: baseRadius,
      scrollOffset: scrollOffset,
      viscosity: viscosity,
      reduceMotion: reduceMotion,
    );
    if (geometry.isFullyMerged || geometry.rimFade <= 0.01) return;
    final rimAlpha = geometry.rimFade;
    canvas.save();
    canvas.clipRect(Rect.fromLTRB(1.5, 0, size.width - 1.5, size.height));
    final rimPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: isDark
            ? [
                CupertinoColors.white.withValues(alpha: 0.44 * rimAlpha),
                CupertinoColors.white.withValues(alpha: 0.20 * rimAlpha),
                CupertinoColors.white.withValues(alpha: 0.48 * rimAlpha),
              ]
            : [
                CupertinoColors.white.withValues(alpha: 0.95 * rimAlpha),
                const Color(0xFFD8DEE9).withValues(alpha: 0.55 * rimAlpha),
                CupertinoColors.white.withValues(alpha: 0.92 * rimAlpha),
              ],
      ).createShader(Offset.zero & size)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.15
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;
    canvas.drawPath(geometry.rimPath, rimPaint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_LiquidMergeRimPainter oldDelegate) {
    return oldDelegate.scrollOffset != scrollOffset ||
        oldDelegate.topSlabHeight != topSlabHeight ||
        oldDelegate.viscosity != viscosity ||
        oldDelegate.reduceMotion != reduceMotion ||
        oldDelegate.isDark != isDark;
  }
}

/// Pure `#FFFFFF` matte vector painter used exclusively for the optional
/// **Matte** (`@appllamaio` editorial comparison) mode.
class _EditorialMatteMergePainter extends CustomPainter {
  const _EditorialMatteMergePainter({
    required this.scrollOffset,
    required this.topSlabHeight,
    required this.heroGapHeight,
    required this.baseRadius,
    required this.viscosity,
    required this.reduceMotion,
  });

  final double scrollOffset;
  final double topSlabHeight;
  final double heroGapHeight;
  final double baseRadius;
  final double viscosity;
  final bool reduceMotion;

  @override
  void paint(Canvas canvas, Size size) {
    final geometry = _LiquidMergeGeometry.build(
      size: size,
      topSlabHeight: topSlabHeight,
      heroGapHeight: heroGapHeight,
      baseRadius: baseRadius,
      scrollOffset: scrollOffset,
      viscosity: viscosity,
      reduceMotion: reduceMotion,
    );
    final fillPaint = Paint()
      ..color = const Color(0xFFFFFFFF)
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;
    if (geometry.isFullyMerged) {
      canvas.drawRect(Offset.zero & size, fillPaint);
    } else {
      canvas.drawPath(geometry.surfacePath, fillPaint);
    }
  }

  @override
  bool shouldRepaint(_EditorialMatteMergePainter oldDelegate) {
    return oldDelegate.scrollOffset != scrollOffset ||
        oldDelegate.topSlabHeight != topSlabHeight ||
        oldDelegate.viscosity != viscosity ||
        oldDelegate.reduceMotion != reduceMotion;
  }
}

class _DynamicSheetClipper extends CustomClipper<Path> {
  const _DynamicSheetClipper({
    required this.topOffset,
    required this.topRadius,
  });

  final double topOffset;
  final double topRadius;

  @override
  Path getClip(Size size) {
    final top = topOffset.clamp(0.0, size.height);
    final rect = Rect.fromLTRB(0, top, size.width, size.height);
    if (topRadius <= 0.5) {
      return Path()..addRect(rect);
    }
    return Path()
      ..addRRect(
        RRect.fromRectAndCorners(
          rect,
          topLeft: Radius.circular(topRadius),
          topRight: Radius.circular(topRadius),
        ),
      );
  }

  @override
  bool shouldReclip(_DynamicSheetClipper oldClipper) {
    return oldClipper.topOffset != topOffset ||
        oldClipper.topRadius != topRadius;
  }
}

// =============================================================================
// Layer 2B: Top Navigation Row + Arrowed GlassPopover Inspector + Week Strip
// =============================================================================

class _TopNavRow extends StatelessWidget {
  const _TopNavRow({
    required this.primaryInk,
    required this.isDarkSurface,
    required this.surfaceMode,
    required this.backdropIndex,
    required this.viscosity,
    required this.snapToDetent,
    required this.scrollOffsetListenable,
    required this.heroGapHeight,
    required this.selectedDay,
    required this.condenseProgress,
    required this.onBackOrSplit,
    required this.onExpandCalendar,
    required this.onSurfaceModeChanged,
    required this.onBackdropChanged,
    required this.onViscosityChanged,
    required this.onSnapToDetentChanged,
  });

  final Color primaryInk;
  final bool isDarkSurface;
  final TimetableSurfaceMode surfaceMode;
  final int backdropIndex;
  final double viscosity;
  final bool snapToDetent;
  final ValueNotifier<double> scrollOffsetListenable;
  final double heroGapHeight;
  final _DayColumn selectedDay;
  final double condenseProgress;
  final VoidCallback onBackOrSplit;
  final VoidCallback onExpandCalendar;
  final ValueChanged<TimetableSurfaceMode> onSurfaceModeChanged;
  final ValueChanged<int> onBackdropChanged;
  final ValueChanged<double> onViscosityChanged;
  final ValueChanged<bool> onSnapToDetentChanged;

  @override
  Widget build(BuildContext context) {
    final isMatte = surfaceMode == TimetableSurfaceMode.editorialMatte;
    final menuCheckIcon = Icon(
      CupertinoIcons.checkmark_alt,
      size: 17,
      color: CupertinoColors.label.resolveFrom(context),
    );

    return Row(
      children: [
        // Left circular back/split button: real 44×44 Liquid Glass GlassButton
        // (matching GlassAppBar.pinned) in Glass modes, clean solid circle in
        // Matte mode — no detached outer DecoratedBox ring that stays behind
        // during native +17 pt press inflation.
        ValueListenableBuilder<double>(
          valueListenable: scrollOffsetListenable,
          builder: (context, offset, _) {
            final isMerged = offset > heroGapHeight * 0.5;
            return GlassButton(
              width: 44,
              height: 44,
              iconSize: 20,
              iconColor: primaryInk,
              useOwnLayer: !isMatte,
              quality: isMatte ? null : GlassQuality.premium,
              surfaceStyle:
                  isMatte ? GlassSurfaceStyle.solid : GlassSurfaceStyle.glass,
              color: isMatte ? const Color(0xFFF3F4F7) : null,
              stretch: 0.15,
              label: isMerged ? 'Expand upcoming class' : 'Toggle merge',
              icon: const Icon(CupertinoIcons.back),
              onTap: onBackOrSplit,
            );
          },
        ),
        Expanded(
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTap: condenseProgress > 0.3 ? onExpandCalendar : null,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Timetable',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.4,
                    color: primaryInk,
                  ),
                ),
                if (condenseProgress > 0.35) ...[
                  const SizedBox(width: 8),
                  Opacity(
                    opacity: _smoothstep(0.35, 0.90, condenseProgress),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: ShapeDecoration(
                        color: const Color(0xFFF0544F),
                        shape: RoundedSuperellipseBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      child: Text(
                        '${selectedDay.weekday} ${selectedDay.dayNumber}',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.3,
                          color: CupertinoColors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        // Right circular studio button -> matching 44×44 neutral Liquid Glass
        // GlassButton morphing directly into an iOS 27 GlassMenu with inline
        // GlassPalettePicker backdrop swatches, checkmarked surface modes, and
        // a receding Liquid Viscosity submenu card.
        GlassMenu(
          menuWidth: 256,
          quality: GlassQuality.premium,
          autoAdjustToScreen: true,
          menuPadding: const EdgeInsets.all(12),
          enableContinuousSwipe: true,
          menuSemanticLabel: 'Appearance and liquid physics menu',
          triggerBuilder: (context, toggle) => GlassButton(
            width: 44,
            height: 44,
            iconSize: 18,
            iconColor: primaryInk,
            useOwnLayer: !isMatte,
            quality: isMatte ? null : GlassQuality.premium,
            surfaceStyle:
                isMatte ? GlassSurfaceStyle.solid : GlassSurfaceStyle.glass,
            color: isMatte ? const Color(0xFFF3F4F7) : null,
            stretch: 0.15,
            label: 'Appearance and liquid physics menu',
            icon: const Icon(CupertinoIcons.sparkles),
            onTap: toggle,
          ),
          items: [
            GlassPalettePicker<int>(
              title: 'Ambient Backdrop',
              value: backdropIndex,
              closeMenuOnSelect: false,
              onChanged: surfaceMode.isGlass ? onBackdropChanged : null,
              options: [
                for (var i = 0; i < _kBackdropPresets.length; i++)
                  GlassPaletteOption.color(
                    value: i,
                    color: _kBackdropPresets[i].swatchColor,
                    semanticLabel: _kBackdropPresets[i].name,
                  ),
              ],
            ),
            const GlassMenuDivider(),
            const GlassMenuLabel(title: 'Surface Material'),
            GlassMenuItem(
              title: 'Dark Glass',
              icon: const Icon(CupertinoIcons.moon_stars_fill),
              trailing: surfaceMode == TimetableSurfaceMode.glassDark
                  ? menuCheckIcon
                  : null,
              semanticsChecked: surfaceMode == TimetableSurfaceMode.glassDark,
              onTap: () => onSurfaceModeChanged(TimetableSurfaceMode.glassDark),
            ),
            GlassMenuItem(
              title: 'Clear Crystal',
              icon: const Icon(CupertinoIcons.sparkles),
              trailing: surfaceMode == TimetableSurfaceMode.glassClear
                  ? menuCheckIcon
                  : null,
              semanticsChecked: surfaceMode == TimetableSurfaceMode.glassClear,
              onTap: () =>
                  onSurfaceModeChanged(TimetableSurfaceMode.glassClear),
            ),
            GlassMenuItem(
              title: 'Light Glass',
              icon: const Icon(CupertinoIcons.sun_max_fill),
              trailing: surfaceMode == TimetableSurfaceMode.glassLight
                  ? menuCheckIcon
                  : null,
              semanticsChecked: surfaceMode == TimetableSurfaceMode.glassLight,
              onTap: () =>
                  onSurfaceModeChanged(TimetableSurfaceMode.glassLight),
            ),
            GlassMenuItem(
              title: 'Matte Editorial',
              icon: const Icon(CupertinoIcons.square_fill),
              trailing: surfaceMode == TimetableSurfaceMode.editorialMatte
                  ? menuCheckIcon
                  : null,
              semanticsChecked:
                  surfaceMode == TimetableSurfaceMode.editorialMatte,
              onTap: () =>
                  onSurfaceModeChanged(TimetableSurfaceMode.editorialMatte),
            ),
            const GlassMenuDivider(),
            GlassMenuItem(
              title: 'Liquid Viscosity',
              subtitle: _viscosityLabel(viscosity),
              height: 52,
              icon: const Icon(CupertinoIcons.slider_horizontal_3),
              onTap: () {},
              submenu: [
                GlassMenuItem(
                  title: 'Crisp',
                  subtitle: '0.70× tight bridge',
                  height: 52,
                  trailing:
                      (viscosity - 0.70).abs() < 0.15 ? menuCheckIcon : null,
                  semanticsChecked: (viscosity - 0.70).abs() < 0.15,
                  onTap: () => onViscosityChanged(0.70),
                ),
                GlassMenuItem(
                  title: 'Native',
                  subtitle: '1.00× balanced pull',
                  height: 52,
                  trailing:
                      (viscosity - 1.00).abs() < 0.15 ? menuCheckIcon : null,
                  semanticsChecked: (viscosity - 1.00).abs() < 0.15,
                  onTap: () => onViscosityChanged(1.00),
                ),
                GlassMenuItem(
                  title: 'Syrupy',
                  subtitle: '1.40× heavy stretch',
                  height: 52,
                  trailing:
                      (viscosity - 1.40).abs() < 0.20 ? menuCheckIcon : null,
                  semanticsChecked: (viscosity - 1.40).abs() < 0.20,
                  onTap: () => onViscosityChanged(1.40),
                ),
              ],
            ),
            GlassMenuItem(
              title: 'Snap to Detents',
              icon: const Icon(CupertinoIcons.arrow_up_arrow_down),
              trailing: snapToDetent ? menuCheckIcon : null,
              semanticsChecked: snapToDetent,
              onTap: () => onSnapToDetentChanged(!snapToDetent),
            ),
          ],
        ),
      ],
    );
  }

  static String _viscosityLabel(double v) {
    if (v < 0.85) return 'Crisp · ${v.toStringAsFixed(2)}×';
    if (v > 1.15) return 'Syrupy · ${v.toStringAsFixed(2)}×';
    return 'Native · ${v.toStringAsFixed(2)}×';
  }
}

class _WeekCalendarStrip extends StatelessWidget {
  const _WeekCalendarStrip({
    required this.selectedIndex,
    required this.springController,
    required this.primaryInk,
    required this.secondaryInk,
    required this.isDarkSurface,
    required this.onSelectDay,
  });

  final int selectedIndex;
  final SingleSpringController springController;
  final Color primaryInk;
  final Color secondaryInk;
  final bool isDarkSurface;
  final ValueChanged<int> onSelectDay;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final colWidth = constraints.maxWidth / _kWeekDays.length;
        final badgeWidth = math.min(colWidth - 4, 48.0);
        const badgeHeight = 64.0;

        return Stack(
          alignment: Alignment.centerLeft,
          children: [
            // Spring-sliding physical tear-off calendar card behind selected day.
            ListenableBuilder(
              listenable: springController,
              builder: (context, _) {
                final left = springController.value * colWidth +
                    (colWidth - badgeWidth) * 0.5;
                return Positioned(
                  left: left,
                  top: (constraints.maxHeight - badgeHeight) * 0.5,
                  width: badgeWidth,
                  height: badgeHeight,
                  child: Container(
                    decoration: ShapeDecoration(
                      color: isDarkSurface
                          ? const Color(0xFF1F2436)
                          : CupertinoColors.white,
                      shape: RoundedSuperellipseBorder(
                        borderRadius: BorderRadius.circular(13),
                        side: BorderSide(
                          color: isDarkSurface
                              ? CupertinoColors.white.withValues(alpha: 0.16)
                              : const Color(0xFFE7E8EC),
                          width: 0.8,
                        ),
                      ),
                      shadows: [
                        BoxShadow(
                          color: CupertinoColors.black.withValues(
                            alpha: isDarkSurface ? 0.36 : 0.10,
                          ),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Align(
                      alignment: Alignment.topCenter,
                      child: Container(
                        height: 23,
                        color: const Color(0xFFF0544F),
                      ),
                    ),
                  ),
                );
              },
            ),

            // 7 interactive day columns.
            Row(
              children: [
                for (var i = 0; i < _kWeekDays.length; i++)
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => onSelectDay(i),
                      child: SizedBox(
                        height: badgeHeight,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            SizedBox(
                              height: 23,
                              child: Center(
                                child: AnimatedDefaultTextStyle(
                                  duration: const Duration(milliseconds: 180),
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.4,
                                    color: i == selectedIndex
                                        ? CupertinoColors.white
                                        : secondaryInk,
                                  ),
                                  child: Text(_kWeekDays[i].weekday),
                                ),
                              ),
                            ),
                            Expanded(
                              child: Center(
                                child: AnimatedDefaultTextStyle(
                                  duration: const Duration(milliseconds: 180),
                                  style: TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.w600,
                                    letterSpacing: -0.4,
                                    color: primaryInk,
                                  ),
                                  child: Text('${_kWeekDays[i].dayNumber}'),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        );
      },
    );
  }
}

// =============================================================================
// Layer 2A: Swipeable & Context-Menu Timetable Row
// =============================================================================

class _TimetableEntryRow extends StatelessWidget {
  const _TimetableEntryRow({
    super.key,
    required this.entry,
    required this.isPinned,
    required this.showTopHairline,
    required this.primaryInk,
    required this.secondaryInk,
    required this.dividerColor,
    required this.isDarkSurface,
    required this.onPinNext,
    required this.onToggleRemind,
    required this.onReschedule,
    required this.onDelete,
  });

  final TimetableEntry entry;
  final bool isPinned;
  final bool showTopHairline;
  final Color primaryInk;
  final Color secondaryInk;
  final Color dividerColor;
  final bool isDarkSurface;
  final VoidCallback onPinNext;
  final VoidCallback onToggleRemind;
  final VoidCallback onReschedule;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final rowContent = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Colored rounded vertical accent bar (iconic visual signature).
          Container(
            width: 3.5,
            height: 44,
            decoration: BoxDecoration(
              color: entry.accentColor,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        entry.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -0.35,
                          color: primaryInk,
                        ),
                      ),
                    ),
                    if (isPinned) ...[
                      const SizedBox(width: 6),
                      const Icon(
                        CupertinoIcons.bolt_fill,
                        size: 13,
                        color: Color(0xFFF8D04B),
                      ),
                    ],
                    if (entry.reminded) ...[
                      const SizedBox(width: 6),
                      GlassBadge.dot(
                        dotColor: const Color(0xFFF5A623),
                        surfaceStyle: GlassSurfaceStyle.solid,
                        child: Icon(
                          CupertinoIcons.bell_fill,
                          size: 13,
                          color: secondaryInk,
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  entry.code,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                    letterSpacing: 0.1,
                    color: secondaryInk,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                entry.startTimeLabel,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.2,
                  color: primaryInk,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                entry.endTimeLabel,
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w500,
                  letterSpacing: -0.2,
                  color: secondaryInk,
                ),
              ),
            ],
          ),
        ],
      ),
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (entry.breakLabelBefore != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Text(
              entry.breakLabelBefore!,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                letterSpacing: 1.1,
                color: secondaryInk,
              ),
            ),
          )
        else if (showTopHairline)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 22),
            child: Container(height: 0.6, color: dividerColor),
          ),
        GlassSwipeActions(
          style: GlassSwipeActionStyle.tintedGlass,
          allowsFullSwipe: true,
          backgroundColor: isDarkSurface
              ? CupertinoColors.white.withValues(alpha: 0.06)
              : CupertinoColors.black.withValues(alpha: 0.03),
          leadingActions: [
            GlassSwipeAction(
              icon: const Icon(CupertinoIcons.bolt_fill, size: 20),
              label: const Text('Next Up'),
              backgroundColor: const Color(0xFFD99B00),
              onTap: onPinNext,
            ),
            GlassSwipeAction(
              icon: Icon(
                entry.reminded
                    ? CupertinoIcons.bell_slash_fill
                    : CupertinoIcons.bell_fill,
                size: 20,
              ),
              label: Text(entry.reminded ? 'Mute' : 'Remind'),
              backgroundColor: const Color(0xFF5856D6),
              onTap: onToggleRemind,
            ),
          ],
          trailingActions: [
            GlassSwipeAction(
              icon: const Icon(CupertinoIcons.trash_fill, size: 20),
              label: const Text('Skip'),
              isDestructive: true,
              onTap: onDelete,
            ),
            GlassSwipeAction(
              icon: const Icon(CupertinoIcons.clock_fill, size: 20),
              label: const Text('Move'),
              backgroundColor: CupertinoColors.systemBlue,
              onTap: onReschedule,
            ),
          ],
          child: GlassContextMenu(
            backdropBlur: 12.0,
            backgroundColor:
                isDarkSurface ? const Color(0xFF1D2234) : CupertinoColors.white,
            previewBuilder: (previewCtx) => _EntryPreviewCard(
              entry: entry,
              isDarkSurface: isDarkSurface,
            ),
            actions: [
              GlassContextMenuAction(
                icon: const Icon(CupertinoIcons.bolt_fill, size: 18),
                isSelected: isPinned,
                onPressed: onPinNext,
                child: const Text('Pin as Next Upcoming'),
              ),
              GlassContextMenuAction(
                icon: Icon(
                  entry.reminded
                      ? CupertinoIcons.bell_slash
                      : CupertinoIcons.bell,
                  size: 18,
                ),
                onPressed: onToggleRemind,
                child: Text(
                  entry.reminded ? 'Mute 15m Reminder' : 'Remind 15m Before',
                ),
              ),
              GlassContextMenuAction(
                icon: const Icon(CupertinoIcons.clock, size: 18),
                onPressed: onReschedule,
                child: const Text('Reschedule Time'),
              ),
              GlassContextMenuAction(
                icon: const Icon(CupertinoIcons.trash, size: 18),
                isDestructive: true,
                onPressed: onDelete,
                child: const Text('Skip Session'),
              ),
            ],
            child: rowContent,
          ),
        ),
      ],
    );
  }
}

class _EntryPreviewCard extends StatelessWidget {
  const _EntryPreviewCard({
    required this.entry,
    required this.isDarkSurface,
  });

  final TimetableEntry entry;
  final bool isDarkSurface;

  @override
  Widget build(BuildContext context) {
    final bg = isDarkSurface ? const Color(0xFF1A1F30) : CupertinoColors.white;
    final titleInk =
        isDarkSurface ? CupertinoColors.white : const Color(0xFF18181A);
    final mutedInk =
        isDarkSurface ? const Color(0xFFB3B8C8) : const Color(0xFF6B707C);

    return Container(
      width: 310,
      padding: const EdgeInsets.all(20),
      decoration: ShapeDecoration(
        color: bg,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(28),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: entry.accentColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                entry.code,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.6,
                  color: mutedInk,
                ),
              ),
              const Spacer(),
              Text(
                entry.compactRangeLabel,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: entry.accentColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            entry.title,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.4,
              color: titleInk,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '${entry.instructor} · ${entry.room}',
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w500,
              color: mutedInk,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            entry.notes,
            style: TextStyle(
              fontSize: 14,
              height: 1.4,
              color: titleInk.withValues(alpha: 0.85),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyDayState extends StatelessWidget {
  const _EmptyDayState({
    required this.primaryInk,
    required this.secondaryInk,
  });

  final Color primaryInk;
  final Color secondaryInk;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 56),
      child: Column(
        children: [
          Icon(
            CupertinoIcons.checkmark_seal_fill,
            size: 40,
            color: secondaryInk.withValues(alpha: 0.6),
          ),
          const SizedBox(height: 12),
          Text(
            'No remaining sessions',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: primaryInk,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Tap + to liquid-morph a new class into this day.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14, color: secondaryInk),
          ),
        ],
      ),
    );
  }
}

/// Stateful sheet body that owns its [TextEditingController] instances so they
/// remain alive throughout the ~400 ms closing liquid morph and dispose cleanly
/// only when Flutter unmounts the route.
class _AddClassSheetContent extends StatefulWidget {
  const _AddClassSheetContent({
    required this.dayLabel,
    required this.onClose,
    required this.onSubmit,
  });

  final String dayLabel;
  final VoidCallback onClose;
  final void Function({
    required String title,
    required String room,
    required DateTime startTime,
    required Color accentColor,
    required bool remind,
  }) onSubmit;

  @override
  State<_AddClassSheetContent> createState() => _AddClassSheetContentState();
}

class _AddClassSheetContentState extends State<_AddClassSheetContent> {
  late final TextEditingController _titleController;
  late final TextEditingController _roomController;
  DateTime _startTime = DateTime(2026, 12, 18, 15, 0);
  Color _accentColor = _kAccentSwatches.first;
  bool _remind = true;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController();
    _roomController = TextEditingController(text: 'Studio D');
  }

  @override
  void dispose() {
    _titleController.dispose();
    _roomController.dispose();
    super.dispose();
  }

  void _submit() {
    final trimmed = _titleController.text.trim();
    final room = _roomController.text.trim();
    widget.onSubmit(
      title: trimmed.isEmpty ? 'Liquid Optics Studio' : trimmed,
      room: room.isEmpty ? 'Studio D' : room,
      startTime: _startTime,
      accentColor: _accentColor,
      remind: _remind,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = GlassTheme.brightnessOf(context) == Brightness.dark;
    final primaryText =
        isDark ? CupertinoColors.white : const Color(0xFF18181A);
    final secondaryText =
        isDark ? const Color(0xFFB3B8C8) : const Color(0xFF6B707C);
    final scrollData = ScrollControllerProvider.of(context);

    return Column(
      children: [
        // Pinned iOS 27 sheet navigation bar: 44 pt concentric Liquid Glass
        // buttons inset 16 pt from top/sides (16 + 22 = 38 pt == sheet
        // topBorderRadius), clearing the y = 5..10 pt grabber.
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
          child: Row(
            children: [
              GlassIconButton(
                size: 44,
                useOwnLayer: true,
                surfaceStyle: GlassSurfaceStyle.glass,
                quality: GlassQuality.premium,
                semanticLabel: 'Close',
                icon: Icon(
                  CupertinoIcons.xmark,
                  size: 22,
                  color: primaryText,
                ),
                onPressed: widget.onClose,
              ),
              Expanded(
                child: Text(
                  'New Class · ${widget.dayLabel}',
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.41,
                    color: primaryText,
                  ),
                ),
              ),
              GlassIconButton(
                size: 44,
                useOwnLayer: true,
                surfaceStyle: GlassSurfaceStyle.glass,
                style: GlassButtonStyle.prominent,
                tintColor: _accentColor,
                quality: GlassQuality.premium,
                semanticLabel: 'Add class',
                icon: const Icon(
                  CupertinoIcons.checkmark_alt,
                  size: 22,
                ),
                onPressed: _submit,
              ),
            ],
          ),
        ),
        Expanded(
          child: InheritedGlassSurfaceStyle(
            surfaceStyle: GlassSurfaceStyle.solid,
            child: ListView(
              controller: scrollData?.controller,
              physics: scrollData?.physics,
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
              children: [
                GlassTextField(
                  controller: _titleController,
                  placeholder: 'Course title (e.g. Liquid Optics)',
                  prefixIcon: Icon(
                    CupertinoIcons.book_fill,
                    size: 18,
                    color: _accentColor,
                  ),
                ),
                const SizedBox(height: 12),
                GlassTextField(
                  controller: _roomController,
                  placeholder: 'Room or Lab',
                  prefixIcon: Icon(
                    CupertinoIcons.location_solid,
                    size: 18,
                    color: secondaryText,
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'START TIME',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.6,
                              color: secondaryText,
                            ),
                          ),
                          const SizedBox(height: 6),
                          GlassDatePicker.compact(
                            initialDateTime: _startTime,
                            mode: GlassDatePickerMode.time,
                            minuteInterval: 5,
                            tintColor: _accentColor,
                            onDateTimeChanged: (dt) =>
                                setState(() => _startTime = dt),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 16),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          'ACCENT',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.6,
                            color: secondaryText,
                          ),
                        ),
                        const SizedBox(height: 4),
                        GlassColorWell(
                          color: _accentColor,
                          popoverWidth: 268,
                          popoverBuilder: (popoverCtx, close) => Padding(
                            padding: const EdgeInsets.all(10),
                            child: GlassPalettePicker<Color>(
                              title: 'Course Accent',
                              style: GlassPaletteStyle.palette,
                              value: _accentColor,
                              onChanged: (c) {
                                setState(() => _accentColor = c);
                                close();
                              },
                              options: [
                                for (final swatch in _kAccentSwatches)
                                  GlassPaletteOption.color(
                                    value: swatch,
                                    color: swatch,
                                    semanticLabel: 'Accent swatch',
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Remind 15m before',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: primaryText,
                            ),
                          ),
                          Text(
                            'Shows a live reminder dot on the row',
                            style: TextStyle(
                              fontSize: 12,
                              color: secondaryText,
                            ),
                          ),
                        ],
                      ),
                    ),
                    GlassSwitch(
                      value: _remind,
                      onChanged: (v) => setState(() => _remind = v),
                    ),
                  ],
                ),
                const SizedBox(height: 22),
                GlassButton.custom(
                  height: 50,
                  width: double.infinity,
                  style: GlassButtonStyle.prominent,
                  tintColor: _accentColor,
                  shape: const LiquidRoundedSuperellipse(
                    borderRadius: 16,
                  ),
                  onTap: _submit,
                  child: const Text(
                    'Add to Timetable',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: CupertinoColors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
