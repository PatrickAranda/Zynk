import 'package:material_ui/material_ui.dart';

import '../../../app/theme/module_colors.dart';
import '../../../core/widgets/module_placeholder.dart';
import '../../profile/presentation/widgets/profile_avatar_button.dart';

class TasksScreen extends StatelessWidget {
  const TasksScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const ModulePlaceholder(
      actions: [
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 12),
          child: ProfileAvatarButton(),
        ),
      ],
      module: ZynkModule.tasks,
      title: 'Tareas',
      icon: Icons.task_alt,
      description: 'Pendientes con prioridad, subtareas, recurrencia y reprogramación rápida.',
    );
  }
}
