import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zynk/app/app.dart';
import 'package:zynk/core/services/local_store.dart';
import 'package:zynk/features/profile/domain/user_profile.dart';

/// A finished local-mode profile, so the app opens on "Hoy".
final onboardedProfile = UserProfile(
  fullName: 'Ana Pérez',
  onboardingCompletedAt: DateTime(2026, 1, 1),
);

/// Builds the app in local mode with mocked on-device storage.
Future<ProviderScope> appWith({
  UserProfile? profile,
  List<Override> overrides = const [],
  Map<String, Object> prefs = const {},
}) async {
  SharedPreferences.setMockInitialValues({
    if (profile != null) 'profile.v1.local': jsonEncode(profile.toJson()),
    ...prefs,
  });
  final store = await SharedPreferences.getInstance();
  return ProviderScope(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(store),
      ...overrides,
    ],
    child: const ZynkApp(),
  );
}
