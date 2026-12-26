/// Takt — Braun / Dieter Rams Workout & Rituals Timer Showcase
///
/// Replicates the viral iOS 26/27 Braun floating Liquid Glass tab bar and its
/// 4 bespoke mechanical micro-animated icons (`Timer · Routines · Clock ·
/// Settings`) using 100% public `liquid_glass_widgets` APIs:
///
///  * **4 Precision Mechanical Tab Icons ([BraunTabIconController])** —
///    120 Hz `CustomPainter` icons driven from a shared parent controller so
///    the resting row and lifted `LensContentWarp` magnified copy stay 100%
///    synchronised with zero restarts during sweeps or finger-scrubbing:
///      1. `Timer` — open 240° rotary ring whose vermilion arc sweeps clockwise
///         from `12:00 → 4:25` to kiss the center pointer needle.
///      2. `Routines` — 2×2 rounded-square grid whose top-left tile pops with
///         spring impulse and illuminates vermilion-orange.
///      3. `Clock` — solid matte dial whose white minute hand sweeps 360°
///         clockwise while a thin vermilion second hand emerges and sweeps
///         360° to settle at `7:30`.
///      4. `Settings` — 20-tooth knurled rotary knob rotating clockwise ~46°
///         with spring overshoot while its radial notch glows vermilion-orange.
///  * **Tactile Rotary Timer & Live `bottomAccessory` Capsule** — Drag the
///    machined bezel with haptic minute detents, switch between Countdown,
///    HIIT Intervals, and Stopwatch, and keep a live floating session pill
///    above [GlassTabBar.bottom] while browsing other tabs.
///  * **Pastel Bento Routines Grid** — Blush-pink `1.00 hrs` Strength dumbbell
///    card & butter-cream Mobility card scrolling right behind the frosted
///    floating tab bar, with `GlassMorphTrigger` → fitted `GlassModalSheet`
///    routine builder and `GlassContextMenu` long-press actions.
///  * **Braun Analog Clock & Studio Settings** — 120 Hz sweeping/ticking analog
///    dial, live Alabaster Light ↔ Matte Graphite Dark appearance toggle,
///    inline `GlassPalettePicker` accent swatches, Slow-Mo (`0.38×`) inspection
///    mode, and hands-free Showcase Tour.
///
/// Run standalone:
/// ```bash
/// cd example && flutter run -t lib/takt/takt_demo.dart
/// ```
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import 'models/takt_models.dart';
import 'pages/clock_page.dart';
import 'pages/routines_page.dart';
import 'pages/settings_page.dart';
import 'pages/timer_page.dart';
import 'theme/takt_theme.dart';
import 'widgets/braun_glyphs.dart';
import 'widgets/braun_tab_icons.dart';

export 'models/takt_models.dart';
export 'pages/clock_page.dart';
export 'pages/routines_page.dart';
export 'pages/settings_page.dart';
export 'pages/timer_page.dart';
export 'theme/takt_theme.dart';
export 'widgets/braun_glyphs.dart';
export 'widgets/braun_tab_icons.dart';

// Optional launch-time overrides for repeatable iOS Simulator captures:
//   flutter run -t lib/takt/takt_demo.dart --dart-define=TAKT_DARK=true
const bool _kTaktDark = bool.fromEnvironment('TAKT_DARK', defaultValue: false);
const int _kTaktTab = int.fromEnvironment('TAKT_TAB', defaultValue: 0);
const bool _kTaktSlowMo =
    bool.fromEnvironment('TAKT_SLOWMO', defaultValue: false);
const bool _kTaktReel = bool.fromEnvironment('TAKT_REEL', defaultValue: false);
const bool _kTaktTabReel =
    bool.fromEnvironment('TAKT_TAB_REEL', defaultValue: false);
const bool _kTaktPlayFirst =
    bool.fromEnvironment('TAKT_PLAY_FIRST', defaultValue: false);
const int _kTaktScroll = int.fromEnvironment('TAKT_SCROLL', defaultValue: 0);

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await LiquidGlassWidgets.initialize();

  runApp(
    LiquidGlassWidgets.wrap(
      theme: const GlassThemeData.ios27(),
      child: TaktApp(
        initialBrightness: _kTaktDark ? Brightness.dark : Brightness.light,
        initialTab: _kTaktTab.clamp(0, 3),
        initialSlowMo: _kTaktSlowMo,
        autoReel: _kTaktReel,
        tabReel: _kTaktTabReel,
        autoPlayFirstRoutine: _kTaktPlayFirst,
        initialScroll: _kTaktScroll.toDouble(),
      ),
    ),
  );
}

/// Standalone root application for running Takt directly via
/// `flutter run -t lib/takt/takt_demo.dart`.
class TaktApp extends StatefulWidget {
  const TaktApp({
    super.key,
    this.initialBrightness = Brightness.light,
    this.initialAccent = TaktAccents.vermilion,
    this.initialTab = 0,
    this.initialSlowMo = false,
    this.autoReel = false,
    this.tabReel = false,
    this.autoPlayFirstRoutine = false,
    this.initialScroll = 0.0,
  });

  final Brightness initialBrightness;
  final Color initialAccent;
  final int initialTab;
  final bool initialSlowMo;
  final bool autoReel;
  final bool tabReel;
  final bool autoPlayFirstRoutine;
  final double initialScroll;

