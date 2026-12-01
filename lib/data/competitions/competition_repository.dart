import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import '../../core/errors/app_failure.dart';
import '../demo/demo_backend.dart';
import 'competition_models.dart';

/// Competitions, participation, results and notifications for approved users.
/// Every rule (approval, dates, cap, duplicates) is enforced by the server.
abstract interface class CompetitionRepository {
  static const pageSize = 20;

  Future<List<Competition>> feed(CompetitionFilter filter, {int page = 0});
  Future<List<Competition>> featured();
  Future<Competition?> competition(String id);

  /// Returns the participation reference, e.g. CO-7K4P-29XQ.
  Future<String> participate(String competitionId);

  Future<List<MyEntry>> myEntries();
  Future<List<PublishedResult>> results();
  Future<List<AppNotification>> notifications();
  Future<void> markNotificationsRead([List<String>? ids]);

  /// Public URL of a prize image, or null when there is none.
  String? imageUrl(String? path);
}

class SupabaseCompetitionRepository implements CompetitionRepository {
  SupabaseCompetitionRepository(this._client);

  final sb.SupabaseClient _client;

  Future<T> _guard<T>(Future<T> Function() body) async {
    try {
      return await body();
    } catch (error) {
      throw AppFailure.from(error);
    }
  }

  static String _wire(CompetitionStatus s) =>
      s == CompetitionStatus.resultsPublished ? 'results_published' : s.name;

  @override
  Future<List<Competition>> feed(CompetitionFilter filter, {int page = 0}) =>
      _guard(() async {
        final from = page * CompetitionRepository.pageSize;
        final rows = await _client
            .from('competition_feed')
            .select()
            .inFilter('status', filter.statuses.map(_wire).toList())
            .order(
              filter == CompetitionFilter.closed ? 'closes_at' : 'opens_at',
              ascending: filter != CompetitionFilter.closed,
            )
            .range(from, from + CompetitionRepository.pageSize - 1);
        return rows.map(Competition.fromRow).toList();
      });

  @override
  Future<List<Competition>> featured() => _guard(() async {
    final rows = await _client
        .from('competition_feed')
        .select()
        .not('featured_rank', 'is', null)
        .inFilter('status', ['scheduled', 'open'])
        .order('featured_rank')
        .limit(5);
    return rows.map(Competition.fromRow).toList();
  });

  @override
  Future<Competition?> competition(String id) => _guard(() async {
    final row = await _client
        .from('competition_feed')
        .select()
        .eq('id', id)
        .maybeSingle();
    return row == null ? null : Competition.fromRow(row);
  });

  @override
  Future<String> participate(String competitionId) => _guard(
    () => _client.rpc<String>(
      'participate',
      params: {'p_competition_id': competitionId},
    ),
  );

  @override
  Future<List<MyEntry>> myEntries() => _guard(() async {
    final rows = await _client
        .from('my_participations')
        .select()
        .order('created_at', ascending: false);
    return rows.map(MyEntry.fromRow).toList();
  });

  @override
  Future<List<PublishedResult>> results() => _guard(() async {
    final rows = await _client
        .from('result_feed')
        .select()
        .order('announced_at', ascending: false)
        .limit(50);
    return rows.map(PublishedResult.fromRow).toList();
  });

  @override
  Future<List<AppNotification>> notifications() => _guard(() async {
    final rows = await _client
        .from('my_notifications')
        .select()
        .order('created_at', ascending: false)
        .limit(50);
    return rows.map(AppNotification.fromRow).toList();
  });

  @override
  Future<void> markNotificationsRead([List<String>? ids]) => _guard(
    () => _client.rpc<void>('mark_notifications_read', params: {'p_ids': ids}),
  );

  @override
  String? imageUrl(String? path) => path == null
      ? null
      : _client.storage.from('prize-images').getPublicUrl(path);
}

final competitionRepositoryProvider = Provider<CompetitionRepository>(
  (ref) => ref.watch(demoBackendProvider).content,
);
