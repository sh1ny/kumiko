import 'dart:io';

import 'package:desktop/src/theme/kumiko_theme.dart';
import 'package:desktop/src/theme/windows_caption.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/windows_test_window.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'The Windows runner applies the selected dark and light caption projections',
    (tester) async {
      final window = ownedTopLevelWindows(pid).entries
          .singleWhere((entry) => entry.value == runnerWindowClass)
          .key;
      final log = <String>[];
      await configureWindowsCaption(latticeTheme, log: log.add);
      await tester.pumpWidget(
        MaterialApp(
          theme: latticeMaterialTheme,
          home: const Scaffold(body: Text('Caption probe')),
        ),
      );
      expect(log, isEmpty);
      expect(await _immersiveMode(window), isTrue);

      final light = latticeTheme.copyWith(brightness: Brightness.light);
      await configureWindowsCaption(light, log: log.add);
      expect(log, isEmpty);
      expect(await _immersiveMode(window), isFalse);
    },
    skip: !Platform.isWindows,
    timeout: const Timeout(Duration(minutes: 5)),
  );
}

// Read from DWM independently of the Flutter channel. Windows does not
// expose the two explicit colour attributes through this readback API.
Future<bool> _immersiveMode(int window) async {
  final result = await Process.run(
    'powershell.exe',
    [
      '-NoProfile',
      '-NonInteractive',
      '-Command',
      r'''
$ErrorActionPreference = 'Stop'
Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class CaptionProbe {
  [DllImport("dwmapi.dll", ExactSpelling = true)]
  public static extern int DwmGetWindowAttribute(IntPtr hwnd, int attribute, out int value, int size);
}
'@
$hwnd = [IntPtr]([Int64]$env:KUMIKO_CAPTION_TEST_HWND)
$immersive = 0
$status = [CaptionProbe]::DwmGetWindowAttribute($hwnd, 20, [ref]$immersive, 4)
if ($status -ne 0) { throw ('DwmGetWindowAttribute: 0x{0:X8}' -f $status) }
$immersive
''',
    ],
    environment: {'KUMIKO_CAPTION_TEST_HWND': '$window'},
  );
  expect(result.exitCode, 0, reason: '${result.stderr}');
  final value = int.parse((result.stdout as String).trim());
  return value != 0;
}
