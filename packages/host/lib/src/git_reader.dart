import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:process_containment/process_containment.dart';

import 'profiles/shell_detector.dart' show pathDirectories;

final class GitReadFailure implements Exception {
  const GitReadFailure(this.reason);
  final String reason;

  @override
  String toString() => reason;
}

/// The host chooses the executable, globals and complete child environment.
/// Creation uses these same settings, but not a reader slot or its deadline.
final class GitInstallation {
  GitInstallation._(this.executable, this.environment);

  final String executable;
  final Map<String, String> environment;
  late final List<String> options = List.unmodifiable([
    '--no-pager',
    '--no-optional-locks',
    '-c', 'core.fsmonitor=false',
    // No directory can be a child of the executable file.
    '-c', 'core.hooksPath=${p.join(executable, 'hooks')}',
  ]);
}

GitInstallation _locate(Map<String, String> env, bool differentOwner) {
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
  Future<GitInstallation>? _installation;

  Future<GitInstallation> installation() => _installation ??= _install();

  Future<GitInstallation> _install() async {
    final env = _environment;
    final differentOwner = assumeDifferentOwnerForTesting;
    try {
      return await Isolate.run(() => _locate(env, differentOwner));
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
    final result = Completer<T>();
    Future<void> start() async {
      _running++;
      final read = GitRead._(path, _shim);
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
  GitRead._(this._path, this._shim);
  final String _path;
  final String _shim;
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
      (record) => root = _absolute(record),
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
    await _command(args, (record) => path = _absolute(record));
    return path ?? (throw _malformed);
  }

  String _absolute(String value) {
    if (!p.isAbsolute(value) || value.contains('\x00')) throw _malformed;
    return p.normalize(value);
  }

  Future<void> worktrees(void Function(List<String>) onRecord) async {
    await _command(
      const ['worktree', 'list', '--porcelain', '-z'],
      (record) => onRecord(record.split('\x00')),
      separator: 0,
    );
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

  static final objectId = RegExp(r'^(?:[0-9a-f]{40}|[0-9a-f]{64})$');
  static const _malformed = GitReadFailure(
    'Unsupported or malformed Git output.',
  );

  Future<GitReadFailure?> _command(
    List<String> args,
    void Function(String) emit, {
    int? separator,
    bool allowDiscoveryFailure = false,
  }) async {
    ensureActive();
    final id = 'git-read-$pid-${++_sequence}';
    final command = [..._git.options, ...args];
    final ContainedUnit unit = _active = Platform.isWindows
        ? spawnWindowsUnit(
            executable: _git.executable,
            args: command,
            containmentId: id,
            workingDirectory: _path,
            environment: _git.environment,
            inheritParentEnvironment: false,
            pipes: true,
          )
        : await spawnPosixUnit(
            shimExecutable: _shim,
            argv: [_git.executable, ...command],
            containmentId: id,
            workingDirectory: _path,
            environment: _git.environment,
            inheritParentEnvironment: false,
            pipes: true,
          );
    final pipes = unit.pipes!;
    final tail = _DiagnosticTail();
    var drained = false;
    try {
      ensureActive();
      await Future.wait<void>([
        pipes.stdin.close(),
        _consume(pipes.stdout, separator, emit),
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
          if (byte == separator && (separator != 0 || previousZero)) {
            add(chunk, start, i);
            final bytes = record.takeBytes();
            emit(
              utf8.decode(
                Uint8List.sublistView(
                  bytes,
                  0,
                  bytes.length - (separator == 0 ? 1 : 0),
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
