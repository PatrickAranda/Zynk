import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/app_harness.dart';

void main() {
  testWidgets('a new user goes through the welcome form to "Hoy"', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(await appWith());
    await tester.pumpAndSettle();

    // Redirected to the form; the name is required.
    expect(find.text('Nombre completo'), findsOneWidget);
    final continueButton = find.widgetWithText(FilledButton, 'Continuar');
    expect(tester.widget<FilledButton>(continueButton).onPressed, isNull);

    await tester.enterText(find.byType(TextField), 'Patrick Rodríguez');
    await tester.pumpAndSettle();
    await tester.tap(continueButton);
    await tester.pumpAndSettle();

    // Week: occupation is required.
    expect(find.text('¿Cómo es tu semana?'), findsOneWidget);
    await tester.tap(find.text('Estudiante'));
    await tester.pumpAndSettle();

    // Click through the remaining steps.
    for (var i = 0; i < 6; i++) {
      await tester.tap(find.widgetWithText(FilledButton, 'Continuar'));
      await tester.pumpAndSettle();
    }
    expect(find.text('Todo listo, Patrick'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Empezar'));
    await tester.pumpAndSettle();

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.textContaining('Patrick'), findsWidgets);
  });
}
