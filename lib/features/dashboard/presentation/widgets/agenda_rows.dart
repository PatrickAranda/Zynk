import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/module_colors.dart';
import '../../../../core/agenda/agenda_providers.dart';
import '../../../../core/agenda/daily_agenda.dart';
import '../../../../core/attachments/item_style.dart';
import '../../../../core/utils/date_format.dart';
import '../../../../core/widgets/adaptive_form.dart';
import '../../../attendance/data/attendance_controller.dart';
import '../../../attendance/domain/attendance.dart';
import '../../../events/presentation/events_screen.dart';
import '../../../profile/domain/routine.dart';
import '../../../profile/presentation/profile_controller.dart';

/// One agenda line: a checkbox for tasks, doses and evaluations, and
/// "asistí / no asistí" buttons for classes and training.
class AgendaCheckRow extends ConsumerWidget {
  const AgendaCheckRow({super.key, required this.entry});

  final AgendaEntry entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final e = entry;
    final module = switch (e.kind) {
      AgendaKind.task => ZynkModule.tasks,
      AgendaKind.supplement => ZynkModule.supplements,
      AgendaKind.event || AgendaKind.evaluation => ZynkModule.events,
      _ => ZynkModule.today,
    };
    final color = context.moduleColor(module).accent;
    final attendable = e.attendanceKind != null;
    final struck = e.done && e.checkable;
    final time = e.time == null ? null : EsDate.clock(e.time!);

    return ListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      onTap: e.checkable
          ? () => ref.read(agendaActionsProvider).setDone(e, !e.done)
          : switch (e.kind) {
              AgendaKind.event => () => showAdaptiveForm<void>(
                context,
                builder: (_) => EventDetail(eventId: e.event!.id),
              ),
              _ => null,
            },
      leading: e.checkable
          ? Checkbox(
              value: e.done,
              shape: const CircleBorder(),
              activeColor: color,
              onChanged: (v) =>
                  ref.read(agendaActionsProvider).setDone(e, v ?? false),
            )
          : Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: ItemBadge(
                look: e.look,
                fallbackIcon: e.fallbackIcon,
                fallbackColor: color,
                size: 32,
                done: e.attendance == true,
              ),
            ),
      title: Row(
        children: [
          if (e.kind == AgendaKind.evaluation) ...[
            Icon(
              e.fallbackIcon,
              size: 18,
              color: e.done ? theme.colorScheme.onSurfaceVariant : color,
            ),
            const SizedBox(width: 6),
          ],
          Expanded(
            child: Text(
              e.title,
              style: theme.textTheme.bodyLarge?.copyWith(
                decoration: struck ? TextDecoration.lineThrough : null,
                color: e.done ? theme.colorScheme.onSurfaceVariant : null,
              ),
            ),
          ),
        ],
      ),
      subtitle: e.subtitle == null || e.subtitle!.isEmpty
          ? null
          : Text(
              e.subtitle!,
              style: TextStyle(
                color: e.overdue ? theme.colorScheme.error : null,
              ),
            ),
      trailing: attendable
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (time != null)
                  Text(
                    time,
                    style: theme.textTheme.labelLarge?.copyWith(color: color),
                  ),
                const SizedBox(width: 4),
                AttendanceToggle(
                  value: e.attendance,
                  onChanged: (v) =>
                      ref.read(agendaActionsProvider).setAttendance(e, v),
                ),
              ],
            )
          : Text(
              time ?? '',
              style: theme.textTheme.labelLarge?.copyWith(color: color),
            ),
    );
  }
}

/// Two small buttons: "asistí" and "no asistí". Tapping the selected one
/// again clears the mark.
class AttendanceToggle extends StatelessWidget {
  const AttendanceToggle({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final bool? value;
  final ValueChanged<bool?> onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final good = context.moduleColor(ZynkModule.supplements).accent;

    Widget button({
      required bool target,
      required IconData icon,
      required IconData selectedIcon,
      required Color selectedColor,
      required String tooltip,
    }) {
      final selected = value == target;
      return IconButton(
        tooltip: tooltip,
        visualDensity: VisualDensity.compact,
        isSelected: selected,
        icon: Icon(icon, color: scheme.onSurfaceVariant),
        selectedIcon: Icon(selectedIcon, color: selectedColor),
        onPressed: () => onChanged(selected ? null : target),
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        button(
          target: true,
          icon: Icons.check_circle_outline,
          selectedIcon: Icons.check_circle,
          selectedColor: good,
          tooltip: value == true ? 'Quitar marca' : 'Asistí',
        ),
        button(
          target: false,
          icon: Icons.cancel_outlined,
          selectedIcon: Icons.cancel,
          selectedColor: scheme.error,
          tooltip: value == false ? 'Quitar marca' : 'No asistí',
        ),
      ],
    );
  }
}

/// Current class and gym streaks, shown on the checklist.
class StreakChips extends ConsumerWidget {
  const StreakChips({super.key, this.alwaysShow = false});

  /// Show a chip even at 0 (Studies screen).
  final bool alwaysShow;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(
      profileControllerProvider.select((s) => s.profile),
    );
    final kinds = [
      if (profile.studies &&
          profile.classSchedule.isNotEmpty &&
          !profile.isPaused(RoutineKind.classes))
        AttendanceKind.classSlot,
      if (profile.trains &&
          profile.trainingDays.isNotEmpty &&
          !profile.isPaused(RoutineKind.training))
        AttendanceKind.training,
    ];
    final chips = [
      for (final k in kinds)
        if (ref.watch(attendanceStatsProvider(k)) case final stats
            when alwaysShow || stats.streak > 0 || stats.marked > 0)
          _StreakChip(kind: k, stats: stats),
    ];
    if (chips.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 4),
      child: Wrap(spacing: 8, runSpacing: 8, children: chips),
    );
  }
}

class _StreakChip extends StatelessWidget {
  const _StreakChip({required this.kind, required this.stats});

  final AttendanceKind kind;
  final AttendanceStats stats;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.moduleColor(ZynkModule.events);
    final hot = stats.streak > 0;
    final rate = stats.rate;
    final label = kind == AttendanceKind.classSlot ? 'Clases' : 'Gimnasio';
    return Tooltip(
      message: rate == null
          ? 'Marca si asististe para empezar tu racha'
          : 'Asistencia de los últimos 30 días: ${(rate * 100).round()}%',
      child: Container(
        padding: const EdgeInsets.fromLTRB(8, 6, 12, 6),
        decoration: BoxDecoration(
          color: hot
              ? colors.container
              : theme.colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              hot ? Icons.local_fire_department : kind.icon,
              size: 18,
              color: hot ? colors.accent : theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: 6),
            Text(
              hot
                  ? '$label: ${stats.streak} seguid${kind == AttendanceKind.classSlot ? 'as' : 'os'}'
                  : '$label: sin racha',
              style: theme.textTheme.labelLarge?.copyWith(
                color: hot ? colors.onContainer : null,
              ),
            ),
            if (rate != null) ...[
              const SizedBox(width: 6),
              Text(
                '· ${(rate * 100).round()}%',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: hot
                      ? colors.onContainer.withValues(alpha: 0.8)
                      : theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
