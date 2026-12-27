import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../../shared/test_helpers.dart';

void main() {
  group('GlassDatePicker & GlassMultiDatePicker passthrough parameters', () {
    testWidgets(
      'GlassDatePicker.wheel forwards date-mode CupertinoDatePicker parameters',
      (tester) async {
        bool predicate(DateTime day) => day.weekday != DateTime.sunday;
        // 2026-10-12 is a Monday.
        final initial = DateTime(2026, 10, 12);

        await tester.pumpWidget(
          createTestApp(
            child: GlassDatePicker.wheel(
              initialDateTime: initial,
              mode: GlassDatePickerMode.date,
              minimumYear: 2020,
              maximumYear: 2030,
              dateOrder: DatePickerDateOrder.dmy,
              showDayOfWeek: true,
              selectableDayPredicate: predicate,
              changeReportingBehavior: ChangeReportingBehavior.onScrollEnd,
            ),
          ),
        );

        final cupertino = tester.widget<CupertinoDatePicker>(
          find.byType(CupertinoDatePicker),
        );
        expect(cupertino.minimumYear, 2020);
        expect(cupertino.maximumYear, 2030);
        expect(cupertino.dateOrder, DatePickerDateOrder.dmy);
        expect(cupertino.showDayOfWeek, isTrue);
        expect(cupertino.selectableDayPredicate, same(predicate));
        expect(
          cupertino.changeReportingBehavior,
          ChangeReportingBehavior.onScrollEnd,
        );
      },
    );

    testWidgets(
      'GlassDatePicker.wheel forwards showTimeSeparator in time mode',
      (tester) async {
        await tester.pumpWidget(
          createTestApp(
            child: GlassDatePicker.wheel(
              initialDateTime: DateTime(2026, 10, 12, 9, 30),
              mode: GlassDatePickerMode.time,
              showTimeSeparator: true,
              changeReportingBehavior: ChangeReportingBehavior.onScrollEnd,
            ),
          ),
        );

        final cupertino = tester.widget<CupertinoDatePicker>(
          find.byType(CupertinoDatePicker),
        );
        expect(cupertino.showTimeSeparator, isTrue);
        expect(
          cupertino.changeReportingBehavior,
          ChangeReportingBehavior.onScrollEnd,
        );
      },
    );

    testWidgets(
      'GlassDatePicker.compact time popover forwards showTimeSeparator and changeReportingBehavior',
      (tester) async {
        await tester.pumpWidget(
          createTestApp(
            child: GlassDatePicker.compact(
              initialDateTime: DateTime(2026, 10, 12, 9, 30),
              mode: GlassDatePickerMode.time,
              showTimeSeparator: true,
              changeReportingBehavior: ChangeReportingBehavior.onScrollEnd,
            ),
          ),
        );

        await tester.tap(find.text('9:30 AM'));
        await tester.pumpAndSettle();

        final cupertino = tester.widget<CupertinoDatePicker>(
          find.byType(CupertinoDatePicker),
        );
        expect(cupertino.showTimeSeparator, isTrue);
        expect(
          cupertino.changeReportingBehavior,
          ChangeReportingBehavior.onScrollEnd,
        );
      },
    );

    testWidgets(
      'GlassDatePicker.graphical enforces selectableDayPredicate and year bounds',
      (tester) async {
        DateTime? picked;
        // Disable day 15 of October 2026.
        await tester.pumpWidget(
          createTestApp(
            child: GlassDatePicker.graphical(
              initialDateTime: DateTime(2026, 10, 12),
              minimumYear: 2026,
              maximumYear: 2026,
              selectableDayPredicate: (d) => d.day != 15,
              onDateTimeChanged: (d) => picked = d,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Tapping disabled day 15 does not update selection.
        await tester.tap(find.text('15'));
        await tester.pump();
        expect(picked, isNull);

        // Tapping enabled day 16 updates selection.
        await tester.tap(find.text('16'));
        await tester.pump();
        expect(picked?.day, 16);
      },
    );

    testWidgets(
      'GlassMultiDatePicker enforces selectableDayPredicate and year bounds',
      (tester) async {
        Set<DateTime>? selected;
        await tester.pumpWidget(
          createTestApp(
            child: GlassMultiDatePicker(
              selectedDates: const {},
              displayedMonth: DateTime(2026, 10, 1),
              minimumYear: 2026,
              maximumYear: 2026,
              selectableDayPredicate: (d) => d.day != 14,
              onDatesChanged: (dates) => selected = dates,
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('14'));
        await tester.pump();
        expect(selected, isNull);

        await tester.tap(find.text('18'));
        await tester.pump();
        expect(selected, {DateTime(2026, 10, 18)});
      },
    );

    testWidgets(
      'showGlassDatePicker forwards wheel passthrough parameters',
      (tester) async {
        bool predicate(DateTime day) => day.weekday != DateTime.sunday;

        await tester.pumpWidget(
          CupertinoApp(
            home: Builder(
              builder: (context) => CupertinoButton(
                onPressed: () {
                  showGlassDatePicker(
                    context: context,
                    initialDateTime: DateTime(2026, 10, 12),
                    style: GlassDatePickerStyle.wheel,
                    mode: GlassDatePickerMode.date,
                    minimumYear: 2022,
                    maximumYear: 2028,
                    dateOrder: DatePickerDateOrder.ymd,
                    showDayOfWeek: true,
                    selectableDayPredicate: predicate,
                    changeReportingBehavior:
                        ChangeReportingBehavior.onScrollEnd,
                    maxWidth: 640,
                  );
                },
                child: const Text('Open Picker'),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open Picker'));
        await tester.pumpAndSettle();

        final cupertino = tester.widget<CupertinoDatePicker>(
          find.byType(CupertinoDatePicker),
        );
        expect(cupertino.minimumYear, 2022);
        expect(cupertino.maximumYear, 2028);
        expect(cupertino.dateOrder, DatePickerDateOrder.ymd);
        expect(cupertino.showDayOfWeek, isTrue);
        expect(cupertino.selectableDayPredicate, same(predicate));
        expect(
          cupertino.changeReportingBehavior,
          ChangeReportingBehavior.onScrollEnd,
        );

        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'month/year header wheel clamps to minimumYear and maximumYear across graphical, compact, and multi-date pickers',
      (tester) async {
        // Graphical calendar header wheel.
        await tester.pumpWidget(
          createTestApp(
            child: GlassDatePicker.graphical(
              initialDateTime: DateTime(2026, 10, 12),
              minimumYear: 2024,
              maximumYear: 2027,
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('October 2026'));
        await tester.pumpAndSettle();
        expect(find.text('2024'), findsOneWidget);
        expect(find.text('2027'), findsOneWidget);
        expect(find.text('2023'), findsNothing);
        expect(find.text('2028'), findsNothing);

        // Multi-date calendar header wheel with pre-1900 date doesn't throw.
        await tester.pumpWidget(
          createTestApp(
            child: GlassMultiDatePicker(
              selectedDates: const {},
              displayedMonth: DateTime(1885, 5, 1),
              minimumYear: 1880,
              maximumYear: 1890,
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('May 1885'));
        await tester.pumpAndSettle();
        expect(find.text('1885'), findsOneWidget);
        expect(find.text('1879'), findsNothing);
        expect(find.text('1891'), findsNothing);
      },
    );

    test('GlassDatePicker and GlassMultiDatePicker validate year bounds', () {
      expect(
        () => GlassDatePicker(
          initialDateTime: DateTime(2026, 10, 12),
          minimumYear: 0,
        ),
        throwsAssertionError,
      );
      expect(
        () => GlassDatePicker.wheel(
          initialDateTime: DateTime(2026, 10, 12),
          minimumYear: 2028,
          maximumYear: 2026,
        ),
        throwsAssertionError,
      );
      expect(
        () => GlassMultiDatePicker(
          selectedDates: const {},
          minimumYear: 2030,
          maximumYear: 2025,
        ),
        throwsAssertionError,
      );
    });
  });
}
