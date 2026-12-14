import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/profile/presentation/profile_controller.dart';
import '../services/local_store.dart';
import '../services/location_service.dart';
import 'weather.dart';

/// Current weather for the "Hoy" hero card.
///
/// Uses the device location when it can and saves it; when geolocation is
/// off or denied it falls back to the last saved location (then the school
/// or gym in the profile). The last reading is cached, so the card shows
/// something at once and offline. Refreshes every 30 minutes.
class WeatherController extends Notifier<WeatherSnapshot?> {
  static const _cacheKey = 'weather.v1.last';
  static const _locationKey = 'weather.v1.location';
  static const refreshEvery = Duration(minutes: 30);

  SharedPreferences get _prefs => ref.read(sharedPreferencesProvider);
  bool _loading = false;

  @override
  WeatherSnapshot? build() {
    final timer = Timer.periodic(refreshEvery, (_) => refresh());
    ref.onDispose(timer.cancel);
    final cached = WeatherSnapshot.fromJson(
      _decode(_prefs.getString(_cacheKey)),
    );
    final stale =
        cached == null ||
        DateTime.now().difference(cached.fetchedAt) > refreshEvery;
    if (stale) Future.microtask(refresh);
    return cached;
  }

  static Object? _decode(String? s) {
    if (s == null) return null;
    try {
      return jsonDecode(s);
    } catch (_) {
      return null;
    }
  }

  /// The last location saved, if any.
  GeoPoint? get savedLocation =>
      GeoPoint.fromJson(_decode(_prefs.getString(_locationKey)));

  Future<void> refresh() async {
    if (_loading) return;
    _loading = true;
    try {
      final (point, source) = await _locate();
      if (point == null) return;
      final snapshot = await _fetch(point.rounded);
      if (snapshot == null || !ref.mounted) return;
      final next = snapshot.withSource(source);
      state = next;
      await _prefs.setString(_cacheKey, jsonEncode(next.toJson()));
    } catch (e) {
      debugPrint('Weather refresh failed: $e');
    } finally {
      _loading = false;
    }
  }

  Future<(GeoPoint?, LocationSource)> _locate() async {
    final live = await ref.read(locationServiceProvider).current();
    if (live != null) {
      await _prefs.setString(_locationKey, jsonEncode(live.toJson()));
      return (live, LocationSource.live);
    }
    final saved = savedLocation;
    if (saved != null) return (saved, LocationSource.saved);
    final profile = ref.read(profileControllerProvider).profile;
    for (final place in [
      for (final c in profile.classSchedule) c.place,
      profile.gym,
    ]) {
      if (place?.lat != null && place?.lng != null) {
        return (GeoPoint(place!.lat!, place.lng!), LocationSource.profile);
      }
    }
    return (null, LocationSource.saved);
  }

  Future<WeatherSnapshot?> _fetch(GeoPoint p) async {
    final uri = Uri.https('api.open-meteo.com', '/v1/forecast', {
      'latitude': '${p.lat}',
      'longitude': '${p.lng}',
      'current': 'temperature_2m,weather_code,is_day',
      'daily': 'temperature_2m_max,temperature_2m_min',
      'forecast_days': '1',
      'timezone': 'auto',
    });
    final res = await http.get(uri).timeout(const Duration(seconds: 12));
    if (res.statusCode != 200) return null;
    return WeatherSnapshot.fromOpenMeteo(jsonDecode(res.body));
  }
}

final weatherProvider = NotifierProvider<WeatherController, WeatherSnapshot?>(
  WeatherController.new,
);
