import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/sync/synced_collection.dart';
import '../../profile/domain/user_profile.dart';

/// What a check-in is about (`attendance_logs.kind`).
enum AttendanceKind {
  classSlot('class', 'clases', Icons.school_outlined),
  training('training', 'entrenos', Icons.fitness_center);

  const AttendanceKind(this.dbValue, this.plural, this.icon);

  final String dbValue;

  /// "5 clases seguidas", "3 entrenos seguidos".
  final String plural;
  final IconData icon;

  static AttendanceKind fromDb(Object? v) =>
      v == 'training' ? training : classSlot;
}

/// "I went" / "I didn't go" for one class or one training day. Mirrors
/// `attendance_logs`.
@immutable
class AttendanceLog implements SyncRecord {
  const AttendanceLog({
    required this.id,
    required this.kind,
    required this.itemKey,
    required this.day,
    required this.attended,
    this.label,
  });

  /// Same id on every device for the same session, so marking it on two
  /// devices updates one row.
  static String idFor(AttendanceKind kind, String itemKey, DateTime day) {
    final digest = sha1.convert(
      utf8.encode('${kind.dbValue}|$itemKey|${writeDateOnly(day)}'),
    );
    final b = [...digest.bytes.take(16)];
    b[6] = (b[6] & 0x0f) | 0x50;
    b[8] = (b[8] & 0x3f) | 0x80;
    final hex = [for (final x in b) x.toRadixString(16).padLeft(2, '0')].join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
        '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
  }

  @override
  final String id;
  final AttendanceKind kind;

  /// Which session of the day: `<weekday>:<start minutes>` for a class,
  /// `gym` for training.
  final String itemKey;

  /// Calendar date (no time).
  final DateTime day;
  final bool attended;

  /// Subject or routine, kept for history.
  final String? label;

  @override
  Map<String, Object?> toRow() => {
    'id': id,
    'kind': kind.dbValue,
    'item_key': itemKey,
    'day': writeDateOnly(day),
    'attended': attended,
    'label': label,
  };

  factory AttendanceLog.fromRow(Map<String, Object?> row) => AttendanceLog(
    id: row['id'] as String,
    kind: AttendanceKind.fromDb(row['kind']),
    itemKey: row['item_key'] as String? ?? '',
    day: readDateOnly(row['day']) ?? DateTime(1970),
    attended: row['attended'] == true,
    label: row['label'] as String?,
  );
}

/// One class or training day that could be checked in.
@immutable
class AttendanceSession {
  const AttendanceSession({
    required this.kind,
    required this.itemKey,
    required this.day,
    required this.startsAt,
  });

  final AttendanceKind kind;
  final String itemKey;
  final DateTime day;
  final DateTime startsAt;
}

/// Key of a class session (weekday and start time).
String classKey(int weekday, int startMinutes) => '$weekday:$startMinutes';

const trainingKey = 'gym';

/// Classes or training days of [profile] from [from] to [to] (dates,
/// inclusive), oldest first.
List<AttendanceSession> attendanceSessions(
  UserProfile profile,
  AttendanceKind kind, {
  required DateTime from,
  required DateTime to,
}) {
  final sessions = <AttendanceSession>[];
  var day = DateTime(from.year, from.month, from.day);
  final last = DateTime(to.year, to.month, to.day);
  while (!day.isAfter(last)) {
    switch (kind) {
      case AttendanceKind.classSlot:
        if (profile.studies) {
          for (final c in profile.classesOn(day)) {
            sessions.add(
              AttendanceSession(
                kind: kind,
                itemKey: classKey(c.weekday, c.startMinutes),
                day: day,
                startsAt: DateTime(
                  day.year,
                  day.month,
                  day.day,
                  c.start.hour,
                  c.start.minute,
                ),
              ),
            );
          }
        }
      case AttendanceKind.training:
        if (profile.trainsOn(day)) {
          final t = profile.trainingTime;
          sessions.add(
            AttendanceSession(
              kind: kind,
              itemKey: trainingKey,
              day: day,
              startsAt: DateTime(
                day.year,
                day.month,
                day.day,
                t?.hour ?? 0,
                t?.minute ?? 0,
              ),
            ),
          );
        }
    }
    day = DateTime(day.year, day.month, day.day + 1);
  }
  return sessions;
}

/// Current streak and recent attendance for one kind of session.
@immutable
class AttendanceStats {
  const AttendanceStats({
    required this.streak,
    required this.attended,
    required this.marked,
  });

  /// Sessions attended in a row, up to the most recent one.
  final int streak;

  /// Attended / marked sessions in the window (30 days by default).
  final int attended;
  final int marked;

  double? get rate => marked == 0 ? null : attended / marked;

  static const empty = AttendanceStats(streak: 0, attended: 0, marked: 0);
}

/// Computes the streak: walking back from the newest session, each one
/// marked as attended adds one; one marked as missed, or a past day left
/// unmarked, ends it. Today's sessions that aren't marked yet don't break
/// it (the day isn't over).
AttendanceStats attendanceStats({
  required List<AttendanceSession> sessions,
  required bool? Function(AttendanceSession s) markOf,
  required DateTime now,
  int rateDays = 30,
}) {
  final today = DateTime(now.year, now.month, now.day);
  final rateFrom = today.subtract(Duration(days: rateDays));
  final ordered = [...sessions]
    ..sort((a, b) => b.startsAt.compareTo(a.startsAt));
  var streak = 0;
  var counting = true;
  var attended = 0;
  var marked = 0;
  for (final s in ordered) {
    if (s.day.isAfter(today)) continue;
    final mark = markOf(s);
    if (mark != null && !s.day.isBefore(rateFrom)) {
      marked++;
      if (mark) attended++;
    }
    if (!counting) continue;
    if (mark == true) {
      streak++;
    } else if (mark == null && !s.day.isBefore(today)) {
      continue;
    } else {
      counting = false;
    }
  }
  return AttendanceStats(streak: streak, attended: attended, marked: marked);
}
