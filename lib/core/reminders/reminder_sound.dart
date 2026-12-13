import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/local_store.dart';

/// Zynk's own sounds (Android `res/raw`), or the phone's default.
enum AndroidReminderSound {
  chime('zynk_chime', 'Campana Zynk'),
  pop('zynk_pop', 'Burbuja Zynk'),
  alarm('zynk_alarm', 'Alarma Zynk'),
  system('', 'Sonido del teléfono');

  const AndroidReminderSound(this.resource, this.label);

  /// Raw resource name; empty for the system default.
  final String resource;
  final String label;

  static AndroidReminderSound byName(Object? v) => values.firstWhere(
    (s) => s.name == v,
    orElse: () => AndroidReminderSound.chime,
  );
}

/// Sounds Windows lets unpackaged apps use in notifications.
enum WindowsReminderSound {
  reminder('Recordatorio'),
  defaultSound('Predeterminado'),
  im('Mensaje'),
  mail('Correo'),
  sms('SMS'),
  alarm1('Alarma 1'),
  alarm2('Alarma 2'),
  alarm3('Alarma 3'),
  alarm4('Alarma 4'),
  call1('Llamada');

  const WindowsReminderSound(this.label);

  final String label;

  /// Looping sounds only play fully in alarm-style notifications.
  bool get loops => name.startsWith('alarm') || name.startsWith('call');

  static WindowsReminderSound byName(Object? v) => values.firstWhere(
    (s) => s.name == v,
    orElse: () => WindowsReminderSound.reminder,
  );
}

/// Per-device notification look and sounds. Each task, event or
/// supplement decides whether it rings as an alarm; these settings pick the
/// sound for each case. Stored in shared preferences so the background
/// isolate (snooze from a closed app) reads the same values.
@immutable
class ReminderSoundSettings {
  const ReminderSoundSettings({
    this.androidSound = AndroidReminderSound.chime,
    this.androidAlarmSound = AndroidReminderSound.alarm,
    this.windowsSound = WindowsReminderSound.reminder,
    this.windowsAlarmSound = WindowsReminderSound.alarm1,
    this.accent = 0xFF4F5BD5,
  });

  final AndroidReminderSound androidSound;
  final AndroidReminderSound androidAlarmSound;
  final WindowsReminderSound windowsSound;
  final WindowsReminderSound windowsAlarmSound;

  /// ARGB colour of the notification (follows the app palette).
  final int accent;

  AndroidReminderSound androidSoundFor({required bool alarm}) =>
      alarm ? androidAlarmSound : androidSound;

  /// Android channel for reminders. Channel sounds can't change once
  /// created, so each sound gets its own channel.
  String androidChannelId({required bool alarm}) =>
      'rem_${alarm ? 'alarm' : 'notification'}_${androidSoundFor(alarm: alarm).name}';

  String androidChannelName({required bool alarm}) =>
      '${alarm ? 'Alarmas' : 'Recordatorios'} · '
      '${androidSoundFor(alarm: alarm).label}';

  ReminderSoundSettings copyWith({
    AndroidReminderSound? androidSound,
    AndroidReminderSound? androidAlarmSound,
    WindowsReminderSound? windowsSound,
    WindowsReminderSound? windowsAlarmSound,
    int? accent,
  }) => ReminderSoundSettings(
    androidSound: androidSound ?? this.androidSound,
    androidAlarmSound: androidAlarmSound ?? this.androidAlarmSound,
    windowsSound: windowsSound ?? this.windowsSound,
    windowsAlarmSound: windowsAlarmSound ?? this.windowsAlarmSound,
    accent: accent ?? this.accent,
  );

  Map<String, Object?> toJson() => {
    'android_sound': androidSound.name,
    'android_alarm_sound': androidAlarmSound.name,
    'windows_sound': windowsSound.name,
    'windows_alarm_sound': windowsAlarmSound.name,
    'accent': accent,
  };

  factory ReminderSoundSettings.fromJson(Map<String, Object?> json) =>
      ReminderSoundSettings(
        androidSound: AndroidReminderSound.byName(json['android_sound']),
        androidAlarmSound: AndroidReminderSound.byName(
          json['android_alarm_sound'] ?? AndroidReminderSound.alarm.name,
        ),
        windowsSound: WindowsReminderSound.byName(json['windows_sound']),
        windowsAlarmSound: WindowsReminderSound.byName(
          json['windows_alarm_sound'] ?? WindowsReminderSound.alarm1.name,
        ),
        accent: (json['accent'] as num?)?.toInt() ?? 0xFF4F5BD5,
      );

  static const prefsKey = 'notifications.sound.v1';

  static ReminderSoundSettings read(SharedPreferences prefs) {
    final raw = prefs.getString(prefsKey);
    if (raw == null) return const ReminderSoundSettings();
    try {
      return ReminderSoundSettings.fromJson(
        (jsonDecode(raw) as Map).cast<String, Object?>(),
      );
    } on Object {
      return const ReminderSoundSettings();
    }
  }
}

/// The device's reminder sound settings.
final reminderSoundProvider =
    NotifierProvider<ReminderSoundController, ReminderSoundSettings>(
      ReminderSoundController.new,
    );

class ReminderSoundController extends Notifier<ReminderSoundSettings> {
  SharedPreferences get _prefs => ref.read(sharedPreferencesProvider);

  @override
  ReminderSoundSettings build() =>
      ReminderSoundSettings.read(ref.watch(sharedPreferencesProvider));

  Future<void> set(ReminderSoundSettings next) async {
    if (next.toJson().toString() == state.toJson().toString()) return;
    state = next;
    await _prefs.setString(
      ReminderSoundSettings.prefsKey,
      jsonEncode(next.toJson()),
    );
  }
}
