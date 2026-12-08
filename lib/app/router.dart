import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/storage/preferences.dart';
import '../data/session/session_controller.dart';
import '../features/account/delete_account_screen.dart';
import '../features/account_status/account_status_screen.dart';
import '../features/auth/register_screen.dart';
import '../features/auth/sign_in_screen.dart';
import '../features/auth/verify_code_screen.dart';
import '../features/competitions/competition_details_screen.dart';
import '../features/home/home_screen.dart';
import '../features/legal/legal_screen.dart';
import '../features/my_games/my_games_screen.dart';
import '../features/notifications/notifications_screen.dart';
import '../features/onboarding/onboarding_screen.dart';
import '../features/profile/edit_profile_screen.dart';
import '../features/profile/profile_screen.dart';
import '../features/registration/basic_details_screen.dart';
import '../features/registration/cnic_screen.dart';
import '../features/registration/profile_photo_screen.dart';
import '../features/results/results_screen.dart';
import '../features/startup/splash_screen.dart';
import '../features/support/support_screens.dart';
import 'routes.dart';
import 'shell/app_shell.dart';

final _rootKey = GlobalKey<NavigatorState>(debugLabel: 'root');

final routerProvider = Provider<GoRouter>((ref) {
  // Re-run redirects whenever the session, onboarding or splash state changes.
  final refresh = ValueNotifier<int>(0);
  ref.listen(sessionControllerProvider, (_, _) => refresh.value++);
  ref.listen(onboardingSeenProvider, (_, _) => refresh.value++);
  ref.listen(splashDoneProvider, (_, _) => refresh.value++);

  final router = GoRouter(
    navigatorKey: _rootKey,
    initialLocation: AppRoutes.splash,
    refreshListenable: refresh,
    redirect: (context, state) => resolveRedirect(
      session: ref.read(sessionControllerProvider),
      onboardingSeen: ref.read(onboardingSeenProvider),
      location: state.matchedLocation,
      splashDone: ref.read(splashDoneProvider),
    ),
    routes: [
      GoRoute(path: AppRoutes.splash, builder: (_, _) => const SplashScreen()),
      GoRoute(
        path: AppRoutes.onboarding,
        builder: (_, _) => const OnboardingScreen(),
      ),
      GoRoute(path: AppRoutes.signIn, builder: (_, _) => const SignInScreen()),
      GoRoute(
        path: AppRoutes.register,
        builder: (_, _) => const RegisterScreen(),
      ),
      GoRoute(
        path: AppRoutes.verify,
        builder: (_, _) => const VerifyCodeScreen(),
      ),
      GoRoute(
        path: AppRoutes.setupDetails,
        builder: (_, _) => const BasicDetailsScreen(),
      ),
      GoRoute(
        path: AppRoutes.setupPhoto,
        builder: (_, _) => const ProfilePhotoScreen(),
      ),
      GoRoute(path: AppRoutes.setupCnic, builder: (_, _) => const CnicScreen()),
      GoRoute(
        path: AppRoutes.status,
        builder: (_, _) => const AccountStatusScreen(),
      ),
      // Opens on top of the tabs from the Home bell.
      GoRoute(
        path: AppRoutes.notifications,
        parentNavigatorKey: _rootKey,
        builder: (_, _) => const NotificationsScreen(),
      ),
      // Pages that open on top of the tabs.
      GoRoute(
        path: '/competitions/:id',
        parentNavigatorKey: _rootKey,
        builder: (_, state) =>
            CompetitionDetailsScreen(id: state.pathParameters['id']!),
      ),
      GoRoute(
        path: AppRoutes.editProfile,
        parentNavigatorKey: _rootKey,
        builder: (_, _) => const EditProfileScreen(),
      ),
      GoRoute(
        path: AppRoutes.deleteAccount,
        parentNavigatorKey: _rootKey,
        builder: (_, _) => const DeleteAccountScreen(),
      ),
      GoRoute(
        path: AppRoutes.support,
        parentNavigatorKey: _rootKey,
        builder: (_, _) => const SupportScreen(),
        routes: [
          GoRoute(
            path: ':id',
            builder: (_, state) => TicketScreen(
              id: state.pathParameters['id']!,
              subject: state.extra as String?,
            ),
          ),
        ],
      ),
      GoRoute(
        path: AppRoutes.privacy,
        parentNavigatorKey: _rootKey,
        builder: (_, _) => const LegalScreen(page: LegalPage.privacy),
      ),
      GoRoute(
        path: AppRoutes.terms,
        parentNavigatorKey: _rootKey,
        builder: (_, _) => const LegalScreen(page: LegalPage.terms),
      ),
      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => AppShell(navigationShell: shell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.home,
                builder: (_, _) => const HomeScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.myGames,
                builder: (_, _) => const MyGamesScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.results,
                builder: (_, _) => const ResultsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.profile,
                builder: (_, _) => const ProfileScreen(),
              ),
            ],
          ),
        ],
      ),
    ],
  );

  ref.onDispose(() {
    router.dispose();
    refresh.dispose();
  });
  return router;
});
