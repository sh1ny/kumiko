@Timeout(Duration(minutes: 4))
library;

import 'dart:async';
import 'dart:io';

import 'package:domain/domain.dart';
import 'package:host/src/git_reader.dart';
import 'package:host/src/git_worktree_writer.dart';
import 'package:host/src/host_faults.dart';
import 'package:host/src/host_log.dart';
import 'package:host/src/host_options.dart';
import 'package:host/src/ledger.dart';
import 'package:host/src/profile_lock.dart';
import 'package:host/src/store/store.dart';
import 'package:host/src/workspace_resolver.dart';
import 'package:host/src/workspace_service.dart';
import 'package:host_protocol/host_protocol.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import 'support/harness.dart';

Future<String> _git(Directory dir, List<String> args) async {
  final result = await Process.run(
    'git',
    [
      '-c',
      'user.name=Test',
      '-c',
      'user.email=test@example.invalid',
      '-c',
      'commit.gpgSign=false',
      '-c',
      'core.hooksPath=${p.join(dir.path, 'no-hooks')}',
      ...args,
    ],
    workingDirectory: dir.path,
    environment: {
      for (final entry in Platform.environment.entries)
        if (!entry.key.toUpperCase().startsWith('GIT_')) entry.key: entry.value,
      'GIT_CONFIG_NOSYSTEM': '1',
      'GIT_CONFIG_GLOBAL': p.join(dir.path, 'no-global'),
    },
    includeParentEnvironment: false,
  );
  expect(result.exitCode, 0, reason: 'git $args: ${result.stderr}');
  return (result.stdout as String).trim();
}

void main() {
  group('E27 Creation cannot be confirmed', _writerCases);
  group(null, _desktopCases);
}

