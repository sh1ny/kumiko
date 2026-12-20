import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:host_protocol/host_protocol.dart';
import 'package:path/path.dart' as p;

import 'agent/codex/windows_find_data.dart';
import 'agent/native_version_probe.dart';
import 'unit_manager.dart';

const _directory = 0x10;
const _reparse = 0x400;
final _unitName = RegExp(r'^u[0-9]+-[0-9a-f]{16}$');

bool _realDirectory(String path) {
  final data = windowsFindData(path);
  return data != null &&
      data.attributes & (_directory | _reparse) == _directory;
}

/// Windows-only private temp namespace, owned by a locked host profile.
final class CodexPrivateTemp {
  CodexPrivateTemp(this._units, this._profile);

  final UnitManager _units;
  final Directory _profile;
  final _owned = <String>{};
  final _pending = Queue<String>();
  Future<String?>? _checking;
  String? _namespace;
  Future<void>? _draining;
  Future<void>? _startupSweep;

  // Existence is only a wake-up hint: it never authorizes or locates cleanup.
  // Persist it before a unit can create its folder, so profiles that have
  // never used private TEMP do not start an ACL helper at startup.
  File get _sweepMarker => File(p.join(_profile.path, 'codex-temp-used'));

  Future<void> prepare() async {
    if (_namespace != null) return;
    await _inspect(create: true);
    // A concurrent startup check may have found that there is no root yet.
    if (_namespace == null) await _inspect(create: true);
    if (_namespace == null) throw _unavailable();
  }

  Future<String?> _inspect({required bool create}) async {
    final pending = _checking;
    if (pending != null) return pending;
    final future = _check(create: create);
    _checking = future;
    try {
      return _namespace = await future;
    } finally {
      _checking = null;
    }
  }

  Future<String?> _check({required bool create}) async {
    final canonical = _profile.resolveSymbolicLinksSync();
    final namespace = sha256
        .convert(utf8.encode(canonical))
        .toString()
        .substring(0, 32);
    final system = Platform.environment['SystemRoot'];
    if (system == null ||
        !RegExp(r'^[A-Za-z]:\\').hasMatch(system) ||
        p.normalize(system) != system ||
        !_realDirectory(system)) {
      throw _unavailable();
    }
    final system32 = p.join(system, 'System32');
    final powershell = p.join(system32, 'WindowsPowerShell');
    final bin = p.join(powershell, 'v1.0');
    final exe = p.join(bin, 'powershell.exe');
    final data = windowsFindData(exe);
    if (!_realDirectory(system32) ||
        !_realDirectory(powershell) ||
        !_realDirectory(bin) ||
        data == null ||
        data.attributes & (_directory | _reparse) != 0) {
      throw _unavailable();
    }
    try {
      final verified = await probeNativeVersion<String?>(
        _units,
        _profile,
        [
          exe,
          '-NoProfile',
          '-NonInteractive',
          '-EncodedCommand',
          base64Encode(
            Uint8List.view(Uint16List.fromList(_script.codeUnits).buffer),
          ),
        ],
        _units.options,
        runtimeName: 'Codex private TEMP ACL',
        exitDeadline: _units.options.codexTempAclExitDeadline,
        environment: {
          'SystemRoot': system,
          'KUMIKO_TEMP_PROFILE': canonical,
          'KUMIKO_TEMP_NAMESPACE': namespace,
          if (create) 'KUMIKO_TEMP_CREATE': '1',
          if (_units.options.codexTempBaseForTesting case final String base)
            'KUMIKO_TEMP_TEST_BASE': base
          else if (_units.options.disableCodexTempSweepForTesting)
            'KUMIKO_TEMP_TEST_BASE': canonical,
        },
        parse: (text) {
          final reply = jsonDecode(text) as Map<String, Object?>;
          if (reply['error'] case final String error) throw _unavailable(error);
          final path = reply['path'] as String?;
          if (path == null && !create) return null;
          if (path == null ||
              !p.isAbsolute(path) ||
              p.basename(path) != namespace ||
              !_realDirectory(p.dirname(path)) ||
              !_realDirectory(path)) {
            throw _unavailable();
          }
          return path;
        },
      );
      if (create && verified != null) _sweepMarker.createSync();
      return verified;
    } on NativeVersionProbeException catch (error) {
      throw _unavailable(error.message);
    } on FileSystemException catch (error) {
      throw _unavailable(
        'Cannot record the cleanup marker (${error.osError?.errorCode ?? 'unknown'}).',
      );
    }
  }

