import 'package:material_ui/material_ui.dart';

/// Form switch to make an item's reminders ring like an alarm (looping, over
/// the lock screen) instead of a plain notification.
class AlarmSwitch extends StatelessWidget {
  const AlarmSwitch({
    super.key,
    required this.value,
    required this.onChanged,
    this.enabled = true,
  });

  final bool value;
  final ValueChanged<bool> onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context) => SwitchListTile(
    contentPadding: EdgeInsets.zero,
    secondary: Icon(value ? Icons.alarm_on : Icons.alarm_off_outlined),
    title: const Text('Sonar como alarma'),
    subtitle: Text(
      value
          ? 'Suena en bucle hasta que respondas, también en silencio'
          : 'Solo una notificación con sonido',
    ),
    value: value && enabled,
    onChanged: enabled ? onChanged : null,
  );
}
