import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';
import 'package:path/path.dart' as p;
import 'package:process_containment/process_containment.dart';

import 'profiles/shell_detector.dart' show pathDirectories;

final class GitReadFailure implements Exception {
  const GitReadFailure(this.reason, {this.gitExitCode});
  final String reason;
  final int? gitExitCode;

  @override
  String toString() => reason;
}

final _driveType = DynamicLibrary.open('kernel32.dll')
    .lookupFunction<
      Uint32 Function(Pointer<Utf16>),
      int Function(Pointer<Utf16>)
    >('GetDriveTypeW');
final _drivePath = RegExp(r'^[A-Za-z]:[\\/]');

// Never send a Git-supplied UNC or device name to the filesystem resolver.
// A drive letter alone is insufficient: it can map to a network share.
String checkedGitPath(String value) {
  if (value.contains('\x00') || !p.isAbsolute(value)) {
    throw const GitReadFailure('Unsupported or malformed Git path.');
  }
  if (Platform.isWindows) {
    const unsafe = GitReadFailure('Git returned a non-local Windows path.');
    if (!_drivePath.hasMatch(value)) throw unsafe;
    final root = '${value[0]}:\\'.toNativeUtf16();
    try {
      // Removable, fixed, optical and RAM drives only.
      final type = _driveType(root);
      if (type != 2 && type != 3 && type != 5 && type != 6) throw unsafe;
    } finally {
      malloc.free(root);
    }
  }
  return p.normalize(value);
}

/// The host chooses the executable, globals and complete child environment.
/// Creation uses these same settings, but not a reader slot or its deadline.
final class GitInstallation {
  GitInstallation._(this.executable, this.environment, this._shim);

  final String _shim;
  final String executable;
  final Map<String, String> environment;
  late final List<String> options = List.unmodifiable([
    '--no-pager',
    '--no-optional-locks',
    '-c', 'core.fsmonitor=false',
    // No directory can be a child of the executable file.
    '-c', 'core.hooksPath=${p.join(executable, 'hooks')}',
  ]);

  Future<ContainedUnit> _spawn(
    String id,
    String path,
    List<String> args,
  ) async => Platform.isWindows
      ? spawnWindowsUnit(
          executable: executable,
          args: [...options, ...args],
          containmentId: id,
          workingDirectory: path,
          environment: environment,
          inheritParentEnvironment: false,
          pipes: true,
        )
      : await spawnPosixUnit(
          shimExecutable: _shim,
          argv: [executable, ...options, ...args],
          containmentId: id,
          workingDirectory: path,
          environment: environment,
          inheritParentEnvironment: false,
          pipes: true,
        );

  ContainedUnit? _writer;
  Completer<void>? _writeDone;
  bool _stopping = false;
  Future<TerminationResult>? _termination;

  Future<void> _stopWrite() async {
    _stopping = true;
    final unit = _writer;
    if (unit != null) _termination ??= unit.terminate();
    await _writeDone?.future;
  }

  // Unlike reads, the lifetime of a write cannot end at a reply deadline.
  Future<void> addWorktree(
    String source,
    String branch,
    String destination,
    String checkedCommit,
  ) async {
    if (_stopping) throw const GitReadFailure('Host is shutting down.');
    final done = _writeDone = Completer<void>();
    try {
      final unit = _writer = await _spawn('git-write-$pid', source, [
        '-c',
        'submodule.recurse=false',
        'worktree',
        'add',
        '-b',
        branch,
        '--',
        destination,
        checkedCommit,
      ]);
      // Shutdown may have started while the native spawn was in flight.
      if (_stopping) _termination ??= unit.terminate();
      final pipes = unit.pipes!;
      final tail = _DiagnosticTail();
      try {
        await Future.wait<void>([
          pipes.stdin.close(),
          pipes.stdout.drain<void>(),
          pipes.stderr.forEach(tail.add),
          unit.exitCode.then<void>((_) {}),
        ]);
        final status = await unit.exitCode;
        if (status != 0) {
          throw GitReadFailure(
            'Git worktree add failed ($status): ${tail.text}',
            gitExitCode: status > 0 && status <= 255 ? status : null,
          );
        }
      } finally {
        _writer = null;
        await _termination;
        if (unit is WindowsUnit) unit.close();
        await pipes.close();
      }
    } finally {
      _writeDone = null;
      done.complete();
    }
  }
}

