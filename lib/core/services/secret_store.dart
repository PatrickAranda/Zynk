import 'dart:convert';
import 'dart:io' show Platform;
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'local_store.dart';
import 'windows_dpapi.dart';

/// Encrypts and decrypts small secrets for this device.
abstract interface class SecretCipher {
  Uint8List encrypt(Uint8List plain);
  Uint8List decrypt(Uint8List sealed);
}

/// DPAPI: only the current Windows user on this PC can decrypt.
class DpapiCipher implements SecretCipher {
  const DpapiCipher();

  @override
  Uint8List encrypt(Uint8List plain) => WindowsDpapi.protect(plain);

  @override
  Uint8List decrypt(Uint8List sealed) => WindowsDpapi.unprotect(sealed);
}

/// Small key/value store for tokens. Values are encrypted with [SecretCipher]
/// before they reach `shared_preferences`; a value that cannot be decrypted
/// (copied from another PC or user) reads as missing.
class SecretStore {
  SecretStore(this._prefs, this._cipher);

  final SharedPreferences _prefs;
  final SecretCipher _cipher;

  String _key(String key) => 'secret.$key';

  Future<void> write(String key, String value) => _prefs.setString(
    _key(key),
    base64Encode(_cipher.encrypt(utf8.encode(value))),
  );

  Future<String?> read(String key) async {
    final raw = _prefs.getString(_key(key));
    if (raw == null) return null;
    try {
      return utf8.decode(_cipher.decrypt(base64Decode(raw)));
    } catch (_) {
      await delete(key);
      return null;
    }
  }

  Future<void> delete(String key) => _prefs.remove(_key(key));
}

/// Only Windows needs secrets today (Outlook calendar token).
final secretStoreProvider = Provider<SecretStore?>((ref) {
  if (kIsWeb || !Platform.isWindows) return null;
  return SecretStore(ref.watch(sharedPreferencesProvider), const DpapiCipher());
});
