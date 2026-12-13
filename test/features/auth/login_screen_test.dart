import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zynk/features/auth/presentation/login_screen.dart';

void main() {
  Future<void> pumpLogin(WidgetTester tester) async {
    await tester.pumpWidget(
      const ProviderScope(child: MaterialApp(home: LoginScreen())),
    );
  }

  testWidgets('offers email and Google, and no Microsoft', (tester) async {
    await pumpLogin(tester);

    expect(find.text('Correo electrónico'), findsOneWidget);
    expect(find.text('Continuar con Google'), findsOneWidget);
    expect(find.textContaining('Microsoft'), findsNothing);
  });

  testWidgets('sign-up asks to repeat the password and validates it', (
    tester,
  ) async {
    await pumpLogin(tester);

    await tester.tap(find.text('Crear cuenta').first);
    await tester.pumpAndSettle();
    expect(find.text('Repite la contraseña'), findsOneWidget);

    await tester.enterText(find.byType(TextField).at(0), 'me@example.com');
    await tester.enterText(find.byType(TextField).at(1), 'short');
    await tester.tap(find.widgetWithText(FilledButton, 'Crear cuenta'));
    await tester.pump();

    expect(find.textContaining('al menos 10'), findsOneWidget);
  });
}
