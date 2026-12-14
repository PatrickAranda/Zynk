import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../features/attendance/data/attendance_controller.dart';
import '../features/events/data/events_controller.dart';
import '../features/supplements/data/supplements_controller.dart';
import '../features/tasks/data/tasks_controller.dart';

/// Reloads every synced module from Supabase and pushes pending changes.
final syncNowProvider = Provider<Future<void> Function()>(
  (ref) =>
      () => Future.wait([
        ref.read(tasksProvider.notifier).refresh(),
        ref.read(eventsProvider.notifier).refresh(),
        ref.read(supplementsProvider.notifier).refresh(),
        ref.read(supplementLogsProvider.notifier).refresh(),
        ref.read(attendanceProvider.notifier).refresh(),
      ]),
);

/// Keeps the synced modules alive for the whole session (so Realtime keeps
/// listening even on screens that don't show them) and reconnects them when
/// the app returns to the foreground: phones drop the live connection while
/// an app is in the background.
final syncBootstrapProvider = Provider<void>((ref) {
  ref.watch(tasksProvider.select((_) => null));
  ref.watch(eventsProvider.select((_) => null));
  ref.watch(supplementsProvider.select((_) => null));
  ref.watch(supplementLogsProvider.select((_) => null));
  ref.watch(attendanceProvider.select((_) => null));

  DateTime? pausedAt;
  final lifecycle = AppLifecycleListener(
    onHide: () => pausedAt = DateTime.now(),
    onResume: () {
      final away = pausedAt == null
          ? Duration.zero
          : DateTime.now().difference(pausedAt!);
      pausedAt = null;
      // A quick glance away keeps the socket; longer breaks reconnect.
      if (away > const Duration(seconds: 20)) {
        unawaited(ref.read(syncNowProvider)());
      }
    },
  );
  ref.onDispose(lifecycle.dispose);
});
