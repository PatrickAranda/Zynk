import 'package:material_ui/material_ui.dart';

/// A place to ask the weather for.
@immutable
class GeoPoint {
  const GeoPoint(this.lat, this.lng);

  final double lat;
  final double lng;

  /// About 1 km of precision: enough for the weather, kinder to privacy.
  GeoPoint get rounded => GeoPoint(
    (lat * 100).roundToDouble() / 100,
    (lng * 100).roundToDouble() / 100,
  );

  Map<String, Object?> toJson() => {'lat': lat, 'lng': lng};

  static GeoPoint? fromJson(Object? v) {
    if (v is! Map) return null;
    final lat = (v['lat'] as num?)?.toDouble();
    final lng = (v['lng'] as num?)?.toDouble();
    if (lat == null || lng == null) return null;
    return GeoPoint(lat, lng);
  }
}

/// Where the location used for the weather came from.
enum LocationSource {
  /// The device's location, just now.
  live,

  /// The last location saved (geolocation off or denied).
  saved,

  /// The user's school or gym from the profile.
  profile,
}

/// Current conditions from Open-Meteo.
@immutable
class WeatherSnapshot {
  const WeatherSnapshot({
    required this.temperature,
    required this.code,
    required this.isDay,
    required this.fetchedAt,
    this.max,
    this.min,
    this.source = LocationSource.live,
  });

  final double temperature;

  /// WMO weather code.
  final int code;
  final bool isDay;
  final double? max;
  final double? min;
  final DateTime fetchedAt;
  final LocationSource source;

  String get label => describeWeather(code).$1;
  IconData get icon => describeWeather(code, isDay: isDay).$2;

  String get temperatureLabel => '${temperature.round()}°';

  WeatherSnapshot withSource(LocationSource s) => WeatherSnapshot(
    temperature: temperature,
    code: code,
    isDay: isDay,
    fetchedAt: fetchedAt,
    max: max,
    min: min,
    source: s,
  );

  /// Parses `/v1/forecast?current=temperature_2m,weather_code,is_day&daily=
  /// temperature_2m_max,temperature_2m_min`.
  static WeatherSnapshot? fromOpenMeteo(Object? json, {DateTime? now}) {
    if (json is! Map) return null;
    final current = json['current'];
    if (current is! Map) return null;
    final temp = (current['temperature_2m'] as num?)?.toDouble();
    final code = (current['weather_code'] as num?)?.toInt();
    if (temp == null || code == null) return null;
    double? first(Object? list) => list is List && list.isNotEmpty
        ? (list.first as num?)?.toDouble()
        : null;
    final daily = json['daily'];
    return WeatherSnapshot(
      temperature: temp,
      code: code,
      isDay: current['is_day'] != 0,
      max: daily is Map ? first(daily['temperature_2m_max']) : null,
      min: daily is Map ? first(daily['temperature_2m_min']) : null,
      fetchedAt: now ?? DateTime.now(),
    );
  }

  Map<String, Object?> toJson() => {
    'temperature': temperature,
    'code': code,
    'is_day': isDay,
    'max': max,
    'min': min,
    'fetched_at': fetchedAt.toUtc().toIso8601String(),
    'source': source.name,
  };

  static WeatherSnapshot? fromJson(Object? v) {
    if (v is! Map) return null;
    final temp = (v['temperature'] as num?)?.toDouble();
    final code = (v['code'] as num?)?.toInt();
    final at = DateTime.tryParse('${v['fetched_at']}');
    if (temp == null || code == null || at == null) return null;
    return WeatherSnapshot(
      temperature: temp,
      code: code,
      isDay: v['is_day'] != false,
      max: (v['max'] as num?)?.toDouble(),
      min: (v['min'] as num?)?.toDouble(),
      fetchedAt: at.toLocal(),
      source: LocationSource.values.firstWhere(
        (s) => s.name == v['source'],
        orElse: () => LocationSource.saved,
      ),
    );
  }
}

/// Spanish label and icon for a WMO weather code.
(String, IconData) describeWeather(int code, {bool isDay = true}) =>
    switch (code) {
      0 => (
        'Despejado',
        isDay ? Icons.wb_sunny_outlined : Icons.nights_stay_outlined,
      ),
      1 => (
        'Mayormente despejado',
        isDay ? Icons.wb_sunny_outlined : Icons.nights_stay_outlined,
      ),
      2 => ('Parcialmente nublado', Icons.wb_cloudy_outlined),
      3 => ('Nublado', Icons.cloud_outlined),
      45 || 48 => ('Neblina', Icons.foggy),
      >= 51 && <= 57 => ('Llovizna', Icons.grain),
      >= 61 && <= 67 || >= 80 && <= 82 => ('Lluvia', Icons.umbrella_outlined),
      >= 71 && <= 77 || 85 || 86 => ('Nieve', Icons.ac_unit),
      >= 95 && <= 99 => ('Tormenta', Icons.thunderstorm),
      _ => ('Clima', Icons.wb_cloudy_outlined),
    };
