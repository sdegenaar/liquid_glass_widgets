import 'package:flutter/cupertino.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

Widget _pinnedPage({
  required String body,
  Widget? title,
  String? routeTitle,
  VoidCallback? onBack,
}) {
  return GlassScaffold(
    appBar: GlassAppBar.pinned(
      title: title,
      routeTitle: routeTitle,
      onBack: onBack,
    ),
    body: Center(child: Text(body)),
  );
}

Finder _pinnedBackButton() => find.byIcon(CupertinoIcons.back);

/// Presses and holds the pinned back button for [holdDuration], then releases.
Future<void> _holdBackButton(
  WidgetTester tester, {
  Duration holdDuration = const Duration(milliseconds: 650),
  Offset jitter = Offset.zero,
}) async {
  final center = tester.getCenter(_pinnedBackButton());
  final gesture = await tester.startGesture(center);
  await tester.pump(holdDuration);
  if (jitter != Offset.zero) {
    await gesture.moveTo(center + jitter);
    await tester.pump();
  }
  await gesture.up();
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    GlassNavigationShellState.debugPinningSupported = true;
  });

  tearDown(() {
    GlassNavigationShellState.debugPinningSupported = null;
  });

  group('Back-button long-press navigation history menu', () {
    testWidgets(
      'single tap pops 1 level immediately without opening history menu',
      (tester) async {
        final path = GlassNavigationPath(['category', 'detail']);
        addTearDown(path.dispose);

        await tester.pumpWidget(
          CupertinoApp(
            home: GlassNavigationStack(
              path: path,
              root: _pinnedPage(title: const Text('Home'), body: 'Body Home'),
              destinations: {
                String: (context, value) {
                  final id = value as String;
                  return _pinnedPage(
                    title: Text(id == 'category' ? 'Category' : 'Detail'),
                    body: 'Body $id',
                  );
                },
              },
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Body detail'), findsOneWidget);

        await tester.tap(_pinnedBackButton());
        await tester.pumpAndSettle();

        expect(find.text('Body category'), findsOneWidget);
        expect(path.elements, ['category']);
        expect(find.byType(GlassMenuItem), findsNothing);
      },
    );

    testWidgets(
      '400 ms press pops normally while 600 ms hold triggers haptic and opens menu',
      (tester) async {
        final haptics = <String>[];
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'HapticFeedback.vibrate') {
            haptics.add(call.arguments as String? ?? 'default');
          }
          return null;
        });
        addTearDown(() {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(SystemChannels.platform, null);
        });

        final path = GlassNavigationPath(['category', 'detail']);
        addTearDown(path.dispose);

        await tester.pumpWidget(
          CupertinoApp(
            home: GlassNavigationStack(
              path: path,
              root: _pinnedPage(title: const Text('Home'), body: 'Body Home'),
              destinations: {
                String: (context, value) {
                  final id = value as String;
                  return _pinnedPage(
                    title: Text(id == 'category' ? 'Category' : 'Detail'),
                    body: 'Body $id',
                  );
                },
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        // 400 ms hold is below the 600 ms threshold → resolves as normal tap pop.
        await _holdBackButton(
          tester,
          holdDuration: const Duration(milliseconds: 400),
        );
        expect(find.text('Body category'), findsOneWidget);
        expect(find.byType(GlassMenuItem), findsNothing);

        // Push detail back and hold for 650 ms (with 4 px thumb jitter < 10 px slop).
        path.append('detail');
        await tester.pumpAndSettle();
        haptics.clear();

        await _holdBackButton(
          tester,
          holdDuration: const Duration(milliseconds: 650),
          jitter: const Offset(3, 3),
        );

        expect(haptics, contains('HapticFeedbackType.selectionClick'));
        expect(find.byType(GlassMenuItem), findsNWidgets(2));
        expect(find.widgetWithText(GlassMenuItem, 'Category'), findsOneWidget);
        expect(find.widgetWithText(GlassMenuItem, 'Home'), findsOneWidget);

        // Nearest ancestor ('Category') appears above 'Home'.
        final categoryY = tester
            .getTopLeft(find.widgetWithText(GlassMenuItem, 'Category'))
            .dy;
        final homeY =
            tester.getTopLeft(find.widgetWithText(GlassMenuItem, 'Home')).dy;
        expect(categoryY, lessThan(homeY));
      },
    );

    testWidgets(
      'selecting an ancestor pops multiple levels and keeps GlassNavigationPath in sync',
      (tester) async {
        final path = GlassNavigationPath(['a', 'b', 'c']);
        addTearDown(path.dispose);
        final titles = {'a': 'Section A', 'b': 'Section B', 'c': 'Section C'};

        await tester.pumpWidget(
          CupertinoApp(
            home: GlassNavigationStack(
              path: path,
              root: _pinnedPage(title: const Text('Home'), body: 'Body Home'),
              destinations: {
                String: (context, value) {
                  final id = value as String;
                  return _pinnedPage(
                    title: Text(titles[id]!),
                    body: 'Body $id',
                  );
                },
              },
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Body c'), findsOneWidget);

        await _holdBackButton(tester);

        // Verify nearest-first vertical ordering: Section B → Section A → Home.
        final bY = tester
            .getTopLeft(find.widgetWithText(GlassMenuItem, 'Section B'))
            .dy;
        final aY = tester
            .getTopLeft(find.widgetWithText(GlassMenuItem, 'Section A'))
            .dy;
        final homeY =
            tester.getTopLeft(find.widgetWithText(GlassMenuItem, 'Home')).dy;
        expect(bY, lessThan(aY));
        expect(aY, lessThan(homeY));

        // Jump back 2 levels to Section A.
        await tester.tap(find.widgetWithText(GlassMenuItem, 'Section A'));
        await tester.pumpAndSettle();

        expect(find.text('Body a'), findsOneWidget);
        expect(path.elements, ['a']);
        expect(find.byType(GlassMenuItem), findsNothing);

        // Hold back on Section A and jump to Home root.
        await _holdBackButton(tester);
        expect(find.widgetWithText(GlassMenuItem, 'Home'), findsOneWidget);
        await tester.tap(find.widgetWithText(GlassMenuItem, 'Home'));
        await tester.pumpAndSettle();

        expect(find.text('Body Home'), findsOneWidget);
        expect(path.isEmpty, isTrue);
      },
    );

    testWidgets(
      'continuous hold, drag onto ancestor row, and release pops without lifting',
      (tester) async {
        final path = GlassNavigationPath(['category', 'detail']);
        addTearDown(path.dispose);

        await tester.pumpWidget(
          CupertinoApp(
            home: GlassNavigationStack(
              path: path,
              root: _pinnedPage(title: const Text('Home'), body: 'Body Home'),
              destinations: {
                String: (context, value) {
                  final id = value as String;
                  return _pinnedPage(
                    title: Text(id == 'category' ? 'Category' : 'Detail'),
                    body: 'Body $id',
                  );
                },
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        final backCenter = tester.getCenter(_pinnedBackButton());
        final gesture = await tester.startGesture(backCenter);
        await tester.pump(const Duration(milliseconds: 650));
        // Allow menu opening morph to lay out its rows.
        await tester.pump(const Duration(milliseconds: 400));

        final homeItemCenter =
            tester.getCenter(find.widgetWithText(GlassMenuItem, 'Home'));
        // Glide past the 10 px deadband directly onto the 'Home' row.
        await gesture.moveTo(homeItemCenter);
        await tester.pump(const Duration(milliseconds: 50));

        // Release to activate in one unbroken gesture.
        await gesture.up();
        await tester.pumpAndSettle();

        expect(find.text('Body Home'), findsOneWidget);
        expect(path.isEmpty, isTrue);
      },
    );

    testWidgets(
      'resolves titles from .navigationTitle (even unpinned root), routeTitle, and backHistoryTitleBuilder',
      (tester) async {
        final stackKey = GlobalKey<GlassNavigationStackState>();

        await tester.pumpWidget(
          CupertinoApp(
            home: GlassNavigationStack(
              key: stackKey,
              // Unpinned root screen that only uses .navigationTitle(...).
              root: const CupertinoPageScaffold(
                child: Center(child: Text('Unpinned Root')),
              ).navigationTitle('Library'),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Push a screen with a custom Row title + explicit routeTitle.
        stackKey.currentState!.push(
          _pinnedPage(
            title: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [Icon(CupertinoIcons.folder), Text('Ignored')],
            ),
            routeTitle: 'Albums',
            body: 'Body Albums',
          ),
        );
        await tester.pumpAndSettle();

        // Push a 3rd screen.
        stackKey.currentState!.push(
          _pinnedPage(title: const Text('Track'), body: 'Body Track'),
        );
        await tester.pumpAndSettle();

        await _holdBackButton(tester);
        expect(find.widgetWithText(GlassMenuItem, 'Albums'), findsOneWidget);
        expect(find.widgetWithText(GlassMenuItem, 'Library'), findsOneWidget);

        // Tap 'Library' to pop all the way back to the unpinned root.
        await tester.tap(find.widgetWithText(GlassMenuItem, 'Library'));
        await tester.pumpAndSettle();
        expect(find.text('Unpinned Root'), findsOneWidget);
      },
    );

    testWidgets(
      'falls back to localized Back for untitled root alongside titled ancestor, and skips menu when zero ancestors have titles',
      (tester) async {
        final stackKey = GlobalKey<GlassNavigationStackState>();

        await tester.pumpWidget(
          CupertinoApp(
            home: GlassNavigationStack(
              key: stackKey,
              root: _pinnedPage(body: 'Untitled Root'),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Push an untitled child: zero titled ancestors → menu must NOT open
        // (behaves as an ordinary tap-to-pop back button).
        stackKey.currentState!.push(_pinnedPage(body: 'Untitled Child'));
        await tester.pumpAndSettle();

        await _holdBackButton(tester);
        expect(find.byType(GlassMenuItem), findsNothing);
        expect(find.text('Untitled Root'), findsOneWidget);

        // Now push a titled screen then a 3rd screen: ancestors are
        // ['Settings', <untitled root>] → shows ['Settings', 'Back'].
        stackKey.currentState!.push(
          _pinnedPage(title: const Text('Settings'), body: 'Body Settings'),
        );
        await tester.pumpAndSettle();
        stackKey.currentState!.push(
          _pinnedPage(title: const Text('About'), body: 'Body About'),
        );
        await tester.pumpAndSettle();

        await _holdBackButton(tester);
        expect(find.widgetWithText(GlassMenuItem, 'Settings'), findsOneWidget);
        expect(find.widgetWithText(GlassMenuItem, 'Back'), findsOneWidget);
      },
    );

    testWidgets(
      'standalone GlassNavigationShell works automatically for pinned routes',
      (tester) async {
        final navKey = GlobalKey<NavigatorState>();

        await tester.pumpWidget(
          CupertinoApp(
            navigatorKey: navKey,
            builder: (context, child) => GlassNavigationShell(child: child!),
            home: _pinnedPage(title: const Text('Inbox'), body: 'Body Inbox'),
          ),
        );
        await tester.pumpAndSettle();

        navKey.currentState!.push(
          GlassPageRoute<void>(
            builder: (_) =>
                _pinnedPage(title: const Text('Thread'), body: 'Body Thread'),
          ),
        );
        await tester.pumpAndSettle();

        navKey.currentState!.push(
          GlassPageRoute<void>(
            builder: (_) => _pinnedPage(
              title: const Text('Attachment'),
              body: 'Body Attachment',
            ),
          ),
        );
        await tester.pumpAndSettle();

        await _holdBackButton(tester);
        expect(find.widgetWithText(GlassMenuItem, 'Thread'), findsOneWidget);
        expect(find.widgetWithText(GlassMenuItem, 'Inbox'), findsOneWidget);

        await tester.tap(find.widgetWithText(GlassMenuItem, 'Inbox'));
        await tester.pumpAndSettle();
        expect(find.text('Body Inbox'), findsOneWidget);
      },
    );

    testWidgets(
      'standalone GlassNavigationShell with GlassNavigationHistoryObserver tracks unpinned routes, CupertinoPageRoute.title, didReplace, and excludes PopupRoute',
      (tester) async {
        final navKey = GlobalKey<NavigatorState>();
        final observer = GlassNavigationHistoryObserver();

        await tester.pumpWidget(
          CupertinoApp(
            navigatorKey: navKey,
            navigatorObservers: [observer],
            builder: (context, child) => GlassNavigationShell(
              historyObserver: observer,
              child: child!,
            ),
            onGenerateRoute: (_) => CupertinoPageRoute<void>(
              title: 'Home Page',
              builder: (_) => const CupertinoPageScaffold(
                child: Center(child: Text('Unpinned Home')),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Push an unpinned route with CupertinoPageRoute.title.
        navKey.currentState!.push(
          CupertinoPageRoute<void>(
            title: 'Old Middle',
            builder: (_) => const CupertinoPageScaffold(
              child: Center(child: Text('Old Middle')),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Replace middle route to verify didReplace updates observer cleanly.
        navKey.currentState!.pushReplacement(
          CupertinoPageRoute<void>(
            title: 'New Middle',
            builder: (_) => const CupertinoPageScaffold(
              child: Center(child: Text('New Middle')),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Push a pinned leaf route.
        navKey.currentState!.push(
          GlassPageRoute<void>(
            builder: (_) =>
                _pinnedPage(title: const Text('Leaf'), body: 'Body Leaf'),
          ),
        );
        await tester.pumpAndSettle();

        await _holdBackButton(tester);
        expect(
          find.widgetWithText(GlassMenuItem, 'New Middle'),
          findsOneWidget,
        );
        expect(find.widgetWithText(GlassMenuItem, 'Old Middle'), findsNothing);
        expect(find.widgetWithText(GlassMenuItem, 'Home Page'), findsOneWidget);

        await tester.tap(find.widgetWithText(GlassMenuItem, 'Home Page'));
        await tester.pumpAndSettle();
        expect(find.text('Unpinned Home'), findsOneWidget);
      },
    );

    testWidgets(
      'custom onBack and enableBackButtonHistoryMenu: false suppress history menu',
      (tester) async {
        var customBackCount = 0;
        final stackKey = GlobalKey<GlassNavigationStackState>();

        await tester.pumpWidget(
          CupertinoApp(
            home: GlassNavigationStack(
              key: stackKey,
              root: _pinnedPage(title: const Text('Home'), body: 'Body Home'),
            ),
          ),
        );
        await tester.pumpAndSettle();

        stackKey.currentState!.push(
          _pinnedPage(
            title: const Text('Custom Back'),
            body: 'Body Custom',
            onBack: () => customBackCount++,
          ),
        );
        await tester.pumpAndSettle();

        await _holdBackButton(tester);
        expect(find.byType(GlassMenuItem), findsNothing);
        // Without a history menu, releasing invokes the custom onBack tap.
        expect(customBackCount, 1);

        await tester.tap(_pinnedBackButton());
        await tester.pumpAndSettle();
        expect(customBackCount, 2);

        // Verify shell-wide opt-out.
        final path = GlassNavigationPath(['detail']);
        addTearDown(path.dispose);
        await tester.pumpWidget(
          CupertinoApp(
            home: GlassNavigationStack(
              path: path,
              enableBackButtonHistoryMenu: false,
              root: _pinnedPage(title: const Text('Home'), body: 'Body Home'),
              destinations: {
                String: (_, __) => _pinnedPage(
                      title: const Text('Detail'),
                      body: 'Body Detail',
                    ),
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        await _holdBackButton(tester);
        expect(find.byType(GlassMenuItem), findsNothing);
      },
    );

    testWidgets(
      'backHistoryTitleBuilder overrides resolved route titles',
      (tester) async {
        final navKey = GlobalKey<NavigatorState>();
        final observer = GlassNavigationHistoryObserver();

        await tester.pumpWidget(
          CupertinoApp(
            navigatorKey: navKey,
            navigatorObservers: [observer],
            builder: (context, child) => GlassNavigationShell(
              historyObserver: observer,
              backHistoryTitleBuilder: (route) =>
                  route.settings.name == '/dash' ? 'Dashboard' : null,
              child: child!,
            ),
            onGenerateRoute: (_) => GlassPageRoute<void>(
              settings: const RouteSettings(name: '/dash'),
              builder: (_) =>
                  _pinnedPage(title: const Text('Raw'), body: 'Body Dash'),
            ),
          ),
        );
        await tester.pumpAndSettle();

        navKey.currentState!.push(
          GlassPageRoute<void>(
            builder: (_) =>
                _pinnedPage(title: const Text('Report'), body: 'Body Report'),
          ),
        );
        await tester.pumpAndSettle();

        await _holdBackButton(tester);
        expect(find.widgetWithText(GlassMenuItem, 'Dashboard'), findsOneWidget);
        expect(find.widgetWithText(GlassMenuItem, 'Raw'), findsNothing);
      },
    );

    testWidgets(
      'Escape key and barrier tap dismiss open history menu without popping',
      (tester) async {
        final path = GlassNavigationPath(['detail']);
        addTearDown(path.dispose);

        await tester.pumpWidget(
          CupertinoApp(
            home: GlassNavigationStack(
              path: path,
              root: _pinnedPage(title: const Text('Home'), body: 'Body Home'),
              destinations: {
                String: (_, __) => _pinnedPage(
                      title: const Text('Detail'),
                      body: 'Body Detail',
                    ),
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Dismiss via Escape key.
        await _holdBackButton(tester);
        expect(find.widgetWithText(GlassMenuItem, 'Home'), findsOneWidget);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.byType(GlassMenuItem), findsNothing);
        expect(find.text('Body Detail'), findsOneWidget);

        // Dismiss via barrier tap.
        await _holdBackButton(tester);
        expect(find.widgetWithText(GlassMenuItem, 'Home'), findsOneWidget);
        await tester.tapAt(const Offset(700, 500));
        await tester.pumpAndSettle();
        expect(find.byType(GlassMenuItem), findsNothing);
        expect(find.text('Body Detail'), findsOneWidget);
      },
    );

    testWidgets(
      'works in RTL layout and exposes accessibility long-press action',
      (tester) async {
        final semanticsHandle = tester.ensureSemantics();
        try {
          final path = GlassNavigationPath(['detail']);
          addTearDown(path.dispose);

          await tester.pumpWidget(
            CupertinoApp(
              home: Directionality(
                textDirection: TextDirection.rtl,
                child: GlassNavigationStack(
                  path: path,
                  root:
                      _pinnedPage(title: const Text('Home'), body: 'Body Home'),
                  destinations: {
                    String: (_, __) => _pinnedPage(
                          title: const Text('Detail'),
                          body: 'Body Detail',
                        ),
                  },
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          // Verify Semantics long-press action is exposed and opens the menu.
          final backSemantics =
              tester.getSemantics(find.bySemanticsLabel('Back'));
          expect(
            backSemantics
                .getSemanticsData()
                .hasAction(SemanticsAction.longPress),
            isTrue,
          );
          tester.binding.pipelineOwner.semanticsOwner!.performAction(
            backSemantics.id,
            SemanticsAction.longPress,
          );
          await tester.pumpAndSettle();
          expect(find.widgetWithText(GlassMenuItem, 'Home'), findsOneWidget);

          await tester.tap(find.widgetWithText(GlassMenuItem, 'Home'));
          await tester.pumpAndSettle();
          expect(find.text('Body Home'), findsOneWidget);
        } finally {
          semanticsHandle.dispose();
        }
      },
    );

    testWidgets(
      'dragging away off the menu and releasing does not accidentally pop',
      (tester) async {
        final path = GlassNavigationPath(['category', 'detail']);
        addTearDown(path.dispose);

        await tester.pumpWidget(
          CupertinoApp(
            home: GlassNavigationStack(
              path: path,
              root: _pinnedPage(title: const Text('Home'), body: 'Body Home'),
              destinations: {
                String: (context, value) {
                  final id = value as String;
                  return _pinnedPage(
                    title: Text(id == 'category' ? 'Category' : 'Detail'),
                    body: 'Body $id',
                  );
                },
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        final backCenter = tester.getCenter(_pinnedBackButton());
        final gesture = await tester.startGesture(backCenter);
        await tester.pump(const Duration(milliseconds: 650));
        await tester.pump(const Duration(milliseconds: 300));

        // Drag far away from the menu, then lift.
        await gesture.moveTo(const Offset(750, 550));
        await tester.pump(const Duration(milliseconds: 50));
        await gesture.up();
        await tester.pumpAndSettle();

        // Should NOT have popped; still on Detail.
        expect(find.text('Body detail'), findsOneWidget);
        expect(path.elements, ['category', 'detail']);
      },
    );

    testWidgets(
      'GlassNavigationHistoryObserver ignores PopupRoute and tracks didRemove',
      (tester) async {
        final navKey = GlobalKey<NavigatorState>();
        final observer = GlassNavigationHistoryObserver();
        late ModalRoute<void> middleRoute;

        await tester.pumpWidget(
          CupertinoApp(
            navigatorKey: navKey,
            navigatorObservers: [observer],
            builder: (context, child) => GlassNavigationShell(
              historyObserver: observer,
              child: child!,
            ),
            home: _pinnedPage(title: const Text('Root'), body: 'Body Root'),
          ),
        );
        await tester.pumpAndSettle();

        middleRoute = GlassPageRoute<void>(
          builder: (_) =>
              _pinnedPage(title: const Text('Middle'), body: 'Body Middle'),
        );
        navKey.currentState!.push(middleRoute);
        await tester.pumpAndSettle();

        navKey.currentState!.push(
          GlassPageRoute<void>(
            builder: (_) =>
                _pinnedPage(title: const Text('Top'), body: 'Body Top'),
          ),
        );
        await tester.pumpAndSettle();

        // Present and dismiss a PopupRoute (dialog): must never enter history.
        showCupertinoDialog<void>(
          context: navKey.currentContext!,
          builder: (_) => const CupertinoAlertDialog(title: Text('Alert')),
        );
        await tester.pumpAndSettle();
        navKey.currentState!.pop();
        await tester.pumpAndSettle();

        // Remove middleRoute beneath Top via removeRoute.
        navKey.currentState!.removeRoute(middleRoute);
        await tester.pumpAndSettle();

        await _holdBackButton(tester);
        expect(find.widgetWithText(GlassMenuItem, 'Middle'), findsNothing);
        expect(find.widgetWithText(GlassMenuItem, 'Root'), findsOneWidget);
      },
    );
  });
}
