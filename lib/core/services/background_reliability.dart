import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show debugPrint, kIsWeb;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Android only: whether Zynk is left out of battery optimisation, so its
/// alarms and notifications keep working with the phone unplugged and
/// asleep. On other platforms everything reports as fine.
class BackgroundReliability {
  const BackgroundReliability();

  static const _channel = MethodChannel('zynk/background');

  bool get supported => !kIsWeb && Platform.isAndroid;

  Future<bool> isUnrestricted() async {
    if (!supported) return true;
    try {
      return await _channel.invokeMethod<bool>(
            'isIgnoringBatteryOptimizations',
          ) ??
          true;
    } on PlatformException catch (e) {
      debugPrint('Battery check failed: $e');
      return true;
    } on MissingPluginException {
      return true;
    }
  }

  /// Shows the system dialog "Allow Zynk to run in background?".
  Future<void> requestUnrestricted() async {
    if (!supported) return;
    try {
      await _channel.invokeMethod<bool>('requestIgnoreBatteryOptimizations');
    } on PlatformException catch (e) {
      debugPrint('Battery request failed: $e');
    } on MissingPluginException {
      return;
    }
  }

  /// Opens the battery settings (for OEM "autostart" / "never sleeping").
  Future<void> openSettings() async {
    if (!supported) return;
    try {
      await _channel.invokeMethod<bool>('openBatterySettings');
    } on PlatformException catch (e) {
      debugPrint('Battery settings failed: $e');
    } on MissingPluginException {
      return;
    }
  }
}

final backgroundReliabilityProvider = Provider<BackgroundReliability>(
  (ref) => const BackgroundReliability(),
);

/// Re-checked when Settings opens and after returning from the system page.
final unrestrictedBackgroundProvider = FutureProvider.autoDispose<bool>(
  (ref) => ref.watch(backgroundReliabilityProvider).isUnrestricted(),
);
