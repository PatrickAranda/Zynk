import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/widgets/adaptive_shell.dart';
import '../../features/auth/data/auth_repository.dart';
import '../../features/auth/domain/auth_gate.dart';
import '../../features/auth/presentation/login_screen.dart';
import '../../features/auth/presentation/mfa_enroll_screen.dart';
import '../../features/auth/presentation/mfa_verify_screen.dart';
import '../../features/calendar/presentation/calendar_screen.dart';
import '../../features/dashboard/presentation/today_screen.dart';
import '../../features/events/presentation/events_screen.dart';
import '../../features/profile/domain/onboarding_gate.dart';
import '../../features/profile/presentation/onboarding/onboarding_screen.dart';
import '../../features/profile/presentation/profile_controller.dart';
import '../../features/profile/presentation/profile_screen.dart';
import '../../features/profile/presentation/widgets/profile_avatar_button.dart';
import '../../features/settings/presentation/settings_screen.dart';
import '../../features/studies/presentation/studies_screen.dart';
import '../../features/supplements/presentation/supplements_screen.dart';
import '../../features/tasks/presentation/tasks_screen.dart';
import '../theme/module_colors.dart';
import 'routes.dart';

final _rootNavigatorKey = GlobalKey<NavigatorState>();

/// Index of the Estudios branch (hidden for users who don't study).
const _studiesBranch = 3;

const _destinations = [
  ShellDestination(
    label: 'Hoy',
    icon: Icons.wb_sunny_outlined,
    selectedIcon: Icons.wb_sunny,
    module: ZynkModule.today,
  ),
  ShellDestination(
    label: 'Tareas',
    icon: Icons.task_alt_outlined,
    selectedIcon: Icons.task_alt,
    module: ZynkModule.tasks,
  ),
  ShellDestination(
    label: 'Calendario',
    icon: Icons.calendar_month_outlined,
    selectedIcon: Icons.calendar_month,
    module: ZynkModule.calendar,
  ),
  ShellDestination(
    label: 'Estudios',
    icon: Icons.school_outlined,
    selectedIcon: Icons.school,
    module: ZynkModule.tasks,
  ),
  ShellDestination(
    label: 'Suplementos',
    icon: Icons.medication_outlined,
    selectedIcon: Icons.medication,
    module: ZynkModule.supplements,
  ),
  ShellDestination(
    label: 'Eventos',
    icon: Icons.event_outlined,
    selectedIcon: Icons.event,
    module: ZynkModule.events,
  ),
];

final appRouterProvider = Provider<GoRouter>((ref) {
  final auth = ref.watch(authRepositoryProvider);
  final refresh = _StreamListenable(auth.authStateChanges);
  ref.onDispose(refresh.dispose);
  // Re-run the redirect when we learn whether onboarding is pending.
  ref.listen(
    profileControllerProvider.select((s) => s.needsOnboarding),
    (_, _) => refresh.notify(),
  );

  final router = GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: Routes.today,
    refreshListenable: refresh,
    // MFA is mandatory: signed-in users reach the app only at aal2. New
    // users then fill in the welcome form before anything else.
    redirect: (context, state) {
      final location = state.matchedLocation;
      final gate = auth.gate;
      return authRedirect(gate, location, authGatePaths) ??
          onboardingRedirect(
            gate: gate,
            needsOnboarding: ref
                .read(profileControllerProvider)
                .needsOnboarding,
            location: location,
            onboardingPath: Routes.onboarding,
          );
    },
    routes: [
      GoRoute(
        path: Routes.login,
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: Routes.mfaEnroll,
        builder: (context, state) => const MfaEnrollScreen(),
      ),
      GoRoute(
        path: Routes.mfaVerify,
        builder: (context, state) => const MfaVerifyScreen(),
      ),
      GoRoute(
        path: Routes.onboarding,
        builder: (context, state) =>
            OnboardingScreen(editing: state.uri.queryParameters['edit'] == '1'),
      ),
      GoRoute(
        path: Routes.profile,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const ProfileScreen(),
      ),
      GoRoute(
        path: Routes.settings,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const SettingsScreen(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => Consumer(
          builder: (context, ref, _) => AdaptiveShell(
            navigationShell: shell,
            destinations: _destinations,
            trailing: const ProfileAvatarButton(),
            hidden:
                ref.watch(
                  profileControllerProvider.select((s) => s.profile.studies),
                )
                ? const {}
                : const {_studiesBranch},
          ),
        ),
        branches: [
          _branch(Routes.today, const TodayScreen()),
          _branch(Routes.tasks, const TasksScreen()),
          _branch(Routes.calendar, const CalendarScreen()),
          _branch(Routes.studies, const StudiesScreen()),
          _branch(Routes.supplements, const SupplementsScreen()),
          _branch(Routes.events, const EventsScreen()),
        ],
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});

StatefulShellBranch _branch(String path, Widget screen) => StatefulShellBranch(
  routes: [GoRoute(path: path, builder: (context, state) => screen)],
);

/// Notifies GoRouter whenever the auth state stream emits.
class _StreamListenable extends ChangeNotifier {
  _StreamListenable(Stream<dynamic> stream) {
    _sub = stream.listen((_) => notifyListeners());
  }

  void notify() => notifyListeners();

  late final StreamSubscription<dynamic> _sub;

  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }
}