void _desktopCases() {
  setUpAll(buildTestHost);
  late Directory profile;
  late Directory parent;
  late Directory main;
  late Desktop desktop;
  late WorkspaceRecord row;
  late ProjectListEntry base;
  late String tip;
  late String sibling;

  Future<String> git(List<String> args) => _git(main, args);
  Future<ProjectListResult> list(
    WorkspaceRecord source,
    ProjectListKind kind,
  ) async => ProjectListResult.fromJson(
    await desktop.connection.request(
      Method.projectList,
      ProjectListParams(
        repository: source.membership!.repository!,
        generation: source.generation!,
        kind: kind,
      ).toJson(),
    ) as Json,
  );

  setUp(() async {
    profile = tempDir('create_profile_');
    parent = tempDir('create_project_');
    addTearDown(() => deleteTree(profile));
    addTearDown(() => deleteTree(parent));
    main = Directory(p.join(parent.path, 'main checkout'))..createSync();
    await git(['init', '-b', 'trunk']);
    await git(['commit', '--allow-empty', '-m', 'base']);
    await git(['branch', 'start']);
    tip = await git(['rev-parse', 'HEAD']);
    await git(['commit', '--allow-empty', '-m', 'newer']);
    desktop = await Desktop.start(
      profile,
      helloTimeout: const Duration(minutes: 2),
    );
    addTearDown(desktop.dispose);
    await desktop.loadWorkbench();
    row = (await desktop.openWorkspace(main.path)).workspace;
    sibling = '${row.path}-wt';
    base = (await list(
      row,
      ProjectListKind.localBranches,
    )).entries.singleWhere((entry) => entry.branch == 'start');
  });

  Future<ProjectCreateResult> create(
    String branch, {
    String? path,
    String? handle,
  }) async {
    final params = ProjectCreateParams(
      repository: row.membership!.repository!,
      generation: row.generation!,
      base: handle ?? base.handle,
      branch: branch,
      destination: path ?? p.join(sibling, branch.split('/').last),
    );
    return ProjectCreateResult.fromJson(
      await desktop.connection.request(Method.projectCreate, params.toJson())
          as Json,
    );
  }

  test('E25 Successful creation', () async {
    final existing = const WorkbenchDocument.initial()
        .select(row.id)
        .openTab(
          row.id,
          PaneNode(
            id: 'pane',
            kind: 'workspace-overview',
            workspace: row.id,
            item: row.id,
          ),
          tabId: 'original',
        )
        .document!;
    await desktop.saveWorkbench(workbenchToJson(existing), 1);
    final before = await desktop.loadWorkbench();
    final result = await create('feature/deep/search');
    expect(result.outcome, ProjectCreateOutcome.opened, reason: result.reason);
    final saved = result.opened!.workspace;
    expect(saved.path, p.join(sibling, 'search'));
    expect(saved.membership!.branch, 'feature/deep/search');
    expect(await _git(Directory(saved.path), ['rev-parse', 'HEAD']), tip);
    expect(await git(['rev-parse', 'HEAD']), isNot(tip));
    final after = await desktop.loadWorkbench();
    expect(after.workbench, before.workbench);
    expect(after.revision, before.revision);
    expect(after.workspaces.map((w) => w.id), [row.id, saved.id]);
    final trees = await list(saved, ProjectListKind.worktrees);
    expect(trees.entries.map((entry) => entry.savedId), [row.id, saved.id]);
    expect(LedgerView(profile).units(), isEmpty);
  });

  group('E26 Cancel or reject before writing', () {
    test('preview checks collisions and never creates a folder', () async {
      Future<ProjectPreviewResult> preview(String branch) async =>
          ProjectPreviewResult.fromJson(
            await desktop.connection.request(
              Method.projectPreview,
              ProjectPreviewParams(
                repository: row.membership!.repository!,
                generation: row.generation!,
                branch: branch,
              ).toJson(),
            ) as Json,
          );
      final refs = await git(['show-ref']);
      expect((await preview('feat/a b')).branchError, isNotEmpty);
      expect((await preview('start')).branchError, contains('start'));
      final valid = await preview('feat/search');
      expect(valid.generation, row.generation);
      expect(valid.destination, p.join(sibling, 'search'));
      expect(valid.branchError, isNull);
      expect(valid.destinationError, isNull);
      expect(Directory(sibling).existsSync(), isFalse);
      final empty = Directory(valid.destination)..createSync(recursive: true);
      final taken = await preview('feat/search');
      expect(taken.destination, valid.destination);
      expect(taken.destinationError, isNotEmpty);
      expect(empty.listSync(), isEmpty);
      expect(await git(['show-ref']), refs);
    });

    Future<void> refuse(String branch, {String? path, String? handle}) async {
      final refs = await git(['show-ref']);
      final result = await create(branch, path: path, handle: handle);
      expect(
        result.outcome,
        ProjectCreateOutcome.refused,
        reason: result.reason,
      );
      expect(result.reason, isNotEmpty);
      expect(await git(['show-ref']), refs);
      expect(LedgerView(profile).workspaces().single['id'], row.id);
    }

    test('invalid branch, forged base and destination', () async {
      for (final branch in [
        '-x',
        'feat/a b',
        'feat/.hidden',
        'feat/CON',
        'feat/a..b',
        r'feat/a\b',
      ]) {
        await refuse(branch);
      }
      await refuse('feat/topic', handle: 'refs/heads/start');
      await refuse('feat/topic', path: p.join(parent.path, 'outside'));
      expect(Directory(sibling).existsSync(), isFalse);
      expect(Directory(p.join(parent.path, 'outside')).existsSync(), isFalse);
    });

    test('replacement repository with the same base commit', () async {
      final original = main.renameSync(p.join(parent.path, 'original'));
      await _git(original, [
        'clone',
        '--no-hardlinks',
        '--quiet',
        original.path,
        main.path,
      ]);
      await git(['branch', 'start', tip]);
      await refuse('feat/topic');
      expect(Directory(sibling).existsSync(), isFalse);
    });

    test('existing empty destination and redirected parent', () async {
      final empty = Directory(p.join(sibling, 'topic'))
        ..createSync(recursive: true);
      await refuse('feat/topic');
      expect(empty.listSync(), isEmpty);
      empty.deleteSync();
      Directory(sibling).deleteSync();
      final other = Directory(p.join(parent.path, 'other'))..createSync();
      final redirect = Link(sibling)..createSync(other.path);
      try {
        await refuse('feat/topic');
        expect(other.listSync(), isEmpty);
      } finally {
        redirect.deleteSync();
      }
    });

    test('branch taken after discovery, changed and deleted base', () async {
      await git(['branch', 'feat/taken']);
      await refuse('feat/taken');
      await git(['branch', '-f', 'start', 'HEAD']);
      await refuse('feat/moved');
      await git(['branch', '-d', 'start']);
      await refuse('feat/deleted');
      expect(Directory(sibling).existsSync(), isFalse);
    });
  });

  test('E27 Creation cannot be confirmed: Git fails, preserves files and refreshes', () async {
    final lock = File(p.join(main.path, '.git', 'refs', 'heads', 'locked.lock'))
      ..writeAsStringSync('held');
    final result = await create('locked');
    expect(result.outcome, ProjectCreateOutcome.unknown);
    expect(result.gitExitCode, isNotNull);
    expect(result.path, p.join(sibling, 'locked'));
    expect(result.reason, contains('locked'));
    expect(lock.readAsStringSync(), 'held');
    final current = (await desktop.listWorkspaces()).workspaces.single;
    expect(current.id, row.id);
    expect(current.generation, greaterThan(row.generation!));
    expect(LedgerView(profile).units(), isEmpty);
  });
}

