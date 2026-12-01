/// This build's version (must match `version:` in pubspec.yaml; a test
/// checks). Compared with app_config.min_app_version to require updates.
const appVersion = '1.2.0';

/// True when [version] is older than [minimum] ("1.2.0" style).
bool isOlderVersion(String version, String minimum) {
  List<int> parts(String v) =>
      v.split('.').map((p) => int.tryParse(p) ?? 0).toList()
        ..addAll(const [0, 0, 0]);
  final a = parts(version);
  final b = parts(minimum);
  for (var i = 0; i < 3; i++) {
    if (a[i] != b[i]) return a[i] < b[i];
  }
  return false;
}
