import 'package:material_ui/material_ui.dart';

/// Color palettes the user can pick for the app shell. Module accents
/// (tasks, supplements, events...) keep their own colors on top of it.
enum ZynkPalette {
  indigo('Índigo', Color(0xFF4F5BD5)),
  ocean('Océano', Color(0xFF0B7AB8)),
  emerald('Esmeralda', Color(0xFF0E9F6E)),
  sunset('Atardecer', Color(0xFFE2683C)),
  rose('Rosa', Color(0xFFD6457A)),
  lavender('Lavanda', Color(0xFF8A63D2)),
  graphite('Grafito', Color(0xFF5B6470));

  const ZynkPalette(this.label, this.seed);

  final String label;
  final Color seed;

  static ZynkPalette fromName(String? name) => ZynkPalette.values.firstWhere(
    (p) => p.name == name,
    orElse: () => ZynkPalette.indigo,
  );
}

/// Spanish labels and (de)serialization for [ThemeMode].
extension ThemeModeX on ThemeMode {
  String get label => switch (this) {
    ThemeMode.system => 'Sistema',
    ThemeMode.light => 'Claro',
    ThemeMode.dark => 'Oscuro',
  };

  static ThemeMode fromName(String? name) => ThemeMode.values.firstWhere(
    (m) => m.name == name,
    orElse: () => ThemeMode.system,
  );
}
