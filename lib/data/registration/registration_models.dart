import 'package:flutter/foundation.dart';

/// Public settings from `app_config`.
@immutable
class AppSettings {
  const AppSettings({
    required this.termsVersion,
    required this.maxCnicAttempts,
    required this.cnicRetentionDays,
    required this.minAge,
    this.minAppVersion = '1.0.0',
    this.maintenance = false,
  });

  static const defaults = AppSettings(
    termsVersion: '2026-11',
    maxCnicAttempts: 3,
    cnicRetentionDays: 30,
    minAge: 18,
  );

  factory AppSettings.fromRow(Map<String, dynamic> row) => AppSettings(
    termsVersion: row['terms_version'] as String,
    maxCnicAttempts: row['max_cnic_attempts'] as int,
    cnicRetentionDays: row['cnic_retention_days'] as int,
    minAge: row['min_age'] as int,
    minAppVersion: (row['min_app_version'] as String?) ?? '1.0.0',
    maintenance: (row['maintenance'] as bool?) ?? false,
  );

  final String termsVersion;
  final int maxCnicAttempts;
  final int cnicRetentionDays;
  final int minAge;
  final String minAppVersion;
  final bool maintenance;
}

enum ReviewStatus { pending, approved, rejected }

/// Reasons staff can give, mirroring `cnic_rejection_reason`.
enum RejectionReason { blurry, mismatch, expired, duplicate, underage, other }

/// What a user may see of their own CNIC submission: status and reason only.
@immutable
class IdentitySubmission {
  const IdentitySubmission({
    required this.attemptNo,
    required this.status,
    this.rejectionReason,
    this.rejectionNote,
  });

  factory IdentitySubmission.fromRow(Map<String, dynamic> row) =>
      IdentitySubmission(
        attemptNo: row['attempt_no'] as int,
        status: ReviewStatus.values.byName(row['status'] as String),
        rejectionReason: switch (row['rejection_reason']) {
          final String r => RejectionReason.values.asNameMap()[r],
          _ => null,
        },
        rejectionNote: row['rejection_note'] as String?,
      );

  final int attemptNo;
  final ReviewStatus status;
  final RejectionReason? rejectionReason;
  final String? rejectionNote;
}

@immutable
class IdentityHistory {
  const IdentityHistory({required this.latest, required this.attemptsUsed});

  static const empty = IdentityHistory(latest: null, attemptsUsed: 0);

  final IdentitySubmission? latest;
  final int attemptsUsed;
}

/// Version of the CNIC consent text the user agrees to. Stored with each
/// submission; change it whenever the consent wording changes.
const cnicConsentVersion = 'cnic-consent-2026-12';
