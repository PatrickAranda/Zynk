import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Whether OAuth should return through a local loopback server instead of a
/// custom URL scheme. Windows desktop has no registered `zynk://` handler, so
/// the browser redirects to `http://127.0.0.1` where the app is listening.
final useLoopbackOAuthProvider = Provider<bool>(
  (ref) => !kIsWeb && Platform.isWindows,
);

/// Whether the OS exposes its calendars to apps. Android does (Calendar
/// Provider, which includes every Google/Outlook/Samsung account on the
/// phone); Windows doesn't for unpackaged desktop apps, so there Zynk talks
/// to Outlook / Windows Calendar through Microsoft Graph instead.
final supportsDeviceCalendarProvider = Provider<bool>(
  (ref) => !kIsWeb && Platform.isAndroid,
);

/// Whether to offer the direct Outlook / Windows Calendar connection.
final supportsMicrosoftCalendarProvider = Provider<bool>(
  (ref) => !kIsWeb && Platform.isWindows,
);

/// Value for `supplement_logs.device_origin`.
final deviceOriginProvider = Provider<String?>((ref) {
  if (kIsWeb) return null;
  if (Platform.isAndroid) return 'android';
  if (Platform.isWindows) return 'windows';
  return null;
});

/// Whether this platform shows a persistent "today" checklist notification.
final supportsOngoingNotificationProvider = Provider<bool>(
  (ref) => !kIsWeb && Platform.isAndroid,
);
