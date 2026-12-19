@Timeout(Duration(minutes: 5))
library;

import 'dart:async';
import 'dart:io';

import 'package:host/src/git_reader.dart';
import 'package:host/src/host_faults.dart';
import 'package:host/src/project_probe.dart';
import 'package:host/src/workspace_resolver.dart';
import 'package:host_protocol/host_protocol.dart';
import 'package:path/path.dart' as p;
import 'package:process_containment/process_containment.dart';
import 'package:test/test.dart';

import 'it/support/host_build.dart';

void main() {
  late Directory temp;
  late String root;
  late Map<String, String> environment;
  late GitReader reader;
  late WorkspaceResolver resolver;
  if (!Platform.isWindows) setUpAll(buildTestHost);
  GitReader createReader({
    Map<String, String> overrides = const {},
    bool differentOwner = false,
  }) => GitReader(
    environment: {...environment, ...overrides},
    shimExecutable: Platform.isWindows ? null : testHostExecutable(),
    assumeDifferentOwnerForTesting: differentOwner,
    timeout: const Duration(hours: 1),
  );

  setUp(() {
    temp = Directory.systemTemp.createTempSync('kumiko_probe_');
    root = p.join(temp.path, 'main folder');
    Directory(root).createSync();
    environment = {
      for (final entry in Platform.environment.entries)
        if (!entry.key.toUpperCase().startsWith('GIT_')) entry.key: entry.value,
      'HOME': temp.path,
      'XDG_CONFIG_HOME': temp.path,
      'GIT_CONFIG_NOSYSTEM': '1',
      'GIT_TERMINAL_PROMPT': '0',
    };
    resolver = WorkspaceResolver(
      faults: HostFaults(),
      timeout: const Duration(hours: 1),
    );
    reader = createReader();
  });
  tearDown(() => temp.deleteSync(recursive: true));

  Future<String> git(List<String> args, {String? cwd}) async {
    final result = await Process.run(
      'git',
      args,
      workingDirectory: cwd ?? root,
      environment: environment,
      includeParentEnvironment: false,
    );
    expect(result.exitCode, 0, reason: 'git $args: ${result.stderr}');
    return (result.stdout as String).trimRight();
  }

  Future<void> init(String dir) async {
    await git(['init', '-b', 'trunk', dir]);
    await git([
      '-c',
      'user.name=Probe',
      '-c',
      'user.email=probe@example.invalid',
      'commit',
      '--allow-empty',
      '-m',
      'Initial',
    ], cwd: dir);
  }

  Future<ProbeResult> probe(
    String path, {
    Map<String, String> overrides = const {},
    bool differentOwner = false,
  }) => ProjectProbe(
    resolver,
    reader: overrides.isEmpty && !differentOwner
        ? reader
        : createReader(overrides: overrides, differentOwner: differentOwner),
  ).check(directoryIdentity(path) as ResolvedDirectory);

  test('rejects Git network and device paths before resolution', () {
    for (final path in [
      r'\\server.invalid\share\repo',
      '//server.invalid/share/repo',
      r'\\?\UNC\server.invalid\share\repo',
      r'\\?\C:\repo',
      r'\\.\C:\repo',
      r'\??\C:\repo',
      r'C:relative',
      r'\rooted',
    ]) {
      expect(
        () => checkedGitPath(path),
        throwsA(isA<GitReadFailure>()),
        reason: path,
      );
    }
    expect(checkedGitPath(root.replaceAll(r'\', '/')), root);
  }, skip: !Platform.isWindows);

  test('E1 E12 root and subfolder share one unborn checkout', () async {
    await git(['init', '-b', 'initial']);
    final sub = Directory(p.join(root, 'a', 'b'))..createSync(recursive: true);
    final main = await probe(root);
    expect(main.membership.kind, ProjectRowKind.main, reason: main.reason);
    expect(main.membership.branch, 'initial');
    expect(main.membership.unborn, isTrue);
    expect(main.membership.commit, isNull);
    final folder = await probe(sub.path);
    expect(folder.membership.kind, ProjectRowKind.folder);
    expect(folder.membership.relativePath, 'a/b');
    expect(folder.membership.checkout, main.membership.checkout);
    expect(folder.membership.repository, main.membership.repository);
  });

  test('E2 only a confirmed non-repository is plain', () async {
    final result = await probe(root);
    expect(result.reason, isNull);
    expect(result.membership.kind, ProjectRowKind.standalone);
    expect(result.membership.repository, isNull);
    expect(Directory(root).listSync(), isEmpty);
  });

  test('E8 no Git via empty or relative PATH entries', () async {
    final result = await probe(
      root,
      overrides: {'PATH': Platform.isWindows ? ';.;bin' : ':.:bin'},
    );
    expect(result.reason, contains('Git'));
    expect(result.membership.kind, ProjectRowKind.standalone);
    expect(result.worktrees, isEmpty);
  });

  test('E8 dubious ownership is not a plain folder', () async {
    await init(root);
    final result = await probe(root, differentOwner: true);
    expect(result.reason, contains('ownership'));
    expect(result.membership.kind, ProjectRowKind.standalone);
    expect(result.worktrees, isEmpty);
  });

  test('E11 E12 linked checkout keeps its branch and main discovery', () async {
    await init(root);
    final linked = p.join(
      temp.path,
      Platform.isWindows ? 'another folder' : 'another\nfolder',
    );
    await git(['worktree', 'add', '-b', 'topic/main', linked]);
    final sub = Directory(p.join(linked, 'nested'))..createSync();
    final folder = await probe(sub.path);
    expect(
      folder.membership.kind,
      ProjectRowKind.folder,
      reason: folder.reason,
    );
    expect(folder.membership.branch, 'topic/main');
    final checkout = await probe(linked);
    final main = await probe(root);
    expect(checkout.membership.kind, ProjectRowKind.worktree);
    expect(folder.membership.checkout, checkout.membership.checkout);
    expect(main.membership.checkout, isNot(checkout.membership.checkout));
    expect(main.membership.group, checkout.membership.group);
    expect(main.membership.repository, folder.membership.repository);
    expect(folder.worktrees.map((w) => w.handle), [
      main.membership.checkout,
      checkout.membership.checkout,
    ]);
    expect(folder.worktrees.first.main, isTrue);
    expect(
      folder.worktrees.last.path,
      Directory(linked).resolveSymbolicLinksSync(),
    );
  });

  test(
    'E4 Git-listed missing checkout stays a discovery with a reason',
    () async {
      await init(root);
      final gone = p.join(temp.path, 'gone');
      await git(['worktree', 'add', '-b', 'missing', gone]);
      Directory(gone).deleteSync(recursive: true);
      final result = await probe(root);
      expect(
        result.membership.kind,
        ProjectRowKind.main,
        reason: result.reason,
      );
      expect(result.worktrees.last.branch, 'missing');
      expect(result.worktrees.last.reason, isNotNull);
      expect(
        await git(['worktree', 'list', '--porcelain']),
        contains('refs/heads/missing'),
      );
    },
  );

  test(
    'E13 independent repository and initialized submodule stay separate',
    () async {
      await init(root);
      final nested = p.join(root, 'nested');
      await init(nested);
      await git([
        '-c',
        'protocol.file.allow=always',
        'submodule',
        'add',
        nested,
        'module',
      ]);
      final parent = await probe(root);
      final inner = await probe(nested);
      final module = await probe(p.join(root, 'module'));
      final repositories = {
        for (final row in [parent, inner, module]) row.membership.repository,
      };
      expect(repositories, isNot(contains(null)), reason: module.reason);
      expect(repositories, hasLength(3));
      expect(module.membership.kind, ProjectRowKind.main);
      expect(
        module.worktrees.single.path,
        Directory(p.join(root, 'module')).resolveSymbolicLinksSync(),
      );
    },
  );

  test(
    'E14 broken metadata cannot inherit a parent or fall back to plain',
    () async {
      await init(root);
      final sub = Directory(p.join(root, 'child'))..createSync();
      Directory(p.join(sub.path, '.git')).createSync();
      final row = await probe(sub.path);
      expect(row.reason, isNotNull);
      expect(row.membership.kind, ProjectRowKind.standalone);
      File(p.join(root, '.git', 'HEAD')).deleteSync();
      expect((await probe(root)).reason, isNotNull);
    },
  );

  test('E15 detached linked checkout has a bare display-only parent', () async {
    await init(root);
    final oid = await git(['rev-parse', 'HEAD']);
    final bare = p.join(temp.path, 'bare.git');
    await git(['clone', '--bare', root, bare]);
    final linked = p.join(temp.path, 'checkout');
    await git(['worktree', 'add', '--detach', linked], cwd: bare);
    final result = await probe(linked);
    expect(
      result.membership.kind,
      ProjectRowKind.worktree,
      reason: result.reason,
    );
    expect(result.membership.branch, isNull);
    expect(result.membership.commit, oid);
    expect(result.worktrees.first.main, isTrue);
    expect(result.worktrees.first.bare, isTrue);
    expect(result.worktrees.last.bare, isFalse);
    expect((await probe(bare)).reason, isNotNull);
  });

  test('E8 oversized porcelain cannot publish a partial tree', () async {
    await init(root);
    final linked = p.join(temp.path, 'linked');
    await git(['worktree', 'add', '-b', 'topic', linked]);
    File(p.join(root, '.git', 'worktrees', 'linked', 'locked'))
        .writeAsStringSync('x' * 65536);
    final result = await probe(root);
    expect(result.reason, contains('64 KiB'));
    expect(result.membership.kind, ProjectRowKind.standalone);
    expect(result.worktrees, isEmpty);
  });

  test('E8 unsupported repository format stays unavailable', () async {
    await init(root);
    await git(['config', 'core.repositoryformatversion', '9999']);
    final result = await probe(root);
    expect(result.reason, contains('Git'));
    expect(result.membership.kind, ProjectRowKind.standalone);
    expect(result.worktrees, isEmpty);
  });

  test(
    'E5 four active readers keep only the latest queued check per ID',
    () async {
      final release = Completer<void>();
      final allBusy = Completer<void>();
      var running = 0;
      final held = List.generate(
        4,
        (_) => reader.read(root, (read) async {
          if (++running == 4) allBusy.complete();
          await release.future;
          running--;
        }),
      );
      await allBusy.future;
      final old = reader.read(
        root,
        (_) async => fail('superseded read ran'),
        savedId: 'id',
      );
      final superseded = expectLater(old, throwsA(isA<GitReadFailure>()));
      final latest = reader.read(root, (_) async => running, savedId: 'id');
      try {
        await superseded;
      } finally {
        release.complete();
        await Future.wait(held);
      }
      expect(await latest, lessThan(4));
    },
  );

  test(
    'host shutdown drains admitted checks and refuses new readers',
    () async {
      final entered = Completer<void>();
      final release = Completer<void>();
      final events = <String>[];
      final running = reader.read(root, (_) async {
        entered.complete();
        await release.future;
        events.add('finished');
      });
      await entered.future;
      final stopped = reader.shutdown().then((_) => events.add('stopped'));
      try {
        await expectLater(
          reader.read(root, (_) async => events.add('unexpected')),
          throwsA(isA<GitReadFailure>()),
        );
      } finally {
        release.complete();
        await running;
        await stopped;
      }
      expect(events, ['finished', 'stopped']);
    },
  );

  test('E6 expired Git check cannot publish late success', () async {
    final release = Completer<void>();
    final started = Completer<void>();
    final finished = Completer<void>();
    late void Function() expire;
    final pending = runZoned(
      () => reader.read(root, (read) async {
        started.complete();
        await release.future;
        finished.complete();
        return 'late';
      }),
      zoneSpecification: ZoneSpecification(
        createTimer: (self, parent, zone, duration, callback) {
          if (duration == reader.timeout) expire = callback;
          return parent.createTimer(zone, duration, callback);
        },
      ),
    );
    await started.future;
    final timedOut = expectLater(
      pending,
      throwsA(
        isA<GitReadFailure>().having(
          (e) => e.reason,
          'reason',
          contains('timed out'),
        ),
      ),
    );
    expire();
    await timedOut;
    release.complete();
    await finished.future;
  });

  test('local branch listing excludes remote tracking refs and tags', () async {
    await init(root);
    final tip = await git(['rev-parse', 'HEAD']);
    await git(['branch', 'work/topic']);
    await git(['tag', 'v1']);
    await git(['update-ref', 'refs/remotes/origin/other', tip]);
    final branches = <String, String>{};
    await reader.read(
      root,
      (read) => read.localBranches((name, oid) => branches[name] = oid),
    );
    expect(branches, {'trunk': tip, 'work/topic': tip});
  });

  test(
    'E1 read-only commands ignore repository overrides, hooks and traces',
    () async {
      await init(root);
      final hook = File(p.join(root, '.git', 'hooks', 'post-checkout'))
        ..writeAsStringSync('#!/bin/sh\necho ran > alarm\n');
      if (!Platform.isWindows) chmodPath(hook.path, 0x1c0);
      await git(['config', 'core.fsmonitor', hook.path]);
      final trace = p.join(temp.path, 'trace');
      final before = await git(['show-ref']);
      final index = File(p.join(root, '.git', 'index'));
      final bytes = index.readAsBytesSync();
      final result = await probe(
        root,
        overrides: {
          'GIT_DIR': temp.path,
          'GIT_WORK_TREE': temp.path,
          'GIT_TRACE': trace,
          'GIT_CONFIG_COUNT': '1',
          'GIT_CONFIG_KEY_0': 'core.bare',
          'GIT_CONFIG_VALUE_0': 'true',
        },
      );
      expect(
        result.membership.kind,
        ProjectRowKind.main,
        reason: result.reason,
      );
      expect(File(trace).existsSync(), isFalse);
      expect(File(p.join(root, 'alarm')).existsSync(), isFalse);
      expect(await git(['show-ref']), before);
      expect(index.readAsBytesSync(), bytes);
    },
  );
}
