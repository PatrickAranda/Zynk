import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_palette.dart';
import '../../../core/services/local_store.dart';
import '../../../core/utils/image_resize.dart';
import '../../auth/data/auth_snapshot.dart';
import '../../auth/domain/auth_gate.dart';
import '../../settings/presentation/appearance_controller.dart';
import '../data/profile_repository.dart';
import '../domain/user_profile.dart';

/// The profile as the UI sees it.
@immutable
class ProfileState {
  const ProfileState({
    required this.cacheKey,
    required this.profile,
    required this.resolved,
    this.identity,
    this.avatarBytes,
    this.syncError = false,
  });

  /// Auth user id, or `local`.
  final String cacheKey;
  final UserProfile profile;

  /// True once we know whether this user finished onboarding (from the
  /// device cache or from Supabase). The router waits for it.
  final bool resolved;
  final AccountIdentity? identity;

  /// Uploaded photo, cached on this device.
  final Uint8List? avatarBytes;

  /// Last save could not reach Supabase; it is retried on the next sync.
  final bool syncError;

  String get displayName => profile.fullName?.trim().isNotEmpty == true
      ? profile.fullName!.trim()
      : identity?.name ?? identity?.email?.split('@').first ?? 'Tú';

  /// Google photo, used when no photo was uploaded.
  String? get googleAvatarUrl => identity?.avatarUrl;

  bool get needsOnboarding => resolved && !profile.onboarded;

  ProfileState copyWith({
    UserProfile? profile,
    bool? resolved,
    Uint8List? avatarBytes,
    bool clearAvatar = false,
    bool? syncError,
  }) => ProfileState(
    cacheKey: cacheKey,
    profile: profile ?? this.profile,
    resolved: resolved ?? this.resolved,
    identity: identity,
    avatarBytes: clearAvatar ? null : avatarBytes ?? this.avatarBytes,
    syncError: syncError ?? this.syncError,
  );
}

/// Loads the profile from the device instantly, then syncs with Supabase.
/// Every change is applied optimistically and pushed in the background.
class ProfileController extends Notifier<ProfileState> {
  ProfileRepository get _repo => ref.read(profileRepositoryProvider);

  String _dirtyKey(String key) => 'profile_dirty.$key';

  @override
  ProfileState build() {
    final (gate, userId) = ref.watch(
      authSnapshotProvider.select((s) => (s.gate, s.userId)),
    );
    final identity = ref.read(authSnapshotProvider).identity;
    final repo = ref.watch(profileRepositoryProvider);
    final key = userId ?? 'local';

    var profile = repo.readCache(key) ?? const UserProfile();
    if (profile.fullName == null && identity?.name != null) {
      profile = profile.copyWith(fullName: identity!.name);
    }
    final googleBirthday = repo.readGoogleBirthday(key);
    if (profile.birthDate == null && googleBirthday != null) {
      profile = profile.copyWith(birthDate: googleBirthday);
    }

    final remote = gate == AuthGate.ready && userId != null;
    if (remote) Future.microtask(() => _sync(userId));

    // Keep the synced profile in step with the theme picked on this device.
    ref.listen(appearanceProvider, (previous, next) {
      if (next.customized && previous != next) rememberAppearance();
    });

    return ProfileState(
      cacheKey: key,
      profile: profile,
      // Without a backend (or once the cache says so) we already know.
      resolved: gate == AuthGate.localMode || profile.onboarded,
      identity: identity,
      avatarBytes: repo.readAvatar(key)?.$1,
    );
  }

  bool get _remote =>
      ref.read(authSnapshotProvider).gate == AuthGate.ready &&
      state.cacheKey != 'local';

  /// Pulls the remote row (or pushes pending local changes).
  Future<void> _sync(String userId) async {
    if (!ref.mounted) return;
    final prefs = ref.read(sharedPreferencesProvider);
    final repo = _repo;
    try {
      if (prefs.getBool(_dirtyKey(userId)) == true) {
        await repo.pushRemote(userId, state.profile);
        await prefs.remove(_dirtyKey(userId));
        if (ref.mounted && state.cacheKey == userId) {
          state = state.copyWith(resolved: true, syncError: false);
        }
        return;
      }
      final remote = await repo.fetchRemote(userId);
      if (!ref.mounted || state.cacheKey != userId) return;
      if (remote == null) {
        state = state.copyWith(resolved: true);
        return;
      }
      final merged = remote.copyWith(
        fullName: remote.fullName ?? state.profile.fullName,
        birthDate: remote.birthDate ?? state.profile.birthDate,
      );
      state = state.copyWith(profile: merged, resolved: true, syncError: false);
      await repo.writeCache(userId, merged);
      if (!ref.mounted) return;
      _adoptTheme(merged);
      await _syncAvatar(userId, merged.avatarPath);
    } catch (e) {
      debugPrint('Profile sync failed: $e');
      if (ref.mounted && state.cacheKey == userId) {
        state = state.copyWith(resolved: true, syncError: true);
      }
    }
  }

