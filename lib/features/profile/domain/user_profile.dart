import 'package:material_ui/material_ui.dart';

import 'routine.dart';

/// What the user mainly does during the week.
enum Occupation {
  student('Estudiante', Icons.school_outlined),
  worker('Trabajador/a', Icons.work_outline),
  studentWorker('Estudio y trabajo', Icons.auto_stories_outlined),
  other('Otro', Icons.self_improvement);

  const Occupation(this.label, this.icon);

  final String label;
  final IconData icon;

  String get dbValue => switch (this) {
    Occupation.studentWorker => 'student_worker',
    _ => name,
  };

  static Occupation? fromDb(String? value) {
    for (final o in values) {
      if (o.dbValue == value) return o;
    }
    return null;
  }
}

/// How the workday is shaped (`lifestyle_type` column).
enum WorkSchedule {
  morning('Mañana', 'Jornada de mañana'),
  fullDay('Completa', 'Jornada completa'),
  afternoon('Tarde', 'Jornada de tarde'),
  shifts('Turnos', 'Turnos rotativos'),
  flexible('Flexible', 'Horario flexible');

  const WorkSchedule(this.short, this.label);

  final String short;
  final String label;

  String get dbValue => switch (this) {
    WorkSchedule.fullDay => 'full_day',
    _ => name,
  };

  static WorkSchedule? fromDb(String? value) {
    for (final s in values) {
      if (s.dbValue == value) return s;
    }
    return null;
  }
}

/// Kinds of tasks the user wants to manage.
enum TaskKind {
  oneOff(
    'Tareas concretas',
    'Algo puntual con fecha: entregar, pagar, llamar',
    Icons.check_circle_outline,
  ),
  recurring(
    'Tareas frecuentes',
    'Se repiten: regar, limpiar, revisar correo',
    Icons.repeat,
  ),
  habit(
    'Hábitos',
    'Rutinas diarias: leer, meditar, beber agua',
    Icons.local_fire_department_outlined,
  ),
  project(
    'Proyectos',
    'Metas con varios pasos y subtareas',
    Icons.account_tree_outlined,
  );

  const TaskKind(this.label, this.hint, this.icon);

  final String label;
  final String hint;
  final IconData icon;

  String get dbValue => this == TaskKind.oneOff ? 'one_off' : name;

  static TaskKind? fromDb(String value) {
    for (final k in values) {
      if (k.dbValue == value) return k;
    }
    return null;
  }
}

/// Kinds of dates the user wants to keep track of.
enum EventKind {
  birthday('Cumpleaños', Icons.cake_outlined),
  medical('Citas médicas', Icons.medical_services_outlined),
  exam('Exámenes', Icons.quiz_outlined),
  meeting('Reuniones', Icons.groups_outlined),
  deadline('Entregas', Icons.flag_outlined),
  travel('Viajes', Icons.flight_takeoff),
  social('Planes y eventos', Icons.celebration_outlined),
  bills('Pagos y facturas', Icons.receipt_long_outlined);

  const EventKind(this.label, this.icon);

  final String label;
  final IconData icon;

  static EventKind? fromDb(String value) {
    for (final k in values) {
      if (k.name == value) return k;
    }
    return null;
  }
}

/// What the user wants Zynk to help with first (`focus_priorities`).
enum FocusPriority {
  productivity('Productividad', Icons.bolt_outlined),
  health('Salud y suplementos', Icons.favorite_outline),
  fitness('Entrenamiento', Icons.fitness_center),
  study('Estudios', Icons.menu_book_outlined),
  rest('Descanso', Icons.bedtime_outlined),
  social('Vida social', Icons.people_outline);

  const FocusPriority(this.label, this.icon);

  final String label;
  final IconData icon;

  static FocusPriority? fromDb(Object? value) {
    for (final p in values) {
      if (p.name == value) return p;
    }
    return null;
  }
}

/// Quick states that adjust alerts without changing the base routine.
enum TempMode {
  restDay('rest_day', 'Día de descanso', Icons.weekend_outlined),
  focus('focus', 'Modo enfoque', Icons.center_focus_strong_outlined),
  travel('travel', 'Viaje', Icons.luggage_outlined);

