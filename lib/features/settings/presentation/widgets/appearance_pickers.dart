import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_palette.dart';
import '../appearance_controller.dart';

/// System / light / dark selector.
class ThemeModePicker extends ConsumerWidget {
  const ThemeModePicker({super.key});

  static const _icons = {
    ThemeMode.system: Icons.brightness_auto_outlined,
    ThemeMode.light: Icons.light_mode_outlined,
    ThemeMode.dark: Icons.dark_mode_outlined,
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(appearanceProvider.select((s) => s.themeMode));
    return SizedBox(
      width: double.infinity,
      child: SegmentedButton<ThemeMode>(
        showSelectedIcon: false,
        segments: [
          for (final m in ThemeMode.values)
            ButtonSegment(
              value: m,
              icon: Icon(_icons[m]),
              label: Text(m.label),
            ),
        ],
        selected: {mode},
        onSelectionChanged: (s) =>
            ref.read(appearanceProvider.notifier).setThemeMode(s.first),
      ),
    );
  }
}

/// Grid of palette swatches; the whole app recolors live on tap.
class PalettePicker extends ConsumerWidget {
  const PalettePicker({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = ref.watch(appearanceProvider.select((s) => s.palette));
    final brightness = Theme.of(context).brightness;
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: [
        for (final p in ZynkPalette.values)
          _Swatch(
            palette: p,
            brightness: brightness,
            selected: p == selected,
            onTap: () => ref.read(appearanceProvider.notifier).setPalette(p),
          ),
      ],
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch({
    required this.palette,
    required this.brightness,
    required this.selected,
    required this.onTap,
  });

  final ZynkPalette palette;
  final Brightness brightness;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = ColorScheme.fromSeed(
      seedColor: palette.seed,
      brightness: brightness,
    );
    final outline = Theme.of(context).colorScheme.onSurface;
    return Semantics(
      selected: selected,
      button: true,
      label: 'Paleta ${palette.label}',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: SizedBox(
          width: 72,
          child: Column(
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                width: 52,
                height: 52,
                padding: EdgeInsets.all(selected ? 4 : 0),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: selected ? outline : Colors.transparent,
                    width: 2,
                  ),
                ),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        scheme.primary,
                        scheme.primary,
                        scheme.tertiary,
                        scheme.tertiary,
                      ],
                      stops: const [0, 0.55, 0.55, 1],
                    ),
                  ),
                  child: AnimatedScale(
                    scale: selected ? 1 : 0,
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutBack,
                    child: Icon(Icons.check, color: scheme.onPrimary, size: 20),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                palette.label,
                style: Theme.of(context).textTheme.labelMedium,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
