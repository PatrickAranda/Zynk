import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Why the last push or live connection of a table failed.
enum SyncProblem {
  /// No network, or Supabase could not be reached.
  offline,

  /// Supabase is missing a table or column the app writes (a migration has
  /// not been applied).
  schema,

  /// Supabase refused the change (permissions, MFA, a check constraint...).
  rejected,
}

/// Sync health of one Supabase table on this device.
@immutable
class SyncTableStatus {
  const SyncTableStatus({
    this.pending = 0,
    this.live = false,
    this.problem,
    this.detail,
    this.lastSyncedAt,
  });

  /// Local changes not yet accepted by Supabase.
  final int pending;

  /// Whether the Realtime subscription is delivering data.
  final bool live;

  final SyncProblem? problem;

  /// Technical detail of [problem] (error code and message).
  final String? detail;

  final DateTime? lastSyncedAt;

  SyncTableStatus copyWith({
    int? pending,
    bool? live,
    SyncProblem? problem,
    String? detail,
    bool clearProblem = false,
    DateTime? lastSyncedAt,
  }) => SyncTableStatus(
    pending: pending ?? this.pending,
    live: live ?? this.live,
    problem: clearProblem ? null : problem ?? this.problem,
    detail: clearProblem ? null : detail ?? this.detail,
    lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
  );
}

/// Sync health of every synced table, shown in Settings.
final syncStatusProvider =
    NotifierProvider<SyncStatusController, Map<String, SyncTableStatus>>(
      SyncStatusController.new,
    );

class SyncStatusController extends Notifier<Map<String, SyncTableStatus>> {
  @override
  Map<String, SyncTableStatus> build() => const {};

  void update(
    String table,
    SyncTableStatus Function(SyncTableStatus current) change,
  ) {
    state = {...state, table: change(state[table] ?? const SyncTableStatus())};
  }

  void forget(String table) {
    if (!state.containsKey(table)) return;
    state = {...state}..remove(table);
  }
}

/// Spanish names of the synced tables, for messages.
String syncTableLabel(String table) => switch (table) {
  'tasks' => 'Tareas',
  'calendar_events' => 'Eventos',
  'supplements' => 'Suplementos',
  'supplement_logs' => 'Registro de tomas',
  'attendance_logs' => 'Asistencia a clases y gimnasio',
  _ => table,
};

/// Classifies an error thrown by Supabase.
SyncProblem classifySyncError(Object error) {
  if (error is! PostgrestException) return SyncProblem.offline;
  // PGRST204: column not in schema cache; PGRST205 / 42P01: no such table;
  // 42703: undefined column.
  const schemaCodes = {'PGRST204', 'PGRST205', '42703', '42P01'};
  if (schemaCodes.contains(error.code) ||
      error.message.contains('schema cache')) {
    return SyncProblem.schema;
  }
  return SyncProblem.rejected;
}

/// The column named in a "column not found" error, if that's the error.
String? missingColumnOf(PostgrestException e) {
  if (e.code != 'PGRST204' && e.code != '42703') return null;
  return RegExp(r"'([a-z0-9_]+)' column").firstMatch(e.message)?.group(1) ??
      RegExp(r'column "?([a-z0-9_]+)"? (of relation|does not exist)')
          .firstMatch(e.message)
          ?.group(1);
}

/// Short technical description of a Supabase error.
String describeSyncError(Object error) => error is PostgrestException
    ? '${error.code ?? 'error'}: ${error.message}'
    : '$error';
