import 'package:material_ui/material_ui.dart';

import '../../../core/sync/synced_collection.dart';
import '../../../core/utils/date_format.dart';

/// A weekly time slot: a class or a block of work hours.
@immutable
class WeeklySlot {
  const WeeklySlot({
    required this.weekday,
    required this.start,
    required this.end,
    this.label,
    this.room,
    this.place,
  });

  /// ISO weekday, 1 = Monday.
  final int weekday;
  final TimeOfDay start;
  final TimeOfDay end;

  /// Subject of a class (unused for work hours).
  final String? label;

  /// Room or building of a class (e.g. "Sala 402, edificio B").
  final String? room;

  /// School, university or institute, ideally picked from Google Maps.
  final GymPlace? place;

  /// "Sala 402 · INACAP Santiago Centro", or null when neither is set.
  String? get whereLabel {
    final parts = [
      if (room != null && room!.trim().isNotEmpty) room!.trim(),
      ?place?.name,
    ];
    return parts.isEmpty ? null : parts.join(' · ');
  }

  int get startMinutes => start.hour * 60 + start.minute;

  String get range => '${EsDate.time(start)} – ${EsDate.time(end)}';

  WeeklySlot copyWith({
    int? weekday,
    TimeOfDay? start,
    TimeOfDay? end,
    String? label,
    String? room,
    GymPlace? place,
  }) => WeeklySlot(
    weekday: weekday ?? this.weekday,
    start: start ?? this.start,
    end: end ?? this.end,
    label: label ?? this.label,
    room: room ?? this.room,
    place: place ?? this.place,
  );

  Map<String, Object?> toJson() => {
    'weekday': weekday,
    'start': writeTime(start),
    'end': writeTime(end),
    if (label != null && label!.trim().isNotEmpty) 'subject': label!.trim(),
    if (room != null && room!.trim().isNotEmpty) 'room': room!.trim(),
    if (place != null) 'place': place!.toJson(),
  };

  static WeeklySlot? fromJson(Object? v) {
    if (v is! Map) return null;
    final day = (v['weekday'] as num?)?.toInt();
    final start = readTime(v['start']);
    final end = readTime(v['end']);
    if (day == null || day < 1 || day > 7 || start == null || end == null) {
      return null;
    }
    return WeeklySlot(
      weekday: day,
      start: start,
      end: end,
      label: v['subject'] as String?,
      room: v['room'] as String?,
      place: GymPlace.fromJson(v['place']),
    );
  }

  static int compare(WeeklySlot a, WeeklySlot b) {
    final byDay = a.weekday.compareTo(b.weekday);
    return byDay != 0 ? byDay : a.startMinutes.compareTo(b.startMinutes);
  }
}

/// Kind of evaluation, guessed from its title ("Examen final" -> exam).
enum EvaluationType {
  exam('Examen', Icons.history_edu_outlined),
  test('Prueba', Icons.edit_note),
  quiz('Control', Icons.fact_check_outlined),
  assignment('Entrega', Icons.assignment_turned_in_outlined),
  presentation('Presentación', Icons.co_present_outlined),
  project('Trabajo', Icons.description_outlined),
  lab('Laboratorio', Icons.science_outlined),
  other('Evaluación', Icons.school_outlined);

  const EvaluationType(this.label, this.icon);

  final String label;
  final IconData icon;

  /// Types offered as quick picks in the form.
  static const picks = [
    test,
    exam,
    quiz,
    assignment,
    presentation,
    project,
    lab,
  ];

  static EvaluationType fromTitle(String title) {
    final words = _fold(title).split(RegExp('[^a-z0-9]+'));
    // The first word decides ("Entrega informe final" is an assignment).
    for (final w in words.where((w) => w.isNotEmpty)) {
      for (final (type, stems) in _stems) {
        if (stems.any(w.startsWith)) return type;
      }
    }
    return EvaluationType.other;
  }

  static const _stems = [
    (EvaluationType.exam, ['examen', 'final', 'parcial', 'solemne']),
    (EvaluationType.quiz, ['control', 'quiz', 'test']),
    (EvaluationType.test, ['prueba', 'certamen', 'evaluacion']),
    (EvaluationType.assignment, ['entrega', 'tarea', 'informe']),
    (
      EvaluationType.presentation,
      ['presentacion', 'exposicion', 'disertacion', 'defensa'],
    ),
    (EvaluationType.project, ['trabajo', 'proyecto', 'ensayo']),
    (EvaluationType.lab, ['laboratorio', 'lab', 'practico', 'taller']),
  ];

