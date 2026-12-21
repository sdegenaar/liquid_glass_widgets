import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

const String _kAdDaylight = String.fromEnvironment('AD_DAYLIGHT');
const String _kAdFinish = String.fromEnvironment('AD_FINISH');
const bool _kAdClean = bool.fromEnvironment('AD_CLEAN');
const bool _kAdTour = bool.fromEnvironment('AD_TOUR');
const String _kAdOpen = String.fromEnvironment('AD_OPEN');
const bool _kAdDroplet = bool.fromEnvironment('AD_DROPLET');
const bool _kAdOrbMerge = bool.fromEnvironment('AD_ORB_MERGE');

/// Launches [AlabasterDunesDemo] directly:
/// ```bash
/// cd example && flutter run -t lib/demos/alabaster_dunes_demo.dart
/// ```
void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await LiquidGlassWidgets.initialize();
  final daylight = double.tryParse(_kAdDaylight) ?? 0.0;
  final finish = _kAdFinish == 'frosted'
      ? DunesGlassFinish.frosted
      : DunesGlassFinish.clearCrystal;
  runApp(
    LiquidGlassWidgets.wrap(
      theme: const GlassThemeData.ios27(),
      child: CupertinoApp(
        debugShowCheckedModeBanner: false,
        title: 'Alabaster Dunes',
        home: AlabasterDunesDemo(
          initialDaylight: daylight,
          initialFinish: finish,
          cleanCapture: _kAdClean,
          autoTour: _kAdTour,
          initialOpen: _kAdOpen,
          initialDroplet: _kAdDroplet,
          initialOrbMerge: _kAdOrbMerge,
        ),
      ),
    ),
  );
}

/// Glass material finish for [AlabasterDunesDemo].
enum DunesGlassFinish {
  /// Crystal-clear iOS 27 `UIGlassEffect.Style.clear` with deep paraxial
  /// refraction and razor-sharp white specular rim highlights.
  clearCrystal('Clear Crystal'),

  /// Frosted iOS 27 Light/Dark Liquid Glass.
  frosted('Frosted Glass');

  const DunesGlassFinish(this.label);

  /// Display label shown in the minimal studio menu.
  final String label;
}

/// Sculptural Alabaster Dunes iOS 27 Liquid Glass keynote showcase.
///
/// Designed around **Apple WWDC keynote restraint at rest + fluid GPU physics
/// in motion**:
/// - **At rest:** 92% pure studio-lit monochrome desert dunes paired with only
///   the iconic floating crystal bottom chrome — a 3-action grouped pill
///   (`[trash | folder | reply]`) and a detached circular `[compose]` orb.
/// - **Touch the dunes:** A crystal-clear liquid glass droplet blooms under
///   your finger, bending the silver/charcoal dune ridges in real 120 Hz
///   Snell's-law refraction. Glide it down toward the toolbar pill or compose
///   orb to **metaball-merge** them inside a shared `AdaptiveLiquidGlassLayer`
///   (`LiquidGlassBlendGroup`, `blendAmount: 40`).
/// - **Drag the compose orb:** Pull the circular `[compose]` orb leftward to
///   physically fuse it with `[trash | folder | reply]` into a single unified
///   mercury glass bar, then release to watch it spring back with surface
///   tension and haptic snap.
/// - **Scrub the 3-action pill:** Slide horizontally across `trash`, `folder`,
///   and `reply` for a tactile iOS 27 selection lens with haptic detents, or
///   tap any slot for its real overlay (centered `GlassDialog`, arrowed
///   `GlassPopover`, full-pill morphing `GlassMenu`, and orb-morphing glass
///   `GlassModalSheet`).
/// - **Scrub the upper sky (or tap Sun/Moon):** Continuously cross-dissolve
///   daylight Alabaster Dunes ↔ moonlit Obsidian Dunes while rotating
///   `LiquidGlassSettings.lightAngle` live around the curved glass rims.
/// - **Keynote Tour:** Triggered from `•••` (or `autoTour: true`) to play a
///   choreographed ~11-second showcase sequence for effortless hero videos.
class AlabasterDunesDemo extends StatefulWidget {
  /// Creates the Alabaster Dunes keynote showcase.
  const AlabasterDunesDemo({
    super.key,
    this.initialDaylight = 0.0,
    this.initialFinish = DunesGlassFinish.clearCrystal,
    this.cleanCapture = false,
    this.autoTour = false,
    this.initialOpen = '',
    this.initialDroplet = false,
    this.initialOrbMerge = false,
  });

  /// Initial daylight progress (`0.0` = Alabaster Day, `1.0` = Obsidian Night).
  final double initialDaylight;

  /// Starting crystal/frosted glass material finish.
  final DunesGlassFinish initialFinish;

  /// When `true`, hides the minimal top bar for pure keynote hero captures
  /// (double-tap the sky to restore).
  final bool cleanCapture;

  /// When `true`, starts the choreographed keynote fluid physics tour once
  /// mounted (any manual touch immediately cancels and hands control to user).
  final bool autoTour;

  /// Optional overlay to auto-open on launch (`dialog`, `popover`, `menu`,
  /// `sheet`) for repeatable captures.
  final String initialOpen;

  /// When `true`, spawns a crystal refraction droplet over the dune crest on
  /// launch for hero stills.
  final bool initialDroplet;

  /// When `true`, positions the compose orb in peak metaball kiss-fusion with
  /// the 3-action pill on launch for hero stills.
  final bool initialOrbMerge;

  @override
  State<AlabasterDunesDemo> createState() => _AlabasterDunesDemoState();
}

