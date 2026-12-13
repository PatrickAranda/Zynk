import 'dart:convert';

import 'package:http/http.dart' as http;

/// Reads extra profile fields from the Google People API with the OAuth
/// access token Supabase returns right after a Google sign-in.
///
/// Requires the People API enabled in Google Cloud and the
/// `user.birthday.read` scope (see docs/supabase-setup.md).
class GooglePeopleClient {
  GooglePeopleClient({http.Client? client}) : _http = client ?? http.Client();

  final http.Client _http;

  Future<DateTime?> fetchBirthday(String accessToken) async {
    final res = await _http.get(
      Uri.https('people.googleapis.com', '/v1/people/me', {
        'personFields': 'birthdays',
      }),
      headers: {'Authorization': 'Bearer $accessToken'},
    );
    if (res.statusCode != 200) return null;
    return parseGoogleBirthday(jsonDecode(res.body));
  }
}

/// Picks a full birth date (year, month, day) from a People API `person`,
/// preferring the primary entry. Returns null when Google only knows part of
/// it (e.g. no year).
DateTime? parseGoogleBirthday(Object? person) {
  if (person is! Map) return null;
  final list = person['birthdays'];
  if (list is! List) return null;
  final entries = list.whereType<Map>().toList()
    ..sort((a, b) {
      bool primary(Map m) => (m['metadata'] as Map?)?['primary'] == true;
      return (primary(b) ? 1 : 0) - (primary(a) ? 1 : 0);
    });
  for (final e in entries) {
    final date = e['date'];
    if (date is! Map) continue;
    final y = date['year'], m = date['month'], d = date['day'];
    if (y is int && m is int && d is int && y > 1900) {
      return DateTime(y, m, d);
    }
  }
  return null;
}
