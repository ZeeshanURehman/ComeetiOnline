import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../demo/demo_backend.dart';
import 'session.dart';

/// Source of the current session. `main()` overrides the provider with the
/// Supabase implementation when a project is configured; otherwise the
/// in-memory [DemoBackend] is used (dev builds only).
abstract interface class SessionRepository {
  /// Restores the session saved on this device, or `null` if signed out.
  Future<Session?> restore();

  /// Fires when sign-in state or the account status may have changed.
  Stream<void> get changes;

  Future<void> signOut();
}

final sessionRepositoryProvider = Provider<SessionRepository>(
  (ref) => ref.watch(demoBackendProvider),
);
