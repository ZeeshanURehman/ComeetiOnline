import 'package:comeeti_online/app/routes.dart';
import 'package:comeeti_online/core/config/app_config.dart';
import 'package:comeeti_online/core/storage/preferences.dart';
import 'package:comeeti_online/core/theme/app_theme.dart';
import 'package:comeeti_online/core/widgets/gift_box.dart';
import 'package:comeeti_online/core/widgets/prize_art.dart';
import 'package:comeeti_online/core/widgets/zyvo_brand.dart';
import 'package:comeeti_online/data/demo/demo_backend.dart';
import 'package:comeeti_online/data/session/account_status.dart';
import 'package:comeeti_online/data/session/session.dart';
import 'package:comeeti_online/features/auth/sign_in_screen.dart';
import 'package:comeeti_online/features/home/home_screen.dart';
import 'package:comeeti_online/features/onboarding/onboarding_screen.dart';
import 'package:comeeti_online/features/startup/splash_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

/// Pumps only the splash screen, with full motion unless [reduced].
Future<ProviderContainer> pumpSplash(
  WidgetTester tester, {
  bool returning = false,
  bool reduced = false,
}) async {
  usePhoneSurface(tester);
  if (reduced) useReducedMotion(tester);
  SharedPreferences.setMockInitialValues({
    if (returning) 'onboarding_seen_v1': true,
  });
  final prefs = await SharedPreferences.getInstance();
  final container = ProviderContainer(
    overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(theme: AppTheme.light(), home: const SplashScreen()),
    ),
  );
  // Unmount before the test ends so no timer outlives it.
  addTearDown(() => tester.pumpWidget(const SizedBox()));
  return container;
}

