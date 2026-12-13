import 'package:material_ui/material_ui.dart';

import '../../../app/theme/module_colors.dart';
import '../../../core/widgets/module_placeholder.dart';
import '../../profile/presentation/widgets/profile_avatar_button.dart';

class SupplementsScreen extends StatelessWidget {
  const SupplementsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const ModulePlaceholder(
      actions: [
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 12),
          child: ProfileAvatarButton(),
        ),
      ],
      module: ZynkModule.supplements,
      title: 'Suplementos',
      icon: Icons.medication_outlined,
      description: 'Dosis, anclajes a tu rutina, ciclos, adherencia y stock.',
    );
  }
}
