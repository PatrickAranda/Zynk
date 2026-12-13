import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../features/calendar/presentation/calendar_sync_controller.dart';
import '../features/profile/presentation/google_profile_importer.dart';
import '../features/settings/presentation/appearance_controller.dart';
import 'router/app_router.dart';
import 'theme/app_theme.dart';

class ZynkApp extends ConsumerWidget {
  const ZynkApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(googleProfileImporterProvider);
    ref.watch(phoneMirrorSyncProvider);
    final look = ref.watch(appearanceProvider);

    return MaterialApp.router(
      title: 'Zynk',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(palette: look.palette, compact: look.compact),
      darkTheme: AppTheme.dark(palette: look.palette, compact: look.compact),
      themeMode: look.themeMode,
      themeAnimationDuration: const Duration(milliseconds: 400),
      themeAnimationCurve: Curves.easeOutCubic,
      routerConfig: ref.watch(appRouterProvider),
      locale: const Locale('es'),
      supportedLocales: const [Locale('es'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: (context, child) {
        if (!look.reduceMotion) return child!;
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child!,
        );
      },
    );
  }
}
