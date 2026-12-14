import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/attachments/item_style.dart';
import '../../../core/sync/synced_collection.dart';
import '../../profile/domain/user_profile.dart';

/// Supplement or medication (`kind` column).
enum SupplementKind {
  supplement('Suplemento', Icons.eco_outlined),
  medication('Medicamento', Icons.medication_outlined);

  const SupplementKind(this.label, this.icon);

  final String label;
  final IconData icon;

  static SupplementKind fromDb(Object? v) =>
      v == 'medication' ? medication : supplement;
}

/// Physical format (`format` column).
enum DoseFormat {
  capsule('Cápsula', 'cáps.', Icons.medication_outlined, ['cáps.']),
  tablet('Comprimido', 'comp.', Icons.adjust, ['comp.']),
  powder('Polvo', 'g', Icons.grain, ['g', 'scoop', 'mg', 'cdta.']),
  liquid('Líquido', 'ml', Icons.local_drink_outlined, ['ml', 'cda.', 'cdta.']),
  drops('Gotas', 'gotas', Icons.water_drop_outlined, ['gotas']),
  gummy('Gomita', 'u.', Icons.bubble_chart_outlined, ['u.']),
  injection('Inyección', 'ml', Icons.vaccines_outlined, ['ml', 'UI', 'mg']),
  other('Otro', 'u.', Icons.category_outlined, ['u.', 'mg', 'g', 'ml']);

  const DoseFormat(this.label, this.defaultUnit, this.icon, this.units);

  final String label;
  final String defaultUnit;
  final IconData icon;

  /// Units offered as quick picks for this format.
  final List<String> units;

  /// Whether the dose is counted in whole units (capsules, tablets...), so
  /// the strength of one unit ("500 mg") is worth asking for.
  bool get countsUnits =>
      this == capsule || this == tablet || this == gummy || this == other;

  static DoseFormat fromDb(Object? v) =>
      values.firstWhere((f) => f.name == v, orElse: () => DoseFormat.capsule);
}

/// Moment of the routine a dose is anchored to (`anchor_value` when
/// `anchor_type` is `routine_event`).
enum RoutineMoment {
  fasting('fasting', 'En ayunas'),
  breakfast('breakfast', 'Con el desayuno'),
  lunch('lunch', 'Con el almuerzo'),
  dinner('dinner', 'Con la cena'),
  preWorkout('pre_workout', 'Pre-entreno'),
  postWorkout('post_workout', 'Post-entreno'),
  bedtime('bedtime', 'Antes de dormir');

  const RoutineMoment(this.dbValue, this.label);

  final String dbValue;
  final String label;

  static RoutineMoment? fromDb(Object? v) {
    for (final m in values) {
      if (m.dbValue == v) return m;
    }
    return null;
  }

  /// Clock time of this moment for [p].
  TimeOfDay timeFor(UserProfile p) {
    TimeOfDay shift(TimeOfDay t, int minutes) {
      final total = (t.hour * 60 + t.minute + minutes) % (24 * 60);
      return TimeOfDay(
        hour: (total < 0 ? total + 24 * 60 : total) ~/ 60,
        minute: (total < 0 ? total + 24 * 60 : total) % 60,
      );
    }

    final training = p.trainingTime ?? const TimeOfDay(hour: 18, minute: 0);
    return switch (this) {
      fasting => shift(p.wakeTime, 15),
      breakfast => shift(p.wakeTime, 45),
      lunch => const TimeOfDay(hour: 13, minute: 30),
      dinner => shift(p.sleepTime, -150),
      preWorkout => shift(training, -30),
      postWorkout => shift(training, 75),
      bedtime => shift(p.sleepTime, -30),
    };
  }
}

/// Which days a supplement is taken (`schedule_rule` column).
enum ScheduleRule {
  daily('daily', 'Todos los días'),
  trainingOnly('training_only', 'Solo días de entreno'),
  restOnly('rest_only', 'Solo días de descanso'),
  weekdays('weekdays', 'Días específicos');

  const ScheduleRule(this.dbValue, this.label);

  final String dbValue;
  final String label;

  static ScheduleRule fromDb(Object? v) => values.firstWhere(
    (r) => r.dbValue == v,
    orElse: () => ScheduleRule.daily,
  );
}

