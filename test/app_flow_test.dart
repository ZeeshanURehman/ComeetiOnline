import 'package:comeeti_online/app/router.dart';
import 'package:comeeti_online/app/shell/app_shell.dart';
import 'package:comeeti_online/core/config/app_config.dart';
import 'package:comeeti_online/core/widgets/demo_banner.dart';
import 'package:comeeti_online/data/demo/demo_backend.dart';
import 'package:comeeti_online/data/session/account_status.dart';
import 'package:comeeti_online/features/account_status/account_status_screen.dart';
import 'package:comeeti_online/features/auth/register_screen.dart';
import 'package:comeeti_online/features/auth/sign_in_screen.dart';
import 'package:comeeti_online/features/home/home_screen.dart';
import 'package:comeeti_online/features/notifications/notifications_screen.dart';
import 'package:comeeti_online/features/onboarding/onboarding_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

void main() {
  testWidgets(
    'first launch shows onboarding, then register; Back cannot return',
    (tester) async {
      usePhoneSurface(tester);
      final container = await pumpApp(tester);
      expect(find.byType(OnboardingScreen), findsOneWidget);

      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Create account'));
      await tester.pumpAndSettle();

      expect(find.byType(RegisterScreen), findsOneWidget);
      expect(container.read(routerProvider).canPop(), isFalse);
    },
  );

  testWidgets('onboarding is shown only once', (tester) async {
    usePhoneSurface(tester);
    await pumpApp(tester, onboardingSeen: true);
    expect(find.byType(OnboardingScreen), findsNothing);
    expect(find.byType(SignInScreen), findsOneWidget);
  });

  testWidgets('approved demo user sees the 4-tab shell with demo banner', (
    tester,
  ) async {
    usePhoneSurface(tester);
    final container = await pumpApp(tester, onboardingSeen: true);

    await tester.tap(find.text('Continue as approved demo user'));
    await tester.pumpAndSettle();

    expect(find.byType(AppShell), findsOneWidget);
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.byType(DemoModeBanner), findsOneWidget);
    expect(find.text('Welcome, Demo'), findsOneWidget);
    expect(container.read(routerProvider).canPop(), isFalse);

    final nav = find.byType(NavigationBar);
    for (final label in ['Home', 'My Games', 'Results', 'Profile']) {
      expect(
        find.descendant(of: nav, matching: find.text(label)),
        findsOneWidget,
      );
    }
    expect(find.byType(NavigationDestination), findsNWidgets(4));
  });

  testWidgets(
    'tabs switch, the bell opens notifications, logout clears everything',
    (tester) async {
      usePhoneSurface(tester);
      final container = await pumpApp(tester, onboardingSeen: true);
      container.read(demoBackendProvider).signInAs(AccountStatus.approved);
      await tester.pumpAndSettle();

      final nav = find.byType(NavigationBar);
      await tester.tap(
        find.descendant(of: nav, matching: find.text('My Games')),
      );
      await tester.pumpAndSettle();
      expect(find.text('You have not joined any competitions'), findsOneWidget);

      await tester.tap(find.text('Browse competitions'));
      await tester.pumpAndSettle();
      expect(find.byType(HomeScreen), findsOneWidget);

      await tester.tap(find.byTooltip('Notifications'));
      await tester.pumpAndSettle();
      expect(find.byType(NotificationsScreen), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();

      await tester.tap(
        find.descendant(of: nav, matching: find.text('Profile')),
      );
      await tester.pumpAndSettle();
      expect(find.text('+92 3** ***0000'), findsOneWidget);

      await tester.tap(find.text('Log out'));
      await tester.pumpAndSettle();
      expect(find.byType(SignInScreen), findsOneWidget);
      expect(find.byType(AppShell), findsNothing);
      expect(container.read(routerProvider).canPop(), isFalse);
    },
  );

  testWidgets('non-approved statuses are held on the status screen', (
    tester,
  ) async {
    usePhoneSurface(tester);
    final container = await pumpApp(tester, onboardingSeen: true);
    final demo = container.read(demoBackendProvider);

    demo.signInAs(AccountStatus.cnicPending);
    await tester.pumpAndSettle();
    expect(find.byType(AccountStatusScreen), findsOneWidget);
    expect(find.text('Verification in progress'), findsOneWidget);
    expect(find.byType(AppShell), findsNothing);

    // Trying to open a tab directly is redirected back.
    container.read(routerProvider).go('/home');
    await tester.pumpAndSettle();
    expect(find.byType(AccountStatusScreen), findsOneWidget);

    demo.signInAs(AccountStatus.suspended);
    await tester.pumpAndSettle();
    expect(find.text('Account suspended'), findsOneWidget);
  });

  testWidgets('developer preview is hidden outside dev builds', (tester) async {
    usePhoneSurface(tester);
    for (final flavor in [Flavor.staging, Flavor.prod]) {
      await pumpApp(tester, onboardingSeen: true, flavor: flavor);
      expect(
        find.text('Continue as approved demo user'),
        findsNothing,
        reason: flavor.name,
      );
    }
  });
}
