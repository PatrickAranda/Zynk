import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;
import 'dart:ui' show DartPluginRegistrant;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'reminder_planner.dart';

/// Button ids on reminder notifications.
abstract final class ReminderAction {
  static const done = 'done';
  static const snooze = 'snooze';
  static const open = 'open';
}

/// A button press or tap on a notification, waiting to be applied by the
/// app (it may come from a background isolate while the app is closed).
@immutable
class PendingNotificationAction {
  const PendingNotificationAction({required this.action, required this.data});

  final String action;
  final Map<String, String> data;

  Map<String, Object?> toJson() => {'action': action, 'data': data};

  static PendingNotificationAction? fromJson(Object? v) {
    if (v is! Map || v['action'] is! String) return null;
    return PendingNotificationAction(
      action: v['action'] as String,
      data: {
        for (final e in ((v['data'] as Map?) ?? const {}).entries)
          '${e.key}': '${e.value}',
      },
    );
  }

  /// Reads a notification response from any platform. Windows hands back
  /// the button's arguments as the payload (`action|{json}`).
  static PendingNotificationAction? fromResponse(NotificationResponse r) {
    var action = r.actionId;
    var payload = r.payload ?? '';
    final bar = payload.indexOf('|');
    if (bar > 0 && !payload.startsWith('{')) {
      action = payload.substring(0, bar);
      payload = payload.substring(bar + 1);
    }
    Map<String, String> data = const {};
    try {
      final decoded = jsonDecode(payload);
      if (decoded is Map) {
        data = {for (final e in decoded.entries) '${e.key}': '${e.value}'};
      }
    } on FormatException {
      // Not one of ours.
    }
    if (data.isEmpty) return null;
    if (action == null || action.isEmpty || action == payload) {
      action = ReminderAction.open;
    }
    return PendingNotificationAction(action: action, data: data);
  }
}

const _queueKey = 'notifications.actions.v1';
const _tzKey = 'notifications.timezone';
const _scheduledKey = 'notifications.scheduled.v1';
const _snoozeMinutes = 10;

/// Fixed id of the persistent "today" checklist (Android).
const checklistNotificationId = 1;

/// Runs in a background isolate when a notification button is pressed
/// while the app is not running (Android). Queues the action for the app and
/// re-schedules snoozed reminders right away.
@pragma('vm:entry-point')
Future<void> onNotificationBackground(NotificationResponse response) async {
  DartPluginRegistrant.ensureInitialized();
  final action = PendingNotificationAction.fromResponse(response);
  if (action == null) return;
  final prefs = await SharedPreferences.getInstance();
  if (action.action == ReminderAction.snooze) {
    final service = NotificationService(prefs);
    await service.init();
    await service.snooze(action.data);
    return;
  }
  await enqueueNotificationAction(prefs, action);
}

Future<void> enqueueNotificationAction(
  SharedPreferences prefs,
  PendingNotificationAction action,
) async {
  await prefs.reload();
  final list = prefs.getStringList(_queueKey) ?? const <String>[];
  await prefs.setStringList(_queueKey, [...list, jsonEncode(action.toJson())]);
}

/// Takes every queued action (oldest first) and clears the queue.
Future<List<PendingNotificationAction>> takeQueuedActions(
  SharedPreferences prefs,
) async {
  await prefs.reload();
  final list = prefs.getStringList(_queueKey) ?? const <String>[];
  if (list.isEmpty) return const [];
  await prefs.remove(_queueKey);
  return [
    for (final raw in list)
      ?PendingNotificationAction.fromJson(jsonDecode(raw)),
  ];
}

/// Local notifications on Android and Windows: reminders scheduled with
/// the OS (they fire even when Zynk is closed), the morning checklist and,
/// on Android, an ongoing notification with today's checklist.
class NotificationService {
  NotificationService(this._prefs, {FlutterLocalNotificationsPlugin? plugin})
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final SharedPreferences _prefs;
  final FlutterLocalNotificationsPlugin _plugin;
  bool _ready = false;