  Future<void> _syncAvatar(String userId, String? path) async {
    final repo = _repo;
    final cached = repo.readAvatar(userId);
    if (path == null || cached?.$2 == path) return;
    final bytes = await repo.downloadAvatar(path);
    await repo.writeAvatar(userId, bytes, path);
    if (ref.mounted && state.cacheKey == userId) {
      state = state.copyWith(avatarBytes: bytes);
    }
  }

  void _adoptTheme(UserProfile p) {
    if (p.themeMode == null && p.themePalette == null) return;
    ref
        .read(appearanceProvider.notifier)
        .adoptFromProfile(
          themeMode: ThemeModeX.fromName(p.themeMode),
          palette: ZynkPalette.fromName(p.themePalette),
          compact: p.compact,
        );
  }

  /// Saves [next] locally at once and pushes it to Supabase.
  Future<void> save(UserProfile next) async {
    final key = state.cacheKey;
    final repo = _repo;
    final prefs = ref.read(sharedPreferencesProvider);
    final remote = _remote;
    state = state.copyWith(profile: next);
    await repo.writeCache(key, next);
    if (!remote || !ref.mounted) return;
    try {
      await repo.pushRemote(key, next);
      await prefs.remove(_dirtyKey(key));
      if (ref.mounted && state.cacheKey == key) {
        state = state.copyWith(syncError: false);
      }
    } catch (e) {
      debugPrint('Profile push failed: $e');
      await prefs.setBool(_dirtyKey(key), true);
      if (ref.mounted && state.cacheKey == key) {
        state = state.copyWith(syncError: true);
      }
    }
  }

  Future<void> update(UserProfile Function(UserProfile p) change) =>
      save(change(state.profile));

  /// Stores the onboarding answers and the chosen theme.
  Future<void> completeOnboarding(UserProfile answers) {
    final look = ref.read(appearanceProvider);
    return save(
      answers.copyWith(
        // The photo may have changed while the form was open.
        avatarPath: state.profile.avatarPath,
        themeMode: look.themeMode.name,
        themePalette: look.palette.name,
        compact: look.compact,
        onboardingCompletedAt: DateTime.now(),
      ),
    );
  }

  Future<void> setTempMode(TempMode? mode) =>
      save(state.profile.withTempMode(mode));

  /// Saves the theme the user picked in settings into the synced profile.
  Future<void> rememberAppearance() async {
    final look = ref.read(appearanceProvider);
    final p = state.profile;
    if (p.themeMode == look.themeMode.name &&
        p.themePalette == look.palette.name &&
        p.compact == look.compact) {
      return;
    }
    return update(
      (p) => p.copyWith(
        themeMode: look.themeMode.name,
        themePalette: look.palette.name,
        compact: look.compact,
      ),
    );
  }

  /// Sets a new photo: shown immediately, uploaded in the background.
  Future<void> setAvatar(Uint8List rawImage) async {
    final key = state.cacheKey;
    final png = await resizeToPng(rawImage);
    if (!ref.mounted) return;
    final repo = _repo;
    state = state.copyWith(avatarBytes: png);
    await repo.writeAvatar(key, png, null);
    if (!ref.mounted || !_remote) return;
    try {
      final path = await repo.uploadAvatar(
        key,
        png,
        previousPath: state.profile.avatarPath,
      );
      await repo.writeAvatar(key, png, path);
      if (!ref.mounted) return;
      await update((p) => p.copyWith(avatarPath: path));
    } catch (e) {
      debugPrint('Avatar upload failed: $e');
      if (ref.mounted && state.cacheKey == key) {
        state = state.copyWith(syncError: true);
      }
    }
  }

  /// Removes the uploaded photo (falls back to Google's photo or initials).
  Future<void> removeAvatar() async {
    final key = state.cacheKey;
    state = state.copyWith(clearAvatar: true);
    await _repo.clearAvatar(key);
    if (!ref.mounted) return;
    final p = state.profile;
    await save(UserProfile.fromJson({...p.toJson(), 'avatar_path': null}));
  }

  /// Called when Google returns the birthday after a sign-in.
  Future<void> applyGoogleBirthday(String userId, DateTime date) async {
    await _repo.writeGoogleBirthday(userId, date);
    if (ref.mounted &&
        state.cacheKey == userId &&
        state.profile.birthDate == null) {
      state = state.copyWith(profile: state.profile.copyWith(birthDate: date));
    }
  }
}

final profileControllerProvider =
    NotifierProvider<ProfileController, ProfileState>(ProfileController.new);
