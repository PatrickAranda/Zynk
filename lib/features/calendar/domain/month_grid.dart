import 'package:material_ui/material_ui.dart';

/// Date math for a Monday-first month grid of 6 weeks (42 days), the same
/// shape every month so the layout doesn't jump while browsing.
abstract final class MonthGrid {
  static const weeks = 6;
  static const days = weeks * 7;

  static DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  static DateTime firstOfMonth(DateTime d) => DateTime(d.year, d.month);

  /// [month] shifted by [delta] months (day is reset to 1).
  static DateTime addMonths(DateTime month, int delta) =>
      DateTime(month.year, month.month + delta);

  /// Monday on or before the 1st of [month].
  static DateTime gridStart(DateTime month) {
    final first = firstOfMonth(month);
    return DateTime(first.year, first.month, first.day - (first.weekday - 1));
  }

  /// The 42 days shown for [month].
  static List<DateTime> gridDays(DateTime month) {
    final start = gridStart(month);
    return [
      for (var i = 0; i < days; i++)
        DateTime(start.year, start.month, start.day + i),
    ];
  }

  /// Whole grid range, end exclusive: what to load for [month].
  static DateTimeRange gridRange(DateTime month) {
    final start = gridStart(month);
    return DateTimeRange(
      start: start,
      end: DateTime(start.year, start.month, start.day + days),
    );
  }

  static bool sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}