GitInstallation _locate(
  Map<String, String> env,
  bool differentOwner,
  String shim,
) {
  for (final directory in pathDirectories(env)) {
    if (!p.isAbsolute(directory)) continue;
    final path = p.join(directory, Platform.isWindows ? 'git.exe' : 'git');
    if (!File(path).existsSync() ||
        (!Platform.isWindows && !canExecutePath(path))) {
      continue;
    }
    return GitInstallation._(
      path,
      Map.unmodifiable({
        for (final key in const [
          'SystemRoot',
          'WINDIR',
          'USERPROFILE',
          'HOMEDRIVE',
          'HOMEPATH',
          'HOME',
          'XDG_CONFIG_HOME',
          'TMP',
          'TEMP',
          'TMPDIR',
        ])
          key: ?env[key],
        'LC_ALL': 'C',
        'GIT_TERMINAL_PROMPT': '0',
        'GIT_OPTIONAL_LOCKS': '0',
        'GIT_NO_LAZY_FETCH': '1',
        'GIT_ALLOW_PROTOCOL': '',
        if (differentOwner) ...{
          'GIT_TEST_ASSUME_DIFFERENT_OWNER': '1',
          'GIT_CONFIG_NOSYSTEM': '1',
        },
      }),
      shim,
    );
  }
  throw const GitReadFailure(
    'Git not found. Install Git on the host PATH and check again.',
  );
}

class _QueuedRead {
  _QueuedRead(this.savedId, this.start, this.replace);
  final String? savedId;
  final void Function() start;
  final void Function() replace;
}

/// One reader pool per host. A timed-out read can no longer publish, but keeps
/// its slot until the child and both pipe readers have actually finished.
final class GitReader {
  GitReader({
    Map<String, String>? environment,
    String? shimExecutable,
    this.timeout = const Duration(seconds: 5),
    this.assumeDifferentOwnerForTesting = false,
  }) : _environment = environment ?? Platform.environment,
       _shim = shimExecutable ?? Platform.resolvedExecutable;

  final Map<String, String> _environment;
  final String _shim;
  final Duration timeout;
  final bool assumeDifferentOwnerForTesting;
  final _queue = Queue<_QueuedRead>();
  int _running = 0;
  Completer<void>? _drained;

  Future<void> shutdown() {
    final drained = _drained ??= Completer<void>();
    while (_queue.isNotEmpty) {
      _queue.removeFirst().replace();
    }
    if (_running == 0 && !drained.isCompleted) drained.complete();
    final installed = _installed;
    if (installed == null) return drained.future;
    return Future.wait<void>([drained.future, installed._stopWrite()])
        .then((_) {});
  }

  GitInstallation? _installed;
  Future<GitInstallation>? _installation;

  Future<GitInstallation> installation() => _installation ??= _install();

  Future<GitInstallation> _install() async {
    final env = _environment;
    final differentOwner = assumeDifferentOwnerForTesting;
    final shim = _shim;
    try {
      final git = await Isolate.run(() => _locate(env, differentOwner, shim));
      if (_drained != null) await git._stopWrite();
      return _installed = git;
    } on GitReadFailure {
      _installation = null;
      rethrow;
    }
  }

  Future<T> read<T>(
    String path,
    Future<T> Function(GitRead) inspect, {
    String? savedId,
  }) {
    if (_drained != null) {
      return Future.error(const GitReadFailure('Host is shutting down.'));
    }
    final result = Completer<T>();
    Future<void> start() async {
      _running++;
      final read = GitRead._(path);
      final deadline = Timer(timeout, () {
        read._cancel();
        result.completeError(
          const GitReadFailure('Git check timed out. Check again.'),
        );
      });
      try {
        read._git = await installation();
        if (result.isCompleted) return;
        final value = await inspect(read);
        if (!result.isCompleted) result.complete(value);
      } on Object catch (error, stack) {
        if (!result.isCompleted) result.completeError(error, stack);
      } finally {
        deadline.cancel();
        _running--;
        if (_queue.isNotEmpty) _queue.removeFirst().start();
        if (_running == 0) _drained?.complete();
      }
    }

    if (_running < 4) {
      unawaited(start());
    } else {
      if (savedId != null) {
        _queue.removeWhere((pending) {
          if (pending.savedId != savedId) return false;
          pending.replace();
          return true;
        });
      }
      _queue.add(
        _QueuedRead(
          savedId,
          start,
          () => result.completeError(
            const GitReadFailure('A newer Git check replaced this one.'),
          ),
        ),
      );
    }
    return result.future;
  }
}

