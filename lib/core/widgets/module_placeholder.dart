import 'package:material_ui/material_ui.dart';

import '../../app/theme/module_colors.dart';
import 'entrance.dart';

/// Temporary screen body for modules that are not built yet.
class ModulePlaceholder extends StatelessWidget {
  const ModulePlaceholder({
    super.key,
    required this.module,
    required this.title,
    required this.icon,
    required this.description,
    this.actions = const [],
  });

  final ZynkModule module;
  final String title;
  final IconData icon;
  final String description;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final colors = context.moduleColor(module);
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: Text(title), actions: actions),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Entrance(
                  child: Container(
                    width: 88,
                    height: 88,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(28),
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          colors.container,
                          colors.accent.withValues(alpha: 0.35),
                        ],
                      ),
                    ),
                    child: Icon(icon, size: 40, color: colors.onContainer),
                  ),
                ),
                const SizedBox(height: 20),
                Entrance(
                  index: 1,
                  child: Text(title, style: textTheme.headlineSmall),
                ),
                const SizedBox(height: 8),
                Entrance(
                  index: 2,
                  child: Text(
                    description,
                    textAlign: TextAlign.center,
                    style: textTheme.bodyLarge?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Entrance(
                  index: 3,
                  child: Chip(
                    avatar: Icon(
                      Icons.construction,
                      size: 18,
                      color: colors.accent,
                    ),
                    label: const Text('En construcción'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
