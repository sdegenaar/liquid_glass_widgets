// Parameterized accessibility and extreme-environment smoke matrix.
//
// Mounts the primary public widgets under:
//   - Large dynamic type (TextScaler.linear(2.0))
//   - Extreme accessibility type (TextScaler.linear(3.0) / AX5)
//   - Right-to-left layout (TextDirection.rtl)
//   - Reduce Motion + High Contrast + Bold Text
//
// Asserts zero layout/overflow exceptions, zero NaN sizes, zero lingering
// animations under Reduce Motion, and zero resource leaks (global LeakTesting).

import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

class _EnvCase {
  const _EnvCase({
    required this.name,
    this.textScaler = TextScaler.noScaling,
    this.textDirection = TextDirection.ltr,
    this.disableAnimations = false,
    this.highContrast = false,
    this.boldText = false,
  });

  final String name;
  final TextScaler textScaler;
  final TextDirection textDirection;
  final bool disableAnimations;
  final bool highContrast;
  final bool boldText;
}

const _envCases = <_EnvCase>[
  _EnvCase(
    name: '2.0x dynamic type',
    textScaler: TextScaler.linear(2.0),
  ),
  _EnvCase(
    name: '3.0x AX5 dynamic type',
    textScaler: TextScaler.linear(3.0),
  ),
  _EnvCase(
    name: 'RTL layout',
    textDirection: TextDirection.rtl,
  ),
  _EnvCase(
    name: 'Reduce Motion + High Contrast + Bold Text',
    disableAnimations: true,
    highContrast: true,
    boldText: true,
  ),
];

