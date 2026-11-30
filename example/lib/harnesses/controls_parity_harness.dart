// =============================================================================
// Dedicated Controls Parity Harness (iOS 27 vs iOS 26 vs Classic)
// =============================================================================
//
// Flutter counterpart to `tools/parity/ios_reference/ControlsParityApp.swift`.
// Run with:
//   cd example && flutter run -t lib/harnesses/controls_parity_harness.dart
//
// Features:
// - Live top-bar toggle between `GlassStyle.ios27`, `GlassStyle.ios26`, and
//   `GlassStyle.classic` via a single `GlassThemeData(style: _style)` setting!
// - Live background switcher (`Solid` / `Vivid` / `Stripes`)
// - Live Light / Dark appearance toggle
// - Side-by-side calibration layout for:
//   1. `GlassSegmentedControl`
//   2. `GlassSwitch` (On & Off)
//   3. `GlassSlider` (Continuous & Stepped)
//   4. `GlassButton` / `GlassIconButton`
//   5. `GlassSearchBar`
//   6. `GlassTabBar.bottom`
// =============================================================================

import 'dart:async';
import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

const _controlsCmdFile = '/tmp/lgw_controls_cmd.txt';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await LiquidGlassWidgets.initialize();
  runApp(const ControlsParityHarnessApp());
}

class ControlsParityHarnessApp extends StatefulWidget {
  const ControlsParityHarnessApp({super.key});

  @override
  State<ControlsParityHarnessApp> createState() =>
      _ControlsParityHarnessAppState();
}

class _ControlsParityHarnessAppState extends State<ControlsParityHarnessApp> {
  bool _isDark = const bool.fromEnvironment('DARK');
  bool _lensesLifted = const bool.fromEnvironment('LIFT_LENSES');
  bool _heroMode = const bool.fromEnvironment('HERO_MODE');
  GlassStyle _style = switch (const String.fromEnvironment('STYLE')) {
    'classic' => GlassStyle.classic,
    'ios26' => GlassStyle.ios26,
    _ => GlassStyle.ios27,
  };
  GlassQuality? _quality = switch (Platform.environment['LGW_QUALITY'] ??
      const String.fromEnvironment('QUALITY')) {
    'standard' => GlassQuality.standard,
    'premium' => GlassQuality.premium,
    _ => null,
  };
  String _bgMode = 'solid'; // 'solid' | 'vivid' | 'stripes'
  int _selectedTab = 0;

  int _segmentIndex = 0;
  bool _switchOn = true;
  bool _switchOff = false;
  bool _toggleOff = false;
  bool _toggleOn = true;
  bool _toggleOrange = true;
  bool _toggleYellow = true;
  bool _toggleHeartOff = false;
  bool _toggleHeartOn = true;
  double _sliderContinuous = 0.50;
  double _sliderDiscrete = 0.75;

  final GlobalKey _segKey = GlobalKey();
  final GlobalKey _switchOnKey = GlobalKey();
  final GlobalKey _switchOffKey = GlobalKey();
  final GlobalKey _sliderContKey = GlobalKey();
  final GlobalKey _sliderDiscKey = GlobalKey();
  final GlobalKey _tabBarKey = GlobalKey();
  final GlobalKey _bodyKey = GlobalKey();
  final ScrollController _bodyScroll = ScrollController();
  final GlobalKey _pullDownTopKey = GlobalKey();
  final GlobalKey _pullDownBottomKey = GlobalKey();
  final GlobalKey _contextMenuTopKey = GlobalKey();
  final GlobalKey _contextMenuBottomKey = GlobalKey();
  GlobalKey get _activePullDownKey =>
      _selectedTab == 1 ? _pullDownTopKey : _pullDownBottomKey;
  GlobalKey get _activeContextMenuBtnKey =>
      _selectedTab == 1 ? _contextMenuTopKey : _contextMenuBottomKey;
  GlassMorphAnchor? _morphSheetAnchor;
  GlassMorphAnchor? _confirmMidAnchor;
  VoidCallback? _toastDismiss;
  Timer? _cmdTimer;
  final List<int> _activePointers = [];
  int _ptrEpoch = 900;

