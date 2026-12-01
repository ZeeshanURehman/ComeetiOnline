import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import '../../core/errors/app_failure.dart';
import '../demo/demo_backend.dart';

/// Account deletion. The caller first re-confirms a WhatsApp code (through
/// PhoneAuthRepository); the server refuses without a fresh code.
abstract interface class AccountRepository {
  Future<void> deleteAccount();
}

class SupabaseAccountRepository implements AccountRepository {
  SupabaseAccountRepository(this._client);

  final sb.SupabaseClient _client;

  @override
  Future<void> deleteAccount() async {
    try {
      await _client.functions.invoke(
        'delete-account',
        body: {'confirm': 'DELETE'},
      );
    } catch (error) {
      throw AppFailure.from(error);
    }
    // The user no longer exists; clear the local session.
    await _client.auth.signOut(scope: sb.SignOutScope.local);
  }
}

final accountRepositoryProvider = Provider<AccountRepository>(
  (ref) => ref.watch(demoBackendProvider),
);
