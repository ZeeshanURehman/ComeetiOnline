import 'dart:async';
import 'dart:io';

import 'package:comeeti_online/app/router.dart';
import 'package:comeeti_online/core/config/app_config.dart';
import 'package:comeeti_online/core/errors/app_failure.dart';
import 'package:comeeti_online/core/images/photo_picker.dart';
import 'package:comeeti_online/core/images/photo_processing.dart';
import 'package:comeeti_online/core/widgets/otp_input.dart';
import 'package:comeeti_online/data/competitions/competition_models.dart';
import 'package:comeeti_online/data/competitions/competition_repository.dart';
import 'package:comeeti_online/data/demo/demo_backend.dart';
import 'package:comeeti_online/data/demo/demo_content.dart';
import 'package:comeeti_online/data/registration/identity_locked_repository.dart';
import 'package:comeeti_online/data/session/account_status.dart';
import 'package:comeeti_online/data/session/session_controller.dart';
import 'package:comeeti_online/features/account_status/account_status_screen.dart';
import 'package:comeeti_online/features/auth/sign_in_screen.dart';
import 'package:comeeti_online/features/auth/verify_code_screen.dart';
import 'package:comeeti_online/features/competitions/competition_details_screen.dart';
import 'package:comeeti_online/features/competitions/competition_providers.dart';
import 'package:comeeti_online/features/competitions/competition_widgets.dart';
import 'package:comeeti_online/features/home/home_screen.dart';
import 'package:comeeti_online/features/my_games/my_games_screen.dart';
import 'package:comeeti_online/features/onboarding/onboarding_screen.dart';
import 'package:comeeti_online/features/profile/profile_screen.dart';
import 'package:comeeti_online/features/registration/cnic_screen.dart';
import 'package:comeeti_online/features/registration/profile_photo_screen.dart';
import 'package:comeeti_online/features/registration/sample_cnic.dart';
import 'package:comeeti_online/features/results/results_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

/// Complete user journeys on the demonstration backend: no Supabase, no
/// network, no real WhatsApp message, no real identity document.