void main() {
  group('gift splash', () {
    testWidgets('first launch plays for 3.0 seconds', (tester) async {
      final c = await pumpSplash(tester);
      expect(find.byType(ZyvoWordmark), findsOneWidget);
      expect(find.byType(GiftBox), findsWidgets);
      await tester.pump(const Duration(milliseconds: 2900));
      expect(c.read(splashDoneProvider), isFalse);
      await tester.pump(const Duration(milliseconds: 200));
      expect(c.read(splashDoneProvider), isTrue);
    });

    testWidgets('returning users get the 1.6 second version', (tester) async {
      final c = await pumpSplash(tester, returning: true);
      await tester.pump(const Duration(milliseconds: 1500));
      expect(c.read(splashDoneProvider), isFalse);
      await tester.pump(const Duration(milliseconds: 200));
      expect(c.read(splashDoneProvider), isTrue);
    });

    testWidgets('a tap skips to the end and still reports completion', (
      tester,
    ) async {
      final c = await pumpSplash(tester);
      await tester.pump(const Duration(milliseconds: 600));
      await tester.tap(find.byType(SplashScreen));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(c.read(splashDoneProvider), isTrue, reason: 'done within 1 s');
    });

    testWidgets('reduced motion shows a still frame for half a second', (
      tester,
    ) async {
      final c = await pumpSplash(tester, reduced: true);
      // The final composition is shown at once, without animating.
      expect(find.byType(GiftBox), findsWidgets);
      await tester.pump(const Duration(milliseconds: 400));
      expect(c.read(splashDoneProvider), isFalse);
      await tester.pump(const Duration(milliseconds: 200));
      expect(c.read(splashDoneProvider), isTrue);
    });

    testWidgets('it does not replay later in the same launch', (tester) async {
      final c = await pumpSplash(tester, returning: true);
      await tester.pump(const Duration(milliseconds: 1700));
      expect(c.read(splashDoneProvider), isTrue);
      // The splash route shown again (session reloading) is a plain loader.
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: c,
          child: MaterialApp(
            theme: AppTheme.light(),
            home: const SplashScreen(),
          ),
        ),
      );
      expect(find.byType(GiftBox), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });

    testWidgets('no floating object is drawn over the wordmark or tagline', (
      tester,
    ) async {
      await pumpSplash(tester);
      // During the reveal, when the prize objects and mini gifts are out.
      await tester.pump(const Duration(milliseconds: 2400));
      final brand = tester
          .getRect(find.byType(ZyvoWordmark))
          .expandToInclude(tester.getRect(find.byType(ZyvoTagline)));
      // The main box is the largest GiftBox; the rest are floating gifts.
      final gifts = find.byType(GiftBox).evaluate().toList();
      final floating = [...gifts.skip(1), ...find.byType(PrizeArt).evaluate()];
      expect(floating.length, 4, reason: 'phone, headphones and two gifts');
      for (final g in floating) {
        final r = tester.getRect(find.byWidget(g.widget));
        expect(
          r.overlaps(brand),
          isFalse,
          reason: 'object at $r, brand $brand',
        );
      }
    });
  });

  group('startup routing', () {
    const loading = AsyncLoading<Session?>();
    const signedOut = AsyncData<Session?>(null);
    final approved = AsyncData<Session?>(testSession(AccountStatus.approved));

    String? go(
      AsyncValue<Session?> session,
      String location, {
      bool splashDone = true,
      bool onboardingSeen = true,
    }) => resolveRedirect(
      session: session,
      onboardingSeen: onboardingSeen,
      location: location,
      splashDone: splashDone,
    );

    test('everything waits on the splash until it has finished', () {
      for (final session in [loading, signedOut, approved]) {
        expect(
          go(session, AppRoutes.home, splashDone: false),
          AppRoutes.splash,
        );
        expect(go(session, AppRoutes.splash, splashDone: false), isNull);
      }
    });

    test('finishing (or skipping) the splash never skips sign-in', () {
      // Session still restoring: stay on the splash.
      expect(go(loading, AppRoutes.splash), isNull);
      expect(go(loading, AppRoutes.home), AppRoutes.splash);
      // Signed out: onboarding first, then sign-in; never the tabs.
      expect(
        go(signedOut, AppRoutes.splash, onboardingSeen: false),
        AppRoutes.onboarding,
      );
      expect(go(signedOut, AppRoutes.splash), AppRoutes.signIn);
      expect(go(signedOut, AppRoutes.home), AppRoutes.signIn);
      // An account that is not approved goes to its setup step, not Home.
      final pending = AsyncData<Session?>(
        testSession(AccountStatus.cnicPending),
      );
      expect(go(pending, AppRoutes.splash), AppRoutes.status);
      expect(go(pending, AppRoutes.home), AppRoutes.status);
      // Only an approved account reaches Home.
      expect(go(approved, AppRoutes.splash), AppRoutes.home);
    });

    testWidgets('first launch ends on onboarding; a returning signed-out '
        'user on sign-in; a restored account on Home', (tester) async {
      usePhoneSurface(tester);
      await pumpApp(tester);
      expect(find.byType(OnboardingScreen), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await pumpApp(tester, onboardingSeen: true);
      expect(find.byType(SignInScreen), findsOneWidget);

      // Save an approved demo account, then start the app again.
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      DemoBackend(enabled: true, prefs: prefs).signInAs(AccountStatus.approved);
      final saved = prefs.getString(DemoBackend.storageKey)!;
      await tester.pumpWidget(const SizedBox());
      await pumpApp(
        tester,
        onboardingSeen: true,
        savedValues: {DemoBackend.storageKey: saved},
      );
      expect(find.byType(HomeScreen), findsOneWidget);
    });
  });

  test('the demonstration build has no production backend configured', () {
    // CI builds the APK without SUPABASE_URL / SUPABASE_PUBLISHABLE_KEY, the
    // same as this test run, so main() never initialises Supabase.
    expect(const String.fromEnvironment('SUPABASE_URL'), isEmpty);
    expect(const String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY'), isEmpty);
    expect(AppConfig.fromEnvironment().identityCollectionEnabled, isFalse);
  });
}