/// Only fixed read commands are exposed. A slot runs them serially, under one
/// deadline, outside the session ledger and its launch fault injection.
final class GitRead {
  GitRead._(this._path);
  final String _path;
  late final GitInstallation _git;
  static int _sequence = 0;
  ContainedUnit? _active;
  Future<TerminationResult>? _termination;
  bool _cancelled = false;
  int _bytes = 0;
  int get outputBytes => _bytes;

  void _cancel() {
    _cancelled = true;
    _termination ??= _active?.terminate();
  }

  void ensureActive() {
    if (_cancelled) throw const GitReadFailure('Git check timed out.');
  }

  /// A 128 exit is ambiguous (ownership, malformed metadata, no repository).
  /// Only the caller's independent absence check can turn it into plain.
  Future<String?> topLevel(Future<bool> Function() confirmAbsent) async {
    String? root;
    final failure = await _command(
      const ['rev-parse', '--show-toplevel'],
      (record) => root = checkedGitPath(record),
      allowDiscoveryFailure: true,
    );
    if (failure == null) return root ?? (throw _malformed);
    if (root != null || !await confirmAbsent()) throw failure;
    // Require a functioning Git and readable configuration even outside a repo.
    await _command(const [
      'config',
      '--default',
      '0',
      '--get',
      'core.repositoryformatversion',
    ], (_) {});
    return null;
  }

  Future<String> commonDirectory() => _pathResult(const [
    'rev-parse',
    '--path-format=absolute',
    '--git-common-dir',
  ]);

  Future<String> gitDirectory() =>
      _pathResult(const ['rev-parse', '--absolute-git-dir']);

  Future<String> configuredRoot(String common) =>
      _pathResult(['-C', common, 'rev-parse', '--show-toplevel']);

  Future<String> _pathResult(List<String> args) async {
    String? path;
    await _command(args, (record) => path = checkedGitPath(record));
    return path ?? (throw _malformed);
  }

  Future<void> worktrees(void Function(List<String>) onRecord) async {
    await _command(
      const ['worktree', 'list', '--porcelain', '-z'],
      (record) => onRecord(record.split('\x00')),
      separator: 0,
      doubleZero: true,
    );
  }

  Future<void> checkCheckoutFilters() async {
    // A conditional include can become active only on the new branch.
    // Inspect names, not values: global Git configuration can contain secrets.
    String? scope;
    await _command(
      const ['config', '--list', '--show-scope', '--name-only', '-z'],
      (field) {
        if (scope == null) {
          scope = field;
          return;
        }
        final repository = scope == 'local' || scope == 'worktree';
        scope = null;
        if (!repository) return;
        if (field.startsWith('filter.') &&
            (field.endsWith('.smudge') ||
                field.endsWith('.process') ||
                field.endsWith('.clean'))) {
          throw const GitReadFailure(
            'This repository defines external file filters. '
            'Create the worktree outside Kumiko, then check again.',
          );
        }
        if (field.startsWith('includeif.') && field.endsWith('.path')) {
          throw const GitReadFailure(
            'A conditional Git configuration could enable external file filters. '
            'Create the worktree outside Kumiko, then check again.',
          );
        }
      },
      separator: 0,
    );
    if (scope != null) throw _malformed;
  }

  Future<void> localBranches(
    void Function(String name, String commit) onBranch,
  ) async {
    const marker = ' refs/heads/';
    await _command(
      const [
        'for-each-ref',
        '--format=%(objectname) %(refname)',
        'refs/heads/',
      ],
      (record) {
        final i = record.indexOf(marker);
        if (i <= 0 || record.length == i + marker.length) throw _malformed;
        final oid = record.substring(0, i);
        if (!objectId.hasMatch(oid)) throw _malformed;
        onBranch(record.substring(i + marker.length), oid);
      },
      separator: 10,
    );
  }