// The signal from create() is the writer's actual exit, not the UI deadline.
// Hold it before making the real checkout so discovery cannot find it early.
class _HeldWriter extends GitWorktreeWriter {
  _HeldWriter(super.reader);

  final started = Completer<void>();
  final release = Completer<void>();
  var calls = 0;
  String? checkoutBranch;
  void Function()? afterVerification;

  @override
  Future<void> create({
    required String source,
    required String base,
    required String commit,
    required String branch,
    required String destination,
    required void Function() beforeWrite,
  }) async {
    final moveBase = afterVerification;
    if (moveBase != null) {
      return super.create(
        source: source,
        base: base,
        commit: commit,
        branch: branch,
        destination: destination,
        beforeWrite: () {
          beforeWrite();
          moveBase();
        },
      );
    }
    beforeWrite();
    calls++;
    started.complete();
    await release.future;
    await _git(Directory(source), [
      'worktree',
      'add',
      '-b',
      checkoutBranch ?? branch,
      '--',
      destination,
      commit,
    ]);
  }
}

void _writerCases() {
  if (!Platform.isWindows) setUpAll(buildTestHost);
  late Directory parent;
  late Directory main;
  late _HeldWriter writer;
  late WorkspaceService service;
  late WorkspaceRecord row;
  late ProjectCreateParams params;
  late Completer<WorkspaceRecord> refreshed;
  late Store store;

  setUp(() async {
    parent = tempDir('held_write_');
    addTearDown(() => deleteTree(parent));
    final profile = Directory(p.join(parent.path, 'profile'))..createSync();
    main = Directory(p.join(parent.path, 'project'))..createSync();
    await _git(main, ['init', '-b', 'trunk']);
    await _git(main, ['commit', '--allow-empty', '-m', 'base']);
    await _git(main, [
      'worktree',
      'add',
      '-b',
      'other',
      p.join(parent.path, 'other'),
    ]);
    final lock = (await ProfileLock.tryAcquire(profile))!;
    addTearDown(lock.release);
    store = Store.open(profile, lock);
    addTearDown(store.close);
    final reader = GitReader(
      shimExecutable: Platform.isWindows ? null : testHostExecutable(),
      timeout: const Duration(hours: 1),
    );
    writer = _HeldWriter(reader);
    refreshed = Completer<WorkspaceRecord>();
    service = WorkspaceService(
      store: store,
      ledger: Ledger(store),
      log: HostLog.open(profile, version: 'test'),
      options: const HostOptions(workspaceCap: 2),
      resolver: WorkspaceResolver(
        faults: HostFaults(),
        timeout: const Duration(hours: 1),
      ),
      reader: reader,
      writer: writer,
      notify: (method, json) {
        final update = WorkspaceChanged.fromJson(json).workspace;
        if (writer.release.isCompleted &&
            !refreshed.isCompleted &&
            update.id == row.id &&
            update.availability == Availability.available) {
          refreshed.complete(update);
        }
      },
    );
    row = (await service.open(main.path)).workspace;
    params = ProjectCreateParams(
      repository: row.membership!.repository!,
      generation: row.generation!,
      base: service
          .probeFor(row.id)!
          .localBranches
          .singleWhere((entry) => entry.branch == 'trunk')
          .handle,
      branch: 'feat/late',
      destination: p.join('${row.path}-wt', 'late'),
    );
  });

  test('E25 base moves after verification', () async {
    final checked = await _git(main, ['rev-parse', 'HEAD']);
    final other = Directory(p.join(parent.path, 'other'));
    await _git(other, ['commit', '--allow-empty', '-m', 'new tip']);
    final moved = await _git(other, ['rev-parse', 'HEAD']);
    writer.afterVerification = () {
      final result = Process.runSync(
        'git',
        ['update-ref', 'refs/heads/trunk', moved, checked],
        workingDirectory: main.path,
        environment: {
          for (final entry in Platform.environment.entries)
            if (!entry.key.toUpperCase().startsWith('GIT_'))
              entry.key: entry.value,
        },
        includeParentEnvironment: false,
      );
      expect(result.exitCode, 0, reason: '${result.stderr}');
    };
    final result = await service.createProject(params);
    expect(result.outcome, ProjectCreateOutcome.opened);
    expect(await _git(main, ['rev-parse', 'refs/heads/trunk']), moved);
    expect(
      await _git(main, ['rev-parse', 'refs/heads/${params.branch}']),
      checked,
    );
    expect(
      await _git(Directory(params.destination), ['rev-parse', 'HEAD']),
      checked,
    );
  });

  test(
    'deadline holds the writer, forget and last open slot until exit',
    () async {
      late void Function() fire;
      final pending = runZoned(
        () => service.createProject(params),
        zoneSpecification: ZoneSpecification(
          createTimer: (self, parent, zone, duration, callback) {
            if (duration == const Duration(seconds: 60)) {
              fire = callback;
              return parent.createTimer(
                zone,
                const Duration(hours: 1),
                callback,
              );
            }
            return parent.createTimer(zone, duration, callback);
          },
        ),
      );
      await writer.started.future;
      try {
        fire();
        final result = await pending;
        expect(result.outcome, ProjectCreateOutcome.unknown);
        expect(result.path, params.destination);
        expect(result.reason, isNotEmpty);
        expect(
          (await service.createProject(params)).outcome,
          ProjectCreateOutcome.refused,
        );
        expect(writer.calls, 1);
        expect(
          () => service.requireForgetGroup(forgetDecision(row, revision: 0)),
          throwsA(
            isA<RpcException>().having(
              (e) => e.reason,
              'reason',
              ErrorCode.busy,
            ),
          ),
        );
        final other = service
            .probeFor(row.id)!
            .worktrees
            .singleWhere((entry) => entry.branch == 'other');
        expect(
          await failureReason(
            () => service.openProject(
              ProjectOpenParams(
                handle: other.handle,
                generation: params.generation,
              ),
            ),
          ),
          ErrorCode.workspaceCap,
        );
        expect(
          await failureReason(() => service.open(parent.path)),
          ErrorCode.workspaceCap,
        );
        expect(service.rows().single.id, row.id);
        expect(service.generationFor(row.id), params.generation);
      } finally {
        writer.release.complete();
      }
      final fresh = await refreshed.future;
      expect(fresh.generation, greaterThan(params.generation));
      expect(service.rows().single.id, row.id);
      final discovered = service
          .probeFor(row.id)!
          .worktrees
          .singleWhere((e) => e.branch == params.branch);
      expect(discovered.path, params.destination);
      final opened = await service.openProject(
        ProjectOpenParams(
          handle: discovered.handle,
          generation: fresh.generation!,
        ),
      );
      expect(opened.workspace.membership!.branch, params.branch);
      expect(writer.calls, 1);
      final full = await service.createProject(
        ProjectCreateParams(
          repository: params.repository,
          generation: opened.workspace.generation!,
          base: service.probeFor(row.id)!.localBranches.first.handle,
          branch: 'another',
          destination: p.join('${row.path}-wt', 'another'),
        ),
      );
      expect(full.outcome, ProjectCreateOutcome.refused);
      expect(full.reason, contains('2'));
      expect(writer.calls, 1);
    },
  );

  test('shutdown waits for the admitted write without reopening it', () async {
    final pending = service.createProject(params);
    await writer.started.future;
    final events = <String>[];
    final shutdown = service.shutdown().then((_) => events.add('shutdown'));
    try {
      final refused = await service.createProject(params);
      expect(refused.outcome, ProjectCreateOutcome.refused);
      expect(refused.reason, contains('shutting down'));
      events.add('release');
    } finally {
      writer.release.complete();
      await shutdown;
    }
    expect(events, ['release', 'shutdown']);
    expect((await pending).outcome, ProjectCreateOutcome.unknown);
    expect(service.rows().single.id, row.id);
    expect(writer.calls, 1);
  });

  test('a different branch is rediscovered but never opened', () async {
    writer.checkoutBranch = 'different';
    final pending = service.createProject(params);
    await writer.started.future;
    writer.release.complete();
    final result = await pending;
    expect(result.outcome, ProjectCreateOutcome.unknown);
    expect(result.gitExitCode, isNull);
    expect(result.path, params.destination);
    expect(service.rows().single.id, row.id);
    final listed = service
        .probeFor(row.id)!
        .worktrees
        .singleWhere((entry) => entry.path == params.destination);
    expect(listed.branch, 'different');
    expect(writer.calls, 1);
  });

  test(
    'verified checkout survives a save failure without automatic retry',
    () async {
      store.execute(
        'CREATE TRIGGER reject_insert BEFORE INSERT ON workspace BEGIN '
        "SELECT RAISE(FAIL, 'save failed'); END",
      );
      final pending = service.createProject(params);
      await writer.started.future;
      writer.release.complete();
      final result = await pending;
      expect(result.outcome, ProjectCreateOutcome.createdNotOpened);
      expect(result.reason, contains('save failed'));
      expect(result.path, params.destination);
      expect(service.rows().single.id, row.id);
      expect(
        service.probeFor(row.id)!.worktrees.map((e) => e.path),
        contains(params.destination),
      );
      expect(writer.calls, 1);
    },
  );
}
