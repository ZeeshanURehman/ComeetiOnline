import 'dart:async';
import 'dart:convert';

import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/config/app_config.dart';
import '../../core/errors/app_failure.dart';
import '../../core/format/formatters.dart';
import '../../core/storage/preferences.dart';
import '../account/account_repository.dart';
import '../auth/phone_auth_repository.dart';
import '../registration/registration_models.dart';
import '../registration/registration_repository.dart';
import '../session/account_status.dart';
import '../session/session.dart';
import '../session/session_repository.dart';
import 'demo_content.dart';

/// Stand-in for Supabase, used by builds that have no backend configured
/// (the demonstration app). Nothing is sent anywhere: state is kept on the
/// device only, so a demo account and its entries survive a restart, and
/// every value is fictional. No WhatsApp message is ever sent; the
/// verification code is always [demoCode]. In staging and prod builds it
/// refuses to sign anyone in.
class DemoBackend
    implements
        SessionRepository,
        PhoneAuthRepository,
        RegistrationRepository,
        AccountRepository {
  DemoBackend({required this.enabled, SharedPreferences? prefs})
    : _prefs = prefs {
    _load();
  }

  /// Demo competitions, results, notifications and support tickets.
  late final DemoContent content = DemoContent(() => _session, _save);

  static const storageKey = 'zyvo_demo_state_v1';
  final SharedPreferences? _prefs;

  static const demoCode = '123456';

  final bool enabled;
  final _changes = StreamController<void>.broadcast();
  final Map<String, Uint8List> _avatars = {};
  final List<IdentitySubmission> _submissions = [];
  Session? _session;

  /// The demo account on this device, kept after logging out so the same
  /// number can sign in again (journey B).
  Session? _account;
  String? _pendingName;
  bool _pendingCreate = true;

  /// Number of CNIC uploads received (for tests and the dev controls).
  int get cnicUploads => _uploads;
  int _uploads = 0;
  Uint8List? lastCnicFront;

  void _set(Session? session) {
    _session = session;
    if (session != null) _account = session;
    _save();
    _changes.add(null);
  }

  // Device storage (fictional data only) --------------------------------------

  void _save() {
    final prefs = _prefs;
    if (prefs == null) return;
    final a = _account;
    final avatar = a?.avatarPath == null ? null : _avatars[a!.avatarPath];
    unawaited(
      prefs.setString(
        storageKey,
        jsonEncode({
          'signedIn': _session != null,
          if (a != null)
            'account': {
              'userId': a.userId,
              'fullName': a.fullName,
              'phone': a.whatsappNumber,
              'status': a.status.wireName,
              'avatarPath': a.avatarPath,
              'terms': a.acceptedTermsVersion,
            },
          if (avatar != null) 'avatar': base64Encode(avatar),
          'submissions': [
            for (final x in _submissions)
              {
                'attempt': x.attemptNo,
                'status': x.status.name,
                'reason': x.rejectionReason?.name,
              },
          ],
          'content': content.toJson(),
        }),
      ),
    );
  }

  void _load() {
    final raw = _prefs?.getString(storageKey);
    if (raw == null) return;
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      final a = j['account'] as Map<String, dynamic>?;
      if (a != null) {
        _account = Session(
          userId: a['userId'] as String,
          fullName: a['fullName'] as String,
          whatsappNumber: a['phone'] as String,
          status: AccountStatus.fromWire(a['status'] as String),
          avatarPath: a['avatarPath'] as String?,
          acceptedTermsVersion: a['terms'] as String?,
        );
        final avatar = j['avatar'] as String?;
        if (avatar != null && _account!.avatarPath != null) {
          _avatars[_account!.avatarPath!] = base64Decode(avatar);
        }
        if (j['signedIn'] == true) _session = _account;
      }
      for (final x in (j['submissions'] as List? ?? const [])) {
        final m = x as Map<String, dynamic>;
        final reason = m['reason'] as String?;
        _submissions.add(
          IdentitySubmission(
            attemptNo: m['attempt'] as int,
            status: ReviewStatus.values.byName(m['status'] as String),
            rejectionReason: reason == null
                ? null
                : RejectionReason.values.byName(reason),
          ),
        );
      }
      content.restore(j['content'] as Map<String, dynamic>? ?? const {});
    } on Object {
      // Unreadable demo data: start again with a clean demo.
      _account = null;
      _session = null;
      _submissions.clear();
      _avatars.clear();
      unawaited(_prefs?.remove(storageKey));
    }
  }

  /// Starts a fresh demo account, forgetting the previous one's data.
  void _resetAccountData() {
    _avatars.clear();
    _submissions.clear();
    content.reset();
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
    _pendingCreate = createAccount;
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
    // Signing in with the number of the demo account on this device
    // restores it, with its entries.
    final existing = _account;
    if (!_pendingCreate &&
        existing != null &&
        existing.whatsappNumber == e164) {
      _set(existing);
      return;
    }
    _resetAccountData();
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
    _resetAccountData();
    _account = null;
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

  /// Approves the pending sample CNIC, as staff would. Offered on the
  /// account status screen of demonstration builds only.
  void approveSampleReview() => simulateReview(approve: true);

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
  (ref) => DemoBackend(
    enabled: ref.watch(appConfigProvider).showDevTools,
    prefs: ref.watch(sharedPreferencesProvider),
  ),
);

/// True when the app runs on [DemoBackend] (no Supabase settings).
final usingDemoBackendProvider = Provider<bool>((ref) => true);
