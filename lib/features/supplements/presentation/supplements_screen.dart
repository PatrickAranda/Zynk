import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/module_colors.dart';
import '../../../core/agenda/agenda_providers.dart';
import '../../../core/agenda/daily_agenda.dart';
import '../../../core/attachments/item_style.dart';
import '../../../core/utils/date_format.dart';
import '../../../core/widgets/adaptive_form.dart';
import '../../../core/widgets/entrance.dart';
import '../../../core/widgets/toast.dart';
import '../../profile/domain/user_profile.dart';
import '../../profile/presentation/profile_controller.dart';
import '../data/supplements_controller.dart';
import '../domain/supplement.dart';
import 'supplement_form.dart';

/// Share of scheduled doses taken over the last [days] days (0..1), or
/// null when nothing was scheduled.
double? adherence({
  required List<Supplement> supplements,
  required List<SupplementLog> logs,
  required UserProfile profile,
  required DateTime now,
  int days = 7,
}) {
  final taken = {
    for (final l in logs)
      if (l.status == DoseStatus.taken)
        '${l.supplementId}|${l.scheduledAt.toUtc().toIso8601String()}',
  };
  var scheduled = 0;
  var done = 0;
  for (var i = 0; i < days; i++) {
    final day = DateTime(now.year, now.month, now.day - i);
    for (final s in supplements) {
      for (final dose in s.dosesOn(day, profile)) {
        if (dose.isAfter(now)) continue;
        scheduled++;
        if (taken.contains('${s.id}|${dose.toUtc().toIso8601String()}')) done++;
      }
    }
  }
  return scheduled == 0 ? null : done / scheduled;
}

class SupplementsScreen extends ConsumerWidget {
  const SupplementsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final supplements = ref.watch(supplementsProvider);
    final logs = ref.watch(supplementLogsProvider);
    final profile = ref.watch(
      profileControllerProvider.select((s) => s.profile),
    );
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final doses = [
      for (final e in ref.watch(agendaForDayProvider(today)))
        if (e.kind == AgendaKind.supplement) e,
    ];
    final rate = adherence(
      supplements: supplements,
      logs: logs,
      profile: profile,
      now: now,
    );

    return ModuleScaffold(
      title: 'Suplementos',
      module: ZynkModule.supplements,
      addLabel: 'Agregar',
      onAdd: () => _add(context),
      body: supplements.isEmpty
          ? EmptyModule(
              module: ZynkModule.supplements,
              icon: Icons.medication_outlined,
              title: 'Suplementos y medicamentos',
              text: 'Registra dosis, horarios fijos o ligados a tu rutina (en ayunas, pre/post-entreno, antes de dormir), stock, nota, foto e icono.',
              actionLabel: 'Agregar el primero',
              onAction: () => _add(context),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 160),
              children: [
                Entrance(
                  child: _TodayDoses(doses: doses, rate: rate),
                ),
                for (final (title, items) in _groups(supplements, now))
                  if (items.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    SectionHeader(title: '$title (${items.length})'),
                    for (final (i, s) in items.indexed)
                      Entrance(
                        index: 1 + i,
                        child: _SupplementTile(
                          supplement: s,
                          profile: profile,
                          now: now,
                        ),
                      ),
                  ],
              ],
            ),
    );
  }

  /// Active supplements, active medication, then paused or finished ones.
  static List<(String, List<Supplement>)> _groups(
    List<Supplement> all,
    DateTime now,
  ) {
    bool off(Supplement s) => s.archived || s.endedBy(now);
    return [
      (
        'Suplementos',
        [
          for (final s in all)
            if (!off(s) && s.kind == SupplementKind.supplement) s,
        ],
      ),
      (
        'Medicamentos',
        [
          for (final s in all)
            if (!off(s) && s.kind == SupplementKind.medication) s,
        ],
      ),
      (
        'En pausa o terminados',
        [
          for (final s in all)
            if (off(s)) s,
        ],
      ),
    ];
  }

  Future<void> _add(BuildContext context) async {
    final kind = await showModalBottomSheet<SupplementKind>(
      context: context,
      useRootNavigator: true,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final k in SupplementKind.values)
              ListTile(
                leading: Icon(k.icon),
                title: Text(k.label),
                onTap: () => Navigator.pop(context, k),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (kind != null && context.mounted) {
      await showSupplementForm(context, kind: kind);
    }
  }
}

