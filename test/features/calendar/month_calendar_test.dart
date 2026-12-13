import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zynk/core/services/platform_info.dart';
import 'package:zynk/features/calendar/data/external_calendar_repository.dart';
import 'package:zynk/features/calendar/domain/external_event.dart';
import 'package:zynk/features/calendar/domain/month_grid.dart';
import 'package:zynk/features/calendar/presentation/calendar_sync_controller.dart';
import 'package:zynk/features/calendar/presentation/calendar_view_controller.dart';

import '../../helpers/app_harness.dart';

/// Phone calendar stand-in: a fixed list, or an error.
class _FakePhoneCalendar extends ExternalCalendarRepository {
  _FakePhoneCalendar(SharedPreferences prefs, this.events, {this.fail = false})
    : super(prefs, null);

  final List<ExternalEvent> events;
  final bool fail;

  @override
  bool get deviceEnabled => true;

  @override
  Future<List<ExternalEvent>> deviceEvents(DateTime from, DateTime to) async {
    if (fail) throw StateError('no access');
    return [
      for (final e in events)
        if (e.end.isAfter(from) && e.start.isBefore(to)) e,
    ];
  }
}

ExternalEvent _event(String title, DateTime start, {bool allDay = false}) =>
    ExternalEvent(
      id: 'device:$title',
      title: title,
      start: start,
      end: allDay
          ? DateTime(start.year, start.month, start.day + 1)
          : start.add(const Duration(hours: 1)),
      allDay: allDay,
      source: ExternalSource.device,
    );

Future<ProviderContainer> _container(
  List<ExternalEvent> events, {
  bool fail = false,
}) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final container = ProviderContainer(
    overrides: [
      supportsDeviceCalendarProvider.overrideWithValue(true),
      supportsMicrosoftCalendarProvider.overrideWithValue(false),
      calendarMirrorAvailableProvider.overrideWithValue(false),
      externalCalendarRepositoryProvider.overrideWithValue(
        _FakePhoneCalendar(prefs, events, fail: fail),
      ),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

void main() {
  group('MonthGrid', () {
    test('starts on the Monday on or before the 1st and spans 6 weeks', () {
      final days = MonthGrid.gridDays(DateTime(2026, 12));
      expect(days.first, DateTime(2026, 11, 30)); // 1 Dec 2026 is a Tuesday
      expect(days.length, 42);
      expect(days.last, DateTime(2027, 1, 10));
      expect(
        MonthGrid.gridRange(DateTime(2026, 12)).end,
        DateTime(2027, 1, 11),
      );
    });

    test('month starting on Monday has no leading days', () {
      expect(MonthGrid.gridStart(DateTime(2027, 2)), DateTime(2027, 2, 1));
    });
  });

  group('CalendarViewController', () {
    test('keeps the day when moving months and clamps short months', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final c = container.read(calendarViewProvider.notifier);
      c.select(DateTime(2027, 1, 31));
      c.nextMonth();
      var s = container.read(calendarViewProvider);
      expect(s.month, DateTime(2027, 2));
      expect(s.selected, DateTime(2027, 2, 28));
      c.previousMonth();
      s = container.read(calendarViewProvider);
      expect(s.selected, DateTime(2027, 1, 28));
    });

    test('selecting a trailing day jumps to its month', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final c = container.read(calendarViewProvider.notifier);
      c.select(DateTime(2026, 12, 15));
      c.moveSelection(20);
      final s = container.read(calendarViewProvider);
      expect(s.month, DateTime(2027, 1));
      expect(s.selected, DateTime(2027, 1, 4));
    });
  });

  group('externalEventsInRangeProvider', () {
    test('returns phone events in the range, sorted', () async {
      final container = await _container([
        _event('B', DateTime(2026, 12, 25, 8)),
        _event('A', DateTime(2026, 12, 25), allDay: true),
        _event('Fuera', DateTime(2027, 3, 1, 8)),
      ]);
      final range = MonthGrid.gridRange(DateTime(2026, 12));
      final result = await container.read(
        externalEventsInRangeProvider(range).future,
      );
      expect(result.events.map((e) => e.title), ['A', 'B']);
      expect(result.failures, isEmpty);
    });

    test('reports a failing source instead of an empty calendar', () async {
      final container = await _container(const [], fail: true);
      final range = MonthGrid.gridRange(DateTime(2026, 12));
      final result = await container.read(
        externalEventsInRangeProvider(range).future,
      );
      expect(result.events, isEmpty);
      expect(result.failures, ['calendarios del teléfono']);
    });
  });

  testWidgets('calendar tab shows the month and the selected day events', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      await appWith(
        profile: onboardedProfile,
        overrides: [
          supportsDeviceCalendarProvider.overrideWithValue(true),
          supportsMicrosoftCalendarProvider.overrideWithValue(false),
          externalCalendarRepositoryProvider.overrideWithValue(
            _FakePhoneCalendar(prefs, [
              _event('Mensualidad GYM', today.add(const Duration(hours: 8))),
            ]),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Calendario').first);
    await tester.pumpAndSettle();

    expect(find.textContaining('${now.year}'), findsWidgets);
    expect(find.text('Mes siguiente'), findsNothing); // tooltip only
    expect(find.byTooltip('Mes siguiente'), findsOneWidget);
    // Title in the grid cell and the row in the day panel.
    expect(find.text('Mensualidad GYM'), findsNWidgets(2));

    await tester.tap(find.byTooltip('Mes siguiente'));
    await tester.pumpAndSettle();
    expect(find.text('Sin eventos este día.'), findsOneWidget);

    await tester.tap(find.text('Hoy').last);
    await tester.pumpAndSettle();
    expect(find.text('Mensualidad GYM'), findsNWidgets(2));
  });
}
