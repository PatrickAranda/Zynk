import 'package:material_ui/material_ui.dart';

/// App modules that carry their own accent color.
enum ZynkModule { today, tasks, calendar, supplements, events }

/// Seed colors per module (see CLAUDE.md §7).
abstract final class ModuleSeeds {
  static const brand = Color(0xFF4F5BD5);
  static const today = brand;
  static const tasks = Color(0xFF3F51B5); // indigo / slate
  static const calendar = Color(0xFF5F6368); // graphite / neutral
  static const supplements = Color(0xFF00A88A); // emerald / teal
  static const events = Color(0xFFF2994A); // amber / soft coral
}

/// Accent roles for one module, resolved for the current brightness.
@immutable
class ModuleColor {
  const ModuleColor({
    required this.accent,
    required this.onAccent,
    required this.container,
    required this.onContainer,
  });

  factory ModuleColor.fromSeed(
    Color seed,
    Brightness brightness, {
    DynamicSchemeVariant variant = DynamicSchemeVariant.tonalSpot,
  }) {
    final scheme = ColorScheme.fromSeed(
      seedColor: seed,
      brightness: brightness,
      dynamicSchemeVariant: variant,
    );
    return ModuleColor(
      accent: scheme.primary,
      onAccent: scheme.onPrimary,
      container: scheme.primaryContainer,
      onContainer: scheme.onPrimaryContainer,
    );
  }

  final Color accent;
  final Color onAccent;
  final Color container;
  final Color onContainer;

  static ModuleColor lerp(ModuleColor a, ModuleColor b, double t) =>
      ModuleColor(
        accent: Color.lerp(a.accent, b.accent, t)!,
        onAccent: Color.lerp(a.onAccent, b.onAccent, t)!,
        container: Color.lerp(a.container, b.container, t)!,
        onContainer: Color.lerp(a.onContainer, b.onContainer, t)!,
      );
}

/// Theme extension exposing the per-module palette.
@immutable
class ZynkModuleColors extends ThemeExtension<ZynkModuleColors> {
  const ZynkModuleColors(this._colors);

  factory ZynkModuleColors.forBrightness(Brightness b) => ZynkModuleColors({
        ZynkModule.today: ModuleColor.fromSeed(ModuleSeeds.today, b),
        ZynkModule.tasks: ModuleColor.fromSeed(ModuleSeeds.tasks, b),
        ZynkModule.calendar: ModuleColor.fromSeed(
          ModuleSeeds.calendar,
          b,
          variant: DynamicSchemeVariant.neutral,
        ),
        ZynkModule.supplements: ModuleColor.fromSeed(ModuleSeeds.supplements, b),
        ZynkModule.events: ModuleColor.fromSeed(ModuleSeeds.events, b),
      });

  final Map<ZynkModule, ModuleColor> _colors;

  ModuleColor of(ZynkModule module) => _colors[module]!;

  @override
  ZynkModuleColors copyWith({Map<ZynkModule, ModuleColor>? colors}) =>
      ZynkModuleColors(colors ?? _colors);

  @override
  ZynkModuleColors lerp(ZynkModuleColors? other, double t) {
    if (other == null) return this;
    return ZynkModuleColors({
      for (final m in ZynkModule.values)
        m: ModuleColor.lerp(of(m), other.of(m), t),
    });
  }
}

extension ZynkModuleColorsX on BuildContext {
  ModuleColor moduleColor(ZynkModule module) =>
      Theme.of(this).extension<ZynkModuleColors>()!.of(module);
}
