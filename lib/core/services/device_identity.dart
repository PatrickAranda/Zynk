import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'local_store.dart';

const _deviceIdKey = 'device.id.v1';

/// A random id for this app install, created once and kept in local storage.
///
/// Lets synced rows say which device wrote them without reading any
/// hardware identifier.
final deviceIdProvider = Provider<String>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  final existing = prefs.getString(_deviceIdKey);
  if (existing != null && existing.length >= 8) return existing;
  final random = Random.secure();
  final id = List.generate(
    16,
    (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ).join();
  prefs.setString(_deviceIdKey, id);
  return id;
});
