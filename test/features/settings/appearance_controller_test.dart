import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zynk/app/theme/app_palette.dart';
import 'package:zynk/core/services/local_store.dart';
import 'package:zynk/features/settings/presentation/appearance_controller.dart';

void main() {
  Future<ProviderContainer> container() async {
    final prefs = await SharedPreferences.getInstance();
    final c = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(c.dispose);
    return c;
  }

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('theme choices persist across restarts', () async {
    final first = await container();
    first.read(appearanceProvider.notifier)
      ..setThemeMode(ThemeMode.dark)
      ..setPalette(ZynkPalette.emerald);

    final second = await container();
    final look = second.read(appearanceProvider);
    expect(look.themeMode, ThemeMode.dark);
    expect(look.palette, ZynkPalette.emerald);
  });

  test('a synced profile theme never overrides a local choice', () async {
    final c = await container();
    final notifier = c.read(appearanceProvider.notifier);

    notifier.adoptFromProfile(
      themeMode: ThemeMode.light,
      palette: ZynkPalette.rose,
      compact: false,
    );
    expect(c.read(appearanceProvider).palette, ZynkPalette.rose);

    notifier.setPalette(ZynkPalette.ocean);
    notifier.adoptFromProfile(
      themeMode: ThemeMode.dark,
      palette: ZynkPalette.sunset,
      compact: true,
    );
    expect(c.read(appearanceProvider).palette, ZynkPalette.ocean);
    expect(c.read(appearanceProvider).themeMode, ThemeMode.light);
  });
}
