import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:liquid_glass_widgets/src/engine/liquid_glass.dart';
import 'package:liquid_glass_widgets/src/engine/liquid_glass_layer.dart';
import 'package:liquid_glass_widgets/src/engine/rendering/liquid_glass_render_object.dart';
import 'package:liquid_glass_widgets/widgets/shared/glass_effect.dart';

const _viewport = Rect.fromLTWH(45, 58, 280, 224);
const _dpr = 2.0;
const _quality = GlassQuality.premium;
const _shape = LiquidRoundedSuperellipse(borderRadius: 20);
const _settings = LiquidGlassSettings(blur: 0);

enum _Control { toggle, slider, tabs, segments }

void main() {
  final skip = !ui.ImageFilter.isShaderFilterSupported;
  for (final control in _Control.values) {
    testWidgets('${control.name} drag follows a translated live backdrop pass',
        skip: skip, (tester) async {
      await _initialize(tester);
      final enabled = ValueNotifier(true);
      final selected = ValueNotifier(1.0);
      final navigatorKey = GlobalKey<NavigatorState>();
      addTearDown(enabled.dispose);
      addTearDown(selected.dispose);
      const controlKey = ValueKey('control');
      var commits = 0;
      void commit(double next) {
        commits++;
        selected.value = next;
      }

      await tester.pumpWidget(_host(
        enabled: enabled,
        body: Navigator(
          key: navigatorKey,
          onGenerateRoute: (settings) => PageRouteBuilder<void>(
            settings: settings,
            pageBuilder: (_, __, ___) => ColoredBox(
              color: const Color(0xff192132),
              child: Center(
                child: SizedBox(
                  width: 240,
                  child: ValueListenableBuilder<double>(
                    valueListenable: selected,
                    builder: (context, value, _) => Center(
                      child: switch (control) {
                        _Control.toggle => GlassSwitch(
                            key: controlKey,
                            value: value == 1,
                            onChanged: (on) => commit(on ? 1 : 0),
                            quality: _quality,
                          ),
                        _Control.slider => GlassSlider(
                            key: controlKey,
                            value: value,
                            onChanged: (next) => selected.value = next,
                            onChangeEnd: commit,
                            quality: _quality,
                          ),
                        _Control.tabs => GlassTabBar.bottom(
                            key: controlKey,
                            tabs: const [
                              GlassTab(
                                  icon: Icon(CupertinoIcons.house),
                                  label: 'One'),
                              GlassTab(
                                  icon: Icon(CupertinoIcons.star),
                                  label: 'Two'),
                            ],
                            selectedIndex: value.toInt(),
                            onTabSelected: (index) => commit(index.toDouble()),
                            quality: _quality,
                          ),
                        _Control.segments => GlassSegmentedControl(
                            key: controlKey,
                            useOwnLayer: true,
                            backgroundColor: const Color(0xff303848),
                            segments: const [
                              GlassSegment(label: 'One'),
                              GlassSegment(label: 'Two'),
                            ],
                            selectedIndex: value.toInt(),
                            onSegmentSelected: (index) =>
                                commit(index.toDouble()),
                            quality: _quality,
                          ),
                      },
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ));
      await tester.pumpAndSettle();
      final navigator = navigatorKey.currentState;
      final finder = find.byKey(controlKey);
      final track = tester.getRect(finder);
      final start = control == _Control.tabs
          ? tester.getCenter(find.byIcon(CupertinoIcons.star).first)
          : Offset(track.left + track.width * .73, track.center.dy);
      final gesture = await tester.startGesture(start);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 170));
      for (final fraction in [.28, .23]) {
        await gesture.moveBy(Offset(-track.width * fraction, 0));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await tester.pump(const Duration(milliseconds: 175));

      final effect =
          find.descendant(of: finder, matching: find.byType(GlassEffect));
      expect(effect, findsOneWidget);
      final renderer = _rendererUnder(tester, effect);
      expect(renderer.captureImage, isNull);
      if (control == _Control.toggle || control == _Control.slider) {
        expect(renderer.settings.lensWarp, isNull);
      }
      final bounds = tester.getRect(effect);
      final isolated = await _edgeProfile(tester, bounds);

      // Toggle the host, not the control, while keeping the drag pointer down.
      enabled.value = false;
      await tester.pump();
      // The retained layer uses the new pass before the control repaints.
      // ignore: invalid_use_of_protected_member
      expect(renderer.lastPaintPassRect, _viewport);
      expect(renderer.debugUniformsPassRect, isNull);
      final reference = await _edgeProfile(tester, bounds);
      final topRim = reference.skip(10).take(16).map(_brightness);
      expect(
          topRim.reduce((a, b) => a > b ? a : b) - _brightness(reference.first),
          greaterThan(60),
          reason: 'The reference must show a glass rim');
      _expectMatchingEdges(reference, isolated);

      enabled.value = true;
      await tester.pump();
      expect(_rendererUnder(tester, effect), same(renderer));
      expect(renderer.debugUniformsPassRect, _viewport);
      _expectMatchingEdges(reference, await _edgeProfile(tester, bounds));

      await gesture.moveBy(const Offset(-4, 0));
      await tester.pump(const Duration(milliseconds: 16));
      await gesture.up();
      await tester.pumpAndSettle();
      if (control != _Control.tabs) expect(commits, 1);
      expect(selected.value, lessThan(.5));
      expect(navigatorKey.currentState, same(navigator));
    });
  }

  testWidgets('an outer host clips a nested pass in paint and composite',
      skip: skip, (tester) async {
    await _initialize(tester);
    final enabled = ValueNotifier(false);
    addTearDown(enabled.dispose);
    const key = ValueKey('nested glass');
    const inner = Rect.fromLTWH(-25, -25, 260, 230);
    final innerGlobal = inner.shift(_viewport.topLeft);
    final clipped = innerGlobal.intersect(_viewport);
    await tester.pumpWidget(_host(
      enabled: enabled,
      body: Stack(clipBehavior: Clip.none, children: [
        Positioned.fromRect(
          rect: inner,
          child: const _BackdropHost(enabled: true, children: [
            DecoratedBox(
              decoration: _backdrop,
              child: Center(child: _TestGlass(key: key)),
            ),
            SizedBox.shrink(),
          ]),
        ),
      ]),
    ));
    await tester.pumpAndSettle();
    final finder = find.byKey(key);
    final layer = _rendererUnder(tester, finder);
    final bounds = tester.getRect(finder);
    expect(layer.debugUniformsPassRect, innerGlobal);
    final innerOnly = await _edgeProfile(tester, bounds);

    enabled.value = true;
    await tester.pump();
    _expectMatchingEdges(innerOnly, await _edgeProfile(tester, bounds));
    // ignore: invalid_use_of_protected_member
    expect(layer.lastPaintPassRect, innerGlobal);
    expect(layer.debugUniformsPassRect, clipped);
    expect(layer.enclosingBackdropPassRect(), clipped);

    layer.markNeedsPaint();
    await tester.pump();
    // ignore: invalid_use_of_protected_member
    expect(layer.lastPaintPassRect, clipped);
    _expectMatchingEdges(innerOnly, await _edgeProfile(tester, bounds));
  });

  for (final settings in [
    _settings,
    _settings.copyWith(blur: 5),
    _settings.copyWith(frost: 8, frostOpacity: .7),
    _settings.copyWith(frost: 8, frostOpacity: .7, frostWeight: .2),
  ]) {
    testWidgets(
        'retained glass drops backdrop keys on entering a host pass '
        '(blur: ${settings.blur}, frost: ${settings.frost}, '
        'weight: ${settings.frostWeight})',
        skip: skip, (tester) async {
      await _initialize(tester);
      final enabled = ValueNotifier(false);
      addTearDown(enabled.dispose);
      const key = ValueKey('grouped glass');
      await tester.pumpWidget(_host(
        enabled: enabled,
        body: GlassBackdropGroup(
          child: DecoratedBox(
            decoration: _backdrop,
            child: Center(
              child:
                  Row(mainAxisSize: MainAxisSize.min, spacing: 12, children: [
                _TestGlass(key: key, settings: settings),
                _TestGlass(settings: settings),
              ]),
            ),
          ),
        ),
      ));
      await tester.pumpAndSettle();
      Iterable<BackdropKey> keys() => tester.layers
          .whereType<BackdropFilterLayer>()
          .map((layer) => layer.backdropKey)
          .whereType<BackdropKey>();
      expect(keys(), hasLength(2));
      expect(keys().first, same(keys().last));
      final finder = find.byKey(key);
      final layer = _rendererUnder(tester, finder);
      final bounds = tester.getRect(finder);

      enabled.value = true;
      await tester.pump();
      // ignore: invalid_use_of_protected_member
      expect(layer.lastPaintPassRect, isNull);
      expect(layer.debugUniformsPassRect, _viewport);
      final retained = await _edgeProfile(tester, bounds);
      final retainedKeys = keys().toList();

      layer.markNeedsPaint();
      await tester.pumpAndSettle();
      // The first frame using retained layers must match a full repaint.
      _expectMatchingEdges(await _edgeProfile(tester, bounds), retained);
      expect(retainedKeys, isEmpty);
      expect(keys(), isEmpty);

      enabled.value = false;
      await tester.pumpAndSettle();
      expect(layer.debugUniformsPassRect, isNull);
      expect(keys(), hasLength(2));
      expect(keys().first, same(keys().last));
    });
  }

  for (final (name, saveLayer, wrap)
      in <(String, bool, Widget Function(Widget))>[
    (
      'a hard-edge ClipRect',
      false,
      (child) => ClipRect(
            clipper: const _InsetClipper(),
            child: child,
          )
    ),
    (
      'a hard-edge ClipPath',
      false,
      (child) => ClipPath(
            clipBehavior: Clip.hardEdge,
            clipper: const _InsetPathClipper(),
            child: child,
          )
    ),
    (
      'a hard-edge PhysicalShape',
      false,
      (child) => PhysicalShape(
            clipBehavior: Clip.hardEdge,
            clipper: const _InsetPathClipper(),
            color: const Color(0x00000000),
            child: child,
          )
    ),
    (
      'a save-layer PhysicalShape',
      true,
      (child) => PhysicalShape(
            clipBehavior: Clip.antiAliasWithSaveLayer,
            clipper: const _InsetPathClipper(),
            color: const Color(0x00000000),
            child: child,
          )
    ),
  ]) {
    testWidgets('$name constrains the host pass in paint and composite',
        skip: skip, (tester) async {
      await _initialize(tester);
      final enabled = ValueNotifier(false);
      addTearDown(enabled.dispose);
      const key = ValueKey('clipped glass');
      await tester.pumpWidget(wrap(_host(
        enabled: enabled,
        body: const DecoratedBox(
          decoration: _backdrop,
          child: Center(child: _TestGlass(key: key)),
        ),
      )));
      await tester.pumpAndSettle();
      final finder = find.byKey(key);
      final glass = _rendererUnder(tester, finder);
      final bounds = tester.getRect(finder);
      final clipped = _viewport.deflate(15);
      final priorPass = saveLayer ? clipped : null;
      expect(glass.debugUniformsPassRect, priorPass);
      final reference = await _edgeProfile(tester, bounds);

      enabled.value = true;
      await tester.pump();
      _expectMatchingEdges(reference, await _edgeProfile(tester, bounds));
      expect(glass.debugUniformsPassRect, clipped);
      // ignore: invalid_use_of_protected_member
      expect(glass.lastPaintPassRect, priorPass);

      glass.markNeedsPaint();
      await tester.pump();
      // ignore: invalid_use_of_protected_member
      expect(glass.lastPaintPassRect, clipped);
      _expectMatchingEdges(reference, await _edgeProfile(tester, bounds));
    });
  }

  for (final settings in [
    _settings.copyWith(blur: 5),
    _settings.copyWith(frost: 8, frostOpacity: .7),
    _settings.copyWith(frost: 8, frostOpacity: .7, frostWeight: .2),
    _settings.copyWith(frost: 8, frostOpacity: 1, frostWeight: .2),
  ]) {
    testWidgets(
        'hoisted Pass 1 moves inline on the first host pass frame '
        '(blur: ${settings.blur}, frost: ${settings.frost}, '
        'opacity: ${settings.frostOpacity}, weight: ${settings.frostWeight})',
        skip: skip, (tester) async {
      await _initialize(tester);
      final enabled = ValueNotifier(false);
      addTearDown(enabled.dispose);
      const key = ValueKey('hoisted glass');
      // An odd physical Y origin changes which rows frost must write.
      final viewport = _viewport.shift(const Offset(0, .5));
      await tester.pumpWidget(_host(
        enabled: enabled,
        viewport: viewport,
        body: GlassBackdropGroup.hoisted(
          backdrop: Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    for (var i = 0; i <= 40; i++)
                      i.isEven
                          ? const Color(0xffffffff)
                          : const Color(0xff000000),
                  ],
                ),
              ),
            ),
          ),
          // The first member's offset is zero both before and after the move.
          overlay: Align(
            alignment: Alignment.topLeft,
            child: Row(mainAxisSize: MainAxisSize.min, spacing: 12, children: [
              _TestGlass(key: key, settings: settings),
              _TestGlass(settings: settings),
            ]),
          ),
        ),
      ));
      await tester.pumpAndSettle();
      final finder = find.byKey(key);
      final glass = _rendererUnder(tester, finder);
      final bounds = tester.getRect(finder);
      expect(glass.debugIsHoisted, isTrue);
      expect(bounds.topLeft, viewport.topLeft);

      enabled.value = true;
      await tester.pump();
      final retained = await _edgeProfile(tester, bounds);
      final retainedRect = glass.debugUniformsPassRect;
      final retainedFilters = tester.layers
          .whereType<BackdropFilterLayer>()
          .map((layer) => layer.blendMode)
          .toList();
      // ignore: invalid_use_of_protected_member
      expect(glass.lastPaintPassRect, isNull);

      glass.markNeedsPaint();
      await tester.pumpAndSettle();
      _expectMatchingEdges(await _edgeProfile(tester, bounds), retained);
      expect(retainedRect, viewport);
      final weighted = settings.frostWeight != 1;
      expect(retainedFilters, hasLength(weighted ? 6 : 4));
      expect(retainedFilters.where((mode) => mode == BlendMode.dstIn),
          hasLength(weighted ? 2 : 0));
      expect(glass.debugIsHoisted, isFalse);

      enabled.value = false;
      await tester.pumpAndSettle();
      expect(glass.debugIsHoisted, isTrue);
    });
  }

  testWidgets('only live glass painted in the host uses its pass bounds',
      skip: skip, (tester) async {
    await _initialize(tester);
    final enabled = ValueNotifier(true);
    addTearDown(enabled.dispose);
    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawColor(const Color(0xff3b6758), BlendMode.src);
    final picture = recorder.endRecording();
    final capture = picture.toImageSync(100, 100);
    picture.dispose();
    addTearDown(capture.dispose);
    const liveKey = ValueKey('live');
    const captureKey = ValueKey('capture');
    const foregroundKey = ValueKey('foreground');

    await tester.pumpWidget(_host(
      enabled: enabled,
      body: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          const SizedBox(
            key: liveKey,
            width: 70,
            height: 64,
            child: AdaptiveGlass(
              shape: _shape,
              quality: _quality,
              settings: _settings,
              child: SizedBox.expand(),
            ),
          ),
          SizedBox(
            key: captureKey,
            width: 70,
            height: 64,
            child: LiquidGlass.withOwnLayer(
              shape: _shape,
              settings: _settings,
              captureImage: capture,
              child: const SizedBox.expand(),
            ),
          ),
        ],
      ),
      foreground: const Align(
        alignment: Alignment.topCenter,
        child: SizedBox(
          key: foregroundKey,
          width: 70,
          height: 64,
          child: AdaptiveGlass(
            shape: _shape,
            quality: _quality,
            settings: _settings,
            child: SizedBox.expand(),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    final live = _rendererUnder(tester, find.byKey(liveKey));
    final captured = _rendererUnder(tester, find.byKey(captureKey));
    final foreground = _rendererUnder(tester, find.byKey(foregroundKey));
    expect(findEnclosingBackdropPassRect(live), isNull);
    // ignore: invalid_use_of_protected_member
    expect(live.lastPaintPassRect, _viewport);
    expect(live.debugUniformsPassRect, _viewport);
    expect(captured.captureImage, same(capture));
    expect(captured.enclosingBackdropPassRect(), isNull);
    expect(captured.debugUniformsPassRect, isNull);
    expect(foreground.enclosingBackdropPassRect(), isNull);
    expect(foreground.debugUniformsPassRect, isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}

Future<void> _initialize(WidgetTester tester) async {
  tester.view.devicePixelRatio = _dpr;
  tester.view.physicalSize = const Size(370, 340) * _dpr;
  addTearDown(tester.view.reset);
  await tester.runAsync(() => LiquidGlassWidgets.initialize(
        enablePerformanceMonitor: false,
        warmUpMode: GlassWarmUpMode.always,
      ));
}

Widget _host({
  required ValueListenable<bool> enabled,
  required Widget body,
  Widget foreground = const SizedBox.shrink(),
  Rect viewport = _viewport,
}) =>
    LiquidGlassWidgets.wrap(
      theme: const GlassThemeData.ios27(brightness: Brightness.dark),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Stack(children: [
          const Positioned.fill(child: ColoredBox(color: Color(0xff21252d))),
          Positioned.fromRect(
            rect: viewport,
            child: ValueListenableBuilder<bool>(
              valueListenable: enabled,
              child: body,
              builder: (context, enabled, body) => _BackdropHost(
                enabled: enabled,
                children: [body!, foreground],
              ),
            ),
          ),
        ]),
      ),
    );

RenderLiquidGlassLayer _rendererUnder(WidgetTester tester, Finder finder) {
  final root = tester.renderObject(finder);
  return tester.allRenderObjects
      .whereType<RenderLiquidGlassLayer>()
      .where((layer) => isRenderObjectAncestor(root, layer))
      .toSet()
      .single;
}

Future<List<int>> _edgeProfile(WidgetTester tester, Rect bounds) async {
  // Snapshot the engine tree submitted by pump, not the Flutter layer tree:
  // buildScene() on the latter would run the composite callbacks a second time.
  final engineLayer =
      tester.binding.renderViews.single.debugLayer!.engineLayer!;
  final size = tester.view.physicalSize;
  final stride = size.width.toInt();
  final x = (bounds.center.dx * _dpr).round();
  return (await tester.runAsync(() async {
    final scene = (ui.SceneBuilder()..addRetained(engineLayer)).build();
    try {
      final image = await scene.toImage(stride, size.height.toInt());
      try {
        final bytes = (await image.toByteData())!;
        return [
          for (var y = ((bounds.top - 8) * _dpr).round();
              y <= ((bounds.bottom + 14) * _dpr).round();
              y++)
            bytes.getUint32((y * stride + x) * 4) >>> 8,
        ];
      } finally {
        image.dispose();
      }
    } finally {
      scene.dispose();
    }
  }))!;
}

int _channel(int rgb, int shift) => (rgb >> shift) & 0xff;

int _brightness(int rgb) =>
    _channel(rgb, 16) + _channel(rgb, 8) + _channel(rgb, 0);

void _expectMatchingEdges(List<int> reference, List<int> actual) {
  final mismatches = [
    for (var i = 0; i < reference.length; i++)
      if ([0, 8, 16].any((shift) =>
          (_channel(reference[i], shift) - _channel(actual[i], shift)).abs() >
          8))
        i,
  ];
  expect(mismatches, hasLength(lessThanOrEqualTo((4 * _dpr).round())),
      reason: 'The refracted colors and highlights should stay aligned '
          'with the glass shape');
}

const _backdrop = BoxDecoration(
  gradient: LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xfff04010), Color(0xff1040f0)],
  ),
);

class _InsetClipper extends CustomClipper<Rect> {
  const _InsetClipper();

  @override
  Rect getClip(Size size) => _viewport.deflate(15);

  @override
  bool shouldReclip(_InsetClipper oldClipper) => false;
}

class _InsetPathClipper extends CustomClipper<Path> {
  const _InsetPathClipper();

  @override
  Path getClip(Size size) => Path()..addRect(_viewport.deflate(15));

  @override
  bool shouldReclip(_InsetPathClipper oldClipper) => false;
}

class _TestGlass extends StatelessWidget {
  const _TestGlass({super.key, this.settings = _settings});

  final LiquidGlassSettings settings;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 80,
        height: 64,
        child: AdaptiveGlass(
          shape: _shape,
          quality: _quality,
          settings: settings,
          child: const SizedBox.expand(),
        ),
      );
}

class _BackdropHost extends MultiChildRenderObjectWidget {
  const _BackdropHost({required this.enabled, required super.children});

  final bool enabled;

  @override
  _RenderBackdropHost createRenderObject(BuildContext context) =>
      _RenderBackdropHost()..enabled = enabled;

  @override
  void updateRenderObject(
      BuildContext context, _RenderBackdropHost renderObject) {
    renderObject.enabled = enabled;
  }
}

// A real bounded offscreen pass. The fixed foreground belongs to this render
// subtree, but is painted after the pass in the outer surface's coordinates.
class _RenderBackdropHost extends RenderStack implements GlassLensBackdropPass {
  _RenderBackdropHost()
      : super(textDirection: TextDirection.ltr, fit: StackFit.expand);

  bool _enabled = false;
  set enabled(bool value) {
    if (_enabled == value) return;
    _enabled = value;
    markNeedsPaint();
  }

  @override
  bool get alwaysNeedsCompositing => true;

  @override
  Rect? lensBackdropPassBounds(RenderObject descendant) =>
      _enabled && isRenderObjectAncestor(firstChild!, descendant)
          ? paintBounds
          : null;

  @override
  void paintStack(PaintingContext context, Offset offset) {
    if (!_enabled) {
      super.paintStack(context, offset);
      return;
    }
    context.pushClipRect(true, offset, paintBounds, (context, offset) {
      context.pushColorFilter(
        offset,
        const ColorFilter.matrix([
          1,
          0,
          0,
          0,
          0,
          0,
          1,
          0,
          0,
          0,
          0,
          0,
          1,
          0,
          0,
          0,
          0,
          0,
          1,
          0,
        ]),
        (context, offset) => context.paintChild(firstChild!, offset),
      );
    });
    context.paintChild(lastChild!, offset);
  }
}
