import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zynk/features/calendar/data/calendar_mirror_repository.dart';
import 'package:zynk/features/calendar/domain/external_event.dart';

void main() {
  final stamp = DateTime.utc(2026, 12, 13, 5);

  test('timed events round-trip as the same instant', () {
    final event = ExternalEvent(
      id: 'device:42',
      title: 'Dentista',
      start: DateTime(2026, 12, 15, 9, 30),
      end: DateTime(2026, 12, 15, 10, 15),
      location: 'Centro',
      calendarName: 'Google',
      color: const Color(0xFF3366CC),
      source: ExternalSource.device,
    );
    final row = mirrorRow(
      event,
      deviceId: 'abcdef0123456789',
      deviceLabel: 'Teléfono',
      stamp: stamp,
    );
    expect(row['external_id'], 'device:42');
    expect(row['color'], '#FF3366CC');
    expect(row['synced_at'], stamp.toIso8601String());

    final back = eventFromMirrorRow({...row, 'id': 'uuid-1'});
    expect(back.id, 'mirror:uuid-1');
    expect(back.source, ExternalSource.mirror);
    expect(back.start, event.start);
    expect(back.end, event.end);
    expect(back.color, event.color);
    expect(back.calendarName, 'Google · Teléfono');
    expect(back.location, 'Centro');
  });

  test('all-day events keep their calendar date', () {
    final event = ExternalEvent(
      id: 'device:7',
      title: 'Cumpleaños',
      start: DateTime(2026, 12, 20),
      end: DateTime(2026, 12, 21),
      allDay: true,
      source: ExternalSource.device,
    );
    final row = mirrorRow(event, deviceId: 'abcdef0123456789', stamp: stamp);
    expect(row['start_at'], '2026-12-20T00:00:00.000Z');
    expect(row.containsKey('device_label'), isFalse);

    final back = eventFromMirrorRow({...row, 'id': 'x'});
    expect(back.allDay, isTrue);
    expect(back.start, DateTime(2026, 12, 20));
    expect(back.end, DateTime(2026, 12, 21));
    expect(back.occursOn(DateTime(2026, 12, 20, 18)), isTrue);
    expect(back.calendarName, isNull);
  });
}
