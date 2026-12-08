@Tags(['preview'])
library;

import 'dart:async';

import 'package:comeeti_online/app/router.dart';
import 'package:comeeti_online/core/images/photo_picker.dart';
import 'package:comeeti_online/core/images/photo_processing.dart';
import 'package:comeeti_online/core/widgets/otp_input.dart';
import 'package:comeeti_online/data/competitions/competition_repository.dart';
import 'package:comeeti_online/data/demo/demo_backend.dart';
import 'package:comeeti_online/data/session/account_status.dart';
import 'package:comeeti_online/data/support/support_repository.dart';
import 'package:comeeti_online/features/registration/sample_cnic.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers.dart';
import 'preview_util.dart';

/// Renders every screen of the demonstration app, with demo data, to
/// build/previews/screen_*.png. These are Flutter test-renderer images (real
/// widgets and fonts), not emulator or device screenshots.
void main() {
  List<Override> overrides() => [
    photoPickerProvider.overrideWithValue(FakePhotoPicker()),
    photoProcessorProvider.overrideWithValue(FakePhotoProcessor()),
    sampleCnicProvider.overrideWithValue(const InstantSampleCnic()),
  ];

  Future<void> shot(WidgetTester tester, String name) async {
    await tester.pumpAndSettle();
    await savePreview(tester, find.byType(MaterialApp), 'screen_$name');
  }

  Future<void> tapText(WidgetTester tester, String text) async {
    final finder = find.text(text);
    await tester.ensureVisible(finder);
    await tester.pump();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> acceptConsent(WidgetTester tester) async {
    await tester.scrollUntilVisible(
      find.byType(Checkbox),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pump();
    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();
  }

  testWidgets('signed-out and registration screens', (tester) async {
    await loadAppFonts();
    usePhoneSurface(tester);
    final container = await pumpApp(
      tester,
      boundary: true,
      identityCollection: false,
      overrides: overrides(),
    );
    await shot(tester, '01_onboarding_1');
    await tapText(tester, 'Next');
    await shot(tester, '02_onboarding_2');
    await tapText(tester, 'Next');
    await shot(tester, '03_onboarding_3');
    await tapText(tester, 'I already have an account');
    await shot(tester, '04_sign_in');
    await tapText(tester, 'Sign up');
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Full name'),
      'Aanya Khan',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'WhatsApp number'),
      '300 1234567',
    );
    await tester.tap(find.byType(Checkbox).at(0));
    await tester.tap(find.byType(Checkbox).at(1));
    await shot(tester, '05_register');
    await tapText(tester, 'Send code');
    await shot(tester, '06_verify_code');
    await tester.enterText(find.byType(OtpInput), DemoBackend.demoCode);
    await shot(tester, '08_setup_photo');
    await tapText(tester, 'Use a sample picture (demo)');
    await shot(tester, '09_setup_photo_sample');
    await tapText(tester, 'Use this photo');
    await shot(tester, '10_identity_consent');
    await acceptConsent(tester);
    await tapText(tester, 'Continue');
    await shot(tester, '11_identity_sample_number');
    await tapText(tester, 'Continue');
    await shot(tester, '12_identity_sample_card');
    await tapText(tester, 'Use sample card (demo)');
    await tapText(tester, 'Use this photo');
    await tapText(tester, 'Use sample card (demo)');
    await tapText(tester, 'Use this photo');
    await shot(tester, '13_identity_review');
    await tapText(tester, 'Submit for verification');
    await shot(tester, '14_status_pending_demo');

    final demo = container.read(demoBackendProvider);
    demo.simulateReview(approve: false);
    await shot(tester, '15_status_rejected');
    demo.signInAs(AccountStatus.incomplete);
    await shot(tester, '07_setup_details');
    demo.signInAs(AccountStatus.suspended);
    await shot(tester, '16_status_suspended');
  });

  testWidgets('approved user screens', (tester) async {
    await loadAppFonts();
    usePhoneSurface(tester);
    final container = await pumpApp(
      tester,
      onboardingSeen: true,
      boundary: true,
      identityCollection: false,
      overrides: overrides(),
    );
    container.read(demoBackendProvider).signInAs(AccountStatus.approved);
    await shot(tester, '20_home');
    await tester.tap(find.widgetWithText(ChoiceChip, 'Upcoming'));
    await shot(tester, '21_home_upcoming');
    await tester.tap(find.widgetWithText(ChoiceChip, 'Open'));
    await tester.pumpAndSettle();

    final router = container.read(routerProvider);
    unawaited(router.push('/competitions/demo-tv'));
    await shot(tester, '22_details');
    await tester.tap(find.widgetWithText(FilledButton, 'Participate'));
    await shot(tester, '23_join_sheet');
    await tapText(tester, 'Join competition');
    await shot(tester, '24_join_success');
    await tapText(tester, 'Done');
    await shot(tester, '25_details_joined');
    router.pop();
    await tester.pumpAndSettle();
    unawaited(router.push('/competitions/demo-laptop'));
    await shot(tester, '26_result_details');
    router.pop();
    await tester.pumpAndSettle();

    router.go('/my-games');
    await shot(tester, '27_my_games');
    router.go('/results');
    await shot(tester, '28_results');
    router.go('/profile');
    await shot(tester, '29_profile');
    unawaited(router.push('/profile/edit'));
    await shot(tester, '30_edit_profile');
    router.pop();
    await tester.pumpAndSettle();

    await container
        .read(supportRepositoryProvider)
        .createTicket(
          subject: 'Cannot see my entry',
          body: 'I joined but it is not listed.',
        );
    unawaited(router.push('/support'));
    await shot(tester, '31_support');
    await tester.drag(find.byType(Scrollable).last, const Offset(0, -900));
    await shot(tester, '32_support_requests');
    await tapText(tester, 'Cannot see my entry');
    await shot(tester, '33_support_request');
    router.pop();
    await tester.pumpAndSettle();
    router.pop();
    await tester.pumpAndSettle();

    unawaited(router.push('/legal/privacy'));
    await shot(tester, '34_privacy');
    router.pop();
    await tester.pumpAndSettle();
    unawaited(router.push('/account/delete'));
    await shot(tester, '35_delete_account');
    router.pop();
    await tester.pumpAndSettle();

    router.go('/home');
    await tester.pumpAndSettle();
    unawaited(router.push('/notifications'));
    await shot(tester, '36_notifications');
  });

  testWidgets('empty states', (tester) async {
    await loadAppFonts();
    usePhoneSurface(tester);
    final container = await pumpApp(
      tester,
      onboardingSeen: true,
      boundary: true,
      identityCollection: false,
      overrides: overrides(),
    );
    container.read(demoBackendProvider).signInAs(AccountStatus.approved);
    await tester.pumpAndSettle();
    expect(
      await container.read(competitionRepositoryProvider).myEntries(),
      isEmpty,
    );
    container.read(routerProvider).go('/my-games');
    await shot(tester, '40_my_games_empty');
  });
}
