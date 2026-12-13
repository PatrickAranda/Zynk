import 'dart:math';

final _random = Random.secure();

/// A random RFC 4122 version 4 UUID, so rows can be created offline and
/// still use the same id once they reach Supabase.
String newUuid() {
  final b = List<int>.generate(16, (_) => _random.nextInt(256));
  b[6] = (b[6] & 0x0f) | 0x40;
  b[8] = (b[8] & 0x3f) | 0x80;
  final hex = [for (final x in b) x.toRadixString(16).padLeft(2, '0')].join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
      '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
}

/// Stable positive 31-bit id for a string (FNV-1a), used for notification
/// ids that must stay the same between reschedules.
int stableId(String key) {
  var hash = 0x811c9dc5;
  for (final unit in key.codeUnits) {
    hash ^= unit;
    hash = (hash * 0x01000193) & 0xffffffff;
  }
  // Keep clear of the small fixed ids used for summary notifications.
  return (hash & 0x7fffffff) | 0x100;
}
