import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zynk/features/profile/domain/user_profile.dart';
import 'package:zynk/features/supplements/domain/supplement.dart';

void main() {
  const profile = UserProfile();

  test('the dose label shows amount, unit and strength', () {
    expect(
      const Supplement(
        id: 'a',
        name: 'Creatina',
        format: DoseFormat.powder,
        amount: 1,
        unit: 'scoop',
        strength: '15 g',
      ).doseLabel,
      '1 scoop (15 g)',
    );
    expect(
      const Supplement(id: 'b', name: 'Omega 3', amount: 2).doseLabel,
      '2 cáps.',
    );
    expect(
      const Supplement(
        id: 'c',
        name: 'Vitamina D',
        format: DoseFormat.drops,
        amount: 1.5,
        unit: 'gotas',
      ).doseLabel,
      '1,5 gotas',
    );
    // Older entries wrote the content in the unit field.
    expect(
      const Supplement(
        id: 'd',
        name: 'Proteína',
        amount: 1,
        unit: '32g',
      ).doseLabel,
      '1 × 32g',
    );
  });

  test('a treatment stops after its last day and keeps its fields', () {
    final s = Supplement(
      id: 'm',
      name: 'Amoxicilina',
      kind: SupplementKind.medication,
      format: DoseFormat.tablet,
      amount: 1,
      strength: '500 mg',
      doseTimes: const [
        TimeOfDay(hour: 8, minute: 0),
        TimeOfDay(hour: 16, minute: 0),
        TimeOfDay(hour: 0, minute: 0),
      ],
      endsOn: DateTime(2026, 12, 20),
    );
    expect(s.dosesOn(DateTime(2026, 12, 20), profile), hasLength(3));
    expect(s.dosesOn(DateTime(2026, 12, 21), profile), isEmpty);
    final back = Supplement.fromRow(s.toRow());
    expect(back.endsOn, DateTime(2026, 12, 20));
    expect(back.strength, '500 mg');
  });

  test('stock lasts for an estimate of days', () {
    const s = Supplement(
      id: 's',
      name: 'Magnesio',
      amount: 2,
      stock: 30,
      doseTimes: [TimeOfDay(hour: 22, minute: 0)],
    );
    expect(s.stockDaysLeft(profile), 15);
    expect(
      const Supplement(id: 'x', name: 'Sin stock').stockDaysLeft(profile),
      isNull,
    );
  });
}
