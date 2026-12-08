/// Mirrors the `account_status` enum in Supabase (proposal section 5).
///
/// Only server functions change it. The app reads it to choose a screen; the
/// real access gate is RLS on the server.
enum AccountStatus {
  incomplete,
  otpPending,
  otpVerified,
  cnicPending,
  cnicVerified,
  cnicRejected,
  approved,
  suspended;

  /// Database value, e.g. `otp_pending`.
  String get wireName => switch (this) {
    incomplete => 'incomplete',
    otpPending => 'otp_pending',
    otpVerified => 'otp_verified',
    cnicPending => 'cnic_pending',
    cnicVerified => 'cnic_verified',
    cnicRejected => 'cnic_rejected',
    approved => 'approved',
    suspended => 'suspended',
  };

  static AccountStatus fromWire(String value) =>
      AccountStatus.values.firstWhere(
        (s) => s.wireName == value,
        orElse: () =>
            throw ArgumentError.value(value, 'value', 'Unknown account status'),
      );

  /// Only approved accounts can open the four tabs.
  bool get canUseApp => this == approved;
}
