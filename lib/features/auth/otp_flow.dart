import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors/app_failure.dart';
import '../../core/format/formatters.dart';
import '../../data/auth/phone_auth_repository.dart';
import '../../data/registration/registration_repository.dart';
import '../../data/session/session_controller.dart';

/// What the code was requested for.
@immutable
class OtpRequest {
  const OtpRequest({
    required this.phone,
    this.fullName,
    this.termsVersion,
    this.createAccount = false,
  });

  /// E.164, e.g. +923001234567.
  final String phone;

  /// Set when registering: saved with the accepted terms once verified.
  final String? fullName;
  final String? termsVersion;
  final bool createAccount;
}

@immutable
class OtpFlowState {
  const OtpFlowState({
    this.request,
    this.busy = false,
    this.error,
    this.resendAt,
  });

  final OtpRequest? request;
  final bool busy;
  final String? error;

  /// When "Resend code" becomes available.
  final DateTime? resendAt;

  OtpFlowState copyWith({
    OtpRequest? request,
    bool? busy,
    String? error,
    DateTime? resendAt,
  }) => OtpFlowState(
    request: request ?? this.request,
    busy: busy ?? this.busy,
    error: error,
    resendAt: resendAt ?? this.resendAt,
  );
}

/// Sends and checks WhatsApp codes. Kept outside the screens so a
/// verification finishes even when the router moves on mid-way.
class OtpFlowController extends Notifier<OtpFlowState> {
  static const resendDelay = Duration(seconds: 60);

  @override
  OtpFlowState build() => const OtpFlowState();

  PhoneAuthRepository get _auth => ref.read(phoneAuthRepositoryProvider);

  /// Sends a code. Returns true when the code screen should open.
  Future<bool> start({
    required String phoneInput,
    String? fullName,
    String? termsVersion,
    required bool createAccount,
  }) async {
    if (state.busy) return false;
    final phone = normalizePakistaniMobile(phoneInput);
    if (phone == null) {
      state = state.copyWith(
        error: 'Use a Pakistani mobile number (+92 3XX XXXXXXX).',
      );
      return false;
    }
    final request = OtpRequest(
      phone: phone,
      fullName: fullName?.trim(),
      termsVersion: termsVersion,
      createAccount: createAccount,
    );
    state = OtpFlowState(request: request, busy: true);
    try {
      await _auth.requestCode(
        phone,
        fullName: request.fullName,
        createAccount: createAccount,
      );
      state = OtpFlowState(
        request: request,
        resendAt: clock.now().add(resendDelay),
      );
      return true;
    } catch (error) {
      state = OtpFlowState(
        request: request,
        error: AppFailure.from(error).message,
      );
      return false;
    }
  }

  Future<bool> resend() async {
    final request = state.request;
    if (request == null || state.busy) return false;
    state = state.copyWith(busy: true);
    try {
      await _auth.requestCode(
        request.phone,
        fullName: request.fullName,
        createAccount: request.createAccount,
      );
      state = state.copyWith(
        busy: false,
        resendAt: clock.now().add(resendDelay),
      );
      return true;
    } catch (error) {
      state = state.copyWith(
        busy: false,
        error: AppFailure.from(error).message,
      );
      return false;
    }
  }

  /// Checks the code. One request at a time; the server decides.
  Future<bool> verify(String code) async {
    final request = state.request;
    if (request == null || state.busy) return false;
    state = state.copyWith(busy: true);
    try {
      await _auth.verifyCode(request.phone, code);
    } catch (error) {
      state = state.copyWith(
        busy: false,
        error: AppFailure.from(error).message,
      );
      return false;
    }

    // Registration: save the name and accepted terms. If this fails, the
    // details step asks for them again.
    if (request.fullName != null && request.termsVersion != null) {
      try {
        await ref
            .read(registrationRepositoryProvider)
            .submitBasicDetails(
              fullName: request.fullName!,
              termsVersion: request.termsVersion!,
            );
      } catch (_) {}
    }
    state = const OtpFlowState();
    ref.read(sessionControllerProvider.notifier).refresh();
    return true;
  }

  void clearError() => state = state.copyWith();
}

final otpFlowProvider = NotifierProvider<OtpFlowController, OtpFlowState>(
  OtpFlowController.new,
);
