import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app/app.dart';
import 'core/services/supabase_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final supabaseEnabled = await initSupabase();

  runApp(
    ProviderScope(
      overrides: [supabaseEnabledProvider.overrideWithValue(supabaseEnabled)],
      child: const ZynkApp(),
    ),
  );
}
