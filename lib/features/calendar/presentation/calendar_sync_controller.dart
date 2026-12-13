import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/services/platform_info.dart';
import '../data/external_calendar_repository.dart';
import '../domain/external_event.dart';

/// Which outside calendars are connected on this device.
@immutable
class CalendarSyncState {
  const CalendarSyncState({
    required this.deviceSupported,
    required this.deviceEnabled,
    this.icsName,
    this.busy = false,
  });

  final bool deviceSupported;
  final bool deviceEnabled;
  final String? icsName;
  final bool busy;

  bool get anyConnected => deviceEnabled || icsName != null;

  CalendarSyncState copyWith({
    bool? deviceEnabled,
    String? icsName,
    bool clearIcs = false,
    bool? busy,
  }) => CalendarSyncState(
    deviceSupported: deviceSupported,
    deviceEnabled: deviceEnabled ?? this.deviceEnabled,
    icsName: clearIcs ? null : icsName ?? this.icsName,
    busy: busy ?? this.busy,
  );
}

class CalendarSyncController extends Notifier<CalendarSyncState> {
  ExternalCalendarRepository get _repo =>
      ref.read(externalCalendarRepositoryProvider);

  @override
  CalendarSyncState build() {
    final repo = ref.watch(externalCalendarRepositoryProvider);
    final supported = ref.watch(supportsDeviceCalendarProvider);
    return CalendarSyncState(
      deviceSupported: supported,
      deviceEnabled: supported && repo.deviceEnabled,
      icsName: repo.icsName,
    );
  }

  /// Returns false when the user denied calendar access.
  Future<bool> setDeviceEnabled(bool enabled) async {
    if (!state.deviceSupported) return false;
    state = state.copyWith(busy: true);
    try {
      if (enabled) {
        final granted = await _repo.enableDeviceCalendar();
        state = state.copyWith(deviceEnabled: granted, busy: false);
        return granted;
      }
      await _repo.disableDeviceCalendar();
      state = state.copyWith(deviceEnabled: false, busy: false);
      return true;
    } catch (_) {
      state = state.copyWith(busy: false);
      rethrow;
    }
  }

  Future<void> openPermissionSettings() => _repo.openPermissionSettings();

  Future<IcsImportResult?> importIcs() async {
    state = state.copyWith(busy: true);
    try {
      final result = await _repo.importIcsFile();
      state = state.copyWith(
        icsName: result?.name ?? state.icsName,
        busy: false,
      );
      return result;
    } catch (_) {
      state = state.copyWith(busy: false);
      rethrow;
    }
  }

  Future<void> removeIcs() async {
    await _repo.removeIcs();
    state = state.copyWith(clearIcs: true);
  }
}

final calendarSyncProvider =
    NotifierProvider<CalendarSyncController, CalendarSyncState>(
      CalendarSyncController.new,
    );

/// Outside events from today through the next [upcomingDays] days, sorted.
const upcomingDays = 30;

final upcomingExternalEventsProvider = FutureProvider<List<ExternalEvent>>((
  ref,
) async {
  final sync = ref.watch(calendarSyncProvider);
  final repo = ref.watch(externalCalendarRepositoryProvider);
  final now = DateTime.now();
  final from = DateTime(now.year, now.month, now.day);
  final to = from.add(const Duration(days: upcomingDays));

  final events = <ExternalEvent>[
    if (sync.icsName != null)
      ...repo.icsEvents().where(
        (e) => e.end.isAfter(from) && e.start.isBefore(to),
      ),
  ];
  if (sync.deviceEnabled) {
    try {
      events.addAll(await repo.deviceEvents(from, to));
    } catch (e) {
      debugPrint('Device calendar read failed: $e');
    }
  }
  events.sort((a, b) => a.start.compareTo(b.start));
  return events;
});