void main() {
  for (final env in _envCases) {
    testWidgets(
      'public widget matrix renders and disposes cleanly under ${env.name}',
      (tester) async {
        tester.view.physicalSize = const Size(430, 932);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final searchCtrl = TextEditingController();
        final fieldCtrl = TextEditingController(text: 'Sample');
        addTearDown(() {
          searchCtrl.dispose();
          fieldCtrl.dispose();
        });

        await tester.pumpWidget(
          GlassTheme(
            data: const GlassThemeData.ios27(),
            child: CupertinoApp(
              builder: (context, child) {
                final mq = MediaQuery.of(context);
                return Directionality(
                  textDirection: env.textDirection,
                  child: MediaQuery(
                    data: mq.copyWith(
                      textScaler: env.textScaler,
                      disableAnimations: env.disableAnimations,
                      highContrast: env.highContrast,
                      boldText: env.boldText,
                    ),
                    child: child!,
                  ),
                );
              },
              home: CupertinoPageScaffold(
                navigationBar: GlassAppBar(
                  title: const Text('Matrix'),
                ),
                child: SafeArea(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Interactive controls
                        Wrap(
                          spacing: 12,
                          runSpacing: 12,
                          children: [
                            GlassButton(
                              icon: const Icon(CupertinoIcons.heart),
                              onTap: () {},
                            ),
                            GlassButton.custom(
                              onTap: () {},
                              child: const Text('Action'),
                            ),
                            GlassIconButton(
                              icon: const Icon(CupertinoIcons.star),
                              onPressed: () {},
                            ),
                            GlassButtonGroup.icons(
                              items: [
                                GlassButtonGroupItem(
                                  icon: const Icon(CupertinoIcons.bold),
                                  onTap: () {},
                                ),
                                GlassButtonGroupItem(
                                  icon: const Icon(CupertinoIcons.italic),
                                  onTap: () {},
                                ),
                              ],
                            ),
                            GlassChip(label: 'Tag', onTap: () {}),
                            GlassSwitch(value: true, onChanged: (_) {}),
                            GlassToggle.button(
                              value: true,
                              label: 'Toggle',
                              onChanged: (_) {},
                            ),
                            GlassStepper(value: 3, onChanged: (_) {}),
                            GlassColorWell(
                              color: CupertinoColors.systemBlue,
                              onPressed: () {},
                            ),
                            const GlassBadge(
                              count: 12,
                              child: SizedBox(width: 32, height: 32),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        GlassSlider(value: 0.5, onChanged: (_) {}),
                        const SizedBox(height: 16),
                        GlassSegmentedControl(
                          segments: const [
                            GlassSegment(label: 'One'),
                            GlassSegment(label: 'Two'),
                          ],
                          selectedIndex: 0,
                          onSegmentSelected: (_) {},
                        ),
                        const SizedBox(height: 12),
                        GlassSegmentedControl.scrollable(
                          segments: const [
                            GlassSegment(label: 'Alpha'),
                            GlassSegment(label: 'Beta'),
                            GlassSegment(label: 'Gamma'),
                            GlassSegment(label: 'Delta'),
                          ],
                          selectedIndex: 1,
                          onSegmentSelected: (_) {},
                        ),
                        const SizedBox(height: 12),
                        const Center(
                          child: GlassPageControl(count: 4, currentPage: 1),
                        ),
                        const SizedBox(height: 12),
                        GlassPalettePicker<int>(
                          value: 0,
                          onChanged: (_) {},
                          options: const [
                            GlassPaletteOption<int>.color(
                              value: 0,
                              color: CupertinoColors.systemRed,
                              semanticLabel: 'Red',
                            ),
                            GlassPaletteOption<int>.color(
                              value: 1,
                              color: CupertinoColors.systemBlue,
                              semanticLabel: 'Blue',
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        // Feedback indicators (determinate so pumpAndSettle completes)
                        const GlassProgressIndicator.linear(value: 0.6),
                        const SizedBox(height: 12),
                        const Center(
                          child: GlassProgressIndicator.circular(value: 0.6),
                        ),
                        const SizedBox(height: 16),
                        // Input widgets
                        GlassSearchBar(
                          controller: searchCtrl,
                          showsCancelButton: true,
                        ),
                        const SizedBox(height: 12),
                        GlassFormField(
                          label: 'Email',
                          child: GlassTextField(
                            controller: fieldCtrl,
                            placeholder: 'you@example.com',
                          ),
                        ),
                        const SizedBox(height: 12),
                        const GlassPasswordField(placeholder: 'Password'),
                        const SizedBox(height: 12),
                        const GlassTextArea(placeholder: 'Notes'),
                        const SizedBox(height: 12),
                        GlassPicker(value: 'Option A', onTap: () {}),
                        const SizedBox(height: 12),
                        GlassDatePicker.compact(
                          initialDateTime: DateTime(2026, 6, 15, 9, 30),
                          mode: GlassDatePickerMode.dateAndTime,
                          onDateTimeChanged: (_) {},
                        ),
                        const SizedBox(height: 16),
                        // Containers & overlays
                        const GlassCard(child: Text('Card body')),
                        const SizedBox(height: 12),
                        const GlassContainer(
                          padding: EdgeInsets.all(12),
                          child: Text('Container body'),
                        ),
                        const SizedBox(height: 12),
                        const GlassDivider(),
                        const SizedBox(height: 12),
                        const GlassTip.inline(
                          title: 'Quick Tip',
                          message: 'Try long-pressing a glass item.',
                        ),
                        const SizedBox(height: 12),
                        GlassGroupedSection(
                          children: [
                            GlassSwipeActions(
                              trailingActions: [
                                GlassSwipeAction(
                                  icon: const Icon(CupertinoIcons.trash),
                                  label: const Text('Delete'),
                                  isDestructive: true,
                                  onTap: () {},
                                ),
                              ],
                              child: const GlassListTile(
                                title: Text('Settings Row'),
                                subtitle: Text('Subtitle text'),
                              ),
                            ),
                            const GlassDisclosureGroup(
                              title: Text('Advanced'),
                              initiallyExpanded: true,
                              children: [
                                GlassListTile(title: Text('Nested Row')),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        GlassToolbar(
                          children: [
                            GlassIconButton(
                              icon: const Icon(CupertinoIcons.share),
                              onPressed: () {},
                            ),
                            GlassIconButton(
                              icon: const Icon(CupertinoIcons.bookmark),
                              onPressed: () {},
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        GlassTabBar.bottom(
                          tabs: const [
                            GlassTab(
                              icon: Icon(CupertinoIcons.house),
                              label: 'Home',
                            ),
                            GlassTab(
                              icon: Icon(CupertinoIcons.search),
                              label: 'Search',
                            ),
                          ],
                          selectedIndex: 0,
                          onTabSelected: (_) {},
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: 'Zero layout/overflow exceptions allowed under ${env.name}',
        );

        // Verify all rendered RenderBoxes have finite non-NaN sizes.
        for (final element in tester.allElements) {
          final ro = element.renderObject;
          if (ro is RenderBox && ro.hasSize) {
            expect(ro.size.width.isFinite, isTrue);
            expect(ro.size.height.isFinite, isTrue);
          }
        }

        // Tear down cleanly so global LeakTesting verifies zero leaks.
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
      },
    );
  }

  testWidgets(
    'GlassDatePicker.compact preserves 36pt pill height inside bounded parents '
    'at 1.0x text scale',
    (tester) async {
      await tester.pumpWidget(
        CupertinoApp(
          home: Center(
            child: SizedBox(
              height: 80,
              child: Align(
                alignment: Alignment.centerLeft,
                child: GlassDatePicker.compact(
                  initialDateTime: DateTime(2026, 6, 15, 9, 30),
                  mode: GlassDatePickerMode.date,
                  onDateTimeChanged: (_) {},
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.getSize(find.byType(GlassDatePicker)).height, 36.0);
    },
  );
}
