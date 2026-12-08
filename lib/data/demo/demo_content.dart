import 'package:clock/clock.dart';

import '../../core/errors/app_failure.dart';
import '../competitions/competition_models.dart';
import '../competitions/competition_repository.dart';
import '../session/account_status.dart';
import '../session/session.dart';
import '../support/support_repository.dart';

/// Fictional competitions, results, notifications and support tickets for
/// dev builds without a backend. Everything is labelled Demo; nothing is
/// stored or sent anywhere.
class DemoContent implements CompetitionRepository, SupportRepository {
  DemoContent(this._session, [this._changed]);

  final Session? Function() _session;

  /// Called after the user's demo state changes, so it can be saved.
  final void Function()? _changed;

  /// The user's entries and read notifications, for device storage.
  Map<String, dynamic> toJson() => {
    'references': _references,
    'read': _readNotifications.toList(),
  };

  void restore(Map<String, dynamic> json) {
    reset();
    (json['references'] as Map<String, dynamic>? ?? const {}).forEach(
      (id, ref) => _join(id, ref as String),
    );
    _readNotifications.addAll(
      (json['read'] as List? ?? const []).cast<String>(),
    );
  }

  /// Back to a fresh demo: no entries, nothing read, no support requests.
  void reset() {
    for (final id in _references.keys) {
      final i = _competitions.indexWhere((x) => x.id == id);
      if (i >= 0) {
        _competitions[i] = _competitions[i].copyWith(
          verifiedParticipants: _competitions[i].verifiedParticipants - 1,
        );
      }
    }
    _references.clear();
    _readNotifications.clear();
    _tickets.clear();
    _messages.clear();
  }

  void _join(String competitionId, String reference) {
    final i = _competitions.indexWhere((x) => x.id == competitionId);
    if (i < 0) return;
    _references[competitionId] = reference;
    _competitions[i] = _competitions[i].copyWith(
      verifiedParticipants: _competitions[i].verifiedParticipants + 1,
    );
  }

  static const _rules =
      'DEMONSTRATION ONLY. This competition is not real and no prize will be '
      'awarded. Free to enter for verified members aged 18 or over. One entry '
      'per member.';

  late final List<Competition> _competitions = _build();
  final Map<String, String> _references = {};
  final Set<String> _readNotifications = {};
  final List<SupportTicket> _tickets = [];
  final Map<String, List<TicketMessage>> _messages = {};

  List<Competition> _build() {
    final now = clock.now().toUtc();
    Competition c(
      String id,
      String title,
      String prize,
      int value,
      Duration opens,
      Duration closes,
      CompetitionStatus status, {
      int? featured,
      int participants = 0,
    }) => Competition(
      id: id,
      title: title,
      prizeTitle: prize,
      description:
          'Demonstration competition used for testing the app. No real prize.',
      prizeValuePkr: value,
      opensAt: now.add(opens),
      closesAt: now.add(closes),
      status: status,
      isDemo: true,
      images: const [],
      verifiedParticipants: participants,
      featuredRank: featured,
      rulesVersion: 1,
      rulesText: _rules,
    );
    return [
      c(
        'demo-tv',
        'Demo: Smart TV Competition',
        '55-inch 4K Smart TV',
        150000,
        const Duration(days: -2),
        const Duration(days: 12),
        CompetitionStatus.open,
        featured: 1,
      ),
      c(
        'demo-bike',
        'Demo: Motorbike Competition',
        '125cc Motorbike',
        350000,
        const Duration(days: -1),
        const Duration(days: 20),
        CompetitionStatus.open,
        featured: 2,
      ),
      c(
        'demo-phone',
        'Demo: Smartphone Competition',
        'Flagship Smartphone',
        250000,
        const Duration(days: 3),
        const Duration(days: 17),
        CompetitionStatus.scheduled,
      ),
      c(
        'demo-laptop',
        'Demo: Laptop Competition',
        '14-inch Laptop',
        200000,
        const Duration(days: -30),
        const Duration(days: -2),
        CompetitionStatus.resultsPublished,
      ),
    ];
  }

  void _requireApproved() {
    if (_session()?.status != AccountStatus.approved) {
      throw const AppFailure(
        'Your account is not approved',
        kind: FailureKind.forbidden,
      );
    }
  }

  Competition _withMine(Competition c) => _references.containsKey(c.id)
      ? c.copyWith(
          myReference: _references[c.id],
          myParticipatedAt: clock.now().toUtc(),
        )
      : c;

  // CompetitionRepository -----------------------------------------------------

  @override
  Future<List<Competition>> feed(
    CompetitionFilter filter, {
    int page = 0,
  }) async {
    _requireApproved();
    if (page > 0) return const [];
    return _competitions
        .where((c) => filter.statuses.contains(c.status))
        .map(_withMine)
        .toList();
  }

