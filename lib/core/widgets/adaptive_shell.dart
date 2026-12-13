import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/module_colors.dart';
import 'floating_nav_bar.dart';
import 'zynk_logo.dart';

/// Window-size breakpoints (Material 3 window size classes).
abstract final class Breakpoints {
  static const compact = 600.0;
  static const expanded = 840.0;
}

/// One top-level destination of the shell.
class ShellDestination {
  const ShellDestination({
    required this.label,
    required this.icon,
    required this.selectedIcon,
    required this.module,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final ZynkModule module;
}

/// Responsive scaffold: floating bottom bar on compact widths (Android),
/// [NavigationRail] on medium/expanded widths (Windows), extended labels
/// from [Breakpoints.expanded] up.
class AdaptiveShell extends StatelessWidget {
  const AdaptiveShell({
    super.key,
    required this.navigationShell,
    required this.destinations,
    this.trailing,
  });

  final StatefulNavigationShell navigationShell;
  final List<ShellDestination> destinations;

  /// Profile button: end of the floating bar, or bottom of the rail.
  final Widget? trailing;

  void _onSelect(int index) => navigationShell.goBranch(
    index,
    initialLocation: index == navigationShell.currentIndex,
  );

  @override
  Widget build(BuildContext context) {
    final current = destinations[navigationShell.currentIndex];
    final indicator = context.moduleColor(current.module).container;

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        if (width < Breakpoints.compact) {
          return Scaffold(
            body: _FadeThroughBranch(
              index: navigationShell.currentIndex,
              child: navigationShell,
            ),
            extendBody: true,
            bottomNavigationBar: FloatingNavBar(
              selectedIndex: navigationShell.currentIndex,
              onSelected: _onSelect,
              trailing: trailing,
              items: [
                for (final d in destinations)
                  FloatingNavItem(
                    label: d.label,
                    icon: d.icon,
                    selectedIcon: d.selectedIcon,
                    indicatorColor: context.moduleColor(d.module).container,
                  ),
              ],
            ),
          );
        }

        final extended = width >= Breakpoints.expanded;
        return Scaffold(
          body: Row(
            children: [
              NavigationRail(
                extended: extended,
                labelType: extended
                    ? NavigationRailLabelType.none
                    : NavigationRailLabelType.all,
                selectedIndex: navigationShell.currentIndex,
                onDestinationSelected: _onSelect,
                indicatorColor: indicator,
                leading: _RailBrand(extended: extended),
                trailing: trailing == null
                    ? null
                    : Expanded(
                        child: Align(
                          alignment: Alignment.bottomCenter,
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: 16),
                            child: trailing,
                          ),
                        ),
                      ),
                destinations: [
                  for (final d in destinations)
                    NavigationRailDestination(
                      icon: Icon(d.icon),
                      selectedIcon: Icon(d.selectedIcon),
                      label: Text(d.label),
                    ),
                ],
              ),
              const VerticalDivider(width: 1, thickness: 1),
              Expanded(
                child: _FadeThroughBranch(
                  index: navigationShell.currentIndex,
                  child: navigationShell,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _RailBrand extends StatelessWidget {
  const _RailBrand({required this.extended});

  final bool extended;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 16, 8, 20),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const ZynkLogo(size: 36),
          if (extended) ...[
            const SizedBox(width: 12),
            Text(
              'Zynk',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Short fade + rise when switching between top-level destinations.
class _FadeThroughBranch extends StatefulWidget {
  const _FadeThroughBranch({required this.index, required this.child});

  final int index;
  final Widget child;

  @override
  State<_FadeThroughBranch> createState() => _FadeThroughBranchState();
}

class _FadeThroughBranchState extends State<_FadeThroughBranch>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 280),
    value: 1,
  );
  late final Animation<double> _curve = CurvedAnimation(
    parent: _controller,
    curve: Curves.easeOutCubic,
  );

  @override
  void didUpdateWidget(_FadeThroughBranch old) {
    super.didUpdateWidget(old);
    if (old.index != widget.index && !MediaQuery.disableAnimationsOf(context)) {
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: Tween(begin: 0.0, end: 1.0).animate(_curve),
      child: SlideTransition(
        position: Tween(
          begin: const Offset(0, 0.02),
          end: Offset.zero,
        ).animate(_curve),
        child: widget.child,
      ),
    );
  }
}
