import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';

import 'package:ffi/ffi.dart';

final _user32 = DynamicLibrary.open('user32.dll');
final _kernel32 = DynamicLibrary.open('kernel32.dll');

final _findWindowEx = _user32
    .lookupFunction<
      IntPtr Function(IntPtr, IntPtr, Pointer<Utf16>, Pointer<Utf16>),
      int Function(int, int, Pointer<Utf16>, Pointer<Utf16>)
    >('FindWindowExW');
final _windowPid = _user32
    .lookupFunction<
      Uint32 Function(IntPtr, Pointer<Uint32>),
      int Function(int, Pointer<Uint32>)
    >('GetWindowThreadProcessId');
final _className = _user32
    .lookupFunction<
      Int32 Function(IntPtr, Pointer<Utf16>, Int32),
      int Function(int, Pointer<Utf16>, int)
    >('GetClassNameW');
final _getParent = _user32
    .lookupFunction<IntPtr Function(IntPtr), int Function(int)>('GetParent');
final _activePopup = _user32
    .lookupFunction<IntPtr Function(IntPtr), int Function(int)>(
      'GetLastActivePopup',
    );
final _createWindow = _user32
    .lookupFunction<
      IntPtr Function(
        Uint32,
        Pointer<Utf16>,
        Pointer<Utf16>,
        Uint32,
        Int32,
        Int32,
        Int32,
        Int32,
        IntPtr,
        IntPtr,
        IntPtr,
        Pointer<Void>,
      ),
      int Function(
        int,
        Pointer<Utf16>,
        Pointer<Utf16>,
        int,
        int,
        int,
        int,
        int,
        int,
        int,
        int,
        Pointer<Void>,
      )
    >('CreateWindowExW');
final _isWindow = _user32
    .lookupFunction<Int32 Function(IntPtr), int Function(int)>('IsWindow');
final _postMessage = _user32
    .lookupFunction<
      Int32 Function(IntPtr, Uint32, UintPtr, IntPtr),
      int Function(int, int, int, int)
    >('PostMessageW');
final _openProcess = _kernel32
    .lookupFunction<
      IntPtr Function(Uint32, Int32, Uint32),
      int Function(int, int, int)
    >('OpenProcess');
final _wait = _kernel32
    .lookupFunction<Uint32 Function(IntPtr, Uint32), int Function(int, int)>(
      'WaitForSingleObject',
    );
final _closeHandle = _kernel32
    .lookupFunction<Int32 Function(IntPtr), int Function(int)>('CloseHandle');

const runnerWindowClass = 'FLUTTER_RUNNER_WIN32_WINDOW';

Map<int, String> ownedTopLevelWindows(int pid) => using((arena) {
  final windows = <int, String>{};
  final owner = arena<Uint32>();
  final buffer = arena<Uint16>(256).cast<Utf16>();
  var window = _findWindowEx(0, 0, nullptr, nullptr);
  while (window != 0) {
    if (_getParent(window) == 0 &&
        _windowPid(window, owner) != 0 &&
        owner.value == pid) {
      final length = _className(window, buffer, 256);
      if (length > 0) windows[window] = buffer.toDartString(length: length);
    }
    window = _findWindowEx(0, window, nullptr, nullptr);
  }
  return windows;
});

bool windowExists(int window) => _isWindow(window) != 0;

final _isZoomed = _user32
    .lookupFunction<Int32 Function(IntPtr), int Function(int)>('IsZoomed');
bool windowMaximized(int window) => _isZoomed(window) != 0;

final _isIconic = _user32
    .lookupFunction<Int32 Function(IntPtr), int Function(int)>('IsIconic');
bool windowMinimized(int window) => _isIconic(window) != 0;

void postWindowRestore(int window) {
  const wmSysCommand = 0x0112;
  const scRestore = 0xf120;
  if (_postMessage(window, wmSysCommand, scRestore, 0) == 0) {
    throw StateError('Cannot post native window restore');
  }
}

/// Queries actual parent and child hit results at DPI-scaled caption points.
Future<String> captionHits(int window) => _captionMeasure(window, 'Read');
Future<String> windowOuterBounds(int window) =>
    _captionMeasure(window, 'Bounds');
