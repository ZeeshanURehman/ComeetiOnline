import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app/app.dart';
import 'core/storage/preferences.dart';
import 'data/account/account_repository.dart';
import 'data/auth/phone_auth_repository.dart';
import 'data/competitions/competition_repository.dart';
import 'data/demo/demo_backend.dart';
import 'data/registration/registration_repository.dart';
import 'data/session/session_repository.dart';
import 'data/session/supabase_session_repository.dart';
import 'data/supabase/supabase_env.dart';
import 'data/support/support_repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();

  final overrides = [sharedPreferencesProvider.overrideWithValue(prefs)];

  // Without SUPABASE_URL and SUPABASE_PUBLISHABLE_KEY dev builds run on the in-memory demo backend.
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
      registrationRepositoryProvider.overrideWithValue(
        SupabaseRegistrationRepository(client),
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

  runApp(ProviderScope(overrides: overrides, child: const ComeetiApp()));
}
