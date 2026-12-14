import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zynk/core/adaptive/dashboard_rules.dart';
import 'package:zynk/features/calendar/presentation/zynk_calendar_items.dart';
import 'package:zynk/features/profile/domain/routine.dart';
import 'package:zynk/features/profile/domain/user_profile.dart';

void main() {
  // Monday 14 Dec 2026.
  final monday = DateTime(2026, 12, 14);
  final week = DateTimeRange(
    start: monday,
    end: monday.add(const Duration(days: 7)),
  );
  final student = UserProfile(
    occupation: Occupation.student,
    classSchedule: const [
      WeeklySlot(
        weekday: 1,
        start: TimeOfDay(hour: 8, minute: 30),
        end: TimeOfDay(hour: 10, minute: 0),
        label: 'Cálculo',
        room: 'Sala 402',
      ),
      WeeklySlot(
        weekday: 3,
        start: TimeOfDay(hour: 11, minute: 0),
        end: TimeOfDay(hour: 12, minute: 30),
      ),
    ],
    evaluations: [
      SchoolEvaluation(
        id: 'e1',
        title: 'Prueba',
        subject: 'Cálculo',
        date: DateTime(2026, 12, 16),
        time: const TimeOfDay(hour: 10, minute: 0),
      ),
      SchoolEvaluation(
        id: 'e2',
        title: 'Informe',
        date: DateTime(2026, 12, 18),
      ),
      SchoolEvaluation(
        id: 'old',
        title: 'Control',
        date: DateTime(2026, 12, 1),
      ),
    ],
  );

  test('weekly classes repeat on their weekday inside the range', () {
    final items = schoolCalendarItems(student, week);
    final classes = items.where((e) => e.id.startsWith('zynk:class:')).toList();
    expect(classes, hasLength(2));
    expect(classes.first.title, 'Clase de Cálculo');
    expect(classes.first.start, DateTime(2026, 12, 14, 8, 30));
    expect(classes.first.end, DateTime(2026, 12, 14, 10));
    expect(classes.first.location, 'Sala 402');
    expect(classes.last.title, 'Clase');
    expect(classes.last.start, DateTime(2026, 12, 16, 11));

    // A month-sized range repeats them every week.
    final month = DateTimeRange(
      start: DateTime(2026, 12, 1),
      end: DateTime(2027, 1, 1),
    );
    final mondays = schoolCalendarItems(
      student,
      month,
    ).where((e) => e.title == 'Clase de Cálculo');
    expect(mondays, hasLength(4)); // 7, 14, 21 and 28 Dec.
  });

  test('evaluations in range, timed or all day', () {
    final items = schoolCalendarItems(student, week);
    final evals = {
      for (final e in items)
        if (e.id.startsWith('zynk:evaluation:')) e.id: e,
    };
    expect(evals.keys, ['zynk:evaluation:e1', 'zynk:evaluation:e2']);
    expect(evals['zynk:evaluation:e1']!.title, 'Prueba · Cálculo');
    expect(evals['zynk:evaluation:e1']!.allDay, isFalse);
    expect(evals['zynk:evaluation:e2']!.allDay, isTrue);
    expect(
      evals['zynk:evaluation:e2']!.occursOn(DateTime(2026, 12, 18)),
      isTrue,
    );
  });

  test('classes need the student occupation; temp modes hide them on Hoy', () {
    final worker = student.copyWith(occupation: Occupation.worker);
    expect(
      schoolCalendarItems(worker, week).where((e) => e.id.contains(':class:')),
      isEmpty,
    );

    final day = DateTimeRange(
      start: monday,
      end: monday.add(const Duration(days: 1)),
    );
    final travelling = student.withTempMode(TempMode.travel);
    expect(
      schoolCalendarItems(travelling, day, respectTempMode: true),
      isEmpty,
    );
    // The calendar still shows the base routine.
    expect(schoolCalendarItems(travelling, day), hasLength(1));
  });

  test('upcoming evaluations skip past ones and sort by date', () {
    final upcoming = student.upcomingEvaluations(DateTime(2026, 12, 14, 9));
    expect([for (final e in upcoming) e.id], ['e1', 'e2']);
    expect(
      student.upcomingEvaluations(DateTime(2026, 12, 14, 9), days: 2),
      hasLength(1),
    );
  });

  test('the studies card shows for students and climbs before a test', () {
    expect(
      dashboardSections(const UserProfile(), DateTime(2026, 12, 14, 15)),
      isNot(contains(DashboardSection.studies)),
    );
    final sections = dashboardSections(student, DateTime(2026, 12, 14, 15));
    expect(sections, contains(DashboardSection.studies));
    // Prueba on Wednesday is within 3 days, so it leads the cards.
    expect(sections.first, DashboardSection.studies);
  });
}