Future<String> settingsClientEdges(int window) =>
    _captionMeasure(window, 'ClientEdges');
Future<String> settingsPluginSizeKind(int window) =>
    _captionMeasure(window, 'PluginSizeKind');
Future<String> doubleClickCaption(int window) =>
    _captionMeasure(window, 'DoubleClick');
Future<String> resizeCaptionWindow(int window, int width, int height) =>
    _captionMeasure(window, 'Resize', ', $width, $height');

Future<String> _captionMeasure(
  int window,
  String operation, [
  String args = '',
]) async {
  final script = _captionHitScript
      .replaceFirst('@OPERATION@', operation)
      .replaceFirst('@WINDOW@', '$window$args');
  final measured = await Process.run('powershell.exe', [
    '-NoProfile',
    '-EncodedCommand',
    base64Encode([
      for (final unit in script.codeUnits) ...[unit & 255, unit >> 8],
    ]),
  ]);
  if (measured.exitCode != 0) {
    throw StateError('Cannot measure Windows caption hits: ${measured.stderr}');
  }
  return (measured.stdout as String).trim();
}

const _captionHitScript = r'''
$ErrorActionPreference = 'Stop'
Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class CaptionHit {
  [StructLayout(LayoutKind.Sequential)] public struct Point { public int x,y; }
  [StructLayout(LayoutKind.Sequential)] public struct Rect { public int l,t,r,b; }
  [DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr w, out Rect r);
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr w, out Rect r);
  [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr w, IntPtr z, int x, int y, int width, int height, uint flags);
  [DllImport("user32.dll")] public static extern bool ClientToScreen(IntPtr w, ref Point p);
  [DllImport("user32.dll")] public static extern IntPtr GetWindow(IntPtr w, uint command);
  [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern IntPtr GetProp(IntPtr w, string name);
  [DllImport("user32.dll")] public static extern uint GetDpiForWindow(IntPtr w);
  [DllImport("user32.dll")] public static extern IntPtr SetThreadDpiAwarenessContext(IntPtr context);
  [DllImport("user32.dll")] public static extern IntPtr SendMessage(IntPtr w, uint m, IntPtr wp, IntPtr lp);

  private static IntPtr DragPoint(IntPtr window) {
    SetThreadDpiAwarenessContext(new IntPtr(-4));
    var p = new Point();
    if (!ClientToScreen(window, ref p)) throw new InvalidOperationException();
    var dpi = GetDpiForWindow(window);
    return new IntPtr(((p.y + Scale(17, dpi)) << 16) | ((p.x + Scale(260, dpi)) & 0xffff));
  }
  public static string DoubleClick(IntPtr window) {
    SendMessage(window, 0xa3, new IntPtr(2), DragPoint(window));
    return Bounds(window);
  }
  public static string Read(IntPtr parent) {
    SetThreadDpiAwarenessContext(new IntPtr(-4));
    var child = GetWindow(parent, 5);
    var origin = new Point();
    Rect area;
    if (child == IntPtr.Zero || !ClientToScreen(parent, ref origin) ||
        !GetClientRect(parent, out area)) throw new InvalidOperationException();
    var dpi = GetDpiForWindow(parent);
    var points = new[] { Scale(22, dpi), Scale(260, dpi),
                         area.r - Scale(120, dpi), area.r - Scale(72, dpi),
                         area.r - Scale(24, dpi) };
    var y = origin.y + Scale(17, dpi);
    var hits = new string[points.Length];
    for (int i = 0; i < points.Length; i++) {
      var lp = new IntPtr((y << 16) | ((origin.x + points[i]) & 0xffff));
      hits[i] = SendMessage(parent, 0x84, IntPtr.Zero, lp).ToInt64() + ":" +
                SendMessage(child, 0x84, IntPtr.Zero, lp).ToInt64();
    }
    return String.Join(",", hits);
  }
  public static string Bounds(IntPtr window) {
    SetThreadDpiAwarenessContext(new IntPtr(-4));
    Rect area;
    if (!GetWindowRect(window, out area)) throw new InvalidOperationException();
    return area.l + "," + area.t + "," + (area.r - area.l) + "," + (area.b - area.t);
  }
  public static string ClientEdges(IntPtr window) {
    SetThreadDpiAwarenessContext(new IntPtr(-4));
    var origin = new Point();
    Rect area, outer;
    if (!ClientToScreen(window, ref origin) || !GetClientRect(window, out area) ||
        !GetWindowRect(window, out outer)) throw new InvalidOperationException();
    var covers = origin.x == outer.l && origin.y == outer.t &&
                 origin.x + area.r == outer.r && origin.y + area.b == outer.b;
    var x = (outer.l + outer.r) / 2;
    var y = (outer.t + outer.b) / 2;
    var hits = new long[] { Hit(window, outer.l + 1, y), Hit(window, outer.r - 2, y),
                           Hit(window, x, outer.b - 2), Hit(window, outer.r - 2, outer.b - 2) };
    return covers + ":" + String.Join(",", hits);
  }
  private static long Hit(IntPtr window, int x, int y) {
    return SendMessage(window, 0x84, IntPtr.Zero,
                       new IntPtr((y << 16) | (x & 0xffff))).ToInt64();
  }
  public static string PluginSizeKind(IntPtr window) {
    return (GetProp(window, "Kumiko.Test.SettingsSizeKind").ToInt64() - 1).ToString();
  }
  public static string Resize(IntPtr window, int width, int height) {
    SetThreadDpiAwarenessContext(new IntPtr(-4));
    if (!SetWindowPos(window, IntPtr.Zero, 0, 0, width, height, 0x16))
      throw new InvalidOperationException();
    return Bounds(window);
  }
  private static int Scale(int value, uint dpi) { return (int)((value * dpi + 48) / 96); }
}
'@
[CaptionHit]::@OPERATION@([IntPtr]@WINDOW@)
''';

