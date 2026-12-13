/// Build-time configuration injected with `--dart-define-from-file`.
///
/// Values come from `config/dev.json` (git-ignored). See
/// `config/dev.example.json` for the expected keys. Only the public
/// publishable/anon key may live here: never the `service_role` key.
abstract final class Env {
  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const supabasePublishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
  );

  /// Custom URL scheme used as the OAuth redirect (deep link).
  static const authRedirectUrl = String.fromEnvironment(
    'AUTH_REDIRECT_URL',
    defaultValue: 'zynk://login-callback',
  );

  /// Application (client) ID of the Microsoft Entra app used to read the
  /// user's Outlook / Windows calendar (public client, no secret).
  static const microsoftClientId = String.fromEnvironment('MS_CLIENT_ID');

  static bool get hasMicrosoftCalendar => microsoftClientId.isNotEmpty;

  /// Google Maps Platform key with only the Places API (New) enabled, used
  /// to find the user's gym. Optional.
  static const googleMapsApiKey = String.fromEnvironment('GOOGLE_MAPS_API_KEY');

  /// True when both Supabase values were provided at build time.
  static bool get hasSupabase =>
      supabaseUrl.isNotEmpty && supabasePublishableKey.isNotEmpty;
}