/// A supplement or medication and its intake rules. Mirrors `supplements`.
@immutable
class Supplement implements SyncRecord {
  const Supplement({
    required this.id,
    required this.name,
    this.kind = SupplementKind.supplement,
    this.amount,
    this.unit,
    this.format = DoseFormat.capsule,
    this.moment,
    this.doseTimes = const [TimeOfDay(hour: 9, minute: 0)],
    this.rule = ScheduleRule.daily,
    this.activeDays = const [],
    this.stock,
    this.notes,
    this.look = const ItemLook(),
    this.archived = false,
    this.alarm = false,
    this.strength,
    this.endsOn,
  });

  @override
  final String id;
  final String name;
  final SupplementKind kind;
  final double? amount;
  final String? unit;
  final DoseFormat format;

  /// Routine anchor; when null the dose uses [doseTimes].
  final RoutineMoment? moment;
  final List<TimeOfDay> doseTimes;
  final ScheduleRule rule;

  /// ISO weekdays for [ScheduleRule.weekdays].
  final List<int> activeDays;
  final double? stock;
  final String? notes;
  final ItemLook look;
  final bool archived;

  /// Ring like an alarm instead of a plain notification.
  final bool alarm;

  /// Content of one unit or scoop ("15 g", "500 mg"), shown next to the dose.
  final String? strength;

  /// Last day of a treatment (medication), inclusive.
  final DateTime? endsOn;

  /// "2 cáps. (500 mg)", "1 scoop (15 g)", "10 gotas".
  String get doseLabel {
    final a = amount;
    final u = unit?.trim() ?? '';
    final str = strength?.trim() ?? '';
    final String base;
    if (a == null) {
      base = u.isEmpty ? format.label : u;
    } else {
      final n = formatAmount(a);
      // Older entries typed the content in the unit ("1" + "15g").
      base = RegExp(r'^\d').hasMatch(u)
          ? '$n × $u'
          : '$n ${u.isEmpty ? format.defaultUnit : u}';
    }
    return str.isEmpty ? base : '$base ($str)';
  }

  static String formatAmount(double a) => a == a.roundToDouble()
      ? a.toInt().toString()
      : a.toString().replaceAll('.', ',');

  /// Whether a treatment has ended by [day].
  bool endedBy(DateTime day) {
    final end = endsOn;
    return end != null &&
        DateTime(
          day.year,
          day.month,
          day.day,
        ).isAfter(DateTime(end.year, end.month, end.day));
  }

  /// Rough number of days the stock lasts for [p], or null without stock.
  int? stockDaysLeft(UserProfile p) {
    final s = stock;
    if (s == null) return null;
    final perDay =
        (amount ?? 1) *
        timesFor(p).length *
        switch (rule) {
          ScheduleRule.daily => 1.0,
          ScheduleRule.weekdays => activeDays.length / 7,
          ScheduleRule.trainingOnly => p.trainingDays.length / 7,
          ScheduleRule.restOnly => (7 - p.trainingDays.length) / 7,
        };
    if (perDay <= 0) return null;
    return (s / perDay).floor();
  }

  /// Whether a dose is due on [day] for [p].
  bool activeOn(DateTime day, UserProfile p) {
    if (archived || endedBy(day)) return false;
    final training =
        p.isTrainingDay(day) && p.activeTempMode != TempMode.restDay;
    return switch (rule) {
      ScheduleRule.daily => true,
      ScheduleRule.trainingOnly => training,
      ScheduleRule.restOnly => !training,
      ScheduleRule.weekdays => activeDays.contains(day.weekday),
    };
  }

  /// Dose times on a day for [p], earliest first.
  List<TimeOfDay> timesFor(UserProfile p) {
    final m = moment;
    final times = m != null ? [m.timeFor(p)] : [...doseTimes];
    times.sort((a, b) => (a.hour * 60 + a.minute) - (b.hour * 60 + b.minute));
    return times;
  }

  /// Scheduled doses on [day].
  List<DateTime> dosesOn(DateTime day, UserProfile p) => activeOn(day, p)
      ? [
          for (final t in timesFor(p))
            DateTime(day.year, day.month, day.day, t.hour, t.minute),
        ]
      : const [];

  bool get lowStock {
    final s = stock;
    return s != null && s <= (amount ?? 1) * 5;
  }

