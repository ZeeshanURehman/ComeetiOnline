import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app/app.dart';
import 'core/config/app_config.dart';
import 'core/storage/preferences.dart';
import 'data/account/account_repository.dart';
import 'data/auth/phone_auth_repository.dart';
import 'data/competitions/competition_repository.dart';
import 'data/demo/demo_backend.dart';
import 'data/registration/identity_locked_repository.dart';
import 'data/registration/registration_repository.dart';
import 'data/session/session_repository.dart';
import 'data/session/supabase_session_repository.dart';
import 'data/supabase/supabase_env.dart';
import 'data/support/support_repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();

  final overrides = [sharedPreferencesProvider.overrideWithValue(prefs)];

  // Without SUPABASE_URL and SUPABASE_PUBLISHABLE_KEY (the demonstration
  // app, including the CI debug APK) nothing connects to Supabase or any
  // other service: every repository is the on-device demo backend.
  if (SupabaseEnv.isConfigured) {
    await Supabase.initialize(
      url: SupabaseEnv.url,
      publishableKey: SupabaseEnv.publishableKey,
    );
    final client = Supabase.instance.client;
    overrides.addAll([
      sessionRepositoryProvider.overrideWithValue(
        SupabaseSessionRepository(client),
      ),
      phoneAuthRepositoryProvider.overrideWithValue(
        SupabasePhoneAuthRepository(client),
      ),
      // Real CNIC uploads stay switched off until separately approved.
      registrationRepositoryProvider.overrideWithValue(
        AppConfig.fromEnvironment().identityCollectionEnabled
            ? SupabaseRegistrationRepository(client)
            : IdentityLockedRegistrationRepository(
                SupabaseRegistrationRepository(client),
              ),
      ),
      competitionRepositoryProvider.overrideWithValue(
        SupabaseCompetitionRepository(client),
      ),
      supportRepositoryProvider.overrideWithValue(
        SupabaseSupportRepository(client),
      ),
      accountRepositoryProvider.overrideWithValue(
        SupabaseAccountRepository(client),
      ),
      usingDemoBackendProvider.overrideWithValue(false),
    ]);
  }

  runApp(
    ProviderScope(
      overrides: overrides,
      retry: noAutomaticRetry,
      child: const ComeetiApp(),
    ),
  );
}