  @override
  State<TaktApp> createState() => _TaktAppState();
}

class _TaktAppState extends State<TaktApp> {
  late Brightness _brightness = widget.initialBrightness;
  late Color _accent = widget.initialAccent;

  @override
  Widget build(BuildContext context) {
    return GlassTheme(
      data: GlassThemeData.ios27(brightness: _brightness),
      child: CupertinoApp(
        title: 'Takt',
        debugShowCheckedModeBanner: false,
        theme: CupertinoThemeData(
          brightness: _brightness,
          primaryColor: _accent,
        ),
        home: TaktHomePage(
          brightness: _brightness,
          accent: _accent,
          initialTab: widget.initialTab,
          initialSlowMo: widget.initialSlowMo,
          autoReel: widget.autoReel,
          tabReel: widget.tabReel,
          autoPlayFirstRoutine: widget.autoPlayFirstRoutine,
          initialScroll: widget.initialScroll,
          onBrightnessChanged: (b) => setState(() => _brightness = b),
          onAccentChanged: (c) => setState(() => _accent = c),
        ),
      ),
    );
  }
}

/// Route-ready Takt showcase widget for pushing inside the Example Catalog
/// (`example/lib/main.dart`).
///
/// Defaults to Braun Alabaster Light mode (matching the reference clip) while
/// allowing live Light ↔ Dark switching and returning cleanly to the catalog.
class TaktDemo extends StatefulWidget {
  const TaktDemo({
    super.key,
    this.initialBrightness = Brightness.light,
    this.initialAccent = TaktAccents.vermilion,
    this.initialTab = 0,
  });

  final Brightness initialBrightness;
  final Color initialAccent;
  final int initialTab;

  @override
  State<TaktDemo> createState() => _TaktDemoState();
}

class _TaktDemoState extends State<TaktDemo> {
  late Brightness _brightness = widget.initialBrightness;
  late Color _accent = widget.initialAccent;

  @override
  Widget build(BuildContext context) {
    final parentTheme = GlassTheme.maybeOf(context)?.data;
    final localTheme = (parentTheme ?? const GlassThemeData.ios27())
        .copyWith(brightness: _brightness);

    return GlassTheme(
      data: localTheme,
      child: CupertinoTheme(
        data: CupertinoThemeData(
          brightness: _brightness,
          primaryColor: _accent,
        ),
        child: TaktHomePage(
          brightness: _brightness,
          accent: _accent,
          initialTab: widget.initialTab,
          onBrightnessChanged: (b) => setState(() => _brightness = b),
          onAccentChanged: (c) => setState(() => _accent = c),
          onExit: Navigator.of(context).canPop()
              ? () => Navigator.of(context).pop()
              : null,
        ),
      ),
    );
  }
}

/// Main 4-tab Braun instrument host (`Timer · Routines · Clock · Settings`).
class TaktHomePage extends StatefulWidget {
  const TaktHomePage({
    super.key,
    required this.brightness,
    required this.accent,
    required this.onBrightnessChanged,
    required this.onAccentChanged,
    this.initialTab = 0,
    this.initialSlowMo = false,
    this.autoReel = false,
    this.tabReel = false,
    this.autoPlayFirstRoutine = false,
    this.initialScroll = 0.0,
    this.onExit,
  });

  final Brightness brightness;
  final Color accent;
  final ValueChanged<Brightness> onBrightnessChanged;
  final ValueChanged<Color> onAccentChanged;
  final int initialTab;
  final bool initialSlowMo;
  final bool autoReel;
  final bool tabReel;
  final bool autoPlayFirstRoutine;
  final double initialScroll;
  final VoidCallback? onExit;

  @override
  State<TaktHomePage> createState() => _TaktHomePageState();
}