class _TodayDoses extends ConsumerWidget {
  const _TodayDoses({required this.doses, required this.rate});

  final List<AgendaEntry> doses;
  final double? rate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.moduleColor(ZynkModule.supplements);
    final theme = Theme.of(context);
    final taken = doses.where((d) => d.done).length;
    return Card(
      color: colors.container,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    doses.isEmpty
                        ? 'Hoy no te toca nada'
                        : 'Hoy: $taken de ${doses.length} tomas',
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: colors.onContainer,
                    ),
                  ),
                ),
                if (rate != null)
                  Tooltip(
                    message: 'Adherencia de los últimos 7 días',
                    child: Chip(
                      avatar: const Icon(Icons.insights, size: 18),
                      label: Text('${(rate! * 100).round()}% semana'),
                    ),
                  ),
              ],
            ),
            if (doses.isNotEmpty) ...[
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: taken / doses.length,
                  minHeight: 6,
                  color: colors.accent,
                ),
              ),
              for (final (period, items) in _byPeriod(doses))
                if (items.isNotEmpty) ...[
                  Padding(
                    padding: const EdgeInsets.only(top: 12, bottom: 2),
                    child: Text(
                      period,
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: colors.onContainer.withValues(alpha: 0.8),
                      ),
                    ),
                  ),
                  for (final d in items) _doseRow(context, ref, d, colors),
                ],
            ],
          ],
        ),
      ),
    );
  }

  static List<(String, List<AgendaEntry>)> _byPeriod(List<AgendaEntry> doses) {
    int hour(AgendaEntry d) => (d.doseAt ?? d.time)?.hour ?? 0;
    return [
      (
        'Mañana',
        [
          for (final d in doses)
            if (hour(d) < 12) d,
        ],
      ),
      (
        'Tarde',
        [
          for (final d in doses)
            if (hour(d) >= 12 && hour(d) < 19) d,
        ],
      ),
      (
        'Noche',
        [
          for (final d in doses)
            if (hour(d) >= 19) d,
        ],
      ),
    ];
  }

  Widget _doseRow(
    BuildContext context,
    WidgetRef ref,
    AgendaEntry d,
    ModuleColor colors,
  ) => CheckboxListTile(
    contentPadding: EdgeInsets.zero,
    controlAffinity: ListTileControlAffinity.leading,
    value: d.done,
    activeColor: colors.accent,
    title: Text(d.title),
    subtitle: Text('${d.timeLabel} · ${d.subtitle ?? ''}'),
    secondary: ItemBadge(
      look: d.look,
      fallbackIcon: d.supplement!.kind.icon,
      fallbackColor: colors.accent,
      size: 36,
      done: d.done,
    ),
    onChanged: (v) => ref.read(agendaActionsProvider).setDone(d, v ?? false),
  );
}

class _SupplementTile extends ConsumerWidget {
  const _SupplementTile({
    required this.supplement,
    required this.profile,
    required this.now,
  });

