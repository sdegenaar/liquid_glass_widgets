import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:liquid_glass_widgets_example/wanderlust/wanderlust_demo.dart';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await LiquidGlassWidgets.initialize();
  });

  Future<void> pumpApp(
    WidgetTester tester,
    Brightness b, {
    Size physicalSize = const Size(1206, 2622),
    double dpr = 3,
    Widget Function(
      Brightness brightness,
      Color accent,
      ValueChanged<Brightness> onBrightnessChanged,
      ValueChanged<Color> onAccentChanged,
    )? home,
  }) async {
    tester.view.physicalSize = physicalSize;
    tester.view.devicePixelRatio = dpr;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      LiquidGlassWidgets.wrap(
        child: WanderlustApp(initialBrightness: b, home: home),
      ),
    );
    await tester.pump(const Duration(milliseconds: 600));
  }

  for (final b in Brightness.values) {
    testWidgets('home renders without errors in ${b.name}', (tester) async {
      await pumpApp(tester, b);
      expect(find.text('WANDERLUST'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('route-pushed WanderlustDemo exposes a back button to exit',
      (tester) async {
    tester.view.physicalSize = const Size(1206, 2622);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      LiquidGlassWidgets.wrap(
        child: CupertinoApp(
          home: Builder(
            builder: (context) => CupertinoButton(
              child: const Text('Launch'),
              onPressed: () => Navigator.of(context).push(
                CupertinoPageRoute<void>(
                  builder: (_) => const WanderlustDemo(),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Launch'));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('WANDERLUST'), findsOneWidget);
    expect(find.byIcon(CupertinoIcons.back), findsOneWidget);

    await tester.tap(find.byIcon(CupertinoIcons.back));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Launch'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('hero page control advances smoothly and loops without remount',
      (tester) async {
    await pumpApp(tester, Brightness.light);
    final pcFinder = find.byType(GlassPageControl);
    expect(pcFinder, findsOneWidget);
    final initialElement = tester.element(pcFinder);

    final initialWidget = tester.widget<GlassPageControl>(pcFinder);
    expect(initialWidget.height, lessThanOrEqualTo(32));
    expect(initialWidget.settings, equals(LiquidGlassSettings.ios27Dark));
    expect(initialWidget.currentPage, 0);

    for (var expected = 1; expected <= 5; expected++) {
      await tester.tap(pcFinder);
      await tester.pump(const Duration(milliseconds: 600));
      expect(tester.element(pcFinder), same(initialElement));
      expect(
        tester.widget<GlassPageControl>(pcFinder).currentPage,
        expected % 5,
      );
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'Explore button flies Hero from top banner while feed card flies from card',
      (tester) async {
    await pumpApp(tester, Brightness.dark);

    // 1. Tap Explore on the top hero banner -> DetailPage uses hero_banner_* tag.
    await tester.tap(find.text('Explore').first);
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    final heroDetail = tester.widget<DetailPage>(find.byType(DetailPage));
    expect(heroDetail.heroTag, startsWith('hero_banner_9_'));
    expect(heroDetail.titleHeroTag, startsWith('hero_title_9_'));
    expect(tester.takeException(), isNull);

    // Pop back to Home.
    await tester.tap(find.byIcon(CupertinoIcons.back));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    // 2. Scroll down and tap a feed card -> DetailPage uses card_* tag.
    final scrollable = find.byType(CustomScrollView).first;
    for (var i = 0; i < 4; i++) {
      await tester.drag(scrollable, const Offset(0, -320));
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pump(const Duration(milliseconds: 400));

    await tester.tap(find.text('Blue Medina Riad').first);
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    final cardDetail = tester.widget<DetailPage>(find.byType(DetailPage));
    expect(cardDetail.heroTag, equals('card_10'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('scrolling past the hero preserves scroll offset without snap',
      (tester) async {
    await pumpApp(tester, Brightness.light);
    final scrollable = find.byType(CustomScrollView).first;

    // Drag down past _heroHeight - 150 so _pastHero flips false -> true.
    for (var i = 0; i < 4; i++) {
      await tester.drag(scrollable, const Offset(0, -320));
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pump(const Duration(milliseconds: 400));

    final scrollPosition = tester
        .state<ScrollableState>(find.descendant(
          of: scrollable,
          matching: find.byType(Scrollable),
        ))
        .position;
    expect(scrollPosition.pixels, greaterThan(600));
    final appBar = tester.widget<GlassAppBar>(find.byType(GlassAppBar));
    expect(appBar.backdropBlurSigma, greaterThan(0));
    expect(tester.takeException(), isNull);
  });

  testWidgets('scrolled light home with profile menu keeps GlassAppBar wired',
      (tester) async {
    await pumpApp(
      tester,
      Brightness.light,
      home: (brightness, accent, setB, setA) => HomePage(
        brightness: brightness,
        accent: accent,
        onBrightnessChanged: setB,
        onAccentChanged: setA,
        initialScroll: 840,
        initialOpen: 'profile',
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));

    final appBar = tester.widget<GlassAppBar>(find.byType(GlassAppBar));
    expect(appBar.scrollController, isNotNull);
    expect(appBar.surfaceStyle, GlassAppBarSurfaceStyle.fullBlur);
    expect(find.text('Accent Colour'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('trips tab lists upcoming and past stays', (tester) async {
    await pumpApp(tester, Brightness.dark);
    await tester.tap(find.text('Trips').first);
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('UPCOMING'), findsOneWidget);
    expect(find.text('PAST STAYS'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('saved tab renders saved items in light mode', (tester) async {
    await pumpApp(tester, Brightness.light);
    await tester.tap(find.text('Saved').first);
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('2 stays'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('filter sheet opens and toggles without errors', (tester) async {
    await pumpApp(
      tester,
      Brightness.light,
      home: (brightness, accent, setB, setA) => HomePage(
        brightness: brightness,
        accent: accent,
        onBrightnessChanged: setB,
        onAccentChanged: setA,
        initialScroll: 840,
        initialOpen: 'filter',
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Filters'), findsOneWidget);
    expect(find.text('Instant Book'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('detail page switches segments and confirms a reservation',
      (tester) async {
    var reservedCount = 0;
    tester.view.physicalSize = const Size(1206, 2622);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      LiquidGlassWidgets.wrap(
        child: GlassTheme(
          data: GlassThemeData.ios27(brightness: Brightness.dark),
          child: CupertinoApp(
            home: DetailPage(
              destination: sampleDestinations.first,
              isFavorite: false,
              onFavoriteToggle: () {},
              onReserved: (_) => reservedCount++,
              showTip: false,
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('About this stay'), findsOneWidget);
    expect(find.text('Bath'), findsOneWidget);
    await tester.tap(find.text('Reviews'));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('Guest reviews'), findsOneWidget);

    await tester.tap(find.text('Reserve'));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Confirm reservation'), findsOneWidget);

    await tester.tap(find.text('Confirm reservation'));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(reservedCount, 1);
    expect(find.text('Reservation confirmed'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final b in Brightness.values) {
    testWidgets('concierge adapts to ${b.name} and answers a suggestion',
        (tester) async {
      tester.view.physicalSize = const Size(1206, 2622);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        LiquidGlassWidgets.wrap(
          child: GlassTheme(
            data: GlassThemeData.ios27(brightness: b),
            child: CupertinoApp(
              theme: CupertinoThemeData(brightness: b),
              home: const ConciergePage(),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 600));
      await tester.tap(find.text('Best time to visit Santorini?'));
      await tester.pump(const Duration(milliseconds: 1500));
      expect(find.textContaining('Late May'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('narrow iPhone SE width renders without overflow',
      (tester) async {
    await pumpApp(
      tester,
      Brightness.dark,
      physicalSize: const Size(750, 1334),
      dpr: 2,
    );
    expect(find.text('WANDERLUST'), findsOneWidget);
    await tester.tap(find.text('Trips').first);
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('UPCOMING'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