Future<void> tapOn(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> tapText(WidgetTester tester, String text) =>
    tapOn(tester, find.text(text));

Finder navTab(String label) =>
    find.descendant(of: find.byType(NavigationBar), matching: find.text(label));

/// Demo app as testers get it: identity collection off, sample data only.
List<Override> demoOverrides(FakePhotoPicker picker) => [
  photoPickerProvider.overrideWithValue(picker),
  photoProcessorProvider.overrideWithValue(FakePhotoProcessor()),
  sampleCnicProvider.overrideWithValue(const InstantSampleCnic()),
];

Future<ProviderContainer> approvedDemoApp(
  WidgetTester tester, {
  FakePhotoPicker? picker,
  List<Override> extra = const [],
}) async {
  usePhoneSurface(tester);
  final container = await pumpApp(
    tester,
    onboardingSeen: true,
    identityCollection: false,
    overrides: [...demoOverrides(picker ?? FakePhotoPicker()), ...extra],
  );
  container.read(demoBackendProvider).signInAs(AccountStatus.approved);
  await tester.pumpAndSettle();
  return container;
}

/// Counts and refuses every attempt to open an HTTP connection.
class _NoNetwork extends HttpOverrides {
  int attempts = 0;

  @override
  HttpClient createHttpClient(SecurityContext? context) {
    attempts++;
    throw const SocketException('The demonstration app must stay offline');
  }
}

/// Demo competitions whose list can be made to fail or never finish.
class _FlakyContent extends DemoContent {
  _FlakyContent() : super(() => testSession(AccountStatus.approved));

  bool fail = false;
  bool hang = false;

  @override
  Future<List<Competition>> feed(CompetitionFilter filter, {int page = 0}) {
    if (hang) return Future.any([]); // never completes
    if (fail) throw const AppFailure('offline');
    return super.feed(filter, page: page);
  }
}

void main() {
  testWidgets(
    'Journey A: first launch, onboarding, register, demo code, sample '
    'identity, approval, Home, all offline',
    (tester) async {
      usePhoneSurface(tester);
      final network = _NoNetwork();
      HttpOverrides.global = network;
      addTearDown(() => HttpOverrides.global = null);
      final picker = FakePhotoPicker();
      final container = await pumpApp(
        tester,
        identityCollection: false,
        overrides: demoOverrides(picker),
      );
      final demo = container.read(demoBackendProvider);

      // Onboarding.
      expect(find.byType(OnboardingScreen), findsOneWidget);
      await tapText(tester, 'Next');
      await tapText(tester, 'Next');
      await tapText(tester, 'Create account');

      // Registration with fictional details.
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Full name'),
        'Aanya Khan',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'WhatsApp number'),
        '300 1234567',
      );
      await tapOn(tester, find.byType(Checkbox).at(0));
      await tapOn(tester, find.byType(Checkbox).at(1));
      await tapText(tester, 'Send code');

      // Simulated WhatsApp code, labelled as demonstration only.
      expect(find.byType(VerifyCodeScreen), findsOneWidget);
      expect(find.textContaining('Demo'), findsWidgets);
      await tester.enterText(find.byType(OtpInput), DemoBackend.demoCode);
      await tester.pumpAndSettle();

      // Profile picture: a sample, no camera.
      expect(find.byType(ProfilePhotoScreen), findsOneWidget);
      await tapText(tester, 'Use a sample picture (demo)');
      await tapText(tester, 'Use this photo');

      // Identity: consent, sample number, sample cards.
      expect(find.byType(CnicScreen), findsOneWidget);
      await tester.scrollUntilVisible(
        find.byType(Checkbox),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tapOn(tester, find.byType(Checkbox));
      await tapText(tester, 'Continue');
      await tapText(tester, 'Continue');
      await tapText(tester, 'Use sample card (demo)');
      await tapText(tester, 'Use this photo');
      await tapText(tester, 'Use sample card (demo)');
      await tapText(tester, 'Use this photo');
      await tapText(tester, 'Submit for verification');

      // No review team in the demo: the tester approves the sample.
      expect(find.byType(AccountStatusScreen), findsOneWidget);
      expect(find.text('Verification in progress'), findsOneWidget);
      await tapText(tester, 'Approve sample review (demo)');

      expect(find.byType(HomeScreen), findsOneWidget);
      expect(find.text('Hello, Aanya'), findsOneWidget);
      expect(picker.requests, isEmpty, reason: 'the camera was never opened');
      expect(demo.cnicUploads, 1);
      expect(network.attempts, 0, reason: 'no network connection was opened');
    },
  );

  testWidgets(
    'Journey B: a returning user is restored after a restart, with entries',
    (tester) async {
      final first = await approvedDemoApp(tester);
      await first.read(competitionRepositoryProvider).participate('demo-tv');
      final saved = (await SharedPreferences.getInstance()).getString(
        DemoBackend.storageKey,
      )!;

      // "Restart": a new app and a new backend reading the saved state.
      await tester.pumpWidget(const SizedBox());
      usePhoneSurface(tester);
      final second = await pumpApp(
        tester,
        onboardingSeen: true,
        identityCollection: false,
        overrides: demoOverrides(FakePhotoPicker()),
        savedValues: {DemoBackend.storageKey: saved},
      );
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(find.text('Hello, Demo'), findsOneWidget);
      await tapOn(tester, navTab('My Games'));
      expect(find.text('55-inch 4K Smart TV'), findsOneWidget);
      expect(
        second.read(sessionControllerProvider).value?.status,
        AccountStatus.approved,
      );
    },
  );

  testWidgets(
    'Journey C: join from details, confirmation, then My Games shows it',
    (tester) async {
      await approvedDemoApp(tester);
      await tapOn(tester, find.text('55-inch 4K Smart TV').first);
      expect(find.byType(CompetitionDetailsScreen), findsOneWidget);
      await tapOn(tester, find.widgetWithText(FilledButton, 'Participate'));
      expect(find.text('Join this competition?'), findsOneWidget);
      await tapText(tester, 'Join competition');
      expect(find.text("You're in!"), findsOneWidget);

      await tapText(tester, 'View My Games');
      expect(find.byType(MyGamesScreen), findsOneWidget);
      expect(find.text('1 competition joined'), findsOneWidget);
      expect(find.text('55-inch 4K Smart TV'), findsOneWidget);
      expect(find.textContaining('Ref. CO-DEMO-'), findsOneWidget);

      // Home agrees: the tile now says the user is taking part.
      await tapOn(tester, navTab('Home'));
      expect(find.text('Participating'), findsWidgets);
    },
  );

  testWidgets('declining the join sheet creates no entry', (tester) async {
    final container = await approvedDemoApp(tester);
    await tapOn(tester, find.text('55-inch 4K Smart TV').first);
    await tapOn(tester, find.widgetWithText(FilledButton, 'Participate'));
    await tapText(tester, 'Not now');
    expect(find.text("You're in!"), findsNothing);
    expect(
      await container.read(competitionRepositoryProvider).myEntries(),
      isEmpty,
    );
  });

  testWidgets('Journey D: sample results, result details, back, then Home', (
    tester,
  ) async {
    await approvedDemoApp(tester);
    await tapOn(tester, navTab('Results'));
    expect(find.byType(ResultsScreen), findsOneWidget);
    expect(find.text('Demo'), findsWidgets);
    expect(find.text('Demo result. No prize is awarded.'), findsOneWidget);

    await tapOn(tester, find.text('14-inch Laptop'));
    expect(find.byType(CompetitionDetailsScreen), findsOneWidget);
    expect(find.text('Winner: Ali K., Lahore'), findsOneWidget);
    // A finished competition cannot be joined.
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Closed'))
          .onPressed,
      isNull,
    );

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(ResultsScreen), findsOneWidget);
    await tapOn(tester, navTab('Home'));
    expect(find.byType(HomeScreen), findsOneWidget);
  });

  testWidgets(
    'Journey E: profile statuses, edit, notifications, logout, sign in again',
    (tester) async {
      final container = await approvedDemoApp(tester);

      // Profile: phone and identity are separate statuses.
      await tapOn(tester, navTab('Profile'));
      expect(find.byType(ProfileScreen), findsOneWidget);
      expect(find.text('WhatsApp number'), findsOneWidget);
      expect(find.text('Identity (CNIC)'), findsOneWidget);
      expect(find.text('Verified'), findsNWidgets(2));
      expect(find.textContaining('sample data only'), findsOneWidget);

      // Edit the one editable thing (the picture) and save.
      await tapText(tester, 'Edit profile');
      final before = container
          .read(sessionControllerProvider)
          .value!
          .avatarPath;
      await tapText(tester, 'Use a sample picture (demo)');
      expect(find.text('Profile picture updated.'), findsOneWidget);
      expect(
        container.read(sessionControllerProvider).value!.avatarPath,
        isNot(before),
      );
      await tester.pageBack();
      await tester.pumpAndSettle();

      // Notifications open from Home; reading one clears its unread mark.
      await tapOn(tester, navTab('Home'));
      await tapOn(tester, find.byTooltip('Notifications'));
      expect(find.text('Mark all as read'), findsOneWidget);
      await tapText(tester, 'Result published');
      expect(find.byType(ResultsScreen), findsOneWidget);
      final unread =
          (await container.read(competitionRepositoryProvider).notifications())
              .where((n) => !n.isRead);
      expect(unread.map((n) => n.id), ['demo-n1']);

      // Logout ends the session, on screen and in storage.
      await tapOn(tester, navTab('Profile'));
      await tapText(tester, 'Log out');
      expect(find.byType(SignInScreen), findsOneWidget);
      expect(container.read(sessionControllerProvider).value, isNull);
      final saved = (await SharedPreferences.getInstance()).getString(
        DemoBackend.storageKey,
      )!;
      expect(saved, contains('"signedIn":false'));

      // Signing in again with the same number restores the demo account.
      await tester.enterText(
        find.widgetWithText(TextFormField, 'WhatsApp number'),
        '300 0000000',
      );
      await tapText(tester, 'Send code');
      await tester.enterText(find.byType(OtpInput), DemoBackend.demoCode);
      await tester.pumpAndSettle();
      expect(find.byType(HomeScreen), findsOneWidget);
    },
  );

  group('demo backend storage', () {
    Future<(DemoBackend, SharedPreferences)> backend([
      Map<String, Object> saved = const {},
    ]) async {
      SharedPreferences.setMockInitialValues(saved);
      final prefs = await SharedPreferences.getInstance();
      return (DemoBackend(enabled: true, prefs: prefs), prefs);
    }

    Future<void> register(DemoBackend b) async {
      await b.requestCode('300 1234567', fullName: 'Aanya Khan');
      await b.verifyCode('300 1234567', DemoBackend.demoCode);
      await b.submitBasicDetails(fullName: 'Aanya Khan', termsVersion: '1');
      await b.uploadAvatar(tinyJpeg);
      await b.submitCnic(
        cnicNumber: const SampleCnic().number(),
        front: tinyJpeg,
        back: tinyJpeg,
        consentVersion: '1',
      );
      b.approveSampleReview();
    }

    test('account, entries and read notifications survive a restart', () async {
      final (b, prefs) = await backend();
      await register(b);
      expect((await b.restore())!.status, AccountStatus.approved);
      await b.content.participate('demo-tv');
      await b.content.markNotificationsRead(['demo-n1']);

      final again = DemoBackend(enabled: true, prefs: prefs);
      final session = await again.restore();
      expect(session?.fullName, 'Aanya Khan');
      expect(session?.status, AccountStatus.approved);
      expect(await again.avatarImage(session!.avatarPath!), isNotNull);
      expect((await again.content.myEntries()).single.competitionId, 'demo-tv');
      final tv = await again.content.competition('demo-tv');
      expect(tv!.verifiedParticipants, 1, reason: 'only the real demo entry');
      expect(
        (await again.content.notifications())
            .where((n) => n.isRead)
            .map((n) => n.id),
        ['demo-n1'],
      );
    });

    test('logout keeps the account for the same number only', () async {
      final (b, prefs) = await backend();
      await register(b);
      await b.signOut();
      expect(await b.restore(), isNull);
      expect(await DemoBackend(enabled: true, prefs: prefs).restore(), isNull);

      await b.requestCode('300 1234567', createAccount: false);
      await b.verifyCode('300 1234567', DemoBackend.demoCode);
      expect((await b.restore())!.status, AccountStatus.approved);

      // A different number is a new, unfinished account.
      await b.signOut();
      await b.requestCode('301 7654321', createAccount: false);
      await b.verifyCode('301 7654321', DemoBackend.demoCode);
      expect((await b.restore())!.status, AccountStatus.incomplete);
    });

    test('a wrong code is refused and deleting wipes everything', () async {
      final (b, prefs) = await backend();
      await b.requestCode('300 1234567', fullName: 'Aanya Khan');
      await expectLater(
        b.verifyCode('300 1234567', '000000'),
        throwsA(isA<AppFailure>()),
      );
      await register(b);
      await b.content.participate('demo-tv');
      await b.deleteAccount();
      expect(await b.restore(), isNull);
      final fresh = DemoBackend(enabled: true, prefs: prefs);
      expect(await fresh.restore(), isNull);
      await fresh.requestCode('300 1234567', createAccount: false);
      await fresh.verifyCode('300 1234567', DemoBackend.demoCode);
      expect((await fresh.restore())!.status, AccountStatus.incomplete);
    });

    test('unreadable saved data starts a clean demo', () async {
      final (b, _) = await backend({DemoBackend.storageKey: '{not json'});
      expect(await b.restore(), isNull);
    });

    test('staging and prod builds without a backend refuse to sign in', () {
      final b = DemoBackend(enabled: false);
      expect(b.requestCode('300 1234567'), throwsA(isA<AppFailure>()));
    });
  });

  group('identity collection lock', () {
    test('is not approved, and no single switch can enable it', () {
      expect(AppConfig.identityCollectionApproved, isFalse);
      expect(AppConfig.fromEnvironment().identityCollectionEnabled, isFalse);
      for (final approved in [true, false]) {
        for (final requested in [true, false]) {
          for (final backend in [true, false]) {
            expect(
              AppConfig.identityCollectionAllowed(
                approved: approved,
                requested: requested,
                productionBackend: backend,
              ),
              approved && requested && backend,
            );
          }
        }
      }
    });

    test('a production build refuses CNIC uploads before approval', () async {
      final inner = DemoBackend(enabled: true);
      await inner.requestCode('300 1234567', fullName: 'Aanya Khan');
      await inner.verifyCode('300 1234567', DemoBackend.demoCode);
      final locked = IdentityLockedRegistrationRepository(inner);
      await expectLater(
        locked.submitCnic(
          cnicNumber: '35202-1234567-1',
          front: tinyJpeg,
          back: tinyJpeg,
          consentVersion: '1',
        ),
        throwsA(isA<AppFailure>()),
      );
      expect(inner.cnicUploads, 0, reason: 'the upload service was not called');
      // Everything else still passes through.
      await locked.uploadAvatar(tinyJpeg);
      expect((await inner.restore())!.hasAvatar, isTrue);
    });

    testWidgets('the default demo app never offers the camera for the CNIC', (
      tester,
    ) async {
      usePhoneSurface(tester);
      final picker = FakePhotoPicker();
      final container = await pumpApp(
        tester,
        onboardingSeen: true,
        identityCollection: false,
        overrides: demoOverrides(picker),
      );
      container.read(demoBackendProvider).signInAs(AccountStatus.otpVerified);
      await tester.pumpAndSettle();
      await tapText(tester, 'Use a sample picture (demo)');
      await tapText(tester, 'Use this photo');
      expect(find.textContaining('demonstration mode'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.byType(Checkbox),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tapOn(tester, find.byType(Checkbox));
      await tapText(tester, 'Continue');
      // The number cannot be typed over with a real one.
      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.readOnly, isTrue);
      expect(field.controller!.text, startsWith('00000-'));
      await tapText(tester, 'Continue');
      expect(find.text('Take photo of front'), findsNothing);
      expect(find.text('Use sample card (demo)'), findsOneWidget);
      expect(picker.requests, isEmpty);
    });
  });

  group('loading and error states', () {
    testWidgets('Home shows placeholders while loading, then an error with '
        'Retry, then the competitions', (tester) async {
      final content = _FlakyContent()..hang = true;
      final container = await approvedDemoApp(
        tester,
        extra: [competitionRepositoryProvider.overrideWithValue(content)],
      );
      expect(find.byType(CompetitionTileSkeleton), findsWidgets);
      expect(find.byType(CompetitionTile), findsNothing);

      content
        ..hang = false
        ..fail = true;
      container.invalidate(competitionListProvider(CompetitionFilter.open));
      await tester.pumpAndSettle();
      expect(
        find.text('Something went wrong. Please try again.'),
        findsOneWidget,
      );

      content.fail = false;
      await tapText(tester, 'Retry');
      expect(find.byType(CompetitionTile), findsWidgets);
    });

    testWidgets('an unknown competition shows a clear empty state', (
      tester,
    ) async {
      final container = await approvedDemoApp(tester);
      unawaited(container.read(routerProvider).push('/competitions/missing'));
      await tester.pumpAndSettle();
      expect(find.text('This competition is not available.'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Participate'), findsNothing);
    });
  });

  group('Android back', () {
    testWidgets('back from the code screen returns to the number', (
      tester,
    ) async {
      usePhoneSurface(tester);
      await pumpApp(tester, onboardingSeen: true);
      await tester.enterText(
        find.widgetWithText(TextFormField, 'WhatsApp number'),
        '300 1234567',
      );
      await tapText(tester, 'Send code');
      expect(find.byType(VerifyCodeScreen), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(SignInScreen), findsOneWidget);
    });

    testWidgets('back inside the CNIC steps goes one step back, and back '
        'from details returns to Home', (tester) async {
      usePhoneSurface(tester);
      final container = await pumpApp(
        tester,
        onboardingSeen: true,
        identityCollection: false,
        overrides: demoOverrides(FakePhotoPicker()),
      );
      final demo = container.read(demoBackendProvider);
      demo.signInAs(AccountStatus.otpVerified);
      await tester.pumpAndSettle();
      await tapText(tester, 'Use a sample picture (demo)');
      await tapText(tester, 'Use this photo');
      await tester.scrollUntilVisible(
        find.byType(Checkbox),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tapOn(tester, find.byType(Checkbox));
      await tapText(tester, 'Continue');
      expect(find.text('Before you upload your CNIC'), findsNothing);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(CnicScreen), findsOneWidget);
      expect(find.text('Before you upload your CNIC'), findsOneWidget);

      demo.signInAs(AccountStatus.approved);
      await tester.pumpAndSettle();
      await tapOn(tester, find.text('55-inch 4K Smart TV').first);
      expect(find.byType(CompetitionDetailsScreen), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(HomeScreen), findsOneWidget);
    });
  });

  group('small screens and large text', () {
    Future<void> walk(WidgetTester tester) async {
      final container = await pumpApp(
        tester,
        identityCollection: false,
        overrides: demoOverrides(FakePhotoPicker()),
      );
      // Signed out.
      await tapText(tester, 'Next');
      await tapText(tester, 'Next');
      await tapText(tester, 'I already have an account');
      expect(find.byType(SignInScreen), findsOneWidget);
      await tapText(tester, 'Sign up');

      // Registration steps.
      final demo = container.read(demoBackendProvider);
      demo.signInAs(AccountStatus.incomplete);
      await tester.pumpAndSettle();
      demo.signInAs(AccountStatus.otpVerified);
      await tester.pumpAndSettle();
      demo.signInAs(AccountStatus.cnicPending);
      await tester.pumpAndSettle();
      expect(find.byType(AccountStatusScreen), findsOneWidget);

      // The four tabs and the pages on top of them.
      demo.signInAs(AccountStatus.approved);
      await tester.pumpAndSettle();
      final router = container.read(routerProvider);
      for (final path in [
        '/competitions/demo-tv',
        '/notifications',
        '/profile/edit',
        '/support',
        '/legal/privacy',
        '/account/delete',
      ]) {
        unawaited(router.push(path));
        await tester.pumpAndSettle();
        router.pop();
        await tester.pumpAndSettle();
      }
      for (final tab in ['My Games', 'Results', 'Profile', 'Home']) {
        await tapOn(tester, navTab(tab));
      }
      expect(find.byType(HomeScreen), findsOneWidget);
    }

    testWidgets('every screen lays out on a 320 x 568 phone', (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await walk(tester);
    });

    testWidgets('every screen lays out with text 30% larger', (tester) async {
      usePhoneSurface(tester);
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await walk(tester);
    });
  });
}
