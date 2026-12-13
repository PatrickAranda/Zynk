import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../auth/data/auth_repository.dart';
import '../data/google_people.dart';
import 'profile_controller.dart';

/// Imports Google profile data (birthday) right after a Google sign-in,
/// while the session still carries Google's access token. Name and photo
/// already arrive in the user metadata. Watched by the app root.
final googleProfileImporterProvider = Provider<void>((ref) {
  final auth = ref.watch(authRepositoryProvider);
  final people = GooglePeopleClient();
  final sub = auth.authStateChanges.listen((data) async {
    final session = data.session;
    final token = session?.providerToken;
    if (data.event != AuthChangeEvent.signedIn || token == null) return;
    try {
      final birthday = await people.fetchBirthday(token);
      if (birthday == null || !ref.mounted) return;
      await ref
          .read(profileControllerProvider.notifier)
          .applyGoogleBirthday(session!.user.id, birthday);
    } catch (e) {
      // Optional data: the user can still type it in the profile.
      debugPrint('Google birthday import failed: $e');
    }
  });
  ref.onDispose(sub.cancel);
});
