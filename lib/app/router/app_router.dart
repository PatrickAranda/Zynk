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
import '../../features/profile/presentation/profile_screen.dart';
import '../../features/supplements/presentation/supplements_screen.dart';
import '../../features/tasks/presentation/tasks_screen.dart';
import '../theme/module_colors.dart';
import 'routes.dart';

final _rootNavigatorKey = GlobalKey<NavigatorState>();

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

  final router = GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: Routes.today,
    refreshListenable: refresh,
    // MFA is mandatory: signed-in users reach the app only at aal2.
    redirect: (context, state) =>
        authRedirect(auth.gate, state.matchedLocation, authGatePaths),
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
        path: Routes.profile,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const ProfileScreen(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => AdaptiveShell(
          navigationShell: shell,
          destinations: _destinations,
          trailing: IconButton(
            tooltip: 'Perfil',
            icon: const Icon(Icons.person_outline),
            onPressed: () => context.push(Routes.profile),
          ),
        ),
        branches: [
          _branch(Routes.today, const TodayScreen()),
          _branch(Routes.tasks, const TasksScreen()),
          _branch(Routes.calendar, const CalendarScreen()),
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

  late final StreamSubscription<dynamic> _sub;

  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }
}
