@Tags(['preview'])
library;

import 'dart:async';

import 'package:comeeti_online/app/router.dart';
import 'package:comeeti_online/data/demo/demo_backend.dart';
import 'package:comeeti_online/data/session/account_status.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers.dart';
import 'preview_util.dart';

/// Renders the main screens with demo data to build/previews/screen_*.png.
/// These are test-renderer images, not device screenshots.
void main() {
  Future<void> shot(WidgetTester tester, String name) async {
    await tester.pumpAndSettle();
    await savePreview(tester, find.byType(MaterialApp), 'screen_$name');
  }

  testWidgets('signed-out screens', (tester) async {
    await loadAppFonts();
    usePhoneSurface(tester);
    await pumpApp(tester, boundary: true);
    await shot(tester, '01_onboarding_1');
    await tester.tap(find.text('Next'));
    await shot(tester, '02_onboarding_2');
    await tester.tap(find.text('Next'));
    await shot(tester, '03_onboarding_3');
    await tester.tap(find.text('I already have an account'));
    await shot(tester, '04_sign_in');
  });

  testWidgets('approved user screens', (tester) async {
    await loadAppFonts();
    usePhoneSurface(tester);
    final container = await pumpApp(
      tester,
      onboardingSeen: true,
      boundary: true,
    );
    container.read(demoBackendProvider).signInAs(AccountStatus.approved);
    await shot(tester, '05_home');
    final router = container.read(routerProvider);
    unawaited(router.push('/competitions/demo-tv'));
    await shot(tester, '06_details');
    router.pop();
    for (final (path, name) in [
      ('/my-games', '07_my_games'),
      ('/results', '08_results'),
      ('/profile', '09_profile'),
    ]) {
      router.go(path);
      await shot(tester, name);
    }
    router.go('/home');
    await tester.pumpAndSettle();
    unawaited(router.push('/notifications'));
    await shot(tester, '10_notifications');
  });
}
