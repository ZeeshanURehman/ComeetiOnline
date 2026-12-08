import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import '../../core/errors/app_failure.dart';
import '../../core/format/formatters.dart';
import '../demo/demo_backend.dart';

/// WhatsApp number sign-in. Supabase Auth creates, sends (through the
/// WhatsApp hook) and verifies the code; the app never sees or checks it.
abstract interface class PhoneAuthRepository {
  /// Sends a code to [phone]. [fullName] is stored on first sign-up. With
  /// [createAccount] false (sign-in), unknown numbers get no code.
  Future<void> requestCode(
    String phone, {
    String? fullName,
    bool createAccount = true,
  });

  /// Confirms the code. On success the session starts and the server moves
  /// the account from otp_pending to otp_verified.
  Future<void> verifyCode(String phone, String code);
}

class SupabasePhoneAuthRepository implements PhoneAuthRepository {
  SupabasePhoneAuthRepository(this._client);

  final sb.SupabaseClient _client;

  @override
  Future<void> requestCode(
    String phone, {
    String? fullName,
    bool createAccount = true,
  }) async {
    final e164 = _normalise(phone);
    final name = fullName?.trim();
    try {
      await _client.auth.signInWithOtp(
        phone: e164,
        // Delivered over WhatsApp by the Send SMS hook.
        channel: sb.OtpChannel.sms,
        shouldCreateUser: createAccount,
        data: (name == null || name.isEmpty) ? null : {'full_name': name},
      );
    } catch (error) {
      throw AppFailure.from(error);
    }
  }

  @override
  Future<void> verifyCode(String phone, String code) async {
    final e164 = _normalise(phone);
    if (!RegExp(r'^\d{6}$').hasMatch(code)) {
      throw const AppFailure(
        'Enter the 6-digit code.',
        kind: FailureKind.invalidInput,
      );
    }
    try {
      await _client.auth.verifyOTP(
        type: sb.OtpType.sms,
        phone: e164,
        token: code,
      );
    } catch (error) {
      throw AppFailure.from(error);
    }
  }

  String _normalise(String phone) {
    final e164 = normalizePakistaniMobile(phone);
    if (e164 == null) {
      throw const AppFailure(
        'Use a Pakistani mobile number (+92 3XX XXXXXXX).',
        kind: FailureKind.invalidInput,
      );
    }
    return e164;
  }
}

final phoneAuthRepositoryProvider = Provider<PhoneAuthRepository>(
  (ref) => ref.watch(demoBackendProvider),
);
