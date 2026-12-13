import 'package:material_ui/material_ui.dart';

import '../../../app/theme/module_colors.dart';
import '../../../core/widgets/module_placeholder.dart';

class SupplementsScreen extends StatelessWidget {
  const SupplementsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const ModulePlaceholder(
      module: ZynkModule.supplements,
      title: 'Suplementos',
      icon: Icons.medication_outlined,
      description: 'Dosis, anclajes a tu rutina, ciclos, adherencia y stock.',
    );
  }
}
