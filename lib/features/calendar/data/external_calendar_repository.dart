import 'dart:convert';

import 'package:device_calendar_plus/device_calendar_plus.dart' as dc;
import 'package:file_selector/file_selector.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/services/local_store.dart';
import '../../../core/utils/ics_parser.dart';
import '../domain/external_event.dart';

/// Result of importing an `.ics` file.
class IcsImportResult {
  const IcsImportResult({required this.name, required this.count});

  final String name;
  final int count;
}

/// Reads events that live outside Zynk: the phone's calendars (Android) and
/// an imported `.ics` file (any platform, the way to bring Windows Calendar
/// or Outlook events in).
class ExternalCalendarRepository {
  ExternalCalendarRepository(this._prefs);

  final SharedPreferences _prefs;

  static const _deviceEnabledKey = 'calendar.device_enabled';
  static const _icsEventsKey = 'calendar.ics_events.v1';
  static const _icsNameKey = 'calendar.ics_name';

  dc.DeviceCalendar get _device => dc.DeviceCalendar.instance;

  // --- Phone calendars (Android) ---------------------------------------------

  bool get deviceEnabled => _prefs.getBool(_deviceEnabledKey) ?? false;

  /// Asks for calendar access and remembers the choice.
  Future<bool> enableDeviceCalendar() async {
    final status = await _device.requestPermissions();
    final granted = status == dc.CalendarPermissionStatus.granted;
    await _prefs.setBool(_deviceEnabledKey, granted);
    return granted;
  }

  Future<void> disableDeviceCalendar() =>
      _prefs.setBool(_deviceEnabledKey, false);

  Future<void> openPermissionSettings() => _device.openAppSettings();

  Future<List<ExternalEvent>> deviceEvents(DateTime from, DateTime to) async {
    final status = await _device.hasPermissions();
    if (status != dc.CalendarPermissionStatus.granted) return const [];
    final calendars = {
      for (final c in await _device.listCalendars())
        if (!c.hidden) c.id: c,
    };
    final events = await _device.listEvents(from, to);
    return [
      for (final e in events)
        if (calendars.containsKey(e.calendarId))
          ExternalEvent(
            id: 'device:${e.instanceId}',
            title: e.title.isEmpty ? '(Sin título)' : e.title,
            start: e.startDate,
            end: e.endDate,
            allDay: e.isAllDay,
            location: e.location,
            calendarName: calendars[e.calendarId]?.name,
            color: parseHexColor(
              e.colorHex ?? calendars[e.calendarId]?.colorHex,
            ),
            source: ExternalSource.device,
          ),
    ];
  }

  // --- Imported .ics ------------------------------------------------------------

  String? get icsName => _prefs.getString(_icsNameKey);

  List<ExternalEvent> icsEvents() {
    final raw = _prefs.getString(_icsEventsKey);
    if (raw == null) return const [];
    try {
      return [
        for (final e in jsonDecode(raw) as List)
          ExternalEvent.fromJson((e as Map).cast()),
      ];
    } on FormatException {
      return const [];
    }
  }

  /// Lets the user pick an `.ics` file and stores its events on the device.
  /// Returns null if the picker was cancelled.
  Future<IcsImportResult?> importIcsFile() async {
    const group = XTypeGroup(
      label: 'Calendario (.ics)',
      extensions: ['ics'],
      mimeTypes: ['text/calendar'],
      uniformTypeIdentifiers: ['com.apple.ical.ics'],
    );
    final file = await openFile(acceptedTypeGroups: const [group]);
    if (file == null) return null;
    final calendar = parseIcs(await file.readAsString());
    final name = calendar.name ?? file.name.replaceAll(RegExp(r'\.ics$'), '');
    final events = [
      for (final e in calendar.events)
        ExternalEvent(
          id: 'ics:${e.uid}:${e.start.millisecondsSinceEpoch}',
          title: e.summary,
          start: e.start,
          end: e.end,
          allDay: e.allDay,
          location: e.location,
          calendarName: name,
          source: ExternalSource.icsFile,
        ),
    ];
    await _prefs.setString(
      _icsEventsKey,
      jsonEncode([for (final e in events) e.toJson()]),
    );
    await _prefs.setString(_icsNameKey, name);
    return IcsImportResult(name: name, count: events.length);
  }

  Future<void> removeIcs() async {
    await _prefs.remove(_icsEventsKey);
    await _prefs.remove(_icsNameKey);
  }
}

/// Parses `#RRGGBB` / `#AARRGGBB`.
Color? parseHexColor(String? hex) {
  if (hex == null) return null;
  var h = hex.replaceFirst('#', '');
  if (h.length == 6) h = 'FF$h';
  final v = int.tryParse(h, radix: 16);
  return v == null || h.length != 8 ? null : Color(v);
}

final externalCalendarRepositoryProvider = Provider<ExternalCalendarRepository>(
  (ref) => ExternalCalendarRepository(ref.watch(sharedPreferencesProvider)),
);
