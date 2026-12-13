import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/module_colors.dart';
import '../../../core/attachments/attachment_fields.dart';
import '../../../core/attachments/item_style.dart';
import '../../../core/utils/date_format.dart';
import '../../../core/utils/value_notifier_provider.dart';
import '../../../core/widgets/adaptive_form.dart';
import '../../../core/widgets/toast.dart';
import '../data/events_controller.dart';
import '../domain/planned_event.dart';
import 'event_form.dart';

final _showPastProvider = valueProvider<bool>(false);

/// "en 3 días", "mañana", "hoy", "hace 2 días".
String countdownLabel(DateTime start, DateTime now) {
  final a = DateTime(now.year, now.month, now.day);
  final b = DateTime(start.year, start.month, start.day);
  final days = b.difference(a).inDays;
  if (days == 0) return 'hoy';
  if (days == 1) return 'mañana';
  if (days > 1) return 'en $days días';
  if (days == -1) return 'ayer';
  return 'hace ${-days} días';
}

class EventsScreen extends ConsumerWidget {
  const EventsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final events = ref.watch(eventsProvider);
    final showPast = ref.watch(_showPastProvider);
    final now = DateTime.now();
    final visible = [
      for (final e in events)
        if (showPast
            ? e.effectiveEnd.isBefore(now)
            : !e.effectiveEnd.isBefore(now))
          e,
    ];
    if (showPast) visible.sort((a, b) => b.start.compareTo(a.start));

    return ModuleScaffold(
      title: 'Eventos',
      module: ZynkModule.events,
      addLabel: 'Nuevo evento',
      onAdd: () => showEventForm(context),
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(56),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: false, label: Text('Próximos')),
              ButtonSegment(value: true, label: Text('Pasados')),
            ],
            selected: {showPast},
            showSelectedIcon: false,
            onSelectionChanged: (s) =>
                ref.read(_showPastProvider.notifier).set(s.first),
          ),
        ),
      ),
      body: events.isEmpty
          ? EmptyModule(
              module: ZynkModule.events,
              icon: Icons.event,
              title: 'Sin eventos aún',
              text: 'Guarda citas, cumpleaños, exámenes y viajes con recordatorios escalonados, checklist, nota, foto e icono.',
              actionLabel: 'Crear un evento',
              onAction: () => showEventForm(context),
            )
          : visible.isEmpty
          ? Center(
              child: Text(
                showPast
                    ? 'Aún no hay eventos pasados.'
                    : 'No tienes eventos próximos.',
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 160),
              itemCount: visible.length,
              itemBuilder: (context, i) {
                final e = visible[i];
                final newDay =
                    i == 0 || !_sameDay(visible[i - 1].start, e.start);
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (newDay)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(8, 16, 8, 4),
                        child: Text(
                          EsDate.relativeDay(e.start, now),
                          style: Theme.of(context).textTheme.labelLarge,
                        ),
                      ),
                    EventTile(event: e),
                  ],
                );
              },
            ),
    );
  }
}

bool _sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

class EventTile extends StatelessWidget {
  const EventTile({super.key, required this.event});

  final PlannedEvent event;

  @override
  Widget build(BuildContext context) {
    final colors = context.moduleColor(ZynkModule.events);
    final now = DateTime.now();
    final pending = event.checklist.where((c) => !c.done).length;
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: ListTile(
        onTap: () => showAdaptiveForm<void>(
          context,
          builder: (_) => EventDetail(eventId: event.id),
        ),
        leading: ItemBadge(
          look: event.look,
          fallbackIcon: event.kind?.icon ?? Icons.event,
          fallbackColor: colors.accent,
        ),
        title: Text(event.title),
        subtitle: Text(
          [
            event.allDay
                ? 'Todo el día'
                : '${EsDate.clock(event.start)} – ${EsDate.clock(event.effectiveEnd)}',
            if (event.location != null) event.location!,
            if (pending > 0) '$pending por preparar',
          ].join(' · '),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: event.countdown
            ? Chip(
                visualDensity: VisualDensity.compact,
                backgroundColor: colors.container,
                label: Text(countdownLabel(event.start, now)),
              )
            : event.look.photoPath != null
            ? const Icon(Icons.photo_outlined, size: 18)
            : null,
      ),
    );
  }
}

/// Everything about one event, with its checklist tickable.
class EventDetail extends ConsumerWidget {
  const EventDetail({super.key, required this.eventId});

  final String eventId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(eventsProvider);
    final event = ref.read(eventsProvider.notifier).byId(eventId);
    if (event == null) {
      return const Center(child: Text('Este evento ya no existe.'));
    }
    final theme = Theme.of(context);
    final colors = context.moduleColor(ZynkModule.events);
    final now = DateTime.now();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 8, 0),
          child: Row(
            children: [
              ItemBadge(
                look: event.look,
                fallbackIcon: event.kind?.icon ?? Icons.event,
                fallbackColor: colors.accent,
                size: 52,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Text(event.title, style: theme.textTheme.titleLarge),
              ),
              IconButton(
                tooltip: 'Editar',
                icon: const Icon(Icons.edit_outlined),
                onPressed: () {
                  Navigator.pop(context);
                  showEventForm(context, event: event);
                },
              ),
              IconButton(
                tooltip: 'Cerrar',
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  Chip(
                    avatar: const Icon(Icons.event, size: 18),
                    label: Text(
                      event.allDay
                          ? '${EsDate.weekdayLong(event.start)} · todo el día'
                          : '${EsDate.weekdayLong(event.start)} · ${EsDate.clock(event.start)}',
                    ),
                  ),
                  Chip(
                    avatar: const Icon(Icons.hourglass_bottom, size: 18),
                    label: Text(countdownLabel(event.start, now)),
                  ),
                  if (event.kind != null)
                    Chip(
                      avatar: Icon(event.kind!.icon, size: 18),
                      label: Text(event.kind!.label),
                    ),
                  if (event.location != null)
                    Chip(
                      avatar: const Icon(Icons.place_outlined, size: 18),
                      label: Text(event.location!),
                    ),
                  for (final r in event.reminders)
                    Chip(
                      avatar: const Icon(Icons.notifications_none, size: 18),
                      label: Text(eventReminderOptions[r] ?? '$r min antes'),
                    ),
                ],
              ),
              if (event.checklist.isNotEmpty) ...[
                const FieldLabel('Checklist'),
                for (final (i, c) in event.checklist.indexed)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    value: c.done,
                    title: Text(c.title),
                    onChanged: (v) async {
                      await ref
                          .read(eventsProvider.notifier)
                          .toggleChecklist(event, i);
                      if (v == true) ref.toast.success('“${c.title}” listo');
                    },
                  ),
              ],
              if (event.notes != null) ...[
                const FieldLabel('Nota'),
                SelectableText(event.notes!, style: theme.textTheme.bodyLarge),
              ],
              if (event.look.photoPath != null) ...[
                const FieldLabel('Foto'),
                ItemPhoto(path: event.look.photoPath!, height: 240),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
