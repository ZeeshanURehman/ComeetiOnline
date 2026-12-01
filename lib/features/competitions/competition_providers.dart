import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/competitions/competition_models.dart';
import '../../data/competitions/competition_repository.dart';
import '../../data/registration/registration_repository.dart';
import '../../data/session/session_controller.dart';

/// One page-able list per Home filter chip.
class CompetitionListController extends AsyncNotifier<List<Competition>> {
  CompetitionListController(this.filter);

  final CompetitionFilter filter;
  int _page = 0;
  bool _hasMore = true;
  bool _loadingMore = false;

  bool get hasMore => _hasMore;

  @override
  Future<List<Competition>> build() async {
    _page = 0;
    final first = await ref.watch(competitionRepositoryProvider).feed(filter);
    _hasMore = first.length == CompetitionRepository.pageSize;
    return first;
  }

  Future<void> loadMore() async {
    final current = state.value;
    if (current == null || !_hasMore || _loadingMore) return;
    _loadingMore = true;
    try {
      final next = await ref
          .read(competitionRepositoryProvider)
          .feed(filter, page: _page + 1);
      _page++;
      _hasMore = next.length == CompetitionRepository.pageSize;
      state = AsyncData([...current, ...next]);
    } finally {
      _loadingMore = false;
    }
  }
}

final competitionListProvider = AsyncNotifierProvider.autoDispose
    .family<CompetitionListController, List<Competition>, CompetitionFilter>(
      CompetitionListController.new,
    );

final featuredProvider = FutureProvider.autoDispose<List<Competition>>(
  (ref) => ref.watch(competitionRepositoryProvider).featured(),
);

final competitionProvider = FutureProvider.autoDispose
    .family<Competition?, String>(
      (ref, id) => ref.watch(competitionRepositoryProvider).competition(id),
    );

final myEntriesProvider = FutureProvider.autoDispose<List<MyEntry>>(
  (ref) => ref.watch(competitionRepositoryProvider).myEntries(),
);

final resultsProvider = FutureProvider.autoDispose<List<PublishedResult>>(
  (ref) => ref.watch(competitionRepositoryProvider).results(),
);

final notificationsProvider = FutureProvider.autoDispose<List<AppNotification>>(
  (ref) => ref.watch(competitionRepositoryProvider).notifications(),
);

final unreadCountProvider = Provider.autoDispose<int>(
  (ref) =>
      ref.watch(notificationsProvider).value?.where((n) => !n.isRead).length ??
      0,
);

/// The signed-in user's profile picture, if set.
final avatarImageProvider = FutureProvider.autoDispose<ImageProvider?>((ref) {
  final path = ref.watch(sessionControllerProvider).value?.avatarPath;
  if (path == null) return Future.value(null);
  return ref.watch(registrationRepositoryProvider).avatarImage(path);
});

/// Refreshes everything that changes after joining a competition.
void refreshAfterParticipation(WidgetRef ref, String competitionId) {
  ref
    ..invalidate(competitionProvider(competitionId))
    ..invalidate(competitionListProvider)
    ..invalidate(featuredProvider)
    ..invalidate(myEntriesProvider);
}
