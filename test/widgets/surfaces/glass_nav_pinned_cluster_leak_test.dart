// A pinned bar torn down in the middle of a morph must dispose the layers its
// cluster reuses across frames.
//
// `_ClusterParentData.detach` releases a child's blur and scale layers when the
// child is dropped from a live cluster. When the whole cluster goes at once
// (the bar of a removed route, or the shell itself), its children are disposed
// without being dropped, so the cluster has to release them itself.

import 'package:flutter/cupertino.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leak_tracker_flutter_testing/leak_tracker_flutter_testing.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:liquid_glass_widgets/widgets/shared/glass_effect.dart';

void main() {
  // The package's flutter_test_config.dart does not enable leak tracking, so
  // `experimentalLeakTesting` alone tracks nothing. Enabling it here, before
  // any test is declared, adds the leak check to this file only.
  LeakTesting.enable();

  // Process-wide 1x1 stand-in images, built once for the app's life. Built
  // here, before any test is tracked, so they are not counted as leaks.
  setUpAll(() {
    expect(LightweightLiquidGlass.dummyImage, isNotNull);
    expect(GlassEffect.dummyImage, isNotNull);
  });

  setUp(() {
    GlassNavigationShellState.debugPinningSupported = true;
  });

  tearDown(() {
    GlassNavigationShellState.debugPinningSupported = null;
  });

  testWidgets(
    'a cluster torn down mid-morph disposes its reused layers',
    experimentalLeakTesting: LeakTesting.settings
        .withTracked(allNotDisposed: true)
        .withIgnored(
          // App-lived singleton made by the first pinned bar that asks for
          // the vertical bar regions; it is never disposed by design.
          classes: [
            'VerticalBarRegions',
            'ValueNotifier<GlassVerticalBarEdge?>',
          ],
        ),
    (tester) async {
      await tester.pumpWidget(CupertinoApp(
        builder: (context, child) => GlassNavigationShell(child: child!),
        home: _Screen(
          title: 'From',
          actions: [
            GlassBarItem.icon(
                icon: const Icon(CupertinoIcons.add), onTap: () {}),
          ],
          next: _Screen(
            title: 'To',
            actions: [
              GlassBarItem.icon(
                  icon: const Icon(CupertinoIcons.share), onTap: () {}),
            ],
          ),
        ),
      ));
      await tester.pumpAndSettle();

      // Push: the trailing glyph cross-blurs from one item to the other.
      await tester.tap(find.text('go'));
      await tester.pump();
      var blurring = false;
      for (var ms = 0; ms < 600 && !blurring; ms += 10) {
        await tester.pump(const Duration(milliseconds: 10));
        blurring = tester.layers.whereType<ImageFilterLayer>().isNotEmpty;
      }
      expect(blurring, isTrue,
          reason: 'the morph should hold a blur layer at some frame');

      // Tear the whole shell down while that layer is held.
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    },
  );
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
