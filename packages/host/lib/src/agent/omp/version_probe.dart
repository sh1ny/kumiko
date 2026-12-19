import '../native_version_probe.dart';

const _minimumVersion = (18, 20, 1);
// Qualified independently of the desktop walk; see docs/qualification/omp-rpc.md.
const _settingsMinimum = (19, 8, 4);

String _display((int, int, int) v) => '${v.$1}.${v.$2}.${v.$3}';
final _versionLine = RegExp(
  r'^omp/((0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)(?:-([0-9A-Za-z-]+(?:\.[0-9A-Za-z-]+)*))?)(?:\r?\n)?$',
);

final class OmpSettingsVersionException implements Exception {
  const OmpSettingsVersionException(this.version);
  final String version;
  String get minimum => _display(_settingsMinimum);
  String get message =>
      'OMP version $version is below the settings minimum $minimum.';
}

/// Parse one native version line. A prerelease does not meet its stable minimum.
String parseOmpVersion(String output, {bool requireSettings = false}) {
  const invalid = NativeVersionProbeException('invalid native OMP version');
  final match = _versionLine.firstMatch(output);
  if (match == null || match.end != output.length) throw invalid;
  final major = int.tryParse(match.group(2)!);
  final minor = int.tryParse(match.group(3)!);
  final patch = int.tryParse(match.group(4)!);
  if (major == null || minor == null || patch == null) throw invalid;
  final version = match.group(1)!;
  bool earlierThan((int, int, int) minimum) {
    final (a, b, c) = minimum;
    if (major != a) return major < a;
    if (minor != b) return minor < b;
    if (patch != c) return patch < c;
    return match.group(5) != null;
  }

  if (earlierThan(_minimumVersion)) {
    throw NativeVersionProbeException(
      'OMP version $version is below the minimum ${_display(_minimumVersion)}',
    );
  }
  if (requireSettings && earlierThan(_settingsMinimum)) {
    throw OmpSettingsVersionException(version);
  }
  return version;
}

/// OMP's version probe needs resolution and profile directories, not keys.
Map<String, String> ompProbeEnvironment(Map<String, String> source) => {
  for (final key in const [
    'SystemRoot',
    'WINDIR',
    'PATH',
    'PATHEXT',
    'TEMP',
    'TMP',
    'HOME',
    'USERPROFILE',
    'LOCALAPPDATA',
  ])
    if (source[key] case final String value) key: value,
};
