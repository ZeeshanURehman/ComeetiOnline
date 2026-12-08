import 'package:comeeti_online/app/app.dart';
import 'package:comeeti_online/core/config/app_config.dart';
import 'package:comeeti_online/core/images/photo_picker.dart';
import 'package:comeeti_online/core/images/photo_processing.dart';
import 'package:comeeti_online/core/storage/preferences.dart';
import 'package:comeeti_online/core/theme/app_theme.dart';
import 'package:comeeti_online/data/session/account_status.dart';
import 'package:comeeti_online/data/session/session.dart';
import 'package:comeeti_online/features/registration/sample_cnic.dart';
import 'package:comeeti_online/l10n/gen/app_localizations.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Tells the app the user prefers reduced motion, so looping decorations
/// stay still and the launch animation is a short static frame.
void useReducedMotion(WidgetTester tester) {
  tester.platformDispatcher.accessibilityFeaturesTestValue =
      const FakeAccessibilityFeatures(disableAnimations: true);
  addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
}

/// Phone-sized surface (430 x 932 logical pixels).
void usePhoneSurface(WidgetTester tester) {
  tester.view.physicalSize = const Size(1290, 2796);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

/// Pumps the whole app with in-memory preferences.
Future<ProviderContainer> pumpApp(
  WidgetTester tester, {
  bool onboardingSeen = false,
  Flavor flavor = Flavor.dev,
  bool identityCollection = true,
  List<Override> overrides = const [],
  bool boundary = false,
  Map<String, Object> savedValues = const {},
}) async {
  SharedPreferences.setMockInitialValues({
    if (onboardingSeen) 'onboarding_seen_v1': true,
    // Extra saved values, e.g. the demo account from a previous launch.
    ...savedValues,
  });
  final prefs = await SharedPreferences.getInstance();
  final container = ProviderContainer(
    // Same setting as main(): failures show the error state at once.
    retry: noAutomaticRetry,
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      appConfigProvider.overrideWithValue(
        AppConfig(
          flavor: flavor,
          demoMode: true,
          identityCollectionEnabled: identityCollection,
        ),
      ),
      ...overrides,
    ],
  );
  addTearDown(container.dispose);
  useReducedMotion(tester);
  final Widget app = UncontrolledProviderScope(
    container: container,
    child: const ComeetiApp(),
  );
  // A boundary around the whole app lets previews capture full screens.
  await tester.pumpWidget(boundary ? RepaintBoundary(child: app) : app);
  // The reduced-motion splash holds its final frame for half a second.
  await tester.pump(const Duration(milliseconds: 600));
  await tester.pumpAndSettle();
  return container;
}

/// Wraps a single widget with the app theme and localisations. Call
/// [useReducedMotion] first when the widget has looping animations.
Widget wrap(Widget child, {ThemeData? theme}) => MaterialApp(
  theme: theme ?? AppTheme.light(),
  // material_ui's own delegates (Material, Cupertino and widgets).
  localizationsDelegates: const [
    AppLocalizations.delegate,
    ...GlobalMaterialLocalizations.delegates,
  ],
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(body: child),
);

/// A fictional signed-in user.
Session testSession(
  AccountStatus status, {
  bool details = true,
  bool avatar = true,
}) => Session(
  userId: 'u1',
  fullName: details ? 'Sana Akhtar' : '',
  whatsappNumber: '+923001234567',
  status: status,
  acceptedTermsVersion: details ? '2026-11' : null,
  avatarPath: avatar ? 'u1/avatar.jpg' : null,
);

/// A small valid JPEG, so Image.memory can render it in tests.
final Uint8List tinyJpeg = img.encodeJpg(img.Image(width: 16, height: 10));

/// Returns [tinyJpeg] for every request, as if the user took a photo.
class FakePhotoPicker implements PhotoPicker {
  final List<PhotoSource> requests = [];

  @override
  Future<Uint8List?> pick(PhotoSource source) async {
    requests.add(source);
    return tinyJpeg;
  }
}

/// Skips real processing; CNIC photos report [cnicIssues] (once each, in
/// order, then none).
class FakePhotoProcessor extends PhotoProcessor {
  FakePhotoProcessor({List<Set<PhotoIssue>>? cnicIssues})
    : _issues = [...?cnicIssues];

  final List<Set<PhotoIssue>> _issues;

  @override
  Future<ProcessedPhoto> cnic(Uint8List raw) async => ProcessedPhoto(
    bytes: tinyJpeg,
    width: 1600,
    height: 1010,
    issues: _issues.isEmpty ? const {} : _issues.removeAt(0),
  );

  @override
  Future<ProcessedPhoto> avatar(Uint8List raw) async =>
      ProcessedPhoto(bytes: tinyJpeg, width: 512, height: 512);
}

List<Override> fakePhotoOverrides({List<Set<PhotoIssue>>? cnicIssues}) => [
  photoPickerProvider.overrideWithValue(FakePhotoPicker()),
  photoProcessorProvider.overrideWithValue(
    FakePhotoProcessor(cnicIssues: cnicIssues),
  ),
];

/// Sample CNIC maker that answers at once (the real one uses an isolate).
class InstantSampleCnic extends SampleCnic {
  const InstantSampleCnic();

  @override
  Future<ProcessedPhoto> photo({required bool front}) async =>
      ProcessedPhoto(bytes: tinyJpeg, width: 1600, height: 1010);
}
