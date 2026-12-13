import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zynk/core/services/secret_store.dart';

/// Reversible stand-in for DPAPI (XOR), enough to check the store logic.
class _XorCipher implements SecretCipher {
  @override
  Uint8List encrypt(Uint8List plain) =>
      Uint8List.fromList([for (final b in plain) b ^ 0x5A]);

  @override
  Uint8List decrypt(Uint8List sealed) {
    if (sealed.isEmpty) throw StateError('bad');
    return encrypt(sealed);
  }
}

void main() {
  test(
    'round trips, never stores plain text, drops unreadable values',
    () async {
      SharedPreferences.setMockInitialValues({'secret.broken': ''});
      final prefs = await SharedPreferences.getInstance();
      final store = SecretStore(prefs, _XorCipher());

      await store.write('token', 'refresh-123');
      expect(await store.read('token'), 'refresh-123');
      expect(prefs.getString('secret.token'), isNot(contains('refresh')));

      expect(await store.read('broken'), isNull);
      expect(prefs.containsKey('secret.broken'), isFalse);

      await store.delete('token');
      expect(await store.read('token'), isNull);
    },
  );
}
