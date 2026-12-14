import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;
import 'dart:typed_data' show Int32List;
import 'dart:ui' show DartPluginRegistrant;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'reminder_planner.dart';
import 'reminder_sound.dart';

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
const _upcomingKey = 'notifications.upcoming.v1';
const _lastErrorKey = 'notifications.last_error.v1';
const _snoozeMinutes = 10;

/// Monochrome status-bar icon (res/drawable-*/ic_stat_zynk.png).
const _statusIcon = 'ic_stat_zynk';

/// Android `FLAG_INSISTENT`: repeat the sound until the user reacts.
const _flagInsistent = 4;

/// One upcoming reminder as shown in Settings.
@immutable
class ScheduledPreview {
  const ScheduledPreview({
    required this.title,
    required this.at,
    required this.alarm,
  });

  final String title;
  final DateTime at;
  final bool alarm;
}

/// State of the reminders scheduled on this device.
@immutable
class ReminderDiagnostics {
  const ReminderDiagnostics({
    required this.ready,
    required this.scheduledCount,
    required this.systemCount,
    required this.upcoming,
    required this.lastError,
    required this.exactAlarms,
  });

  final bool ready;

  /// Reminders Zynk handed to the system in the last round.
  final int scheduledCount;

  /// Reminders the system reports as pending, when it can tell.
  final int? systemCount;
  final List<ScheduledPreview> upcoming;
  final String? lastError;
  final bool exactAlarms;
}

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
  final _readyCompleter = Completer<void>();

  /// Completes once [init] has finished.
  Future<void> get whenReady => _readyCompleter.future;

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

    final ok = await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings(_statusIcon),
        windows: WindowsInitializationSettings(
          appName: 'Zynk',
          appUserModelId: 'Zynk.Zynk.Desktop',
          guid: '6f1d3c55-7a0e-4f6b-9c3e-2b8f4a1d9e72',
        ),
      ),
      onDidReceiveNotificationResponse: onResponse,
      onDidReceiveBackgroundNotificationResponse: onNotificationBackground,
    );
    if (ok == false) {
      await _prefs.setString(
        _lastErrorKey,
        'El sistema no aceptó registrar las notificaciones de Zynk.',
      );
    }
    _ready = true;
    if (!_readyCompleter.isCompleted) _readyCompleter.complete();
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
    if (allowed) {
      // Android 14+: alarms over the lock screen need this one too.
      await android.requestFullScreenIntentPermission();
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
    final upcoming = <Map<String, Object?>>[];
    String? lastError;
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
          // Alarm-style reminders use the system alarm clock: exempt from
          // Doze and from the "one exact alarm every ~9 min" limit that hit
          // reminders once the phone was unplugged (no longer charging).
          androidScheduleMode:
              r.alarm && mode == AndroidScheduleMode.exactAllowWhileIdle
              ? AndroidScheduleMode.alarmClock
              : mode,
          title: r.title,
          body: r.lines.isEmpty || !Platform.isWindows
              ? r.body
              : '${r.body}\n${r.lines.take(4).join('\n')}',
          payload: _payload(r),
        );
        scheduled.add('${r.id}');
        if (upcoming.length < 8) {
          upcoming.add({
            'title': r.title,
            'at': r.at.toUtc().toIso8601String(),
            'alarm': r.alarm,
          });
        }
      } catch (e) {
        debugPrint('Could not schedule ${r.title}: $e');
        lastError = '$e';
      }
    }
    await _prefs.setStringList(_scheduledKey, scheduled);
    await _prefs.setString(_upcomingKey, jsonEncode(upcoming));
    if (lastError != null) {
      await _prefs.setString(_lastErrorKey, lastError);
    } else {
      await _prefs.remove(_lastErrorKey);
    }
  }

  /// What this device has scheduled, for Settings: how many reminders, the
  /// next ones and the last error, so a silent failure can be spotted.
  Future<ReminderDiagnostics> diagnostics() async {
    await _prefs.reload();
    final raw = _prefs.getString(_upcomingKey);
    final upcoming = <ScheduledPreview>[];
    if (raw != null) {
      try {
        for (final e in jsonDecode(raw) as List) {
          final at = DateTime.tryParse('${e['at']}')?.toLocal();
          if (at == null || at.isBefore(DateTime.now())) continue;
          upcoming.add(
            ScheduledPreview(
              title: '${e['title']}',
              at: at,
              alarm: e['alarm'] == true,
            ),
          );
        }
      } on Object {
        // Ignore an unreadable preview.
      }
    }
    int? systemCount;
    if (_ready) {
      try {
        systemCount = (await _plugin.pendingNotificationRequests()).length;
      } catch (_) {
        systemCount = null;
      }
    }
    return ReminderDiagnostics(
      ready: _ready,
      scheduledCount: (_prefs.getStringList(_scheduledKey) ?? const []).length,
      systemCount: systemCount,
      upcoming: upcoming,
      lastError: _prefs.getString(_lastErrorKey),
      exactAlarms: await canUseExactAlarms(),
    );
  }

  String _payload(PlannedReminder r) => jsonEncode({
    ...r.payload,
    'title': r.title,
    'body': r.body,
    if (r.alarm) 'alarm': '1',
  });

  ReminderSoundSettings get _sound => ReminderSoundSettings.read(_prefs);

  NotificationDetails _details(PlannedReminder r) {
    final payload = _payload(r);
    final sound = _sound;
    final accent = Color(sound.accent);
    final alarm = r.alarm && r.kind != ReminderKind.summary;
    final androidSound = sound.androidSoundFor(alarm: alarm);
    final android = switch (r.kind) {
      ReminderKind.summary => AndroidNotificationDetails(
        'daily_summary_v2',
        'Checklist de la mañana',
        channelDescription: 'Resumen de tu día al despertar',
        importance: Importance.defaultImportance,
        priority: Priority.defaultPriority,
        icon: _statusIcon,
        color: accent,
        sound: const RawResourceAndroidNotificationSound('zynk_pop'),
        styleInformation: InboxStyleInformation(
          r.lines,
          contentTitle: r.title,
          summaryText: r.body,
        ),
      ),
      _ => AndroidNotificationDetails(
        sound.androidChannelId(alarm: alarm),
        sound.androidChannelName(alarm: alarm),
        channelDescription: alarm
            ? 'Tareas, eventos, suplementos y rutina, sonando como alarma'
            : 'Tareas, eventos, suplementos y rutina',
        importance: alarm ? Importance.max : Importance.high,
        priority: alarm ? Priority.max : Priority.high,
        icon: _statusIcon,
        color: accent,
        playSound: true,
        sound: androidSound.resource.isEmpty
            ? null
            : RawResourceAndroidNotificationSound(androidSound.resource),
        enableVibration: true,
        audioAttributesUsage: alarm
            ? AudioAttributesUsage.alarm
            : AudioAttributesUsage.notification,
        category: alarm
            ? AndroidNotificationCategory.alarm
            : AndroidNotificationCategory.reminder,
        fullScreenIntent: alarm,
        additionalFlags: alarm ? Int32List.fromList([_flagInsistent]) : null,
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
    final hasActions = r.canComplete || r.canSnooze;
    final alarmOnWindows = alarm && hasActions;
    final windows = WindowsNotificationDetails(
      // Alarm notifications stay on screen and loop their sound until a
      // button is pressed (Windows needs at least one button for that).
      scenario: alarmOnWindows ? WindowsNotificationScenario.alarm : null,
      audio: WindowsNotificationAudio.preset(
        sound: _windowsSound(
          alarm ? sound.windowsAlarmSound : sound.windowsSound,
          alarm: alarmOnWindows,
        ),
        shouldLoop: alarmOnWindows,
      ),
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

  static WindowsNotificationSound _windowsSound(
    WindowsReminderSound s, {
    required bool alarm,
  }) {
    // A looping sound outside an alarm plays only its first second; use the
    // reminder chime instead.
    if (s.loops && !alarm) return WindowsNotificationSound.reminder;
    return switch (s) {
      WindowsReminderSound.reminder => WindowsNotificationSound.reminder,
      WindowsReminderSound.defaultSound =>
        WindowsNotificationSound.defaultSound,
      WindowsReminderSound.im => WindowsNotificationSound.im,
      WindowsReminderSound.mail => WindowsNotificationSound.mail,
      WindowsReminderSound.sms => WindowsNotificationSound.sms,
      WindowsReminderSound.alarm1 => WindowsNotificationSound.alarm1,
      WindowsReminderSound.alarm2 => WindowsNotificationSound.alarm2,
      WindowsReminderSound.alarm3 => WindowsNotificationSound.alarm3,
      WindowsReminderSound.alarm4 => WindowsNotificationSound.alarm4,
      WindowsReminderSound.call1 => WindowsNotificationSound.call1,
    };
  }

  /// Removes Android reminder channels left over from other sound settings
  /// (each sound has its own channel), so the system settings list stays
  /// tidy. Call after the settings change.
  Future<void> pruneChannels() async {
    if (!_ready) return;
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android == null) return;
    final keep = {
      _sound.androidChannelId(alarm: false),
      _sound.androidChannelId(alarm: true),
    };
    final channels = await android.getNotificationChannels() ?? const [];
    for (final c in channels) {
      final ours =
          c.id.startsWith('rem_') ||
          c.id == 'reminders' ||
          c.id == 'daily_summary';
      if (ours && !keep.contains(c.id)) {
        await android.deleteNotificationChannel(channelId: c.id);
      }
    }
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
          if (e.key != 'title' && e.key != 'body' && e.key != 'alarm')
            e.key: e.value,
      },
      alarm: data['alarm'] == '1',
    );
    await _plugin.zonedSchedule(
      id: reminder.id,
      scheduledDate: tz.TZDateTime.from(reminder.at, tz.local),
      notificationDetails: _details(reminder),
      androidScheduleMode: switch (await _scheduleMode()) {
        AndroidScheduleMode.exactAllowWhileIdle when reminder.alarm =>
          AndroidScheduleMode.alarmClock,
        final m => m,
      },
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
          icon: _statusIcon,
          color: Color(_sound.accent),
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

  /// Shows a test reminder, now or after [delay] (scheduled with the
  /// system like a real one, so it also fires with the app closed).
  Future<void> showTest({
    Duration delay = Duration.zero,
    bool alarm = false,
  }) async {
    if (!_ready) return;
    final r = PlannedReminder(
      id: delay == Duration.zero ? 2 : 3,
      kind: ReminderKind.event,
      at: DateTime.now().add(delay),
      title: alarm ? 'Zynk: alarma de prueba' : 'Zynk: recordatorio de prueba',
      body: delay == Duration.zero
          ? 'Así te avisaremos de tus tareas, eventos y suplementos.'
          : 'Programado hace ${delay.inMinutes} min: los avisos funcionan '
                'aunque Zynk esté cerrado.',
      payload: {'t': 'test'},
      alarm: alarm,
    );
    if (delay == Duration.zero) {
      await _plugin.show(
        id: r.id,
        title: r.title,
        body: r.body,
        notificationDetails: _details(r),
        payload: _payload(r),
      );
      return;
    }
    if (Platform.isWindows) await _plugin.cancel(id: r.id);
    await _plugin.zonedSchedule(
      id: r.id,
      scheduledDate: tz.TZDateTime.from(r.at, tz.local),
      notificationDetails: _details(r),
      androidScheduleMode: await _scheduleMode(),
      title: r.title,
      body: r.body,
      payload: _payload(r),
    );
  }

  /// Whether reminders can fire at the exact minute (Android 12+ needs the
  /// "alarms and reminders" permission; otherwise they may arrive late).
  Future<bool> canUseExactAlarms() async {
    if (!_ready) return true;
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    return android == null ||
        await android.canScheduleExactNotifications() == true;
  }
}