class _TaktHomePageState extends State<TaktHomePage>
    with TickerProviderStateMixin {
  late int _selectedTab = widget.initialTab.clamp(0, 3);
  late final BraunTabIconController _iconController;
  final GlassMenuController _studioMenuController = GlassMenuController();
  final GlobalKey _tabBarKey = GlobalKey();
  final GlassTabBarMinimizeController _minimizeController =
      GlassTabBarMinimizeController(
    behavior: GlassBarMinimizeBehavior.never,
  );
  late final List<ScrollController> _scrollControllers =
      List<ScrollController>.generate(4, (_) => ScrollController());

  // Preferences.
  TaktSecondHandStyle _secondHandStyle = TaktSecondHandStyle.sweep;
  TaktClockDialStyle _dialStyle = TaktClockDialStyle.classic12;
  bool _hapticsEnabled = true;
  late bool _slowMoIcons = widget.initialSlowMo;

  // Routines library.
  late final List<TaktRoutine> _routines = createDefaultRoutines().toList();

  // Live timer engine (Ticker runs ONLY while `_isRunning` is true).
  late final Ticker _timerTicker;
  Duration _lastTickElapsed = Duration.zero;
  TaktTimerMode _timerMode = TaktTimerMode.countdown;
  bool _isRunning = false;
  int _totalSeconds = 25 * 60;
  double _remainingSeconds = 25 * 60;
  int _elapsedMilliseconds = 0;
  int _hiitWorkSeconds = 40;
  int _hiitRestSeconds = 20;
  int _hiitRounds = 12;
  int _currentRound = 1;
  bool _isRestPhase = false;
  final List<Duration> _laps = <Duration>[];
  TaktRoutine? _activeRoutine;

  // Optional hands-free showcase tour cycling tabs like the viral clip.
  Timer? _tourTimer;
  bool _tourRunning = false;

  @override
  void initState() {
    super.initState();
    _iconController = BraunTabIconController(
      vsync: this,
      initialIndex: _selectedTab,
      slowMo: _slowMoIcons,
    );
    _timerTicker = createTicker(_onTimerTick);

    if (widget.autoReel) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _startShowcaseTour();
      });
    }
    if (widget.tabReel) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _runTabBarReel();
      });
    }
    if (widget.autoPlayFirstRoutine && _routines.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _loadRoutine(_routines.first, autoStart: true);
        if (widget.initialScroll > 0) {
          final ctrl = _scrollControllers[_selectedTab];
          if (ctrl.hasClients) {
            ctrl.jumpTo(
              widget.initialScroll.clamp(0, ctrl.position.maxScrollExtent),
            );
            _minimizeController.minimize();
          }
        }
      });
    } else if (widget.initialScroll > 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final ctrl = _scrollControllers[_selectedTab];
        if (ctrl.hasClients) {
          ctrl.jumpTo(
            widget.initialScroll.clamp(0, ctrl.position.maxScrollExtent),
          );
        }
      });
    }
  }

  void _syncMinimizeBehavior() {
    // Only minimize on scroll when a timer is actively running on another page
    // (Routines / Clock / Settings) so the live workout capsule docks inline
    // beside the 50 pt Braun circle — never collapse into a lonely orphan dot
    // on Timer or when no timer is running.
    final shouldMinimize = _selectedTab != 0 && _isRunning;
    _minimizeController.behavior = shouldMinimize
        ? GlassBarMinimizeBehavior.onScrollDown
        : GlassBarMinimizeBehavior.never;
  }

  @override
  void dispose() {
    _tourTimer?.cancel();
    _timerTicker.dispose();
    _iconController.dispose();
    _minimizeController.dispose();
    for (final c in _scrollControllers) {
      c.dispose();
    }
    super.dispose();
  }

  // ── Tab selection & Showcase Tour ────────────────────────────────────────

  void _selectTab(int index, {bool fromTour = false}) {
    if (!fromTour && _tourRunning) {
      _stopShowcaseTour();
    }
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (_hapticsEnabled && !fromTour && index != _selectedTab) {
      HapticFeedback.selectionClick();
    }
    _minimizeController.expand();
    setState(() => _selectedTab = index);
    _syncMinimizeBehavior();
    _iconController.selectTab(
      index,
      reduceMotion: reduceMotion,
      replay: !fromTour,
    );
  }

  void _startShowcaseTour() {
    _tourTimer?.cancel();
    _minimizeController.expand();
    setState(() => _tourRunning = true);
    final intervalMs = _slowMoIcons ? 2150 : 1400;
    // Kick immediately to the next tab so the user sees feedback right away.
    _selectTab((_selectedTab + 1) % 4, fromTour: true);
    _tourTimer = Timer.periodic(Duration(milliseconds: intervalMs), (_) {
      if (!mounted) return;
      _selectTab((_selectedTab + 1) % 4, fromTour: true);
    });
  }

  void _stopShowcaseTour() {
    _tourTimer?.cancel();
    _tourTimer = null;
    if (_tourRunning && mounted) {
      setState(() => _tourRunning = false);
    }
  }

  void _toggleShowcaseTour() {
    if (_tourRunning) {
      _stopShowcaseTour();
    } else {
      _startShowcaseTour();
    }
  }

  void _setSlowMo(bool enabled) {
    setState(() => _slowMoIcons = enabled);
    _iconController.setSlowMo(enabled);
    if (_tourRunning) {
      _startShowcaseTour();
    }
  }

  /// Choreographed macro tab-bar showcase reel for README captures
  /// (`--dart-define=TAKT_DARK=false --dart-define=TAKT_TAB=1 --dart-define=TAKT_TAB_REEL=true`).
  ///
  /// Uses real synthetic pointer taps and a slow finger-scrub across the live
  /// [GlassTabBar] so the lifted chromatic lens, pastel card refraction, and
  /// all 4 custom Braun mechanical icon animations loop seamlessly.
  Future<void> _runTabBarReel() async {
    final clock = Stopwatch()..start();
    Future<void> pause(int ms) =>
        Future<void>.delayed(Duration(milliseconds: ms));

    Offset? tabCenter(int index) {
      final renderObj = _tabBarKey.currentContext?.findRenderObject();
      if (renderObj is! RenderBox || !renderObj.hasSize) return null;
      final origin = renderObj.localToGlobal(Offset.zero);
      final size = renderObj.size;
      const hPad = 20.0;
      const vPad = 14.0;
      const barH = 62.0;
      final pillW = size.width - hPad * 2;
      final x = origin.dx + hPad + pillW * ((index + 0.5) / 4.0);
      final y = origin.dy + size.height - vPad - barH / 2.0;
      return Offset(x, y);
    }

    Future<void> tapTab(int pointer, int index, {int holdMs = 150}) async {
      final pos = tabCenter(index);
      if (pos == null) return;
      WidgetsBinding.instance.handlePointerEvent(
        PointerDownEvent(
          timeStamp: clock.elapsed,
          pointer: pointer,
          position: pos,
        ),
      );
      await pause(holdMs);
      if (!mounted) return;
      WidgetsBinding.instance.handlePointerEvent(
        PointerUpEvent(
          timeStamp: clock.elapsed,
          pointer: pointer,
          position: pos,
        ),
      );
    }

    Future<void> glidePointer(
      int pointer,
      Offset from,
      Offset to,
      int durationMs,
    ) async {
      const stepMs = 16;
      final steps = (durationMs / stepMs).round().clamp(1, 400);
      var prev = from;
      for (var i = 1; i <= steps; i++) {
        await pause(stepMs);
        if (!mounted) return;
        final t = Curves.easeInOutSine.transform(i / steps);
        final next = Offset.lerp(from, to, t)!;
        WidgetsBinding.instance.handlePointerEvent(
          PointerMoveEvent(
            timeStamp: clock.elapsed,
            pointer: pointer,
            position: next,
            delta: next - prev,
          ),
        );
        prev = next;
      }
    }

    // 1. Hold briefly on Routines, then glide pastel bento cards behind the
    //    frosted floating tab bar so curved-rim colour refraction shines.
    await pause(1100);
    if (!mounted) return;
    final routinesScroll = _scrollControllers[1];
    if (routinesScroll.hasClients) {
      await routinesScroll.animateTo(
        220,
        duration: const Duration(milliseconds: 1900),
        curve: Curves.easeInOutSine,
      );
    }
    await pause(350);
    if (!mounted) return;

    // 2. Tap Clock -> lifted chromatic lens + 360° minute & vermilion second sweep.
    await tapTab(71, 2);
    await pause(1750);
    if (!mounted) return;

    // 3. Tap Settings -> lifted chromatic lens + CNC fluted knob detent click
    //    right over the giant curved `12` Braun dial crown.
    await tapTab(72, 3);
    await pause(1900);
    if (!mounted) return;

    // 4. Tap Timer -> full-width chromatic lens flight across the bar + silky
    //    860 ms S-curve vermilion arc sweeping 12:00 -> 4:24.
    await tapTab(73, 0);
    await pause(2000);
    if (!mounted) return;

    // 5. Slow finger-scrub lens drag from Timer -> Routines bending both labels
    //    through the magnified crystal droplet, releasing into the 1.22x
    //    vermilion tile pop while returning Routines cleanly to top for looping.
    final from = tabCenter(0);
    final to = tabCenter(1);
    if (from != null && to != null) {
      const dragPtr = 74;
      WidgetsBinding.instance.handlePointerEvent(
        PointerDownEvent(
          timeStamp: clock.elapsed,
          pointer: dragPtr,
          position: from,
        ),
      );
      await pause(340);
      if (!mounted) return;
      await glidePointer(dragPtr, from, to, 1300);
      await pause(180);
      if (!mounted) return;
      WidgetsBinding.instance.handlePointerEvent(
        PointerUpEvent(
          timeStamp: clock.elapsed,
          pointer: dragPtr,
          position: to,
        ),
      );
    }
    await pause(500);
    if (!mounted) return;
    if (routinesScroll.hasClients) {
      await routinesScroll.animateTo(
        0,
        duration: const Duration(milliseconds: 900),
        curve: Curves.easeOutCubic,
      );
    }
  }

  // ── Timer engine ─────────────────────────────────────────────────────────

  void _onTimerTick(Duration elapsed) {
    final dtMs = (elapsed - _lastTickElapsed).inMilliseconds;
    _lastTickElapsed = elapsed;
    if (dtMs <= 0 || !_isRunning) return;

    final dtSec = dtMs / 1000.0;
    var finished = false;
    setState(() {
      switch (_timerMode) {
        case TaktTimerMode.countdown:
          _remainingSeconds = (_remainingSeconds - dtSec).clamp(0.0, 359999.0);
          if (_remainingSeconds <= 0.0) {
            finished = true;
            _isRunning = false;
          }
        case TaktTimerMode.hiit:
          _remainingSeconds = (_remainingSeconds - dtSec).clamp(0.0, 359999.0);
          if (_remainingSeconds <= 0.0) {
            finished = _advanceHiitPhase();
            if (finished) _isRunning = false;
          }
        case TaktTimerMode.stopwatch:
          _elapsedMilliseconds += dtMs;
      }
    });
    if (finished) {
      _finishSession();
    }
  }

  /// Advances the HIIT state machine and returns `true` when the final round
  /// has completed.
  bool _advanceHiitPhase() {
    if (_hapticsEnabled) {
      HapticFeedback.mediumImpact();
    }
    if (!_isRestPhase) {
      if (_currentRound >= _hiitRounds) {
        return true;
      }
      _isRestPhase = true;
      _remainingSeconds = _hiitRestSeconds.toDouble();
    } else {
      _isRestPhase = false;
      _currentRound += 1;
      _remainingSeconds = _hiitWorkSeconds.toDouble();
    }
    return false;
  }

  void _finishSession() {
    _isRunning = false;
    _timerTicker.stop();
    _syncMinimizeBehavior();
    if (_hapticsEnabled) {
      HapticFeedback.heavyImpact();
    }
    final completedName = _activeRoutine?.title ?? _timerMode.label;
    GlassToast.show(
      context,
      message: '$completedName complete',
      type: GlassToastType.success,
      position: GlassToastPosition.top,
    );
  }

  void _setRunning(bool run) {
    if (run == _isRunning) return;
    if (_hapticsEnabled) {
      HapticFeedback.lightImpact();
    }
    setState(() {
      if (run) {
        if (_timerMode == TaktTimerMode.countdown && _remainingSeconds <= 0) {
          _remainingSeconds = _totalSeconds.toDouble();
        } else if (_timerMode == TaktTimerMode.hiit && _remainingSeconds <= 0) {
          _currentRound = 1;
          _isRestPhase = false;
          _remainingSeconds = _hiitWorkSeconds.toDouble();
        }
        _isRunning = true;
        _lastTickElapsed = Duration.zero;
        if (!_timerTicker.isActive) {
          _timerTicker.start();
        }
      } else {
        _isRunning = false;
        _timerTicker.stop();
      }
    });
    _syncMinimizeBehavior();
  }

  void _resetTimer() {
    if (_hapticsEnabled) {
      HapticFeedback.lightImpact();
    }
    _timerTicker.stop();
    setState(() {
      _isRunning = false;
      _elapsedMilliseconds = 0;
      _laps.clear();
      _currentRound = 1;
      _isRestPhase = false;
      _remainingSeconds = _timerMode == TaktTimerMode.hiit
          ? _hiitWorkSeconds.toDouble()
          : _totalSeconds.toDouble();
    });
    _syncMinimizeBehavior();
  }

  void _setTimerMode(TaktTimerMode mode) {
    if (_timerMode == mode) return;
    _timerTicker.stop();
    setState(() {
      _isRunning = false;
      _timerMode = mode;
      _currentRound = 1;
      _isRestPhase = false;
      _elapsedMilliseconds = 0;
      _laps.clear();
      _remainingSeconds = mode == TaktTimerMode.hiit
          ? _hiitWorkSeconds.toDouble()
          : _totalSeconds.toDouble();
    });
    _syncMinimizeBehavior();
  }

  void _setCountdownMinutes(int minutes) {
    final clamped = minutes.clamp(1, 120);
    setState(() {
      _timerMode = TaktTimerMode.countdown;
      _totalSeconds = clamped * 60;
      _remainingSeconds = _totalSeconds.toDouble();
      if (_activeRoutine != null &&
          _activeRoutine!.durationMinutes != clamped) {
        _activeRoutine = null;
      }
    });
  }

  void _bumpMinute() {
    if (_hapticsEnabled) HapticFeedback.selectionClick();
    setState(() {
      _totalSeconds = (_totalSeconds + 60).clamp(60, 120 * 60);
      _remainingSeconds = (_remainingSeconds + 60).clamp(0, 120 * 60);
    });
  }

  void _handleLapOrSkip() {
    if (_hapticsEnabled) HapticFeedback.selectionClick();
    if (_timerMode == TaktTimerMode.stopwatch) {
      if (_elapsedMilliseconds > 0) {
        setState(() {
          _laps.add(Duration(milliseconds: _elapsedMilliseconds));
        });
      }
    } else if (_timerMode == TaktTimerMode.hiit) {
      var finished = false;
      setState(() {
        finished = _advanceHiitPhase();
        if (finished) _isRunning = false;
      });
      if (finished) _finishSession();
    }
  }

  void _updateHiit({int? workSec, int? restSec, int? rounds}) {
    setState(() {
      if (workSec != null) _hiitWorkSeconds = workSec;
      if (restSec != null) _hiitRestSeconds = restSec;
      if (rounds != null) _hiitRounds = rounds;
      if (!_isRunning && _timerMode == TaktTimerMode.hiit) {
        _currentRound = 1;
        _isRestPhase = false;
        _remainingSeconds = _hiitWorkSeconds.toDouble();
      }
    });
  }

  // ── Routines actions ─────────────────────────────────────────────────────

  void _loadRoutine(TaktRoutine routine, {required bool autoStart}) {
    final isSameRoutine = _activeRoutine?.id == routine.id;
    if (isSameRoutine && autoStart) {
      if (_isRunning) {
        _setRunning(false);
        return;
      }
      if (_timerSnapshot.hasActiveSession) {
        // Resume the paused routine right where it left off instead of wiping
        // elapsed workout progress back to the start.
        _setRunning(true);
        return;
      }
    }

    _timerTicker.stop();
    setState(() {
      _activeRoutine = routine;
      _timerMode = routine.mode;
      _isRunning = false;
      _currentRound = 1;
      _isRestPhase = false;
      if (routine.mode == TaktTimerMode.hiit) {
        _hiitWorkSeconds = routine.workSeconds;
        _hiitRestSeconds = routine.restSeconds;
        _hiitRounds = routine.rounds;
        _totalSeconds = routine.workSeconds;
        _remainingSeconds = routine.workSeconds.toDouble();
      } else {
        _totalSeconds = routine.durationMinutes * 60;
        _remainingSeconds = _totalSeconds.toDouble();
      }
    });

    if (autoStart) {
      _setRunning(true);
    } else {
      _syncMinimizeBehavior();
    }
  }

  void _openRoutineInTimer(TaktRoutine routine) {
    if (_activeRoutine?.id != routine.id) {
      _loadRoutine(routine, autoStart: false);
    }
    _selectTab(0);
  }

  void _addRoutine(TaktRoutine routine) {
    setState(() => _routines.insert(0, routine));
    GlassToast.show(
      context,
      message: 'Added ${routine.title}',
      type: GlassToastType.info,
      position: GlassToastPosition.top,
    );
  }

  void _duplicateRoutine(TaktRoutine routine) {
    final copy = routine.copyWith(
      id: '${routine.id}_${DateTime.now().microsecondsSinceEpoch}',
      title: '${routine.title} Copy',
    );
    final idx = _routines.indexWhere((r) => r.id == routine.id);
    setState(() => _routines.insert(idx + 1, copy));
  }

  void _deleteRoutine(TaktRoutine routine) {
    setState(() {
      _routines.removeWhere((r) => r.id == routine.id);
      if (_activeRoutine?.id == routine.id) {
        _activeRoutine = null;
      }
    });
  }

  TaktTimerSnapshot get _timerSnapshot => TaktTimerSnapshot(
        mode: _timerMode,
        isRunning: _isRunning,
        totalSeconds: _totalSeconds,
        remainingSeconds: _remainingSeconds,
        elapsedMilliseconds: _elapsedMilliseconds,
        hiitWorkSeconds: _hiitWorkSeconds,
        hiitRestSeconds: _hiitRestSeconds,
        hiitRounds: _hiitRounds,
        currentRound: _currentRound,
        isRestPhase: _isRestPhase,
        laps: _laps,
        activeRoutine: _activeRoutine,
      );

  List<GlassTab> _buildTabs(TaktPalette palette) {
    const double size = 26.0;
    return [
      GlassTab(
        label: 'Timer',
        semanticsIdentifier: 'takt_tab_timer',
        icon: BraunTimerTabIcon(
          progress: 0.0,
          inkColor: palette.ink,
          mutedTrackColor: palette.mutedInk,
          accentColor: palette.accent,
          size: size,
        ),
        activeIcon: BraunTimerTabIcon(
          animation: _iconController.animationFor(0),
          leadFraction: _iconController.leadFractionFor(0),
          inkColor: palette.ink,
          mutedTrackColor: palette.mutedInk,
          accentColor: palette.accent,
          size: size,
        ),
      ),
      GlassTab(
        label: 'Routines',
        semanticsIdentifier: 'takt_tab_routines',
        icon: BraunRoutinesTabIcon(
          progress: 0.0,
          inkColor: palette.ink,
          accentColor: palette.accent,
          size: size,
        ),
        activeIcon: BraunRoutinesTabIcon(
          animation: _iconController.animationFor(1),
          leadFraction: _iconController.leadFractionFor(1),
          inkColor: palette.ink,
          accentColor: palette.accent,
          size: size,
        ),
      ),
      GlassTab(
        label: 'Clock',
        semanticsIdentifier: 'takt_tab_clock',
        icon: BraunClockTabIcon(
          progress: 0.0,
          inkColor: palette.ink,
          knockoutColor: palette.knockout,
          accentColor: palette.accent,
          size: size,
        ),
        activeIcon: BraunClockTabIcon(
          animation: _iconController.animationFor(2),
          leadFraction: _iconController.leadFractionFor(2),
          inkColor: palette.ink,
          knockoutColor: palette.knockout,
          accentColor: palette.accent,
          size: size,
        ),
      ),
      GlassTab(
        label: 'Settings',
        semanticsIdentifier: 'takt_tab_settings',
        icon: BraunSettingsTabIcon(
          progress: 0.0,
          inkColor: palette.ink,
          knockoutColor: palette.knockout,
          accentColor: palette.accent,
          size: size,
        ),
        activeIcon: BraunSettingsTabIcon(
          animation: _iconController.animationFor(3),
          leadFraction: _iconController.leadFractionFor(3),
          inkColor: palette.ink,
          knockoutColor: palette.knockout,
          accentColor: palette.accent,
          size: size,
        ),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final palette = TaktPalette(
      brightness: widget.brightness,
      accent: widget.accent,
    );
    final snapshot = _timerSnapshot;
    final showMiniBar = _selectedTab != 0 && snapshot.hasActiveSession;

    return GlassScaffold(
      backgroundColor: palette.canvas,
      background: ColoredBox(color: palette.canvas),
      statusBarStyle:
          palette.isDark ? GlassStatusBarStyle.light : GlassStatusBarStyle.dark,
      appBar: GlassAppBar(
        scrollController: _scrollControllers[_selectedTab],
        surfaceStyle: GlassAppBarSurfaceStyle.automatic,
        leading: widget.onExit != null
            ? GlassIconButton(
                icon: const Icon(CupertinoIcons.back),
                semanticLabel: 'Back to catalog',
                onPressed: widget.onExit!,
              )
            : null,
        title: Text(
          'TAKT',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            letterSpacing: 2.6,
            color: palette.secondaryInk,
          ),
        ),
        actions: [
          if (_selectedTab == 1)
            GlassMorphTrigger(
              builder: (ctx, anchor) => GlassIconButton(
                icon: const Icon(CupertinoIcons.plus),
                semanticLabel: 'New routine',
                onPressed: () => TaktRoutinesPage.showCreateSheet(
                  ctx,
                  anchor: anchor,
                  palette: palette,
                  onAddRoutine: _addRoutine,
                ),
              ),
            ),
          GlassPullDownButton(
            controller: _studioMenuController,
            icon: const Icon(CupertinoIcons.ellipsis),
            semanticLabel: 'Studio controls',
            menuWidth: 256,
            items: [
              GlassPalettePicker<Color>(
                title: 'Instrument Accent',
                value: widget.accent,
                onChanged: widget.onAccentChanged,
                options: TaktAccents.swatches,
              ),
              const GlassMenuDivider(),
              GlassMenuItem(
                title: palette.isDark ? 'Alabaster Light' : 'Matte Braun Dark',
                icon: Icon(
                  palette.isDark
                      ? CupertinoIcons.sun_max_fill
                      : CupertinoIcons.moon_fill,
                ),
                onTap: () => widget.onBrightnessChanged(
                  palette.isDark ? Brightness.light : Brightness.dark,
                ),
              ),
              GlassMenuItem(
                title: _slowMoIcons
                    ? 'Normal Icon Speed (1×)'
                    : 'Slow-Mo Icons (0.38×)',
                icon: const Icon(CupertinoIcons.slowmo),
                onTap: () => _setSlowMo(!_slowMoIcons),
              ),
              GlassMenuItem(
                title: _tourRunning
                    ? 'Stop Showcase Tour'
                    : 'Play Tab Bar Showcase',
                icon: Icon(
                  _tourRunning
                      ? CupertinoIcons.stop_fill
                      : CupertinoIcons.play_fill,
                ),
                onTap: _toggleShowcaseTour,
              ),
            ],
          ),
        ],
      ),
      bottomBar: GlassTabBar.minimizable(
        key: _tabBarKey,
        selectedIndex: _selectedTab,
        onTabSelected: (i) => _selectTab(i),
        tabs: _buildTabs(palette),
        minimizeController: _minimizeController,
        scrollController: _scrollControllers[_selectedTab],
        onMinimizedTabTap: _minimizeController.expand,
        barHeight: 62,
        minimizedBarHeight: 50,
        horizontalPadding: 20,
        verticalPadding: 14,
        iconSize: 26,
        labelFontSize: 10.5,
        iconLabelSpacing: 2,
        // Keep labels crisp Dieter Rams monochrome ink while the active icon's
        // single mechanical sub-element illuminates in Braun vermilion.
        selectedIconColor: palette.ink,
        unselectedIconColor: palette.ink,
        selectedLabelColor: palette.ink,
        unselectedLabelColor: palette.ink.withValues(alpha: 0.78),
        selectedLabelStyle: const TextStyle(
          fontWeight: FontWeight.w600,
          letterSpacing: -0.15,
        ),
        unselectedLabelStyle: const TextStyle(
          fontWeight: FontWeight.w500,
          letterSpacing: -0.15,
        ),
        interactionBehavior: GlassInteractionBehavior.full,
        indicatorLens: IndicatorLensOptics.native,
        indicatorJelly: IndicatorJellyPhysics.native,
        // Apple Podcasts / Apple Music iOS 26/27 pattern: hovers cleanly above
        // the 4-tab bar when expanded, then drops inline right beside the
        // collapsed 50 pt active-tab circle as you scroll down!
        bottomAccessory: showMiniBar
            ? _LiveSessionAccessory(
                palette: palette,
                snapshot: snapshot,
                onTap: () => _selectTab(0),
                onTogglePlay: () => _setRunning(!snapshot.isRunning),
              )
            : null,
        bottomAccessoryHeight: showMiniBar ? 50 : null,
        bottomAccessorySpacing: 8,
      ),
      body: AnimatedSwitcher(
        duration: const Duration(milliseconds: 220),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        child: switch (_selectedTab) {
          0 => TaktTimerPage(
              key: const ValueKey('takt_timer'),
              scrollController: _scrollControllers[0],
              palette: palette,
              snapshot: snapshot,
              hapticsEnabled: _hapticsEnabled,
              onModeChanged: _setTimerMode,
              onToggleRun: () => _setRunning(!_isRunning),
              onReset: _resetTimer,
              onLapOrSkip: _handleLapOrSkip,
              onSetCountdownMinutes: _setCountdownMinutes,
              onBumpMinute: _bumpMinute,
              onHiitChanged: _updateHiit,
              onClearRoutine: () => setState(() => _activeRoutine = null),
            ),
          1 => TaktRoutinesPage(
              key: const ValueKey('takt_routines'),
              scrollController: _scrollControllers[1],
              palette: palette,
              routines: _routines,
              activeRoutineId: _activeRoutine?.id,
              isTimerRunning: _isRunning,
              onPlayRoutine: (r) => _loadRoutine(r, autoStart: true),
              onOpenRoutine: _openRoutineInTimer,
              onDuplicateRoutine: _duplicateRoutine,
              onDeleteRoutine: _deleteRoutine,
            ),
          2 => TaktClockPage(
              key: const ValueKey('takt_clock'),
              scrollController: _scrollControllers[2],
              palette: palette,
              secondHandStyle: _secondHandStyle,
              dialStyle: _dialStyle,
              onDialStyleChanged: (d) => setState(() => _dialStyle = d),
            ),
          _ => TaktSettingsPage(
              key: const ValueKey('takt_settings'),
              scrollController: _scrollControllers[3],
              palette: palette,
              brightness: widget.brightness,
              accent: widget.accent,
              secondHandStyle: _secondHandStyle,
              hapticsEnabled: _hapticsEnabled,
              slowMoIcons: _slowMoIcons,
              showcaseTourRunning: _tourRunning,
              onBrightnessChanged: widget.onBrightnessChanged,
              onAccentChanged: widget.onAccentChanged,
              onSecondHandChanged: (s) => setState(() => _secondHandStyle = s),
              onHapticsChanged: (v) => setState(() => _hapticsEnabled = v),
              onSlowMoChanged: _setSlowMo,
              onToggleShowcaseTour: _toggleShowcaseTour,
            ),
        },
      ),
    );
  }
}