class _AlabasterDunesDemoState extends State<AlabasterDunesDemo>
    with TickerProviderStateMixin {
  static const double _kPillWidth = 192.0;
  static const double _kChromeHeight = 55.0;
  static const double _kChromeEdgeInset = 22.0;
  static const double _kChromeBottomInset = 12.0;
  static const double _kBlendAmount = 40.0;
  static const double _kDropletBaseDiameter = 94.0;
  static const double _kMergeHapticThreshold = 26.0;

  late DunesGlassFinish _finish = widget.initialFinish;
  late bool _cleanCapture = widget.cleanCapture;

  // Ambient subtle dune breathing drift (auto-paused under Reduce Motion).
  late final AnimationController _driftController;

  // Daylight progress: 0.0 = Alabaster Day, 1.0 = Obsidian Night.
  late final AnimationController _daylightController;
  bool _scrubbingSky = false;

  // Compose orb drag displacement + damped spring-back return.
  Offset _orbOffset = Offset.zero;
  Offset _orbSpringStart = Offset.zero;
  Offset _orbDragStartGlobal = Offset.zero;
  Offset _orbDragStartOffset = Offset.zero;
  bool _orbDragging = false;
  bool _orbFusedWithPill = false;
  late final AnimationController _orbReturnController;

  // Touch-spawned crystal liquid droplet state + bloom/dissolve spring.
  Offset _dropletCenter = Offset.zero;
  Offset _dropletVelocity = Offset.zero;
  bool _dropletActive = false;
  bool _dropletFused = false;
  late final AnimationController _dropletScaleController;

  // Horizontal scrub & tactile tap-press state across [trash | folder | reply].
  double? _pillScrubX;
  int? _pillScrubIndex;
  int? _pressedPillIndex;

  // Choreographed Keynote Tour driver.
  late final AnimationController _tourController;
  bool _tourRunning = false;
  Size _viewportSize = const Size(390, 844);
  double _bottomSafe = 34.0;

  // Overlay controllers & themed BuildContext (inside our Alabaster/Obsidian
  // GlassTheme + CupertinoTheme) so imperative overlays (GlassDialog,
  // GlassToast) inherit the exact live daylight brightness instead of the
  // outer app shell's system brightness.
  final GlassPopoverController _folderPopoverController =
      GlassPopoverController();
  final GlassMenuController _replyMenuController = GlassMenuController();
  BuildContext? _themedContext;
  BuildContext? _composeTriggerContext;
  GlassMorphAnchor? _composeAnchor;

  // Stateful interactive demo values.
  String _activeFolder = 'Field Notes';
  String _noteTitle = 'White Sands';
  String _noteBody = 'Grazing north light across sculptural gypsum ridges.';
  int _studyCount = 4;

  static const _folders = <({String name, IconData icon, int count})>[
    (name: 'Field Notes', icon: CupertinoIcons.doc_text, count: 12),
    (name: 'Keynote Stills', icon: CupertinoIcons.photo_on_rectangle, count: 8),
    (name: 'Studio Archive', icon: CupertinoIcons.archivebox, count: 29),
    (name: 'Shared Drafts', icon: CupertinoIcons.person_2, count: 5),
  ];

  @override
  void initState() {
    super.initState();
    _driftController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 28),
    );
    _daylightController = AnimationController(
      vsync: this,
      value: widget.initialDaylight.clamp(0.0, 1.0),
      duration: const Duration(milliseconds: 850),
    );
    _orbReturnController = AnimationController.unbounded(vsync: this)
      ..addListener(_onOrbSpringTick);
    _dropletScaleController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 340),
      lowerBound: 0.0,
      upperBound: 1.35,
      value: 0.0,
    );
    _tourController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 17500),
    )
      ..addListener(_onTourTick)
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed && mounted) {
          _stopKeynoteTour(resetDroplet: true);
        }
      });

    if (widget.autoTour) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _startKeynoteTour();
      });
    } else if (widget.initialDroplet ||
        widget.initialOrbMerge ||
        widget.initialOpen.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (widget.initialDroplet || widget.initialOrbMerge) {
          setState(() {
            if (widget.initialDroplet) {
              _dropletActive = true;
              _dropletCenter = Offset(
                _viewportSize.width * 0.52,
                _viewportSize.height * 0.56,
              );
              _dropletScaleController.value = 1.15;
            }
            if (widget.initialOrbMerge) {
              final pill = _pillRect(_viewportSize, _bottomSafe);
              final orbHome = _orbHomeRect(_viewportSize, _bottomSafe);
              _orbOffset = Offset(-(orbHome.left - pill.right + 10.0), 0);
            }
          });
        }
        if (widget.initialOpen.isNotEmpty) {
          Future<void>.delayed(const Duration(milliseconds: 650), () {
            if (!mounted) return;
            switch (widget.initialOpen) {
              case 'dialog':
                _confirmTrash();
              case 'popover':
                _folderPopoverController.open();
              case 'menu':
                _replyMenuController.open();
              case 'sheet':
                if (_composeTriggerContext != null && _composeAnchor != null) {
                  _openComposeSheet(_composeTriggerContext!, _composeAnchor!);
                }
            }
          });
        }
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (reduceMotion) {
      if (_driftController.isAnimating) _driftController.stop();
    } else if (!_driftController.isAnimating) {
      _driftController.repeat();
    }
  }

  @override
  void dispose() {
    _driftController.dispose();
    _daylightController.dispose();
    _orbReturnController.dispose();
    _dropletScaleController.dispose();
    _tourController.dispose();
    super.dispose();
  }

  double get _daylight => _daylightController.value.clamp(0.0, 1.0);
  bool get _isDark => _daylight >= 0.5;

  /// Dynamic specular light angle rotating smoothly as daylight sweeps from
  /// Alabaster Day (`0.0`) to moonlit Obsidian Night (`1.0`).
  double get _dynamicLightAngle =>
      ui.lerpDouble(math.pi * 0.44, math.pi * 0.62, _daylight)!;

  LiquidGlassSettings get _activeGlassSettings {
    final lightAngle = _dynamicLightAngle;
    if (_finish == DunesGlassFinish.frosted) {
      final base = _isDark
          ? LiquidGlassSettings.ios27Dark
          : LiquidGlassSettings.ios27Light;
      return base.copyWith(
        thickness: 34.0,
        refractiveIndex: 1.26,
        lightAngle: lightAngle,
      );
    }

    // Clear Crystal: blends subtly from pure sunlit crystal (day) to deep
    // moonlit obsidian crystal (night) while rotating specular lobes live.
    final nightT = _smoothstep(0.30, 0.80, _daylight);
    return LiquidGlassSettings.ios27Clear.copyWith(
      glassColor: Color.lerp(
        const Color(0x00FFFFFF),
        const Color(0x16080B12),
        nightT,
      )!,
      thickness: 42.0,
      refractiveIndex: 1.30,
      chromaticAberration: _dropletActive || _orbDragging ? 0.24 : 0.08,
      lightAngle: lightAngle,
      rimLight: ui.lerpDouble(1.06, 1.16, nightT)!,
      rimShade: ui.lerpDouble(0.96, 0.90, nightT)!,
      blur: ui.lerpDouble(0.70, 0.78, nightT)!,
    );
  }

  LiquidGlassSettings get _overlaySettings =>
      (_isDark ? LiquidGlassSettings.ios27Dark : LiquidGlassSettings.ios27Light)
          .copyWith(frostOpacity: 1.0);

  Color get _adaptiveInk {
    final t = _smoothstep(0.36, 0.64, _daylight);
    return Color.lerp(const Color(0xFF0E1014), CupertinoColors.white, t)!;
  }

  // ---------------------------------------------------------------------------
  // Geometry helpers for pill / orb resting frames & metaball proximity
  // ---------------------------------------------------------------------------

  Rect _pillRect(Size size, double bottomSafe) {
    final top = size.height - bottomSafe - _kChromeBottomInset - _kChromeHeight;
    return Rect.fromLTWH(_kChromeEdgeInset, top, _kPillWidth, _kChromeHeight);
  }

  Rect _orbHomeRect(Size size, double bottomSafe) {
    final top = size.height - bottomSafe - _kChromeBottomInset - _kChromeHeight;
    final left = size.width - _kChromeEdgeInset - _kChromeHeight;
    return Rect.fromLTWH(left, top, _kChromeHeight, _kChromeHeight);
  }

  static double _distancePointToRect(Offset p, Rect r) {
    final dx = math.max(r.left - p.dx, math.max(0.0, p.dx - r.right));
    final dy = math.max(r.top - p.dy, math.max(0.0, p.dy - r.bottom));
    return math.sqrt(dx * dx + dy * dy);
  }

  static double _smoothstep(double edge0, double edge1, double x) {
    final t = ((x - edge0) / (edge1 - edge0)).clamp(0.0, 1.0);
    return t * t * (3.0 - 2.0 * t);
  }

  // ---------------------------------------------------------------------------
  // Compose Orb Drag & Spring-Back Physics
  // ---------------------------------------------------------------------------

  void _onOrbSpringTick() {
    final progress = _orbReturnController.value;
    setState(() {
      _orbOffset = _orbSpringStart * (1.0 - progress);
    });
  }

  void _onOrbPanDown(DragDownDetails details) {
    _orbDragStartGlobal = details.globalPosition;
    _orbDragStartOffset = _orbOffset;
  }

  void _onOrbPanStart(DragStartDetails details) {
    _cancelKeynoteTourIfRunning();
    _orbReturnController.stop();
    HapticFeedback.lightImpact();
    setState(() => _orbDragging = true);
    _applyOrbDragPosition(details.globalPosition);
  }

  void _onOrbPanUpdate(DragUpdateDetails details) {
    _applyOrbDragPosition(details.globalPosition);
  }

  void _applyOrbDragPosition(Offset globalPosition) {
    final pill = _pillRect(_viewportSize, _bottomSafe);
    final home = _orbHomeRect(_viewportSize, _bottomSafe);
    final nextOffset =
        _orbDragStartOffset + (globalPosition - _orbDragStartGlobal);
    final clampedCenter = Offset(
      (home.center.dx + nextOffset.dx)
          .clamp(_kChromeEdgeInset + 28, _viewportSize.width - 28),
      (home.center.dy + nextOffset.dy)
          .clamp(100.0, _viewportSize.height - _bottomSafe - 20),
    );
    final effectiveOffset = clampedCenter - home.center;
    final edgeDist =
        _distancePointToRect(clampedCenter, pill) - (_kChromeHeight * 0.5);
    final fusedNow = edgeDist < _kMergeHapticThreshold;
    if (fusedNow != _orbFusedWithPill) {
      if (fusedNow) {
        HapticFeedback.mediumImpact();
      } else {
        HapticFeedback.selectionClick();
      }
      _orbFusedWithPill = fusedNow;
    }
    setState(() => _orbOffset = effectiveOffset);
  }

  void _onOrbPanEnd() {
    setState(() {
      _orbDragging = false;
      _orbFusedWithPill = false;
    });
    _orbSpringStart = _orbOffset;
    if (_orbSpringStart.distance < 0.5) {
      setState(() => _orbOffset = Offset.zero);
      return;
    }
    final sim = SpringSimulation(
      const SpringDescription(mass: 1.0, stiffness: 280.0, damping: 21.0),
      0.0,
      1.0,
      0.0,
    );
    _orbReturnController.animateWith(sim);
  }

  // ---------------------------------------------------------------------------
  // Touch-Spawned Crystal Droplet Physics
  // ---------------------------------------------------------------------------

  void _spawnDropletAt(Offset localPos) {
    _cancelKeynoteTourIfRunning();
    HapticFeedback.lightImpact();
    setState(() {
      _dropletActive = true;
      _dropletCenter = localPos;
      _dropletVelocity = Offset.zero;
      _dropletFused = false;
    });
    final sim = SpringSimulation(
      const SpringDescription(mass: 1.0, stiffness: 360.0, damping: 22.0),
      _dropletScaleController.value,
      1.0,
      0.0,
    );
    _dropletScaleController.animateWith(sim);
  }

  void _moveDropletTo(Offset localPos, Offset delta) {
    final pill = _pillRect(_viewportSize, _bottomSafe);
    final orbCenter =
        _orbHomeRect(_viewportSize, _bottomSafe).center + _orbOffset;
    final rDrop = _kDropletBaseDiameter * 0.5;

    final distPill = _distancePointToRect(localPos, pill) - rDrop;
    final distOrb =
        (localPos - orbCenter).distance - rDrop - (_kChromeHeight * 0.5);
    final fusedNow = math.min(distPill, distOrb) < _kMergeHapticThreshold;
    if (fusedNow != _dropletFused) {
      if (fusedNow) {
        HapticFeedback.mediumImpact();
      } else {
        HapticFeedback.selectionClick();
      }
      _dropletFused = fusedNow;
    }

    setState(() {
      _dropletCenter = localPos;
      _dropletVelocity = Offset.lerp(_dropletVelocity, delta, 0.35)!;
    });
  }

  void _releaseDroplet() {
    if (!_dropletActive && _dropletScaleController.value <= 0.01) return;
    setState(() {
      _dropletActive = false;
      _dropletFused = false;
      _dropletVelocity = Offset.zero;
    });
    _dropletScaleController.animateTo(
      0.0,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeInBack,
    );
  }

  // ---------------------------------------------------------------------------
  // Daylight Toggle & Sky Scrub
  // ---------------------------------------------------------------------------

  void _toggleDaylight() {
    _cancelKeynoteTourIfRunning();
    HapticFeedback.selectionClick();
    final target = _isDark ? 0.0 : 1.0;
    _daylightController.animateTo(
      target,
      duration: const Duration(milliseconds: 780),
      curve: Curves.easeInOutCubic,
    );
  }

  // ---------------------------------------------------------------------------
  // Choreographed Keynote Tour (for effortless README / promo video capture)
  // ---------------------------------------------------------------------------

  void _startKeynoteTour() {
    _orbReturnController.stop();
    _dropletScaleController.stop();
    _daylightController.stop();
    _daylightController.value = 0.0;
    setState(() {
      _tourRunning = true;
      _orbOffset = Offset.zero;
      _dropletActive = false;
      _pillScrubX = null;
      _pillScrubIndex = null;
    });
    _tourController.forward(from: 0.0);
  }

  void _cancelKeynoteTourIfRunning() {
    if (_tourRunning) {
      _stopKeynoteTour(resetDroplet: false);
    }
  }

  void _stopKeynoteTour({required bool resetDroplet}) {
    _tourController.stop();
    if (!mounted) return;
    setState(() {
      _tourRunning = false;
      _pillScrubX = null;
      _pillScrubIndex = null;
      if (resetDroplet) {
        _dropletActive = false;
        _dropletVelocity = Offset.zero;
        _dropletScaleController.value = 0.0;
        _orbOffset = Offset.zero;
      }
    });
  }

  void _onTourTick() {
    if (!_tourRunning || !mounted) return;
    final t = _tourController.value; // 0.0 .. 1.0 over 17.5 s
    final size = _viewportSize;
    final pill = _pillRect(size, _bottomSafe);
    final orbHome = _orbHomeRect(size, _bottomSafe);

    // Phase 1 (0.00..0.07): Pure resting Alabaster Dunes keynote still.
    // Phase 2 (0.07..0.52): Slow-motion crystal droplet blooms over sunlit
    //   dunes, glides across dark shadow trough, lingers into compose orb
    //   (metaball fuse!), glides slowly left to bridge the 3-action pill
    //   (metaball fuse!), lifts and dissolves.
    if (t >= 0.07 && t < 0.52) {
      final u = (t - 0.07) / 0.45;
      final bloom = _smoothstep(0.0, 0.10, u);
      final dissolve = 1.0 - _smoothstep(0.88, 1.0, u);
      _dropletScaleController.value = bloom * dissolve;

      final p0 = Offset(size.width * 0.28, size.height * 0.46);
      final p1 = Offset(size.width * 0.72, size.height * 0.57);
      final p2 = Offset(orbHome.center.dx - 14, orbHome.center.dy - 32);
      final p3 = Offset(pill.center.dx + 46, pill.center.dy - 34);
      final p4 = Offset(size.width * 0.46, size.height * 0.50);

      final Offset pos;
      if (u < 0.24) {
        pos = Offset.lerp(p0, p1, Curves.easeInOutSine.transform(u / 0.24))!;
      } else if (u < 0.52) {
        pos = Offset.lerp(
          p1,
          p2,
          Curves.easeInOutSine.transform((u - 0.24) / 0.28),
        )!;
      } else if (u < 0.82) {
        pos = Offset.lerp(
          p2,
          p3,
          Curves.easeInOutSine.transform((u - 0.52) / 0.30),
        )!;
      } else {
        pos = Offset.lerp(
          p3,
          p4,
          Curves.easeOutCubic.transform((u - 0.82) / 0.18),
        )!;
      }
      _dropletVelocity = (pos - _dropletCenter) * 0.45;
      _dropletCenter = pos;
      _dropletActive = true;
    } else {
      if (_dropletActive || _dropletScaleController.value > 0.0) {
        _dropletActive = false;
        _dropletVelocity = Offset.zero;
        _dropletScaleController.value = 0.0;
      }
    }

    // Phase 3 (0.52..0.76): Slow-motion compose orb glides left to kiss-merge
    //   with the 3-action pill into one continuous liquid glass bar, lingers
    //   briefly at peak mercury bridge, then smoothly eases home.
    if (t >= 0.52 && t < 0.76) {
      final u = (t - 0.52) / 0.24;
      final kissDist = -(orbHome.left - pill.right + 12.0);
      final arc = math.sin(u * math.pi);
      _orbOffset = Offset(kissDist * math.pow(arc, 0.55).toDouble(), -arc * 6);
    } else if (_orbOffset != Offset.zero) {
      _orbOffset = Offset.zero;
    }

    // Phase 4 (0.76..0.88): Slow lifted scrub lens glides across
    //   trash -> folder -> reply inside the pill.
    if (t >= 0.76 && t < 0.88) {
      final u = (t - 0.76) / 0.12;
      final sx = ui.lerpDouble(
          32.0, _kPillWidth - 32.0, Curves.easeInOutSine.transform(u))!;
      _pillScrubX = sx;
      _pillScrubIndex = (sx / (_kPillWidth / 3.0)).floor().clamp(0, 2);
    } else if (_pillScrubX != null) {
      _pillScrubX = null;
      _pillScrubIndex = null;
    }

    // Phase 5 (0.87..1.00): Grazing daylight sweeps Alabaster -> Obsidian.
    if (t >= 0.87) {
      final u = ((t - 0.87) / 0.13).clamp(0.0, 1.0);
      _daylightController.value = Curves.easeInOutSine.transform(u);
    }

    setState(() {});
  }

  // ---------------------------------------------------------------------------
  // Pill Horizontal Finger-Scrub Logic
  // ---------------------------------------------------------------------------

  void _clearPillPress() {
    if (_pressedPillIndex != null) {
      setState(() => _pressedPillIndex = null);
    }
  }

  void _updatePillScrub(double localX) {
    final clamped = localX.clamp(0.0, _kPillWidth);
    final idx = (clamped / (_kPillWidth / 3.0)).floor().clamp(0, 2);
    if (idx != _pillScrubIndex) {
      HapticFeedback.selectionClick();
    }
    setState(() {
      _pillScrubX = clamped;
      _pillScrubIndex = idx;
      _pressedPillIndex = null;
    });
  }

  void _endPillScrub({required bool trigger}) {
    final selected = _pillScrubIndex;
    setState(() {
      _pillScrubX = null;
      _pillScrubIndex = null;
    });
    if (!trigger || selected == null) return;
    switch (selected) {
      case 0:
        _confirmTrash();
      case 1:
        _folderPopoverController.open();
      case 2:
        _replyMenuController.open();
    }
  }

  // ---------------------------------------------------------------------------
  // Real Functional Overlays (Trash Dialog, Folder Popover, Reply Menu, Compose)
  // ---------------------------------------------------------------------------

  BuildContext get _overlayContext {
    final ctx = _themedContext;
    if (ctx != null && ctx.mounted) return ctx;
    return context;
  }

  void _showToast(String message, IconData icon) {
    GlassToast.show(
      _overlayContext,
      message: message,
      icon: Icon(icon, size: 18),
      type: GlassToastType.neutral,
      position: GlassToastPosition.top,
    );
  }

  Future<void> _confirmTrash() async {
    _cancelKeynoteTourIfRunning();
    HapticFeedback.lightImpact();
    // Centered iOS 27 GlassDialog floating over the dune crest using our live
    // daylight-synced theme context and native calibrated alert platter optics.
    final dialogContext = _overlayContext;
    final confirmed = await GlassDialog.show<bool>(
      context: dialogContext,
      barrierDismissible: true,
      quality: GlassQuality.premium,
      title: 'Move Study to Trash?',
      message: '“$_noteTitle” will stay in Recently Deleted for 30 days.',
      actions: [
        GlassDialogAction(
          label: 'Cancel',
          onPressed: () =>
              Navigator.of(dialogContext, rootNavigator: true).pop(false),
        ),
        GlassDialogAction(
          label: 'Delete',
          isDestructive: true,
          onPressed: () =>
              Navigator.of(dialogContext, rootNavigator: true).pop(true),
        ),
      ],
    );
    if (confirmed == true && mounted) {
      setState(() => _studyCount = math.max(0, _studyCount - 1));
      _showToast('Moved to Trash', CupertinoIcons.trash);
    }
  }

  Future<void> _openComposeSheet(
    BuildContext triggerContext,
    GlassMorphAnchor anchor,
  ) async {
    _cancelKeynoteTourIfRunning();
    HapticFeedback.mediumImpact();
    final titleController = TextEditingController(text: _noteTitle);
    final bodyController = TextEditingController(text: _noteBody);

    final saved = await GlassModalSheet.show<bool>(
      context: triggerContext,
      morphFrom: anchor,
      detents: const {GlassSheetDetent.fitted},
      surfaceStyle: GlassSurfaceStyle.glass,
      quality: GlassQuality.premium,
      builder: (sheetContext) {
        final isDark = _isDark;
        final primaryInk =
            isDark ? CupertinoColors.white : const Color(0xFF111318);
        final secondaryInk =
            isDark ? const Color(0xAAFFFFFF) : const Color(0x8A111318);

        return Padding(
          padding: EdgeInsets.fromLTRB(
            24,
            28,
            24,
            MediaQuery.viewInsetsOf(sheetContext).bottom + 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'New Field Note',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.4,
                            color: primaryInk,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '$_activeFolder · Study 0$_studyCount',
                          style: TextStyle(fontSize: 13, color: secondaryInk),
                        ),
                      ],
                    ),
                  ),
                  GlassIconButton(
                    icon: const Icon(CupertinoIcons.xmark),
                    iconColor: primaryInk,
                    size: 38,
                    iconSize: 16,
                    useOwnLayer: true,
                    quality: GlassQuality.premium,
                    surfaceStyle: GlassSurfaceStyle.glass,
                    semanticLabel: 'Dismiss composer',
                    onPressed: () => Navigator.of(sheetContext).pop(false),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              GlassTextField(
                controller: titleController,
                placeholder: 'Study title',
                surfaceStyle: GlassSurfaceStyle.solid,
                prefixIcon: const Icon(CupertinoIcons.pencil, size: 17),
              ),
              const SizedBox(height: 12),
              GlassTextArea(
                controller: bodyController,
                placeholder: 'Notes on light, contrast, and refraction…',
                surfaceStyle: GlassSurfaceStyle.solid,
                minLines: 3,
                maxLines: 4,
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: GlassButton.custom(
                      height: 48,
                      width: double.infinity,
                      surfaceStyle: GlassSurfaceStyle.solid,
                      color: isDark
                          ? const Color(0x2EFFFFFF)
                          : const Color(0x1614161A),
                      shape: const LiquidRoundedSuperellipse(
                        borderRadius: 24,
                      ),
                      onTap: () => Navigator.of(sheetContext).pop(false),
                      child: Text(
                        'Cancel',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                          color: primaryInk,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: GlassButton.custom(
                      height: 48,
                      width: double.infinity,
                      surfaceStyle: GlassSurfaceStyle.solid,
                      style: GlassButtonStyle.prominent,
                      shape: const LiquidRoundedSuperellipse(
                        borderRadius: 24,
                      ),
                      tintColor: isDark
                          ? const Color(0xFFE5E7EB)
                          : const Color(0xFF14161A),
                      onTap: () => Navigator.of(sheetContext).pop(true),
                      child: Text(
                        'Save Note',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: isDark
                              ? const Color(0xFF111318)
                              : CupertinoColors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );

    if (saved == true && mounted) {
      final nextTitle = titleController.text.trim();
      final nextBody = bodyController.text.trim();
      setState(() {
        if (nextTitle.isNotEmpty) _noteTitle = nextTitle;
        if (nextBody.isNotEmpty) _noteBody = nextBody;
        _studyCount += 1;
      });
      _showToast(
        'Saved “$_noteTitle” to $_activeFolder',
        CupertinoIcons.checkmark_circle,
      );
    }
    titleController.dispose();
    bodyController.dispose();
  }

  List<Widget> _buildReplyMenuItems() {
    return [
      GlassMenuItem(
        title: 'Reply',
        icon: const Icon(CupertinoIcons.reply),
        onTap: () => _showToast('Replying to sender', CupertinoIcons.reply),
      ),
      GlassMenuItem(
        title: 'Reply All',
        icon: const Icon(CupertinoIcons.reply_all),
        onTap: () =>
            _showToast('Replying to all recipients', CupertinoIcons.reply_all),
      ),
      GlassMenuItem(
        title: 'Forward',
        icon: const Icon(CupertinoIcons.arrowshape_turn_up_right),
        onTap: () => _showToast(
          'Forwarding study',
          CupertinoIcons.arrowshape_turn_up_right,
        ),
      ),
      GlassMenuItem(
        title: 'Share…',
        icon: const Icon(CupertinoIcons.share),
        onTap: () {},
        submenu: [
          GlassMenuItem(
            title: 'AirDrop',
            icon: const Icon(CupertinoIcons.radiowaves_right),
            onTap: () =>
                _showToast('Ready to AirDrop', CupertinoIcons.radiowaves_right),
          ),
          GlassMenuItem(
            title: 'Messages',
            icon: const Icon(CupertinoIcons.chat_bubble_fill),
            onTap: () => _showToast(
              'Shared to Messages',
              CupertinoIcons.chat_bubble_fill,
            ),
          ),
          GlassMenuItem(
            title: 'Copy Link',
            icon: const Icon(CupertinoIcons.link),
            onTap: () => _showToast('Link copied', CupertinoIcons.link),
          ),
        ],
      ),
      const GlassMenuDivider(),
      GlassPalettePicker<DunesGlassFinish>(
        value: _finish,
        onChanged: (next) {
          HapticFeedback.selectionClick();
          setState(() => _finish = next);
        },
        options: const [
          GlassPaletteOption.color(
            value: DunesGlassFinish.clearCrystal,
            color: Color(0xFFE9ECF2),
            semanticLabel: 'Clear Crystal',
          ),
          GlassPaletteOption.color(
            value: DunesGlassFinish.frosted,
            color: Color(0xFFB3BCCB),
            semanticLabel: 'Frosted Glass',
          ),
        ],
      ),
    ];
  }

  Widget _buildFolderPopoverContent(BuildContext context, VoidCallback close) {
    final primaryInk =
        _isDark ? CupertinoColors.white : const Color(0xFF111318);
    final secondaryInk =
        _isDark ? const Color(0x99FFFFFF) : const Color(0x80111318);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'MOVE TO FOLDER',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.0,
              color: secondaryInk,
            ),
          ),
          const SizedBox(height: 10),
          for (var i = 0; i < _folders.length; i++) ...[
            if (i > 0)
              Container(
                height: 0.5,
                margin: const EdgeInsets.symmetric(vertical: 2),
                color: primaryInk.withValues(alpha: 0.10),
              ),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                final chosen = _folders[i].name;
                HapticFeedback.selectionClick();
                setState(() => _activeFolder = chosen);
                close();
                _showToast('Moved to $chosen', CupertinoIcons.folder);
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 9),
                child: Row(
                  children: [
                    Icon(_folders[i].icon, size: 18, color: primaryInk),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Text(
                        _folders[i].name,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: _activeFolder == _folders[i].name
                              ? FontWeight.w600
                              : FontWeight.w400,
                          color: primaryInk,
                        ),
                      ),
                    ),
                    Text(
                      '${_folders[i].count}',
                      style: TextStyle(fontSize: 13, color: secondaryInk),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 16,
                      child: _activeFolder == _folders[i].name
                          ? Icon(
                              CupertinoIcons.checkmark,
                              size: 15,
                              color: primaryInk,
                            )
                          : null,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // UI Builders
  // ---------------------------------------------------------------------------

  Widget _buildMinimalTopChrome(BuildContext context) {
    final ink = _adaptiveInk;
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 0),
          child: Row(
            children: [
              GlassIconButton(
                icon: const Icon(CupertinoIcons.chevron_back),
                iconColor: ink,
                size: 42,
                iconSize: 20,
                useOwnLayer: true,
                quality: GlassQuality.premium,
                settings: _activeGlassSettings,
                semanticLabel: 'Back',
                onPressed: () => Navigator.of(context).maybePop(),
              ),
              const Spacer(),
              GlassIconButton(
                icon: Icon(
                  _isDark ? CupertinoIcons.sun_max : CupertinoIcons.moon,
                ),
                iconColor: ink,
                size: 42,
                iconSize: 19,
                useOwnLayer: true,
                quality: GlassQuality.premium,
                settings: _activeGlassSettings,
                semanticLabel: _isDark
                    ? 'Switch to Alabaster Day'
                    : 'Switch to Obsidian Night',
                onPressed: _toggleDaylight,
              ),
              const SizedBox(width: 10),
              GlassMenu(
                menuWidth: 248,
                quality: GlassQuality.premium,
                settings: _overlaySettings,
                triggerBuilder: (context, toggleMenu) => GlassIconButton(
                  icon: const Icon(CupertinoIcons.ellipsis),
                  iconColor: ink,
                  size: 42,
                  iconSize: 20,
                  useOwnLayer: true,
                  quality: GlassQuality.premium,
                  settings: _activeGlassSettings,
                  semanticLabel: 'Keynote controls',
                  onPressed: toggleMenu,
                ),
                items: [
                  GlassMenuItem(
                    title: _tourRunning
                        ? 'Stop Keynote Tour'
                        : 'Play Keynote Tour',
                    icon: Icon(
                      _tourRunning
                          ? CupertinoIcons.stop_fill
                          : CupertinoIcons.play_fill,
                    ),
                    onTap: () {
                      if (_tourRunning) {
                        _stopKeynoteTour(resetDroplet: true);
                      } else {
                        _startKeynoteTour();
                      }
                    },
                  ),
                  const GlassMenuDivider(),
                  GlassMenuItem(
                    title: 'Clear Crystal',
                    icon: const Icon(CupertinoIcons.drop),
                    semanticsSelected: _finish == DunesGlassFinish.clearCrystal,
                    trailing: _finish == DunesGlassFinish.clearCrystal
                        ? const Icon(CupertinoIcons.checkmark, size: 15)
                        : null,
                    onTap: () =>
                        setState(() => _finish = DunesGlassFinish.clearCrystal),
                  ),
                  GlassMenuItem(
                    title: 'Frosted Glass',
                    icon: const Icon(CupertinoIcons.sparkles),
                    semanticsSelected: _finish == DunesGlassFinish.frosted,
                    trailing: _finish == DunesGlassFinish.frosted
                        ? const Icon(CupertinoIcons.checkmark, size: 15)
                        : null,
                    onTap: () =>
                        setState(() => _finish = DunesGlassFinish.frosted),
                  ),
                  const GlassMenuDivider(),
                  GlassMenuItem(
                    title: 'Clean Keynote Shot',
                    icon: const Icon(CupertinoIcons.camera_viewfinder),
                    onTap: () {
                      HapticFeedback.lightImpact();
                      setState(() => _cleanCapture = true);
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Ephemeral minimal sky-scrub indicator — ONLY visible while actively
  /// scrubbing daylight across the upper sky, completely invisible at rest.
  Widget _buildEphemeralDaylightScrubIndicator() {
    final ink = _adaptiveInk;
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: IgnorePointer(
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.only(top: 64),
            child: Center(
              child: AnimatedOpacity(
                duration: const Duration(milliseconds: 220),
                opacity: _scrubbingSky ? 1.0 : 0.0,
                child: Container(
                  width: 132,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: (_isDark
                            ? CupertinoColors.black
                            : CupertinoColors.white)
                        .withValues(alpha: 0.22),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: ink.withValues(alpha: 0.16),
                      width: 0.75,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(CupertinoIcons.sun_max, size: 13, color: ink),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(2),
                          child: Container(
                            height: 3,
                            color: ink.withValues(alpha: 0.18),
                            alignment: Alignment.centerLeft,
                            child: FractionallySizedBox(
                              widthFactor: _daylight.clamp(0.05, 1.0),
                              child: Container(color: ink),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Icon(CupertinoIcons.moon, size: 12, color: ink),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Shared GPU metaball layer hosting ALL floating crystal glass shapes:
  /// - Shape 0: Bottom-left 3-action pill (`[trash | folder | reply]`)
  /// - Shape 1: Bottom-right draggable circular `[compose]` orb
  /// - Shape 2: Touch-spawned liquid crystal droplet (active while touching dunes)
  ///
  /// Because all three are `AdaptiveGlass.grouped` inside one
  /// `AdaptiveLiquidGlassLayer(blendAmount: 40)`, dragging either the droplet
  /// or the compose orb near another piece pulls a real GPU refractive mercury
  /// glass bridge with continuous Fresnel rim lighting.
  Widget _buildSharedMetaballLayer(Size size, double bottomSafe) {
    final ink = _adaptiveInk;
    final pill = _pillRect(size, bottomSafe);
    final orbHome = _orbHomeRect(size, bottomSafe);
    final orbCenter = orbHome.center + _orbOffset;
    final orbDiameter = _kChromeHeight * (_orbDragging ? 1.12 : 1.0);

    final dropletScale = _dropletScaleController.value;
    final showDroplet = dropletScale > 0.015;
    final speed = _dropletVelocity.distance.clamp(0.0, 24.0) / 24.0;
    final stretchX = 1.0 +
        (_dropletVelocity.dx.abs() > _dropletVelocity.dy.abs() ? 0.14 : -0.06) *
            speed;
    final stretchY = 1.0 +
        (_dropletVelocity.dy.abs() >= _dropletVelocity.dx.abs()
                ? 0.14
                : -0.06) *
            speed;
    final dropletW = _kDropletBaseDiameter * dropletScale * stretchX;
    final dropletH = _kDropletBaseDiameter * dropletScale * stretchY;

    final isScrubbingPill = _pillScrubX != null;
    final scrubLensLeft = isScrubbingPill
        ? (_pillScrubX! - 29.0).clamp(4.0, _kPillWidth - 62.0)
        : 0.0;

    return Positioned.fill(
      child: AdaptiveLiquidGlassLayer(
        quality: GlassQuality.premium,
        blendAmount: _kBlendAmount,
        settings: _activeGlassSettings,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            // ── Shape 0: Bottom-left 3-action crystal pill ─────────────────────
            Positioned(
              left: pill.left,
              top: pill.top,
              width: pill.width,
              height: pill.height,
              child: AnimatedScale(
                duration: const Duration(milliseconds: 160),
                curve: Curves.easeOutCubic,
                scale: isScrubbingPill ? 1.035 : 1.0,
                child: GlassMenu(
                  controller: _replyMenuController,
                  menuWidth: 248,
                  settings: _overlaySettings,
                  quality: GlassQuality.premium,
                  items: _buildReplyMenuItems(),
                  triggerBuilder: (menuContext, toggleMenu) {
                    Widget buildPillSlotGlyph(int index, IconData icon) {
                      final isScrubbed = _pillScrubIndex == index;
                      final isPressed =
                          !isScrubbingPill && _pressedPillIndex == index;
                      return Center(
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 120),
                          curve: Curves.easeOutCubic,
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: isPressed
                                ? (_isDark
                                        ? CupertinoColors.white
                                        : CupertinoColors.black)
                                    .withValues(alpha: _isDark ? 0.14 : 0.08)
                                : const Color(0x00000000),
                          ),
                          child: Center(
                            child: AnimatedScale(
                              duration: const Duration(milliseconds: 130),
                              curve: Curves.easeOutBack,
                              scale:
                                  isScrubbed ? 1.18 : (isPressed ? 0.88 : 1.0),
                              child: Icon(
                                icon,
                                size: 23,
                                color: ink,
                              ),
                            ),
                          ),
                        ),
                      );
                    }

                    return GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onHorizontalDragStart: (d) {
                        _cancelKeynoteTourIfRunning();
                        _updatePillScrub(d.localPosition.dx);
                      },
                      onHorizontalDragUpdate: (d) =>
                          _updatePillScrub(d.localPosition.dx),
                      onHorizontalDragEnd: (_) => _endPillScrub(trigger: true),
                      onHorizontalDragCancel: () =>
                          _endPillScrub(trigger: false),
                      child: AdaptiveGlass.grouped(
                        shape: const LiquidRoundedRectangle(
                          borderRadius: 27.5,
                        ),
                        quality: GlassQuality.premium,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            // Zero-nested-glass specular scrub lens pill
                            // (active only while finger-scrubbing across
                            // the 3 icons).
                            if (isScrubbingPill)
                              Positioned(
                                left: scrubLensLeft,
                                top: 4,
                                width: 58,
                                height: _kChromeHeight - 8,
                                child: IgnorePointer(
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      color: CupertinoColors.white.withValues(
                                        alpha: _isDark ? 0.22 : 0.44,
                                      ),
                                      borderRadius: BorderRadius.circular(23.5),
                                      border: Border.all(
                                        color: CupertinoColors.white.withValues(
                                          alpha: _isDark ? 0.32 : 0.78,
                                        ),
                                        width: 0.9,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            Row(
                              children: [
                                // Slot 0: Trash (centered iOS 27 GlassDialog
                                // floating over the dune crest).
                                Expanded(
                                  child: Listener(
                                    behavior: HitTestBehavior.translucent,
                                    onPointerDown: (_) =>
                                        setState(() => _pressedPillIndex = 0),
                                    onPointerUp: (_) => _clearPillPress(),
                                    onPointerCancel: (_) => _clearPillPress(),
                                    child: Semantics(
                                      button: true,
                                      label: 'Move to Trash',
                                      child: GestureDetector(
                                        behavior: HitTestBehavior.opaque,
                                        onTap: _confirmTrash,
                                        child: buildPillSlotGlyph(
                                          0,
                                          CupertinoIcons.trash,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                // Slot 1: Folder (arrowed GlassPopover)
                                Expanded(
                                  child: Listener(
                                    behavior: HitTestBehavior.translucent,
                                    onPointerDown: (_) =>
                                        setState(() => _pressedPillIndex = 1),
                                    onPointerUp: (_) => _clearPillPress(),
                                    onPointerCancel: (_) => _clearPillPress(),
                                    child: GlassPopover(
                                      controller: _folderPopoverController,
                                      showArrow: true,
                                      arrowEdge: GlassPopoverArrowEdge.bottom,
                                      popoverWidth: 256,
                                      settings: _overlaySettings,
                                      quality: GlassQuality.premium,
                                      semanticLabel: 'Organize folder',
                                      trigger: SizedBox.expand(
                                        child: buildPillSlotGlyph(
                                          1,
                                          CupertinoIcons.folder,
                                        ),
                                      ),
                                      contentBuilder:
                                          _buildFolderPopoverContent,
                                    ),
                                  ),
                                ),
                                // Slot 2: Reply (whole-pill morphing GlassMenu)
                                Expanded(
                                  child: Listener(
                                    behavior: HitTestBehavior.translucent,
                                    onPointerDown: (_) =>
                                        setState(() => _pressedPillIndex = 2),
                                    onPointerUp: (_) => _clearPillPress(),
                                    onPointerCancel: (_) => _clearPillPress(),
                                    child: Semantics(
                                      button: true,
                                      label: 'Reply actions',
                                      child: GestureDetector(
                                        behavior: HitTestBehavior.opaque,
                                        onTap: () {
                                          _cancelKeynoteTourIfRunning();
                                          toggleMenu();
                                        },
                                        child: buildPillSlotGlyph(
                                          2,
                                          CupertinoIcons.reply,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),

            // ── Shape 1: Draggable circular compose orb ──────────────────────
            // Tap to morph into the fitted editorial composer sheet; drag left
            // toward the 3-action pill to mercury-fuse them into one glass bar!
            Positioned(
              left: orbCenter.dx - orbDiameter * 0.5,
              top: orbCenter.dy - orbDiameter * 0.5,
              width: orbDiameter,
              height: orbDiameter,
              child: GlassMorphTrigger(
                builder: (triggerContext, anchor) {
                  _composeTriggerContext = triggerContext;
                  _composeAnchor = anchor;
                  return Semantics(
                    button: true,
                    label: 'Compose note',
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => _openComposeSheet(triggerContext, anchor),
                      onPanDown: _onOrbPanDown,
                      onPanStart: _onOrbPanStart,
                      onPanUpdate: _onOrbPanUpdate,
                      onPanEnd: (_) => _onOrbPanEnd(),
                      onPanCancel: _onOrbPanEnd,
                      child: AdaptiveGlass.grouped(
                        shape: const LiquidOval(),
                        quality: GlassQuality.premium,
                        child: Center(
                          child: AnimatedScale(
                            duration: const Duration(milliseconds: 140),
                            scale: _orbDragging ? 1.10 : 1.0,
                            child: Icon(
                              CupertinoIcons.square_pencil,
                              size: 23,
                              color: ink,
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),

            // ── Shape 2: Touch-spawned crystal droplet over the dunes ────────
            // Unmounted at rest (0 SDF slots); blooms under your finger and
            // metaball-merges into the pill or compose orb on proximity!
            if (showDroplet)
              Positioned(
                left: _dropletCenter.dx - dropletW * 0.5,
                top: _dropletCenter.dy - dropletH * 0.5,
                width: dropletW,
                height: dropletH,
                child: IgnorePointer(
                  child: AdaptiveGlass.grouped(
                    shape: const LiquidOval(),
                    quality: GlassQuality.premium,
                    child: const SizedBox.expand(),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final bottomSafe = MediaQuery.paddingOf(context).bottom;
    _bottomSafe = bottomSafe;

    return AnimatedBuilder(
      animation: Listenable.merge([
        _daylightController,
        _dropletScaleController,
      ]),
      builder: (context, _) {
        final daylight = _daylight;
        final isDark = _isDark;
        final brightness = isDark ? Brightness.dark : Brightness.light;

        return GlassTheme(
          data: GlassThemeData.ios27(brightness: brightness),
          child: CupertinoTheme(
            data: CupertinoThemeData(
              brightness: brightness,
              primaryColor:
                  isDark ? const Color(0xFFE5E7EB) : const Color(0xFF14161A),
            ),
            child: AnnotatedRegion<SystemUiOverlayStyle>(
              value: isDark
                  ? SystemUiOverlayStyle.light
                  : SystemUiOverlayStyle.dark,
              child: CupertinoPageScaffold(
                backgroundColor:
                    isDark ? const Color(0xFF0E1015) : const Color(0xFFDCE0E6),
                child: LayoutBuilder(
                  builder: (themedContext, constraints) {
                    _themedContext = themedContext;
                    _viewportSize = constraints.biggest;
                    final skyCutoffY = constraints.maxHeight * 0.30;

                    return Stack(
                      fit: StackFit.expand,
                      children: [
                        // ── Layer 0: Dynamic Alabaster ↔ Obsidian Dunes ──────
                        // Interactive canvas gestures live here so bottom
                        // glass chrome & top bar win hit-testing naturally.
                        GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onDoubleTap: _cleanCapture
                              ? () {
                                  HapticFeedback.lightImpact();
                                  setState(() => _cleanCapture = false);
                                }
                              : null,
                          onPanDown: (details) {
                            if (details.localPosition.dy < skyCutoffY) {
                              _cancelKeynoteTourIfRunning();
                              setState(() => _scrubbingSky = true);
                            } else {
                              _spawnDropletAt(details.localPosition);
                            }
                          },
                          onPanUpdate: (details) {
                            if (_scrubbingSky) {
                              final delta = details.delta.dx /
                                  math.max(180.0, constraints.maxWidth * 0.65);
                              _daylightController.value =
                                  (_daylightController.value + delta)
                                      .clamp(0.0, 1.0);
                            } else if (_dropletActive) {
                              _moveDropletTo(
                                details.localPosition,
                                details.delta,
                              );
                            }
                          },
                          onPanEnd: (_) {
                            if (_scrubbingSky) {
                              setState(() => _scrubbingSky = false);
                            }
                            _releaseDroplet();
                          },
                          onPanCancel: () {
                            if (_scrubbingSky) {
                              setState(() => _scrubbingSky = false);
                            }
                            _releaseDroplet();
                          },
                          child: AnimatedBuilder(
                            animation: _driftController,
                            builder: (context, child) {
                              final phase = reduceMotion
                                  ? 0.0
                                  : _driftController.value * 2.0 * math.pi;
                              final driftX =
                                  reduceMotion ? 0.0 : math.sin(phase) * 7.0;
                              final driftY = reduceMotion
                                  ? 0.0
                                  : math.cos(phase * 0.7) * 5.0;
                              return Transform.translate(
                                offset: Offset(driftX, driftY),
                                child: Transform.scale(
                                  scale: 1.08,
                                  child: child,
                                ),
                              );
                            },
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                Image.asset(
                                  'assets/images/alabaster_dunes.jpg',
                                  fit: BoxFit.cover,
                                  width: double.infinity,
                                  height: double.infinity,
                                ),
                                if (daylight > 0.001)
                                  Opacity(
                                    opacity: daylight,
                                    child: Image.asset(
                                      'assets/images/obsidian_dunes.jpg',
                                      fit: BoxFit.cover,
                                      width: double.infinity,
                                      height: double.infinity,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),

                        // ── Layer 1: Shared GPU Metaball Crystal Chrome ──────
                        _buildSharedMetaballLayer(
                          constraints.biggest,
                          bottomSafe,
                        ),

                        // ── Layer 2: Ephemeral sky daylight scrub hairline ───
                        _buildEphemeralDaylightScrubIndicator(),

                        // ── Layer 3: Ultra-minimal top bar (hidden in clean) ─
                        if (!_cleanCapture) _buildMinimalTopChrome(context),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
