import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../tool/regression_guard.dart';

void main() {
  test('the project has no removed features', () {
    expect(findViolations(Directory.current), isEmpty);
  });

  test('the guard catches old code coming back', () {
    final tmp = Directory.systemTemp.createTempSync('guard');
    addTearDown(() => tmp.deleteSync(recursive: true));

    File('${tmp.path}/lib/x.dart')
      ..createSync(recursive: true)
      ..writeAsStringSync(
        "const t = 'Join a Comeeti and grow your savings';\n",
      );
    File('${tmp.path}/assets/images/jazzcash.png').createSync(recursive: true);
    File('${tmp.path}/pubspec.yaml').writeAsStringSync(
      'dependencies:\n  get: ^4.6.6\n  geolocator: ^14.0.0\n',
    );
    File('${tmp.path}/android/app/src/main/AndroidManifest.xml')
      ..createSync(recursive: true)
      ..writeAsStringSync(
        '<uses-permission android:name="ACCESS_FINE_LOCATION"/>',
      );

    File('${tmp.path}/lib/keys.dart').writeAsStringSync(
      "const k = String.fromEnvironment('SUPABASE_SERVICE_ROLE_KEY');\n"
      "const s = 'sb_secret_abc';\n",
    );

    final found = findViolations(tmp).join('\n');
    expect(found, contains('lib/keys.dart:1: privileged key'));
    expect(found, contains('lib/keys.dart:2: privileged key'));
    expect(found, contains('"Comeeti"'));
    expect(found, contains('"savings"'));
    expect(found, contains('jazzcash'));
    expect(found, contains('"get"'));
    expect(found, contains('"geolocator"'));
    expect(found, contains('ACCESS_FINE_LOCATION'));
  });

  test('the package name and app title are allowed', () {
    expect(
      forbiddenWords.hasMatch("import 'package:comeeti_online/app.dart';"),
      isFalse,
    );
    expect(forbiddenWords.hasMatch('"appTitle": "ComeetiOnline"'), isFalse);
  });
}
