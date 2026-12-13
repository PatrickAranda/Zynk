import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:zynk/core/reminders/reminder_sound.dart';
import 'package:zynk/core/sync/sync_status.dart';

void main() {
  test('Supabase errors are told apart from being offline', () {
    expect(
      classifySyncError(
        const PostgrestException(
          message:
              "Could not find the 'has_due_time' column of 'tasks' in "
              'the schema cache',
          code: 'PGRST204',
        ),
      ),
      SyncProblem.schema,
    );
    expect(
      classifySyncError(
        const PostgrestException(
          message: 'new row violates row-level security policy',
          code: '42501',
        ),
      ),
      SyncProblem.rejected,
    );
    expect(
      classifySyncError(Exception('Failed host lookup')),
      SyncProblem.offline,
    );
  });

  test('a missing column is recognised so sync can go on without it', () {
    expect(
      missingColumnOf(
        const PostgrestException(
          message:
              "Could not find the 'alarm' column of 'tasks' in the "
              'schema cache',
          code: 'PGRST204',
        ),
      ),
      'alarm',
    );
    expect(
      missingColumnOf(
        const PostgrestException(
          message: 'column "alarm" of relation "tasks" does not exist',
          code: '42703',
        ),
      ),
      'alarm',
    );
    expect(
      missingColumnOf(
        const PostgrestException(message: 'denied', code: '42501'),
      ),
      isNull,
    );
  });

  test('sound settings survive a round trip and pick their own channel', () {
    const s = ReminderSoundSettings(
      androidSound: AndroidReminderSound.pop,
      androidAlarmSound: AndroidReminderSound.chime,
      windowsSound: WindowsReminderSound.mail,
      windowsAlarmSound: WindowsReminderSound.alarm2,
      accent: 0xFF0E9F6E,
    );
    final back = ReminderSoundSettings.fromJson(s.toJson());
    expect(back.androidSound, AndroidReminderSound.pop);
    expect(back.androidAlarmSound, AndroidReminderSound.chime);
    expect(back.windowsSound, WindowsReminderSound.mail);
    expect(back.windowsAlarmSound, WindowsReminderSound.alarm2);
    expect(back.accent, 0xFF0E9F6E);
    expect(back.androidChannelId(alarm: false), 'rem_notification_pop');
    expect(back.androidChannelId(alarm: true), 'rem_alarm_chime');
    // Settings saved before alarm sounds existed keep sensible defaults.
    final legacy = ReminderSoundSettings.fromJson({'android_sound': 'chime'});
    expect(legacy.androidAlarmSound, AndroidReminderSound.alarm);
  });
}
