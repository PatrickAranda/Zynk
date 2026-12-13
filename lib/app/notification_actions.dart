import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/reminders/notification_service.dart';
import '../core/reminders/reminder_scheduler.dart';
import '../core/services/local_store.dart';
import '../core/widgets/toast.dart';
import '../features/profile/presentation/profile_controller.dart';
import '../features/supplements/data/supplements_controller.dart';
import '../features/supplements/domain/supplement.dart';
import '../features/tasks/data/tasks_controller.dart';
import 'router/app_router.dart';
import 'router/routes.dart';

const _askedKey = 'notifications.permission_asked.v1';

/// Starts notifications, applies buttons pressed on them (also while the
/// app was closed) and asks for permission once reminders are on.
final notificationsBootstrapProvider = Provider<void>((ref) {
  if (!NotificationService.supported) return;
  final service = ref.watch(notificationServiceProvider);
  final prefs = ref.watch(sharedPreferencesProvider);

  Future<void> drain() async {
    for (final a in await takeQueuedActions(prefs)) {
      await _apply(ref, a, fromBackground: true);
    }
  }

  final lifecycle = AppLifecycleListener(
    onResume: () {
      ref.read(reminderClockProvider.notifier).tick();
      unawaited(drain());
    },
  );
  ref.onDispose(lifecycle.dispose);
  // Buttons pressed while the app stays open (e.g. from the notification
  // shade) are handled by a background isolate; pick them up quickly.
  final poll = Timer.periodic(const Duration(seconds: 15), (_) => drain());
  ref.onDispose(poll.cancel);

  Future.microtask(() async {
    try {
      await service.init(
        onResponse: (response) {
          final action = PendingNotificationAction.fromResponse(response);
          if (action != null) unawaited(_apply(ref, action));
        },
      );
      final launch = await service.launchResponse();
      if (launch != null) {
        final action = PendingNotificationAction.fromResponse(launch);
        if (action != null) await _apply(ref, action);
      }
      await drain();
      if (!ref.mounted) return;
      final profile = ref.read(profileControllerProvider).profile;
      if (profile.remindersEnabled &&
          profile.onboarded &&
          prefs.getBool(_askedKey) != true) {
        await prefs.setBool(_askedKey, true);
        final allowed = await service.requestPermissions();
        if (!allowed && ref.mounted) {
          ref.toast.warning(
            'Sin permiso de notificaciones no podremos recordarte nada. '
            'Actívalo en Ajustes.',
          );
        }
      }
      if (ref.mounted) ref.read(reminderClockProvider.notifier).tick();
    } catch (e) {
      debugPrint('Notifications init failed: $e');
    }
  });
});

Future<void> _apply(
  Ref ref,
  PendingNotificationAction action, {
  bool fromBackground = false,
}) async {
  if (!ref.mounted) return;
  final data = action.data;
  final at = DateTime.tryParse(data['at'] ?? '')?.toLocal();
  switch ((action.action, data['t'])) {
    case (ReminderAction.done, 'task'):
      final notifier = ref.read(tasksProvider.notifier);
      final task = notifier.byId(data['id'] ?? '');
      if (task == null || task.isDoneOn(at ?? DateTime.now())) return;
      await notifier.setDone(task, true, day: at);
      ref.toast.success('“${task.title}” completada desde la notificación');
    case (ReminderAction.done, 'dose'):
      final supplement = ref
          .read(supplementsProvider.notifier)
          .byId(data['id'] ?? '');
      if (supplement == null || at == null) return;
      await ref
          .read(supplementLogsProvider.notifier)
          .mark(supplement, at, DoseStatus.taken);
      ref.toast.success('${supplement.name}: dosis registrada');
    case (ReminderAction.snooze, _):
      await ref.read(notificationServiceProvider).snooze(data);
      ref.toast.info('Te lo recordaremos en 10 minutos');
    case (ReminderAction.open, final String? type) when !fromBackground:
      final route = switch (type) {
        'task' => Routes.tasks,
        'event' || 'evaluation' => Routes.events,
        'dose' => Routes.supplements,
        _ => Routes.today,
      };
      ref.read(appRouterProvider).go(route);
    default:
      break;
  }
}
