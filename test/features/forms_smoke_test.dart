import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zynk/core/widgets/adaptive_form.dart';
import 'package:zynk/features/profile/domain/routine.dart';
import 'package:zynk/features/profile/domain/user_profile.dart';

import '../helpers/app_harness.dart';

void main() {
  testWidgets('the medication form shows dose, strength and treatment end', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(await appWith(profile: onboardedProfile));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Suplementos'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Agregar el primero'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Medicamento').last);
    await tester.pumpAndSettle();

    expect(find.text('Nuevo medicamento'), findsOneWidget);
    final form = find
        .descendant(
          of: find.byType(FormScaffold),
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.scrollUntilVisible(
      find.text('Dosis por toma'),
      200,
      scrollable: form,
    );
    expect(find.text('Dosis por toma'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Duración del tratamiento'),
      200,
      scrollable: form,
    );
    expect(find.text('Sin fecha de término'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.textContaining('Tomarás'),
      200,
      scrollable: form,
    );
    expect(
      find.textContaining('Tomarás 1 cáps. a las 09:00, todos los días'),
      findsOneWidget,
    );
  });

  testWidgets('settings list the routines with a pause switch', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final p = onboardedProfile.copyWith(
      occupation: Occupation.student,
      trains: true,
      trainingDays: [1, 3],
      classSchedule: const [
        WeeklySlot(
          weekday: 1,
          start: TimeOfDay(hour: 8, minute: 30),
          end: TimeOfDay(hour: 10, minute: 0),
          label: 'Cálculo',
        ),
      ],
      pausedRoutines: {RoutineKind.training},
    );
    await tester.pumpWidget(await appWith(profile: p));
    await tester.pumpAndSettle();
    GoRouter.of(tester.element(find.byType(Scaffold).first)).push('/settings');
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Rutinas diarias'),
      300,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.scrollUntilVisible(
      find.text('Gimnasio / entrenamiento'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    final gym = tester.widget<SwitchListTile>(
      find.widgetWithText(SwitchListTile, 'Gimnasio / entrenamiento'),
    );
    expect(gym.value, isFalse);
    final classes = tester.widget<SwitchListTile>(
      find.widgetWithText(SwitchListTile, 'Clases'),
    );
    expect(classes.value, isTrue);
  });
}
