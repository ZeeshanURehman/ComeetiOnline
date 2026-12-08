import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import '../../core/errors/app_failure.dart';
import 'account_status.dart';
import 'session.dart';
import 'session_repository.dart';

/// Session backed by Supabase Auth and the caller's own `profiles` row
/// (readable only by its owner under RLS).
class SupabaseSessionRepository implements SessionRepository {
  SupabaseSessionRepository(this._client);

  final sb.SupabaseClient _client;

  static const profileColumns =
      'id, full_name, whatsapp_e164, account_status, avatar_path, accepted_terms_version';

  @override
  Future<Session?> restore() async {
    final user = _client.auth.currentUser;
    if (user == null) return null;
    try {
      final row = await _client
          .from('profiles')
          .select(profileColumns)
          .eq('id', user.id)
          .maybeSingle();
      // Signed in without a profile (e.g. a staff account): not an app user.
      if (row == null) {
        await _client.auth.signOut();
        return null;
      }
      return sessionFromProfileRow(row);
    } catch (error) {
      throw AppFailure.from(error);
    }
  }

  /// Sign-in, sign-out and token refresh, plus live changes to the user's
  /// own profile row (for example when staff approve the CNIC).
  @override
  Stream<void> get changes {
    late final StreamController<void> controller;
    StreamSubscription<sb.AuthState>? authSub;
    sb.RealtimeChannel? channel;

    void watchProfile(String? userId) {
      if (channel != null) {
        _client.removeChannel(channel!);
        channel = null;
      }
      if (userId == null) return;
      channel = _client
          .channel('profile:$userId')
          .onPostgresChanges(
            event: sb.PostgresChangeEvent.update,
            schema: 'public',
            table: 'profiles',
            filter: sb.PostgresChangeFilter(
              type: sb.PostgresChangeFilterType.eq,
              column: 'id',
              value: userId,
            ),
            callback: (_) => controller.add(null),
          )
          .subscribe();
    }

    controller = StreamController<void>(
      onListen: () {
        watchProfile(_client.auth.currentUser?.id);
        authSub = _client.auth.onAuthStateChange.listen((state) {
          switch (state.event) {
            case sb.AuthChangeEvent.signedIn:
            case sb.AuthChangeEvent.signedOut:
            case sb.AuthChangeEvent.userUpdated:
              watchProfile(state.session?.user.id);
              controller.add(null);
            default:
              break;
          }
        });
      },
      onCancel: () async {
        await authSub?.cancel();
        watchProfile(null);
      },
    );
    return controller.stream;
  }

  @override
  Future<void> signOut() => _client.auth.signOut();
}

/// Maps a `profiles` row to the app's [Session].
Session sessionFromProfileRow(Map<String, dynamic> row) => Session(
  userId: row['id'] as String,
  fullName: (row['full_name'] as String?) ?? '',
  whatsappNumber: (row['whatsapp_e164'] as String?) ?? '',
  status: AccountStatus.fromWire(row['account_status'] as String),
  avatarPath: row['avatar_path'] as String?,
  acceptedTermsVersion: row['accepted_terms_version'] as String?,
);