  @override
  void initState() {
    super.initState();
    final cmdFile = File(_controlsCmdFile);
    if (cmdFile.existsSync()) {
      try {
        cmdFile.deleteSync();
      } catch (_) {}
    }
    _cmdTimer = Timer.periodic(
      const Duration(milliseconds: 24),
      (_) => _pollCmd(),
    );
    // AUTO_TAB=N: select tab N programmatically after AUTO_TAB_DELAY_MS
    // (default 3000) so the indicator animation can be recorded without
    // synthetic touch input. Counterpart of native `-autoTab N`.
    const autoTab = int.fromEnvironment('AUTO_TAB', defaultValue: -1);
    if (autoTab >= 0) {
      const delayMs =
          int.fromEnvironment('AUTO_TAB_DELAY_MS', defaultValue: 3000);
      Future<void>.delayed(const Duration(milliseconds: delayMs), () {
        if (mounted) setState(() => _selectedTab = autoTab);
      });
    }
    if (_lensesLifted) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        Future<void>.delayed(const Duration(milliseconds: 500), () {
          if (mounted) _setLensesLifted(true);
        });
      });
    }
  }

  @override
  void dispose() {
    _cmdTimer?.cancel();
    _bodyScroll.dispose();
    super.dispose();
  }

  void _pollCmd() {
    final f = File(_controlsCmdFile);
    if (!f.existsSync()) return;
    final String cmd;
    try {
      cmd = f.readAsStringSync().trim();
      f.deleteSync();
    } catch (_) {
      return;
    }
    if (cmd.isEmpty) return;
    for (final rawLine in cmd.split('\n')) {
      final line = rawLine.trim();
      if (line.isNotEmpty) {
        _runCmd(line.split(RegExp(r'\s+')));
      }
    }
  }

  void _runCmd(List<String> args) {
    final innerCtx = _bodyKey.currentContext;
    switch (args[0]) {
      case 'sim':
        if (args.length > 2 &&
            Directory.systemTemp.path
                .toUpperCase()
                .contains(args[1].toUpperCase())) {
          _runCmd(args.sublist(2));
        }
      case 'style':
        setState(() {
          _style = switch (args.length > 1 ? args[1] : 'ios27') {
            'classic' => GlassStyle.classic,
            'ios26' => GlassStyle.ios26,
            _ => GlassStyle.ios27,
          };
        });
        _refreshLiftedIfNeeded();
      case 'quality':
        setState(() {
          _quality = switch (args.length > 1 ? args[1] : 'auto') {
            'standard' || 'std' => GlassQuality.standard,
            'premium' || 'prem' => GlassQuality.premium,
            _ => null,
          };
        });
        _refreshLiftedIfNeeded();
      case 'dark':
        setState(() => _isDark = args.length > 1 && args[1] == 'on');
        _refreshLiftedIfNeeded();
      case 'hero':
        setState(() => _heroMode = args.length > 1 && args[1] == 'on');
      case 'reset_controls':
        _setLensesLifted(false);
        setState(() {
          _lensesLifted = false;
          _segmentIndex = 0;
          _switchOn = true;
          _switchOff = false;
          _sliderContinuous = 0.50;
          _sliderDiscrete = 0.75;
          _selectedTab = 0;
        });
      case 'hero_demo':
        _runHeroDemo();
      case 'bg':
        setState(() => _bgMode = args.length > 1 ? args[1] : 'solid');
      case 'tab':
        setState(() => _selectedTab = int.parse(args[1]));
      case 'lift':
        // `lift on` presses every hero control (switch, sliders, segmented
        // control, tab bar) so the lifted lens can be captured; `lift off`
        // releases them.
        setState(() => _lensesLifted = args.length > 1 && args[1] == 'on');
        _setLensesLifted(_lensesLifted);
      case 'drag_seg':
        final segBox = _segKey.currentContext?.findRenderObject() as RenderBox?;
        if (segBox != null && segBox.hasSize) {
          final binding = WidgetsBinding.instance;
          final targetLocalX = args.length > 1
              ? double.parse(args[1])
              : segBox.size.width * 0.42;
          final start = segBox.localToGlobal(const Offset(56, 16));
          final totalDx = targetLocalX - 56.0;
          const steps = 20;
          final stepDx = totalDx / steps;
          final segPtr = _ptrEpoch + 1;
          for (var i = 1; i <= steps; i++) {
            Future<void>.delayed(Duration(milliseconds: 14 * i), () {
              if (!mounted) return;
              final next = Offset(start.dx + i * stepDx, start.dy);
              binding.handlePointerEvent(
                PointerMoveEvent(
                  pointer: segPtr,
                  position: next,
                  delta: Offset(stepDx, 0),
                ),
              );
            });
          }
        }
      case 'drag_tab':
        final box = _tabBarKey.currentContext?.findRenderObject() as RenderBox?;
        if (box != null && box.hasSize) {
          final binding = WidgetsBinding.instance;
          final targetLocalX =
              args.length > 1 ? double.parse(args[1]) : 45.0 + 58.0;
          final start = box.localToGlobal(const Offset(45, 31));
          final totalDx = targetLocalX - 45.0;
          const steps = 24;
          final stepDx = totalDx / steps;
          final tabPtr = _ptrEpoch + 6;
          for (var i = 1; i <= steps; i++) {
            Future<void>.delayed(Duration(milliseconds: 14 * i), () {
              if (!mounted) return;
              final next = Offset(start.dx + i * stepDx, start.dy);
              binding.handlePointerEvent(
                PointerMoveEvent(
                  pointer: tabPtr,
                  position: next,
                  delta: Offset(stepDx, 0),
                ),
              );
            });
          }
        }
      case 'scroll':
        // `scroll <offset>` jumps the body list to an exact offset.
        if (_bodyScroll.hasClients) _bodyScroll.jumpTo(double.parse(args[1]));
      case 'pop':
        _toastDismiss?.call();
        _toastDismiss = null;
        if (innerCtx != null) {
          final nav = Navigator.of(innerCtx, rootNavigator: true);
          if (nav.canPop()) {
            nav.pop();
          } else {
            // Dismiss any open OverlayPortal-based GlassMenu by tapping
            // outside the platter.
            final binding = WidgetsBinding.instance;
            _ptrEpoch += 1;
            final p = _ptrEpoch;
            const pos = Offset(200, 24); // status-bar strip: hits no control
            binding.handlePointerEvent(
              PointerDownEvent(pointer: p, position: pos),
            );
            Future<void>.delayed(const Duration(milliseconds: 40), () {
              binding.handlePointerEvent(
                PointerUpEvent(pointer: p, position: pos),
              );
            });
          }
        }
      case 'pulldown':
        final box =
            _activePullDownKey.currentContext?.findRenderObject() as RenderBox?;
        if (box != null && box.hasSize) {
          final pos = box.localToGlobal(
            Offset(box.size.width * 0.5, box.size.height * 0.5),
          );
          final binding = WidgetsBinding.instance;
          _ptrEpoch += 1;
          final p = _ptrEpoch;
          binding
              .handlePointerEvent(PointerDownEvent(pointer: p, position: pos));
          Future<void>.delayed(const Duration(milliseconds: 40), () {
            binding
                .handlePointerEvent(PointerUpEvent(pointer: p, position: pos));
          });
        }
      case 'context_menu':
        if (innerCtx != null) _presentContextMenu(innerCtx);
      case 'half_sheet':
        if (innerCtx != null) _presentModalSheet(innerCtx, full: false);
      case 'full_sheet':
        if (innerCtx != null) _presentModalSheet(innerCtx, full: true);
      case 'morph_sheet':
        if (innerCtx != null) {
          _presentModalSheet(innerCtx, full: false, morph: true);
        }
      case 'glass_sheet':
        if (innerCtx != null) _presentGlassSheet(innerCtx);
      case 'dialog':
        if (innerCtx != null) _presentDialog(innerCtx);
      case 'dialog3':
        if (innerCtx != null) _presentDialog(innerCtx, threeActions: true);
      case 'action_sheet':
        if (innerCtx != null) _presentActionSheet(innerCtx);
      case 'confirm_top':
        if (innerCtx != null) _presentConfirmationDialog(innerCtx, top: true);
      case 'confirm_mid':
        if (innerCtx != null) _presentConfirmationDialog(innerCtx, top: false);
      case 'toast':
        if (innerCtx != null) {
          _toastDismiss?.call();
          _toastDismiss = GlassToast.show(
            innerCtx,
            message: 'Settings saved',
            type: GlassToastType.success,
            duration: Duration.zero,
          );
        }
      case 'date_picker':
        if (innerCtx != null) showGlassDatePicker(context: innerCtx);
    }
  }

  void _presentDialog(BuildContext innerCtx, {bool threeActions = false}) {
    void close() => Navigator.of(innerCtx, rootNavigator: true).pop();
    if (threeActions) {
      GlassDialog.show<void>(
        context: innerCtx,
        quality: _quality,
        title: 'Save Changes?',
        message: 'Your edits will be lost if you do not save them.',
        actions: [
          GlassDialogAction(label: 'Save', onPressed: close),
          GlassDialogAction(
            label: "Don't Save",
            isDestructive: true,
            onPressed: close,
          ),
          GlassDialogAction(label: 'Cancel', onPressed: close),
        ],
      );
      return;
    }
    GlassDialog.show<void>(
      context: innerCtx,
      quality: _quality,
      title: 'Delete Photo?',
      message: 'This photo will be removed from all of your devices.',
      actions: [
        GlassDialogAction(label: 'Cancel', onPressed: close),
        GlassDialogAction(
          label: 'Delete',
          isDestructive: true,
          onPressed: close,
        ),
      ],
    );
  }

  void _presentActionSheet(BuildContext innerCtx) {
    // ignore: deprecated_member_use
    showGlassActionSheet<void>(
      context: innerCtx,
      quality: _quality,
      title: 'Choose Action',
      message: 'Pick what to do with this item',
      actions: [
        // ignore: deprecated_member_use
        GlassActionSheetAction(label: 'Share', onPressed: () {}),
        // ignore: deprecated_member_use
        GlassActionSheetAction(
          label: 'Delete',
          // ignore: deprecated_member_use
          style: GlassActionSheetStyle.destructive,
          onPressed: () {},
        ),
      ],
    );
  }

  void _presentConfirmationDialog(
    BuildContext innerCtx, {
    bool top = false,
    bool centered = false,
    GlassMorphAnchor? anchor,
  }) {
    showGlassConfirmationDialog<void>(
      context: innerCtx,
      quality: _quality,
      morphFrom: centered ? null : (anchor ?? (top ? null : _confirmMidAnchor)),
      morphFromRect:
          (!centered && top) ? const Rect.fromLTWH(342, 62, 44, 44) : null,
      title: 'Delete Draft?',
      message: 'This draft cannot be recovered once deleted.',
      actions: [
        GlassConfirmationDialogAction(label: 'Save Draft', onPressed: () {}),
        GlassConfirmationDialogAction(
          label: 'Delete Draft',
          isDestructive: true,
          onPressed: () {},
        ),
      ],
    );
  }

  void _presentContextMenu(BuildContext innerCtx) {
    final box = _activeContextMenuBtnKey.currentContext?.findRenderObject()
        as RenderBox?;
    final rect = box != null && box.hasSize
        ? (box.localToGlobal(Offset.zero) & box.size)
        : const Rect.fromLTWH(160, 260, 132, 36);
    showGlassContextMenu<void>(
      context: innerCtx,
      quality: _quality ?? GlassQuality.premium,
      targetRect: rect,
      actions: [
        GlassContextMenuAction(
          icon: const Icon(CupertinoIcons.star_fill),
          iconPosition: GlassContextMenuIconPosition.leading,
          onPressed: () {},
          child: const Text('Favorite'),
        ),
        GlassContextMenuAction(
          icon: const Icon(CupertinoIcons.doc_on_doc),
          iconPosition: GlassContextMenuIconPosition.leading,
          onPressed: () {},
          child: const Text('Copy Link'),
        ),
        GlassContextMenuAction(
          icon: const Icon(CupertinoIcons.trash),
          iconPosition: GlassContextMenuIconPosition.leading,
          isDestructive: true,
          onPressed: () {},
          child: const Text('Delete'),
        ),
      ],
    );
  }

  void _presentModalSheet(
    BuildContext innerCtx, {
    required bool full,
    bool morph = false,
  }) {
    GlassModalSheet.show<void>(
      context: innerCtx,
      quality: _quality,
      morphFrom: morph ? _morphSheetAnchor : null,
      initialState: full ? GlassSheetState.full : GlassSheetState.half,
      detents: const {GlassSheetDetent.medium, GlassSheetDetent.large},
      builder: (sheetCtx) => _OverlaysSheetContent(
        title: morph
            ? 'Morph Sheet'
            : (full ? 'Expanded Sheet' : 'Floating Glass Sheet'),
        isFull: full,
        quality: _quality,
        onClose: () => Navigator.of(sheetCtx).maybePop(),
      ),
    );
  }

  void _presentGlassSheet(BuildContext innerCtx) {
    GlassSheet.show<void>(
      context: innerCtx,
      quality: _quality,
      builder: (sheetCtx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'GlassSheet Overlay',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w600,
                color: CupertinoColors.label.resolveFrom(sheetCtx),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Resolves active GlassStyle preset (ios27, ios26, or classic) '
              'from the ambient GlassTheme across the modal route boundary.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                color: CupertinoColors.secondaryLabel.resolveFrom(sheetCtx),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _refreshLiftedIfNeeded() {
    if (!_lensesLifted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _lensesLifted) {
        _setLensesLifted(true);
      }
    });
  }

  void _setLensesLifted(bool lifted) {
    final binding = WidgetsBinding.instance;
    for (final p in _activePointers) {
      binding.handlePointerEvent(PointerCancelEvent(pointer: p));
    }
    _activePointers.clear();
    if (!lifted) return;
    _ptrEpoch += 10;
    final basePtr = _ptrEpoch;

    void pressAt(GlobalKey key, Offset localOffset, int pointer) {
      final box = key.currentContext?.findRenderObject() as RenderBox?;
      if (box == null || !box.hasSize) return;
      final global = box.localToGlobal(localOffset);
      _activePointers.add(pointer);
      binding.handlePointerEvent(
        PointerDownEvent(pointer: pointer, position: global),
      );
    }

    pressAt(_segKey, const Offset(56, 16), basePtr + 1);
    pressAt(_switchOnKey, const Offset(42.5, 14), basePtr + 2);
    pressAt(_switchOffKey, const Offset(20.5, 14), basePtr + 3);
    final contBox =
        _sliderContKey.currentContext?.findRenderObject() as RenderBox?;
    if (contBox != null && contBox.hasSize) {
      pressAt(
        _sliderContKey,
        Offset(contBox.size.width * 0.5, contBox.size.height * 0.5),
        basePtr + 4,
      );
    }
    final discBox =
        _sliderDiscKey.currentContext?.findRenderObject() as RenderBox?;
    if (discBox != null && discBox.hasSize) {
      pressAt(
        _sliderDiscKey,
        Offset(discBox.size.width * 0.75, discBox.size.height * 0.5),
        basePtr + 5,
      );
    }
    pressAt(_tabBarKey, Offset(45.0 + _selectedTab * 90.0, 31), basePtr + 6);

    // DRAG_TAB: slide the pressed tab-bar pointer to the right so the lifted
    // indicator can be captured mid-motion (jelly stretch + animated pinch).
    if (const bool.fromEnvironment('DRAG_TAB')) {
      final box = _tabBarKey.currentContext?.findRenderObject() as RenderBox?;
      if (box != null && box.hasSize) {
        final start = box.localToGlobal(const Offset(45, 31));
        const steps = 29;
        const stepDx = 2.0;
        for (var i = 1; i <= steps; i++) {
          Future<void>.delayed(Duration(milliseconds: 200 + 16 * i), () {
            if (!mounted) return;
            final next = Offset(start.dx + i * stepDx, start.dy);
            binding.handlePointerEvent(
              PointerMoveEvent(
                pointer: basePtr + 6,
                position: next,
                delta: const Offset(stepDx, 0),
              ),
            );
          });
        }
      }
    }
  }

  /// Runs a smooth synthetic pointer down → waypoint drags → pointer up
  /// sequence in [key]'s local coordinate space (normalized `0..1` fractions).
  Future<void> _animateControlGesture(
    GlobalKey key,
    List<({double fx, double fy, int holdMs, int moveMs})> waypoints,
  ) async {
    final box = key.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize || waypoints.isEmpty) return;
    final binding = WidgetsBinding.instance;
    _ptrEpoch += 1;
    final ptr = _ptrEpoch;
    final first = waypoints.first;
    var current = box.localToGlobal(
      Offset(box.size.width * first.fx, box.size.height * first.fy),
    );
    binding
        .handlePointerEvent(PointerDownEvent(pointer: ptr, position: current));
    if (first.holdMs > 0) {
      await Future<void>.delayed(Duration(milliseconds: first.holdMs));
      if (!mounted) return;
    }
    for (var w = 1; w < waypoints.length; w++) {
      final wp = waypoints[w];
      final target = box.localToGlobal(
        Offset(box.size.width * wp.fx, box.size.height * wp.fy),
      );
      final start = current;
      final sw = Stopwatch()..start();
      while (sw.elapsedMilliseconds < wp.moveMs) {
        await Future<void>.delayed(const Duration(milliseconds: 12));
        if (!mounted) return;
        final t = (sw.elapsedMilliseconds / wp.moveMs).clamp(0.0, 1.0);
        // Smoothstep ease-in-out for natural finger acceleration/deceleration.
        final eased = t * t * (3.0 - 2.0 * t);
        final next = Offset.lerp(start, target, eased)!;
        binding.handlePointerEvent(
          PointerMoveEvent(
            pointer: ptr,
            position: next,
            delta: next - current,
          ),
        );
        current = next;
      }
      if (current != target) {
        binding.handlePointerEvent(
          PointerMoveEvent(
            pointer: ptr,
            position: target,
            delta: target - current,
          ),
        );
        current = target;
      }
      if (wp.holdMs > 0) {
        await Future<void>.delayed(Duration(milliseconds: wp.holdMs));
        if (!mounted) return;
      }
    }
    binding.handlePointerEvent(PointerUpEvent(pointer: ptr, position: current));
  }

  /// Choreographed ~8.4 s seamless-loop showcase with deliberate slow drags
  /// and straddle pauses so viewers clearly see live iOS 27 optical refraction
  /// on GlassSegmentedControl, GlassSwitch, GlassSlider, and GlassTabBar.
  Future<void> _runHeroDemo() async {
    _setLensesLifted(false);
    if (mounted) {
      setState(() {
        _lensesLifted = false;
        _segmentIndex = 0;
        _switchOn = true;
        _switchOff = false;
        _sliderContinuous = 0.50;
        _selectedTab = 0;
      });
    }
    await Future<void>.delayed(const Duration(milliseconds: 140));
    if (!mounted) return;

    // 1. GlassSegmentedControl (0.14s -> 1.94s): lift on Day, creep onto the
    //    Day<->Week boundary (hold so text refraction is unmistakable), then Month -> Day.
    await _animateControlGesture(_segKey, const [
      (fx: 0.16, fy: 0.50, holdMs: 160, moveMs: 0),
      (fx: 0.36, fy: 0.50, holdMs: 360, moveMs: 380),
      (fx: 0.84, fy: 0.50, holdMs: 140, moveMs: 420),
      (fx: 0.16, fy: 0.50, holdMs: 80, moveMs: 360),
    ]);
    await Future<void>.delayed(const Duration(milliseconds: 100));
    if (!mounted) return;

    // 2. GlassSwitch (2.04s -> 3.44s): lift OFF switch, slide ON (green!) and
    //    hold 480ms so the pinched crystal green pill is unmistakably clear.
    await _animateControlGesture(_switchOffKey, const [
      (fx: 0.18, fy: 0.50, holdMs: 220, moveMs: 0),
      (fx: 1.08, fy: 0.50, holdMs: 480, moveMs: 340),
      (fx: 0.15, fy: 0.50, holdMs: 100, moveMs: 300),
    ]);
    await Future<void>.delayed(const Duration(milliseconds: 100));
    if (!mounted) return;

    // 3. GlassSlider (3.54s -> 4.94s): lift magnifying dome, slow drag 50 -> 88 -> 24 -> 50.
    await _animateControlGesture(_sliderContKey, const [
      (fx: 0.50, fy: 0.50, holdMs: 160, moveMs: 0),
      (fx: 0.88, fy: 0.50, holdMs: 140, moveMs: 380),
      (fx: 0.24, fy: 0.50, holdMs: 140, moveMs: 420),
      (fx: 0.50, fy: 0.50, holdMs: 80, moveMs: 260),
    ]);
    await Future<void>.delayed(const Duration(milliseconds: 100));
    if (!mounted) return;

    // 4. GlassTabBar.bottom (5.04s -> 8.35s): ultra-smooth 3.3 s creep across
    //    Surfaces & Lenses with brief straddle pauses so icon/label bending
    //    and chromatic edge dispersion are clearly visible.
    await _animateControlGesture(_tabBarKey, const [
      (fx: 0.125, fy: 0.50, holdMs: 180, moveMs: 0),
      (fx: 0.34, fy: 0.50, holdMs: 260, moveMs: 650),
      (fx: 0.60, fy: 0.50, holdMs: 300, moveMs: 680),
      (fx: 0.875, fy: 0.50, holdMs: 180, moveMs: 560),
      (fx: 0.125, fy: 0.50, holdMs: 100, moveMs: 680),
    ]);
  }

  static const _segments = [
    GlassSegment(label: 'Day'),
    GlassSegment(label: 'Week'),
    GlassSegment(label: 'Month'),
  ];

  void _cycleBgMode() {
    setState(() {
      switch (_bgMode) {
        case 'solid':
          _bgMode = 'vivid';
        case 'vivid':
          _bgMode = 'stripes';
        default:
          _bgMode = 'solid';
      }
    });
  }

  Widget _buildBackdrop() {
    if (_bgMode == 'vivid') {
      return const DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color.fromRGBO(38, 115, 242, 1.0),
              Color.fromRGBO(140, 64, 230, 1.0),
              Color.fromRGBO(242, 77, 115, 1.0),
            ],
          ),
        ),
        child: SizedBox.expand(),
      );
    }
    if (_bgMode == 'stripes') {
      return LayoutBuilder(
        builder: (context, constraints) {
          final stripeHeight = constraints.maxHeight / 24;
          return Column(
            children: List.generate(24, (idx) {
              final color = idx.isEven
                  ? (_isDark
                      ? const Color(0xFF383838)
                      : const Color(0xFFD1D1D1))
                  : (_isDark ? CupertinoColors.black : CupertinoColors.white);
              return Container(
                width: double.infinity,
                height: stripeHeight,
                color: color,
              );
            }),
          );
        },
      );
    }
    return ColoredBox(
      color: _isDark ? const Color(0xFF000000) : const Color(0xFFF2F2F7),
      child: const SizedBox.expand(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final brightness = _isDark ? Brightness.dark : Brightness.light;
    final baseTheme = switch (_style) {
      GlassStyle.ios27 => GlassThemeData.ios27(brightness: brightness),
      GlassStyle.ios26 => GlassThemeData.ios26(brightness: brightness),
      GlassStyle.classic => GlassThemeData.classic(brightness: brightness),
    };
    final themeData = _quality == null
        ? baseTheme
        : GlassThemeData(
            style: _style,
            brightness: brightness,
            light: baseTheme.light.copyWith(quality: _quality),
            dark: baseTheme.dark.copyWith(quality: _quality),
          );
    final effectiveButtonQuality = _quality ?? GlassQuality.premium;

    const surfaceStyle = GlassSurfaceStyle.solid;

    final labelColor = _isDark ? CupertinoColors.white : CupertinoColors.black;
    final secondaryColor =
        _isDark ? const Color(0x99EBEBF5) : const Color(0x993C3C43);

    return CupertinoApp(
      debugShowCheckedModeBanner: false,
      theme: CupertinoThemeData(
        brightness: brightness,
        primaryColor: CupertinoColors.systemBlue,
      ),
      home: GlassTheme(
        data: themeData,
        child: GlassScaffold(
          background: _buildBackdrop(),
          appBar: _heroMode
              ? GlassAppBar(
                  centerTitle: true,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  title: Text(
                    'iOS 27 Controls',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.3,
                      color: labelColor,
                    ),
                  ),
                  actions: [
                    GlassIconButton(
                      icon: Icon(
                        _isDark
                            ? CupertinoIcons.sun_max_fill
                            : CupertinoIcons.moon_fill,
                        color: _isDark
                            ? CupertinoColors.systemYellow
                            : CupertinoColors.systemIndigo,
                        size: 20,
                      ),
                      size: 44,
                      useOwnLayer: true,
                      quality: effectiveButtonQuality,
                      onPressed: () {
                        setState(() => _isDark = !_isDark);
                        _refreshLiftedIfNeeded();
                      },
                    ),
                  ],
                )
              : GlassAppBar(
                  centerTitle: false,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  leading: GlassIconButton(
                    icon: Icon(
                      _lensesLifted
                          ? CupertinoIcons.eye_fill
                          : CupertinoIcons.eye,
                      color: labelColor,
                      size: 20,
                    ),
                    size: 44,
                    useOwnLayer: true,
                    quality: effectiveButtonQuality,
                    onPressed: () {
                      setState(() => _lensesLifted = !_lensesLifted);
                      _setLensesLifted(_lensesLifted);
                    },
                  ),
                  title: Center(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        GlassButton.custom(
                          width: 68,
                          height: 36,
                          shape:
                              const LiquidRoundedSuperellipse(borderRadius: 18),
                          useOwnLayer: true,
                          quality: effectiveButtonQuality,
                          onTap: () {
                            setState(() {
                              _style = switch (_style) {
                                GlassStyle.ios27 => GlassStyle.ios26,
                                GlassStyle.ios26 => GlassStyle.classic,
                                GlassStyle.classic => GlassStyle.ios27,
                              };
                            });
                            _refreshLiftedIfNeeded();
                          },
                          child: Text(
                            switch (_style) {
                              GlassStyle.ios27 => 'iOS 27',
                              GlassStyle.ios26 => 'iOS 26',
                              GlassStyle.classic => 'Classic',
                            },
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: labelColor,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        GlassButton.custom(
                          width: 54,
                          height: 36,
                          shape:
                              const LiquidRoundedSuperellipse(borderRadius: 18),
                          useOwnLayer: true,
                          quality: effectiveButtonQuality,
                          onTap: () {
                            setState(() {
                              _quality = _quality == GlassQuality.standard
                                  ? GlassQuality.premium
                                  : GlassQuality.standard;
                            });
                            _refreshLiftedIfNeeded();
                          },
                          child: Text(
                            _quality == GlassQuality.standard ? 'Std' : 'Prem',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: _quality == GlassQuality.standard
                                  ? CupertinoColors.systemOrange
                                      .resolveFrom(context)
                                  : labelColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  actions: [
                    GlassContainer(
                      width: 108,
                      height: 44,
                      shape: const LiquidRoundedSuperellipse(borderRadius: 22),
                      useOwnLayer: true,
                      quality: effectiveButtonQuality,
                      padding: EdgeInsets.zero,
                      child: Row(
                        children: [
                          Expanded(
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: _cycleBgMode,
                              child: Center(
                                child: Padding(
                                  padding: const EdgeInsets.only(left: 6),
                                  child: Text(
                                    _bgMode[0].toUpperCase() +
                                        _bgMode.substring(1),
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w500,
                                      color: labelColor,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          SizedBox(
                            width: 44,
                            height: 44,
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () {
                                setState(() => _isDark = !_isDark);
                                _refreshLiftedIfNeeded();
                              },
                              child: Center(
                                child: Padding(
                                  padding: const EdgeInsets.only(right: 4),
                                  child: Icon(
                                    _isDark
                                        ? CupertinoIcons.sun_max_fill
                                        : CupertinoIcons.moon_fill,
                                    color: _isDark
                                        ? CupertinoColors.systemYellow
                                        : CupertinoColors.systemIndigo,
                                    size: 22,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
          bottomBar: GlassTabBar.bottom(
            key: _tabBarKey,
            quality: _quality,
            selectedIndex: _selectedTab,
            onTabSelected: (i) => setState(() => _selectedTab = i),
            tabs: const [
              GlassTab(
                label: 'Controls',
                icon: Icon(CupertinoIcons.slider_horizontal_3),
              ),
              GlassTab(
                label: 'Surfaces',
                icon: Icon(CupertinoIcons.layers_alt_fill),
              ),
              GlassTab(
                label: 'Lenses',
                icon: Icon(CupertinoIcons.sparkles),
              ),
              GlassTab(
                label: 'Settings',
                icon: Icon(CupertinoIcons.gear_alt_fill),
              ),
            ],
          ),
          body: Listener(
            behavior: HitTestBehavior.translucent,
            onPointerDown: (event) {
              if (event.pointer < 900 && _lensesLifted) {
                setState(() => _lensesLifted = false);
                _setLensesLifted(false);
              }
            },
            child: SafeArea(
              top: false,
              bottom: false,
              child: ListView(
                key: _bodyKey,
                controller: _bodyScroll,
                padding: const EdgeInsets.fromLTRB(16, 114, 16, 120),
                children: [
                  GlassSearchBar(
                    placeholder: 'Search controls',
                    surfaceStyle: surfaceStyle,
                    quality: _quality,
                    height: 42,
                    searchIconColor: labelColor,
                    textStyle: TextStyle(
                      fontSize: 17,
                      letterSpacing: -0.41,
                      color: labelColor,
                    ),
                    placeholderStyle: TextStyle(
                      fontSize: 17,
                      letterSpacing: -0.41,
                      color: secondaryColor,
                    ),
                  ),
                  const SizedBox(height: 22),
                  if (_selectedTab == 1) ...[
                    _buildOverlaysSections(
                      surfaceStyle: surfaceStyle,
                      labelColor: labelColor,
                      secondaryColor: secondaryColor,
                      buttonQuality: effectiveButtonQuality,
                    ),
                    const SizedBox(height: 28),
                  ],
                  GlassGroupedSection(
                    header: _buildSectionHeader(
                      'SEGMENTED CONTROL',
                      secondaryColor,
                    ),
                    margin: EdgeInsets.zero,
                    surfaceStyle: surfaceStyle,
                    quality: _quality,
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 19,
                        ),
                        child: GlassSegmentedControl(
                          key: _segKey,
                          quality: _quality,
                          segments: _segments,
                          selectedIndex: _segmentIndex,
                          onSegmentSelected: (i) =>
                              setState(() => _segmentIndex = i),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 28),
                  GlassGroupedSection(
                    header: _buildSectionHeader(
                      'SWITCHES (UISWITCH)',
                      secondaryColor,
                    ),
                    margin: EdgeInsets.zero,
                    surfaceStyle: surfaceStyle,
                    quality: _quality,
                    children: [
                      GlassListTile(
                        title: const Text('Notifications (On)'),
                        titleStyle: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w400,
                          letterSpacing: -0.41,
                          color: labelColor,
                        ),
                        trailing: GlassSwitch(
                          key: _switchOnKey,
                          quality: _quality,
                          value: _switchOn,
                          onChanged: (v) => setState(() => _switchOn = v),
                        ),
                      ),
                      GlassListTile(
                        title: const Text('Low Power Mode (Off)'),
                        titleStyle: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w400,
                          letterSpacing: -0.41,
                          color: labelColor,
                        ),
                        trailing: GlassSwitch(
                          key: _switchOffKey,
                          quality: _quality,
                          value: _switchOff,
                          onChanged: (v) => setState(() => _switchOff = v),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 28),
                  GlassGroupedSection(
                    header: _buildSectionHeader(
                      'SLIDERS (UISLIDER)',
                      secondaryColor,
                    ),
                    margin: EdgeInsets.zero,
                    surfaceStyle: surfaceStyle,
                    quality: _quality,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Continuous',
                                  style: TextStyle(
                                    fontSize: 15,
                                    letterSpacing: -0.24,
                                    color: labelColor,
                                  ),
                                ),
                                Text(
                                  '${(_sliderContinuous * 100).round()}%',
                                  style: TextStyle(
                                    fontSize: 15,
                                    letterSpacing: -0.24,
                                    color: secondaryColor,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            SizedBox(
                              height: 31,
                              child: Center(
                                child: OverflowBox(
                                  minHeight: 46,
                                  maxHeight: 46,
                                  child: GlassSlider(
                                    label: 'Continuous',
                                    key: _sliderContKey,
                                    quality: _quality,
                                    value: _sliderContinuous,
                                    trackHeight: 6,
                                    onChanged: (v) =>
                                        setState(() => _sliderContinuous = v),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Stepped (25%)',
                                  style: TextStyle(
                                    fontSize: 15,
                                    letterSpacing: -0.24,
                                    color: labelColor,
                                  ),
                                ),
                                Text(
                                  '${(_sliderDiscrete * 100).round()}%',
                                  style: TextStyle(
                                    fontSize: 15,
                                    letterSpacing: -0.24,
                                    color: secondaryColor,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            SizedBox(
                              height: 31,
                              child: Center(
                                child: OverflowBox(
                                  minHeight: 46,
                                  maxHeight: 46,
                                  child: GlassSlider(
                                    label: 'Stepped',
                                    key: _sliderDiscKey,
                                    quality: _quality,
                                    value: _sliderDiscrete,
                                    divisions: 4,
                                    trackHeight: 6,
                                    onChanged: (v) =>
                                        setState(() => _sliderDiscrete = v),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 28),
                  GlassGroupedSection(
                    header: _buildSectionHeader(
                      'GLASS BUTTONS',
                      secondaryColor,
                    ),
                    margin: EdgeInsets.zero,
                    surfaceStyle: surfaceStyle,
                    quality: _quality,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 19, 16, 19),
                        child: Row(
                          children: [
                            GlassButton.custom(
                              width: 128,
                              height: 34.5,
                              shape: const LiquidRoundedSuperellipse(
                                borderRadius: 18,
                              ),
                              useOwnLayer: true,
                              quality: effectiveButtonQuality,
                              onTap: () {},
                              child: Text(
                                'Regular Glass',
                                style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w400,
                                  letterSpacing: -0.41,
                                  color: labelColor,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            GlassButton.custom(
                              width: 45,
                              height: 32,
                              shape: const LiquidRoundedSuperellipse(
                                borderRadius: 16,
                              ),
                              useOwnLayer: true,
                              quality: effectiveButtonQuality,
                              onTap: () {},
                              child: Icon(
                                CupertinoIcons.heart_fill,
                                size: 17,
                                color: labelColor,
                              ),
                            ),
                            const SizedBox(width: 12),
                            GlassMorphTrigger(
                              builder: (ctx, anchor) {
                                _confirmMidAnchor = anchor;
                                return GlassButton.custom(
                                  width: 102,
                                  height: 34.5,
                                  shape: const LiquidRoundedSuperellipse(
                                    borderRadius: 18,
                                  ),
                                  useOwnLayer: true,
                                  settings: (themeData.settingsFor(context) ??
                                          const GlassThemeSettings())
                                      .applyTo(const LiquidGlassSettings())
                                      .copyWith(
                                        bodyMode: GlassBodyMode.clear,
                                        frost: 0,
                                        saturation: 1.0,
                                        ambientStrength: 0.0,
                                        lightIntensity: 0.25,
                                        glassColor: const Color(0xFF0088FF),
                                      ),
                                  quality: effectiveButtonQuality,
                                  onTap: () => _presentConfirmationDialog(
                                    ctx,
                                    top: false,
                                  ),
                                  child: DecoratedBox(
                                    decoration: const ShapeDecoration(
                                      color: Color(0xFF0088FF),
                                      shape: LiquidRoundedSuperellipse(
                                        borderRadius: 18,
                                      ),
                                    ),
                                    child: const Center(
                                      child: Text(
                                        'Prominent',
                                        style: TextStyle(
                                          fontSize: 17,
                                          fontWeight: FontWeight.w400,
                                          letterSpacing: -0.41,
                                          color: CupertinoColors.white,
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 28),
                  GlassGroupedSection(
                    header: _buildSectionHeader(
                      'TOGGLE BUTTONS (TOGGLE(.BUTTON))',
                      secondaryColor,
                    ),
                    margin: EdgeInsets.zero,
                    surfaceStyle: surfaceStyle,
                    quality: _quality,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 10,
                              runSpacing: 10,
                              children: [
                                GlassToggle.button(
                                  value: _toggleOff,
                                  onChanged: (v) =>
                                      setState(() => _toggleOff = v),
                                  icon: const Icon(CupertinoIcons.wifi),
                                  label: 'Off',
                                  surfaceStyle: GlassSurfaceStyle.glass,
                                  useOwnLayer: true,
                                  quality: effectiveButtonQuality,
                                ),
                                GlassToggle.button(
                                  value: _toggleOn,
                                  onChanged: (v) =>
                                      setState(() => _toggleOn = v),
                                  icon: const Icon(CupertinoIcons.wifi),
                                  label: 'On',
                                  surfaceStyle: GlassSurfaceStyle.glass,
                                  useOwnLayer: true,
                                  quality: effectiveButtonQuality,
                                ),
                                GlassToggle.button(
                                  value: _toggleOrange,
                                  onChanged: (v) =>
                                      setState(() => _toggleOrange = v),
                                  label: 'Orange',
                                  activeColor: CupertinoColors.systemOrange,
                                  surfaceStyle: GlassSurfaceStyle.glass,
                                  useOwnLayer: true,
                                  quality: effectiveButtonQuality,
                                ),
                                GlassToggle.button(
                                  value: _toggleYellow,
                                  onChanged: (v) =>
                                      setState(() => _toggleYellow = v),
                                  label: 'Yellow',
                                  activeColor: CupertinoColors.systemYellow,
                                  surfaceStyle: GlassSurfaceStyle.glass,
                                  useOwnLayer: true,
                                  quality: effectiveButtonQuality,
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 10,
                              runSpacing: 10,
                              children: [
                                GlassToggle.button(
                                  value: _toggleHeartOff,
                                  onChanged: (v) =>
                                      setState(() => _toggleHeartOff = v),
                                  icon: Icon(
                                    _toggleHeartOff
                                        ? CupertinoIcons.heart_fill
                                        : CupertinoIcons.heart,
                                  ),
                                  semanticLabel: 'Favorite Off',
                                  surfaceStyle: GlassSurfaceStyle.glass,
                                  useOwnLayer: true,
                                  quality: effectiveButtonQuality,
                                ),
                                GlassToggle.button(
                                  value: _toggleHeartOn,
                                  onChanged: (v) =>
                                      setState(() => _toggleHeartOn = v),
                                  icon: Icon(
                                    _toggleHeartOn
                                        ? CupertinoIcons.heart_fill
                                        : CupertinoIcons.heart,
                                  ),
                                  semanticLabel: 'Favorite On',
                                  surfaceStyle: GlassSurfaceStyle.glass,
                                  useOwnLayer: true,
                                  quality: effectiveButtonQuality,
                                ),
                                GlassToggle.button(
                                  value: false,
                                  onChanged: null,
                                  label: 'Dis Off',
                                  surfaceStyle: GlassSurfaceStyle.glass,
                                  useOwnLayer: true,
                                  quality: effectiveButtonQuality,
                                ),
                                GlassToggle.button(
                                  value: true,
                                  onChanged: null,
                                  label: 'Dis On',
                                  surfaceStyle: GlassSurfaceStyle.glass,
                                  useOwnLayer: true,
                                  quality: effectiveButtonQuality,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (_selectedTab != 1) ...[
                    const SizedBox(height: 28),
                    _buildOverlaysSections(
                      surfaceStyle: surfaceStyle,
                      labelColor: labelColor,
                      secondaryColor: secondaryColor,
                      buttonQuality: effectiveButtonQuality,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String text, Color secondaryColor) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w500,
          letterSpacing: -0.24,
          color: secondaryColor,
        ),
      ),
    );
  }

  Widget _buildOverlaysSections({
    required GlassSurfaceStyle surfaceStyle,
    required Color labelColor,
    required Color secondaryColor,
    required GlassQuality buttonQuality,
  }) {
    return Builder(
      builder: (innerCtx) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GlassGroupedSection(
            header: _buildSectionHeader(
              'MENUS (UIMENU & .CONTEXTMENU)',
              secondaryColor,
            ),
            margin: EdgeInsets.zero,
            surfaceStyle: surfaceStyle,
            quality: _quality,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                child: Row(
                  children: [
                    GlassPullDownButton(
                      key: _activePullDownKey,
                      label: 'Pull-Down',
                      buttonWidth: 122,
                      buttonHeight: 34.5,
                      quality: buttonQuality,
                      items: [
                        GlassMenuLabel(
                          child: Text(
                            'Sort By',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              letterSpacing: -0.08,
                              color: secondaryColor,
                            ),
                          ),
                        ),
                        GlassMenuItem(
                          title: 'Name',
                          icon: const Icon(CupertinoIcons.textformat),
                          onTap: () {},
                        ),
                        GlassMenuItem(
                          title: 'Date Modified',
                          icon: const Icon(CupertinoIcons.calendar),
                          onTap: () {},
                        ),
                        const GlassMenuDivider(),
                        GlassMenuItem(
                          title: 'Delete All',
                          icon: const Icon(CupertinoIcons.trash),
                          isDestructive: true,
                          onTap: () {},
                        ),
                      ],
                    ),
                    const SizedBox(width: 12),
                    GlassMenu(
                      quality: buttonQuality,
                      triggerBuilder: (context, toggle) => GlassIconButton(
                        size: 36,
                        useOwnLayer: true,
                        quality: buttonQuality,
                        icon: Icon(
                          CupertinoIcons.ellipsis,
                          size: 17,
                          color: labelColor,
                        ),
                        onPressed: toggle,
                      ),
                      items: [
                        GlassMenuLabel(
                          child: Text(
                            'Sort By',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              letterSpacing: -0.08,
                              color: secondaryColor,
                            ),
                          ),
                        ),
                        GlassMenuItem(
                          title: 'Name',
                          icon: const Icon(CupertinoIcons.textformat),
                          onTap: () {},
                        ),
                        GlassMenuItem(
                          title: 'Date Modified',
                          icon: const Icon(CupertinoIcons.calendar),
                          onTap: () {},
                        ),
                        const GlassMenuDivider(),
                        GlassMenuItem(
                          title: 'Delete All',
                          icon: const Icon(CupertinoIcons.trash),
                          isDestructive: true,
                          onTap: () {},
                        ),
                      ],
                    ),
                    const SizedBox(width: 12),
                    GlassButton.custom(
                      key: _activeContextMenuBtnKey,
                      width: 131,
                      height: 34.5,
                      shape: const LiquidRoundedSuperellipse(
                        borderRadius: 18,
                      ),
                      useOwnLayer: true,
                      quality: buttonQuality,
                      onTap: () => _presentContextMenu(innerCtx),
                      child: Text(
                        'Context Menu',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w400,
                          letterSpacing: -0.41,
                          color: labelColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          GlassGroupedSection(
            header: _buildSectionHeader(
              'MODAL SHEETS (.SHEET)',
              secondaryColor,
            ),
            margin: EdgeInsets.zero,
            surfaceStyle: surfaceStyle,
            quality: _quality,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                child: Row(
                  children: [
                    Expanded(
                      child: GlassButton.custom(
                        height: 34.5,
                        shape: const LiquidRoundedSuperellipse(
                          borderRadius: 18,
                        ),
                        useOwnLayer: true,
                        quality: buttonQuality,
                        onTap: () => _presentModalSheet(innerCtx, full: false),
                        child: Text(
                          'Half Sheet',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w400,
                            letterSpacing: -0.32,
                            color: labelColor,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: GlassButton.custom(
                        height: 34.5,
                        shape: const LiquidRoundedSuperellipse(
                          borderRadius: 18,
                        ),
                        useOwnLayer: true,
                        quality: buttonQuality,
                        onTap: () => _presentModalSheet(innerCtx, full: true),
                        child: Text(
                          'Full Sheet',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w400,
                            letterSpacing: -0.32,
                            color: labelColor,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: GlassMorphTrigger(
                        builder: (ctx, anchor) {
                          _morphSheetAnchor = anchor;
                          return GlassButton.custom(
                            height: 34.5,
                            shape: const LiquidRoundedSuperellipse(
                              borderRadius: 18,
                            ),
                            useOwnLayer: true,
                            quality: buttonQuality,
                            onTap: () => _presentModalSheet(
                              innerCtx,
                              full: false,
                              morph: true,
                            ),
                            child: Text(
                              'Morph Sheet',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w400,
                                letterSpacing: -0.32,
                                color: labelColor,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          GlassGroupedSection(
            header: _buildSectionHeader(
              'CONFIRMATION DIALOG (.CONFIRMATIONDIALOG)',
              secondaryColor,
            ),
            margin: EdgeInsets.zero,
            surfaceStyle: surfaceStyle,
            quality: _quality,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                child: Row(
                  children: [
                    Expanded(
                      child: GlassMorphTrigger(
                        builder: (ctx, anchor) => GlassButton.custom(
                          height: 34.5,
                          shape: const LiquidRoundedSuperellipse(
                            borderRadius: 18,
                          ),
                          useOwnLayer: true,
                          quality: buttonQuality,
                          onTap: () => _presentConfirmationDialog(
                            innerCtx,
                            anchor: anchor,
                          ),
                          child: Text(
                            'Anchored',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w400,
                              letterSpacing: -0.32,
                              color: labelColor,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: GlassButton.custom(
                        height: 34.5,
                        shape: const LiquidRoundedSuperellipse(
                          borderRadius: 18,
                        ),
                        useOwnLayer: true,
                        quality: buttonQuality,
                        onTap: () => _presentConfirmationDialog(
                          innerCtx,
                          centered: true,
                        ),
                        child: Text(
                          'Centered',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w400,
                            letterSpacing: -0.32,
                            color: labelColor,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: GlassButton.custom(
                        height: 34.5,
                        shape: const LiquidRoundedSuperellipse(
                          borderRadius: 18,
                        ),
                        useOwnLayer: true,
                        quality: buttonQuality,
                        onTap: () => _presentDialog(innerCtx),
                        child: Text(
                          'Alert',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w400,
                            letterSpacing: -0.32,
                            color: labelColor,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _OverlaysSheetContent extends StatelessWidget {
  const _OverlaysSheetContent({
    required this.title,
    required this.onClose,
    this.isFull = false,
    this.quality,
  });

  final String title;
  final VoidCallback onClose;
  final bool isFull;
  final GlassQuality? quality;

  @override
  Widget build(BuildContext context) {
    final isDark = GlassTheme.brightnessOf(context) == Brightness.dark;
    final style = GlassThemeData.of(context).style;
    final labelColor = CupertinoColors.label.resolveFrom(context);
    final secondaryColor = CupertinoColors.secondaryLabel.resolveFrom(context);
    final cardColor = isFull
        ? (isDark ? const Color(0xFF2C2C2E) : CupertinoColors.white)
        : (isDark ? const Color(0x1FFFFFFF) : const Color(0x0F000000));

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              GlassIconButton(
                size: 40,
                useOwnLayer: true,
                quality: quality ?? GlassQuality.premium,
                icon: Icon(CupertinoIcons.xmark, size: 18, color: labelColor),
                onPressed: onClose,
              ),
              Expanded(
                child: Text(
                  title,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    color: labelColor,
                  ),
                ),
              ),
              const SizedBox(width: 40),
            ],
          ),
          const SizedBox(height: 20),
          DecoratedBox(
            decoration: BoxDecoration(
              color: cardColor,
              borderRadius: BorderRadius.circular(26),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Active GlassStyle: ${style.name}',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: labelColor,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Half detent renders with Liquid Glass paraxial lensing, '
                    'frost, and rim lighting; expanding to Full crossfades '
                    'smoothly to the system solid background.',
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.3,
                      color: secondaryColor,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
