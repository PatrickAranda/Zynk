import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zynk/core/widgets/startup_intro.dart';

void main() {
  testWidgets('the launch animation plays once and gets out of the way', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: StartupIntro(child: Text('home'))),
    );
    expect(find.text('Sincroniza tu día con tu vida real'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.text('Sincroniza tu día con tu vida real'), findsNothing);
    expect(find.text('home'), findsOneWidget);
  });
}
