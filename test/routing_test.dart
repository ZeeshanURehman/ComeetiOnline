import 'package:comeeti_online/app/routes.dart';
import 'package:comeeti_online/data/session/account_status.dart';
import 'package:comeeti_online/data/session/session.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

String? redirect({
  AsyncValue<Session?> session = const AsyncData(null),
  bool onboardingSeen = true,
  required String at,
}) => resolveRedirect(
  session: session,
  onboardingSeen: onboardingSeen,
  location: at,
);

AsyncValue<Session?> signedIn(AccountStatus status) =>
    AsyncData(testSession(status));

const appRoutes = [
  AppRoutes.home,
  AppRoutes.myGames,
  AppRoutes.results,
  AppRoutes.profile,
  AppRoutes.notifications,
];

void main() {
  test('shows the splash screen while the session is restoring', () {
    expect(
      redirect(session: const AsyncLoading(), at: AppRoutes.home),
      AppRoutes.splash,
    );
    expect(
      redirect(session: const AsyncLoading(), at: AppRoutes.splash),
      isNull,
    );
  });

  group('signed out', () {
    test('first launch goes to onboarding from anywhere', () {
      for (final route in [AppRoutes.splash, AppRoutes.signIn, ...appRoutes]) {
        expect(
          redirect(onboardingSeen: false, at: route),
          AppRoutes.onboarding,
        );
      }
      expect(redirect(onboardingSeen: false, at: AppRoutes.onboarding), isNull);
    });

    test(
      'after onboarding, only sign-in, register and onboarding are reachable',
      () {
        expect(redirect(at: AppRoutes.signIn), isNull);
        expect(redirect(at: AppRoutes.register), isNull);
        expect(redirect(at: AppRoutes.splash), AppRoutes.signIn);
        expect(redirect(at: AppRoutes.status), AppRoutes.signIn);
        for (final route in appRoutes) {
          expect(redirect(at: route), AppRoutes.signIn, reason: route);
        }
      },
    );
  });

  group('signed in but not approved', () {
    final blocked = AccountStatus.values.where(
      (s) => s != AccountStatus.approved,
    );

    test('no status other than approved reaches a tab or notifications', () {
      for (final status in blocked) {
        for (final avatar in [true, false]) {
          for (final route in [
            ...appRoutes,
            AppRoutes.signIn,
            AppRoutes.splash,
          ]) {
            final target = redirect(
              session: AsyncData(testSession(status, avatar: avatar)),
              at: route,
            );
            expect(
              AppRoutes.setup.contains(target),
              isTrue,
              reason: '${status.wireName} at $route went to $target',
            );
          }
        }
      }
    });

    test('registration steps follow the flow order', () {
      expect(
        setupRoutesFor(testSession(AccountStatus.incomplete, details: false)),
        [AppRoutes.setupDetails],
      );
      expect(
        setupRoutesFor(testSession(AccountStatus.otpVerified, details: false)),
        [AppRoutes.setupDetails],
      );
      expect(
        setupRoutesFor(testSession(AccountStatus.otpVerified, avatar: false)),
        [AppRoutes.setupPhoto],
      );
      expect(setupRoutesFor(testSession(AccountStatus.otpVerified)), [
        AppRoutes.setupCnic,
      ]);
      expect(setupRoutesFor(testSession(AccountStatus.cnicPending)), [
        AppRoutes.status,
      ]);
      expect(setupRoutesFor(testSession(AccountStatus.suspended)), [
        AppRoutes.status,
      ]);
      expect(
        setupRoutesFor(testSession(AccountStatus.cnicVerified, avatar: false)),
        [AppRoutes.setupPhoto],
      );
    });

    test('CNIC upload is reachable only before review or after rejection', () {
      expect(
        redirect(
          session: signedIn(AccountStatus.cnicRejected),
          at: AppRoutes.setupCnic,
        ),
        isNull,
      );
      expect(
        redirect(
          session: signedIn(AccountStatus.cnicRejected),
          at: AppRoutes.home,
        ),
        AppRoutes.status,
      );
      for (final status in [
        AccountStatus.cnicPending,
        AccountStatus.cnicVerified,
        AccountStatus.suspended,
      ]) {
        expect(
          redirect(session: signedIn(status), at: AppRoutes.setupCnic),
          AppRoutes.status,
          reason: status.wireName,
        );
      }
    });
  });

  group('approved', () {
    final approved = signedIn(AccountStatus.approved);

    test('can use the tabs and notifications', () {
      for (final route in appRoutes) {
        expect(
          redirect(session: approved, at: route),
          isNull,
          reason: route,
        );
      }
    });

    test(
      'never lands back on splash, onboarding, sign-in, register or status',
      () {
        for (final route in [
          AppRoutes.splash,
          AppRoutes.onboarding,
          AppRoutes.signIn,
          AppRoutes.register,
          AppRoutes.verify,
          ...AppRoutes.setup,
        ]) {
          expect(
            redirect(session: approved, at: route),
            AppRoutes.home,
            reason: route,
          );
        }
      },
    );
  });

  test('account status wire names round-trip', () {
    for (final status in AccountStatus.values) {
      expect(AccountStatus.fromWire(status.wireName), status);
    }
    expect(() => AccountStatus.fromWire('nope'), throwsArgumentError);
  });
}
