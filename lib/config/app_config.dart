/// Supply a real HTTPS API at build/run time, for example:
/// flutter run --dart-define=API_BASE_URL=https://api.example.com
class AppConfig {
  /// Values are supplied at build time, never committed to source control.
  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const supabasePublishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
  );

  static bool get usesSupabase =>
      supabaseUrl.trim().isNotEmpty && supabasePublishableKey.trim().isNotEmpty;

  /// Legacy REST adapter. Supabase takes precedence when configured.
  static const apiBaseUrl = String.fromEnvironment('API_BASE_URL');
  static bool get usesRemoteApi =>
      !usesSupabase && apiBaseUrl.trim().isNotEmpty;
}
