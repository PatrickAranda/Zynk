import 'package:device_calendar_plus/device_calendar_plus.dart' as dc;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/config/env.dart';
import '../../../core/services/local_store.dart';
import '../../../core/services/secret_store.dart';
import '../domain/external_event.dart';
import 'microsoft_calendar_client.dart';

/// Reads events that live outside Zynk: the phone's calendars (Android) and
/// Outlook / Windows Calendar through Microsoft Graph (Windows).
class ExternalCalendarRepository {
  ExternalCalendarRepository(this._prefs, this._microsoft);

  final SharedPreferences _prefs;

  /// Null when `MS_CLIENT_ID` is missing from config/dev.json.
  final MicrosoftCalendarClient? _microsoft;

  static const _deviceEnabledKey = 'calendar.device_enabled';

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

  // --- Outlook / Windows Calendar ------------------------------------------------

  bool get microsoftConfigured => _microsoft != null;

  Future<String?> microsoftAccount() async => _microsoft?.account();

  Future<String> connectMicrosoft() => _microsoft!.connect();

  Future<void> disconnectMicrosoft() async => _microsoft?.disconnect();

  Future<List<ExternalEvent>> microsoftEvents(DateTime from, DateTime to) =>
      _microsoft!.events(from, to);
}

/// Parses `#RRGGBB` / `#AARRGGBB`.
Color? parseHexColor(String? hex) {
  if (hex == null) return null;
  var h = hex.replaceFirst('#', '');
  if (h.length == 6) h = 'FF$h';
  final v = int.tryParse(h, radix: 16);
  return v == null || h.length != 8 ? null : Color(v);
}

final microsoftCalendarClientProvider = Provider<MicrosoftCalendarClient?>((
  ref,
) {
  final secrets = ref.watch(secretStoreProvider);
  if (!Env.hasMicrosoftCalendar || secrets == null) return null;
  return MicrosoftCalendarClient(
    clientId: Env.microsoftClientId,
    storage: secrets,
  );
});

final externalCalendarRepositoryProvider = Provider<ExternalCalendarRepository>(
  (ref) => ExternalCalendarRepository(
    ref.watch(sharedPreferencesProvider),
    ref.watch(microsoftCalendarClientProvider),
  ),
);
