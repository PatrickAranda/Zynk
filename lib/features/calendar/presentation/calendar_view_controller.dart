import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/month_grid.dart';

/// Which month the calendar shows and which day is selected.
@immutable
class CalendarViewState {
  const CalendarViewState({required this.month, required this.selected});

  /// First day of the visible month.
  final DateTime month;

  /// Selected day (date only).
  final DateTime selected;

  @override
  bool operator ==(Object other) =>
      other is CalendarViewState &&
      other.month == month &&
      other.selected == selected;

  @override
  int get hashCode => Object.hash(month, selected);
}

class CalendarViewController extends Notifier<CalendarViewState> {
  /// Overridable clock for tests.
  DateTime Function() now = DateTime.now;

  @override
  CalendarViewState build() {
    final today = MonthGrid.dateOnly(now());
    return CalendarViewState(
      month: MonthGrid.firstOfMonth(today),
      selected: today,
    );
  }

  /// Moves [delta] months, keeping the selected day number when it exists
  /// in the new month (31 Jan -> 28 Feb).
  void shiftMonth(int delta) {
    final month = MonthGrid.addMonths(state.month, delta);
    final lastDay = DateTime(month.year, month.month + 1, 0).day;
    final day = state.selected.day.clamp(1, lastDay);
    state = CalendarViewState(
      month: month,
      selected: DateTime(month.year, month.month, day),
    );
  }

  void previousMonth() => shiftMonth(-1);

  void nextMonth() => shiftMonth(1);

  void goToday() => select(now());

  /// Selects [day]; jumps to its month when it belongs to another one.
  void select(DateTime day) {
    final d = MonthGrid.dateOnly(day);
    state = CalendarViewState(month: MonthGrid.firstOfMonth(d), selected: d);
  }

  /// Moves the selection by [days] (keyboard arrows).
  void moveSelection(int days) => select(
    DateTime(
      state.selected.year,
      state.selected.month,
      state.selected.day + days,
    ),
  );
}

final calendarViewProvider =
    NotifierProvider<CalendarViewController, CalendarViewState>(
      CalendarViewController.new,
    );
