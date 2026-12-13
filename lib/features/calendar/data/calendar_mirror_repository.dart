import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/services/device_identity.dart';
import '../../../core/services/supabase_service.dart';
import '../domain/external_event.dart';
import 'external_calendar_repository.dart';

/// Mirrors the phone's calendar events to the user's account
/// (`shared_calendar_events`) so their other devices can show them.
class CalendarMirrorRepository {
  CalendarMirrorRepository(this._client, this.deviceId);

  final SupabaseClient _client;

  /// This install's id; rows it uploads carry it.
  final String deviceId;

  static const table = 'shared_calendar_events';

  /// Replaces this device's mirrored events with [events].
  ///
  /// Upserts the current set stamped with a new `synced_at`, then deletes this
  /// device's rows with an older stamp (events that were removed or fell out
  /// of the window). Other devices never see an empty gap in between.
  Future<void> upload(List<ExternalEvent> events, {String? deviceLabel}) async {
    final stamp = DateTime.now().toUtc();
    final rows = [
      for (final e in events)
        mirrorRow(
          e,
          deviceId: deviceId,
          deviceLabel: deviceLabel,
          stamp: stamp,
        ),
    ];
    if (rows.isNotEmpty) {
      await _client
          .from(table)
          .upsert(rows, onConflict: 'user_id,device_id,external_id');
    }
    await _client
        .from(table)
        .delete()
        .eq('device_id', deviceId)
        .lt('synced_at', stamp.toIso8601String());
  }

  /// Removes everything this device uploaded.
  Future<void> clear() =>
      _client.from(table).delete().eq('device_id', deviceId);

  /// Events uploaded by the user's other devices, kept live with Realtime.
  Stream<List<ExternalEvent>> watchOtherDevices() => _client
      .from(table)
      .stream(primaryKey: ['id'])
      .order('start_at', ascending: true)
      .map(
        (rows) => [
          for (final row in rows)
            if (row['device_id'] != deviceId) eventFromMirrorRow(row),
        ],
      );
}

/// Converts an event to a `shared_calendar_events` row.
///
/// All-day events keep their calendar date (stored as UTC midnight) so they
/// land on the same day on every device instead of shifting with time zones.
Map<String, dynamic> mirrorRow(
  ExternalEvent e, {
  required String deviceId,
  required DateTime stamp,
  String? deviceLabel,
}) {
  String instant(DateTime t) => e.allDay
      ? DateTime.utc(t.year, t.month, t.day).toIso8601String()
      : t.toUtc().toIso8601String();

  return {
    'device_id': deviceId,
    'device_label': ?deviceLabel,
    'external_id': e.id,
    'title': e.title,
    'start_at': instant(e.start),
    'end_at': instant(e.end),
    'all_day': e.allDay,
    'location': _nonEmpty(e.location),
    'calendar_name': _nonEmpty(e.calendarName),
    'color': e.color == null ? null : colorToHex(e.color!),
    'synced_at': stamp.toUtc().toIso8601String(),
  };
}

/// Reads a `shared_calendar_events` row back into an event.
ExternalEvent eventFromMirrorRow(Map<String, dynamic> row) {
  final allDay = row['all_day'] == true;
  DateTime time(Object? value) {
    final t = DateTime.parse(value as String);
    if (!allDay) return t.toLocal();
    final utc = t.toUtc();
    return DateTime(utc.year, utc.month, utc.day);
  }

  final label = row['device_label'] as String?;
  final calendar = row['calendar_name'] as String?;
  return ExternalEvent(
    id: 'mirror:${row['id']}',
    title: row['title'] as String? ?? '(Sin título)',
    start: time(row['start_at']),
    end: time(row['end_at']),
    allDay: allDay,
    location: row['location'] as String?,
    calendarName: [?calendar, ?label].join(' · ').ifEmpty,
    color: parseHexColor(row['color'] as String?),
    source: ExternalSource.mirror,
  );
}

/// `#AARRGGBB`.
String colorToHex(Color color) =>
    '#${color.toARGB32().toRadixString(16).padLeft(8, '0').toUpperCase()}';

String? _nonEmpty(String? s) => s == null || s.trim().isEmpty ? null : s;

extension on String {
  String? get ifEmpty => isEmpty ? null : this;
}

/// Null in local mode (no account to mirror to).
final calendarMirrorRepositoryProvider = Provider<CalendarMirrorRepository?>((
  ref,
) {
  final client = ref.watch(supabaseClientProvider);
  if (client == null) return null;
  return CalendarMirrorRepository(client, ref.watch(deviceIdProvider));
});
