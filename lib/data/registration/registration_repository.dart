import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import '../../core/errors/app_failure.dart';
import '../demo/demo_backend.dart';
import 'registration_models.dart';

/// Registration steps after WhatsApp verification.
abstract interface class RegistrationRepository {
  Future<AppSettings> settings();

  /// Name and accepted terms (step 1).
  Future<void> submitBasicDetails({
    required String fullName,
    required String termsVersion,
  });

  /// Square JPEG, already cropped, resized and without metadata.
  Future<void> uploadAvatar(Uint8List jpeg);

  /// Image for a stored profile picture, or null if unavailable.
  Future<ImageProvider?> avatarImage(String path);

  /// The user's own submissions: latest status and attempts used.
  Future<IdentityHistory> identityHistory();

  /// Sends the CNIC number and both photos to the identity-upload function,
  /// which validates them, removes metadata and stores them privately.
  Future<void> submitCnic({
    required String cnicNumber,
    required Uint8List front,
    required Uint8List back,
    required String consentVersion,
  });
}

class SupabaseRegistrationRepository implements RegistrationRepository {
  SupabaseRegistrationRepository(this._client);

  final sb.SupabaseClient _client;

  String get _uid {
    final id = _client.auth.currentUser?.id;
    if (id == null) {
      throw const AppFailure(
        'Please sign in again.',
        kind: FailureKind.forbidden,
      );
    }
    return id;
  }

  Future<T> _guard<T>(Future<T> Function() body) async {
    try {
      return await body();
    } catch (error) {
      throw AppFailure.from(error);
    }
  }

  @override
  Future<AppSettings> settings() => _guard(() async {
    final row = await _client
        .from('app_config')
        .select(
          'terms_version, max_cnic_attempts, cnic_retention_days, min_age, '
          'min_app_version, maintenance',
        )
        .single();
    return AppSettings.fromRow(row);
  });

  @override
  Future<void> submitBasicDetails({
    required String fullName,
    required String termsVersion,
  }) => _guard(
    () => _client.rpc<void>(
      'submit_basic_details',
      params: {'p_full_name': fullName, 'p_terms_version': termsVersion},
    ),
  );

  @override
  Future<void> uploadAvatar(Uint8List jpeg) => _guard(() async {
    final uid = _uid;
    final bucket = _client.storage.from('avatars');
    final previous = await _client
        .from('profiles')
        .select('avatar_path')
        .eq('id', uid)
        .single();
    final path = '$uid/avatar-${DateTime.now().millisecondsSinceEpoch}.jpg';
    await bucket.uploadBinary(
      path,
      jpeg,
      fileOptions: const sb.FileOptions(contentType: 'image/jpeg'),
    );
    await _client.from('profiles').update({'avatar_path': path}).eq('id', uid);
    final old = previous['avatar_path'] as String?;
    if (old != null && old != path) {
      await bucket.remove([old]).catchError((_) => <sb.FileObject>[]);
    }
  });

  @override
  Future<ImageProvider?> avatarImage(String path) async {
    try {
      final url = await _client.storage
          .from('avatars')
          .createSignedUrl(path, 3600);
      return NetworkImage(url);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<IdentityHistory> identityHistory() => _guard(() async {
    final rows = await _client
        .from('identity_submissions')
        .select('attempt_no, status, rejection_reason, rejection_note')
        .order('attempt_no', ascending: false);
    if (rows.isEmpty) return IdentityHistory.empty;
    return IdentityHistory(
      latest: IdentitySubmission.fromRow(rows.first),
      attemptsUsed: rows.length,
    );
  });

  @override
  Future<void> submitCnic({
    required String cnicNumber,
    required Uint8List front,
    required Uint8List back,
    required String consentVersion,
  }) => _guard(() async {
    // All parts go as files: the client sets a JSON content type whenever a
    // body map is given, which would break the multipart request.
    await _client.functions.invoke(
      'identity-upload',
      files: [
        http.MultipartFile.fromString('cnic', cnicNumber),
        http.MultipartFile.fromString('consent', consentVersion),
        http.MultipartFile.fromBytes('front', front, filename: 'front.jpg'),
        http.MultipartFile.fromBytes('back', back, filename: 'back.jpg'),
      ],
    );
  });
}

final registrationRepositoryProvider = Provider<RegistrationRepository>(
  (ref) => ref.watch(demoBackendProvider),
);

/// Public settings (terms version, attempt limit, retention).
final appSettingsProvider = FutureProvider<AppSettings>(
  (ref) => ref.watch(registrationRepositoryProvider).settings(),
);

/// The user's own CNIC submissions (status, reason, attempts used).
final identityHistoryProvider = FutureProvider.autoDispose<IdentityHistory>(
  (ref) => ref.watch(registrationRepositoryProvider).identityHistory(),
);
