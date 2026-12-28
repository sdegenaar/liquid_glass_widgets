import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/src/engine/glass_glow.dart';

void main() {
  // ──────────────────────────────────────────────────────────────────────────
  // GlassGlowLayer construction
  // ──────────────────────────────────────────────────────────────────────────

  group('GlassGlowLayer', () {
    testWidgets('renders child without glow when no touch', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: GlassGlowLayer(
            child: SizedBox(width: 200, height: 200, child: Text('content')),
          ),
        ),
      );
      expect(find.text('content'), findsOneWidget);
    });

    testWidgets('maybeOf returns null when no layer ancestor', (tester) async {
      GlassGlowLayerState? result;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) {
              result = GlassGlowLayer.maybeOf(context);
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      expect(result, isNull);
    });

    testWidgets('maybeOf returns state when layer is present', (tester) async {
      GlassGlowLayerState? result;
      await tester.pumpWidget(
        MaterialApp(
          home: GlassGlowLayer(
            child: Builder(
              builder: (context) {
                result = GlassGlowLayer.maybeOf(context);
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      );
      expect(result, isNotNull);
    });

    testWidgets('disposes cleanly when removed from tree', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: GlassGlowLayer(
            child: SizedBox(width: 100, height: 100),
          ),
        ),
      );
      // Remove from tree
      await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
    });
  });

  // ──────────────────────────────────────────────────────────────────────────
  // GlassGlow within layer
  // ──────────────────────────────────────────────────────────────────────────

  group('GlassGlow', () {
    testWidgets('renders child within a GlassGlowLayer', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: GlassGlowLayer(
            child: GlassGlow(
              child: SizedBox(
                width: 100,
                height: 100,
                child: Text('glow child'),
              ),
            ),
          ),
        ),
      );
      expect(find.text('glow child'), findsOneWidget);
    });

    testWidgets('responds to pointer down and move events', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: GlassGlowLayer(
            child: GlassGlow(
              child: SizedBox(width: 200, height: 200),
            ),
          ),
        ),
      );

      final center = tester.getCenter(find.byType(GlassGlow));
      final gesture = await tester.startGesture(center);
      await tester.pump();

      await gesture.moveBy(const Offset(10, 10));
      await tester.pump();

      await gesture.up();
      await tester.pumpAndSettle();
    });

    testWidgets('pointer cancel removes touch', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: GlassGlowLayer(
            child: GlassGlow(
              child: SizedBox(width: 200, height: 200),
            ),
          ),
        ),
      );

      final center = tester.getCenter(find.byType(GlassGlow));
      final gesture = await tester.startGesture(center);
      await tester.pump();
      await gesture.cancel();
      await tester.pumpAndSettle();
    });

    testWidgets('custom glowColor and glowRadius are stored', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: GlassGlowLayer(
            child: GlassGlow(
              glowColor: Colors.blue,
              glowRadius: 0.5,
              child: SizedBox(width: 100, height: 100),
            ),
          ),
        ),
      );

      final glow = tester.widget<GlassGlow>(find.byType(GlassGlow));
      expect(glow.glowColor, Colors.blue);
      expect(glow.glowRadius, 0.5);
    });

    testWidgets('GlassGlow without GlassGlowLayer does not throw',
        (tester) async {
      // _handlePointer should silently return when layerState == null
      await tester.pumpWidget(
        const MaterialApp(
          home: GlassGlow(
            child: SizedBox(width: 100, height: 100),
          ),
        ),
      );

      final center = tester.getCenter(find.byType(GlassGlow));
      final gesture = await tester.startGesture(center);
      await tester.pump();
      await gesture.up();
      await tester.pump();
    });

    testWidgets('GlassGlowLayerState.updateTouch updates on subsequent call',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: GlassGlowLayer(
            child: GlassGlow(
              child: SizedBox(width: 200, height: 200),
            ),
          ),
        ),
      );

      final center = tester.getCenter(find.byType(GlassGlow));
      final gesture = await tester.startGesture(center);
      await tester.pump();

      // Second move — exercises the already-dragging branch
      await gesture.moveBy(const Offset(5, 5));
      await tester.pump();
      await gesture.moveBy(const Offset(-5, 10));
      await tester.pump();

      await gesture.up();
      await tester.pumpAndSettle();
    });

    testWidgets('removeTouch is idempotent – calling twice does not crash',
        (tester) async {
      GlassGlowLayerState? state;
      await tester.pumpWidget(
        MaterialApp(
          home: GlassGlowLayer(
            child: Builder(
              builder: (context) {
                state = GlassGlowLayer.maybeOf(context);
                return const SizedBox(width: 100, height: 100);
              },
            ),
          ),
        ),
      );

      expect(state, isNotNull);
      state!.removeTouch(); // no-op (not dragging)
      state!.removeTouch(); // should not throw
    });
  });

  // ── Spring-switching behaviour (glow-follow-speed fix) ────────────────────
  //
  // Before the fix: _offsetController always used GlassSpring.smooth(1 s),
  // so the glow spotlight lagged ~1 s behind the finger during drags.
  //
  // After the fix: on the first updateTouch call, _offsetController is
  // switched to GlassSpring.interactive() so position tracks the finger
  // tightly. On removeTouch() it reverts to the slow smooth spring for the
  // graceful fade-out drift.
  //
  // We verify this through the @visibleForTesting `dragging` getter which
  // is the authoritative switch between the two spring profiles.

  group('GlassGlowLayerState spring-switching (glow-follow-speed fix)', () {
    testWidgets('updateTouch sets dragging=true on first call', (tester) async {
      final layerKey = GlobalKey<GlassGlowLayerState>();

      await tester.pumpWidget(
        MaterialApp(
          home: SizedBox(
            width: 200,
            height: 80,
            child:
                GlassGlowLayer(key: layerKey, child: const SizedBox.expand()),
          ),
        ),
      );

      expect(layerKey.currentState!.dragging, isFalse);

      layerKey.currentState!.updateTouch(const Offset(50, 40),
          radius: 1.0, color: Colors.white24);
      await tester.pump();

      expect(layerKey.currentState!.dragging, isTrue);
    });

    testWidgets(
        'subsequent updateTouch calls while dragging keep dragging=true',
        (tester) async {
      final layerKey = GlobalKey<GlassGlowLayerState>();

      await tester.pumpWidget(
        MaterialApp(
          home: SizedBox(
            width: 200,
            height: 80,
            child:
                GlassGlowLayer(key: layerKey, child: const SizedBox.expand()),
          ),
        ),
      );

      final state = layerKey.currentState!;
      state.updateTouch(const Offset(10, 40),
          radius: 1.0, color: Colors.white24);
      await tester.pump();
      expect(state.dragging, isTrue);

      // Subsequent moves should not toggle _dragging
      state.updateTouch(const Offset(50, 40),
          radius: 1.0, color: Colors.white24);
      state.updateTouch(const Offset(90, 40),
          radius: 1.0, color: Colors.white24);
      await tester.pump();
      expect(state.dragging, isTrue);
    });

    testWidgets('removeTouch sets dragging=false', (tester) async {
      final layerKey = GlobalKey<GlassGlowLayerState>();

      await tester.pumpWidget(
        MaterialApp(
          home: SizedBox(
            width: 200,
            height: 80,
            child:
                GlassGlowLayer(key: layerKey, child: const SizedBox.expand()),
          ),
        ),
      );

      final state = layerKey.currentState!;
      state.updateTouch(const Offset(50, 40),
          radius: 1.0, color: Colors.white24);
      await tester.pump();
      expect(state.dragging, isTrue);

      state.removeTouch();
      await tester.pump();
      expect(state.dragging, isFalse);
    });

    testWidgets('removeTouch while not dragging is a no-op (no crash)',
        (tester) async {
      final layerKey = GlobalKey<GlassGlowLayerState>();

      await tester.pumpWidget(
        MaterialApp(
          home: SizedBox(
            width: 200,
            height: 80,
            child:
                GlassGlowLayer(key: layerKey, child: const SizedBox.expand()),
          ),
        ),
      );

      expect(() => layerKey.currentState!.removeTouch(), returnsNormally);
      expect(layerKey.currentState!.dragging, isFalse);
    });

    testWidgets('drag → release → drag cycle works without crash',
        (tester) async {
      final layerKey = GlobalKey<GlassGlowLayerState>();

      await tester.pumpWidget(
        MaterialApp(
          home: SizedBox(
            width: 200,
            height: 80,
            child:
                GlassGlowLayer(key: layerKey, child: const SizedBox.expand()),
          ),
        ),
      );

      final state = layerKey.currentState!;

      // Cycle 1 — enter interactive spring
      state.updateTouch(const Offset(10, 40),
          radius: 1.0, color: Colors.white24);
      await tester.pump();
      expect(state.dragging, isTrue);

      state.removeTouch();
      await tester.pump();
      expect(state.dragging, isFalse);

      // Cycle 2 — re-enter interactive spring after smooth restore
      state.updateTouch(const Offset(90, 40),
          radius: 1.0, color: Colors.white24);
      await tester.pump();
      expect(state.dragging, isTrue);

      state.removeTouch();
      await tester.pump();
      expect(state.dragging, isFalse);
    });

    testWidgets(
        'pointer gesture triggers interactive spring and releases it on up',
        (tester) async {
      // GlassGlow.build() creates its OWN inner GlassGlowLayer for event
      // routing, so the keyed outer layer is not the one receiving the touch.
      // We test end-to-end via the inner layer — same pattern as the passing
      // "responds to pointer down and move events" test above.
      GlassGlowLayerState? innerState;

      await tester.pumpWidget(
        MaterialApp(
          home: SizedBox(
            width: 200,
            height: 200,
            child: GlassGlow(
              glowColor: Colors.white24,
              child: Builder(
                builder: (context) {
                  innerState = GlassGlowLayer.maybeOf(context);
                  return const SizedBox.expand();
                },
              ),
            ),
          ),
        ),
      );

      expect(innerState, isNotNull);
      expect(innerState!.dragging, isFalse);

      // Simulate drag — directly call the public API (same as what the
      // Listener in GlassGlow does internally).
      innerState!.updateTouch(const Offset(100, 100),
          radius: 1.0, color: Colors.white24);
      await tester.pump();
      expect(innerState!.dragging, isTrue);

      // Move
      innerState!.updateTouch(const Offset(120, 100),
          radius: 1.0, color: Colors.white24);
      await tester.pump();
      expect(innerState!.dragging, isTrue);

      // Release
      innerState!.removeTouch();
      await tester.pump();
      expect(innerState!.dragging, isFalse);
    });
  });

  // ──────────────────────────────────────────────────────────────────────────
  // The touch stays inside the layer it lights
  // ──────────────────────────────────────────────────────────────────────────

  group('GlassGlowLayer bounds', () {
    testWidgets('clamps the touch to the layer when the pointer leaves it',
        (tester) async {
      // A captured pointer keeps reporting moves after it leaves the widget,
      // and the layer clips the glow to its own shape — so an unclamped centre
      // slides the highlight out of the clip and the light fades to nothing
      // while the finger is still down. Most visible on a wide, short bar.
      late BuildContext inner;
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: SizedBox(
              width: 400,
              height: 64,
              child: GlassGlowLayer(
                child: GlassGlow(
                  child: Builder(
                    builder: (context) {
                      inner = context;
                      return const SizedBox.expand();
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      final notifier = GlassGlowLayer.touchSpecularNotifierOf(inner);
      expect(notifier, isNotNull);

      final centre = tester.getCenter(find.byType(GlassGlow));
      final gesture = await tester.startGesture(centre);
      await tester.pump();
      expect(notifier!.value.position.dy, closeTo(32, 1));

      // Straight up, well past the top edge.
      await gesture.moveBy(const Offset(0, -300));
      await tester.pump();
      expect(notifier.value.position.dy, inInclusiveRange(0, 64));
      expect(notifier.value.position.dx, closeTo(200, 1));

      // And sideways, past the trailing edge: the glow parks at the corner
      // rather than walking off the bar.
      await gesture.moveBy(const Offset(500, 0));
      await tester.pump();
      expect(notifier.value.position.dx, inInclusiveRange(0, 400));
      expect(notifier.value.position.dy, inInclusiveRange(0, 64));

      await gesture.up();
      await tester.pumpAndSettle();
    });

    testWidgets(
      'clipped GlassGlowLayer bounds large glowRadius to clipBounds (drawRect) instead of an oversized drawCircle (#629)',
      (tester) async {
        final layerKey = GlobalKey<GlassGlowLayerState>();

        await tester.pumpWidget(
          MaterialApp(
            home: Center(
              child: SizedBox(
                width: 45,
                height: 45,
                child: GlassGlowLayer(
                  key: layerKey,
                  clipper: const ShapeBorderClipper(shape: CircleBorder()),
                  child: const SizedBox.expand(),
                ),
              ),
            ),
          ),
        );

        // Huge glowRadius (e.g. legacy glowRadius: 20 -> 900 pt circle) on a
        // 45x45 clipped button with blurRadius: 16 folds the blur analytically
        // into the RadialGradient (zero MaskFilter.blur, zero 3σ inflation)
        // and draws strictly the layout rect [0, 0, 45, 45].
        layerKey.currentState!.updateTouch(
          const Offset(22.5, 22.5),
          radius: 20.0,
          color: const Color(0x33FFFFFF),
          blurRadius: 16.0,
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        const expectedClipBounds = Rect.fromLTWH(0, 0, 45, 45);
        expect(
          find.byType(GlassGlowLayer),
          paints
            ..rect(
              rect: expectedClipBounds,
              hasMaskFilter: false,
            ),
        );

        // Small glowRadius (0.3 -> 13.5 pt circle, smaller than clipBounds)
        // keeps drawing a circle.
        layerKey.currentState!.updateTouch(
          const Offset(22.5, 22.5),
          radius: 0.3,
          color: const Color(0x33FFFFFF),
          blurRadius: 0.0,
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        expect(
          find.byType(GlassGlowLayer),
          paints..circle(hasMaskFilter: false),
        );

        layerKey.currentState!.removeTouch();
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'clipped GlassGlowLayer intersects partially overlapping glow with layout bounds on wide surfaces',
      (tester) async {
        final layerKey = GlobalKey<GlassGlowLayerState>();

        await tester.pumpWidget(
          MaterialApp(
            home: Center(
              child: SizedBox(
                width: 320,
                height: 44,
                child: GlassGlowLayer(
                  key: layerKey,
                  clipper: const ShapeBorderClipper(shape: StadiumBorder()),
                  child: const SizedBox.expand(),
                ),
              ),
            ),
          ),
        );

        // Pressed near the left edge: radius = 2.0 * 44 = 88 pt (plus 3*4 = 12
        // analytical tail = 100 pt). Overflows top/bottom/left but stops at
        // x = 130 (< 320), so the drawn rect must be clipped to [0, 0, <=150, 44]
        // instead of emitting an oversized circle spanning y in [-78, 122].
        layerKey.currentState!.updateTouch(
          const Offset(30, 22),
          radius: 2.0,
          color: const Color(0x33FFFFFF),
          blurRadius: 4.0,
        );
        await tester.pumpAndSettle();

        expect(
          find.byType(GlassGlowLayer),
          paints
            ..rect(
              rect: const Rect.fromLTRB(0, 0, 130, 44),
              hasMaskFilter: false,
            ),
        );

        // Touch completely outside the surface + blur tail emits no draw.
        layerKey.currentState!.updateTouch(
          const Offset(500, 22),
          radius: 0.5,
          color: const Color(0x33FFFFFF),
          blurRadius: 0.0,
        );
        await tester.pumpAndSettle();
        expect(find.byType(GlassGlowLayer), isNot(paints..rect()));
        expect(find.byType(GlassGlowLayer), isNot(paints..circle()));

        layerKey.currentState!.removeTouch();
        await tester.pumpAndSettle();
      },
    );

    test(
      'computeBlurredRadialGlowProfile matches direct 2D Gaussian convolution',
      () {
        double evalProfile(
          ({List<double> stops, List<double> weights}) profile,
          double t,
        ) {
          for (var i = 0; i < profile.stops.length - 1; i++) {
            if (t <= profile.stops[i + 1]) {
              final span = profile.stops[i + 1] - profile.stops[i];
              final frac = span == 0 ? 0.0 : (t - profile.stops[i]) / span;
              return profile.weights[i] +
                  frac * (profile.weights[i + 1] - profile.weights[i]);
            }
          }
          return 0.0;
        }

        // Verify monotonicity, normalized bounds, and zero clamp tail across
        // typical button, tab bar, menu, and extreme blur ratios.
        for (final k in [0.005, 0.057, 0.161, 0.227, 0.303, 0.5, 2.0, 10.0]) {
          final p = computeBlurredRadialGlowProfile(k);
          expect(p.stops.first, 0.0);
          expect(p.stops.last, 1.0);
          expect(p.weights.last, 0.0);
          expect(p.stops.length, p.weights.length);
          for (var i = 1; i < p.stops.length; i++) {
            expect(p.stops[i], greaterThan(p.stops[i - 1]));
            expect(p.weights[i], lessThanOrEqualTo(p.weights[i - 1] + 1e-6));
          }
        }

        // Cross-check against direct 2D Cartesian quadrature for k = 0.25
        // (close to GlassButton's native 16 / (1.6 * 44) ≈ 0.227).
        const k = 0.25;
        final rMax = 1.0 + 3.0 * k;
        final profile = computeBlurredRadialGlowProfile(k);
        const grid = 64;
        const extent = 2.0;
        const dx = (2.0 * extent) / grid;
        const norm = 1.0 / (2.0 * math.pi * k * k);
        for (final u in [0.0, 0.35, 0.7, 1.0, 1.3]) {
          var expected = 0.0;
          for (var ix = 0; ix < grid; ix++) {
            final x = -extent + (ix + 0.5) * dx;
            for (var iy = 0; iy < grid; iy++) {
              final y = -extent + (iy + 0.5) * dx;
              final r = math.sqrt(x * x + y * y);
              if (r < 1.0) {
                final d2 = (x - u) * (x - u) + y * y;
                expected +=
                    (1.0 - r) * math.exp(-0.5 * d2 / (k * k)) * norm * dx * dx;
              }
            }
          }
          final approx = evalProfile(profile, u / rMax);
          expect(
            approx,
            closeTo(expected, 0.008),
            reason: 'Mismatch at normalized radius u=$u for k=$k',
          );
        }
      },
    );

    testWidgets(
      'GlassGlowLayer handles non-finite and sub-10-bit blurRadius values without throwing',
      (tester) async {
        final layerKey = GlobalKey<GlassGlowLayerState>();

        await tester.pumpWidget(
          MaterialApp(
            home: Center(
              child: SizedBox(
                width: 44,
                height: 44,
                child: GlassGlowLayer(
                  key: layerKey,
                  clipper: const ShapeBorderClipper(shape: CircleBorder()),
                  child: const SizedBox.expand(),
                ),
              ),
            ),
          ),
        );

        for (final blur in [double.infinity, double.nan]) {
          layerKey.currentState!.updateTouch(
            const Offset(22, 22),
            radius: 1.6,
            color: const Color(0x33FFFFFF),
            blurRadius: blur,
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 100));
          expect(tester.takeException(), isNull);
        }

        // Massive finite blurRadius diffuses peak alpha well below 1/1024;
        // paint() must skip drawing entirely instead of running quadrature.
        layerKey.currentState!.updateTouch(
          const Offset(22, 22),
          radius: 1.0,
          color: const Color(0x33FFFFFF),
          blurRadius: 1e6,
        );
        await tester.pumpAndSettle();
        expect(find.byType(GlassGlowLayer), isNot(paints..rect()));
        expect(find.byType(GlassGlowLayer), isNot(paints..circle()));

        // Moderate-large blurRatio (k = 50 -> peak ≈ 6.7e-5 < 1/1024) also culls.
        layerKey.currentState!.updateTouch(
          const Offset(22, 22),
          radius: 1.0,
          color: const Color(0x33FFFFFF),
          blurRadius: 2200.0,
        );
        await tester.pumpAndSettle();
        expect(find.byType(GlassGlowLayer), isNot(paints..rect()));
        expect(find.byType(GlassGlowLayer), isNot(paints..circle()));

        layerKey.currentState!.removeTouch();
        await tester.pumpAndSettle();
      },
    );
  });

  group('GlassGlow enabled: false guards', () {
    testWidgets(
      'GlassGlow(enabled: false) defers hit-testing so sibling behind it receives taps',
      (tester) async {
        var behindTapped = 0;

        await tester.pumpWidget(
          MaterialApp(
            home: Center(
              child: SizedBox(
                width: 120,
                height: 120,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => behindTapped++,
                      child: const SizedBox.expand(),
                    ),
                    const GlassGlow(
                      enabled: false,
                      hitTestBehavior: HitTestBehavior.opaque,
                      child: SizedBox.expand(),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.byType(GlassGlow));
        await tester.pump();
        expect(
          behindTapped,
          1,
          reason:
              'Disabled GlassGlow must use HitTestBehavior.deferToChild so it does not absorb hit-tests on siblings behind it',
        );
      },
    );

    testWidgets(
      'enabling GlassGlow mid-drag (false -> true or true -> false -> true) does not ignite glow',
      (tester) async {
        final enabled = ValueNotifier<bool>(false);
        addTearDown(enabled.dispose);

        await tester.pumpWidget(
          MaterialApp(
            home: Center(
              child: SizedBox(
                width: 200,
                height: 200,
                child: ValueListenableBuilder<bool>(
                  valueListenable: enabled,
                  builder: (_, isEnabled, __) => GlassGlow(
                    enabled: isEnabled,
                    glowOnTapOnly: true,
                    child: Listener(
                      behavior: HitTestBehavior.opaque,
                      onPointerDown: (_) {},
                      child: const SizedBox.expand(),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

        final layerState =
            tester.state<GlassGlowLayerState>(find.byType(GlassGlowLayer));
        final center = tester.getCenter(find.byType(GlassGlow));

        // 1. Start pointer down while disabled, then re-enable mid-drag.
        final gesture1 = await tester.startGesture(center);
        await tester.pump();
        expect(layerState.dragging, isFalse);

        enabled.value = true;
        await tester.pump();
        await gesture1.moveBy(const Offset(5, 0));
        await tester.pump();
        expect(
          layerState.dragging,
          isFalse,
          reason:
              'Re-enabling GlassGlow during an existing pointer move must not ignite glow',
        );

        await gesture1.up();
        await tester.pumpAndSettle();

        // 2. Start pointer down while enabled, disable mid-drag, re-enable mid-drag.
        final gesture2 = await tester.startGesture(center);
        await tester.pump();
        expect(layerState.dragging, isTrue);

        enabled.value = false;
        await tester.pump();
        expect(layerState.dragging, isFalse);

        enabled.value = true;
        await tester.pump();
        await gesture2.moveBy(const Offset(5, 0));
        await tester.pump();
        expect(
          layerState.dragging,
          isFalse,
          reason:
              'Disabling and re-enabling mid-drag must not re-ignite glow on move',
        );

        await gesture2.up();
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'GlassGlow(enabled: false, pulse: 0.8) forwards pulse: 0.0 to GlassGlowLayer',
      (tester) async {
        final enabled = ValueNotifier<bool>(false);
        addTearDown(enabled.dispose);

        await tester.pumpWidget(
          MaterialApp(
            home: ValueListenableBuilder<bool>(
              valueListenable: enabled,
              builder: (_, isEnabled, __) => GlassGlow(
                enabled: isEnabled,
                pulse: 0.8,
                child: const SizedBox(width: 100, height: 100),
              ),
            ),
          ),
        );

        expect(
          tester.widget<GlassGlowLayer>(find.byType(GlassGlowLayer)).pulse,
          0.0,
        );

        enabled.value = true;
        await tester.pump();
        expect(
          tester.widget<GlassGlowLayer>(find.byType(GlassGlowLayer)).pulse,
          0.8,
        );
      },
    );

    testWidgets(
      'multi-touch pointer release preserves second active pointer and ignores disabled-start pointers',
      (tester) async {
        final enabled = ValueNotifier<bool>(true);
        addTearDown(enabled.dispose);

        await tester.pumpWidget(
          MaterialApp(
            home: Center(
              child: ValueListenableBuilder<bool>(
                valueListenable: enabled,
                builder: (_, isEnabled, __) => GlassGlow(
                  enabled: isEnabled,
                  child: const ColoredBox(
                    color: Colors.transparent,
                    child: SizedBox(width: 120, height: 120),
                  ),
                ),
              ),
            ),
          ),
        );

        final layerState =
            tester.state<GlassGlowLayerState>(find.byType(GlassGlowLayer));
        final center = tester.getCenter(find.byType(GlassGlow));

        // 1. Multi-touch while enabled: releasing pointer 1 keeps pointer 2 active.
        final p1 = await tester.startGesture(center, pointer: 1);
        await tester.pump();
        expect(layerState.dragging, isTrue);

        final p2 = await tester.startGesture(
          center + const Offset(10, 0),
          pointer: 2,
        );
        await tester.pump();
        expect(layerState.dragging, isTrue);

        await p1.up();
        await tester.pump();
        expect(layerState.dragging, isTrue);

        await p2.moveBy(const Offset(20, 0));
        await tester.pump();
        expect(layerState.dragging, isTrue);

        await p2.up();
        await tester.pumpAndSettle();
        expect(layerState.dragging, isFalse);

        // 2. Pointer started while disabled must not kill a later enabled pointer.
        enabled.value = false;
        await tester.pump();

        final disabledPtr = await tester.startGesture(center, pointer: 3);
        await tester.pump();
        expect(layerState.dragging, isFalse);

        enabled.value = true;
        await tester.pump();

        final activePtr = await tester.startGesture(
          center + const Offset(10, 0),
          pointer: 4,
        );
        await tester.pump();
        expect(layerState.dragging, isTrue);

        await disabledPtr.up();
        await tester.pump();
        expect(
          layerState.dragging,
          isTrue,
          reason:
              'Releasing a pointer started while disabled must not remove an active pointer touch',
        );

        await activePtr.up();
        await tester.pumpAndSettle();
        expect(layerState.dragging, isFalse);
      },
    );
  });
}
