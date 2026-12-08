import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show appFlavor;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/supabase/supabase_env.dart';

/// Build flavour, taken from `flutter run/build --flavor <name>`.
enum Flavor { dev, staging, prod }

class AppConfig {
  const AppConfig({
    required this.flavor,
    required this.demoMode,
    this.identityCollectionEnabled = false,
  });

  /// Reads the flavour Flutter was built with. Without `--flavor` (for example
  /// iOS, which has no schemes yet, or `flutter test`), debug builds count as
  /// dev and release builds as prod.
  factory AppConfig.fromEnvironment() {
    final flavor = switch (appFlavor) {
      'dev' => Flavor.dev,
      'staging' => Flavor.staging,
      'prod' => Flavor.prod,
      _ => kReleaseMode ? Flavor.prod : Flavor.dev,
    };
    return AppConfig(
      flavor: flavor,
      demoMode: true,
      identityCollectionEnabled: identityCollectionAllowed(
        approved: identityCollectionApproved,
        requested: const bool.fromEnvironment('ZYVO_IDENTITY_COLLECTION'),
        productionBackend: SupabaseEnv.isConfigured,
      ),
    );
  }

  final Flavor flavor;

  /// Every competition, participant and result is demonstration data until
  /// legal, provider and app store approval (proposal, Phase 8).
  final bool demoMode;

  /// Real CNIC numbers and photos may only be collected once privacy, legal,
  /// security and business approval is in place. Until then the CNIC step
  /// uses clearly labelled sample data and never opens the camera. See
  /// [identityCollectionAllowed]: no build setting can turn it on alone.
  final bool identityCollectionEnabled;

  /// Product owner approval for collecting real identity documents. Not
  /// given: changing this needs a reviewed code change, after privacy, legal
  /// and security sign-off and an approved secure backend.
  static const identityCollectionApproved = false;

  /// Real identity collection needs all three: the approval above in code,
  /// an explicit build request (`--dart-define=ZYVO_IDENTITY_COLLECTION=true`)
  /// and a production backend. The demonstration app never has the last one.
  static bool identityCollectionAllowed({
    required bool approved,
    required bool requested,
    required bool productionBackend,
  }) => approved && requested && productionBackend;

  /// Developer shortcuts (demo sign-in, status preview). Never in staging or
  /// prod builds.
  bool get showDevTools => flavor == Flavor.dev;
}

final appConfigProvider = Provider<AppConfig>(
  (ref) => AppConfig.fromEnvironment(),
);

/// Riverpod's automatic retry is switched off for the whole app: a failed
/// load goes straight to the error state, which always offers Retry.
/// (With the default, a failure looks like endless loading while the
/// library retries in the background.)
Duration? noAutomaticRetry(int retryCount, Object error) => null;
