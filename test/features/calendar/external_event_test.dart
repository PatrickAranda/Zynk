import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zynk/features/calendar/data/external_calendar_repository.dart';
import 'package:zynk/features/calendar/domain/external_event.dart';

void main() {
  ExternalEvent event(DateTime start, DateTime end) => ExternalEvent(
    id: 'x',
    title: 't',
    start: start,
    end: end,
    source: ExternalSource.microsoft,
  );

  test('occursOn covers multi-day and zero-length events', () {
    final trip = event(DateTime(2026, 12, 14, 18), DateTime(2026, 12, 16, 10));
    expect(trip.occursOn(DateTime(2026, 12, 13)), isFalse);
    expect(trip.occursOn(DateTime(2026, 12, 15)), isTrue);
    expect(trip.occursOn(DateTime(2026, 12, 16)), isTrue);

    final reminder = event(
      DateTime(2026, 12, 14, 9),
      DateTime(2026, 12, 14, 9),
    );
    expect(reminder.occursOn(DateTime(2026, 12, 14)), isTrue);

    final allDay = event(DateTime(2026, 12, 25), DateTime(2026, 12, 26));
    expect(allDay.occursOn(DateTime(2026, 12, 26)), isFalse);
  });

  test('hex colors from the device calendar', () {
    expect(parseHexColor('#FF0000'), const Color(0xFFFF0000));
    expect(parseHexColor('#80FF0000'), const Color(0x80FF0000));
    expect(parseHexColor('nope'), isNull);
    expect(parseHexColor(null), isNull);
  });
}
