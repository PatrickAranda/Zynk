import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zynk/features/profile/domain/user_profile.dart';
import 'package:zynk/features/supplements/domain/supplement.dart';

void main() {
  const profile = UserProfile(
    trains: true,
    trainingDays: [1, 3, 5],
    wakeTime: TimeOfDay(hour: 7, minute: 0),
    sleepTime: TimeOfDay(hour: 23, minute: 0),
    trainingTime: TimeOfDay(hour: 19, minute: 0),
  );

  test('routine moments follow the profile', () {
    expect(
      RoutineMoment.fasting.timeFor(profile),
      const TimeOfDay(hour: 7, minute: 15),
    );
    expect(
      RoutineMoment.preWorkout.timeFor(profile),
      const TimeOfDay(hour: 18, minute: 30),
    );
    expect(
      RoutineMoment.postWorkout.timeFor(profile),
      const TimeOfDay(hour: 20, minute: 15),
    );
    expect(
      RoutineMoment.bedtime.timeFor(profile),
      const TimeOfDay(hour: 22, minute: 30),
    );
  });

  test('training-only supplements skip rest days and the rest-day mode', () {
    const creatine = Supplement(
      id: 's',
      name: 'Creatina',
      moment: RoutineMoment.postWorkout,
      rule: ScheduleRule.trainingOnly,
    );
    final monday = DateTime(2026, 12, 14);
    final tuesday = DateTime(2026, 12, 15);
    expect(creatine.dosesOn(monday, profile), [DateTime(2026, 12, 14, 20, 15)]);
    expect(creatine.dosesOn(tuesday, profile), isEmpty);
    expect(
      creatine.dosesOn(monday, profile.withTempMode(TempMode.restDay)),
      isEmpty,
    );
  });

  test('medication with several fixed doses round-trips', () {
    const med = Supplement(
      id: 'm',
      name: 'Amoxicilina',
      kind: SupplementKind.medication,
      amount: 500,
      unit: 'mg',
      format: DoseFormat.tablet,
      doseTimes: [
        TimeOfDay(hour: 8, minute: 0),
        TimeOfDay(hour: 16, minute: 0),
        TimeOfDay(hour: 0, minute: 0),
      ],
      stock: 21,
    );
    final back = Supplement.fromRow(med.toRow());
    expect(back.kind, SupplementKind.medication);
    expect(back.doseLabel, '500 mg');
    expect(back.timesFor(profile).first, const TimeOfDay(hour: 0, minute: 0));
    expect(back.dosesOn(DateTime(2026, 12, 15), profile), hasLength(3));
  });

  test('a dose has the same log id on every device', () {
    final at = DateTime.utc(2026, 12, 14, 11);
    expect(
      SupplementLog.idFor('s', at),
      SupplementLog.idFor('s', at.toLocal()),
    );
    expect(
      SupplementLog.idFor('s', at),
      isNot(SupplementLog.idFor('s', at.add(const Duration(hours: 1)))),
    );
    expect(
      RegExp(
        r'^[0-9a-f]{8}-[0-9a-f]{4}-5[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
      ).hasMatch(SupplementLog.idFor('s', at)),
      isTrue,
    );
  });
}
