import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import '../../../core/services/loopback_oauth_server.dart';
import '../domain/external_event.dart';

/// Reads the user's Outlook / Windows calendar through Microsoft Graph.
///
/// OAuth 2.0 authorization code + PKCE as a public client (no secret): the
/// browser returns to a loopback server on this PC. The refresh token is
/// kept in the OS secure storage (DPAPI on Windows); access tokens only in
/// memory.
class MicrosoftCalendarClient {
  MicrosoftCalendarClient({
    required this.clientId,
    FlutterSecureStorage? storage,
    http.Client? httpClient,
    LoopbackOAuthServer? loopback,
  }) : _storage = storage ?? const FlutterSecureStorage(),
       _http = httpClient ?? http.Client(),
       _loopback =
           loopback ??
           LoopbackOAuthServer(
             port: 47684,
             callbackPath: '/calendar-callback',
             useLocalhostName: true,
           );

  final String clientId;
  final FlutterSecureStorage _storage;
  final http.Client _http;
  final LoopbackOAuthServer _loopback;

  static const _authority =
      'https://login.microsoftonline.com/common/oauth2/v2.0';
  static const _scopes = 'offline_access User.Read Calendars.Read';
  static const _refreshKey = 'ms_calendar.refresh_token';
  static const _accountKey = 'ms_calendar.account';

  String? _accessToken;
  DateTime? _accessExpiry;

  /// Signed-in account (email) or null when not connected.
  Future<String?> account() => _storage.read(key: _accountKey);

  /// Opens the Microsoft sign-in page and stores the refresh token.
  /// Returns the connected account's email.
  Future<String> connect() async {
    final verifier = pkceVerifier();
    final state = _random(24);
    final pendingCode = await _loopback.listen();
    final authorize = Uri.parse('$_authority/authorize').replace(
      queryParameters: {
        'client_id': clientId,
        'response_type': 'code',
        'redirect_uri': _loopback.redirectUrl,
        'response_mode': 'query',
        'scope': _scopes,
        'code_challenge': pkceChallenge(verifier),
        'code_challenge_method': 'S256',
        'state': state,
        'prompt': 'select_account',
      },
    );
    if (!await launchUrl(authorize, mode: LaunchMode.externalApplication)) {
      await _loopback.close();
      throw const MicrosoftCalendarException('No se pudo abrir el navegador.');
    }
    final code = await pendingCode;
    await _token({
      'grant_type': 'authorization_code',
      'code': code,
      'redirect_uri': _loopback.redirectUrl,
      'code_verifier': verifier,
    });
    final me = await _get(Uri.parse('https://graph.microsoft.com/v1.0/me'));
    final email =
        (me['mail'] ??
                me['userPrincipalName'] ??
                me['displayName'] ??
                'Outlook')
            as String;
    await _storage.write(key: _accountKey, value: email);
    return email;
  }

  Future<void> disconnect() async {
    _accessToken = null;
    _accessExpiry = null;
    await _storage.delete(key: _refreshKey);
    await _storage.delete(key: _accountKey);
  }

  /// Events (recurring ones expanded) between [from] and [to].
  Future<List<ExternalEvent>> events(DateTime from, DateTime to) async {
    var next = Uri.https('graph.microsoft.com', '/v1.0/me/calendarView', {
      'startDateTime': from.toUtc().toIso8601String(),
      'endDateTime': to.toUtc().toIso8601String(),
      r'$select': 'id,subject,start,end,isAllDay,location,isCancelled',
      r'$orderby': 'start/dateTime',
      r'$top': '100',
    });
    final out = <ExternalEvent>[];
    for (var page = 0; page < 10; page++) {
      final body = await _get(next, utc: true);
      out.addAll(parseGraphEvents(body));
      final link = body['@odata.nextLink'];
      if (link is! String) break;
      next = Uri.parse(link);
    }
    return out;
  }

  // --- Internals ---------------------------------------------------------------

