@Timeout(Duration(minutes: 4))
library;

import 'dart:io';

import 'package:domain/domain.dart';
import 'package:host_protocol/host_protocol.dart';
import 'package:process_containment/process_containment.dart';
import 'package:test/test.dart';

import 'support/harness.dart';

void main() {
  setUpAll(buildTestHost);

  late Directory profile;
  late Directory root;
  setUp(() {
    profile = tempDir('project_profile_');
    root = tempDir('project_folders_');
  });
  tearDown(() async {
    await deleteTree(root);
    await deleteTree(profile);
  });

  Directory folder(String name) =>
      Directory(joinPath(root.path, name))..createSync(recursive: true);

  Future<String> git(Directory cwd, List<String> args) async {
    final result = await Process.run(
      'git',
      [
        '-c',
        'user.name=Test',
        '-c',
        'user.email=test@example.invalid',
        '-c',
        'commit.gpgSign=false',
        ...args,
      ],
      workingDirectory: cwd.path,
      environment: {
        'GIT_CONFIG_NOSYSTEM': '1',
        'GIT_CONFIG_GLOBAL': joinPath(root.path, 'no-global'),
      },
    );
    expect(result.exitCode, 0, reason: 'git $args: ${result.stderr}');
    return (result.stdout as String).trim();
  }

  Future<Directory> repo(String name) async {
    final dir = folder(name);
    await git(dir, ['init', '-b', 'trunk']);
    await git(dir, ['commit', '--allow-empty', '-m', 'base']);
    return dir;
  }

  Future<Directory> link(Directory main) async {
    final dir = Directory(joinPath(root.path, 'linked checkout'));
    await git(main, ['worktree', 'add', '-b', 'feature', dir.path]);
    return dir;
  }

  Future<Desktop> start({String? path}) async {
    final desktop = await Desktop.start(
      profile,
      environment: {'KUMIKO_TEST_RESOLVE_TIMEOUT_MS': '600000', 'PATH': ?path},
    );
    addTearDown(desktop.dispose);
    await desktop.waitState();
    return desktop;
  }

  Future<WorkspaceRecord> open(Desktop desktop, Directory dir) async =>
      (await desktop.openWorkspace(dir.path)).workspace;

  Future<WorkspaceRecord> settled(Desktop desktop, String id) async =>
      (await desktop.waitChange(
        id,
        where: (w) => w.availability != Availability.checking,
      )).workspace;

  Future<void> waitHeld(Desktop desktop, String path) => eventually(
    () async {
      final stats =
          await desktop.connection.request('test/agent.stats', {}) as Json;
      return (stats['heldResolutions'] as Json)[path] == 1;
    },
    within: const Duration(minutes: 2),
    reason: 'resolution not held for $path',
  );

  void standalone(WorkspaceRecord row, Availability availability) {
    expect(row.availability, availability);
    expect(row.generation, isNotNull);
    expect(row.generation!, isPositive);
    expect(row.membership?.kind, ProjectRowKind.standalone);
    expect(row.membership!.group, isNotEmpty);
    expect(row.membership!.checkout, isNull);
    expect(row.membership!.repository, isNull);
    expect(row.membership!.branch, isNull);
    expect(
      row.reason,
      availability == Availability.available ? isNull : isNotEmpty,
    );
  }

  PaneNode pane(String id, String workspace) => PaneNode(
    id: id,
    kind: 'workspace-overview',
    workspace: workspace,
    item: workspace,
  );

  WorkbenchDocument overview(String id) => const WorkbenchDocument.initial()
      .openTab(id, pane('overview', id), tabId: 'tab')
      .document!
      .select(id);

  test('E1 Open a checkout', () async {
    final dir = await repo('main checkout');
    final alias = Link(joinPath(root.path, 'alias'))..createSync(dir.path);
    final marker = File(joinPath(root.path, 'hook-ran'));
    final hook = File(joinPath(dir.path, '.git/hooks/fsmonitor-test'))
      ..writeAsStringSync('#!/bin/sh\necho ran > "../hook-ran"\n');
    if (!Platform.isWindows) chmodPath(hook.path, 0x1c0);
    await git(dir, ['config', 'core.fsmonitor', hook.path]);
    final before = await git(dir, ['worktree', 'list', '--porcelain']);
    final refs = await git(dir, ['show-ref']);
    final desktop = await start();
    final row = await open(desktop, dir);
    final again = await desktop.openWorkspace(alias.path);
    expect(again.existing, isTrue);
    expect(again.workspace.id, row.id);
    expect(row.identity, (directoryIdentity(dir.path) as ResolvedDirectory).id);
    expect(row.availability, Availability.available);
    expect(row.membership?.kind, ProjectRowKind.main);
    expect(row.membership!.branch, 'trunk');
    expect(row.membership!.repository, isNotEmpty);
    expect(row.membership!.checkout, isNotEmpty);
    expect(again.workspace.membership!.group, row.membership!.group);
    expect(again.workspace.generation, greaterThan(row.generation!));
    expect(await git(dir, ['worktree', 'list', '--porcelain']), before);
    expect(await git(dir, ['show-ref']), refs);
    expect(marker.existsSync(), isFalse);
    expect(LedgerView(profile).workspaces().single['id'], row.id);
  });

  test('E2 Directory is not a repository', () async {
    final plain = folder('plain');
    final desktop = await start();
    final row = await open(desktop, plain);
    standalone(row, Availability.available);
    expect(plain.listSync(), isEmpty);
    expect(LedgerView(profile).workspaces().single['id'], row.id);
  });

  test('E4 Directory missing at reopen', () async {
    final main = await repo('main');
    final linked = await link(main);
    final plain = folder('plain');
    final desktop = await start();
    final parent = await open(desktop, main);
    final child = await open(desktop, linked);
    final other = await open(desktop, plain);
    final saved = overview(child.id);
    await desktop.saveWorkbench(workbenchToJson(saved), 1);
    await desktop.session.quit();
    linked.deleteSync(recursive: true);
    plain.deleteSync();
    await desktop.restart();
    await desktop.waitState();
    final load = await desktop.loadWorkbench();
    expect(
      load.workspaces.map((r) => r.availability),
      everyElement(Availability.checking),
    );
    expect(load.workbench, workbenchToJson(saved));
    final gone = await settled(desktop, child.id);
    expect(gone.path, child.path);
    expect(gone.identity, child.identity);
    standalone(gone, Availability.unavailable);
    final reloaded = await desktop.loadWorkbench();
    expect(
      reloaded.workspaces.singleWhere((r) => r.id == child.id).toJson(),
      gone.toJson(),
    );
    standalone(await settled(desktop, other.id), Availability.unavailable);
    expect(
      (await settled(desktop, parent.id)).availability,
      Availability.available,
    );
    expect((await desktop.listWorkspaces()).workspaces.map((r) => r.id), [
      parent.id,
      child.id,
      other.id,
    ]);
  });

  test('E5 Older check finishes after a newer one', () async {
    final dir = await repo('replace');
    final desktop = await start();
    final row = await open(desktop, dir);
    await desktop.session.quit();
    await desktop.restart();
    await desktop.waitState();
    await desktop.resolveFault(row.path, hang: true);
    await desktop.loadWorkbench();
    await waitHeld(desktop, row.path);
    dir.renameSync('${dir.path}_old');
    final replacement = folder('replace');
    final latest = (await desktop.checkWorkspace(row.id)).workspace;
    await desktop.releaseResolve(row.path);
    expect(
      latest.identity,
      (directoryIdentity(replacement.path) as ResolvedDirectory).id,
    );
    expect(latest.identity, isNot(row.identity));
    standalone(latest, Availability.available);
    // Await a stale RPC too: its reply is a barrier after the held worker returns.
    await desktop.resolveFault(row.path, hang: true);
    final older = desktop.checkWorkspace(row.id);
    await waitHeld(desktop, row.path);
    final checking = (await desktop.listWorkspaces()).workspaces.single;
    expect(checking.availability, Availability.checking);
    expect(checking.membership, isNull);
    expect(checking.seq, greaterThan(latest.seq));
    final changed = await desktop.waitChange(
      row.id,
      where: (w) => w.seq == checking.seq,
    );
    expect(changed.workspace.availability, Availability.checking);
    replacement.renameSync('${dir.path}_plain');
    Directory('${dir.path}_old').renameSync(dir.path);
    final newer = (await desktop.checkWorkspace(row.id)).workspace;
    await desktop.releaseResolve(row.path);
    expect((await older).workspace.toJson(), newer.toJson());
    expect(newer.identity, row.identity);
    expect(newer.seq, greaterThan(checking.seq));
    expect(newer.membership?.kind, ProjectRowKind.main);
    expect(
      (await desktop.listWorkspaces()).workspaces.single.toJson(),
      newer.toJson(),
    );
    expect(LedgerView(profile).workspaces().single['identity'], row.identity);
  });

  test('E6 Check finishes after its timeout', () async {
    final dir = await repo('late');
    final desktop = await start();
    final row = await open(desktop, dir);
    dir.renameSync('${dir.path}_old');
    folder('late');
    await desktop.resolveFault(row.path, hang: true);
    final pending = desktop.checkWorkspace(row.id);
    await waitHeld(desktop, row.path);
    await desktop.connection.request('test/resolve.expire', {'path': row.path});
    final expired = (await pending).workspace;
    await desktop.releaseResolve(row.path);
    await eventually(
      () async {
        final stats =
            await desktop.connection.request('test/agent.stats', {}) as Json;
        return stats['hungResolutions'] == 0;
      },
      within: const Duration(minutes: 2),
      reason: 'late worker did not return',
    );
    standalone(expired, Availability.unavailable);
    expect(expired.reason, 'not answering');
    expect(expired.identity, row.identity);
    expect(
      (await desktop.listWorkspaces()).workspaces.single.toJson(),
      expired.toJson(),
    );
    expect(LedgerView(profile).workspaces().single['identity'], row.identity);
  });

  test('E7 Directory back', () async {
    final main = await repo('main');
    final linked = await link(main);
    final desktop = await start();
    final parent = await open(desktop, main);
    final child = await open(desktop, linked);
    await desktop.saveWorkbench(workbenchToJson(overview(child.id)), 1);
    final away = linked.renameSync('${linked.path}_away');
    final missing = (await desktop.checkWorkspace(child.id)).workspace;
    standalone(missing, Availability.unavailable);
    away.renameSync(linked.path);
    final back = (await desktop.checkWorkspace(child.id)).workspace;
    expect(back.id, child.id);
    expect(back.generation, greaterThan(missing.generation!));
    expect(back.availability, Availability.available);
    expect(back.membership!.group, parent.membership!.group);
    expect(back.membership!.checkout, child.membership!.checkout);
    expect(
      (await desktop.loadWorkbench()).workbench,
      workbenchToJson(overview(child.id)),
    );
  });

  test('E8 Git is unavailable across restarts', () async {
    final plain = folder('plain');
    final main = await repo('main');
    final desktop = await start();
    final first = await open(desktop, plain);
    final second = await open(desktop, main);
    await desktop.session.quit();
    final withoutGit = await start(path: folder('empty-path').path);
    await withoutGit.loadWorkbench();
    for (final id in [first.id, second.id]) {
      final failed = await settled(withoutGit, id);
      standalone(failed, Availability.unavailable);
      expect(failed.reason!.toLowerCase(), contains('git'));
    }
    standalone(await open(withoutGit, folder('new')), Availability.unavailable);
    await withoutGit.session.quit();
    final config = File(joinPath(main.path, '.git/config'));
    final original = config.readAsBytesSync();
    await git(main, ['config', 'core.repositoryformatversion', '999']);
    final restored = await start();
    await restored.loadWorkbench();
    standalone(await settled(restored, first.id), Availability.available);
    standalone(await settled(restored, second.id), Availability.unavailable);
    config.writeAsBytesSync(original);
    final back = (await restored.checkWorkspace(second.id)).workspace;
    expect(back.availability, Availability.available);
    expect(back.membership?.kind, ProjectRowKind.main);
  });

  test('E11 Open a subfolder in an unseen linked checkout', () async {
    final main = await repo('main');
    final linked = await link(main);
    final sub = Directory(joinPath(linked.path, 'packages/host'))
      ..createSync(recursive: true);
    final desktop = await start();
    final folderRow = await open(desktop, sub);
    expect(folderRow.membership?.kind, ProjectRowKind.folder);
    expect(folderRow.membership!.relativePath, 'packages/host');
    expect(folderRow.membership!.branch, 'feature');
    expect(LedgerView(profile).workspaces().single['id'], folderRow.id);
    final rootRow = await open(desktop, linked);
    final mainRow = await open(desktop, main);
    expect(rootRow.id, isNot(folderRow.id));
    expect(rootRow.membership!.kind, ProjectRowKind.worktree);
    expect(rootRow.membership!.checkout, folderRow.membership!.checkout);
    expect(rootRow.membership!.group, mainRow.membership!.group);
    expect(rootRow.membership!.checkout, isNot(mainRow.membership!.checkout));
    expect((await open(desktop, linked)).id, rootRow.id);
    final load = await desktop.loadWorkbench();
    expect(load.workbench['surfaces'], isEmpty);
    expect(load.workspaces.map((r) => r.id), [
      folderRow.id,
      rootRow.id,
      mainRow.id,
    ]);
  });

  test('E12 Already open main checkout', () async {
    final main = await repo('main');
    final linked = await link(main);
    final desktop = await start();
    final parent = await open(desktop, main);
    final split = overview(parent.id)
        .splitPane(
          'overview',
          SplitDirection.horizontal,
          pane('second', parent.id),
          splitId: 'split',
        )
        .document!;
    await desktop.saveWorkbench(workbenchToJson(split), 1);
    final child = await open(desktop, linked);
    final both = split
        .openTab(child.id, pane('child', child.id), tabId: 'linked')
        .document!;
    await desktop.saveWorkbench(workbenchToJson(both), 2);
    await desktop.session.quit();
    await desktop.restart();
    await desktop.waitState();
    final load = await desktop.loadWorkbench();
    expect(load.workbench, workbenchToJson(both));
    await settled(desktop, parent.id);
    await settled(desktop, child.id);
    final rows = (await desktop.listWorkspaces()).workspaces;
    expect(rows.map((r) => r.id), [parent.id, child.id]);
    expect(rows.first.membership?.kind, ProjectRowKind.main);
    expect(rows.last.membership!.group, rows.first.membership!.group);
    expect(rows.last.generation, rows.first.generation);
    expect((await open(desktop, main)).id, parent.id);
  });

  test('E13 Nested repository and submodule', () async {
    final main = await repo('main');
    final nested = await repo('main/nested');
    final upstream = await repo('upstream');
    await git(main, [
      '-c',
      'protocol.file.allow=always',
      'submodule',
      'add',
      upstream.path,
      'module',
    ]);
    final desktop = await start();
    final rows = [
      await open(desktop, main),
      await open(desktop, nested),
      await open(desktop, Directory(joinPath(main.path, 'module'))),
    ];
    expect(
      rows.map((r) => r.membership?.kind),
      everyElement(ProjectRowKind.main),
    );
    expect(rows.map((r) => r.membership!.repository).toSet(), hasLength(3));
    expect(rows.map((r) => r.membership!.group).toSet(), hasLength(3));
  });

  test('E14 Cannot verify the containing checkout', () async {
    final main = await repo('main');
    final sub = folder('main/sub');
    final desktop = await start();
    final parent = await open(desktop, main);
    final child = await open(desktop, sub);
    final saved = overview(child.id);
    await desktop.saveWorkbench(workbenchToJson(saved), 1);
    File(joinPath(sub.path, '.git')).writeAsStringSync('gitdir: ../broken\n');
    final failed = (await desktop.checkWorkspace(child.id)).workspace;
    standalone(failed, Availability.unavailable);
    expect(failed.path, child.path);
    expect(failed.membership!.group, isNot(parent.membership!.group));
    expect(
      (await desktop.listWorkspaces()).workspaces.first.availability,
      Availability.available,
    );
    expect((await desktop.loadWorkbench()).workbench, workbenchToJson(saved));
  });

  test('E15 No ordinary main folder', () async {
    final main = await repo('main');
    final bare = Directory(joinPath(root.path, 'bare.git'));
    final linked = Directory(joinPath(root.path, 'detached'));
    await git(main, ['clone', '--bare', main.path, bare.path]);
    await git(bare, ['worktree', 'add', '--detach', linked.path, 'HEAD']);
    final head = await git(linked, ['rev-parse', 'HEAD']);
    final desktop = await start();
    final row = await open(desktop, linked);
    expect(row.availability, Availability.available);
    expect(row.membership?.kind, ProjectRowKind.worktree);
    expect(row.membership!.branch, isNull);
    expect(row.membership!.commit, head);
    standalone(await open(desktop, bare), Availability.unavailable);
    expect((await desktop.listWorkspaces()).workspaces.first.id, row.id);
  });
}
