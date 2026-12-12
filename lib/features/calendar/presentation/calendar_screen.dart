import 'package:material_ui/material_ui.dart';

import '../../../app/theme/module_colors.dart';
import '../../../core/widgets/module_placeholder.dart';

class CalendarScreen extends StatelessWidget {
  const CalendarScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const ModulePlaceholder(
      module: ZynkModule.calendar,
      title: 'Calendario',
      icon: Icons.calendar_month_outlined,
      description: 'Vistas de día, semana y mes con bloques de tiempo y capas filtrables.',
    );
  }
}
