import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Receives the OAuth redirect on desktop through a short-lived HTTP server
/// bound to the loopback interface.
///
/// The redirect URL must be allowed in Supabase (Authentication → URL
/// Configuration → Redirect URLs): `http://127.0.0.1:47683/**`.
class LoopbackOAuthServer {
  LoopbackOAuthServer({this.port = defaultPort});

  static const defaultPort = 47683;
  static const callbackPath = '/login-callback';

  final int port;
  HttpServer? _server;

  String get redirectUrl => 'http://127.0.0.1:$port$callbackPath';

  /// Starts listening and returns a future that completes with the `code`
  /// query parameter of the first callback request.
  ///
  /// Binding happens before this method returns, so the browser can be
  /// launched right after awaiting it. A previous pending listen is closed.
  Future<Future<String>> listen({
    Duration timeout = const Duration(minutes: 5),
  }) async {
    await close();
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, port);
    _server = server;
    return _waitForCode(server, timeout);
  }

  Future<String> _waitForCode(HttpServer server, Duration timeout) async {
    try {
      await for (final request in server.timeout(timeout)) {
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
      await server.close(force: true);
      if (identical(_server, server)) _server = null;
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
    final server = _server;
    _server = null;
    await server?.close(force: true);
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
