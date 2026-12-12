import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/env.dart';

/// Initializes Supabase when credentials were provided at build time.
///
/// Returns `false` (local mode) when no config was given, so the app still
/// boots for UI work without a backend.
Future<bool> initSupabase() async {
  if (!Env.hasSupabase) return false;
  await Supabase.initialize(
    url: Env.supabaseUrl,
    publishableKey: Env.supabasePublishableKey,
  );
  return true;
}

/// Whether Supabase was initialized. Overridden in `main.dart`.
final supabaseEnabledProvider = Provider<bool>((ref) => false);

/// The Supabase client, or `null` in local mode.
final supabaseClientProvider = Provider<SupabaseClient?>((ref) {
  return ref.watch(supabaseEnabledProvider) ? Supabase.instance.client : null;
});
