import 'package:flutter/cupertino.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:liquid_glass_widgets/widgets/surfaces/shared/glass_nav_pinned_host.dart';

void main() {
  setUp(() {
    GlassNavigationShellState.debugPinningSupported = true;
  });

  tearDown(() {
    GlassNavigationShellState.debugPinningSupported = null;
  });

  List<FlutterErrorDetails> captureErrors(WidgetTester tester) {
    final errors = <FlutterErrorDetails>[];
    final previous = FlutterError.onError;
    FlutterError.onError = errors.add;
    addTearDown(() => FlutterError.onError = previous);
    return errors;
  }

  GlassBarItem boxItem(double width, {Object? id}) => GlassBarItem.custom(
        id: id,
        background: GlassBarItemBackground.none,
        child: SizedBox(width: width, height: 32),
      );

  Widget buildHost({
    required double barWidth,
    required GlassNavBarRegistration to,
    GlassNavBarRegistration? from,
    double progress = 1.0,
    double coverage = 0.0,
    bool settled = true,
    bool crossFade = false,
    GlassBarSheetItem? presenting,
    TextDirection textDirection = TextDirection.ltr,
  }) {
    return Directionality(
      textDirection: textDirection,
      child: CupertinoApp(
        builder: (context, child) => Directionality(
          textDirection: textDirection,
          child: child!,
        ),
        home: Builder(
          builder: (context) {
            final route = ModalRoute.of(context)!;
            final state = GlassNavPinnedState(
              from: from ?? to,
              to: to,
              progress: progress,
              coverage: coverage,
              settled: settled,
              crossFade: crossFade,
              presenting: presenting,
              topRoute: route,
            );
            return Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: barWidth,
                height: 100,
                child: Stack(
                  children: [
                    GlassNavPinnedHost(state: state),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  GlassNavBarRegistration registration({
    List<GlassBarItem> leading = const [],
    List<GlassBarItem> actions = const [],
    double horizontalInset = 0.0,
    bool showsBackButton = false,
  }) =>
      GlassNavBarRegistration(
        leading: leading,
        actions: actions,
        showsBackButton: showsBackButton,
        horizontalInset: horizontalInset,
      );

  group('GlassNavPinnedHost debug cluster overlap check (#244)', () {
    testWidgets('reports FlutterError when settled clusters overlap in LTR',
        (tester) async {
      final errors = captureErrors(tester);

      await tester.pumpWidget(
        buildHost(
          barWidth: 200,
          to: registration(
            leading: [boxItem(120)],
            actions: [boxItem(110)],
          ),
        ),
      );

      expect(errors, hasLength(1));
      final message = errors.single.exceptionAsString();
      expect(message, contains('overlap by 30.0 pt'));
      expect(message, contains('120.0 pt'));
      expect(message, contains('110.0 pt'));
      expect(message, contains('200.0 pt'));
      expect(errors.single.library, 'liquid_glass_widgets');
    });

    testWidgets('reports FlutterError when settled clusters overlap in RTL',
        (tester) async {
      final errors = captureErrors(tester);

      await tester.pumpWidget(
        buildHost(
          barWidth: 200,
          textDirection: TextDirection.rtl,
          to: registration(
            leading: [boxItem(125)],
            actions: [boxItem(100)],
          ),
        ),
      );

      expect(errors, hasLength(1));
      expect(
        errors.single.exceptionAsString(),
        contains('overlap by 25.0 pt'),
      );
    });

    testWidgets('accounts for horizontalInset in available width',
        (tester) async {
      final errors = captureErrors(tester);

      // Total box 220 with 16 pt inset on each side -> 188 pt available.
      // 100 + 100 = 200 > 188 -> 12.0 pt overlap.
      await tester.pumpWidget(
        buildHost(
          barWidth: 220,
          to: registration(
            leading: [boxItem(100)],
            actions: [boxItem(100)],
            horizontalInset: 16,
          ),
        ),
      );

      expect(errors, hasLength(1));
      expect(
        errors.single.exceptionAsString(),
        contains('overlap by 12.0 pt'),
      );
    });

    testWidgets('does not report when clusters fit or are within 0.5 pt',
        (tester) async {
      final errors = captureErrors(tester);

      await tester.pumpWidget(
        buildHost(
          barWidth: 200,
          to: registration(
            leading: [boxItem(100)],
            actions: [boxItem(100)],
          ),
        ),
      );
      expect(errors, isEmpty);

      await tester.pumpWidget(
        buildHost(
          barWidth: 200,
          to: registration(
            leading: [boxItem(100.2)],
            actions: [boxItem(100.2)],
          ),
        ),
      );
      expect(errors, isEmpty);
    });

    testWidgets('does not report when only one cluster is present',
        (tester) async {
      final errors = captureErrors(tester);

      await tester.pumpWidget(
        buildHost(
          barWidth: 100,
          to: registration(leading: [boxItem(150)]),
        ),
      );
      expect(errors, isEmpty);

      await tester.pumpWidget(
        buildHost(
          barWidth: 100,
          to: registration(actions: [boxItem(150)]),
        ),
      );
      expect(errors, isEmpty);
    });

    testWidgets('deduplicates identical overlaps and re-reports after clearing',
        (tester) async {
      final errors = captureErrors(tester);
      final overlapping = registration(
        leading: [boxItem(120)],
        actions: [boxItem(120)],
      );

      await tester.pumpWidget(buildHost(barWidth: 200, to: overlapping));
      expect(errors, hasLength(1));

      // Re-pumping the same overlapping geometry should not spam.
      await tester.pumpWidget(buildHost(barWidth: 200, to: overlapping));
      expect(errors, hasLength(1));

      // Resizing wider clears the deduplication state.
      await tester.pumpWidget(buildHost(barWidth: 260, to: overlapping));
      expect(errors, hasLength(1));

      // Returning to narrow width reports once again.
      await tester.pumpWidget(buildHost(barWidth: 200, to: overlapping));
      expect(errors, hasLength(2));
    });

    testWidgets(
        'suppresses while unsettled and reports once settled even with unchanged sizes',
        (tester) async {
      final errors = captureErrors(tester);
      final overlapping = registration(
        leading: [boxItem(120)],
        actions: [boxItem(120)],
      );

      await tester.pumpWidget(
        buildHost(
          barWidth: 200,
          to: overlapping,
          settled: false,
          progress: 1.0,
        ),
      );
      expect(errors, isEmpty);

      await tester.pumpWidget(
        buildHost(
          barWidth: 200,
          to: overlapping,
          settled: true,
          progress: 1.0,
        ),
      );
      expect(errors, hasLength(1));
      expect(
        errors.single.exceptionAsString(),
        contains('overlap by 40.0 pt'),
      );
    });

    testWidgets('suppresses during crossFade, coverage > 0, and sheet hold',
        (tester) async {
      final errors = captureErrors(tester);
      final sheetItem = GlassBarSheetItem(
        icon: const Icon(CupertinoIcons.share),
        onPresent: (_) {},
      );
      final overlapping = registration(
        leading: [boxItem(120)],
        actions: [boxItem(120), sheetItem],
      );

      await tester.pumpWidget(
        buildHost(
          barWidth: 200,
          to: overlapping,
          settled: true,
          crossFade: true,
        ),
      );
      expect(errors, isEmpty);

      await tester.pumpWidget(
        buildHost(
          barWidth: 200,
          to: overlapping,
          settled: true,
          coverage: 0.25,
        ),
      );
      expect(errors, isEmpty);

      await tester.pumpWidget(
        buildHost(
          barWidth: 200,
          to: overlapping,
          settled: true,
          presenting: sheetItem,
        ),
      );
      expect(errors, isEmpty);
    });

    testWidgets('preserves Stack and RenderStack inside GlassNavPinnedHost',
        (tester) async {
      await tester.pumpWidget(
        buildHost(
          barWidth: 320,
          to: registration(
            leading: [boxItem(44)],
            actions: [boxItem(44)],
          ),
        ),
      );

      final stacks = find.descendant(
        of: find.byType(GlassNavPinnedHost),
        matching: find.byWidgetPredicate((widget) => widget is Stack),
      );
      expect(stacks, findsAtLeastNWidgets(2));
      for (final element in stacks.evaluate()) {
        expect(element.renderObject, isA<RenderStack>());
      }
    });

    testWidgets(
        'integration: GlassNavigationShell reports overlap after push settles',
        (tester) async {
      final errors = captureErrors(tester);
      tester.view.physicalSize = const Size(260, 600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      late BuildContext rootContext;
      await tester.pumpWidget(
        CupertinoApp(
          builder: (context, child) => GlassNavigationShell(child: child!),
          home: Builder(
            builder: (context) {
              rootContext = context;
              return GlassScaffold(
                appBar: GlassAppBar.pinned(
                  title: const Text('Home'),
                  actions: [
                    GlassBarItem.icon(
                      icon: const Icon(CupertinoIcons.add),
                      onTap: () {},
                    ),
                  ],
                ),
                body: const SizedBox.shrink(),
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.pump();
      expect(errors, isEmpty);

      // Push a route whose pinned leading + trailing clusters exceed 260 - 16.
      Navigator.of(rootContext).push(
        CupertinoPageRoute<void>(
          builder: (_) => GlassScaffold(
            appBar: GlassAppBar.pinned(
              leading: [boxItem(150, id: 'wide-leading')],
              actions: [boxItem(150, id: 'wide-trailing')],
            ),
            body: const SizedBox.shrink(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));
      // Mid-transition must not trigger overlap error.
      expect(
        errors.where((e) => e.exceptionAsString().contains('overlap by')),
        isEmpty,
      );

      await tester.pumpAndSettle();
      await tester.pump();
      expect(
        errors.where((e) => e.exceptionAsString().contains('overlap by')),
        hasLength(1),
      );
    });
  });
}
