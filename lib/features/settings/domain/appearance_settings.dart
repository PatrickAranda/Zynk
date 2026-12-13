import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_palette.dart';

/// How the app looks on this device.
@immutable
class AppearanceSettings {
  const AppearanceSettings({
    this.themeMode = ThemeMode.system,
    this.palette = ZynkPalette.indigo,
    this.compact = false,
    this.reduceMotion = false,
    this.customized = false,
  });

  final ThemeMode themeMode;
  final ZynkPalette palette;

  /// Denser lists and controls (`density_mode = compact`).
  final bool compact;

  /// Skips decorative animations (accessibility).
  final bool reduceMotion;

  /// Whether the user ever changed these on this device. A profile synced
  /// from another device only applies its theme while this is false.
  final bool customized;

  AppearanceSettings copyWith({
    ThemeMode? themeMode,
    ZynkPalette? palette,
    bool? compact,
    bool? reduceMotion,
    bool? customized,
  }) => AppearanceSettings(
    themeMode: themeMode ?? this.themeMode,
    palette: palette ?? this.palette,
    compact: compact ?? this.compact,
    reduceMotion: reduceMotion ?? this.reduceMotion,
    customized: customized ?? this.customized,
  );

  Map<String, Object?> toJson() => {
    'theme_mode': themeMode.name,
    'palette': palette.name,
    'compact': compact,
    'reduce_motion': reduceMotion,
    'customized': customized,
  };

  factory AppearanceSettings.fromJson(Map<String, Object?> json) =>
      AppearanceSettings(
        themeMode: ThemeModeX.fromName(json['theme_mode'] as String?),
        palette: ZynkPalette.fromName(json['palette'] as String?),
        compact: json['compact'] == true,
        reduceMotion: json['reduce_motion'] == true,
        customized: json['customized'] == true,
      );

  @override
  bool operator ==(Object other) =>
      other is AppearanceSettings &&
      other.themeMode == themeMode &&
      other.palette == palette &&
      other.compact == compact &&
      other.reduceMotion == reduceMotion &&
      other.customized == customized;

  @override
  int get hashCode =>
      Object.hash(themeMode, palette, compact, reduceMotion, customized);
}
