import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/services/platform_info.dart';
import '../../auth/data/auth_snapshot.dart';
import '../../auth/domain/auth_gate.dart';
import '../data/calendar_mirror_repository.dart';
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
    required this.mirrorAvailable,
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

  /// Signed in, so the phone's events sync through the account: Android
  /// uploads them and the other devices (Windows) show them.
  final bool mirrorAvailable;
  final bool busy;

  /// This device shows the phone events another device uploaded.
  bool get showsMirror => mirrorAvailable && !deviceSupported;

  bool get anyConnected =>
      deviceEnabled || microsoftAccount != null || showsMirror;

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
    mirrorAvailable: mirrorAvailable,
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
    final mirror = ref.watch(calendarMirrorAvailableProvider);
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
      mirrorAvailable: mirror,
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
        await _clearMirror();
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

  /// Stops showing this phone's events on the other devices.
  Future<void> _clearMirror() async {
    final mirror = ref.read(calendarMirrorRepositoryProvider);
    if (mirror == null || !state.mirrorAvailable) return;
    try {
      await mirror.clear();
    } catch (e) {
      debugPrint('Calendar mirror clear failed: $e');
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

/// Whether the account can carry the phone's events between devices.
final calendarMirrorAvailableProvider = Provider<bool>((ref) {
  final gate = ref.watch(authSnapshotProvider.select((s) => s.gate));
  return gate == AuthGate.ready &&
      ref.watch(calendarMirrorRepositoryProvider) != null;
});

/// The phone events uploaded by the user's other devices, live.
final mirroredEventsProvider = StreamProvider<List<ExternalEvent>>((ref) {
  final mirror = ref.watch(calendarMirrorRepositoryProvider);
  if (mirror == null || !ref.watch(calendarMirrorAvailableProvider)) {
    return Stream.value(const []);
  }
  return mirror.watchOtherDevices();
});

/// Outside events in a date range, plus the sources that failed to load
/// (shown to the user instead of a silently empty calendar).
@immutable
class ExternalEventsResult {
  const ExternalEventsResult(this.events, [this.failures = const []]);

  final List<ExternalEvent> events;

  /// User-facing names of the calendars that could not be read.
  final List<String> failures;
}

/// Outside events overlapping [range] (end exclusive), sorted by start.
final externalEventsInRangeProvider = FutureProvider.autoDispose
    .family<ExternalEventsResult, DateTimeRange>((ref, range) async {
      final sync = ref.watch(calendarSyncProvider);
      final repo = ref.watch(externalCalendarRepositoryProvider);
      // Watched before any await so Realtime updates rebuild this range.
      final mirroredFuture = sync.showsMirror
          ? ref.watch(mirroredEventsProvider.future)
          : null;
      final from = range.start;
      final to = range.end;

      final events = <ExternalEvent>[];
      final failures = <String>[];

      Future<void> load(
        String name,
        Future<List<ExternalEvent>> Function() read,
      ) async {
        try {
          events.addAll(await read());
        } catch (e) {
          debugPrint('$name read failed: $e');
          failures.add(name);
        }
      }

      if (sync.deviceEnabled) {
        await load(
          'calendarios del teléfono',
          () => repo.deviceEvents(from, to),
        );
      }
      if (sync.microsoftAccount != null) {
        await load('Outlook', () => repo.microsoftEvents(from, to));
      }
      if (mirroredFuture != null) {
        await load('calendarios de tu teléfono', () async {
          final mirrored = await mirroredFuture;
          return [
            for (final e in mirrored)
              if (e.end.isAfter(from) && e.start.isBefore(to)) e,
          ];
        });
      }

      events.sort((a, b) => a.start.compareTo(b.start));
      return ExternalEventsResult(events, failures);
    });

/// Outside events from today through the next [upcomingDays] days, sorted.
const upcomingDays = 30;

DateTimeRange upcomingRange(DateTime now) {
  final from = DateTime(now.year, now.month, now.day);
  return DateTimeRange(
    start: from,
    end: DateTime(from.year, from.month, from.day + upcomingDays),
  );
}

final upcomingExternalEventsProvider = FutureProvider<List<ExternalEvent>>((
  ref,
) async {
  final result = await ref.watch(
    externalEventsInRangeProvider(upcomingRange(DateTime.now())).future,
  );
  return result.events;
});

/// How far around today the phone shares its events with other devices:
/// enough for the month view to browse a little back and ahead.
const mirrorDaysBack = 45;
const mirrorDaysAhead = 120;

const _phoneLabel = 'Teléfono';

/// Android: keeps the account's copy of the phone calendar up to date, on
/// start, whenever the app comes back to the foreground and on refresh.
/// Watched at the app root so it runs whatever screen is open.
final phoneMirrorSyncProvider = FutureProvider<void>((ref) async {
  final sync = ref.watch(calendarSyncProvider);
  final mirror = ref.watch(calendarMirrorRepositoryProvider);
  if (!sync.deviceEnabled || !sync.mirrorAvailable || mirror == null) return;

  final lifecycle = AppLifecycleListener(onResume: ref.invalidateSelf);
  ref.onDispose(lifecycle.dispose);

  final repo = ref.read(externalCalendarRepositoryProvider);
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  try {
    final events = await repo.deviceEvents(
      DateTime(today.year, today.month, today.day - mirrorDaysBack),
      DateTime(today.year, today.month, today.day + mirrorDaysAhead),
    );
    await mirror.upload(events, deviceLabel: _phoneLabel);
  } catch (e) {
    debugPrint('Calendar mirror upload failed: $e');
  }
});
