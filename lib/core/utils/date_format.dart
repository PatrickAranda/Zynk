import 'package:material_ui/material_ui.dart';

/// Small Spanish date/time formatters (no `intl` dependency needed).
abstract final class EsDate {
  static const months = [
    'enero',
    'febrero',
    'marzo',
    'abril',
    'mayo',
    'junio',
    'julio',
    'agosto',
    'septiembre',
    'octubre',
    'noviembre',
    'diciembre',
  ];

  static const weekdays = [
    'lunes',
    'martes',
    'miércoles',
    'jueves',
    'viernes',
    'sábado',
    'domingo',
  ];

  /// One-letter weekday labels, Monday first (ISO 1..7).
  static const weekdayInitials = ['L', 'M', 'X', 'J', 'V', 'S', 'D'];

  static String _cap(String s) => s[0].toUpperCase() + s.substring(1);

  /// "13 de diciembre de 2026"
  static String long(DateTime d) =>
      '${d.day} de ${months[d.month - 1]} de ${d.year}';

  /// "Domingo, 13 de diciembre"
  static String weekdayLong(DateTime d) =>
      '${_cap(weekdays[d.weekday - 1])}, ${d.day} de ${months[d.month - 1]}';

  /// "dom 13 dic"
  static String short(DateTime d) =>
      '${weekdays[d.weekday - 1].substring(0, 3)} ${d.day} '
      '${months[d.month - 1].substring(0, 3)}';

  /// "07:05"
  static String time(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  static String clock(DateTime d) => time(TimeOfDay.fromDateTime(d));

  /// "Hoy", "Mañana" or [weekdayLong].
  static String relativeDay(DateTime d, DateTime now) {
    final day = DateTime(d.year, d.month, d.day);
    final today = DateTime(now.year, now.month, now.day);
    final diff = day.difference(today).inDays;
    if (diff == 0) return 'Hoy';
    if (diff == 1) return 'Mañana';
    return weekdayLong(d);
  }
}
