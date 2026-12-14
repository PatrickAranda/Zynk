import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zynk/core/weather/weather.dart';

void main() {
  test('Open-Meteo current weather is parsed and described in Spanish', () {
    final w = WeatherSnapshot.fromOpenMeteo({
      'current': {'temperature_2m': 23.6, 'weather_code': 2, 'is_day': 1},
      'daily': {
        'temperature_2m_max': [28.1],
        'temperature_2m_min': [11.4],
      },
    }, now: DateTime(2026, 12, 14, 17))!;
    expect(w.temperatureLabel, '24°');
    expect(w.label, 'Parcialmente nublado');
    expect(w.max, 28.1);
    expect(w.min, 11.4);
    expect(WeatherSnapshot.fromOpenMeteo({'current': {}}), isNull);
  });

  test('the cached reading keeps where its location came from', () {
    final w = WeatherSnapshot(
      temperature: 18,
      code: 61,
      isDay: false,
      fetchedAt: DateTime(2026, 12, 14, 22),
    ).withSource(LocationSource.saved);
    final back = WeatherSnapshot.fromJson(w.toJson())!;
    expect(back.source, LocationSource.saved);
    expect(back.label, 'Lluvia');
    expect(back.fetchedAt, DateTime(2026, 12, 14, 22));
  });

  test('codes map to icons, night included', () {
    expect(describeWeather(0, isDay: false).$2, Icons.nights_stay_outlined);
    expect(describeWeather(95).$1, 'Tormenta');
    expect(describeWeather(73).$1, 'Nieve');
  });

  test('locations are rounded to about 1 km before asking', () {
    final p = const GeoPoint(-33.391234, -70.701987).rounded;
    expect(p.lat, -33.39);
    expect(p.lng, -70.7);
  });
}
