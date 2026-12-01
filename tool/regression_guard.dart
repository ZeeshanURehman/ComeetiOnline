// Fails if any removed committee, savings, payment or map feature comes back.
//
// Run: dart run tool/regression_guard.dart
// CI runs this on every push (see .github/workflows/ci.yml).
import 'dart:io';

/// Words that must not appear in app source, strings or asset names.
/// "comeeti" alone (as a product word) is banned; the package name
/// `comeeti_online` and the app title "ComeetiOnline" are not matched.
final forbiddenWords = RegExp(
  r'\b(committees?|comm?ee?t(?:i|ie|ee)s?|savings?|invest(?:ment|ments|ed|or|ors|ing)?|'
  r'profits?|wallets?|cash|balance|payments?|easypaisa|jazzcash|'
  r'lucky draw|prize draw|random draw)\b',
  caseSensitive: false,
);

/// Privileged credentials that must never be in the app (proposal section
/// 10): service-role or secret keys, or any hardcoded JWT.
final forbiddenSecrets = RegExp(
  r'service_role|sb_secret_|eyJ[A-Za-z0-9_-]{20,}\.[A-Za-z0-9_-]{20,}',
  caseSensitive: false,
);

/// Packages removed in Phases 0 and 1.
const forbiddenPackages = [
  'get',
  'provider',
  'flutter_screenutil',
  'google_maps_flutter',
  'geolocator',
  'permission_handler',
  'fl_chart',
  'marquee',
  'flutter_portal',
  'change_app_package_name',
  'dropdown_button2',
];

/// Text that must not return to the platform configuration.
const forbiddenPlatformText = {
  'android/app/src/main/AndroidManifest.xml': [
    'com.google.android.geo.API_KEY',
    'ACCESS_FINE_LOCATION',
    'ACCESS_COARSE_LOCATION',
    'ACCESS_BACKGROUND_LOCATION',
  ],
  'ios/Runner/Info.plist': [
    'NSLocationWhenInUseUsageDescription',
    'NSLocationAlwaysUsageDescription',
    'NSLocationAlwaysAndWhenInUseUsageDescription',
  ],
};

/// Returns one line per violation found under [root] (the project folder).
List<String> findViolations(Directory root) {
  final violations = <String>[];
  String rel(FileSystemEntity e) =>
      e.path.substring(root.path.length + 1).replaceAll(r'\', '/');

  // 1. Source and strings.
  final lib = Directory('${root.path}/lib');
  if (lib.existsSync()) {
    for (final file in lib.listSync(recursive: true).whereType<File>()) {
      if (!file.path.endsWith('.dart') && !file.path.endsWith('.arb')) continue;
      final lines = file.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        for (final match in forbiddenWords.allMatches(lines[i])) {
          violations.add('${rel(file)}:${i + 1}: forbidden word "${match[0]}"');
        }
        if (forbiddenSecrets.hasMatch(lines[i])) {
          violations.add(
            '${rel(file)}:${i + 1}: privileged key or token in app code',
          );
        }
      }
    }
  }

  // 2. Asset file names.
  final assets = Directory('${root.path}/assets');
  if (assets.existsSync()) {
    for (final file in assets.listSync(recursive: true).whereType<File>()) {
      final name = file.uri.pathSegments.last;
      final match = forbiddenWords.firstMatch(
        name.replaceAll(RegExp(r'[_\-.]'), ' '),
      );
      if (match != null) {
        violations.add('${rel(file)}: forbidden asset name "${match[0]}"');
      }
    }
  }

  // 3. Dependencies.
  final pubspec = File('${root.path}/pubspec.yaml');
  if (pubspec.existsSync()) {
    final text = pubspec.readAsStringSync();
    for (final pkg in forbiddenPackages) {
      if (RegExp('^\\s+$pkg:', multiLine: true).hasMatch(text)) {
        violations.add('pubspec.yaml: removed package "$pkg" is back');
      }
    }
  }

  // 4. Platform configuration.
  forbiddenPlatformText.forEach((path, needles) {
    final file = File('${root.path}/$path');
    if (!file.existsSync()) return;
    final text = file.readAsStringSync();
    for (final needle in needles) {
      if (text.contains(needle)) violations.add('$path: "$needle" is back');
    }
  });

  return violations;
}

void main() {
  final violations = findViolations(Directory.current);
  if (violations.isEmpty) {
    stdout.writeln('Regression guard: no removed features found.');
    return;
  }
  stderr.writeln('Regression guard failed (${violations.length}):');
  for (final v in violations) {
    stderr.writeln('  $v');
  }
  exitCode = 1;
}