  RpcException _unavailable([String? detail]) => RpcException(
    ErrorCode.targetUnavailable,
    'Cannot verify the Windows Codex private TEMP directory.${detail == null ? '' : ' $detail'}',
  );

  Map<String, String> create(String id, Map<String, String> environment) {
    final namespace = _namespace;
    if (namespace == null ||
        !_realDirectory(p.dirname(namespace)) ||
        !_realDirectory(namespace)) {
      throw _unavailable();
    }
    final path = p.join(namespace, id);
    _units.options.codexTempFaultForTesting?.call(path, id, created: false);
    if (FileSystemEntity.typeSync(path, followLinks: false) !=
        FileSystemEntityType.notFound) {
      throw _unavailable('The unit folder already exists: $path');
    }
    try {
      Directory(path).createSync();
    } on FileSystemException catch (error) {
      throw _unavailable(
        'Cannot create $path (OS error ${error.osError?.errorCode ?? 'unknown'}).',
      );
    }
    _owned.add(id);
    return {
      for (final entry in environment.entries)
        if (!const {'TEMP', 'TMP'}.contains(entry.key.toUpperCase()))
          entry.key: entry.value,
      'TEMP': path,
      'TMP': path,
    };
  }

  void rowRemoved(String id) {
    if (!_owned.remove(id)) return;
    _pending.add(id);
    unawaited(_drain());
  }

  void startSweep() {
    _startupSweep = _sweep();
  }

  /// Test-host barrier for the real startup scan and committed removals.
  Future<void> waitForSettled() async {
    await _startupSweep;
    await _draining;
  }

  Future<void> _sweep() async {
    try {
      if (!_sweepMarker.existsSync()) return;
      final namespace = _namespace ?? await _inspect(create: false);
      if (namespace == null || _units.shuttingDown) return;
      final names = await Isolate.run(() => _listUnitNames(namespace));
      if (_units.shuttingDown) return;
      _pending.addAll(names);
      await _drain();
    } on Object catch (error) {
      _logFailure(null, error);
    }
  }

  Future<void> _drain() {
    if (_draining case final active?) return active;
    final done = Completer<void>();
    _draining = done.future;
    done.complete(_drainQueued());
    return done.future;
  }

  Future<void> _drainQueued() async {
    try {
      final namespace = _namespace!;
      while (_pending.isNotEmpty && !_units.shuttingDown) {
        final id = _pending.removeFirst();
        try {
          if (_units.ledger.unit(id) != null) continue;
          await Isolate.run(() => _removeUnit(namespace, id));
        } on Object catch (error) {
          _logFailure(id, error);
        }
      }
    } finally {
      _draining = null;
    }
  }

  void _logFailure(String? id, Object error) => _units.log.event(
    'codex-temp-cleanup-failed',
    ids: {'unit': ?id},
    // Paths can contain profile data; failure class and OS code suffice.
    code: error is FileSystemException
        ? 'filesystem error ${error.osError?.errorCode ?? 'unknown'}'
        : '${error.runtimeType}',
  );
}

List<String> _listUnitNames(String namespace) {
  _checkRoots(namespace);
  return [
    for (final entry in Directory(namespace).listSync(followLinks: false))
      if (p.basename(entry.path) case final name when _unitName.hasMatch(name))
        name,
  ];
}

void _checkRoots(String namespace) {
  if (!_realDirectory(p.dirname(namespace)) || !_realDirectory(namespace)) {
    throw FileSystemException(
      'Codex temp ancestors no longer verified',
      namespace,
    );
  }
}

void _removeUnit(String namespace, String id) {
  _checkRoots(namespace);
  _removeEntry(p.join(namespace, id));
}

