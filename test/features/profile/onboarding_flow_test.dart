import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zynk/core/widgets/floating_nav_bar.dart';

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

    await tester.enterText(
      find.widgetWithText(TextField, 'Nombre completo'),
      'Patrick Rodríguez',
    );
    // Birthday is typed as digits; slashes are added automatically.
    await tester.enterText(
      find.widgetWithText(TextField, 'Fecha de nacimiento'),
      '30041998',
    );
    await tester.pumpAndSettle();
    expect(find.text('30/04/1998'), findsOneWidget);
    expect(find.textContaining('años'), findsOneWidget);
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

    expect(find.byType(FloatingNavBar), findsOneWidget);
    expect(find.textContaining('Patrick'), findsWidgets);
  });
}
