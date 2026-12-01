import 'package:flutter/foundation.dart';

import 'account_status.dart';

/// The signed-in user as the app needs it for routing and the profile header.
@immutable
class Session {
  const Session({
    required this.userId,
    required this.fullName,
    required this.whatsappNumber,
    required this.status,
    this.avatarPath,
    this.acceptedTermsVersion,
  });

  final String userId;
  final String fullName;

  /// E.164, e.g. `+923001234567`.
  final String whatsappNumber;
  final AccountStatus status;

  /// Path in the private avatars bucket, once a profile picture is set.
  final String? avatarPath;
  final String? acceptedTermsVersion;

  String get firstName {
    final trimmed = fullName.trim();
    if (trimmed.isEmpty) return '';
    return trimmed.split(RegExp(r'\s+')).first;
  }

  bool get hasAvatar => avatarPath != null;

  /// Name entered and terms accepted (registration step 1).
  bool get hasBasicDetails =>
      fullName.trim().isNotEmpty && acceptedTermsVersion != null;

  Session copyWith({
    String? fullName,
    AccountStatus? status,
    String? avatarPath,
    String? acceptedTermsVersion,
  }) => Session(
    userId: userId,
    fullName: fullName ?? this.fullName,
    whatsappNumber: whatsappNumber,
    status: status ?? this.status,
    avatarPath: avatarPath ?? this.avatarPath,
    acceptedTermsVersion: acceptedTermsVersion ?? this.acceptedTermsVersion,
  );

  @override
  bool operator ==(Object other) =>
      other is Session &&
      other.userId == userId &&
      other.fullName == fullName &&
      other.whatsappNumber == whatsappNumber &&
      other.status == status &&
      other.avatarPath == avatarPath &&
      other.acceptedTermsVersion == acceptedTermsVersion;

  @override
  int get hashCode => Object.hash(
    userId,
    fullName,
    whatsappNumber,
    status,
    avatarPath,
    acceptedTermsVersion,
  );
}
