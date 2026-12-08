import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show appFlavor;
import 'package:flutter_riverpod/flutter_riverpod.dart';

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
      identityCollectionEnabled: const bool.fromEnvironment(
        'ZYVO_IDENTITY_COLLECTION',
      ),
    );
  }

  final Flavor flavor;

  /// Every competition, participant and result is demonstration data until
  /// legal, provider and app store approval (proposal, Phase 8).
  final bool demoMode;

  /// Real CNIC numbers and photos may only be collected once privacy, legal,
  /// security and business approval is in place. Until then (the default)
  /// the CNIC step uses clearly labelled sample data and never opens the
  /// camera. Enable with `--dart-define=ZYVO_IDENTITY_COLLECTION=true`.
  final bool identityCollectionEnabled;

  /// Developer shortcuts (demo sign-in, status preview). Never in staging or
  /// prod builds.
  bool get showDevTools => flavor == Flavor.dev;
}

final appConfigProvider = Provider<AppConfig>(
  (ref) => AppConfig.fromEnvironment(),
);
