@Timeout(Duration(minutes: 5))
library;

import 'dart:io';

import 'package:host/src/git_reader.dart';
import 'package:host/src/git_worktree_writer.dart';
import 'package:host_protocol/host_protocol.dart' show maxPathBytes;
import 'package:path/path.dart' as p;
import 'package:process_containment/process_containment.dart';
import 'package:test/test.dart';

import 'it/support/harness.dart'
    show buildTestHost, eventually, testHostExecutable;

void main() {
  if (!Platform.isWindows) setUpAll(buildTestHost);
  late Directory temp;
  late String source;
  late String parent;
  late String destination;
  late String tip;
  late GitWorktreeWriter writer;
  late Map<String, String> environment;

  Future<String> git(List<String> args, {String? cwd}) async {
    final result = await Process.run(
      'git',
      [
        '-c',
        'user.name=Writer',
        '-c',
        'user.email=writer@example.invalid',
        '-c',
        'commit.gpgSign=false',
        ...args,
      ],
      workingDirectory: cwd ?? source,
      environment: environment,
      includeParentEnvironment: false,
    );
    expect(result.exitCode, 0, reason: 'git $args: ${result.stderr}');
    return (result.stdout as String).trimRight();
  }

  setUp(() async {
    temp = Directory.systemTemp.createTempSync('kumiko_writer_');
    source = (Directory(
      p.join(temp.path, 'main folder'),
    )..createSync()).resolveSymbolicLinksSync();
    parent = p.join(p.dirname(source), 'main folder-wt');
    destination = p.join(parent, 'topic');
    environment = {
      for (final entry in Platform.environment.entries)
        if (!entry.key.toUpperCase().startsWith('GIT_')) entry.key: entry.value,
      'HOME': temp.path,
      'XDG_CONFIG_HOME': temp.path,
      'GIT_CONFIG_NOSYSTEM': '1',
      'GIT_TERMINAL_PROMPT': '0',
    };
    writer = GitWorktreeWriter(
      GitReader(
        environment: {...environment, 'GIT_DIR': temp.path},
        shimExecutable: Platform.isWindows ? null : testHostExecutable(),
        timeout: const Duration(hours: 1),
      ),
    );
    await git(['init', '-b', 'trunk']);
    await git(['commit', '--allow-empty', '-m', 'Initial']);
    tip = await git(['rev-parse', 'HEAD']);
  });
  tearDown(() => temp.deleteSync(recursive: true));

  Future<void> create({
    String base = 'trunk',
    String branch = 'feat/topic',
    String? path,
    required void Function() beforeWrite,
  }) => writer.create(
    source: source,
    base: base,
    commit: tip,
    branch: branch,
    destination: path ?? destination,
    beforeWrite: beforeWrite,
  );

  Future<void> refused({
    String base = 'trunk',
    String branch = 'feat/topic',
    String? path,
  }) => expectLater(
    create(
      base: base,
      branch: branch,
      path: path,
      beforeWrite: () => fail('Unsafe write admitted: $base, $branch, $path'),
    ),
    throwsA(
      isA<GitReadFailure>().having((e) => e.reason, 'reason', isNotEmpty),
    ),
  );

  test(
    'E25 creates from the checked local commit without running hooks',
    () async {
      await git(['branch', 'start']);
      await git(['commit', '--allow-empty', '-m', 'Newer']);
      await git(['tag', 'start']);
      final hook = File(p.join(source, '.git', 'hooks', 'post-checkout'))
        ..writeAsStringSync('#!/bin/sh\necho ran > alarm\nexit 1\n');
      if (!Platform.isWindows) chmodPath(hook.path, 0x1c0);
      expect(
        await writer.preview(source: source, branch: 'feat/topic'),
        destination,
      );
      expect(Directory(parent).existsSync(), isFalse);
      await create(base: 'start', beforeWrite: expectAsync0(() {}));
      expect(await git(['rev-parse', 'HEAD'], cwd: destination), tip);
      expect(
        await git(['symbolic-ref', 'HEAD'], cwd: destination),
        'refs/heads/feat/topic',
      );
      expect(File(p.join(destination, 'alarm')).existsSync(), isFalse);
    },
  );

  test(
    'E26 rejects invalid refs and unsafe folder leaves in preview',
    () async {
      for (final branch in [
        'HEAD',
        '-f',
        'feat/a b',
        'feat/.hidden',
        'a//b',
        'a.lock/b',
        'a..b',
        'topic.',
        'a@{1}',
        'feat/../topic',
        r'feat/a\b',
        'feat/a:b',
      ]) {
        expect(worktreeBranchError(branch), isNotNull, reason: branch);
      }
      for (final leaf in ['CON', 'nul.txt', 'Lpt9', 'a|b', 'a"b']) {
        await expectLater(
          writer.preview(source: source, branch: 'feat/$leaf'),
          throwsA(isA<GitReadFailure>()),
          reason: leaf,
        );
      }
      await refused(branch: 'bad name/topic');
      expect(Directory(parent).existsSync(), isFalse);
    },
  );

  test(
    'E26 rejects changed, deleted and nonlocal bases before writing',
    () async {
      await git(['tag', 'start']);
      await git(['update-ref', 'refs/remotes/origin/start', tip]);
      await refused(base: 'start');
      await refused(base: 'origin/start');
      await git(['commit', '--allow-empty', '-m', 'New tip']);
      await refused();
      expect(Directory(parent).existsSync(), isFalse);
    },
  );

  test(
    'E25 deleting the base after verification keeps the checked commit',
    () async {
      await git(['branch', 'start']);
      await create(
        base: 'start',
        beforeWrite: () {
          final deletion = Process.runSync(
            'git',
            ['update-ref', '-d', 'refs/heads/start', tip],
            workingDirectory: source,
            environment: environment,
            includeParentEnvironment: false,
          );
          expect(deletion.exitCode, 0, reason: '${deletion.stderr}');
        },
      );
      expect(await git(['rev-parse', 'HEAD'], cwd: destination), tip);
      expect(await git(['branch', '--list', 'start']), isEmpty);
    },
  );

  test('shutdown terminates and reaps a running POSIX writer', () async {
    final executable = File(p.join(temp.path, 'git'))
      ..writeAsStringSync(
        '#!/bin/sh\necho \$\$ > ready\nexec /bin/cat < blocked\n',
      );
    chmodPath(executable.path, 0x1c0);
    final fifo = await Process.run('mkfifo', [
      'blocked',
    ], workingDirectory: source);
    expect(fifo.exitCode, 0);
    final reader = GitReader(
      environment: {...environment, 'PATH': temp.path},
      shimExecutable: testHostExecutable(),
    );
    final installation = await reader.installation();
    final writing = expectLater(
      installation.addWorktree(source, 'topic', destination, tip),
      throwsA(isA<GitReadFailure>()),
    );
    final ready = File(p.join(source, 'ready'));
    late int child;
    late int start;
    try {
      await eventually(
        () => ready.existsSync() && ready.readAsStringSync().endsWith('\n'),
        within: const Duration(minutes: 2),
        reason: 'Git writer did not signal readiness',
      );
      child = int.parse(ready.readAsStringSync().trim());
      start = processStartTime(child)!;
    } finally {
      await reader.shutdown();
    }
    expect(isProcessAlive(child, start), isFalse);
    await writing;
  }, skip: Platform.isWindows);

  test('E26 refuses repository checkout filters before any write', () async {
    for (final key in [
      'filter.assets.smudge',
      'filter.assets.process',
      'filter.nested.assets.clean',
      'includeIf.onbranch:feat/topic.path',
    ]) {
      await git(['config', '--local', key, 'unused']);
      await refused();
      expect(Directory(parent).existsSync(), isFalse);
      await git(['config', '--local', '--unset', key]);
    }
    await git(['config', 'extensions.worktreeConfig', 'true']);
    await git(['config', '--worktree', 'filter.assets.process', 'unused']);
    await refused();
    expect(Directory(parent).existsSync(), isFalse);
  });

  test('E26 refuses redirected reflog files and directories', () async {
    final logs = Directory(
      p.join(source, '.git', 'logs', 'refs', 'heads', 'feat'),
    );
    final outside = Directory(p.join(temp.path, 'outside'))..createSync();
    final target = File(p.join(outside.path, 'topic'))
      ..writeAsStringSync('unchanged');
    final redirect = Link(logs.path)..createSync(outside.path);
    await refused();
    redirect.deleteSync();
    logs.createSync(recursive: true);
    final leaf = p.join(logs.path, 'topic');
    if (Platform.isWindows) {
      // dart:io on Windows creates directory junctions, not file links.
      File(leaf).writeAsStringSync('existing log');
    } else {
      Link(leaf).createSync(target.path);
    }
    await refused();
    expect(target.readAsStringSync(), 'unchanged');
    expect(Directory(parent).existsSync(), isFalse);
    expect(await git(['branch', '--list', 'feat/topic']), isEmpty);
  });

  test('E26 rejects branch collisions even without a checkout', () async {
    await git(['branch', 'feat/topic']);
    await refused();
    await refused(branch: 'feat', path: p.join(parent, 'feat'));
    await refused(branch: 'feat/topic/sub', path: p.join(parent, 'sub'));
    expect(Directory(parent).existsSync(), isFalse);
  });

  test(
    'E26 refuses a changed preview and an existing empty destination',
    () async {
      await refused(path: p.join(temp.path, 'elsewhere'));
      final existing = Directory(destination)..createSync(recursive: true);
      await expectLater(
        writer.preview(source: source, branch: 'fix/topic'),
        throwsA(
          isA<GitReadFailure>().having(
            (e) => e.reason,
            'reason',
            contains('last part'),
          ),
        ),
      );
      await refused();
      expect(existing.listSync(), isEmpty);
    },
  );

  test('E26 never writes through a redirected parent', () async {
    final other = Directory(p.join(temp.path, 'elsewhere'))..createSync();
    final redirect = Link(parent)..createSync(other.path);
    try {
      await refused();
      expect(other.listSync(), isEmpty);
    } finally {
      redirect.deleteSync();
    }
  });

  test('E26 a filesystem root has no sibling worktree folder', () async {
    await expectLater(
      writer.preview(source: p.rootPrefix(source), branch: 'feat/topic'),
      throwsA(isA<GitReadFailure>()),
    );
  });

  test('E26 rejects a destination over the path budget', () async {
    await expectLater(
      writer.preview(
        source: source,
        branch: 'feat/${'ā' * (maxPathBytes ~/ 2)}',
      ),
      throwsA(isA<GitReadFailure>()),
    );
  });

  test('E27 Git failure retains the exit code and racing file', () async {
    final racingFile = File(destination);
    await expectLater(
      create(
        beforeWrite: expectAsync0(() {
          Directory(parent).createSync();
          racingFile.writeAsStringSync('outside');
        }),
      ),
      throwsA(
        isA<GitReadFailure>()
            .having((e) => e.reason, 'reason', contains('fatal'))
            .having((e) => e.gitExitCode, 'exit code', isPositive),
      ),
    );
    expect(racingFile.readAsStringSync(), 'outside');
  });

  test('E26 cancellation at admission leaves no branch or folder', () async {
    final cancelled = StateError('cancelled');
    await expectLater(
      create(beforeWrite: () => throw cancelled),
      throwsA(same(cancelled)),
    );
    expect(await git(['branch', '--list', 'feat/topic']), isEmpty);
    expect(Directory(parent).existsSync(), isFalse);
  });
}
