import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zynk/core/agenda/daily_agenda.dart';
import 'package:zynk/core/reminders/notification_service.dart';
import 'package:zynk/core/reminders/reminder_planner.dart';
import 'package:zynk/features/events/domain/planned_event.dart';
import 'package:zynk/features/profile/data/places_client.dart';
import 'package:zynk/features/profile/domain/routine.dart';
import 'package:zynk/features/profile/domain/user_profile.dart';
import 'package:zynk/features/supplements/domain/supplement.dart';
import 'package:zynk/features/tasks/domain/task.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

void main() {
  // Sunday 13 Dec 2026, 06:00.
  final now = DateTime(2026, 12, 13, 6);
  const gym = GymPlace(name: 'Smart Fit', placeId: 'abc');
  final profile = UserProfile(
    fullName: 'Patricio Test',
    occupation: Occupation.studentWorker,
    trains: true,
    trainingDays: const [1, 3],
    trainingPlan: const {1: 'Pecho', 3: 'Piernas'},
    trainingTime: const TimeOfDay(hour: 19, minute: 0),
    gym: gym,
    classSchedule: const [
      WeeklySlot(
        weekday: 1,
        start: TimeOfDay(hour: 8, minute: 30),
        end: TimeOfDay(hour: 10, minute: 0),
        label: 'Cálculo',
        room: 'Sala 402',
        place: GymPlace(name: 'INACAP Santiago Centro'),
      ),
    ],
    evaluations: [
      SchoolEvaluation(
        id: 'e1',
        title: 'Prueba',
        subject: 'Cálculo',
        date: DateTime(2026, 12, 16),
        time: const TimeOfDay(hour: 10, minute: 0),
      ),
    ],
    workHours: const [
      WeeklySlot(
        weekday: 2,
        start: TimeOfDay(hour: 14, minute: 0),
        end: TimeOfDay(hour: 20, minute: 0),
      ),
    ],
  );

  List<PlannedReminder> plan({
    UserProfile? p,
    List<Task> tasks = const [],
    List<PlannedEvent> events = const [],
    List<Supplement> supplements = const [],
    bool Function(String, DateTime)? logged,
  }) => planReminders(
    now: now,
    profile: p ?? profile,
    tasks: tasks,
    events: events,
    supplements: supplements,
    isDoseLogged: logged ?? (_, _) => false,
  );

  test('training days remind the routine and the gym', () {
    final training = plan().where((r) => r.kind == ReminderKind.training);
    expect(training.first.title, 'Hoy te toca pecho en Smart Fit');
    expect(training.first.at, DateTime(2026, 12, 14, 18));
    expect(
      training.map((r) => r.title),
      contains('Hoy te toca piernas en Smart Fit'),
    );
    expect(
      plan(p: profile.withTempMode(TempMode.restDay))
          .where((r) => r.kind == ReminderKind.training),
      isEmpty,
    );
  });

  test('classes and evaluations are reminded ahead of time', () {
    final reminders = plan();
    final cls = reminders.firstWhere((r) => r.kind == ReminderKind.classSlot);
    expect(cls.title, 'Clase de Cálculo en 15 minutos');
    expect(cls.at, DateTime(2026, 12, 14, 8, 15));
    final evals = reminders
        .where((r) => r.kind == ReminderKind.evaluation)
        .map((r) => (r.at, r.title))
        .toList();
    expect(
      evals,
      contains((DateTime(2026, 12, 15, 20), 'Mañana: Prueba · Cálculo')),
    );
    expect(
      evals,
      contains((DateTime(2026, 12, 16, 8), 'Hoy: Prueba · Cálculo')),
    );
  });

  test('done tasks and logged doses are not reminded', () {
    final task = Task(
      id: 't1',
      title: 'Pagar luz',
      due: DateTime(2026, 12, 13, 18),
      hasDueTime: true,
    );
    const vitamin = Supplement(
      id: 's1',
      name: 'Vitamina D',
      doseTimes: [TimeOfDay(hour: 9, minute: 0)],
    );
    final open = plan(tasks: [task], supplements: [vitamin]);
    expect(
      open.where((r) => r.kind == ReminderKind.task).single.at,
      DateTime(2026, 12, 13, 18),
    );
    // 13..19 Dec: the 7-day window ends before the dose on the 20th.
    expect(open.where((r) => r.kind == ReminderKind.supplement), hasLength(7));

    final closed = plan(
      tasks: [task.copyWith(completedAt: now)],
      supplements: [vitamin],
      logged: (id, at) => at.day == 13,
    );
    expect(closed.where((r) => r.kind == ReminderKind.task), isEmpty);
    expect(
      closed.where((r) => r.kind == ReminderKind.supplement),
      hasLength(6),
    );
  });

  test('events use their reminder offsets; nothing when reminders are off', () {
    final event = PlannedEvent(
      id: 'ev',
      title: 'Dentista',
      start: DateTime(2026, 12, 15, 16),
      reminders: const [60, 1440],
    );
    final times = plan(events: [event])
        .where((r) => r.kind == ReminderKind.event)
        .map((r) => r.at);
    expect(times, [DateTime(2026, 12, 14, 16), DateTime(2026, 12, 15, 15)]);
    expect(
      plan(p: profile.copyWith(remindersEnabled: false), events: [event]),
      isEmpty,
    );
  });

  test('the daily checklist mixes everything in time order', () {
    final agenda = buildDailyAgenda(
      day: DateTime(2026, 12, 14),
      now: now,
      profile: profile,
      tasks: [Task(id: 't', title: 'Leer', due: DateTime(2026, 12, 14))],
      events: const [],
      supplements: const [
        Supplement(
          id: 's',
          name: 'Creatina',
          moment: RoutineMoment.postWorkout,
        ),
      ],
      isDoseTaken: (_, _) => false,
    );
    expect(agenda.map((e) => e.kind), [
      AgendaKind.task,
      AgendaKind.classSlot,
      AgendaKind.training,
      AgendaKind.supplement,
    ]);
    expect(checklistLine(agenda.last), '☐ 20:15 Creatina');
  });

  test('Windows button arguments carry the action and the data', () {
    final a = PendingNotificationAction.fromResponse(
      const NotificationResponse(
        notificationResponseType:
            NotificationResponseType.selectedNotificationAction,
        payload: 'done|{"t":"task","id":"t1"}',
      ),
    );
    expect(a?.action, ReminderAction.done);
    expect(a?.data['id'], 't1');
    final tap = PendingNotificationAction.fromResponse(
      const NotificationResponse(
        notificationResponseType: NotificationResponseType.selectedNotification,
        payload: '{"t":"event","id":"e"}',
      ),
    );
    expect(tap?.action, ReminderAction.open);
  });

  test('Places results become gyms', () {
    final gyms = parsePlaces({
      'places': [
        {
          'id': 'ChIJ1',
          'displayName': {'text': 'Smart Fit Providencia'},
          'formattedAddress': 'Av. Providencia 123',
          'location': {'latitude': -33.42, 'longitude': -70.61},
        },
      ],
    });
    expect(gyms.single.name, 'Smart Fit Providencia');
    expect(gyms.single.placeId, 'ChIJ1');
    expect(gyms.single.mapsUrl.queryParameters['query_place_id'], 'ChIJ1');
  });

  test('profile routine answers survive a round trip', () {
    final back = UserProfile.fromJson(profile.toJson());
    expect(back.trainingPlan, {1: 'Pecho', 3: 'Piernas'});
    expect(back.gym, gym);
    expect(back.trainingTime, const TimeOfDay(hour: 19, minute: 0));
    expect(back.classSchedule.single.label, 'Cálculo');
    expect(back.evaluations.single.time, const TimeOfDay(hour: 10, minute: 0));
    expect(back.workHours.single.weekday, 2);
  });

  test('alarm items ring as alarms; classes say where they are', () {
    final reminders = plan(
      tasks: [
        Task(
          id: 't1',
          title: 'Pagar la luz',
          due: DateTime(2026, 12, 13, 18),
          hasDueTime: true,
          alarm: true,
        ),
        Task(
          id: 't2',
          title: 'Comprar pan',
          due: DateTime(2026, 12, 13, 19),
          hasDueTime: true,
        ),
      ],
    );
    final light = reminders.firstWhere((r) => r.title == 'Pagar la luz');
    final bread = reminders.firstWhere((r) => r.title == 'Comprar pan');
    expect(light.alarm, isTrue);
    expect(bread.alarm, isFalse);
    final cls = reminders.firstWhere((r) => r.kind == ReminderKind.classSlot);
    expect(cls.body, contains('Sala 402 · INACAP Santiago Centro'));

    final row = Task.fromRow(Task(id: 't1', title: 'x', alarm: true).toRow());
    expect(row.alarm, isTrue);
    final slot = WeeklySlot.fromJson(profile.classSchedule.first.toJson())!;
    expect(slot.room, 'Sala 402');
    expect(slot.place?.name, 'INACAP Santiago Centro');
  });
}
