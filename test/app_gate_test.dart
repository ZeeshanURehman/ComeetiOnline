import 'dart:io';

import 'package:comeeti_online/core/config/app_version.dart';
import 'package:comeeti_online/data/registration/registration_models.dart';
import 'package:comeeti_online/data/registration/registration_repository.dart';
import 'package:comeeti_online/features/auth/sign_in_screen.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

AppSettings settings({bool maintenance = false, String minVersion = '1.0.0'}) =>
    AppSettings(
      termsVersion: '2026-11',
      maxCnicAttempts: 3,
      cnicRetentionDays: 30,
      minAge: 18,
      maintenance: maintenance,
      minAppVersion: minVersion,
    );

void main() {
  test('appVersion matches pubspec.yaml', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final version = RegExp(
      r'^version:\s*([0-9.]+)\+',
      multiLine: true,
    ).firstMatch(pubspec)!.group(1);
    expect(appVersion, version);
  });

  test('compares versions numerically', () {
    expect(isOlderVersion('1.2.0', '1.10.0'), isTrue);
    expect(isOlderVersion('1.10.0', '1.2.0'), isFalse);
    expect(isOlderVersion('1.2.0', '1.2.0'), isFalse);
    expect(isOlderVersion('1.2', '1.2.1'), isTrue);
  });

  testWidgets('maintenance mode shows the maintenance screen', (tester) async {
    usePhoneSurface(tester);
    await pumpApp(
      tester,
      onboardingSeen: true,
      overrides: [
        appSettingsProvider.overrideWith(
          (_) async => settings(maintenance: true),
        ),
      ],
    );
    expect(find.text("We'll be right back"), findsOneWidget);
    expect(find.byType(SignInScreen), findsNothing);
  });

  testWidgets('an old app version must update', (tester) async {
    usePhoneSurface(tester);
    await pumpApp(
      tester,
      onboardingSeen: true,
      overrides: [
        appSettingsProvider.overrideWith(
          (_) async => settings(minVersion: '99.0.0'),
        ),
      ],
    );
    expect(find.text('Update required'), findsOneWidget);
  });

  testWidgets('normal settings let the app through', (tester) async {
    usePhoneSurface(tester);
    await pumpApp(tester, onboardingSeen: true);
    expect(find.byType(SignInScreen), findsOneWidget);
  });
}
