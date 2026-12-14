import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/services/local_store.dart';
import '../../../core/services/supabase_service.dart';
import '../../../core/sync/sync_status.dart';
import '../domain/user_profile.dart';

/// Offline-first storage for [UserProfile]: an on-device cache that answers
/// instantly, plus the `user_profiles` row and `avatars` bucket in Supabase.
///
/// [cacheKey] is the auth user id, or `local` in local mode.
class ProfileRepository {
  ProfileRepository(this._client, this._prefs);

  static const avatarsBucket = 'avatars';

  final SupabaseClient? _client;
  final SharedPreferences _prefs;

  bool get hasBackend => _client != null;

  // --- Local cache ------------------------------------------------------------

  UserProfile? readCache(String cacheKey) {
    final raw = _prefs.getString('profile.v1.$cacheKey');
    if (raw == null) return null;
    try {
      return UserProfile.fromJson((jsonDecode(raw) as Map).cast());
    } on FormatException {
      return null;
    }
  }

  Future<void> writeCache(String cacheKey, UserProfile profile) =>
      _prefs.setString('profile.v1.$cacheKey', jsonEncode(profile.toJson()));

  /// Avatar bytes cached on this device and the storage path they belong to.
  (Uint8List, String?)? readAvatar(String cacheKey) {
    final raw = _prefs.getString('avatar.v1.$cacheKey');
    if (raw == null) return null;
    try {
      return (base64Decode(raw), _prefs.getString('avatar_path.v1.$cacheKey'));
    } on FormatException {
      return null;
    }
  }

  Future<void> writeAvatar(
    String cacheKey,
    Uint8List bytes,
    String? path,
  ) async {
    await _prefs.setString('avatar.v1.$cacheKey', base64Encode(bytes));
    if (path == null) {
      await _prefs.remove('avatar_path.v1.$cacheKey');
    } else {
      await _prefs.setString('avatar_path.v1.$cacheKey', path);
    }
  }

  Future<void> clearAvatar(String cacheKey) async {
    await _prefs.remove('avatar.v1.$cacheKey');
    await _prefs.remove('avatar_path.v1.$cacheKey');
  }

  /// Birthday read from Google right after sign-in, before the profile
  /// existed (the OAuth token is gone once MFA upgrades the session).
  DateTime? readGoogleBirthday(String cacheKey) =>
      DateTime.tryParse(_prefs.getString('google_birthday.$cacheKey') ?? '');

  Future<void> writeGoogleBirthday(String cacheKey, DateTime date) =>
      _prefs.setString('google_birthday.$cacheKey', date.toIso8601String());

  // --- Supabase ---------------------------------------------------------------

  SupabaseClient get _db {
    final c = _client;
    if (c == null) throw StateError('Supabase is not configured.');
    return c;
  }

  Future<UserProfile?> fetchRemote(String userId) async {
    final row = await _db
        .from('user_profiles')
        .select()
        .eq('user_id', userId)
        .maybeSingle();
    return row == null ? null : UserProfile.fromJson(row);
  }

  /// Upserts the profile. Columns the database doesn't have yet (a
  /// migration not applied) are dropped so the rest still saves.
  Future<void> pushRemote(String userId, UserProfile profile) async {
    final row = {...profile.toJson(), 'user_id': userId};
    for (var attempt = 0; ; attempt++) {
      try {
        await _db.from('user_profiles').upsert(row, onConflict: 'user_id');
        return;
      } on PostgrestException catch (e) {
        final column = missingColumnOf(e);
        if (column == null || attempt >= 8 || !row.containsKey(column)) {
          rethrow;
        }
        debugPrint(
          'user_profiles has no "$column" column yet; saving without it',
        );
        row.remove(column);
      }
    }
  }

  /// Uploads a new avatar under `<userId>/` and returns its object path.
  /// The previous file, if any, is removed.
  Future<String> uploadAvatar(
    String userId,
    Uint8List pngBytes, {
    String? previousPath,
  }) async {
    final storage = _db.storage.from(avatarsBucket);
    final path = '$userId/avatar-${DateTime.now().millisecondsSinceEpoch}.png';
    await storage.uploadBinary(
      path,
      pngBytes,
      fileOptions: const FileOptions(contentType: 'image/png', upsert: true),
    );
    if (previousPath != null && previousPath.startsWith('$userId/')) {
      try {
        await storage.remove([previousPath]);
      } on StorageException {
        // Leftover files only cost space; never block the new photo.
      }
    }
    return path;
  }

  Future<Uint8List> downloadAvatar(String path) =>
      _db.storage.from(avatarsBucket).download(path);
}

final profileRepositoryProvider = Provider<ProfileRepository>(
  (ref) => ProfileRepository(
    ref.watch(supabaseClientProvider),
    ref.watch(sharedPreferencesProvider),
  ),
);