  static bool get supported =>
      !kIsWeb && (Platform.isAndroid || Platform.isWindows);

  bool get isReady => _ready;

  /// Initializes time zones and the plugin. Safe to call more than once.
  Future<void> init({
    void Function(NotificationResponse response)? onResponse,
  }) async {
    if (_ready || !supported) return;
    tzdata.initializeTimeZones();
    var zone = _prefs.getString(_tzKey);
    try {
      zone = (await FlutterTimezone.getLocalTimezone()).identifier;
      await _prefs.setString(_tzKey, zone);
    } catch (e) {
      debugPrint('Time zone lookup failed: $e');
    }
    try {
      tz.setLocalLocation(tz.getLocation(zone ?? 'UTC'));
    } catch (_) {
      tz.setLocalLocation(tz.UTC);
    }

    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        windows: WindowsInitializationSettings(
          appName: 'Zynk',
          appUserModelId: 'Zynk.Zynk.Desktop',
          guid: '6f1d3c55-7a0e-4f6b-9c3e-2b8f4a1d9e72',
        ),
      ),
      onDidReceiveNotificationResponse: onResponse,
      onDidReceiveBackgroundNotificationResponse: onNotificationBackground,
    );
    _ready = true;
  }

  /// The response that launched the app, if any.
  Future<NotificationResponse?> launchResponse() async {
    if (!_ready) return null;
    final details = await _plugin.getNotificationAppLaunchDetails();
    return details?.didNotificationLaunchApp == true
        ? details!.notificationResponse
        : null;
  }

  /// Asks for permission to notify (Android 13+) and to use exact alarms.
  /// Returns whether notifications are allowed.
  Future<bool> requestPermissions() async {
    if (!_ready) return false;
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android == null) return true;
    final allowed = await android.requestNotificationsPermission() ?? false;
    if (allowed && await android.canScheduleExactNotifications() != true) {
      await android.requestExactAlarmsPermission();
    }
    return allowed;
  }

  Future<AndroidScheduleMode> _scheduleMode() async {
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android == null) return AndroidScheduleMode.exactAllowWhileIdle;
    return await android.canScheduleExactNotifications() == true
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle;
  }

  /// Replaces every scheduled reminder with [reminders].
  Future<void> replaceSchedule(List<PlannedReminder> reminders) async {
    if (!_ready) return;
    final previous = {
      for (final id in _prefs.getStringList(_scheduledKey) ?? const <String>[])
        ?int.tryParse(id),
    };
    final next = {for (final r in reminders) r.id};
    for (final id in previous.difference(next)) {
      await _plugin.cancel(id: id);
    }
    final mode = await _scheduleMode();
    final scheduled = <String>[];
    for (final r in reminders) {
      final when = tz.TZDateTime.from(r.at, tz.local);
      if (!when.isAfter(tz.TZDateTime.now(tz.local))) continue;
      try {
        // Rescheduling the same id replaces it (Android); on Windows the
        // old one has to be removed first.
        if (previous.contains(r.id) && Platform.isWindows) {
          await _plugin.cancel(id: r.id);
        }
        await _plugin.zonedSchedule(
          id: r.id,
          scheduledDate: when,
          notificationDetails: _details(r),
          androidScheduleMode: mode,
          title: r.title,
          body: r.lines.isEmpty || !Platform.isWindows
              ? r.body
              : '${r.body}\n${r.lines.take(4).join('\n')}',
          payload: _payload(r),
        );
        scheduled.add('${r.id}');
      } catch (e) {
        debugPrint('Could not schedule ${r.title}: $e');
      }
    }
    await _prefs.setStringList(_scheduledKey, scheduled);
  }

  String _payload(PlannedReminder r) =>
      jsonEncode({...r.payload, 'title': r.title, 'body': r.body});

  NotificationDetails _details(PlannedReminder r) {
    final payload = _payload(r);
    final android = switch (r.kind) {
      ReminderKind.summary => AndroidNotificationDetails(
        'daily_summary',
        'Checklist de la mañana',
        channelDescription: 'Resumen de tu día al despertar',
        importance: Importance.defaultImportance,
        priority: Priority.defaultPriority,
        styleInformation: InboxStyleInformation(
          r.lines,
          contentTitle: r.title,
          summaryText: r.body,
        ),
      ),
      _ => AndroidNotificationDetails(
        'reminders',
        'Recordatorios',
        channelDescription: 'Tareas, eventos, suplementos y rutina',
        importance: Importance.high,
        priority: Priority.high,
        category: AndroidNotificationCategory.reminder,
        actions: [
          if (r.canComplete)
            const AndroidNotificationAction(
              ReminderAction.done,
              'Hecho',
              cancelNotification: true,
            ),
          if (r.canSnooze)
            const AndroidNotificationAction(
              ReminderAction.snooze,
              'Posponer $_snoozeMinutes min',
              cancelNotification: true,
            ),
        ],
      ),
    };
    final windows = WindowsNotificationDetails(
      actions: [
        if (r.canComplete)
          WindowsAction(
            content: 'Hecho',
            arguments: '${ReminderAction.done}|$payload',
          ),
        if (r.canSnooze)
          WindowsAction(
            content: 'Posponer $_snoozeMinutes min',
            arguments: '${ReminderAction.snooze}|$payload',
          ),
      ],
    );
    return NotificationDetails(android: android, windows: windows);
  }

  /// Shows the same reminder again in [_snoozeMinutes] minutes.
  Future<void> snooze(Map<String, String> data) async {
    if (!_ready) return;
    final kind = switch (data['t']) {
      'task' => ReminderKind.task,
      'dose' => ReminderKind.supplement,
      _ => ReminderKind.event,
    };
    final reminder = PlannedReminder(
      id: DateTime.now().millisecondsSinceEpoch ~/ 1000 & 0x7fffffff,
      kind: kind,
      at: DateTime.now().add(const Duration(minutes: _snoozeMinutes)),
      title: data['title'] ?? 'Recordatorio',
      body: data['body'] ?? '',
      payload: {
        for (final e in data.entries)
          if (e.key != 'title' && e.key != 'body') e.key: e.value,
      },
    );
    await _plugin.zonedSchedule(
      id: reminder.id,
      scheduledDate: tz.TZDateTime.from(reminder.at, tz.local),
      notificationDetails: _details(reminder),
      androidScheduleMode: await _scheduleMode(),
      title: reminder.title,
      body: reminder.body,
      payload: _payload(reminder),
    );
  }

  /// Ongoing notification with today's checklist (Android only).
  Future<void> showChecklist({
    required String title,
    required String summary,
    required List<String> lines,
  }) async {
    if (!_ready || !Platform.isAndroid) return;
    await _plugin.show(
      id: checklistNotificationId,
      title: title,
      body: summary,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          'today_checklist',
          'Checklist de hoy',
          channelDescription:
              'Notificación fija con lo que te queda pendiente hoy',
          importance: Importance.low,
          priority: Priority.low,
          ongoing: true,
          autoCancel: false,
          onlyAlertOnce: true,
          showWhen: false,
          silent: true,
          styleInformation: InboxStyleInformation(
            lines,
            contentTitle: title,
            summaryText: summary,
          ),
        ),
      ),
      payload: jsonEncode({'t': 'summary'}),
    );
  }

  Future<void> hideChecklist() async {
    if (!_ready || !Platform.isAndroid) return;
    await _plugin.cancel(id: checklistNotificationId);
  }

  /// Shows a test notification now.
  Future<void> showTest() async {
    if (!_ready) return;
    final r = PlannedReminder(
      id: 2,
      kind: ReminderKind.event,
      at: DateTime.now(),
      title: 'Zynk: recordatorios activos',
      body: 'Así te avisaremos de tus tareas, eventos y suplementos.',
      payload: {'t': 'test'},
    );
    await _plugin.show(
      id: r.id,
      title: r.title,
      body: r.body,
      notificationDetails: _details(r),
      payload: _payload(r),
    );
  }
}
