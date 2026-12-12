import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router/routes.dart';
import '../../../app/theme/module_colors.dart';
import '../../../core/widgets/module_placeholder.dart';

class TodayScreen extends StatelessWidget {
  const TodayScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ModulePlaceholder(
      module: ZynkModule.today,
      title: 'Hoy',
      icon: Icons.wb_sunny_outlined,
      description:
          'Tu resumen adaptativo del día: tareas, suplementos y eventos '
          'ordenados según tu perfil y la hora.',
      actions: [
        IconButton(
          tooltip: 'Perfil',
          icon: const Icon(Icons.person_outline),
          onPressed: () => context.push(Routes.profile),
        ),
      ],
    );
  }
}
