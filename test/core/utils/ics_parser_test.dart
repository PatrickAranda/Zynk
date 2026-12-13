import 'package:flutter_test/flutter_test.dart';
import 'package:zynk/core/utils/ics_parser.dart';

void main() {
  const ics =
      'BEGIN:VCALENDAR\r\n'
      'VERSION:2.0\r\n'
      'X-WR-CALNAME:Trabajo\r\n'
      'BEGIN:VEVENT\r\n'
      'UID:abc-1\r\n'
      'DTSTART:20261214T130000Z\r\n'
      'DTEND:20261214T140000Z\r\n'
      'SUMMARY:Reunión de equipo\\, sala 2\r\n'
      'LOCATION:Oficina\r\n'
      'END:VEVENT\r\n'
      'BEGIN:VEVENT\r\n'
      'UID:abc-2\r\n'
      'DTSTART;VALUE=DATE:20261225\r\n'
      'SUMMARY:Navidad con una línea muy larga que se\r\n'
      '  dobla\r\n'
      'END:VEVENT\r\n'
      'BEGIN:VEVENT\r\n'
      'DTSTART;TZID="America/Santiago":20261215T090000\r\n'
      'DURATION:PT1H30M\r\n'
      'END:VEVENT\r\n'
      'END:VCALENDAR\r\n';

  test('reads name, timed, all-day, folded and duration events', () {
    final cal = parseIcs(ics);
    expect(cal.name, 'Trabajo');
    expect(cal.events, hasLength(3));

    final meeting = cal.events[0];
    expect(meeting.summary, 'Reunión de equipo, sala 2');
    expect(meeting.location, 'Oficina');
    expect(meeting.allDay, isFalse);
    expect(meeting.start, DateTime.utc(2026, 12, 14, 13).toLocal());
    expect(meeting.end.difference(meeting.start), const Duration(hours: 1));

    final xmas = cal.events[1];
    expect(xmas.allDay, isTrue);
    expect(xmas.start, DateTime(2026, 12, 25));
    expect(xmas.end, DateTime(2026, 12, 26));
    expect(xmas.summary, 'Navidad con una línea muy larga que se dobla');

    final local = cal.events[2];
    expect(local.summary, '(Sin título)');
    expect(local.start, DateTime(2026, 12, 15, 9));
    expect(local.end, DateTime(2026, 12, 15, 10, 30));
  });

  test('ignores garbage', () {
    expect(parseIcs('hello').events, isEmpty);
  });
}
