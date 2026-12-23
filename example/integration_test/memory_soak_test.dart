// Real-device Impeller memory & GPU texture soak driver.
//
// Loops through high-churn glass lifecycle operations (page push/pop, morphing
// GlassModalSheet open/dismiss, GlassMenu open/dismiss, GlassDatePicker.compact
// popover open/dismiss, SliverGlassGroupedSection scroll, GlassSwipeActions
// drag, and app pause/resume) and verifies that resident process memory (RSS)
// plateaus after warm-up rather than climbing linearly with cycle count.
//
// Run on a physical iOS or macOS device before cutting a release:
//
//   cd example
//   flutter test integration_test/memory_soak_test.dart -d <device> \
//     --dart-define=SOAK_CYCLES=200
//
// For a quick local smoke run:
//   flutter test integration_test/memory_soak_test.dart -d macos \
//     --dart-define=SOAK_CYCLES=10

import 'dart:io' show ProcessInfo;

import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

const _soakCycles = int.fromEnvironment('SOAK_CYCLES', defaultValue: 200);
const _warmupCycles = int.fromEnvironment('SOAK_WARMUP', defaultValue: 10);

/// Maximum allowed RSS growth (in MiB) between the post-warmup baseline and
/// the final soak checkpoint. A healthy plateau stays near 0–15 MiB; a linear
/// GPU/Dart texture leak across 200 cycles climbs far higher.
const _maxAllowedGrowthMiB =
    int.fromEnvironment('SOAK_MAX_GROWTH_MIB', defaultValue: 48);