  Supplement copyWith({
    String? name,
    SupplementKind? kind,
    double? amount,
    String? unit,
    DoseFormat? format,
    RoutineMoment? moment,
    bool clearMoment = false,
    List<TimeOfDay>? doseTimes,
    ScheduleRule? rule,
    List<int>? activeDays,
    double? stock,
    bool clearStock = false,
    String? notes,
    ItemLook? look,
    bool? archived,
    bool? alarm,
    String? strength,
    DateTime? endsOn,
    bool clearEndsOn = false,
  }) => Supplement(
    id: id,
    name: name ?? this.name,
    kind: kind ?? this.kind,
    amount: amount ?? this.amount,
    unit: unit ?? this.unit,
    format: format ?? this.format,
    moment: clearMoment ? null : moment ?? this.moment,
    doseTimes: doseTimes ?? this.doseTimes,
    rule: rule ?? this.rule,
    activeDays: activeDays ?? this.activeDays,
    stock: clearStock ? null : stock ?? this.stock,
    notes: notes ?? this.notes,
    look: look ?? this.look,
    archived: archived ?? this.archived,
    alarm: alarm ?? this.alarm,
    strength: strength ?? this.strength,
    endsOn: clearEndsOn ? null : endsOn ?? this.endsOn,
  );

  @override
  Map<String, Object?> toRow() => {
    'id': id,
    'name': name,
    'kind': kind.name,
    'dosage_amount': amount,
    'dosage_unit': unit,
    'format': format.name,
    'anchor_type': moment == null ? 'fixed_time' : 'routine_event',
    'anchor_value': moment?.dbValue,
    'dose_times': [for (final t in doseTimes) writeTime(t)],
    'schedule_rule': rule.dbValue,
    'active_days': activeDays,
    'stock_remaining': stock,
    'notes': notes,
    'archived': archived,
    'alarm': alarm,
    'strength': strength,
    'ends_on': endsOn == null ? null : writeDateOnly(endsOn!),
    ...look.toRow(),
  };

  factory Supplement.fromRow(Map<String, Object?> row) {
    final routine = row['anchor_type'] == 'routine_event';
    final times = [
      for (final t in readStringList(row['dose_times'])) ?readTime(t),
    ];
    // Rows from before dose_times existed kept the time in anchor_value.
    if (!routine && times.isEmpty) {
      final legacy = readTime(row['anchor_value']);
      if (legacy != null) times.add(legacy);
    }
    return Supplement(
      id: row['id'] as String,
      name: row['name'] as String? ?? '',
      kind: SupplementKind.fromDb(row['kind']),
      amount: (row['dosage_amount'] as num?)?.toDouble(),
      unit: row['dosage_unit'] as String?,
      format: DoseFormat.fromDb(row['format']),
      moment: routine ? RoutineMoment.fromDb(row['anchor_value']) : null,
      doseTimes: times.isEmpty ? const [TimeOfDay(hour: 9, minute: 0)] : times,
      rule: ScheduleRule.fromDb(row['schedule_rule']),
      activeDays: readIntList(row['active_days']),
      stock: (row['stock_remaining'] as num?)?.toDouble(),
      notes: row['notes'] as String?,
      look: ItemLook.fromRow(row),
      archived: row['archived'] == true,
      alarm: row['alarm'] == true,
      strength: row['strength'] as String?,
      endsOn: readDateOnly(row['ends_on']),
    );
  }
}

/// What happened with one dose (`supplement_logs.status`).
enum DoseStatus { taken, skipped, postponed }

/// Adherence record for one scheduled dose. Mirrors `supplement_logs`.
@immutable
class SupplementLog implements SyncRecord {
  const SupplementLog({
    required this.id,
    required this.supplementId,
    required this.scheduledAt,
    required this.status,
    this.takenAt,
    this.deviceOrigin,
  });

  /// Same id on every device for the same dose, so two devices marking it
  /// update one row instead of creating two.
  static String idFor(String supplementId, DateTime scheduledAt) {
    final digest = sha1.convert(
      utf8.encode('$supplementId|${scheduledAt.toUtc().toIso8601String()}'),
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
  final String supplementId;
  final DateTime scheduledAt;
  final DoseStatus status;
  final DateTime? takenAt;

  /// `android` or `windows`.
  final String? deviceOrigin;

  @override
  Map<String, Object?> toRow() => {
    'id': id,
    'supplement_id': supplementId,
    'scheduled_at': scheduledAt.toUtc().toIso8601String(),
    'status': status.name,
    'taken_at': takenAt?.toUtc().toIso8601String(),
    'device_origin': deviceOrigin,
  };

  factory SupplementLog.fromRow(Map<String, Object?> row) => SupplementLog(
    id: row['id'] as String,
    supplementId: row['supplement_id'] as String,
    scheduledAt: readInstant(row['scheduled_at'])!,
    status: DoseStatus.values.firstWhere(
      (s) => s.name == row['status'],
      orElse: () => DoseStatus.taken,
    ),
    takenAt: readInstant(row['taken_at']),
    deviceOrigin: row['device_origin'] as String?,
  );
}
