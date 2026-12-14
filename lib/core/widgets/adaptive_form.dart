import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/module_colors.dart';
import '../utils/date_format.dart';
import 'adaptive_shell.dart';
import 'entrance.dart';

/// Opens a form as a bottom sheet on phones and as a centered dialog on
/// wide windows (CLAUDE.md §5).
Future<T?> showAdaptiveForm<T>(
  BuildContext context, {
  required WidgetBuilder builder,
}) {
  final wide = MediaQuery.sizeOf(context).width >= Breakpoints.compact;
  if (wide) {
    return showDialog<T>(
      context: context,
      builder: (context) => Dialog(
        clipBehavior: Clip.antiAlias,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560, maxHeight: 760),
          child: builder(context),
        ),
      ),
    );
  }
  return showModalBottomSheet<T>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (context) =>
        FractionallySizedBox(heightFactor: 0.94, child: builder(context)),
  );
}

/// Layout of an add/edit form: title, scrolling fields and a save bar.
/// Ctrl+Enter saves and Esc closes on desktop.
class FormScaffold extends StatelessWidget {
  const FormScaffold({
    super.key,
    required this.title,
    required this.children,
    required this.onSave,
    this.saveLabel = 'Guardar',
    this.onDelete,
    this.saving = false,
  });

  final String title;
  final List<Widget> children;
  final VoidCallback? onSave;
  final String saveLabel;
  final VoidCallback? onDelete;
  final bool saving;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.enter, control: true): () =>
            onSave?.call(),
        const SingleActivator(LogicalKeyboardKey.escape): () =>
            Navigator.maybePop(context),
      },
      child: Focus(
        autofocus: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 8, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(title, style: theme.textTheme.titleLarge),
                  ),
                  if (onDelete != null)
                    IconButton(
                      tooltip: 'Eliminar',
                      icon: const Icon(Icons.delete_outline),
                      onPressed: onDelete,
                    ),
                  IconButton(
                    tooltip: 'Cerrar',
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.maybePop(context),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                children: [
                  for (final (i, w) in children.indexed)
                    Entrance(index: i ~/ 2, child: w),
                ],
              ),
            ),
            const Divider(height: 1),
            _KeyboardPadding(
              child: FilledButton.icon(
                onPressed: saving ? null : onSave,
                icon: saving
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.check),
                label: Text(saveLabel),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Pads the save bar above the keyboard. Kept as its own small widget so
/// only it rebuilds on each frame of the keyboard animation, not the whole
/// form (that made typing feel slow on Android).
class _KeyboardPadding extends StatelessWidget {
  const _KeyboardPadding({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(
      20,
      12,
      20,
      12 + MediaQuery.viewInsetsOf(context).bottom,
    ),
    child: child,
  );
}

/// Small label above a group of fields.
class FieldLabel extends StatelessWidget {
  const FieldLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 18, bottom: 8),
    child: Text(
      text,
      style: Theme.of(context).textTheme.labelLarge
          ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
    ),
  );
}

Future<TimeOfDay?> pickTime24(BuildContext context, TimeOfDay initial) =>
    showTimePicker(
      context: context,
      initialTime: initial,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );

Future<DateTime?> pickDay(BuildContext context, DateTime initial) {
  final now = DateTime.now();
  return showDatePicker(
    context: context,
    initialDate: initial,
    firstDate: DateTime(now.year - 2),
    lastDate: DateTime(now.year + 5),
  );
}

/// Outlined button showing a date; opens the date picker.
class DateButton extends StatelessWidget {
  const DateButton({
    super.key,
    required this.value,
    required this.onChanged,
    this.placeholder = 'Elegir fecha',
    this.icon = Icons.calendar_today_outlined,
  });

  final DateTime? value;
  final ValueChanged<DateTime> onChanged;
  final String placeholder;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final v = value;
    return OutlinedButton.icon(
      onPressed: () async {
        final picked = await pickDay(context, v ?? DateTime.now());
        if (picked != null) onChanged(picked);
      },
      icon: Icon(icon),
      label: Text(
        v == null ? placeholder : EsDate.relativeDay(v, DateTime.now()),
      ),
    );
  }
}

/// Outlined button showing a time; opens the 24 h time picker.
class TimeButton extends StatelessWidget {
  const TimeButton({
    super.key,
    required this.value,
    required this.onChanged,
    this.placeholder = 'Hora',
  });

  final TimeOfDay? value;
  final ValueChanged<TimeOfDay> onChanged;
  final String placeholder;

  @override
  Widget build(BuildContext context) {
    final v = value;
    return OutlinedButton.icon(
      onPressed: () async {
        final picked = await pickTime24(
          context,
          v ?? const TimeOfDay(hour: 9, minute: 0),
        );
        if (picked != null) onChanged(picked);
      },
      icon: const Icon(Icons.schedule),
      label: Text(v == null ? placeholder : EsDate.time(v)),
    );
  }
}

/// Body for a module list with nothing in it yet.
class EmptyModule extends StatelessWidget {
  const EmptyModule({
    super.key,
    required this.module,
    required this.icon,
    required this.title,
    required this.text,
    required this.actionLabel,
    required this.onAction,
  });

  final ZynkModule module;
  final IconData icon;
  final String title;
  final String text;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final colors = context.moduleColor(module);
    final theme = Theme.of(context);
    return Center(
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
                    color: colors.container,
                  ),
                  child: Icon(icon, size: 40, color: colors.onContainer),
                ),
              ),
              const SizedBox(height: 20),
              Entrance(
                index: 1,
                child: Text(title, style: theme.textTheme.headlineSmall),
              ),
              const SizedBox(height: 8),
              Entrance(
                index: 2,
                child: Text(
                  text,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Entrance(
                index: 3,
                child: FilledButton.icon(
                  onPressed: onAction,
                  icon: const Icon(Icons.add),
                  label: Text(actionLabel),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Scaffold for a module screen: app bar, "Agregar" button (FAB on phones,
/// app-bar button on desktop) and Ctrl+N to add.
class ModuleScaffold extends StatelessWidget {
  const ModuleScaffold({
    super.key,
    required this.title,
    required this.module,
    required this.addLabel,
    required this.onAdd,
    required this.body,
    this.actions = const [],
    this.bottom,
  });

  final String title;
  final ZynkModule module;
  final String addLabel;
  final VoidCallback onAdd;
  final Widget body;
  final List<Widget> actions;
  final PreferredSizeWidget? bottom;

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < Breakpoints.compact;
    final colors = context.moduleColor(module);
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyN, control: true): onAdd,
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          appBar: AppBar(
            title: Text(title),
            bottom: bottom,
            actions: [
              ...actions,
              if (!compact)
                Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: Tooltip(
                    message: 'Ctrl + N',
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: colors.accent,
                        foregroundColor: colors.onAccent,
                      ),
                      onPressed: onAdd,
                      icon: const Icon(Icons.add),
                      label: Text(addLabel),
                    ),
                  ),
                ),
            ],
          ),
          floatingActionButton: compact
              ? Padding(
                  // Clear the floating navigation bar.
                  padding: const EdgeInsets.only(bottom: 84),
                  child: FloatingActionButton.extended(
                    heroTag: title,
                    backgroundColor: colors.container,
                    foregroundColor: colors.onContainer,
                    onPressed: onAdd,
                    icon: const Icon(Icons.add),
                    label: Text(addLabel),
                  ),
                )
              : null,
          body: body,
        ),
      ),
    );
  }
}