  Future<void> checkBranchName(String branch) async {
    await _command(['check-ref-format', '--branch', branch], (name) {
      if (name != branch) throw _malformed;
    });
  }

  Future<String> localCommit(String branch) async {
    String? commit;
    await _command([
      'rev-parse',
      '--verify',
      '--end-of-options',
      'refs/heads/$branch^{commit}',
    ], (oid) => commit = oid);
    return commit ?? (throw _malformed);
  }

  static final objectId = RegExp(r'^(?:[0-9a-f]{40}|[0-9a-f]{64})$');
  static const _malformed = GitReadFailure(
    'Unsupported or malformed Git output.',
  );

  Future<GitReadFailure?> _command(
    List<String> args,
    void Function(String) emit, {
    int? separator,
    bool doubleZero = false,
    bool allowDiscoveryFailure = false,
  }) async {
    ensureActive();
    final id = 'git-read-$pid-${++_sequence}';
    final unit = _active = await _git._spawn(id, _path, args);
    final pipes = unit.pipes!;
    final tail = _DiagnosticTail();
    var drained = false;
    try {
      ensureActive();
      await Future.wait<void>([
        pipes.stdin.close(),
        _consume(pipes.stdout, separator, doubleZero, emit),
        pipes.stderr.forEach(tail.add),
        unit.exitCode.then<void>((_) {}),
      ], eagerError: true);
      drained = true;
      final status = await unit.exitCode;
      if (status == 0) return null;
      final failure = GitReadFailure(
        'Git ${args.first} failed ($status): ${tail.text}',
      );
      if (allowDiscoveryFailure && status == 128) return failure;
      throw failure;
    } finally {
      _active = null;
      try {
        if (!drained || _termination != null) {
          await (_termination ?? unit.terminate());
          await unit.exitCode;
        }
      } finally {
        if (unit is WindowsUnit) unit.close();
        await pipes.close();
      }
    }
  }

  // Scalar paths lose only the final LF. Worktree records end with two NULs;
  // local refs cannot contain LF. Neither chunk boundaries nor UTF-8 code
  // points need to coincide with a delimiter.
  Future<void> _consume(
    Stream<Uint8List> stream,
    int? separator,
    bool doubleZero,
    void Function(String) emit,
  ) async {
    final record = BytesBuilder(copy: false);
    var previousZero = false;
    void add(Uint8List chunk, int start, int end) {
      if (record.length + end - start > 64 * 1024) {
        throw const GitReadFailure('Git record exceeds 64 KiB.');
      }
      if (end > start) record.add(Uint8List.sublistView(chunk, start, end));
    }

    await for (final chunk in stream) {
      _bytes += chunk.length;
      if (_bytes > 64 * 1024 * 1024) {
        throw const GitReadFailure('Git output exceeds 64 MiB.');
      }
      var start = 0;
      if (separator != null) {
        for (var i = 0; i < chunk.length; i++) {
          final byte = chunk[i];
          if (byte == separator && (!doubleZero || previousZero)) {
            add(chunk, start, i);
            final bytes = record.takeBytes();
            emit(
              utf8.decode(
                Uint8List.sublistView(
                  bytes,
                  0,
                  bytes.length - (doubleZero ? 1 : 0),
                ),
              ),
            );
            start = i + 1;
            previousZero = false;
          } else {
            previousZero = byte == 0;
          }
        }
      }
      add(chunk, start, chunk.length);
    }
    if (record.isEmpty) return;
    final bytes = record.takeBytes();
    if (separator != null || bytes.last != 10) throw _malformed;
    emit(utf8.decode(Uint8List.sublistView(bytes, 0, bytes.length - 1)));
  }
}

final class _DiagnosticTail {
  static const _limit = 16 * 1024;
  late final _data = Uint8List(_limit);
  var _used = 0;

  void add(Uint8List chunk) {
    final count = chunk.length.clamp(0, _limit);
    final keep = _used.clamp(0, _limit - count);
    if (keep < _used) _data.setRange(0, keep, _data, _used - keep);
    _data.setRange(keep, keep + count, chunk, chunk.length - count);
    _used = keep + count;
  }

  String get text => _used == 0
      ? 'Check your Git installation and repository.'
      : utf8
            .decode(
              Uint8List.sublistView(_data, 0, _used),
              allowMalformed: true,
            )
            .trim();
}