  static String _fold(String s) => s
      .toLowerCase()
      .trim()
      .replaceAll(RegExp('[áà]'), 'a')
      .replaceAll(RegExp('[éè]'), 'e')
      .replaceAll(RegExp('[íì]'), 'i')
      .replaceAll(RegExp('[óò]'), 'o')
      .replaceAll(RegExp('[úùü]'), 'u');
}

/// A test, exam or assignment with a date.
@immutable
class SchoolEvaluation {
  const SchoolEvaluation({
    required this.id,
    required this.title,
    required this.date,
    this.subject,
    this.time,
    this.done = false,
    this.notes,
  });

  final String id;
  final String title;
  final String? subject;

  /// Calendar date (no time zone).
  final DateTime date;
  final TimeOfDay? time;

  /// Ticked off (or dismissed) from the checklist: no more reminders.
  final bool done;

  /// Topics to study, room, weighting...
  final String? notes;

  EvaluationType get type => EvaluationType.fromTitle(title);

  /// When it starts (09:00 when there is no time).
  DateTime get startsAt => DateTime(
    date.year,
    date.month,
    date.day,
    time?.hour ?? 9,
    time?.minute ?? 0,
  );

  String get displayTitle =>
      subject == null || subject!.trim().isEmpty ? title : '$title · $subject';

  SchoolEvaluation copyWith({bool? done}) => SchoolEvaluation(
    id: id,
    title: title,
    subject: subject,
    date: date,
    time: time,
    done: done ?? this.done,
    notes: notes,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    if (subject != null && subject!.trim().isNotEmpty) 'subject': subject,
    'date':
        '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}',
    if (time != null) 'time': writeTime(time!),
    if (done) 'done': true,
    if (notes != null && notes!.trim().isNotEmpty) 'notes': notes!.trim(),
  };

  static SchoolEvaluation? fromJson(Object? v) {
    if (v is! Map) return null;
    final date = DateTime.tryParse('${v['date']}');
    if (v['id'] is! String || v['title'] is! String || date == null) {
      return null;
    }
    return SchoolEvaluation(
      id: v['id'] as String,
      title: v['title'] as String,
      subject: v['subject'] as String?,
      date: DateTime(date.year, date.month, date.day),
      time: readTime(v['time']),
      done: v['done'] == true,
      notes: v['notes'] as String?,
    );
  }
}

/// Weekly routines that can be paused from Settings without deleting them.
enum RoutineKind {
  classes('classes', 'Clases', Icons.school_outlined),
  training('training', 'Gimnasio / entrenamiento', Icons.fitness_center),
  work('work', 'Trabajo', Icons.work_outline);

  const RoutineKind(this.dbValue, this.label, this.icon);

  final String dbValue;
  final String label;
  final IconData icon;

  static RoutineKind? fromDb(Object? v) {
    for (final k in values) {
      if (k.dbValue == v) return k;
    }
    return null;
  }
}

/// A place picked from Google Maps (or typed by hand): the user's gym or
/// the institution where a class takes place.
@immutable
class GymPlace {
  const GymPlace({
    required this.name,
    this.address,
    this.placeId,
    this.lat,
    this.lng,
  });

  final String name;
  final String? address;

  /// Google Maps place id, when chosen from the search.
  final String? placeId;
  final double? lat;
  final double? lng;

  /// Link that opens this place in Google Maps (app or web).
  Uri get mapsUrl => Uri.https('www.google.com', '/maps/search/', {
    'api': '1',
    'query': [name, ?address].join(', '),
    'query_place_id': ?placeId,
  });

  Map<String, Object?> toJson() => {
    'name': name,
    'address': ?address,
    'place_id': ?placeId,
    'lat': ?lat,
    'lng': ?lng,
  };

  static GymPlace? fromJson(Object? v) {
    if (v is! Map || v['name'] is! String) return null;
    return GymPlace(
      name: v['name'] as String,
      address: v['address'] as String?,
      placeId: v['place_id'] as String?,
      lat: (v['lat'] as num?)?.toDouble(),
      lng: (v['lng'] as num?)?.toDouble(),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is GymPlace && other.name == name && other.placeId == placeId;

  @override
  int get hashCode => Object.hash(name, placeId);
}

/// Muscle groups / routines offered as quick picks.
const suggestedRoutines = [
  'Pecho',
  'Espalda',
  'Piernas',
  'Hombros',
  'Brazos',
  'Pecho y tríceps',
  'Espalda y bíceps',
  'Tren superior',
  'Tren inferior',
  'Full body',
  'Glúteos',
  'Core',
  'Cardio',
  'Movilidad',
];
