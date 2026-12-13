import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Whether OAuth should return through a local loopback server instead of a
/// custom URL scheme. Windows desktop has no registered `zynk://` handler, so
/// the browser redirects to `http://127.0.0.1` where the app is listening.
final useLoopbackOAuthProvider = Provider<bool>(
  (ref) => !kIsWeb && Platform.isWindows,
);
