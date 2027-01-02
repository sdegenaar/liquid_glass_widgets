import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:liquid_glass_widgets/src/utils/ios_accessibility_bridge.dart';

void main() {
  // -------------------------------------------------------------------------
  // GlassAccessibilityData
  // -------------------------------------------------------------------------

  group('GlassAccessibilityData', () {
    test('defaults has no restrictions', () {
      const data = GlassAccessibilityData.defaults;
      expect(data.reduceMotion, isFalse);
      expect(data.reduceTransparency, isFalse);
    });

    test('equality holds when fields match', () {
      const a =
          GlassAccessibilityData(reduceMotion: true, reduceTransparency: false);
      const b =
          GlassAccessibilityData(reduceMotion: true, reduceTransparency: false);
      expect(a, equals(b));
      expect(a.hashCode, equals(b.hashCode));
    });

    test('equality fails when fields differ', () {
      const a =
          GlassAccessibilityData(reduceMotion: true, reduceTransparency: false);
      const b = GlassAccessibilityData(
          reduceMotion: false, reduceTransparency: false);
      expect(a, isNot(equals(b)));
    });

    test('toString includes both fields', () {
      const data =
          GlassAccessibilityData(reduceMotion: true, reduceTransparency: false);
      expect(data.toString(), contains('reduceMotion: true'));
      expect(data.toString(), contains('reduceTransparency: false'));
    });
  });

  // -------------------------------------------------------------------------
  // GlassAccessibilityScope — of() / maybeOf()
  // -------------------------------------------------------------------------

  group('GlassAccessibilityScope.of / maybeOf', () {
    testWidgets('of() returns defaults when no scope is in tree',
        (tester) async {
      GlassAccessibilityData? captured;

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) {
              captured = GlassAccessibilityData.of(context);
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      expect(captured, equals(GlassAccessibilityData.defaults));
    });

    testWidgets('maybeOf() returns null when no scope is in tree',
        (tester) async {
      GlassAccessibilityData? captured;

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) {
              captured = GlassAccessibilityData.maybeOf(context);
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      expect(captured, isNull);
    });

    testWidgets('of() returns data when scope is present', (tester) async {
      GlassAccessibilityData? captured;

      await tester.pumpWidget(
        MaterialApp(
          home: GlassAccessibilityScope(
            reduceMotion: true,
            reduceTransparency: true,
            child: Builder(
              builder: (context) {
                captured = GlassAccessibilityData.of(context);
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      );

      expect(captured?.reduceMotion, isTrue);
      expect(captured?.reduceTransparency, isTrue);
    });

    testWidgets('maybeOf() returns data when scope is present', (tester) async {
      GlassAccessibilityData? captured;

      await tester.pumpWidget(
        MaterialApp(
          home: GlassAccessibilityScope(
            reduceMotion: false,
            reduceTransparency: true,
            child: Builder(
              builder: (context) {
                captured = GlassAccessibilityData.maybeOf(context);
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      );

      expect(captured, isNotNull);
      expect(captured?.reduceTransparency, isTrue);
    });
  });

  // -------------------------------------------------------------------------
  // GlassAccessibilityScope — iOS Reduce Motion
  // -------------------------------------------------------------------------

  group('GlassAccessibilityScope — iOS Reduce Motion', () {
    testWidgets('reads platform reduceMotion when disableAnimations is false', (
      tester,
    ) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(reduceMotion: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );

      GlassAccessibilityData? captured;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) {
              captured = GlassAccessibilityData.of(context);
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      expect(captured?.reduceMotion, isTrue);
    });
  });

  // -------------------------------------------------------------------------
  // GlassAccessibilityScope — explicit overrides
  // -------------------------------------------------------------------------

  group('GlassAccessibilityScope — explicit overrides', () {
    testWidgets('explicit reduceMotion=true overrides MediaQuery false',
        (tester) async {
      GlassAccessibilityData? captured;

      await tester.pumpWidget(
        MediaQuery(
          // System says no disable-animations
          data: const MediaQueryData(disableAnimations: false),
          child: MaterialApp(
            home: GlassAccessibilityScope(
              reduceMotion: true, // explicit override
              child: Builder(
                builder: (context) {
                  captured = GlassAccessibilityData.of(context);
                  return const SizedBox.shrink();
                },
              ),
            ),
          ),
        ),
      );

      expect(captured?.reduceMotion, isTrue);
    });

    testWidgets('explicit reduceMotion=false overrides MediaQuery true',
        (tester) async {
      GlassAccessibilityData? captured;

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: MaterialApp(
            home: GlassAccessibilityScope(
              reduceMotion: false, // explicit opt-out
              child: Builder(
                builder: (context) {
                  captured = GlassAccessibilityData.of(context);
                  return const SizedBox.shrink();
                },
              ),
            ),
          ),
        ),
      );

      expect(captured?.reduceMotion, isFalse);
    });

    testWidgets('null reduceMotion delegates to MediaQuery.disableAnimations',
        (tester) async {
      GlassAccessibilityData? captured;

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: MaterialApp(
            home: GlassAccessibilityScope(
              // reduceMotion not provided → reads from MediaQuery
              child: Builder(
                builder: (context) {
                  captured = GlassAccessibilityData.of(context);
                  return const SizedBox.shrink();
                },
              ),
            ),
          ),
        ),
      );

      expect(captured?.reduceMotion, isTrue);
    });

    testWidgets('null reduceTransparency delegates to MediaQuery.highContrast',
        (tester) async {
      GlassAccessibilityData? captured;

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(highContrast: true),
          child: MaterialApp(
            home: GlassAccessibilityScope(
              // reduceTransparency not provided → reads from MediaQuery
              child: Builder(
                builder: (context) {
                  captured = GlassAccessibilityData.of(context);
                  return const SizedBox.shrink();
                },
              ),
            ),
          ),
        ),
      );

      expect(captured?.reduceTransparency, isTrue);
    });
  });

  // -------------------------------------------------------------------------
  // GlassAccessibilityScope — reactive rebuilds
  // -------------------------------------------------------------------------

  group('GlassAccessibilityScope — reactive rebuilds', () {
    testWidgets('rebuilds dependents when MediaQuery.disableAnimations changes',
        (tester) async {
      final mediaQueryData = ValueNotifier(
        const MediaQueryData(disableAnimations: false),
      );
      addTearDown(mediaQueryData.dispose);

      final captured = <bool>[];

      await tester.pumpWidget(
        ValueListenableBuilder<MediaQueryData>(
          valueListenable: mediaQueryData,
          builder: (_, data, __) => MediaQuery(
            data: data,
            child: MaterialApp(
              home: GlassAccessibilityScope(
                child: Builder(
                  builder: (context) {
                    captured
                        .add(GlassAccessibilityData.of(context).reduceMotion);
                    return const SizedBox.shrink();
                  },
                ),
              ),
            ),
          ),
        ),
      );

      // Initially false
      expect(captured.last, isFalse);

      // Simulate the user enabling Reduce Motion
      mediaQueryData.value = const MediaQueryData(disableAnimations: true);
      await tester.pump();

      expect(captured.last, isTrue);
    });

    testWidgets('rebuilds dependents when explicit override changes',
        (tester) async {
      final override = ValueNotifier<bool?>(null);
      addTearDown(override.dispose);

      final captured = <bool>[];

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(disableAnimations: false),
          child: MaterialApp(
            home: ValueListenableBuilder<bool?>(
              valueListenable: override,
              builder: (_, value, __) => GlassAccessibilityScope(
                reduceMotion: value,
                child: Builder(
                  builder: (context) {
                    captured
                        .add(GlassAccessibilityData.of(context).reduceMotion);
                    return const SizedBox.shrink();
                  },
                ),
              ),
            ),
          ),
        ),
      );

      expect(captured.last, isFalse); // reads MediaQuery (false)

      override.value = true; // force override
      await tester.pump();
      expect(captured.last, isTrue);

      override.value = null; // back to system (false)
      await tester.pump();
      expect(captured.last, isFalse);
    });
  });

  // -------------------------------------------------------------------------
  // GlassAccessibilityScope — child passes through
  // -------------------------------------------------------------------------

  testWidgets('GlassAccessibilityScope renders its child', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: GlassAccessibilityScope(
          child: SizedBox(key: Key('inner'), width: 100, height: 100),
        ),
      ),
    );

    expect(find.byKey(const Key('inner')), findsOneWidget);
  });

  // -------------------------------------------------------------------------
  // LiquidGlassWidgets.respectSystemAccessibility global flag
  // -------------------------------------------------------------------------

  group('LiquidGlassWidgets.respectSystemAccessibility global flag', () {
    // Always reset to safe default after each test so state doesn't bleed.
    tearDown(() => LiquidGlassWidgets.respectSystemAccessibility = true);

    testWidgets(
        'when false, of() returns defaults even if MediaQuery has reduce-motion',
        (tester) async {
      LiquidGlassWidgets.respectSystemAccessibility = false;

      GlassAccessibilityData? captured;

      await tester.pumpWidget(
        MediaQuery(
          data:
              const MediaQueryData(disableAnimations: true, highContrast: true),
          child: MaterialApp(
            home: Builder(
              builder: (context) {
                captured = GlassAccessibilityData.of(context);
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      );

      expect(captured?.reduceMotion, isFalse,
          reason: 'Global flag=false should ignore MediaQuery');
      expect(captured?.reduceTransparency, isFalse,
          reason: 'Global flag=false should ignore MediaQuery');
    });

    testWidgets(
        'when false, an explicit GlassAccessibilityScope still overrides',
        (tester) async {
      LiquidGlassWidgets.respectSystemAccessibility = false;

      GlassAccessibilityData? captured;

      await tester.pumpWidget(
        MaterialApp(
          home: GlassAccessibilityScope(
            reduceMotion: true, // explicit override
            child: Builder(
              builder: (context) {
                captured = GlassAccessibilityData.of(context);
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      );

      // Scope wins regardless of global flag
      expect(captured?.reduceMotion, isTrue);
    });

    testWidgets('can be restored to true after being set to false',
        (tester) async {
      LiquidGlassWidgets.respectSystemAccessibility = false;
      LiquidGlassWidgets.respectSystemAccessibility = true;

      GlassAccessibilityData? captured;

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: MaterialApp(
            home: Builder(
              builder: (context) {
                captured = GlassAccessibilityData.of(context);
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      );

      expect(captured?.reduceMotion, isTrue,
          reason:
              'After restoring to true, MediaQuery should be respected again');
    });
  });

  group('GlassAccessibilityScope — live platform AccessibilityFeatures', () {
    testWidgets(
      'rebuilds descendants when platform reduceMotion toggles at runtime',
      (tester) async {
        tester.platformDispatcher.accessibilityFeaturesTestValue =
            const FakeAccessibilityFeatures(reduceMotion: false);
        addTearDown(
          tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
        );

        final observed = <bool>[];
        await tester.pumpWidget(
          MaterialApp(
            home: GlassAccessibilityScope(
              child: Builder(
                builder: (context) {
                  observed.add(GlassAccessibilityData.of(context).reduceMotion);
                  return const SizedBox.shrink();
                },
              ),
            ),
          ),
        );

        expect(observed.last, isFalse);

        tester.platformDispatcher.accessibilityFeaturesTestValue =
            const FakeAccessibilityFeatures(reduceMotion: true);
        tester.binding.handleAccessibilityFeaturesChanged();
        await tester.pump();

        expect(observed.last, isTrue);

        tester.platformDispatcher.accessibilityFeaturesTestValue =
            const FakeAccessibilityFeatures(reduceMotion: false);
        tester.binding.handleAccessibilityFeaturesChanged();
        await tester.pump();

        expect(observed.last, isFalse);
      },
    );
  });

  group('GlassAccessibilityScope — native iOS Reduce Transparency bridge', () {
    const channel = MethodChannel('liquid_glass_widgets/accessibility');

    tearDown(() {
      IosAccessibilityBridge.instance.debugReset();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    testWidgets(
      'reads UIAccessibility.isReduceTransparencyEnabled and reacts to live didChange',
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
      (tester) async {
        final messenger = tester.binding.defaultBinaryMessenger;
        messenger.setMockMethodCallHandler(channel, (call) async {
          expect(call.method, 'observe');
          return true;
        });

        final observed = <bool>[];
        await tester.pumpWidget(
          MediaQuery(
            // Increase Contrast is OFF; native Reduce Transparency is ON.
            data: const MediaQueryData(highContrast: false),
            child: MaterialApp(
              home: GlassAccessibilityScope(
                child: Builder(
                  builder: (context) {
                    observed.add(
                      GlassAccessibilityData.of(context).reduceTransparency,
                    );
                    return const SizedBox.shrink();
                  },
                ),
              ),
            ),
          ),
        );

        // Before the async observe() response settles, falls back to MediaQuery.
        expect(observed.last, isFalse);
        await tester.pump();
        expect(observed.last, isTrue);

        // Live OS toggle OFF via reduceTransparencyStatusDidChangeNotification.
        await messenger.handlePlatformMessage(
          channel.name,
          channel.codec.encodeMethodCall(const MethodCall('didChange', false)),
          (_) {},
        );
        await tester.pump();
        expect(observed.last, isFalse);

        // Live OS toggle ON again.
        await messenger.handlePlatformMessage(
          channel.name,
          channel.codec.encodeMethodCall(const MethodCall('didChange', true)),
          (_) {},
        );
        await tester.pump();
        expect(observed.last, isTrue);
      },
    );

    testWidgets(
      'native iOS false prevents highContrast=true from falsely disabling glass',
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
      (tester) async {
        final messenger = tester.binding.defaultBinaryMessenger;
        messenger.setMockMethodCallHandler(channel, (call) async => false);

        GlassAccessibilityData? captured;
        await tester.pumpWidget(
          MediaQuery(
            // Increase Contrast ON, native Reduce Transparency OFF.
            data: const MediaQueryData(highContrast: true),
            child: MaterialApp(
              home: GlassAccessibilityScope(
                child: Builder(
                  builder: (context) {
                    captured = GlassAccessibilityData.of(context);
                    return const SizedBox.shrink();
                  },
                ),
              ),
            ),
          ),
        );

        await tester.pump();
        expect(captured?.reduceTransparency, isFalse);
      },
    );

    testWidgets(
      'explicit reduceTransparency override wins over native iOS value',
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
      (tester) async {
        final messenger = tester.binding.defaultBinaryMessenger;
        messenger.setMockMethodCallHandler(channel, (call) async => true);

        GlassAccessibilityData? captured;
        await tester.pumpWidget(
          MaterialApp(
            home: GlassAccessibilityScope(
              reduceTransparency: false,
              child: Builder(
                builder: (context) {
                  captured = GlassAccessibilityData.of(context);
                  return const SizedBox.shrink();
                },
              ),
            ),
          ),
        );

        await tester.pump();
        expect(captured?.reduceTransparency, isFalse);
      },
    );

    testWidgets(
      'falls back cleanly to MediaQuery.highContrast when plugin is unregistered',
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
      (tester) async {
        // No mock handler → MissingPluginException caught internally.

        GlassAccessibilityData? captured;
        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(highContrast: true),
            child: MaterialApp(
              home: GlassAccessibilityScope(
                child: Builder(
                  builder: (context) {
                    captured = GlassAccessibilityData.of(context);
                    return const SizedBox.shrink();
                  },
                ),
              ),
            ),
          ),
        );

        await tester.pump();
        expect(IosAccessibilityBridge.instance.value, isNull);
        expect(captured?.reduceTransparency, isTrue);
      },
    );

    testWidgets(
      'LiquidGlassWidgets.initialize pre-warms native iOS reduceTransparency '
      'so frame 0 reads the real OS value with zero fallback frame',
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
      (tester) async {
        final messenger = tester.binding.defaultBinaryMessenger;
        messenger.setMockMethodCallHandler(channel, (call) async => true);

        await LiquidGlassWidgets.initialize(
          enablePerformanceMonitor: false,
          warmUpMode: GlassWarmUpMode.never,
        );

        GlassAccessibilityData? frameZero;
        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(highContrast: false),
            child: MaterialApp(
              home: GlassAccessibilityScope(
                child: Builder(
                  builder: (context) {
                    frameZero ??= GlassAccessibilityData.of(context);
                    return const SizedBox.shrink();
                  },
                ),
              ),
            ),
          ),
        );

        expect(frameZero?.reduceTransparency, isTrue);
      },
    );

    testWidgets(
      'AdaptiveGlass reacts live to iOS reduceTransparency toggles even without '
      'an enclosing GlassAccessibilityScope',
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
      (tester) async {
        final messenger = tester.binding.defaultBinaryMessenger;
        messenger.setMockMethodCallHandler(channel, (call) async => false);

        await tester.pumpWidget(
          const MediaQuery(
            data: MediaQueryData(highContrast: false),
            child: MaterialApp(
              home: Center(
                child: AdaptiveGlass(
                  shape: LiquidRoundedSuperellipse(borderRadius: 16),
                  settings: LiquidGlassSettings.ios27Light,
                  quality: GlassQuality.standard,
                  child: SizedBox(width: 100, height: 44),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        expect(find.byType(LightweightLiquidGlass), findsOneWidget);

        // Native iOS pushes Reduce Transparency -> true without any
        // GlassAccessibilityScope wrapper in the app tree.
        const codec = StandardMethodCodec();
        await messenger.handlePlatformMessage(
          channel.name,
          codec.encodeMethodCall(const MethodCall('didChange', true)),
          (_) {},
        );
        await tester.pump();
        expect(find.byType(LightweightLiquidGlass), findsNothing);
        expect(find.byType(BackdropFilter), findsOneWidget);
      },
    );
  });
}