void _removeEntry(String path) {
  final data = windowsFindData(path);
  if (data == null) {
    if (FileSystemEntity.typeSync(path, followLinks: false) ==
        FileSystemEntityType.notFound) {
      return;
    }
    throw FileSystemException('Cannot inspect temp entry', path);
  }
  if (data.attributes & _reparse != 0) {
    Link(path).deleteSync();
  } else if (data.attributes & _directory != 0) {
    final directory = Directory(path);
    for (final entry in directory.listSync(followLinks: false)) {
      _removeEntry(entry.path);
    }
    directory.deleteSync();
  } else {
    File(path).deleteSync();
  }
}

const _script = r'''
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [Text.UTF8Encoding]::new($false)
$path = $null
try {
  $sid = [Security.Principal.WindowsIdentity]::GetCurrent().User
  $acl = [Security.AccessControl.DirectorySecurity]::new()
  $acl.SetOwner($sid)
  $acl.SetAccessRuleProtection($true, $false)
  $inherit = [Security.AccessControl.InheritanceFlags]'ContainerInherit,ObjectInherit'
  $full = [Security.AccessControl.FileSystemRights]::FullControl
  $acl.AddAccessRule([Security.AccessControl.FileSystemAccessRule]::new($sid, $full, $inherit, 'None', 'Allow'))
  $base = [Environment]::GetFolderPath('LocalApplicationData')
  if ($env:KUMIKO_TEMP_TEST_BASE) { $base = $env:KUMIKO_TEMP_TEST_BASE }
  if (-not [IO.Path]::IsPathRooted($base) -or -not [IO.Directory]::Exists($base)) { throw 'Local AppData unavailable' }
  $root = [IO.Path]::Combine($base, 'Kumiko-codex-temp')
  function Inspect([string] $dir) {
    $script:path = $dir
    try { $attrs = [IO.File]::GetAttributes($dir) }
    catch [IO.FileNotFoundException], [IO.DirectoryNotFoundException] {
      if (-not $env:KUMIKO_TEMP_CREATE) { return $false }
      [IO.Directory]::CreateDirectory($dir, $acl) | Out-Null
      $attrs = [IO.File]::GetAttributes($dir)
    }
    if (($attrs -band [IO.FileAttributes]::ReparsePoint) -or -not ($attrs -band [IO.FileAttributes]::Directory)) { throw 'Not a real directory' }
    $actual = [IO.Directory]::GetAccessControl($dir)
    if ($actual.GetOwner([Security.Principal.SecurityIdentifier]) -ne $sid -or -not $actual.AreAccessRulesProtected) { throw 'Wrong owner or unprotected DACL' }
    $rules = $actual.GetAccessRules($true, $true, [Security.Principal.SecurityIdentifier])
    if ($rules.Count -ne 1 -or $rules[0].IdentityReference -ne $sid -or $rules[0].AccessControlType -ne 'Allow' -or $rules[0].InheritanceFlags -ne $inherit -or $rules[0].PropagationFlags -ne 'None' -or $rules[0].FileSystemRights -ne $full) { throw 'Wrong access rule' }
    return $true
  }
  $namespace = [IO.Path]::Combine($root, $env:KUMIKO_TEMP_NAMESPACE)
  if (-not (Inspect $root) -or -not (Inspect $namespace)) { [Console]::WriteLine('{}'); exit 0 }
  $marker = [IO.Path]::Combine($namespace, 'profile')
  $path = $marker
  try { $attrs = [IO.File]::GetAttributes($marker) }
  catch [IO.FileNotFoundException] {
    if (-not $env:KUMIKO_TEMP_CREATE) { throw 'Missing profile marker' }
    $writer = [IO.StreamWriter]::new([IO.File]::Open($marker,'CreateNew','Write','None'))
    try { $writer.Write($env:KUMIKO_TEMP_PROFILE) } finally { $writer.Dispose() }
    $attrs = [IO.File]::GetAttributes($marker)
  }
  if (($attrs -band ([IO.FileAttributes]::ReparsePoint -bor [IO.FileAttributes]::Directory)) -or ([IO.FileInfo]::new($marker).Length -gt 131072) -or [IO.File]::ReadAllText($marker) -cne $env:KUMIKO_TEMP_PROFILE) { throw 'Wrong profile marker' }
  [Console]::WriteLine((@{ path = $namespace } | ConvertTo-Json -Compress))
} catch {
  $message = 'Private temp verification failed: ' + $path
  [Console]::WriteLine((@{ error = $message } | ConvertTo-Json -Compress))
}
''';
