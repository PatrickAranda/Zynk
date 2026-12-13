import 'dart:async';

import 'package:flutter/foundation.dart' show debugPrint;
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
  _keepRealtimeTokenFresh(Supabase.instance.client);
  return true;
}

/// Supabase updates the Realtime token on sign-in and refresh only. After
/// the MFA step the session is upgraded to `aal2`, but the socket would keep
/// the `aal1` token, and RLS (which requires aal2) would hide every change
/// made on the other device. Forward the upgraded token too.
void _keepRealtimeTokenFresh(SupabaseClient client) {
  client.auth.onAuthStateChange.listen((data) {
    final token = data.session?.accessToken;
    if (token == null) return;
    if (data.event == AuthChangeEvent.mfaChallengeVerified ||
        data.event == AuthChangeEvent.userUpdated) {
      unawaited(
        client.realtime.setAuth(token).catchError((Object e) {
          debugPrint('Realtime token update failed: $e');
        }),
      );
    }
  }, onError: (Object _) {});
}

/// Whether Supabase was initialized. Overridden in `main.dart`.
final supabaseEnabledProvider = Provider<bool>((ref) => false);

/// The Supabase client, or `null` in local mode.
final supabaseClientProvider = Provider<SupabaseClient?>((ref) {
  return ref.watch(supabaseEnabledProvider) ? Supabase.instance.client : null;
});
