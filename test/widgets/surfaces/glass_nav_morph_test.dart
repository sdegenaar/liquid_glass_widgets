// Iteration harness for the pinned capsule's morph choreography.
//
// The morph is a pure function of route progress, so the whole animation can
// be verified headless: pump a push frame by frame and read the cluster's
// interpolated width straight off its render object. Run with
// `--dart-define=GLASS_NAV_MORPH_TRACE=true` to print the per-frame trace
// while tuning against the native reference recording.

import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:liquid_glass_widgets/widgets/effects/shared/glass_materialize_effect.dart';
import 'package:liquid_glass_widgets/widgets/surfaces/shared/glass_nav_pinned_host.dart';

const bool _trace = bool.fromEnvironment('GLASS_NAV_MORPH_TRACE');

void main() {
  setUp(() {
    GlassNavigationShellState.debugPinningSupported = true;
  });

  tearDown(() {
    GlassNavigationShellState.debugPinningSupported = null;
  });

  Widget shellApp(Widget home) {
    return CupertinoApp(
      builder: (context, child) => GlassNavigationShell(child: child!),
      home: home,
    );
  }

  /// The trailing actions cluster. The leading side renders a cluster of its
  /// own (the back button), built first, so the trailing one is last. The
  /// lookup is loud: a renamed private class fails here rather than silently
  /// matching nothing.
  Finder cluster() {
    final all = find.byWidgetPredicate(
      (w) => w.runtimeType.toString() == '_PinnedCluster',
    );
    expect(all, findsWidgets,
        reason: 'no _PinnedCluster found — was the render widget renamed?');
    return all.last;
  }

  /// The uniform gel scale currently applied to the capsule.
  ///
  /// The gel is real geometry — the cluster's box inflates — so the scale is
  /// simply its height over the resting slot height.
  double capsuleScale(WidgetTester tester) =>
      tester.getSize(cluster()).height / GlassNavPinnedMetrics.slot;

  /// Pumps a full push in fixed steps, sampling cluster width and shell
  /// scale each frame.
  Future<List<(double, double, double)>> trace(WidgetTester tester) async {
    await tester.tap(find.text('go'));
    // Two build frames before sampling: the outgoing route's registration is
    // handed over post-frame, so the very first frame still reports the
    // settled configuration.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1));
    final samples = <(double, double, double)>[];
    const step = Duration(milliseconds: 10);
    for (var ms = 10; ms <= 600; ms += 10) {
      final w = tester.getSize(cluster()).width;
      final s = capsuleScale(tester);
      samples.add((ms / 500, w, s));
      if (_trace) {
        debugPrint('t=${ms}ms p=${ms / 500} W=$w '
            'scale=${s.toStringAsFixed(4)}');
      }
      await tester.pump(step);
    }
    return samples;
  }

  group('morph curve shape', () {
    test('springs from zero, overshoots past one, lands exactly at one', () {
      const curve = GlassNavMorphCurve.instance;
      expect(curve.transform(0.0), 0.0);
      expect(curve.transform(1.0), 1.0);
      // Overshoots the target subtly on the way in (calibrated to live iOS 27.0
      // +2.27% overshoot, not the exaggerated +8.5% bounce).
      final peak = List.generate(100, (i) => curve.transform(i / 100))
          .reduce((a, b) => a > b ? a : b);
      expect(peak, greaterThan(1.02), reason: 'the settle must overshoot');
      expect(peak, lessThan(1.03),
          reason: 'overshoot must stay calibrated to iOS 27.0 (~2.0–2.3%)');
      if (_trace) {
        for (var i = 0; i <= 40; i++) {
          debugPrint('t=${(i / 40).toStringAsFixed(3)} '
              'w=${curve.transform(i / 40).toStringAsFixed(4)}');
        }
      }
    });

    test('the swell pulse rises, peaks and returns to zero', () {
      expect(GlassNavPinnedMetrics.swellPulseAt(0.0), 0.0);
      expect(GlassNavPinnedMetrics.swellPulseAt(1.0), closeTo(0.0, 1e-9));
      final peak =
          List.generate(101, (i) => GlassNavPinnedMetrics.swellPulseAt(i / 100))
              .reduce((a, b) => a > b ? a : b);
      expect(peak, closeTo(GlassNavPinnedMetrics.swellAmount, 1e-6));
    });

    test('revealCurveAt is strictly monotone [0, 1] with zero bounce', () {
      expect(GlassNavPinnedMetrics.revealCurveAt(0.0), 0.0);
      expect(GlassNavPinnedMetrics.revealCurveAt(1.0), 1.0);
      var prev = 0.0;
      for (var i = 1; i <= 100; i++) {
        final v = GlassNavPinnedMetrics.revealCurveAt(i / 100);
        expect(v, greaterThanOrEqualTo(prev - 1e-9));
        expect(v, lessThanOrEqualTo(1.0));
        prev = v;
      }
    });
  });

  group('capsule width over a push', () {
    testWidgets('inflates, contracts past the target, bounces and settles',
        (tester) async {
      await tester.pumpWidget(shellApp(_Screen(
        title: 'From',
        actions: [
          GlassBarItem.icon(icon: const Icon(CupertinoIcons.add), onTap: () {}),
          GlassBarItem.icon(
              icon: const Icon(CupertinoIcons.ellipsis), onTap: () {}),
        ],
        next: _Screen(
          title: 'To',
          actions: [
            GlassBarItem.icon(
                icon: const Icon(CupertinoIcons.share), onTap: () {}),
          ],
        ),
      )));
      await tester.pumpAndSettle();
      await tester.pump();

      const rest =
          GlassNavPinnedMetrics.slot * 2 + GlassNavPinnedMetrics.slotGap;
      const target = GlassNavPinnedMetrics.slot;
      expect(tester.getSize(cluster()).width, rest);

      final samples = await trace(tester);
      final scales = samples.map((s) => s.$3).toList();
      // The measured box inflates with the gel; divide it out to get the
      // cluster's travelling width.
      final widths = [for (final s in samples) s.$2 / (s.$3 == 0 ? 1.0 : s.$3)];

      // The cluster's width walks monotonically to the target — the gel is
      // a uniform scale on top of that travel.
      for (var i = 1; i < widths.length; i++) {
        expect(widths[i], lessThanOrEqualTo(widths[i - 1] + 0.01));
      }
      expect(widths.last, closeTo(target, 0.01));

      // Gel swell: the whole shell inflates past its resting size first…
      final peak = scales.reduce((a, b) => a > b ? a : b);
      expect(peak, greaterThan(1.1),
          reason: 'the pill must puff up as the morph starts');
      // …then squeezes past its final size on the bounce…
      final dip = scales.reduce((a, b) => a < b ? a : b);
      expect(dip, lessThan(0.98),
          reason: 'the pill must squeeze past its final size and relax');
      // …in that order, and lands settled.
      expect(scales.indexOf(peak), lessThan(scales.indexOf(dip)));
      expect(scales.last, moreOrLessEquals(1.0, epsilon: 1e-6));
    });

    testWidgets('an unchanged cluster sits perfectly still', (tester) async {
      // Same const icon on both routes: identifier-free, but const
      // canonicalisation makes it the same instance, so nothing enters,
      // exits or cross-fades — the native bar keeps such a cluster frozen.
      await tester.pumpWidget(shellApp(_Screen(
        title: 'From',
        actions: [
          GlassBarItem.icon(icon: const Icon(CupertinoIcons.add), onTap: () {}),
        ],
        next: _Screen(
          title: 'To',
          actions: [
            GlassBarItem.icon(
                icon: const Icon(CupertinoIcons.add), onTap: () {}),
          ],
        ),
      )));
      await tester.pumpAndSettle();
      await tester.pump();

      final samples = await trace(tester);
      for (final (p, w, scale) in samples) {
        expect(scale, closeTo(1.0, 1e-9),
            reason: 'an unchanged cluster must not pulse (p=$p)');
        expect(w, GlassNavPinnedMetrics.slot,
            reason: 'an unchanged cluster must not resize (p=$p)');
      }
    });

    testWidgets('a pop leads with the swell, not the settle', (tester) async {
      await tester.pumpWidget(shellApp(_Screen(
        title: 'From',
        actions: [
          GlassBarItem.icon(icon: const Icon(CupertinoIcons.add), onTap: () {}),
          GlassBarItem.icon(
              icon: const Icon(CupertinoIcons.ellipsis), onTap: () {}),
        ],
        next: _Screen(
          title: 'To',
          actions: [
            GlassBarItem.icon(
                icon: const Icon(CupertinoIcons.share), onTap: () {}),
          ],
        ),
      )));
      await tester.pumpAndSettle();
      await tester.pump();
      await tester.tap(find.text('go'));
      await tester.pumpAndSettle();
      await tester.pump();

      // Pop from the pinned back button and trace the return morph.
      await tester.tap(find.byIcon(CupertinoIcons.back));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1));
      final scales = <double>[];
      for (var ms = 10; ms <= 600; ms += 10) {
        scales.add(capsuleScale(tester));
        await tester.pump(const Duration(milliseconds: 10));
      }

      // The pop is the same forward choreography toward the other cluster:
      // the swell must lead — its peak sits in the first half of the
      // transition — and the shell must land settled at exactly 1.
      final peak = scales.reduce((a, b) => a > b ? a : b);
      expect(peak, greaterThan(1.1),
          reason: 'the pop must swell like the push does');
      expect(scales.indexOf(peak), lessThan(scales.length ~/ 2),
          reason: 'the swell must lead the pop, not trail it');
      expect(scales.last, moreOrLessEquals(1.0, epsilon: 1e-6));
      expect(
        tester.getSize(cluster()).width,
        GlassNavPinnedMetrics.slot * 2 + GlassNavPinnedMetrics.slotGap,
      );
    });

    testWidgets(
      'wide multi-button capsule caps horizontal swell to iOS 27.0 point budget',
      (tester) async {
        // 3 icons (158 pt) -> 2 icons (101 pt): uncapped 20% swell would add
        // +31.6 pt horizontally; iOS 27.0 caps horizontal inflation to +17.8 pt.
        await tester.pumpWidget(shellApp(_Screen(
          title: 'From',
          actions: [
            GlassBarItem.icon(
              icon: const Icon(CupertinoIcons.add),
              id: 'add',
              onTap: () {},
            ),
            GlassBarItem.icon(
              icon: const Icon(CupertinoIcons.search),
              id: 'search',
              onTap: () {},
            ),
            GlassBarItem.icon(
              icon: const Icon(CupertinoIcons.ellipsis),
              id: 'more',
              onTap: () {},
            ),
          ],
          next: _Screen(
            title: 'To',
            actions: [
              GlassBarItem.icon(
                icon: const Icon(CupertinoIcons.add),
                id: 'add',
                onTap: () {},
              ),
              GlassBarItem.icon(
                icon: const Icon(CupertinoIcons.search),
                id: 'search',
                onTap: () {},
              ),
            ],
          ),
        )));
        await tester.pumpAndSettle();
        await tester.pump();

        const rest3 =
            3 * GlassNavPinnedMetrics.slot + 2 * GlassNavPinnedMetrics.slotGap;
        expect(tester.getSize(cluster()).width, rest3);

        final samples = await trace(tester);
        final peakWidth =
            samples.map((s) => s.$2).reduce((a, b) => a > b ? a : b);
        final peakHeightScale =
            samples.map((s) => s.$3).reduce((a, b) => a > b ? a : b);

        // Height still swells close to +20%, while horizontal inflation stays
        // bounded by maxHorizontalSwell (+17.8 pt) rather than +31.6 pt.
        expect(peakHeightScale, greaterThan(1.15));
        expect(
          peakWidth,
          lessThanOrEqualTo(rest3 + GlassNavPinnedMetrics.maxHorizontalSwell),
        );
      },
    );

    testWidgets(
      'entering item blooms from 0.20 scale with blur and settles clean at rest',
      (tester) async {
        await tester.pumpWidget(shellApp(_Screen(
          title: 'From',
          actions: [
            GlassBarItem.icon(
              icon: const Icon(CupertinoIcons.star),
              id: 'star',
              onTap: () {},
            ),
          ],
          next: _Screen(
            title: 'To',
            actions: [
              GlassBarItem.icon(
                icon: const Icon(CupertinoIcons.star),
                id: 'star',
                onTap: () {},
              ),
              GlassBarItem.icon(
                icon: const Icon(CupertinoIcons.bell),
                id: 'bell',
                onTap: () {},
              ),
            ],
          ),
        )));
        await tester.pumpAndSettle();
        await tester.pump();

        await tester.tap(find.text('go'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 60));

        // Mid-reveal: entering bell item is scaling up from 0.20 with active
        // blur and partial opacity (smooth blurred bloom, zero bounce).
        final bellChildFinder = find.ancestor(
          of: find.descendant(
            of: find.byType(GlassNavPinnedHost),
            matching: find.byIcon(CupertinoIcons.bell),
          ),
          matching: find.byWidgetPredicate(
            (w) => w.runtimeType.toString() == '_ClusterChild',
          ),
        );
        expect(bellChildFinder, findsOneWidget);
        final midChild = tester.widget(bellChildFinder) as dynamic;
        expect(midChild.scale as double, greaterThan(0.20));
        expect(midChild.scale as double, lessThan(0.95));
        expect(midChild.opacity as double, greaterThan(0.0));
        expect(midChild.opacity as double, lessThan(0.95));
        expect(midChild.blurSigma as double, greaterThan(0.5));

        await tester.pumpAndSettle();
        final settledChild = tester.widget(bellChildFinder) as dynamic;
        expect(settledChild.scale as double, 1.0);
        expect(settledChild.opacity as double, 1.0);
        expect(settledChild.blurSigma as double, 0.0);
      },
    );

    testWidgets(
      'budding separate capsule blooms from 0.20 scale instead of popping solid',
      (tester) async {
        await tester.pumpWidget(shellApp(_Screen(
          title: 'From',
          actions: [
            GlassBarItem.icon(
              icon: const Icon(CupertinoIcons.star),
              id: 'star',
              onTap: () {},
            ),
          ],
          next: _Screen(
            title: 'To',
            actions: [
              GlassBarItem.icon(
                icon: const Icon(CupertinoIcons.star),
                id: 'star',
                onTap: () {},
              ),
              const GlassBarItem.spacer(),
              GlassBarItem.icon(
                icon: const Icon(CupertinoIcons.bell),
                id: 'bell',
                onTap: () {},
              ),
            ],
          ),
        )));
        await tester.pumpAndSettle();
        await tester.pump();

        await tester.tap(find.text('go'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 30));

        Finder budEffectFinder() => find.ancestor(
              of: find.descendant(
                of: find.byType(GlassNavPinnedHost),
                matching: find.byIcon(CupertinoIcons.bell),
              ),
              matching: find.byType(GlassMaterializeEffect),
            );

        // Early in the morph the bud stays tucked inside its partner at
        // 0.20 scale and 0.0 materialize progress (no full-size bounce pop).
        final early = tester.widget<GlassMaterializeEffect>(budEffectFinder());
        expect(early.scaleFrom, GlassNavPinnedMetrics.budScaleFrom);
        expect(early.progress, 0.0);

        // Mid-emergence it blooms smoothly toward 1.0.
        await tester.pump(const Duration(milliseconds: 160));
        final mid = tester.widget<GlassMaterializeEffect>(budEffectFinder());
        expect(mid.progress, greaterThan(0.0));
        expect(mid.progress, lessThan(1.0));

        await tester.pumpAndSettle();
        final settled =
            tester.widget<GlassMaterializeEffect>(budEffectFinder());
        expect(settled.progress, 1.0);

        // Popping back merges the bud: it starts dissolving immediately instead
        // of stalling solid at 1.0 while sliding into its partner.
        await tester.tap(find.byIcon(CupertinoIcons.back));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 60));
        final earlyMerge =
            tester.widget<GlassMaterializeEffect>(budEffectFinder());
        expect(earlyMerge.progress, lessThan(0.95));
        expect(earlyMerge.progress, greaterThan(0.0));

        await tester.pumpAndSettle();
      },
    );
  });
}

class _Screen extends StatelessWidget {
  const _Screen({required this.title, required this.actions, this.next});

  final String title;
  final List<GlassBarItem> actions;
  final Widget? next;

  @override
  Widget build(BuildContext context) {
    return GlassScaffold(
      appBar: GlassAppBar.pinned(title: Text(title), actions: actions),
      body: Center(
        child: next == null
            ? const SizedBox.shrink()
            : CupertinoButton(
                onPressed: () => Navigator.of(context).push(
                  CupertinoPageRoute<void>(builder: (_) => next!),
                ),
                child: const Text('go'),
              ),
      ),
    );
  }
}
