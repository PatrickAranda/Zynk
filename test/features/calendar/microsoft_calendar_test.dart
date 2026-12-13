import 'package:flutter_test/flutter_test.dart';
import 'package:zynk/features/calendar/data/microsoft_calendar_client.dart';

void main() {
  test('PKCE S256 challenge matches RFC 7636 appendix B', () {
    expect(
      MicrosoftCalendarClient.pkceChallenge(
        'dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk',
      ),
      'E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM',
    );
    final verifier = MicrosoftCalendarClient.pkceVerifier();
    expect(verifier.length, greaterThanOrEqualTo(43));
    expect(verifier, matches(RegExp(r'^[A-Za-z0-9_-]+$')));
  });

  test('Graph calendarView: UTC times, all-day dates, cancelled skipped', () {
    final events = parseGraphEvents({
      'value': [
        {
          'id': '1',
          'subject': 'Dentista',
          'isAllDay': false,
          'start': {
            'dateTime': '2026-12-14T13:00:00.0000000',
            'timeZone': 'UTC',
          },
          'end': {'dateTime': '2026-12-14T14:00:00.0000000', 'timeZone': 'UTC'},
          'location': {'displayName': 'Clínica'},
        },
        {
          'id': '2',
          'subject': 'Navidad',
          'isAllDay': true,
          'start': {
            'dateTime': '2026-12-25T00:00:00.0000000',
            'timeZone': 'UTC',
          },
          'end': {'dateTime': '2026-12-26T00:00:00.0000000', 'timeZone': 'UTC'},
          'location': {'displayName': ''},
        },
        {
          'id': '3',
          'subject': 'Cancelada',
          'isCancelled': true,
          'start': {'dateTime': '2026-12-15T10:00:00.0000000'},
          'end': {'dateTime': '2026-12-15T11:00:00.0000000'},
        },
      ],
    });

    expect(events, hasLength(2));
    expect(events[0].title, 'Dentista');
    expect(events[0].start, DateTime.utc(2026, 12, 14, 13).toLocal());
    expect(events[0].location, 'Clínica');
    expect(events[1].allDay, isTrue);
    expect(events[1].start, DateTime(2026, 12, 25));
    expect(events[1].location, isNull);
    expect(parseGraphEvents({}), isEmpty);
  });
}
