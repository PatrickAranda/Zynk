import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zynk/core/widgets/floating_nav_bar.dart';

import 'helpers/app_harness.dart';

void main() {
  testWidgets('compact layout shows the floating nav bar', (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(await appWith(profile: onboardedProfile));
    await tester.pumpAndSettle();

    expect(find.byType(FloatingNavBar), findsOneWidget);
    expect(find.byType(NavigationRail), findsNothing);
    expect(find.textContaining('Ana'), findsOneWidget);

    await tester.tap(find.byTooltip('Tareas'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Tareas'), findsOneWidget);
  });

  testWidgets('wide layout shows a NavigationRail', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(await appWith(profile: onboardedProfile));
    await tester.pumpAndSettle();

    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.byType(FloatingNavBar), findsNothing);
  });
}
