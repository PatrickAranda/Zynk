import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../../../core/config/env.dart';
import '../domain/routine.dart';

/// Finds gyms with the Google Maps Places API (New) Text Search.
///
/// Needs `GOOGLE_MAPS_API_KEY` in `config/dev.json`, restricted to the
/// Places API (New). Without a key the profile still lets the user type the
/// gym and open the search in Google Maps.
class PlacesClient {
  PlacesClient({http.Client? httpClient, String? apiKey})
    : _http = httpClient ?? http.Client(),
      _apiKey = apiKey ?? Env.googleMapsApiKey;

  static final _endpoint = Uri.parse(
    'https://places.googleapis.com/v1/places:searchText',
  );

  final http.Client _http;
  final String _apiKey;

  bool get enabled => _apiKey.isNotEmpty;

  /// Gyms matching [query] (e.g. "Smart Fit Providencia").
  Future<List<GymPlace>> searchGyms(String query) =>
      searchPlaces(query, includedType: 'gym');

  /// Places matching [query], optionally of one Google Maps type (e.g.
  /// `gym`). Schools, universities and institutes use different types, so
  /// they are searched by text alone.
  Future<List<GymPlace>> searchPlaces(
    String query, {
    String? includedType,
  }) async {
    if (!enabled || query.trim().length < 2) return const [];
    final response = await _http.post(
      _endpoint,
      headers: {
        'Content-Type': 'application/json',
        'X-Goog-Api-Key': _apiKey,
        'X-Goog-FieldMask': 'places.id,places.displayName,places.formattedAddress,places.location',
      },
      body: jsonEncode({
        'textQuery': query.trim(),
        'includedType': ?includedType,
        'languageCode': 'es',
        'regionCode': 'CL',
        'pageSize': 8,
      }),
    );
    if (response.statusCode != 200) {
      throw PlacesException(response.statusCode, response.body);
    }
    return parsePlaces(jsonDecode(utf8.decode(response.bodyBytes)));
  }
}

/// Reads a Text Search response.
List<GymPlace> parsePlaces(Object? json) {
  if (json is! Map) return const [];
  final places = json['places'];
  if (places is! List) return const [];
  return [
    for (final p in places)
      if (p is Map && p['displayName'] is Map)
        GymPlace(
          name: '${(p['displayName'] as Map)['text'] ?? ''}',
          address: p['formattedAddress'] as String?,
          placeId: p['id'] as String?,
          lat: ((p['location'] as Map?)?['latitude'] as num?)?.toDouble(),
          lng: ((p['location'] as Map?)?['longitude'] as num?)?.toDouble(),
        ),
  ].where((g) => g.name.isNotEmpty).toList();
}

class PlacesException implements Exception {
  PlacesException(this.statusCode, this.body);

  final int statusCode;
  final String body;

  @override
  String toString() => 'PlacesException($statusCode): $body';
}

final placesClientProvider = Provider<PlacesClient>((ref) => PlacesClient());
