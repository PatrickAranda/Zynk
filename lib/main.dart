import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app.dart';
import 'core/services/local_store.dart';
import 'core/services/supabase_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final (supabaseEnabled, prefs) = await (
    initSupabase(),
    SharedPreferences.getInstance(),
  ).wait;

  runApp(
    ProviderScope(
      overrides: [
        supabaseEnabledProvider.overrideWithValue(supabaseEnabled),
        sharedPreferencesProvider.overrideWithValue(prefs),
      ],
      child: const ZynkApp(),
    ),
  );
}
