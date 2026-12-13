import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_palette.dart';
import '../../../core/services/local_store.dart';
import '../domain/appearance_settings.dart';

/// Theme, palette, density and motion preferences, persisted on the device.
class AppearanceController extends Notifier<AppearanceSettings> {
  static const _key = 'appearance.v1';

  @override
  AppearanceSettings build() {
    final raw = ref.watch(sharedPreferencesProvider).getString(_key);
    if (raw == null) return const AppearanceSettings();
    try {
      return AppearanceSettings.fromJson(
        (jsonDecode(raw) as Map).cast<String, Object?>(),
      );
    } on FormatException {
      return const AppearanceSettings();
    }
  }

  void setThemeMode(ThemeMode mode) =>
      _save(state.copyWith(themeMode: mode, customized: true));

  void setPalette(ZynkPalette palette) =>
      _save(state.copyWith(palette: palette, customized: true));

  void setCompact(bool compact) =>
      _save(state.copyWith(compact: compact, customized: true));

  void setReduceMotion(bool value) =>
      _save(state.copyWith(reduceMotion: value));

  /// Applies the theme stored in the synced profile, unless the user already
  /// picked one on this device.
  void adoptFromProfile({
    required ThemeMode themeMode,
    required ZynkPalette palette,
    required bool compact,
  }) {
    if (state.customized) return;
    _save(
      state.copyWith(themeMode: themeMode, palette: palette, compact: compact),
    );
  }

  void _save(AppearanceSettings next) {
    state = next;
    ref
        .read(sharedPreferencesProvider)
        .setString(_key, jsonEncode(next.toJson()));
  }
}

final appearanceProvider =
    NotifierProvider<AppearanceController, AppearanceSettings>(
      AppearanceController.new,
    );
