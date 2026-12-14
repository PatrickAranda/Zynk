import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/sync/synced_collection.dart';
import '../../profile/presentation/profile_controller.dart';
import '../domain/attendance.dart';

/// Class and gym check-ins of the last months (`attendance_logs`), synced
/// with Realtime like the other modules.
class AttendanceController extends SyncedCollection<AttendanceLog> {
  /// How far back streaks look.
  static const window = Duration(days: 120);

  @override
  String get table => 'attendance_logs';

  @override
  AttendanceLog fromRow(Map<String, Object?> row) => AttendanceLog.fromRow(row);

  @override
  int compare(AttendanceLog a, AttendanceLog b) => a.day.compareTo(b.day);

  @override
  SupabaseStreamBuilder? streamQuery(SupabaseClient client) => client
      .from(table)
      .stream(primaryKey: ['id'])
      .gte('day', writeDateOnly(DateTime.now().subtract(window)));

  /// Marks a session as attended (`true`), missed (`false`) or clears it.
  Future<void> mark(
    AttendanceKind kind,
    String itemKey,
    DateTime day,
    bool? attended, {
    String? label,
  }) async {
    final id = AttendanceLog.idFor(kind, itemKey, day);
    if (attended == null) {
      if (byId(id) != null) await delete(id);
      return;
    }
    await put(
      AttendanceLog(
        id: id,
        kind: kind,
        itemKey: itemKey,
        day: DateTime(day.year, day.month, day.day),
        attended: attended,
        label: label,
      ),
    );
  }
}

final attendanceProvider =
    NotifierProvider<AttendanceController, List<AttendanceLog>>(
      AttendanceController.new,
    );

/// Looks up a check-in: `true` attended, `false` missed, `null` unmarked.
final attendanceLookupProvider =
    Provider<bool? Function(AttendanceKind, String, DateTime)>((ref) {
      final byId = {
        for (final l in ref.watch(attendanceProvider)) l.id: l.attended,
      };
      return (kind, key, day) => byId[AttendanceLog.idFor(kind, key, day)];
    });

/// Streak and 30-day attendance for classes or training.
final attendanceStatsProvider =
    Provider.family<AttendanceStats, AttendanceKind>((ref, kind) {
      final profile = ref.watch(
        profileControllerProvider.select((s) => s.profile),
      );
      final lookup = ref.watch(attendanceLookupProvider);
      final now = DateTime.now();
      final sessions = attendanceSessions(
        profile,
        kind,
        from: now.subtract(AttendanceController.window),
        to: now,
      );
      return attendanceStats(
        sessions: sessions,
        markOf: (s) => lookup(s.kind, s.itemKey, s.day),
        now: now,
      );
    });
