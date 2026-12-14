import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zynk/features/profile/domain/routine.dart';
import 'package:zynk/features/profile/domain/user_profile.dart';

import '../helpers/app_harness.dart';

void main() {
  testWidgets('students get an Estudios tab with evaluations and schedule', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final now = DateTime.now();
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    final student = onboardedProfile.copyWith(
      occupation: Occupation.student,
      classSchedule: [
        WeeklySlot(
          weekday: tomorrow.weekday,
          start: const TimeOfDay(hour: 14, minute: 30),
          end: const TimeOfDay(hour: 16, minute: 0),
          label: 'Machine Learning',
        ),
      ],
      evaluations: [
        SchoolEvaluation(
          id: 'e1',
          title: 'Presentación',
          subject: 'Innovación',
          date: tomorrow,
        ),
      ],
    );

    await tester.pumpWidget(await appWith(profile: student));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Estudios'));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(AppBar, 'Estudios'), findsOneWidget);
    expect(find.text('Presentación'), findsOneWidget);
    expect(find.byIcon(EvaluationType.presentation.icon), findsWidgets);
    await tester.scrollUntilVisible(find.text('Machine Learning'), 200);
    expect(find.text('Machine Learning'), findsOneWidget);
  });

  testWidgets('people who do not study see no Estudios tab', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(await appWith(profile: onboardedProfile));
    await tester.pumpAndSettle();

    expect(find.byTooltip('Estudios'), findsNothing);
    expect(find.byTooltip('Suplementos'), findsOneWidget);
  });
}
