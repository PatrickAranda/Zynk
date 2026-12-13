import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:zynk/core/services/loopback_oauth_server.dart';

Future<String> _get(Uri uri) async {
  final client = HttpClient();
  try {
    final res = await (await client.getUrl(uri)).close();
    return await res.transform(const SystemEncoding().decoder).join();
  } finally {
    client.close();
  }
}

void main() {
  // A port unlikely to clash with the app's default during tests.
  const port = 47699;

  test('returns the code from the callback and answers the browser', () async {
    final server = LoopbackOAuthServer(port: port);
    final pending = await server.listen();

    final page = await _get(Uri.parse('${server.redirectUrl}?code=abc123'));

    expect(await pending, 'abc123');
    expect(page, contains('volver a Zynk'));
    expect(server.redirectUrl, 'http://127.0.0.1:$port/login-callback');
  });

  test('ignores other paths and fails on an OAuth error', () async {
    final server = LoopbackOAuthServer(port: port);
    final pending = await server.listen();
    final failure = expectLater(
      pending,
      throwsA(isA<LoopbackOAuthException>()),
    );

    await _get(Uri.parse('http://127.0.0.1:$port/favicon.ico'));
    await _get(Uri.parse('${server.redirectUrl}?error=access_denied'));

    await failure;
  });

  test('times out when the browser never comes back', () async {
    final server = LoopbackOAuthServer(port: port);
    final pending = await server.listen(
      timeout: const Duration(milliseconds: 50),
    );
    await expectLater(pending, throwsA(isA<LoopbackOAuthException>()));
  });
}
