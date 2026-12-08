import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';

import '../../core/errors/app_failure.dart';
import 'registration_models.dart';
import 'registration_repository.dart';

/// Wraps the production registration repository while real identity
/// collection is not approved: everything works except sending CNIC data,
/// which is refused in the app so the identity upload service is never
/// called. Used only by builds that have a production backend.
class IdentityLockedRegistrationRepository implements RegistrationRepository {
  const IdentityLockedRegistrationRepository(this._inner);

  final RegistrationRepository _inner;

  @override
  Future<AppSettings> settings() => _inner.settings();

  @override
  Future<void> submitBasicDetails({
    required String fullName,
    required String termsVersion,
  }) =>
      _inner.submitBasicDetails(fullName: fullName, termsVersion: termsVersion);

  @override
  Future<void> uploadAvatar(Uint8List jpeg) => _inner.uploadAvatar(jpeg);

  @override
  Future<ImageProvider?> avatarImage(String path) => _inner.avatarImage(path);

  @override
  Future<IdentityHistory> identityHistory() => _inner.identityHistory();

  @override
  Future<void> submitCnic({
    required String cnicNumber,
    required Uint8List front,
    required Uint8List back,
    required String consentVersion,
  }) async => throw const AppFailure(
    'Identity verification is not available yet.',
    kind: FailureKind.rule,
  );
}