  final Supplement supplement;
  final UserProfile profile;
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = supplement;
    final colors = context.moduleColor(ZynkModule.supplements);
    final theme = Theme.of(context);
    final ended = s.endedBy(now);
    final off = s.archived || ended;
    final when = s.moment != null
        ? '${s.moment!.label} · ${EsDate.time(s.moment!.timeFor(profile))}'
        : s.timesFor(profile).map(EsDate.time).join(', ');
    final days = s.rule == ScheduleRule.weekdays
        ? s.activeDays.map((d) => EsDate.weekdayShort[d - 1]).join(' ')
        : s.rule.label;
    final daysLeft = s.stockDaysLeft(profile);
    final end = s.endsOn;

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => showSupplementForm(context, supplement: s),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 4, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ItemBadge(
                look: s.look,
                fallbackIcon: s.kind == SupplementKind.medication
                    ? s.kind.icon
                    : s.format.icon,
                fallbackColor: colors.accent,
                done: off,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            s.name,
                            style: theme.textTheme.titleMedium,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (s.archived) ...[
                          const SizedBox(width: 8),
                          const _Tag(text: 'En pausa'),
                        ] else if (ended) ...[
                          const SizedBox(width: 8),
                          const _Tag(text: 'Terminado'),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      s.doseLabel,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        color: colors.accent,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 12,
                      runSpacing: 4,
                      children: [
                        _Info(icon: Icons.schedule, text: when),
                        _Info(icon: Icons.event_repeat, text: days),
                        if (end != null && !ended)
                          _Info(
                            icon: Icons.flag_outlined,
                            text: 'Hasta el ${EsDate.short(end)}',
                          ),
                      ],
                    ),
                    if (s.stock != null) ...[
                      const SizedBox(height: 8),
                      _StockBar(
                        supplement: s,
                        daysLeft: daysLeft,
                        color: s.lowStock
                            ? theme.colorScheme.error
                            : colors.accent,
                      ),
                    ],
                    if (s.notes != null && s.notes!.trim().isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        s.notes!.trim(),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ],
                ),
              ),
              PopupMenuButton<String>(
                tooltip: 'Opciones',
                onSelected: (v) async {
                  final controller = ref.read(supplementsProvider.notifier);
                  switch (v) {
                    case 'pause':
                      await controller.put(s.copyWith(archived: !s.archived));
                      ref.toast.info(
                        s.archived
                            ? '${s.name} reactivado'
                            : '${s.name} en pausa',
                      );
                    case 'restock':
                      if (!context.mounted) return;
                      final amount = await _askRestock(context);
                      if (amount == null) return;
                      await controller.put(
                        s.copyWith(stock: (s.stock ?? 0) + amount),
                      );
                      ref.toast.success('Stock actualizado');
                  }
                },
                itemBuilder: (context) => [
                  PopupMenuItem(
                    value: 'pause',
                    child: Text(s.archived ? 'Reactivar' : 'Pausar'),
                  ),
                  const PopupMenuItem(
                    value: 'restock',
                    child: Text('Reponer stock'),
                  ),
                ],
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: s.lowStock
                      ? Icon(
                          Icons.warning_amber,
                          color: theme.colorScheme.error,
                        )
                      : const Icon(Icons.more_vert),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<double?> _askRestock(BuildContext context) {
    final controller = TextEditingController();
    return showDialog<double>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Reponer stock'),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(labelText: 'Cantidad que agregas'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(
              context,
              double.tryParse(controller.text.replaceAll(',', '.')),
            ),
            child: const Text('Agregar'),
          ),
        ],
      ),
    ).whenComplete(controller.dispose);
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(text, style: theme.textTheme.labelSmall),
    );
  }
}

class _Info extends StatelessWidget {
  const _Info({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = theme.colorScheme.onSurfaceVariant;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: 4),
        Text(text, style: theme.textTheme.bodySmall?.copyWith(color: color)),
      ],
    );
  }
}

/// Remaining stock with an estimate of how many days it lasts.
class _StockBar extends StatelessWidget {
  const _StockBar({
    required this.supplement,
    required this.daysLeft,
    required this.color,
  });

  final Supplement supplement;
  final int? daysLeft;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = supplement;
    final stock = s.stock!;
    // Full bar = 30 days of doses (or 30 units when it can't be estimated).
    final fill = daysLeft == null
        ? (stock / 30).clamp(0.0, 1.0)
        : (daysLeft! / 30).clamp(0.0, 1.0);
    final unit = s.unit?.trim().isNotEmpty == true
        ? s.unit!.trim()
        : s.format.defaultUnit;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: fill.toDouble(),
            minHeight: 5,
            color: color,
            backgroundColor: color.withValues(alpha: 0.15),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          [
            'Quedan ${Supplement.formatAmount(stock)} $unit',
            if (daysLeft != null)
              '~$daysLeft ${daysLeft == 1 ? 'día' : 'días'}',
            if (s.lowStock) 'reponer pronto',
          ].join(' · '),
          style: theme.textTheme.bodySmall?.copyWith(
            color: s.lowStock ? color : theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
