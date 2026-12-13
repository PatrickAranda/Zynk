import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Receives the OAuth redirect on desktop through a short-lived HTTP server
/// bound to the loopback interface.
///
/// The redirect URL must be allowed in Supabase (Authentication → URL
/// Configuration → Redirect URLs): `http://127.0.0.1:47683/**`.
class LoopbackOAuthServer {
  LoopbackOAuthServer({
    this.port = defaultPort,
    this.callbackPath = defaultCallbackPath,
    this.useLocalhostName = false,
  });

  static const defaultPort = 47683;
  static const defaultCallbackPath = '/login-callback';

  final int port;
  final String callbackPath;

  /// Redirect to `http://localhost` instead of `127.0.0.1` (Microsoft only
  /// ignores the port for `localhost`). The server then also listens on the
  /// IPv6 loopback, since browsers may resolve `localhost` to `::1`.
  final bool useLocalhostName;

  final List<HttpServer> _servers = [];

  String get redirectUrl =>
      'http://${useLocalhostName ? 'localhost' : '127.0.0.1'}:$port$callbackPath';

  /// Starts listening and returns a future that completes with the `code`
  /// query parameter of the first callback request.
  ///
  /// Binding happens before this method returns, so the browser can be
  /// launched right after awaiting it. A previous pending listen is closed.
  Future<Future<String>> listen({
    Duration timeout = const Duration(minutes: 5),
  }) async {
    await close();
    final servers = [await HttpServer.bind(InternetAddress.loopbackIPv4, port)];
    if (useLocalhostName) {
      try {
        servers.add(await HttpServer.bind(InternetAddress.loopbackIPv6, port));
      } on SocketException {
        // No IPv6 on this machine: 127.0.0.1 is enough.
      }
    }
    _servers.addAll(servers);
    return _waitForCode(servers, timeout);
  }

  Future<String> _waitForCode(
    List<HttpServer> servers,
    Duration timeout,
  ) async {
    final requests = StreamController<HttpRequest>();
    var open = servers.length;
    final subs = [
      for (final s in servers)
        s.listen(
          requests.add,
          onError: requests.addError,
          onDone: () {
            if (--open == 0) requests.close();
          },
        ),
    ];
    try {
      await for (final request in requests.stream.timeout(timeout)) {
        if (request.uri.path != callbackPath) {
          request.response.statusCode = HttpStatus.notFound;
          await request.response.close();
          continue;
        }
        final params = request.uri.queryParameters;
        final code = params['code'];
        await _respond(request, success: code != null);
        if (code != null) return code;
        throw LoopbackOAuthException(
          params['error_description'] ?? params['error'] ?? 'Login cancelado',
        );
      }
      throw const LoopbackOAuthException('Login cancelado');
    } on TimeoutException {
      throw const LoopbackOAuthException('El login tardó demasiado');
    } finally {
      for (final sub in subs) {
        await sub.cancel();
      }
      for (final s in servers) {
        await s.close(force: true);
        _servers.remove(s);
      }
      await requests.close();
    }
  }

  Future<void> _respond(HttpRequest request, {required bool success}) async {
    final message = success
        ? 'Listo. Ya puedes cerrar esta pestaña y volver a Zynk.'
        : 'No se pudo iniciar sesión. Vuelve a Zynk e inténtalo de nuevo.';
    request.response
      ..statusCode = HttpStatus.ok
      ..headers.contentType = ContentType.html
      ..write(
        '<!doctype html><html lang="es"><meta charset="utf-8">'
        '<title>Zynk</title>'
        '<body style="font-family:system-ui;display:grid;place-items:center;'
        'height:100vh;margin:0"><p>$message</p></body></html>',
      );
    await request.response.close();
  }

  /// Stops a pending listen, if any.
  Future<void> close() async {
    final servers = [..._servers];
    _servers.clear();
    for (final s in servers) {
      await s.close(force: true);
    }
  }
}

class LoopbackOAuthException implements Exception {
  const LoopbackOAuthException(this.message);

  final String message;

  @override
  String toString() => message;
}

final loopbackOAuthServerProvider = Provider<LoopbackOAuthServer>((ref) {
  final server = LoopbackOAuthServer();
  ref.onDispose(server.close);
  return server;
});