/// Floating Liquid Glass live-session accessory pill that hovers above
/// [GlassTabBar.minimizable] in `expanded` mode and glides seamlessly `inline`
/// beside the collapsed 50 pt Braun tab circle as the user scrolls down
/// (matching Apple Podcasts & Apple Music on iOS 26/27).
class _LiveSessionAccessory extends StatelessWidget {
  const _LiveSessionAccessory({
    required this.palette,
    required this.snapshot,
    required this.onTap,
    required this.onTogglePlay,
  });

  final TaktPalette palette;
  final TaktTimerSnapshot snapshot;
  final VoidCallback onTap;
  final VoidCallback onTogglePlay;

  @override
  Widget build(BuildContext context) {
    final placement = GlassTabBarAccessoryPlacementScope.of(context);
    final inline = placement == GlassTabBarAccessoryPlacement.inline;
    final routine = snapshot.activeRoutine;
    final title = routine?.title ?? snapshot.mode.label;

    return GestureDetector(
      onTap: onTap,
      child: GlassContainer(
        useOwnLayer: true,
        height: 50,
        padding: EdgeInsets.fromLTRB(inline ? 12 : 14, 0, inline ? 7 : 9, 0),
        shape: const LiquidRoundedSuperellipse(borderRadius: 25),
        child: Row(
          children: [
            if (routine != null)
              BraunRoutineGlyph(
                kind: routine.glyph,
                color: routine.tone.glyph(palette.isDark),
                size: inline ? 20 : 22,
              )
            else
              Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: palette.accent,
                ),
              ),
            SizedBox(width: inline ? 8 : 10),
            Expanded(
              child: inline
                  ? Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: palette.ink,
                        letterSpacing: -0.25,
                      ),
                    )
                  : Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: palette.ink,
                            letterSpacing: -0.2,
                          ),
                        ),
                        Text(
                          snapshot.isRunning ? 'Running' : 'Paused',
                          style: TextStyle(
                            fontSize: 11,
                            color: snapshot.isRunning
                                ? palette.accent
                                : palette.secondaryInk,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
            ),
            const SizedBox(width: 6),
            Text(
              snapshot.formattedPrimary,
              style: palette.tabular(
                fontSize: inline ? 16.5 : 18,
                fontWeight: FontWeight.w600,
                letterSpacing: -0.6,
              ),
            ),
            SizedBox(width: inline ? 8 : 10),
            // Non-refractive tactile circular button with live arc progress
            // ring (strictly avoids glass-in-glass nesting per SKILL.md).
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onTogglePlay,
              child: SizedBox(
                width: inline ? 34 : 36,
                height: inline ? 34 : 36,
                child: CustomPaint(
                  painter: _MiniProgressRingPainter(
                    progress: snapshot.dialProgress,
                    trackColor: palette.ink.withValues(alpha: 0.14),
                    accentColor: palette.accent,
                  ),
                  child: Center(
                    child: Container(
                      width: inline ? 26 : 28,
                      height: inline ? 26 : 28,
                      decoration: BoxDecoration(
                        color: palette.accent,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        snapshot.isRunning
                            ? CupertinoIcons.pause_fill
                            : CupertinoIcons.play_fill,
                        size: inline ? 12 : 13,
                        color: CupertinoColors.white,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniProgressRingPainter extends CustomPainter {
  const _MiniProgressRingPainter({
    required this.progress,
    required this.trackColor,
    required this.accentColor,
  });

  final double progress;
  final Color trackColor;
  final Color accentColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final r = size.shortestSide / 2 - 1.5;
    final rect = Rect.fromCircle(center: center, radius: r);
    canvas.drawCircle(
      center,
      r,
      Paint()
        ..color = trackColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2,
    );
    final sweep = progress.clamp(0.0, 1.0) * math.pi * 2;
    if (sweep > 0.01) {
      canvas.drawArc(
        rect,
        -math.pi / 2,
        sweep,
        false,
        Paint()
          ..color = accentColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _MiniProgressRingPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.trackColor != trackColor ||
      oldDelegate.accentColor != accentColor;
}
