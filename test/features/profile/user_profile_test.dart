import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zynk/features/profile/data/google_people.dart';
import 'package:zynk/features/profile/domain/onboarding_gate.dart';
import 'package:zynk/features/auth/domain/auth_gate.dart';
import 'package:zynk/features/profile/domain/user_profile.dart';

void main() {
  test('profile survives a round trip through the database row', () {
    final profile = UserProfile(
      fullName: 'Patrick Rodríguez',
      birthDate: DateTime(1998, 4, 30),
      occupation: Occupation.studentWorker,
      workSchedule: WorkSchedule.fullDay,
      trains: true,
      trainingDays: const [1, 3, 5],
      sports: const ['Gimnasio', 'Running'],
      takesSupplements: true,
      wakeTime: const TimeOfDay(hour: 6, minute: 30),
      sleepTime: const TimeOfDay(hour: 22, minute: 45),
      remindersEnabled: false,
      notificationTone: NotificationTone.firm,
      taskKinds: const {TaskKind.oneOff, TaskKind.habit},
      eventKinds: const {EventKind.exam, EventKind.birthday},
      focusPriorities: const [FocusPriority.fitness, FocusPriority.study],
      activeTempMode: TempMode.focus,
      themeMode: 'dark',
      themePalette: 'emerald',
      compact: true,
      onboardingCompletedAt: DateTime.utc(2026, 12, 13),
    );

    final row = profile.toJson();
    expect(row['birth_date'], '1998-04-30');
    expect(row['wake_time'], '06:30:00');
    expect(row['occupation'], 'student_worker');
    expect(row['lifestyle_type'], 'full_day');
    expect(row['task_kinds'], containsAll(['one_off', 'habit']));
    expect(row['active_temp_mode'], 'focus');
    expect(row['density_mode'], 'compact');

    final back = UserProfile.fromJson(row);
    expect(back.toJson(), row);
    expect(back.firstName, 'Patrick');
    expect(back.onboarded, isTrue);
  });

  test('age and training days', () {
    final p = UserProfile(
      birthDate: DateTime(2000, 12, 14),
      trains: true,
      trainingDays: const [7],
    );
    expect(p.ageAt(DateTime(2026, 12, 13)), 25);
    expect(p.ageAt(DateTime(2026, 12, 14)), 26);
    expect(p.isTrainingDay(DateTime(2026, 12, 13)), isTrue); // Sunday
    expect(p.isTrainingDay(DateTime(2026, 12, 14)), isFalse);
  });

  test(
    'Google birthday: primary full date wins, partial dates are skipped',
    () {
      expect(
        parseGoogleBirthday({
          'birthdays': [
            {
              'metadata': {'primary': false},
              'date': {'month': 4, 'day': 30},
            },
            {
              'metadata': {'primary': true},
              'date': {'year': 1998, 'month': 4, 'day': 30},
            },
          ],
        }),
        DateTime(1998, 4, 30),
      );
      expect(
        parseGoogleBirthday({
          'birthdays': [
            {
              'date': {'month': 4, 'day': 30},
            },
          ],
        }),
        isNull,
      );
      expect(parseGoogleBirthday({}), isNull);
    },
  );

  test('onboarding gate only applies once the user can use the app', () {
    String? go(AuthGate gate, bool needs, [String at = '/today']) =>
        onboardingRedirect(
          gate: gate,
          needsOnboarding: needs,
          location: at,
          onboardingPath: '/welcome',
        );

    expect(go(AuthGate.ready, true), '/welcome');
    expect(go(AuthGate.localMode, true), '/welcome');
    expect(go(AuthGate.ready, true, '/welcome'), isNull);
    expect(go(AuthGate.ready, false), isNull);
    expect(go(AuthGate.needsMfaVerification, true), isNull);
    expect(go(AuthGate.signedOut, true), isNull);
  });
}
