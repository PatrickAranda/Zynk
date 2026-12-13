import 'package:material_ui/material_ui.dart';

import '../../../app/theme/module_colors.dart';
import '../../../core/widgets/module_placeholder.dart';
import '../../profile/presentation/widgets/profile_avatar_button.dart';

class EventsScreen extends StatelessWidget {
  const EventsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const ModulePlaceholder(
      actions: [
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 12),
          child: ProfileAvatarButton(),
        ),
      ],
      module: ZynkModule.events,
      title: 'Eventos',
      icon: Icons.event_outlined,
      description:
          'Citas e hitos con recordatorios escalonados y cuenta regresiva.',
    );
  }
}