String windowTitle(int window) => using((arena) {
  final buffer = arena<Uint16>(256).cast<Utf16>();
  final read = _user32
      .lookupFunction<
        Int32 Function(IntPtr, Pointer<Utf16>, Int32),
        int Function(int, Pointer<Utf16>, int)
      >('GetWindowTextW');
  return buffer.toDartString(length: read(window, buffer, 256));
});

void postTitleBarClose(int window) {
  const wmSysCommand = 0x0112;
  const scClose = 0xf060;
  if (_postMessage(window, wmSysCommand, scClose, 0) == 0) {
    throw StateError('Could not post the system Close command');
  }
}

void postWindowClose(int window) {
  if (_postMessage(window, 0x0010, 0, 0) == 0) {
    throw StateError('Could not post WM_CLOSE');
  }
}

int? nativeFolderPicker(int owner) {
  final dialog = _activePopup(owner);
  if (dialog == owner || _getParent(dialog) != owner) return null;
  return using((arena) {
    final buffer = arena<Uint16>(256).cast<Utf16>();
    final length = _className(dialog, buffer, 256);
    return length > 0 && buffer.toDartString(length: length) == '#32770'
        ? dialog
        : null;
  });
}

void cancelNativeFolderPicker(int dialog) {
  const wmCommand = 0x0111;
  const idCancel = 2;
  if (_postMessage(dialog, wmCommand, idCancel, 0) == 0) {
    throw StateError('Could not cancel the test-owned folder picker');
  }
}

void createAuxiliaryWindow() => using((arena) {
  final window = _createWindow(
    0,
    'STATIC'.toNativeUtf16(allocator: arena),
    nullptr,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    nullptr,
  );
  if (window == 0) {
    throw StateError('Could not create the test auxiliary window');
  }
  // This hidden, unowned window is retained until the fixture process exits.
});

int openProcessForExit(int pid) {
  const synchronize = 0x00100000;
  final handle = _openProcess(synchronize, 0, pid);
  if (handle == 0) throw StateError('Could not retain the test host handle');
  return handle;
}

Future<void> waitForProcessExit(int handle) => Isolate.run(() {
  const infinite = 0xffffffff;
  if (_wait(handle, infinite) != 0) {
    throw StateError('Test host process wait failed');
  }
});

void closeProcessHandle(int handle) => _closeHandle(handle);
