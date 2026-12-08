import 'package:comeeti_online/app/router.dart';
import 'package:comeeti_online/core/images/photo_picker.dart';
import 'package:comeeti_online/core/images/photo_processing.dart';
import 'package:comeeti_online/core/widgets/otp_input.dart';
import 'package:comeeti_online/data/demo/demo_backend.dart';
import 'package:comeeti_online/data/registration/registration_models.dart';
import 'package:comeeti_online/data/registration/registration_repository.dart';
import 'package:comeeti_online/data/session/account_status.dart';
import 'package:comeeti_online/data/session/session_controller.dart';
import 'package:comeeti_online/features/account_status/account_status_screen.dart';
import 'package:comeeti_online/features/auth/register_screen.dart';
import 'package:comeeti_online/features/auth/verify_code_screen.dart';
import 'package:comeeti_online/features/home/home_screen.dart';
import 'package:comeeti_online/features/registration/cnic_input.dart';
import 'package:comeeti_online/features/registration/cnic_screen.dart';
import 'package:comeeti_online/features/registration/profile_photo_screen.dart';
import 'package:comeeti_online/features/registration/sample_cnic.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

Future<void> tapText(WidgetTester tester, String text) async {
  final finder = find.text(text);
  await tester.ensureVisible(finder);
  // Let the scroll take effect before computing where to tap.
  await tester.pump();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// From the sign-in screen to the code screen as a new user.
Future<void> registerAs(WidgetTester tester, {required String name}) async {
  await tapText(tester, 'New here? Create an account');
  await tester.enterText(find.widgetWithText(TextFormField, 'Full name'), name);
  await tester.enterText(
    find.widgetWithText(TextFormField, 'WhatsApp number'),
    '300 1234567',
  );
  await tester.tap(find.byType(Checkbox).at(0));
  await tester.tap(find.byType(Checkbox).at(1));
  await tester.pump();
  await tapText(tester, 'Send code');
}

Future<void> enterCode(WidgetTester tester, String code) async {
  await tester.enterText(find.byType(OtpInput), code);
  await tester.pumpAndSettle();
}

/// The consent checkbox sits under the explanation; scroll to it first.
Future<void> acceptConsent(WidgetTester tester) async {
  await tester.scrollUntilVisible(
    find.byType(Checkbox),
    200,
    scrollable: find.byType(Scrollable).last,
  );
  await tester.pump();
  await tester.tap(find.byType(Checkbox));
  await tester.pump();
}

Future<void> completeCnicSteps(WidgetTester tester) async {
  await acceptConsent(tester);
  await tapText(tester, 'Continue');
  await tester.enterText(find.byType(TextFormField), '3520212345671');
  await tester.pump();
  expect(find.text('35202-1234567-1'), findsOneWidget);
  await tapText(tester, 'Continue');
  await tapText(tester, 'Take photo of front');
  expect(find.text('The photo looks clear.'), findsOneWidget);
  await tapText(tester, 'Use this photo');
  await tapText(tester, 'Take photo of back');
  await tapText(tester, 'Use this photo');
}

void main() {
  testWidgets(
    'new user: details, WhatsApp code, photo, CNIC, review, then Home once approved',
    (tester) async {
      usePhoneSurface(tester);
      final container = await pumpApp(
        tester,
        onboardingSeen: true,
        overrides: fakePhotoOverrides(),
      );
      final demo = container.read(demoBackendProvider);

      await registerAs(tester, name: 'Sana Akhtar');
      expect(find.byType(VerifyCodeScreen), findsOneWidget);
      expect(find.textContaining('+92 3** ***4567'), findsOneWidget);
      expect(find.textContaining('Resend code in'), findsOneWidget);

      await enterCode(tester, DemoBackend.demoCode);

      // Name and terms were saved with the code; next is the profile picture.
      expect(find.byType(ProfilePhotoScreen), findsOneWidget);
      expect(find.text('Step 2 of 3'), findsOneWidget);
      final afterCode = container.read(sessionControllerProvider).value!;
      expect(afterCode.status, AccountStatus.otpVerified);
      expect(afterCode.fullName, 'Sana Akhtar');
      expect(afterCode.acceptedTermsVersion, isNotNull);

      await tapText(tester, 'Take photo');
      await tapText(tester, 'Use this photo');

      expect(find.byType(CnicScreen), findsOneWidget);
      expect(find.text('Step 3 of 3'), findsOneWidget);
      expect(find.text('Before you upload your CNIC'), findsOneWidget);
      // Continue stays disabled until the user agrees.
      expect(
        tester
            .widget<FilledButton>(find.widgetWithText(FilledButton, 'Continue'))
            .onPressed,
        isNull,
      );

      await completeCnicSteps(tester);

      expect(find.text('Check and submit'), findsOneWidget);
      expect(find.text('35202-1234567-1'), findsOneWidget);
      expect(find.text('Upload attempts left: 3 of 3'), findsOneWidget);
      await tapText(tester, 'Submit for verification');

      expect(demo.cnicUploads, 1);
      expect(find.byType(AccountStatusScreen), findsOneWidget);
      expect(find.text('Verification in progress'), findsOneWidget);

      // Nothing past the status screen until approval.
      container.read(routerProvider).go('/home');
      await tester.pumpAndSettle();
      expect(find.byType(AccountStatusScreen), findsOneWidget);

      await tapText(tester, 'Simulate approval');
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(find.text('Hello, Sana'), findsOneWidget);
      expect(container.read(routerProvider).canPop(), isFalse);
    },
  );

  testWidgets('a wrong code shows an error and stays on the code screen', (
    tester,
  ) async {
    usePhoneSurface(tester);
    await pumpApp(
      tester,
      onboardingSeen: true,
      overrides: fakePhotoOverrides(),
    );
    await registerAs(tester, name: 'Sana Akhtar');

    await enterCode(tester, '000000');
    expect(find.byType(VerifyCodeScreen), findsOneWidget);
    expect(
      find.text('That code is wrong or has expired. Request a new code.'),
      findsOneWidget,
    );
  });

  testWidgets('registration checks the name, number, age and terms', (
    tester,
  ) async {
    usePhoneSurface(tester);
    await pumpApp(tester, onboardingSeen: true);
    await tapText(tester, 'New here? Create an account');

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Full name'),
      'A1',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'WhatsApp number'),
      '42 1234567',
    );
    await tapText(tester, 'Send code');

    expect(find.byType(RegisterScreen), findsOneWidget);
    expect(find.text('Enter your full name as on your CNIC'), findsOneWidget);
    expect(
      find.text('Enter a Pakistani mobile number, for example 300 1234567'),
      findsOneWidget,
    );
    expect(find.text('Confirm that you are 18 or older'), findsOneWidget);
    expect(find.text('Accept the terms to continue'), findsOneWidget);
  });

  testWidgets('blurry or glare photos are flagged with Retake first', (
    tester,
  ) async {
    usePhoneSurface(tester);
    final container = await pumpApp(
      tester,
      onboardingSeen: true,
      overrides: fakePhotoOverrides(
        cnicIssues: [
          {PhotoIssue.blurry, PhotoIssue.glare},
        ],
      ),
    );
    container.read(demoBackendProvider).signInAs(AccountStatus.otpVerified);
    await tester.pumpAndSettle();
    // otp_verified without a picture starts at the photo step.
    expect(find.byType(ProfilePhotoScreen), findsOneWidget);
    await tapText(tester, 'Take photo');
    await tapText(tester, 'Use this photo');

    await acceptConsent(tester);
    await tapText(tester, 'Continue');
    await tester.enterText(find.byType(TextFormField), '3520212345671');
    await tapText(tester, 'Continue');
    await tapText(tester, 'Take photo of front');

    expect(
      find.text(
        'This photo looks blurry. Hold the phone steady and try again.',
      ),
      findsOneWidget,
    );
    expect(
      find.text('There is glare on the card. Move away from direct light.'),
      findsOneWidget,
    );
    expect(find.widgetWithText(FilledButton, 'Retake'), findsOneWidget);
    expect(find.text('Use anyway'), findsOneWidget);

    // Retaking gives a clear photo.
    await tapText(tester, 'Retake');
    expect(find.text('The photo looks clear.'), findsOneWidget);
  });

  testWidgets(
    'a rejected CNIC shows the reason and lets the user upload again',
    (tester) async {
      usePhoneSurface(tester);
      final container = await pumpApp(
        tester,
        onboardingSeen: true,
        overrides: fakePhotoOverrides(),
      );
      final demo = container.read(demoBackendProvider);
      demo.signInAs(AccountStatus.otpVerified);
      await tester.pumpAndSettle();
      await tapText(tester, 'Take photo');
      await tapText(tester, 'Use this photo');
      await completeCnicSteps(tester);
      await tapText(tester, 'Submit for verification');

      demo.simulateReview(approve: false, reason: RejectionReason.blurry);
      container.invalidate(identityHistoryProvider);
      await tester.pumpAndSettle();

      expect(find.text('We could not verify your CNIC'), findsOneWidget);
      expect(
        find.text('The photos were not clear enough to read.'),
        findsOneWidget,
      );
      expect(find.text('Upload attempts left: 2 of 3'), findsOneWidget);

      await tapText(tester, 'Upload again');
      expect(find.byType(CnicScreen), findsOneWidget);
    },
  );

  testWidgets(
    'until identity collection is approved, the CNIC step uses sample data '
    'and never opens the camera',
    (tester) async {
      usePhoneSurface(tester);
      final picker = FakePhotoPicker();
      final container = await pumpApp(
        tester,
        onboardingSeen: true,
        identityCollection: false,
        overrides: [
          photoPickerProvider.overrideWithValue(picker),
          photoProcessorProvider.overrideWithValue(FakePhotoProcessor()),
          sampleCnicProvider.overrideWithValue(const _InstantSampleCnic()),
        ],
      );
      container.read(demoBackendProvider).signInAs(AccountStatus.otpVerified);
      await tester.pumpAndSettle();
      await tapText(tester, 'Take photo');
      await tapText(tester, 'Use this photo');
      picker.requests.clear();

      await acceptConsent(tester);
      await tapText(tester, 'Continue');
      expect(find.textContaining('demonstration mode'), findsOneWidget);
      final number = tester
          .widget<TextField>(find.byType(TextField))
          .controller!
          .text;
      expect(number, startsWith('00000-'));
      expect(cnicDigits(number), isNotNull);
      await tapText(tester, 'Continue');
      expect(find.text('Take photo of front'), findsNothing);
      await tapText(tester, 'Use sample card (demo)');
      await tapText(tester, 'Use this photo');
      await tapText(tester, 'Use sample card (demo)');
      await tapText(tester, 'Use this photo');
      expect(find.text('Check and submit'), findsOneWidget);
      expect(picker.requests, isEmpty);
    },
  );

  test('sample CNIC numbers are never real and pass the format check', () {
    for (var i = 0; i < 200; i++) {
      final n = const SampleCnic().number();
      expect(n, startsWith('00000-'));
      expect(cnicDigits(n), isNotNull);
    }
  });

  group('CNIC number input', () {
    test('formats as 12345-1234567-1 while typing', () {
      expect(CnicInputFormatter.format('35202'), '35202');
      expect(CnicInputFormatter.format('352021'), '35202-1');
      expect(CnicInputFormatter.format('3520212345671'), '35202-1234567-1');
      expect(CnicInputFormatter.format('35202123456719'), '35202-1234567-1');
    });

    test('accepts only 13 digits', () {
      expect(cnicDigits('35202-1234567-1'), '3520212345671');
      expect(cnicDigits('3520212345671'), '3520212345671');
      expect(cnicDigits('35202-1234567'), isNull);
      expect(cnicDigits('00000-0000000-0'), isNull);
    });
  });
}

class _InstantSampleCnic extends SampleCnic {
  const _InstantSampleCnic();

  @override
  Future<ProcessedPhoto> photo({required bool front}) async =>
      ProcessedPhoto(bytes: tinyJpeg, width: 1600, height: 1010);
}
