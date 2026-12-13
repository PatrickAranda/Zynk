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
                const SizedBox(height: 8),
                const SectionHeader(title: 'Tus suplementos y medicamentos'),
                for (final (i, s) in supplements.indexed)
                  Entrance(
                    index: 1 + i,
                    child: _SupplementTile(supplement: s, profile: profile),
                  ),
              ],
            ),
    );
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
              const SizedBox(height: 8),
              for (final d in doses)
                CheckboxListTile(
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
                  onChanged: (v) =>
                      ref.read(agendaActionsProvider).setDone(d, v ?? false),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SupplementTile extends ConsumerWidget {
  const _SupplementTile({required this.supplement, required this.profile});

  final Supplement supplement;
  final UserProfile profile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = supplement;
    final colors = context.moduleColor(ZynkModule.supplements);
    final theme = Theme.of(context);
    final schedule = [
      s.doseLabel,
      if (s.moment != null)
        s.moment!.label
      else
        s.timesFor(profile).map(EsDate.time).join(', '),
      s.rule == ScheduleRule.weekdays
          ? s.activeDays.map((d) => EsDate.weekdayShort[d - 1]).join(' ')
          : s.rule.label,
    ].join(' · ');
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: ListTile(
        onTap: () => showSupplementForm(context, supplement: s),
        leading: ItemBadge(
          look: s.look,
          fallbackIcon: s.kind.icon,
          fallbackColor: colors.accent,
          done: s.archived,
        ),
        title: Text(s.name),
        subtitle: Text(
          [
            if (s.kind == SupplementKind.medication) 'Medicamento',
            schedule,
            if (s.stock != null)
              'Quedan ${s.stock! == s.stock!.roundToDouble() ? s.stock!.toInt() : s.stock}',
          ].join(' · '),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: PopupMenuButton<String>(
          tooltip: 'Opciones',
          onSelected: (v) async {
            final controller = ref.read(supplementsProvider.notifier);
            switch (v) {
              case 'pause':
                await controller.put(s.copyWith(archived: !s.archived));
                ref.toast.info(
                  s.archived ? '${s.name} reactivado' : '${s.name} en pausa',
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
            const PopupMenuItem(value: 'restock', child: Text('Reponer stock')),
          ],
          child: s.lowStock
              ? Icon(Icons.warning_amber, color: theme.colorScheme.error)
              : const Icon(Icons.more_vert),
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
