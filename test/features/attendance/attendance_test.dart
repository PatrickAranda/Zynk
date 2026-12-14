import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zynk/core/agenda/daily_agenda.dart';
import 'package:zynk/core/reminders/reminder_planner.dart';
import 'package:zynk/features/attendance/domain/attendance.dart';
import 'package:zynk/features/profile/domain/routine.dart';
import 'package:zynk/features/profile/domain/user_profile.dart';
import 'package:zynk/features/tasks/domain/task.dart';

void main() {
  // Wednesday 16 Dec 2026, 21:00.
  final now = DateTime(2026, 12, 16, 21);
  const calculo = WeeklySlot(
    weekday: 1,
    start: TimeOfDay(hour: 8, minute: 30),
    end: TimeOfDay(hour: 10, minute: 0),
    label: 'Cálculo',
  );
  const ml = WeeklySlot(
    weekday: 3,
    start: TimeOfDay(hour: 14, minute: 30),
    end: TimeOfDay(hour: 16, minute: 0),
    label: 'Machine Learning',
  );
  const profile = UserProfile(
    occupation: Occupation.student,
    trains: true,
    trainingDays: [1, 3, 5],
    trainingTime: TimeOfDay(hour: 10, minute: 0),
    classSchedule: [calculo, ml],
  );

  AttendanceStats stats(
    AttendanceKind kind,
    Map<String, bool> marks, {
    UserProfile p = profile,
  }) {
    final sessions = attendanceSessions(
      p,
      kind,
      from: DateTime(2026, 11, 30),
      to: now,
    );
    return attendanceStats(
      sessions: sessions,
      markOf: (s) => marks['${s.itemKey}@${s.day.day}'],
      now: now,
    );
  }

  test('class sessions follow the weekly schedule', () {
    final sessions = attendanceSessions(
      profile,
      AttendanceKind.classSlot,
      from: DateTime(2026, 12, 14),
      to: DateTime(2026, 12, 16),
    );
    expect(sessions.map((s) => (s.itemKey, s.day.day)), [
      ('1:510', 14),
      ('3:870', 16),
    ]);
  });

  test('the streak counts attended sessions until a miss', () {
    // Mon 30 Nov .. Wed 16 Dec: Mondays 30, 7, 14 and Wednesdays 2, 9, 16.
    final s = stats(AttendanceKind.classSlot, {
      '3:870@16': true,
      '1:510@14': true,
      '3:870@9': true,
      '1:510@7': false,
      '3:870@2': true,
    });
    expect(s.streak, 3);
    expect(s.attended, 4);
    expect(s.marked, 5);
  });

  test(
    "today's unmarked session doesn't break the streak, a past one does",
    () {
      final s = stats(AttendanceKind.classSlot, {
        '1:510@14': true,
        '3:870@9': true,
      });
      expect(s.streak, 2);

      final gap = stats(AttendanceKind.classSlot, {
        '3:870@16': true,
        '3:870@9': true,
      });
      expect(gap.streak, 1);
    },
  );

  test('gym streak uses training days; paused routines have no sessions', () {
    final s = stats(AttendanceKind.training, {
      'gym@16': true,
      'gym@14': true,
      'gym@11': true,
      'gym@9': false,
    });
    expect(s.streak, 3);

    final paused = profile.copyWith(pausedRoutines: {RoutineKind.training});
    expect(
      attendanceSessions(
        paused,
        AttendanceKind.training,
        from: DateTime(2026, 12, 14),
        to: now,
      ),
      isEmpty,
    );
    expect(paused.trainingMessage(now), isNull);
    // Training-only supplements still follow the training days.
    expect(paused.isTrainingDay(now), isTrue);
  });

  test('the same session always gets the same id', () {
    final a = AttendanceLog.idFor(
      AttendanceKind.classSlot,
      '3:870',
      DateTime(2026, 12, 16),
    );
    expect(
      AttendanceLog.idFor(
        AttendanceKind.classSlot,
        '3:870',
        DateTime(2026, 12, 16, 14, 30),
      ),
      a,
    );
    expect(
      AttendanceLog.idFor(
        AttendanceKind.training,
        '3:870',
        DateTime(2026, 12, 16),
      ),
      isNot(a),
    );
    final log = AttendanceLog(
      id: a,
      kind: AttendanceKind.classSlot,
      itemKey: '3:870',
      day: DateTime(2026, 12, 16),
      attended: true,
      label: 'Clase de Machine Learning',
    );
    final back = AttendanceLog.fromRow(log.toRow());
    expect(back.day, DateTime(2026, 12, 16));
    expect(back.attended, isTrue);
    expect(back.kind, AttendanceKind.classSlot);
  });

  test('the checklist carries attendance and evaluations can be ticked', () {
    final p = profile.copyWith(
      evaluations: [
        SchoolEvaluation(
          id: 'e1',
          title: 'Entrega',
          subject: 'E-Commerce',
          date: DateTime(2026, 12, 16),
        ),
      ],
    );
    final agenda = buildDailyAgenda(
      day: DateTime(2026, 12, 16),
      now: now,
      profile: p,
      tasks: const [],
      events: const [],
      supplements: const [],
      isDoseTaken: (_, _) => false,
      attendanceOf: (kind, key, day) =>
          kind == AttendanceKind.classSlot && key == '3:870' ? true : null,
    );
    final cls = agenda.firstWhere((e) => e.kind == AgendaKind.classSlot);
    expect(cls.attendance, isTrue);
    expect(cls.done, isTrue);
    expect(cls.attendanceKind, AttendanceKind.classSlot);
    final gym = agenda.firstWhere((e) => e.kind == AgendaKind.training);
    expect(gym.attendance, isNull);
    expect(gym.done, isFalse);
    final eval = agenda.firstWhere((e) => e.kind == AgendaKind.evaluation);
    expect(eval.checkable, isTrue);
    expect(eval.fallbackIcon, EvaluationType.assignment.icon);
  });

  test('paused classes and recurring tasks leave the day', () {
    final p = profile.copyWith(pausedRoutines: {RoutineKind.classes});
    expect(p.classesOn(DateTime(2026, 12, 16)), isEmpty);
    final task = Task(
      id: 't',
      title: 'Leer',
      recurrence: const TaskRecurrence.daily(),
    );
    expect(task.isDueOn(DateTime(2026, 12, 16)), isTrue);
    expect(
      task.copyWith(paused: true).isDueOn(DateTime(2026, 12, 16)),
      isFalse,
    );
    expect(Task.fromRow(task.copyWith(paused: true).toRow()).paused, isTrue);
  });

  test('paused routines survive a profile round trip', () {
    final p = profile.copyWith(
      pausedRoutines: {RoutineKind.classes, RoutineKind.work},
    );
    expect(UserProfile.fromJson(p.toJson()).pausedRoutines, {
      RoutineKind.classes,
      RoutineKind.work,
    });
  });

  test('done evaluations are not reminded nor shown as upcoming', () {
    final e = SchoolEvaluation(
      id: 'e1',
      title: 'Examen',
      date: DateTime(2026, 12, 18),
      notes: 'Unidades 1 a 3',
    );
    final p = profile.copyWith(evaluations: [e.copyWith(done: true)]);
    expect(p.upcomingEvaluations(now), isEmpty);
    final plan = planReminders(
      now: now,
      profile: p,
      tasks: const [],
      events: const [],
      supplements: const [],
      isDoseLogged: (_, _) => false,
    );
    expect(plan.where((r) => r.kind == ReminderKind.evaluation), isEmpty);
    final back = SchoolEvaluation.fromJson(e.copyWith(done: true).toJson())!;
    expect(back.done, isTrue);
    expect(back.notes, 'Unidades 1 a 3');
  });

  test('evaluation types come from the title', () {
    expect(EvaluationType.fromTitle('Examen final'), EvaluationType.exam);
    expect(
      EvaluationType.fromTitle('Presentación'),
      EvaluationType.presentation,
    );
    expect(
      EvaluationType.fromTitle('entrega informe 2'),
      EvaluationType.assignment,
    );
    expect(EvaluationType.fromTitle('Control 3'), EvaluationType.quiz);
    expect(EvaluationType.fromTitle('Prueba'), EvaluationType.test);
    expect(EvaluationType.fromTitle('Laboratorio 4'), EvaluationType.lab);
    expect(EvaluationType.fromTitle('Algo raro'), EvaluationType.other);
  });
}
