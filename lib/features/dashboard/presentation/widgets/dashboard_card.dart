import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/module_colors.dart';
import '../../../../core/utils/date_format.dart';
import '../../../../core/widgets/entrance.dart';
import '../../../calendar/domain/external_event.dart';

/// Dashboard tile tinted with its module color.
class DashboardCard extends StatelessWidget {
  const DashboardCard({
    super.key,
    required this.module,
    required this.icon,
    required this.title,
    required this.child,
    this.badge,
    this.onTap,
  });

  final ZynkModule module;
  final IconData icon;
  final String title;
  final String? badge;
  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.moduleColor(module);
    final theme = Theme.of(context);
    return PressableCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: colors.container,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, size: 20, color: colors.onContainer),
              ),
              const SizedBox(width: 12),
              Expanded(child: Text(title, style: theme.textTheme.titleMedium)),
              if (badge != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: colors.accent,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    badge!,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: colors.onAccent,
                    ),
                  ),
                ),
              if (onTap != null)
                Icon(Icons.chevron_right, color: theme.colorScheme.outline),
            ],
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

/// Muted message (and optional action) for an empty dashboard card.
class DashboardEmpty extends StatelessWidget {
  const DashboardEmpty({
    super.key,
    required this.text,
    this.action,
    this.onAction,
  });

  final String text;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          text,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        if (action != null) ...[
          const SizedBox(height: 10),
          FilledButton.tonal(onPressed: onAction, child: Text(action!)),
        ],
      ],
    );
  }
}

/// One outside event: time column, color bar, title and calendar.
class EventRow extends StatelessWidget {
  const EventRow({super.key, required this.event});

  final ExternalEvent event;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color =
        event.color ?? context.moduleColor(ZynkModule.calendar).accent;
    final subtitle = [
      if (event.location != null) event.location!,
      if (event.calendarName != null) event.calendarName!,
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 52,
            child: Text(
              event.allDay ? 'Todo el día' : EsDate.clock(event.start),
              style: theme.textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Container(
            width: 4,
            height: 36,
            margin: const EdgeInsets.only(right: 12),
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  event.title,
                  style: theme.textTheme.bodyLarge,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (subtitle.isNotEmpty)
                  Text(
                    subtitle,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
