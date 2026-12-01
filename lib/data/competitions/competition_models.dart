import 'package:flutter/foundation.dart';

enum CompetitionStatus {
  draft,
  scheduled,
  open,
  closed,
  resultsPublished,
  cancelled;

  static CompetitionStatus fromWire(String v) => switch (v) {
    'results_published' => resultsPublished,
    _ => CompetitionStatus.values.byName(v),
  };
}

/// Home filter chips.
enum CompetitionFilter {
  open([CompetitionStatus.open]),
  upcoming([CompetitionStatus.scheduled]),
  closed([CompetitionStatus.closed, CompetitionStatus.resultsPublished]);

  const CompetitionFilter(this.statuses);
  final List<CompetitionStatus> statuses;
}

@immutable
class CompetitionImage {
  const CompetitionImage({required this.path, required this.altText});
  final String path;
  final String altText;
}

DateTime _date(Object? v) => DateTime.parse(v as String).toUtc();
DateTime? _dateOrNull(Object? v) => v == null ? null : _date(v);

/// A competition as the app shows it (from the `competition_feed` view).
@immutable
class Competition {
  const Competition({
    required this.id,
    required this.title,
    required this.prizeTitle,
    required this.description,
    required this.prizeValuePkr,
    required this.opensAt,
    required this.closesAt,
    required this.status,
    required this.isDemo,
    required this.images,
    required this.verifiedParticipants,
    this.featuredRank,
    this.maxParticipants,
    this.rulesVersion,
    this.rulesText,
    this.minAge = 18,
    this.myReference,
    this.myParticipatedAt,
  });

  factory Competition.fromRow(Map<String, dynamic> r) => Competition(
    id: r['id'] as String,
    title: r['title'] as String,
    prizeTitle: r['prize_title'] as String,
    description: (r['description'] as String?) ?? '',
    prizeValuePkr: (r['prize_value_pkr'] as num).toInt(),
    opensAt: _date(r['opens_at']),
    closesAt: _date(r['closes_at']),
    status: CompetitionStatus.fromWire(r['status'] as String),
    isDemo: r['is_demo'] as bool? ?? true,
    featuredRank: r['featured_rank'] as int?,
    maxParticipants: r['max_participants'] as int?,
    rulesVersion: r['rules_version'] as int?,
    rulesText: r['rules_text'] as String?,
    minAge:
        ((r['eligibility'] as Map<String, dynamic>?)?['min_age'] as num?)
            ?.toInt() ??
        18,
    images: [
      for (final i in (r['images'] as List<dynamic>? ?? const []))
        CompetitionImage(
          path: (i as Map<String, dynamic>)['path'] as String,
          altText: i['alt_text'] as String,
        ),
    ],
    verifiedParticipants: (r['verified_participants'] as num?)?.toInt() ?? 0,
    myReference: r['my_reference'] as String?,
    myParticipatedAt: _dateOrNull(r['my_participated_at']),
  );

  final String id;
  final String title;
  final String prizeTitle;
  final String description;
  final int prizeValuePkr;
  final DateTime opensAt;
  final DateTime closesAt;
  final CompetitionStatus status;
  final bool isDemo;
  final int? featuredRank;
  final int? maxParticipants;
  final int? rulesVersion;
  final String? rulesText;
  final int minAge;
  final List<CompetitionImage> images;
  final int verifiedParticipants;
  final String? myReference;
  final DateTime? myParticipatedAt;

  bool get isParticipating => myReference != null;

  bool get isFull =>
      maxParticipants != null && verifiedParticipants >= maxParticipants!;

  /// Whether "Participate" can be offered. The server decides for real.
  bool canParticipate(DateTime now) =>
      status == CompetitionStatus.open &&
      !isParticipating &&
      !isFull &&
      !now.isBefore(opensAt) &&
      now.isBefore(closesAt);