  const TempMode(this.dbValue, this.label, this.icon);

  final String dbValue;
  final String label;
  final IconData icon;

  static TempMode? fromDb(String? value) {
    for (final m in values) {
      if (m.dbValue == value) return m;
    }
    return null;
  }
}

/// Alert style (`notification_tone`).
enum NotificationTone {
  gentle('Suave', 'Pocos avisos, sin insistir'),
  balanced('Equilibrado', 'Avisos a tiempo y un recordatorio'),
  firm('Insistente', 'Repite hasta que lo marques');

  const NotificationTone(this.label, this.hint);

  final String label;
  final String hint;

  static NotificationTone fromDb(String? value) => values.firstWhere(
    (t) => t.name == value,
    orElse: () => NotificationTone.balanced,
  );
}

/// Sports the onboarding offers as quick picks.
const suggestedSports = [
  'Gimnasio',
  'Running',
  'Ciclismo',
  'Natación',
  'Fútbol',
  'Básquetbol',
  'Tenis / pádel',
  'Yoga / pilates',
  'Artes marciales',
  'Escalada',
  'Crossfit',
  'Senderismo',
];

/// The user's lifestyle profile: drives the adaptive engine (dashboard order,
/// reminders, density). Mirrors the `user_profiles` table.
@immutable
class UserProfile {
  const UserProfile({
    this.fullName,
    this.birthDate,
    this.avatarPath,
    this.occupation,
    this.workSchedule,
    this.trains = false,
    this.trainingDays = const [],
    this.sports = const [],
    this.takesSupplements = false,
    this.wakeTime = const TimeOfDay(hour: 7, minute: 0),
    this.sleepTime = const TimeOfDay(hour: 23, minute: 0),
    this.remindersEnabled = true,
    this.notificationTone = NotificationTone.balanced,
    this.taskKinds = const {TaskKind.oneOff, TaskKind.recurring},
    this.eventKinds = const {},
    this.focusPriorities = const [],
    this.activeTempMode,
    this.themeMode,
    this.themePalette,
    this.compact = false,
    this.onboardingCompletedAt,
    this.trainingPlan = const {},
    this.trainingTime,
    this.gym,
    this.classSchedule = const [],
    this.evaluations = const [],
    this.workHours = const [],
    this.checklistNotification = true,
    this.pausedRoutines = const {},
  });

  final String? fullName;
  final DateTime? birthDate;

  /// Object path of an uploaded photo in the `avatars` bucket, or a local
  /// file path in local mode.
  final String? avatarPath;

  final Occupation? occupation;
  final WorkSchedule? workSchedule;
  final bool trains;

  /// ISO weekdays (1 = Monday ... 7 = Sunday).
  final List<int> trainingDays;
  final List<String> sports;
  final bool takesSupplements;
  final TimeOfDay wakeTime;
  final TimeOfDay sleepTime;
  final bool remindersEnabled;
  final NotificationTone notificationTone;
  final Set<TaskKind> taskKinds;
  final Set<EventKind> eventKinds;
  final List<FocusPriority> focusPriorities;
  final TempMode? activeTempMode;

  /// Theme saved with the profile so a new device starts with it.
  final String? themeMode;
  final String? themePalette;
  final bool compact;

  final DateTime? onboardingCompletedAt;

  /// Routine per training day (ISO weekday -> "Pecho", "Piernas"...).
  final Map<int, String> trainingPlan;

  /// Usual training time, used for the "hoy te toca..." reminder and the
  /// pre/post-workout supplements.
  final TimeOfDay? trainingTime;
  final GymPlace? gym;

  /// Weekly classes (students).
  final List<WeeklySlot> classSchedule;

  /// Upcoming tests and assignments (students).
  final List<SchoolEvaluation> evaluations;

  /// Exact work hours per weekday (workers).
  final List<WeeklySlot> workHours;

  /// Keep a notification with today's checklist (Android).
  final bool checklistNotification;

