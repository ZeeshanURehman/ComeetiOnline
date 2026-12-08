import 'package:supabase_flutter/supabase_flutter.dart';

/// A failure the app can show as is: plain language, no raw codes.
class AppFailure implements Exception {
  const AppFailure(this.message, {this.kind = FailureKind.unknown});

  final String message;
  final FailureKind kind;

  static const generic = AppFailure('Something went wrong. Please try again.');

  /// Maps backend errors to user-facing failures.
  ///
  /// Messages written by our own database functions (rule errors) are safe
  /// to show. Postgres's own messages (table names, policies) are not.
  factory AppFailure.from(Object error) {
    if (error is AppFailure) return error;
    if (error is AuthException) return _fromAuth(error);
    if (error is PostgrestException) return _fromPostgrest(error);
    if (error is FunctionException) return _fromFunction(error);
    return generic;
  }

  /// Edge Functions answer {"error": "..."} with messages written for users.
  static AppFailure _fromFunction(FunctionException e) {
    if (e.status == 401) {
      return const AppFailure(
        'Please sign in again.',
        kind: FailureKind.forbidden,
      );
    }
    final details = e.details;
    if (e.status >= 400 &&
        e.status < 500 &&
        details is Map &&
        details['error'] is String) {
      return AppFailure(details['error'] as String, kind: FailureKind.rule);
    }
    return generic;
  }

  static AppFailure _fromAuth(AuthException e) {
    switch (e.code) {
      case 'otp_disabled':
        return const AppFailure(
          'No account uses this number yet. Create an account instead.',
          kind: FailureKind.notRegistered,
        );
      case 'otp_expired':
        return const AppFailure(
          'That code is wrong or has expired. Request a new code.',
          kind: FailureKind.invalidCode,
        );
      case 'over_sms_send_rate_limit':
      case 'over_request_rate_limit':
        return const AppFailure(
          'Too many attempts. Please wait a minute and try again.',
          kind: FailureKind.rateLimited,
        );
      case 'sms_send_failed':
      case 'hook_timeout':
      case 'hook_timeout_after_retry':
      case 'unexpected_failure':
        return const AppFailure(
          'We could not send the WhatsApp code. Please try again.',
          kind: FailureKind.deliveryFailed,
        );
    }
    if (e.message.contains('Pakistani mobile')) {
      return const AppFailure(
        'Use a Pakistani mobile number (+92 3XX XXXXXXX).',
        kind: FailureKind.invalidInput,
      );
    }
    if (e.statusCode == null) {
      return const AppFailure(
        'No connection. Check your internet and try again.',
        kind: FailureKind.offline,
      );
    }
    return generic;
  }

  static AppFailure _fromPostgrest(PostgrestException e) {
    final message = e.message;
    final systemMessage =
        message.startsWith('permission denied') ||
        message.startsWith('new row violates');
    switch (e.code) {
      case 'P0001':
      case 'P0002':
      case '23505':
        return AppFailure(message, kind: FailureKind.rule);
      case '42501':
        return systemMessage
            ? const AppFailure(
                'You do not have access to this.',
                kind: FailureKind.forbidden,
              )
            : AppFailure(message, kind: FailureKind.forbidden);
    }
    return generic;
  }

  @override
  String toString() => 'AppFailure(${kind.name}): $message';
}

enum FailureKind {
  unknown,
  notRegistered,
  offline,
  invalidInput,
  invalidCode,
  rateLimited,
  deliveryFailed,
  forbidden,
  rule,
}