  Future<Map<String, dynamic>> _get(Uri uri, {bool utc = false}) async {
    var res = await _send(uri, utc);
    if (res.statusCode == 401) {
      _accessToken = null;
      res = await _send(uri, utc);
    }
    if (res.statusCode != 200) {
      throw MicrosoftCalendarException('Outlook respondió ${res.statusCode}.');
    }
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  Future<http.Response> _send(Uri uri, bool utc) async {
    final token = await _validAccessToken();
    return _http.get(
      uri,
      headers: {
        'Authorization': 'Bearer $token',
        if (utc) 'Prefer': 'outlook.timezone="UTC"',
      },
    );
  }

  Future<String> _validAccessToken() async {
    final token = _accessToken;
    final expiry = _accessExpiry;
    if (token != null && expiry != null && DateTime.now().isBefore(expiry)) {
      return token;
    }
    final refresh = await _storage.read(key: _refreshKey);
    if (refresh == null) {
      throw const MicrosoftCalendarException('Conecta tu cuenta de Outlook.');
    }
    await _token({'grant_type': 'refresh_token', 'refresh_token': refresh});
    return _accessToken!;
  }

  Future<void> _token(Map<String, String> grant) async {
    final res = await _http.post(
      Uri.parse('$_authority/token'),
      body: {'client_id': clientId, 'scope': _scopes, ...grant},
    );
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    if (res.statusCode != 200) {
      if (body['error'] == 'invalid_grant') await disconnect();
      throw MicrosoftCalendarException(
        body['error_description'] as String? ?? 'Microsoft rechazó el acceso.',
      );
    }
    _accessToken = body['access_token'] as String;
    final seconds = (body['expires_in'] as num?)?.toInt() ?? 3600;
    _accessExpiry = DateTime.now().add(Duration(seconds: seconds - 120));
    final refresh = body['refresh_token'];
    if (refresh is String) {
      await _storage.write(key: _refreshKey, value: refresh);
    }
  }

  static String _random(int bytes) {
    final rnd = Random.secure();
    return base64Url
        .encode(List<int>.generate(bytes, (_) => rnd.nextInt(256)))
        .replaceAll('=', '');
  }

  /// RFC 7636 code verifier (43+ chars, URL-safe).
  static String pkceVerifier() => _random(48);

  /// RFC 7636 S256 challenge for [verifier].
  static String pkceChallenge(String verifier) => base64Url
      .encode(sha256.convert(ascii.encode(verifier)).bytes)
      .replaceAll('=', '');
}

/// Turns a Graph `calendarView` page (times requested in UTC) into events.
/// All-day events are floating dates and are kept as local midnights.
List<ExternalEvent> parseGraphEvents(Map<String, dynamic> body) {
  final values = body['value'];
  if (values is! List) return const [];
  DateTime? parse(Object? field, {required bool allDay}) {
    if (field is! Map) return null;
    final raw = field['dateTime'];
    if (raw is! String) return null;
    final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})T(\d{2}):(\d{2}):(\d{2})')
        .firstMatch(raw);
    if (m == null) return null;
    int g(int i) => int.parse(m.group(i)!);
    if (allDay) return DateTime(g(1), g(2), g(3));
    return DateTime.utc(g(1), g(2), g(3), g(4), g(5), g(6)).toLocal();
  }

  return [
    for (final v in values.whereType<Map>())
      if (v['isCancelled'] != true)
        if (parse(v['start'], allDay: v['isAllDay'] == true) case final start?)
          ExternalEvent(
            id: 'outlook:${v['id']}',
            title: (v['subject'] as String?)?.trim().isNotEmpty == true
                ? (v['subject'] as String).trim()
                : '(Sin título)',
            start: start,
            end: parse(v['end'], allDay: v['isAllDay'] == true) ?? start,
            allDay: v['isAllDay'] == true,
            location: switch (v['location']) {
              {'displayName': final String name} when name.isNotEmpty => name,
              _ => null,
            },
            calendarName: 'Outlook',
            source: ExternalSource.microsoft,
          ),
  ];
}

class MicrosoftCalendarException implements Exception {
  const MicrosoftCalendarException(this.message);

  final String message;

  @override
  String toString() => message;
}
