@Tags(['preview'])
library;

import 'package:comeeti_online/core/storage/preferences.dart';
import 'package:comeeti_online/core/theme/app_theme.dart';
import 'package:comeeti_online/features/startup/splash_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'preview_util.dart';

/// Renders frames of the full (first launch) splash to build/previews.
void main() {
  testWidgets('splash frames', (tester) async {
    await loadAppFonts();
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const RepaintBoundary(child: SplashScreen()),
        ),
      ),
    );
    var elapsed = 0;
    for (final ms in [
      80,
      300,
      600,
      900,
      1300,
      1600,
      1900,
      2100,
      2350,
      2600,
      2950,
    ]) {
      await tester.pump(Duration(milliseconds: ms - elapsed));
      elapsed = ms;
      await savePreview(
        tester,
        find.byType(SplashScreen),
        'splash_${ms.toString().padLeft(4, '0')}',
      );
    }
    await tester.pumpAndSettle();
  });
}