  @override
  Future<List<Competition>> featured() async {
    _requireApproved();
    return _competitions
        .where(
          (c) =>
              c.featuredRank != null &&
              (c.status == CompetitionStatus.open ||
                  c.status == CompetitionStatus.scheduled),
        )
        .map(_withMine)
        .toList()
      ..sort((a, b) => a.featuredRank!.compareTo(b.featuredRank!));
  }

  @override
  Future<Competition?> competition(String id) async {
    _requireApproved();
    for (final c in _competitions) {
      if (c.id == id) {
        return _withMine(c);
      }
    }
    return null;
  }

  @override
  Future<String> participate(String competitionId) async {
    _requireApproved();
    final c = await competition(competitionId);
    if (c == null) {
      throw const AppFailure('Competition not found', kind: FailureKind.rule);
    }
    if (c.isParticipating) {
      throw const AppFailure(
        'You are already participating',
        kind: FailureKind.rule,
      );
    }
    if (!c.canParticipate(clock.now().toUtc())) {
      throw const AppFailure(
        'This competition is not open',
        kind: FailureKind.rule,
      );
    }
    final n = _references.length + 1;
    final ref = 'CO-DEMO-${n.toString().padLeft(4, '2')}';
    _join(competitionId, ref);
    _changed?.call();
    return ref;
  }

  @override
  Future<List<MyEntry>> myEntries() async {
    _requireApproved();
    return [
      for (final c in _competitions)
        if (_references.containsKey(c.id))
          MyEntry(
            reference: _references[c.id]!,
            createdAt: clock.now().toUtc(),
            competitionId: c.id,
            title: c.title,
            prizeTitle: c.prizeTitle,
            prizeValuePkr: c.prizeValuePkr,
            competitionStatus: c.status,
            isDemo: true,
          ),
    ];
  }

  @override
  Future<List<PublishedResult>> results() async {
    _requireApproved();
    final laptop = _competitions.firstWhere((c) => c.id == 'demo-laptop');
    return [
      PublishedResult(
        competitionId: laptop.id,
        announcedAt: laptop.closesAt.add(const Duration(days: 1)),
        summary: 'Demonstration result. No prize is awarded.',
        isDemo: true,
        title: laptop.title,
        prizeTitle: laptop.prizeTitle,
        prizeValuePkr: laptop.prizeValuePkr,
        winners: const [
          Winner(displayName: 'Ali K.', city: 'Lahore', position: 1),
        ],
      ),
    ];
  }

  late final List<AppNotification> _notifications = [
    AppNotification(
      id: 'demo-n1',
      kind: NotificationKind.account,
      title: 'Your account is approved',
      body: 'Your identity is verified. You can now take part in competitions.',
      link: '/home',
      createdAt: clock.now().toUtc().subtract(const Duration(hours: 2)),
      isRead: false,
    ),
    AppNotification(
      id: 'demo-n2',
      kind: NotificationKind.result,
      title: 'Result published',
      body: 'The result of "Demo: Laptop Competition" is out.',
      link: '/results',
      createdAt: clock.now().toUtc().subtract(const Duration(days: 1)),
      isRead: false,
    ),
  ];

  @override
  Future<List<AppNotification>> notifications() async => [
    for (final n in _notifications)
      AppNotification(
        id: n.id,
        kind: n.kind,
        title: n.title,
        body: n.body,
        link: n.link,
        createdAt: n.createdAt,
        isRead: _readNotifications.contains(n.id),
      ),
  ];

  @override
  Future<void> markNotificationsRead([List<String>? ids]) async {
    _readNotifications.addAll(ids ?? _notifications.map((n) => n.id));
    _changed?.call();
  }

  @override
  String? imageUrl(String? path) => null;

  // SupportRepository ---------------------------------------------------------

  @override
  Future<List<SupportTicket>> tickets() async => List.of(_tickets.reversed);

  @override
  Future<String> createTicket({
    required String subject,
    required String body,
  }) async {
    final id = 'demo-t${_tickets.length + 1}';
    _tickets.add(
      SupportTicket(
        id: id,
        subject: subject.trim(),
        status: TicketStatus.open,
        createdAt: clock.now().toUtc(),
      ),
    );
    _messages[id] = [
      TicketMessage(
        body: body.trim(),
        createdAt: clock.now().toUtc(),
        fromMe: true,
      ),
    ];
    return id;
  }

  @override
  Future<List<TicketMessage>> messages(String ticketId) async =>
      _messages[ticketId] ?? const [];

  @override
  Future<void> reply(String ticketId, String body) async =>
      (_messages[ticketId] ??= []).add(
        TicketMessage(
          body: body.trim(),
          createdAt: clock.now().toUtc(),
          fromMe: true,
        ),
      );
}