  /// Weekly routines paused from Settings: they stay saved but leave the
  /// checklist, the calendar and the reminders until resumed.
  final Set<RoutineKind> pausedRoutines;

  bool isPaused(RoutineKind kind) => pausedRoutines.contains(kind);

  /// Whether the gym / training routine applies on [day] (a training day
  /// and not paused). Supplements use [isTrainingDay] instead.
  bool trainsOn(DateTime day) =>
      isTrainingDay(day) && !isPaused(RoutineKind.training);

  bool get studies =>
      occupation == Occupation.student ||
      occupation == Occupation.studentWorker;

  bool get works =>
      occupation == Occupation.worker || occupation == Occupation.studentWorker;

  /// Routine planned for [day], if it is a training day.
  String? routineOn(DateTime day) {
    if (!isTrainingDay(day)) return null;
    final r = trainingPlan[day.weekday]?.trim();
    return r == null || r.isEmpty ? null : r;
  }

  /// "Hoy te toca pecho en Smart Fit" for a training [day], else null.
  String? trainingMessage(DateTime day) {
    if (!trainsOn(day)) return null;
    final routine = routineOn(day);
    final where = gym == null ? '' : ' en ${gym!.name}';
    return routine == null
        ? 'Hoy te toca entrenar$where'
        : 'Hoy te toca ${routine.toLowerCase()}$where';
  }

  List<WeeklySlot> classesOn(DateTime day) => isPaused(RoutineKind.classes)
      ? const []
      : ([
          for (final c in classSchedule)
            if (c.weekday == day.weekday) c,
        ]..sort(WeeklySlot.compare));

  /// Evaluations from the day of [now] up to [days] days ahead, soonest first.
  List<SchoolEvaluation> upcomingEvaluations(DateTime now, {int days = 21}) {
    final from = DateTime(now.year, now.month, now.day);
    final to = from.add(Duration(days: days + 1));
    return [
      for (final e in evaluations)
        if (!e.done && !e.date.isBefore(from) && e.date.isBefore(to)) e,
    ]..sort((a, b) => a.startsAt.compareTo(b.startsAt));
  }

  List<WeeklySlot> workOn(DateTime day) => isPaused(RoutineKind.work)
      ? const []
      : ([
          for (final w in workHours)
            if (w.weekday == day.weekday) w,
        ]..sort(WeeklySlot.compare));

  bool get onboarded => onboardingCompletedAt != null;

  String? get firstName {
    final name = fullName?.trim();
    if (name == null || name.isEmpty) return null;
    return name.split(RegExp(r'\s+')).first;
  }

  /// Age in whole years at [now], if the birth date is known.
  int? ageAt(DateTime now) {
    final b = birthDate;
    if (b == null) return null;
    var age = now.year - b.year;
    if (now.month < b.month || (now.month == b.month && now.day < b.day)) {
      age--;
    }
    return age;
  }

  /// Whether [day] is one of the user's training days.
  bool isTrainingDay(DateTime day) =>
      trains && trainingDays.contains(day.weekday);