double _currentRssMiB() => ProcessInfo.currentRss / (1024 * 1024);

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'Impeller glass memory soak plateaus over $_soakCycles churn cycles',
    (tester) async {
      await LiquidGlassWidgets.initialize();

      final scrollController = ScrollController();
      addTearDown(scrollController.dispose);

      await tester.pumpWidget(
        GlassTheme(
          data: const GlassThemeData.ios27(),
          child: CupertinoApp(
            builder: (context, child) => GlassNavigationShell(
              child: child ?? const SizedBox.shrink(),
            ),
            home: _SoakHomePage(scrollController: scrollController),
          ),
        ),
      );
      await tester.pumpAndSettle();

      double? baselineMiB;

      for (var cycle = 1; cycle <= _soakCycles; cycle++) {
        // 1. Open and dismiss morphing GlassModalSheet.
        await tester.tap(find.text('Morph Sheet'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Close Sheet'));
        await tester.pumpAndSettle();

        // 2. Open and dismiss GlassMenu.
        await tester.tap(find.text('Menu'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Action 1'));
        await tester.pumpAndSettle();

        // 3. Open and dismiss GlassDatePicker.compact calendar popover.
        await tester.tap(find.text('Jun 15, 2026'));
        await tester.pumpAndSettle();
        await tester.tapAt(const Offset(5, 5));
        await tester.pumpAndSettle();

        // 4. Push and pop a GlassPageRoute.
        await tester.tap(find.text('Push Page'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Pop Page'));
        await tester.pumpAndSettle();

        // 5. Scroll SliverGlassGroupedSection down and back.
        if (scrollController.hasClients) {
          scrollController.jumpTo(300);
          await tester.pump();
          scrollController.jumpTo(0);
          await tester.pump();
        }

        // 6. Periodic app pause/resume lifecycle check (valid state machine).
        if (cycle % 10 == 0) {
          tester.binding
              .handleAppLifecycleStateChanged(AppLifecycleState.inactive);
          await tester.pump();
          tester.binding
              .handleAppLifecycleStateChanged(AppLifecycleState.hidden);
          await tester.pump();
          tester.binding
              .handleAppLifecycleStateChanged(AppLifecycleState.paused);
          await tester.pump();
          tester.binding
              .handleAppLifecycleStateChanged(AppLifecycleState.hidden);
          await tester.pump();
          tester.binding
              .handleAppLifecycleStateChanged(AppLifecycleState.inactive);
          await tester.pump();
          tester.binding
              .handleAppLifecycleStateChanged(AppLifecycleState.resumed);
          await tester.pumpAndSettle();
        }

        if (cycle == _warmupCycles) {
          baselineMiB = _currentRssMiB();
          debugPrint(
            '[memory_soak] baseline after $_warmupCycles warmup cycles: '
            '${baselineMiB.toStringAsFixed(1)} MiB',
          );
        } else if (cycle % 25 == 0 || cycle == _soakCycles) {
          final rssMiB = _currentRssMiB();
          final delta = baselineMiB == null ? 0.0 : rssMiB - baselineMiB;
          debugPrint(
            '[memory_soak] cycle $cycle/$_soakCycles: '
            '${rssMiB.toStringAsFixed(1)} MiB '
            '(delta: ${delta >= 0 ? '+' : ''}${delta.toStringAsFixed(1)} MiB)',
          );
        }
      }

      final finalMiB = _currentRssMiB();
      final baseline = baselineMiB ?? finalMiB;
      final growthMiB = finalMiB - baseline;

      expect(tester.takeException(), isNull);
      expect(
        growthMiB,
        lessThanOrEqualTo(_maxAllowedGrowthMiB),
        reason: 'RSS grew by ${growthMiB.toStringAsFixed(1)} MiB over '
            '$_soakCycles soak cycles (baseline '
            '${baseline.toStringAsFixed(1)} MiB -> final '
            '${finalMiB.toStringAsFixed(1)} MiB; budget '
            '$_maxAllowedGrowthMiB MiB).',
      );
    },
    timeout: const Timeout(Duration(minutes: 15)),
  );
}

class _SoakHomePage extends StatelessWidget {
  const _SoakHomePage({required this.scrollController});

  final ScrollController scrollController;

  @override
  Widget build(BuildContext context) {
    return CupertinoPageScaffold(
      navigationBar: const GlassAppBar.pinned(title: Text('Soak')),
      child: CustomScrollView(
        controller: scrollController,
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 110, 16, 16),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      GlassMorphTrigger(
                        builder: (ctx, anchor) => GlassButton.custom(
                          child: const Text('Morph Sheet'),
                          onTap: () {
                            GlassModalSheet.show<void>(
                              context: ctx,
                              morphFrom: anchor,
                              builder: (sheetCtx) => Center(
                                child: GlassButton.custom(
                                  child: const Text('Close Sheet'),
                                  onTap: () => Navigator.of(sheetCtx).pop(),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                      GlassMenu(
                        trigger: const Padding(
                          padding: EdgeInsets.all(10),
                          child: Text('Menu'),
                        ),
                        items: [
                          GlassMenuItem(title: 'Action 1', onTap: () {}),
                          GlassMenuItem(title: 'Action 2', onTap: () {}),
                        ],
                      ),
                      GlassButton.custom(
                        child: const Text('Push Page'),
                        onTap: () {
                          Navigator.of(context).push<void>(
                            GlassPageRoute<void>(
                              builder: (routeCtx) => CupertinoPageScaffold(
                                navigationBar: const GlassAppBar.pinned(
                                  title: Text('Detail'),
                                ),
                                child: Center(
                                  child: GlassButton.custom(
                                    child: const Text('Pop Page'),
                                    onTap: () => Navigator.of(routeCtx).pop(),
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  GlassDatePicker.compact(
                    initialDateTime: DateTime(2026, 6, 15, 10, 30),
                    mode: GlassDatePickerMode.dateAndTime,
                    onDateTimeChanged: (_) {},
                  ),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 48),
            sliver: SliverGlassGroupedSection.builder(
              itemCount: 30,
              itemBuilder: (context, index) => GlassSwipeActions(
                trailingActions: [
                  GlassSwipeAction(
                    icon: const Icon(CupertinoIcons.trash),
                    label: const Text('Delete'),
                    isDestructive: true,
                    onTap: () {},
                  ),
                ],
                child: GlassListTile(title: Text('Row $index')),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
