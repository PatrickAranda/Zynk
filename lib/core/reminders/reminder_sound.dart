import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/local_store.dart';

/// How a reminder gets the user's attention.
enum ReminderStyle {
  /// A normal notification with sound.
  notification('Notificación', 'Suena una vez y queda en la barra'),

  /// Rings like an alarm until it is answered (sounds in silent mode too).
  alarm('Alarma', 'Suena en bucle y se muestra en pantalla completa');

  const ReminderStyle(this.label, this.description);

  final String label;
  final String description;
}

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

/// Per-device notification look and sound. Stored in shared preferences so
/// the background isolate (snooze from a closed app) reads the same values.
@immutable
class ReminderSoundSettings {
  const ReminderSoundSettings({
    this.style = ReminderStyle.notification,
    this.androidSound = AndroidReminderSound.chime,
    this.windowsSound = WindowsReminderSound.reminder,
    this.accent = 0xFF4F5BD5,
  });

  final ReminderStyle style;
  final AndroidReminderSound androidSound;
  final WindowsReminderSound windowsSound;

  /// ARGB colour of the notification (follows the app palette).
  final int accent;

  bool get isAlarm => style == ReminderStyle.alarm;

  /// Android channel for reminders with these settings. Channel sounds can't
  /// change once created, so each combination gets its own channel.
  String get androidChannelId => 'rem_${style.name}_${androidSound.name}';

  String get androidChannelName =>
      '${isAlarm ? 'Alarmas' : 'Recordatorios'} · ${androidSound.label}';

  ReminderSoundSettings copyWith({
    ReminderStyle? style,
    AndroidReminderSound? androidSound,
    WindowsReminderSound? windowsSound,
    int? accent,
  }) => ReminderSoundSettings(
    style: style ?? this.style,
    androidSound: androidSound ?? this.androidSound,
    windowsSound: windowsSound ?? this.windowsSound,
    accent: accent ?? this.accent,
  );

  Map<String, Object?> toJson() => {
    'style': style.name,
    'android_sound': androidSound.name,
    'windows_sound': windowsSound.name,
    'accent': accent,
  };

  factory ReminderSoundSettings.fromJson(Map<String, Object?> json) =>
      ReminderSoundSettings(
        style: json['style'] == 'alarm'
            ? ReminderStyle.alarm
            : ReminderStyle.notification,
        androidSound: AndroidReminderSound.byName(json['android_sound']),
        windowsSound: WindowsReminderSound.byName(json['windows_sound']),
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