  UserProfile copyWith({
    String? fullName,
    DateTime? birthDate,
    String? avatarPath,
    Occupation? occupation,
    WorkSchedule? workSchedule,
    bool? trains,
    List<int>? trainingDays,
    List<String>? sports,
    bool? takesSupplements,
    TimeOfDay? wakeTime,
    TimeOfDay? sleepTime,
    bool? remindersEnabled,
    NotificationTone? notificationTone,
    Set<TaskKind>? taskKinds,
    Set<EventKind>? eventKinds,
    List<FocusPriority>? focusPriorities,
    String? themeMode,
    String? themePalette,
    bool? compact,
    DateTime? onboardingCompletedAt,
    Map<int, String>? trainingPlan,
    TimeOfDay? trainingTime,
    GymPlace? gym,
    bool clearGym = false,
    List<WeeklySlot>? classSchedule,
    List<SchoolEvaluation>? evaluations,
    List<WeeklySlot>? workHours,
    bool? checklistNotification,
    Set<RoutineKind>? pausedRoutines,
  }) => UserProfile(
    fullName: fullName ?? this.fullName,
    birthDate: birthDate ?? this.birthDate,
    avatarPath: avatarPath ?? this.avatarPath,
    occupation: occupation ?? this.occupation,
    workSchedule: workSchedule ?? this.workSchedule,
    trains: trains ?? this.trains,
    trainingDays: trainingDays ?? this.trainingDays,
    sports: sports ?? this.sports,
    takesSupplements: takesSupplements ?? this.takesSupplements,
    wakeTime: wakeTime ?? this.wakeTime,
    sleepTime: sleepTime ?? this.sleepTime,
    remindersEnabled: remindersEnabled ?? this.remindersEnabled,
    notificationTone: notificationTone ?? this.notificationTone,
    taskKinds: taskKinds ?? this.taskKinds,
    eventKinds: eventKinds ?? this.eventKinds,
    focusPriorities: focusPriorities ?? this.focusPriorities,
    activeTempMode: activeTempMode,
    themeMode: themeMode ?? this.themeMode,
    themePalette: themePalette ?? this.themePalette,
    compact: compact ?? this.compact,
    onboardingCompletedAt: onboardingCompletedAt ?? this.onboardingCompletedAt,
    trainingPlan: trainingPlan ?? this.trainingPlan,
    trainingTime: trainingTime ?? this.trainingTime,
    gym: clearGym ? null : gym ?? this.gym,
    classSchedule: classSchedule ?? this.classSchedule,
    evaluations: evaluations ?? this.evaluations,
    workHours: workHours ?? this.workHours,
    checklistNotification: checklistNotification ?? this.checklistNotification,
    pausedRoutines: pausedRoutines ?? this.pausedRoutines,
  );

  /// Copy with a different (or no) temporary mode.
  UserProfile withTempMode(TempMode? mode) => UserProfile(
    fullName: fullName,
    birthDate: birthDate,
    avatarPath: avatarPath,
    occupation: occupation,
    workSchedule: workSchedule,
    trains: trains,
    trainingDays: trainingDays,
    sports: sports,
    takesSupplements: takesSupplements,
    wakeTime: wakeTime,
    sleepTime: sleepTime,
    remindersEnabled: remindersEnabled,
    notificationTone: notificationTone,
    taskKinds: taskKinds,
    eventKinds: eventKinds,
    focusPriorities: focusPriorities,
    activeTempMode: mode,
    themeMode: themeMode,
    themePalette: themePalette,
    compact: compact,
    onboardingCompletedAt: onboardingCompletedAt,
    trainingPlan: trainingPlan,
    trainingTime: trainingTime,
    gym: gym,
    classSchedule: classSchedule,
    evaluations: evaluations,
    workHours: workHours,
    checklistNotification: checklistNotification,
    pausedRoutines: pausedRoutines,
  );

  /// Row for `user_profiles` (snake_case). `user_id` is filled by the caller.
  Map<String, Object?> toJson() => {
    'full_name': fullName,
    'birth_date': birthDate == null ? null : _date(birthDate!),
    'avatar_path': avatarPath,
    'occupation': occupation?.dbValue,
    'lifestyle_type': workSchedule?.dbValue,
    'trains': trains,
    'training_days': trainingDays,
    'sports': sports,
    'takes_supplements': takesSupplements,
    'wake_time': _time(wakeTime),
    'sleep_time': _time(sleepTime),
    'reminders_enabled': remindersEnabled,
    'notification_tone': notificationTone.name,
    'task_kinds': [for (final k in taskKinds) k.dbValue],
    'event_kinds': [for (final k in eventKinds) k.name],
    'focus_priorities': [for (final p in focusPriorities) p.name],
    'active_temp_mode': activeTempMode?.dbValue,
    'theme_mode': themeMode,
    'theme_palette': themePalette,
    'density_mode': compact ? 'compact' : 'comfortable',
    'onboarding_completed_at': onboardingCompletedAt?.toUtc().toIso8601String(),
    'training_plan': {
      for (final e in trainingPlan.entries)
        if (e.value.trim().isNotEmpty) '${e.key}': e.value.trim(),
    },
    'training_time': trainingTime == null ? null : _time(trainingTime!),
    'gym': gym?.toJson(),
    'class_schedule': [for (final c in classSchedule) c.toJson()],
    'evaluations': [for (final e in evaluations) e.toJson()],
    'work_hours': [for (final w in workHours) w.toJson()],
    'checklist_notification': checklistNotification,
    'paused_routines': [for (final k in pausedRoutines) k.dbValue],
  };

