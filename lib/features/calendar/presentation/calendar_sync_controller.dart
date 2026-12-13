import 'dart:async';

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

/// Outside events from today through the next [upcomingDays] days, sorted.
const upcomingDays = 30;

const _phoneLabel = 'Teléfono';

final upcomingExternalEventsProvider = FutureProvider<List<ExternalEvent>>((
  ref,
) async {
  final sync = ref.watch(calendarSyncProvider);
  final repo = ref.watch(externalCalendarRepositoryProvider);
  final now = DateTime.now();
  final from = DateTime(now.year, now.month, now.day);
  final to = from.add(const Duration(days: upcomingDays));

  // Watched before any await so Realtime updates rebuild this list.
  final mirroredFuture = sync.showsMirror
      ? ref.watch(mirroredEventsProvider.future)
      : null;
  final mirror = ref.read(calendarMirrorRepositoryProvider);

  final events = <ExternalEvent>[];

  if (sync.deviceEnabled) {
    // Re-read the phone (and refresh the mirror) when the app comes back.
    final lifecycle = AppLifecycleListener(onResume: ref.invalidateSelf);
    ref.onDispose(lifecycle.dispose);
    try {
      final device = await repo.deviceEvents(from, to);
      events.addAll(device);
      if (sync.mirrorAvailable && mirror != null) {
        unawaited(
          mirror
              .upload(device, deviceLabel: _phoneLabel)
              .catchError(
                (Object e) => debugPrint('Calendar mirror upload failed: $e'),
              ),
        );
      }
    } catch (e) {
      debugPrint('Phone calendar read failed: $e');
    }
  }

  if (sync.microsoftAccount != null) {
    try {
      events.addAll(await repo.microsoftEvents(from, to));
    } catch (e) {
      debugPrint('Outlook calendar read failed: $e');
    }
  }

  if (mirroredFuture != null) {
    try {
      final mirrored = await mirroredFuture;
      events.addAll(
        mirrored.where((e) => e.end.isAfter(from) && e.start.isBefore(to)),
      );
    } catch (e) {
      debugPrint('Mirrored calendar read failed: $e');
    }
  }

  events.sort((a, b) => a.start.compareTo(b.start));
  return events;
});
