import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/session/account_status.dart';
import '../data/session/session.dart';

abstract final class AppRoutes {
  static const splash = '/splash';
  static const onboarding = '/onboarding';
  static const signIn = '/sign-in';
  static const register = '/register';
  static const verify = '/verify';

  // Registration steps for signed-in accounts that are not approved yet.
  static const setupDetails = '/setup/details';
  static const setupPhoto = '/setup/photo';
  static const setupCnic = '/setup/cnic';
  static const status = '/status';

  static const home = '/home';
  static const myGames = '/my-games';
  static const results = '/results';
  static const profile = '/profile';
  static const notifications = '/notifications';
  static const editProfile = '/profile/edit';
  static const deleteAccount = '/account/delete';

  // Open to every signed-in user (pending and suspended users need help too).
  static const support = '/support';
  static const privacy = '/legal/privacy';
  static const terms = '/legal/terms';

  static String competition(String id) => '/competitions/$id';

  /// Help and legal pages reachable whatever the account status.
  static bool isHelp(String location) =>
      location == support ||
      location.startsWith('$support/') ||
      location.startsWith('/legal/');

  /// Reachable while signed out.
  static const signedOut = {onboarding, signIn, register, verify};

  static const setup = {setupDetails, setupPhoto, setupCnic, status};
}

/// The screens a signed-in, not yet approved account may be on. The first
/// one is where it is sent; the order follows the registration flow:
/// details, profile picture, CNIC, then the status screen.
List<String> setupRoutesFor(Session s) {
  switch (s.status) {
    case AccountStatus.incomplete:
      return const [AppRoutes.setupDetails];
    case AccountStatus.otpVerified:
      if (!s.hasBasicDetails) return const [AppRoutes.setupDetails];
      if (!s.hasAvatar) return const [AppRoutes.setupPhoto];
      return const [AppRoutes.setupCnic];
    case AccountStatus.cnicRejected:
      // Shows the reason first; "Upload again" opens the CNIC step.
      return const [AppRoutes.status, AppRoutes.setupCnic];
    case AccountStatus.cnicVerified:
      return s.hasAvatar
          ? const [AppRoutes.status]
          : const [AppRoutes.setupPhoto];
    case AccountStatus.otpPending:
    case AccountStatus.cnicPending:
    case AccountStatus.suspended:
    case AccountStatus.approved:
      return const [AppRoutes.status];
  }
}

/// Decides where the app may be, given the session, onboarding and launch
/// animation state.
///
/// Returns the location to go to, or `null` to stay. This only chooses a
/// screen: the server's RLS and functions are the real gate, so reaching a
/// route by any other means exposes no data and skips no step.
String? resolveRedirect({
  required AsyncValue<Session?> session,
  required bool onboardingSeen,
  required String location,
  bool splashDone = true,
}) {
  String? goTo(String target) => location == target ? null : target;

  // The launch animation plays once, while the session is restored.
  if (!splashDone) return goTo(AppRoutes.splash);

  // Still restoring the saved session.
  if (session.isLoading && !session.hasValue) return goTo(AppRoutes.splash);

  final user = session.sessionOrNull;

  if (user == null) {
    if (!onboardingSeen) return goTo(AppRoutes.onboarding);
    if (AppRoutes.signedOut.contains(location)) return null;
    if (location.startsWith('/legal/')) return null;
    return AppRoutes.signIn;
  }

  if (!user.status.canUseApp) {
    if (AppRoutes.isHelp(location)) return null;
    final allowed = setupRoutesFor(user);
    return allowed.contains(location) ? null : allowed.first;
  }

  // Approved: leave the signed-out, splash and setup screens for Home.
  if (location == AppRoutes.splash ||
      AppRoutes.setup.contains(location) ||
      AppRoutes.signedOut.contains(location)) {
    return AppRoutes.home;
  }
  return null;
}

extension on AsyncValue<Session?> {
  Session? get sessionOrNull => hasValue ? value : null;
}