  factory UserProfile.fromJson(Map<String, Object?> json) {
    List<String> strings(Object? v) =>
        v is List ? [for (final e in v) '$e'] : const [];
    return UserProfile(
      fullName: json['full_name'] as String?,
      birthDate: DateTime.tryParse('${json['birth_date'] ?? ''}'),
      avatarPath: json['avatar_path'] as String?,
      occupation: Occupation.fromDb(json['occupation'] as String?),
      workSchedule: WorkSchedule.fromDb(json['lifestyle_type'] as String?),
      trains: json['trains'] == true,
      trainingDays: [
        for (final d in (json['training_days'] as List?) ?? const [])
          if (d is num) d.toInt(),
      ],
      sports: strings(json['sports']),
      takesSupplements: json['takes_supplements'] == true,
      wakeTime:
          _parseTime(json['wake_time']) ?? const TimeOfDay(hour: 7, minute: 0),
      sleepTime:
          _parseTime(json['sleep_time']) ??
          const TimeOfDay(hour: 23, minute: 0),
      remindersEnabled: json['reminders_enabled'] != false,
      notificationTone: NotificationTone.fromDb(
        json['notification_tone'] as String?,
      ),
      taskKinds: {
        for (final k in strings(json['task_kinds'])) ?TaskKind.fromDb(k),
      },
      eventKinds: {
        for (final k in strings(json['event_kinds'])) ?EventKind.fromDb(k),
      },
      focusPriorities: [
        for (final p in (json['focus_priorities'] as List?) ?? const [])
          ?FocusPriority.fromDb(p),
      ],
      activeTempMode: TempMode.fromDb(json['active_temp_mode'] as String?),
      themeMode: json['theme_mode'] as String?,
      themePalette: json['theme_palette'] as String?,
      compact: json['density_mode'] == 'compact',
      onboardingCompletedAt: DateTime.tryParse(
        '${json['onboarding_completed_at'] ?? ''}',
      ),
      trainingPlan: {
        if (json['training_plan'] case final Map plan)
          for (final e in plan.entries)
            if (int.tryParse('${e.key}') case final int day
                when day >= 1 && day <= 7 && e.value is String)
              day: e.value as String,
      },
      trainingTime: _parseTime(json['training_time']),
      gym: GymPlace.fromJson(json['gym']),
      classSchedule: [
        for (final c in (json['class_schedule'] as List?) ?? const [])
          ?WeeklySlot.fromJson(c),
      ],
      evaluations: [
        for (final e in (json['evaluations'] as List?) ?? const [])
          ?SchoolEvaluation.fromJson(e),
      ],
      workHours: [
        for (final w in (json['work_hours'] as List?) ?? const [])
          ?WeeklySlot.fromJson(w),
      ],
      checklistNotification: json['checklist_notification'] != false,
      pausedRoutines: {
        for (final k in strings(json['paused_routines']))
          ?RoutineKind.fromDb(k),
      },
    );
  }

  static String _two(int v) => v.toString().padLeft(2, '0');
  static String _date(DateTime d) =>
      '${d.year}-${_two(d.month)}-${_two(d.day)}';
  static String _time(TimeOfDay t) => '${_two(t.hour)}:${_two(t.minute)}:00';

  static TimeOfDay? _parseTime(Object? value) {
    if (value is! String) return null;
    final parts = value.split(':');
    if (parts.length < 2) return null;
    final h = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    if (h == null || m == null) return null;
    return TimeOfDay(hour: h, minute: m);
  }
}
