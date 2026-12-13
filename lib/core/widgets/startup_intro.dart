import 'package:material_ui/material_ui.dart';

import 'zynk_logo.dart';

/// Short launch animation over the first screen: the Zynk mark pops in with
/// the app name, then the whole layer fades away. It continues the native
/// splash (same background and logo), so opening the app never shows a
/// blank screen. Plays once per app start.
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
    duration: Duration(milliseconds: widget.reduceMotion ? 350 : 1300),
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

    // Timeline (0..1): logo in 0-0.45, name in 0.25-0.6, fade out 0.7-1.
    final logoIn = CurvedAnimation(
      parent: _c,
      curve: const Interval(0, 0.45, curve: Curves.easeOutBack),
    );
    final nameIn = CurvedAnimation(
      parent: _c,
      curve: const Interval(0.25, 0.6, curve: Curves.easeOutCubic),
    );
    final layerOut = CurvedAnimation(
      parent: _c,
      curve: const Interval(0.7, 1, curve: Curves.easeInCubic),
    );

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
                        Transform.scale(
                          scale: 0.6 + 0.4 * logoIn.value,
                          child: Opacity(
                            opacity: logoIn.value.clamp(0, 1),
                            child: const ZynkLogo(size: 96),
                          ),
                        ),
                        const SizedBox(height: 20),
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
