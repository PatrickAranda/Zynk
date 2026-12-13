import 'package:material_ui/material_ui.dart';

import '../../../../core/utils/date_format.dart';

/// Large selectable card used for single and multiple choice questions.
class ChoiceCard extends StatelessWidget {
  const ChoiceCard({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    required this.selected,
    required this.onTap,
    this.multi = false,
    this.showMark = true,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final bool selected;
  final VoidCallback onTap;

  /// Shows a checkbox-style mark instead of a radio mark.
  final bool multi;

  /// Whether to show the radio/checkbox mark at the end.
  final bool showMark;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Semantics(
      selected: selected,
      button: true,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        decoration: BoxDecoration(
          color: selected
              ? scheme.primaryContainer
              : scheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected ? scheme.primary : scheme.outlineVariant,
            width: selected ? 2 : 1,
          ),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: selected
                          ? scheme.primary
                          : scheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      icon,
                      color: selected
                          ? scheme.onPrimary
                          : scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title, style: theme.textTheme.titleSmall),
                        if (subtitle != null)
                          Text(
                            subtitle!,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (showMark)
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 180),
                      transitionBuilder: (child, a) =>
                          ScaleTransition(scale: a, child: child),
                      child: Icon(
                        key: ValueKey(selected),
                        selected
                            ? (multi
                                  ? Icons.check_box
                                  : Icons.radio_button_checked)
                            : (multi
                                  ? Icons.check_box_outline_blank
                                  : Icons.radio_button_unchecked),
                        color: selected ? scheme.primary : scheme.outline,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Seven round toggles (L M X J V S D) for ISO weekdays 1..7.
class WeekdaySelector extends StatelessWidget {
  const WeekdaySelector({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  final List<int> selected;
  final ValueChanged<List<int>> onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (var day = 1; day <= 7; day++)
          Semantics(
            selected: selected.contains(day),
            label: EsDate.weekdays[day - 1],
            child: InkResponse(
              onTap: () {
                final next = [...selected];
                next.contains(day) ? next.remove(day) : next.add(day);
                onChanged(next..sort());
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: selected.contains(day)
                      ? scheme.primary
                      : scheme.surfaceContainerHighest,
                ),
                child: Text(
                  EsDate.weekdayInitials[day - 1],
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: selected.contains(day)
                        ? scheme.onPrimary
                        : scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// A tile that opens the time picker.
class TimeTile extends StatelessWidget {
  const TimeTile({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String label;
  final TimeOfDay value;
  final ValueChanged<TimeOfDay> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: ListTile(
        leading: Icon(icon),
        title: Text(label),
        trailing: Text(
          EsDate.time(value),
          style: theme.textTheme.titleLarge?.copyWith(
            color: theme.colorScheme.primary,
          ),
        ),
        onTap: () async {
          final picked = await showTimePicker(
            context: context,
            initialTime: value,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(alwaysUse24HourFormat: true),
              child: child!,
            ),
          );
          if (picked != null) onChanged(picked);
        },
      ),
    );
  }
}

/// Yes / no pair of [ChoiceCard]s.
class YesNoQuestion extends StatelessWidget {
  const YesNoQuestion({
    super.key,
    required this.value,
    required this.onChanged,
    required this.yesIcon,
    required this.yesLabel,
    required this.noLabel,
    this.noIcon = Icons.do_not_disturb_on_outlined,
  });

  final bool value;
  final ValueChanged<bool> onChanged;
  final IconData yesIcon;
  final String yesLabel;
  final IconData noIcon;
  final String noLabel;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: ChoiceCard(
            icon: yesIcon,
            title: yesLabel,
            showMark: false,
            selected: value,
            onTap: () => onChanged(true),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: ChoiceCard(
            icon: noIcon,
            title: noLabel,
            showMark: false,
            selected: !value,
            onTap: () => onChanged(false),
          ),
        ),
      ],
    );
  }
}

/// Animated show/hide for follow-up questions.
class Reveal extends StatelessWidget {
  const Reveal({super.key, required this.visible, required this.child});

  final bool visible;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedSize(
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 220),
        opacity: visible ? 1 : 0,
        child: visible ? child : const SizedBox(width: double.infinity),
      ),
    );
  }
}
