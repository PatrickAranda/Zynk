import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zynk/core/adaptive/dashboard_rules.dart';
import 'package:zynk/features/profile/domain/user_profile.dart';

void main() {
  final monday9 = DateTime(2026, 12, 14, 9);
  final monday15 = DateTime(2026, 12, 14, 15);

  test('supplements and training cards only appear when they apply', () {
    final sections = dashboardSections(const UserProfile(), monday9);
    expect(sections, isNot(contains(DashboardSection.supplements)));
    expect(sections, isNot(contains(DashboardSection.training)));

    final athlete = const UserProfile(
      trains: true,
      trainingDays: [1],
      takesSupplements: true,
    );
    expect(
      dashboardSections(athlete, monday9),
      containsAll([DashboardSection.supplements, DashboardSection.training]),
    );
    // Rest day mode hides training.
    expect(
      dashboardSections(athlete.withTempMode(TempMode.restDay), monday9),
      isNot(contains(DashboardSection.training)),
    );
  });

  test('morning puts supplements first, focus mode puts tasks first', () {
    const p = UserProfile(takesSupplements: true);
    expect(dashboardSections(p, monday9).first, DashboardSection.supplements);
    expect(
      dashboardSections(p.withTempMode(TempMode.focus), monday9).first,
      DashboardSection.tasks,
    );
    expect(
      dashboardSections(p.withTempMode(TempMode.travel), monday15).first,
      DashboardSection.agenda,
    );
  });

  test('priorities reorder cards', () {
    const p = UserProfile(
      trains: true,
      trainingDays: [1],
      focusPriorities: [FocusPriority.fitness],
    );
    expect(dashboardSections(p, monday15).first, DashboardSection.training);
  });

  test('greeting and day progress', () {
    expect(greetingFor(DateTime(2026, 1, 1, 8)), 'Buenos días');
    expect(greetingFor(DateTime(2026, 1, 1, 15)), 'Buenas tardes');
    expect(greetingFor(DateTime(2026, 1, 1, 23)), 'Buenas noches');

    const wake = TimeOfDay(hour: 7, minute: 0);
    const sleep = TimeOfDay(hour: 23, minute: 0);
    expect(dayProgress(wake, sleep, DateTime(2026, 1, 1, 15)), 0.5);
    expect(dayProgress(wake, sleep, DateTime(2026, 1, 1, 5)), 0);
    // Sleep after midnight.
    const late = TimeOfDay(hour: 1, minute: 0);
    expect(
      dayProgress(wake, late, DateTime(2026, 1, 2, 0)),
      closeTo(17 / 18, 1e-9),
    );
  });
}
