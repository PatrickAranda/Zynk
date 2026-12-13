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
    required this.microsoftSupported,
    required this.microsoftConfigured,
    this.microsoftAccount,
    this.busy = false,
  });

  /// Android: the phone's calendars.
  final bool deviceSupported;
  final bool deviceEnabled;

  /// Windows: Outlook / Windows Calendar via Microsoft Graph.
  final bool microsoftSupported;

  /// `MS_CLIENT_ID` is present in config/dev.json.
  final bool microsoftConfigured;

  /// Connected Microsoft account (email), if any.
  final String? microsoftAccount;
  final bool busy;

  bool get anyConnected => deviceEnabled || microsoftAccount != null;

  CalendarSyncState copyWith({
    bool? deviceEnabled,
    String? microsoftAccount,
    bool clearMicrosoft = false,
    bool? busy,
  }) => CalendarSyncState(
    deviceSupported: deviceSupported,
    deviceEnabled: deviceEnabled ?? this.deviceEnabled,
    microsoftSupported: microsoftSupported,
    microsoftConfigured: microsoftConfigured,
    microsoftAccount: clearMicrosoft
        ? null
        : microsoftAccount ?? this.microsoftAccount,
    busy: busy ?? this.busy,
  );
}

class CalendarSyncController extends Notifier<CalendarSyncState> {
  ExternalCalendarRepository get _repo =>
      ref.read(externalCalendarRepositoryProvider);

  @override
  CalendarSyncState build() {
    final repo = ref.watch(externalCalendarRepositoryProvider);
    final device = ref.watch(supportsDeviceCalendarProvider);
    final microsoft = ref.watch(supportsMicrosoftCalendarProvider);
    if (microsoft && repo.microsoftConfigured) {
      Future.microtask(() async {
        final account = await repo.microsoftAccount();
        if (ref.mounted && account != null) {
          state = state.copyWith(microsoftAccount: account);
        }
      });
    }
    return CalendarSyncState(
      deviceSupported: device,
      deviceEnabled: device && repo.deviceEnabled,
      microsoftSupported: microsoft,
      microsoftConfigured: repo.microsoftConfigured,
    );
  }

  /// Returns false when the user denied calendar access.
  Future<bool> setDeviceEnabled(bool enabled) async {
    if (!state.deviceSupported) return false;
    state = state.copyWith(busy: true);
    try {
      if (!enabled) {
        await _repo.disableDeviceCalendar();
        state = state.copyWith(deviceEnabled: false, busy: false);
        return true;
      }
      final granted = await _repo.enableDeviceCalendar();
      state = state.copyWith(deviceEnabled: granted, busy: false);
      return granted;
    } catch (_) {
      state = state.copyWith(busy: false);
      rethrow;
    }
  }

  Future<void> openPermissionSettings() => _repo.openPermissionSettings();

  /// Opens the Microsoft sign-in in the browser. Returns the account email.
  Future<String> connectMicrosoft() async {
    state = state.copyWith(busy: true);
    try {
      final account = await _repo.connectMicrosoft();
      state = state.copyWith(microsoftAccount: account, busy: false);
      return account;
    } catch (_) {
      state = state.copyWith(busy: false);
      rethrow;
    }
  }

  Future<void> disconnectMicrosoft() async {
    await _repo.disconnectMicrosoft();
    state = state.copyWith(clearMicrosoft: true);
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

  final sources = <Future<List<ExternalEvent>>>[
    if (sync.deviceEnabled) repo.deviceEvents(from, to),
    if (sync.microsoftAccount != null) repo.microsoftEvents(from, to),
  ];
  final events = <ExternalEvent>[];
  for (final source in sources) {
    try {
      events.addAll(await source);
    } catch (e) {
      debugPrint('External calendar read failed: $e');
    }
  }
  events.sort((a, b) => a.start.compareTo(b.start));
  return events;
});
