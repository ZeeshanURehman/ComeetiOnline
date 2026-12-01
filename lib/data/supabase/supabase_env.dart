/// Supabase project settings, passed at build time:
///
///   flutter run --flavor dev --dart-define-from-file=env/dev.json
///
/// Only the public project URL and the publishable key (sb_publishable_...,
/// or the legacy anon key) belong here.
/// The service-role key must never be in the app.
abstract final class SupabaseEnv {
  static const url = String.fromEnvironment('SUPABASE_URL');
  static const publishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
  );

  /// Without settings the app runs on the local stub (no backend).
  static bool get isConfigured => url.isNotEmpty && publishableKey.isNotEmpty;
}
