import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'session.dart';
import 'session_repository.dart';

/// Current session: loading while restoring, then a [Session] or `null`.
final sessionControllerProvider =
    AsyncNotifierProvider<SessionController, Session?>(SessionController.new);

class SessionController extends AsyncNotifier<Session?> {
  @override
  Future<Session?> build() {
    final repository = ref.watch(sessionRepositoryProvider);
    // Reload on sign-in, sign-out and server-side status changes.
    final sub = repository.changes.listen((_) => ref.invalidateSelf());
    ref.onDispose(sub.cancel);
    return repository.restore();
  }

  /// Reloads the session, e.g. after a registration step.
  void refresh() => ref.invalidateSelf();

  Future<void> signOut() async {
    await ref.read(sessionRepositoryProvider).signOut();
    state = const AsyncData(null);
  }
}