  Competition copyWith({
    String? myReference,
    DateTime? myParticipatedAt,
    int? verifiedParticipants,
  }) => Competition(
    id: id,
    title: title,
    prizeTitle: prizeTitle,
    description: description,
    prizeValuePkr: prizeValuePkr,
    opensAt: opensAt,
    closesAt: closesAt,
    status: status,
    isDemo: isDemo,
    images: images,
    verifiedParticipants: verifiedParticipants ?? this.verifiedParticipants,
    featuredRank: featuredRank,
    maxParticipants: maxParticipants,
    rulesVersion: rulesVersion,
    rulesText: rulesText,
    minAge: minAge,
    myReference: myReference ?? this.myReference,
    myParticipatedAt: myParticipatedAt ?? this.myParticipatedAt,
  );
}

/// One of the user's own entries (My Games).
@immutable
class MyEntry {
  const MyEntry({
    required this.reference,
    required this.createdAt,
    required this.competitionId,
    required this.title,
    required this.prizeTitle,
    required this.prizeValuePkr,
    required this.competitionStatus,
    required this.isDemo,
    this.imagePath,
  });

  factory MyEntry.fromRow(Map<String, dynamic> r) => MyEntry(
    reference: r['reference'] as String,
    createdAt: _date(r['created_at']),
    competitionId: r['competition_id'] as String,
    title: r['title'] as String,
    prizeTitle: r['prize_title'] as String,
    prizeValuePkr: (r['prize_value_pkr'] as num).toInt(),
    competitionStatus: CompetitionStatus.fromWire(
      r['competition_status'] as String,
    ),
    isDemo: r['is_demo'] as bool? ?? true,
    imagePath: r['image_path'] as String?,
  );

  final String reference;
  final DateTime createdAt;
  final String competitionId;
  final String title;
  final String prizeTitle;
  final int prizeValuePkr;
  final CompetitionStatus competitionStatus;
  final bool isDemo;
  final String? imagePath;
}

@immutable
class Winner {
  const Winner({
    required this.displayName,
    required this.city,
    required this.position,
  });
  final String displayName;
  final String city;
  final int position;
}

/// A published result (Results tab).
@immutable
class PublishedResult {
  const PublishedResult({
    required this.competitionId,
    required this.announcedAt,
    required this.summary,
    required this.isDemo,
    required this.title,
    required this.prizeTitle,
    required this.prizeValuePkr,
    required this.winners,
    this.imagePath,
  });

  factory PublishedResult.fromRow(Map<String, dynamic> r) => PublishedResult(
    competitionId: r['competition_id'] as String,
    announcedAt: _date(r['announced_at']),
    summary: (r['summary'] as String?) ?? '',
    isDemo: r['is_demo'] as bool? ?? true,
    title: r['title'] as String,
    prizeTitle: r['prize_title'] as String,
    prizeValuePkr: (r['prize_value_pkr'] as num).toInt(),
    imagePath: r['image_path'] as String?,
    winners: [
      for (final w in (r['winners'] as List<dynamic>? ?? const []))
        Winner(
          displayName: (w as Map<String, dynamic>)['display_name'] as String,
          city: w['city'] as String,
          position: (w['position'] as num).toInt(),
        ),
    ],
  );

  final String competitionId;
  final DateTime announcedAt;
  final String summary;
  final bool isDemo;
  final String title;
  final String prizeTitle;
  final int prizeValuePkr;
  final String? imagePath;
  final List<Winner> winners;
}

enum NotificationKind { verification, competition, result, account }

@immutable
class AppNotification {
  const AppNotification({
    required this.id,
    required this.kind,
    required this.title,
    required this.body,
    required this.createdAt,
    required this.isRead,
    this.link,
  });

  factory AppNotification.fromRow(Map<String, dynamic> r) => AppNotification(
    id: r['id'] as String,
    kind: NotificationKind.values.byName(r['type'] as String),
    title: r['title'] as String,
    body: r['body'] as String,
    link: r['link'] as String?,
    createdAt: _date(r['created_at']),
    isRead: r['is_read'] as bool? ?? false,
  );

  final String id;
  final NotificationKind kind;
  final String title;
  final String body;
  final String? link;
  final DateTime createdAt;
  final bool isRead;
}
