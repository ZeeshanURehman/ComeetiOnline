import 'dart:async';

import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/app_config.dart';
import '../../core/errors/app_failure.dart';
import '../../core/format/formatters.dart';
import '../account/account_repository.dart';
import '../auth/phone_auth_repository.dart';
import '../registration/registration_models.dart';
import '../registration/registration_repository.dart';
import '../session/account_status.dart';
import '../session/session.dart';
import '../session/session_repository.dart';
import 'demo_content.dart';

/// In-memory stand-in for Supabase, used by dev builds that have no backend
/// configured. Nothing is stored or sent anywhere; every value is fictional.
/// The verification code is always [demoCode]. In staging and prod builds it
/// refuses to sign anyone in.
class DemoBackend
    implements
        SessionRepository,
        PhoneAuthRepository,
        RegistrationRepository,
        AccountRepository {
  DemoBackend({required this.enabled});

  /// Demo competitions, results, notifications and support tickets.
  late final DemoContent content = DemoContent(() => _session);

  static const demoCode = '123456';

  final bool enabled;
  final _changes = StreamController<void>.broadcast();
  final Map<String, Uint8List> _avatars = {};
  final List<IdentitySubmission> _submissions = [];
  Session? _session;
  String? _pendingName;

  /// Number of CNIC uploads received (for tests and the dev controls).
  int get cnicUploads => _uploads;
  int _uploads = 0;
  Uint8List? lastCnicFront;

  void _set(Session? session) {
    _session = session;
    _changes.add(null);
  }

  // SessionRepository ---------------------------------------------------------

  @override
  Future<Session?> restore() async => _session;

  @override
  Stream<void> get changes => _changes.stream;

  @override
  Future<void> signOut() async => _set(null);

  // PhoneAuthRepository -------------------------------------------------------

  @override
  Future<void> requestCode(
    String phone, {
    String? fullName,
    bool createAccount = true,
  }) async {
    if (!enabled) {
      throw const AppFailure('Sign-in is not available in this build.');
    }
    if (normalizePakistaniMobile(phone) == null) {
      throw const AppFailure(
        'Use a Pakistani mobile number (+92 3XX XXXXXXX).',
        kind: FailureKind.invalidInput,
      );
    }
    _pendingName = fullName?.trim();
  }

  @override
  Future<void> verifyCode(String phone, String code) async {
    final e164 = normalizePakistaniMobile(phone);
    if (!enabled || e164 == null) {
      throw const AppFailure('Sign-in is not available in this build.');
    }
    if (code != demoCode) {
      throw const AppFailure(
        'That code is wrong or has expired. Request a new code.',
        kind: FailureKind.invalidCode,
      );
    }
    final name = _pendingName ?? '';
    _set(
      Session(
        userId: 'demo-user',
        fullName: name,
        whatsappNumber: e164,
        status: name.isEmpty
            ? AccountStatus.incomplete
            : AccountStatus.otpVerified,
      ),
    );
  }

  // RegistrationRepository ----------------------------------------------------

  @override
  Future<AppSettings> settings() async => AppSettings.defaults;

  @override
  Future<void> submitBasicDetails({
    required String fullName,
    required String termsVersion,
  }) async {
    final s = _requireSession();
    _set(
      s.copyWith(
        fullName: fullName.trim(),
        acceptedTermsVersion: termsVersion,
        status: s.status == AccountStatus.incomplete
            ? AccountStatus.otpVerified
            : s.status,
      ),
    );
  }

  @override
  Future<void> uploadAvatar(Uint8List jpeg) async {
    final s = _requireSession();
    final path = '${s.userId}/avatar-${_avatars.length}.jpg';
    _avatars[path] = jpeg;
    var next = s.copyWith(avatarPath: path);
    if (next.status == AccountStatus.cnicVerified && next.hasBasicDetails) {
      next = next.copyWith(status: AccountStatus.approved);
    }
    _set(next);
  }

  @override
  Future<ImageProvider?> avatarImage(String path) async {
    final bytes = _avatars[path];
    return bytes == null ? null : MemoryImage(bytes);
  }

  @override
  Future<IdentityHistory> identityHistory() async => _submissions.isEmpty
      ? IdentityHistory.empty
      : IdentityHistory(
          latest: _submissions.last,
          attemptsUsed: _submissions.length,
        );

  @override
  Future<void> submitCnic({
    required String cnicNumber,
    required Uint8List front,
    required Uint8List back,
    required String consentVersion,
  }) async {
    final s = _requireSession();
    if (s.status != AccountStatus.otpVerified &&
        s.status != AccountStatus.cnicRejected) {
      throw const AppFailure(
        'Your account is not ready for CNIC upload',
        kind: FailureKind.rule,
      );
    }
    if (_submissions.length >= AppSettings.defaults.maxCnicAttempts) {
      throw const AppFailure(
        'You have used all CNIC upload attempts. Please contact support.',
        kind: FailureKind.rule,
      );
    }
    _uploads++;
    lastCnicFront = front;
    _submissions.add(
      IdentitySubmission(
        attemptNo: _submissions.length + 1,
        status: ReviewStatus.pending,
      ),
    );
    _set(s.copyWith(status: AccountStatus.cnicPending));
  }

  // AccountRepository ---------------------------------------------------------

  @override
  Future<void> deleteAccount() async {
    _requireSession();
    _avatars.clear();
    _submissions.clear();
    _set(null);
  }

  // Developer controls --------------------------------------------------------

  /// Enters the app as a fictional user in [status].
  void signInAs(AccountStatus status) {
    final complete = status.index >= AccountStatus.otpVerified.index;
    _set(
      Session(
        userId: 'demo-user',
        fullName: 'Demo User',
        whatsappNumber: '+923000000000',
        status: status,
        acceptedTermsVersion: complete
            ? AppSettings.defaults.termsVersion
            : null,
        avatarPath: status.index >= AccountStatus.cnicPending.index
            ? 'demo-user/avatar.jpg'
            : null,
      ),
    );
  }

  /// Simulates the staff decision on a pending CNIC.
  void simulateReview({required bool approve, RejectionReason? reason}) {
    final s = _requireSession();
    if (_submissions.isEmpty) return;
    final latest = _submissions.removeLast();
    _submissions.add(
      IdentitySubmission(
        attemptNo: latest.attemptNo,
        status: approve ? ReviewStatus.approved : ReviewStatus.rejected,
        rejectionReason: approve ? null : (reason ?? RejectionReason.blurry),
      ),
    );
    final verified = s.copyWith(
      status: approve ? AccountStatus.cnicVerified : AccountStatus.cnicRejected,
    );
    _set(
      approve && verified.hasAvatar && verified.hasBasicDetails
          ? verified.copyWith(status: AccountStatus.approved)
          : verified,
    );
  }

  Session _requireSession() {
    final s = _session;
    if (s == null) {
      throw const AppFailure(
        'Please sign in again.',
        kind: FailureKind.forbidden,
      );
    }
    return s;
  }
}

final demoBackendProvider = Provider<DemoBackend>(
  (ref) => DemoBackend(enabled: ref.watch(appConfigProvider).showDevTools),
);

/// True when the app runs on [DemoBackend] (no Supabase settings).
final usingDemoBackendProvider = Provider<bool>((ref) => true);
