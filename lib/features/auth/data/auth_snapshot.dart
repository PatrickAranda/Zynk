import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/auth_gate.dart';
import 'auth_repository.dart';

/// Who is signed in and what Google (or the email sign-up) told us about them.
@immutable
class AccountIdentity {
  const AccountIdentity({
    required this.userId,
    this.email,
    this.name,
    this.avatarUrl,
    this.provider,
  });

  factory AccountIdentity.fromUser(User user) {
    final meta = user.userMetadata ?? const <String, dynamic>{};
    String? text(String key) {
      final v = meta[key];
      return v is String && v.trim().isNotEmpty ? v.trim() : null;
    }

    return AccountIdentity(
      userId: user.id,
      email: user.email,
      name: text('full_name') ?? text('name'),
      avatarUrl: text('avatar_url') ?? text('picture'),
      provider: user.appMetadata['provider'] as String?,
    );
  }

  final String userId;
  final String? email;

  /// Full name from Google (`full_name` / `name` metadata).
  final String? name;

  /// Google profile photo URL.
  final String? avatarUrl;

  /// `google` or `email`.
  final String? provider;

  bool get isGoogle => provider == 'google';
}

/// Current position in the sign-in flow plus the signed-in identity.
@immutable
class AuthSnapshot {
  const AuthSnapshot({required this.gate, this.identity});

  final AuthGate gate;
  final AccountIdentity? identity;

  String? get userId => identity?.userId;

  /// Whether the app may read and write synced data (or runs locally).
  bool get canUseApp => gate == AuthGate.ready || gate == AuthGate.localMode;

  @override
  bool operator ==(Object other) =>
      other is AuthSnapshot &&
      other.gate == gate &&
      other.userId == userId &&
      other.identity?.name == identity?.name &&
      other.identity?.avatarUrl == identity?.avatarUrl;

  @override
  int get hashCode =>
      Object.hash(gate, userId, identity?.name, identity?.avatarUrl);
}

class AuthSnapshotNotifier extends Notifier<AuthSnapshot> {
  @override
  AuthSnapshot build() {
    final auth = ref.watch(authRepositoryProvider);
    final sub = auth.authStateChanges.listen((_) => state = _read(auth));
    ref.onDispose(sub.cancel);
    return _read(auth);
  }

  AuthSnapshot _read(AuthRepository auth) {
    final user = auth.currentUser;
    return AuthSnapshot(
      gate: auth.gate,
      identity: user == null ? null : AccountIdentity.fromUser(user),
    );
  }
}

final authSnapshotProvider =
    NotifierProvider<AuthSnapshotNotifier, AuthSnapshot>(
      AuthSnapshotNotifier.new,
    );
