import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/app_harness.dart';

void main() {
  testWidgets('adding a task shows a toast and lists it for today', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(await appWith(profile: onboardedProfile));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Tareas'));
    await tester.pumpAndSettle();

    expect(find.text('Sin tareas aún'), findsOneWidget);
    await tester.tap(find.text('Nueva tarea'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextField, '¿Qué tienes que hacer?'),
      'Comprar proteína',
    );
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    expect(find.text('Tarea creada'), findsOneWidget);
    expect(find.text('Comprar proteína'), findsOneWidget);

    // Toasts go away on their own.
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(find.text('Tarea creada'), findsNothing);
  });

  testWidgets('"Hoy" shows the checklist with quick add buttons', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(await appWith(profile: onboardedProfile));
    await tester.pumpAndSettle();

    expect(find.text('Checklist de hoy'), findsOneWidget);
    expect(find.text('Tarea'), findsOneWidget);
    expect(find.text('Evento'), findsOneWidget);
    expect(find.text('Suplemento'), findsOneWidget);
  });
}
