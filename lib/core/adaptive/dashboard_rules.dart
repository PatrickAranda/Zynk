import 'package:material_ui/material_ui.dart';

import '../../features/profile/domain/user_profile.dart';

/// Cards the "Hoy" dashboard can show.
enum DashboardSection { agenda, tasks, supplements, training, studies }

/// Orders (and filters) the dashboard cards for [profile] at [now].
///
/// Each card gets a score from the time of day, the user's priorities,
/// training days and the active temporary mode; higher scores go first.
List<DashboardSection> dashboardSections(UserProfile profile, DateTime now) {
  final mode = profile.activeTempMode;
  final trainingToday = profile.isTrainingDay(now) && mode != TempMode.restDay;
  final morning = now.hour < 11;
  final evening = now.hour >= 19;
  final focus = profile.focusPriorities;
  final offRoutine = mode == TempMode.restDay || mode == TempMode.travel;
  final classesToday = profile.studies && profile.classesOn(now).isNotEmpty;
  final evaluations = profile.upcomingEvaluations(now);
  final evaluationSoon = profile.upcomingEvaluations(now, days: 3).isNotEmpty;

  int boost(FocusPriority p) {
    final i = focus.indexOf(p);
    return i < 0 ? 0 : 30 - i * 8;
  }

  final scores = <DashboardSection, int>{
    DashboardSection.agenda: 40 + (mode == TempMode.travel ? 40 : 0),
    DashboardSection.tasks:
        45 +
        boost(FocusPriority.productivity) +
        boost(FocusPriority.study) +
        (mode == TempMode.focus ? 40 : 0) -
        (mode == TempMode.restDay ? 25 : 0) -
        (evening ? 10 : 0),
    if (profile.takesSupplements)
      DashboardSection.supplements:
          30 +
          boost(FocusPriority.health) +
          (morning ? 25 : 0) +
          (evening ? 15 : 0),
    if (trainingToday)
      DashboardSection.training:
          35 + boost(FocusPriority.fitness) + (morning || evening ? 0 : 15),
    if (profile.studies || evaluations.isNotEmpty)
      DashboardSection.studies:
          35 +
          boost(FocusPriority.study) +
          (classesToday && !offRoutine ? 15 : 0) +
          (evaluationSoon ? 30 : 0) -
          (offRoutine ? 20 : 0),
  };

  final ordered = scores.keys.toList()
    ..sort((a, b) {
      final byScore = scores[b]!.compareTo(scores[a]!);
      return byScore != 0 ? byScore : a.index.compareTo(b.index);
    });
  return ordered;
}

/// Greeting for the time of day.
String greetingFor(DateTime now) {
  if (now.hour >= 5 && now.hour < 12) return 'Buenos días';
  if (now.hour >= 12 && now.hour < 20) return 'Buenas tardes';
  return 'Buenas noches';
}

/// How much of the user's waking day has passed (0..1), from wake to sleep
/// time. Handles sleep times after midnight.
double dayProgress(TimeOfDay wake, TimeOfDay sleep, DateTime now) {
  int minutes(TimeOfDay t) => t.hour * 60 + t.minute;
  final start = minutes(wake);
  var end = minutes(sleep);
  if (end <= start) end += 24 * 60;
  var current = now.hour * 60 + now.minute;
  if (current < start && current + 24 * 60 <= end) current += 24 * 60;
  return ((current - start) / (end - start)).clamp(0.0, 1.0);
}
