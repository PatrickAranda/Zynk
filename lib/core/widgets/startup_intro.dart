import 'package:material_ui/material_ui.dart';

import '../../app/theme/module_colors.dart';
import 'zynk_logo.dart';

/// Short launch animation over the first screen: the Zynk tile pops in and
/// its "Z" draws itself like a pen, ticking off three little tasks on the
/// way; then the name shows and the whole layer fades away. It continues
/// the native splash (same background and logo), so opening the app never
/// shows a blank screen. Plays once per app start.
class StartupIntro extends StatefulWidget {
  const StartupIntro({
    super.key,
    required this.child,
    this.reduceMotion = false,
  });

  final Widget child;
  final bool reduceMotion;

  @override
  State<StartupIntro> createState() => _StartupIntroState();
}

class _StartupIntroState extends State<StartupIntro>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: widget.reduceMotion ? 350 : 2000),
  );
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _c.forward().whenComplete(() {
      if (mounted) setState(() => _done = true);
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_done) return widget.child;
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    // Timeline (0..1): the mark draws itself in 0-0.75 (see DrawnZynkLogo),
    // name in 0.45-0.75, fade out 0.82-1. Reduced motion: a quick fade.
    const drawEnd = 0.8;
    final nameIn = CurvedAnimation(
      parent: _c,
      curve: const Interval(0.45, 0.75, curve: Curves.easeOutCubic),
    );
    final layerOut = CurvedAnimation(
      parent: _c,
      curve: const Interval(0.82, 1, curve: Curves.easeInCubic),
    );
    // Tasks, supplements and events: the three things Zynk ticks off.
    const checkColors = [
      ModuleSeeds.tasks,
      ModuleSeeds.supplements,
      ModuleSeeds.events,
    ];

    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        IgnorePointer(
          child: AnimatedBuilder(
            animation: _c,
            builder: (context, _) => Opacity(
              opacity: 1 - layerOut.value,
              child: ColoredBox(
                color: scheme.surface,
                child: Center(
                  child: Transform.scale(
                    scale: 1 + 0.08 * layerOut.value,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        DrawnZynkLogo(
                          size: 96,
                          progress: widget.reduceMotion
                              ? 1
                              : (_c.value / drawEnd).clamp(0.0, 1.0),
                          checkColors: checkColors,
                        ),
                        const SizedBox(height: 4),
                        Opacity(
                          opacity: nameIn.value,
                          child: Transform.translate(
                            offset: Offset(0, 12 * (1 - nameIn.value)),
                            child: Text(
                              'Zynk',
                              style: text.headlineMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: scheme.onSurface,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Opacity(
                          opacity: nameIn.value * 0.8,
                          child: Text(
                            'Sincroniza tu día con tu vida real',
                            style: text.bodyMedium?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
