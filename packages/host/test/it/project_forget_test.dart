@Timeout(Duration(minutes: 4))
library;

import 'dart:io';

import 'package:domain/domain.dart';
import 'package:host_protocol/host_protocol.dart';
import 'package:test/test.dart';

import 'support/harness.dart';
import 'support/terminal_support.dart';

void main() {
  setUpAll(buildTestHost);
  late Directory profile;
  late Directory root;
  late Desktop desktop;

  setUp(() async {
    profile = tempDir('forget_profile_');
    root = tempDir('forget_root_');
    addTearDown(() => deleteTree(profile));
    addTearDown(() => deleteTree(root));
    desktop = await Desktop.start(
      profile,
      environment: {'KUMIKO_TEST_RESOLVE_TIMEOUT_MS': '600000'},
      helloTimeout: const Duration(minutes: 2),
    );
    addTearDown(desktop.dispose);
    await desktop.waitState(within: const Duration(minutes: 2));
    await desktop.loadWorkbench();
  });

  Directory folder(String name) =>
      Directory(joinPath(root.path, name))..createSync();
  Future<WorkspaceRecord> open(Directory dir) async =>
      (await desktop.openWorkspace(dir.path)).workspace;

  Future<void> waitHeld(String path) => eventually(
    () async {
      final stats =
          await desktop.connection.request('test/agent.stats', {}) as Json;
      return (stats['heldResolutions'] as Json)[path] == 1;
    },
    within: const Duration(minutes: 2),
    reason: 'resolution not held for $path',
  );

  Future<WorkbenchLoadResult> reopen() async {
    await desktop.restart();
    await desktop.waitState(within: const Duration(minutes: 2));
    final pending = await desktop.loadWorkbench();
    for (final row in pending.workspaces) {
      await desktop.waitChange(
        row.id,
        where: (w) => w.availability != Availability.checking,
      );
    }
    return desktop.loadWorkbench();
  }

  test('E20 Unreadable saved copy', () async {
    final gone = folder('gone');
    final missing = await open(gone);
    final other = await open(folder('other'));
    final saved = const WorkbenchDocument.initial()
        .openTab(
          other.id,
          PaneNode(
            id: 'p',
            kind: 'workspace-overview',
            workspace: other.id,
            item: other.id,
          ),
          tabId: 't',
        )
        .document!
        .select(other.id);
    await desktop.saveWorkbench(
      workbenchToJson(saved),
      3,
      hiddenPanels: [other.id, missing.id],
    );
    await desktop.session.quit();
    gone.deleteSync();
    await withStore(profile, (store) {
      store.execute('INSERT INTO surface VALUES (?, ?, ?, ?)', [
        missing.id,
        'broken',
        'cannot read layout',
        'then',
      ]);
      store.execute(
        "INSERT INTO agent_session VALUES ('session', 'claude', NULL, 'acp', "
        "'1', 'native', 'coding', 'local', ?, ?, ?, 'then', 'then', NULL, NULL)",
        [missing.path, missing.identity, missing.id],
      );
    });
    final loaded = await reopen();
    final row = loaded.workspaces.singleWhere((w) => w.id == missing.id);
    expect(row.availability, Availability.unavailable);
    expect(loaded.unreadable.single.workspace, missing.id);
    expect(
      await failureReason(
        () => desktop.forgetProject(forgetDecision(row, revision: 3)),
      ),
      ErrorCode.staleGeneration,
    );
    final intact = await desktop.loadWorkbench();
    expect(intact.unreadable.single.workspace, missing.id);
    expect(intact.revision, 3);
    expect(
      (await desktop.preferences(3)).hiddenPanels,
      unorderedEquals([other.id, missing.id]),
    );
    final result = await desktop.forgetProject(
      forgetDecision(row, revision: 3, acknowledgedUnreadable: [missing.id]),
    );
    expect(result.generation, row.generation);
    expect(result.removed, [missing.id]);
    expect(result.selected, other.id);
    expect(result.revision, 4);
    await desktop.session.quit();
    await withStore(profile, (store) {
      expect(store.select('SELECT id FROM surface').single['id'], other.id);
      final history = store.select('SELECT * FROM agent_session').single;
      expect(history['native_session_id'], 'native');
      expect(history['workspace_id'], missing.id);
      expect(history['target_identity'], missing.identity);
      expect(history['target_path'], missing.path);
    });
    final restored = await reopen();
    expect(restored.workspaces.single.id, other.id);
    expect(restored.unreadable, isEmpty);
    expect(restored.workbench, workbenchToJson(saved));
    expect((await desktop.preferences(4)).hiddenPanels, [other.id]);
    expect(gone.existsSync(), isFalse);
  });

  test('E22 Removal during a check', () async {
    final main = folder('main');
    final linked = Directory(joinPath(root.path, 'linked checkout'));
    Future<String> git(List<String> args) async {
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
        workingDirectory: main.path,
        environment: {
          'GIT_CONFIG_NOSYSTEM': '1',
          'GIT_CONFIG_GLOBAL': joinPath(root.path, 'no-global'),
        },
      );
      expect(result.exitCode, 0, reason: 'git $args: ${result.stderr}');
      return result.stdout as String;
    }

    await git(['init', '-b', 'trunk']);
    await git(['commit', '--allow-empty', '-m', 'base']);
    await git(['worktree', 'add', '-b', 'feature', linked.path]);
    final listing = await git(['worktree', 'list', '--porcelain']);
    final refs = await git(['show-ref']);
    final file = File(joinPath(linked.path, 'mine'))
      ..writeAsStringSync('my edits');
    final parent = await open(main);
    final child = await open(linked);
    final ids = [child.id, parent.id];
    final saved = const WorkbenchDocument.initial().select(child.id);
    await desktop.saveWorkbench(workbenchToJson(saved), 5, hiddenPanels: ids);
    await desktop.session.quit();
    await withStore(profile, (store) {
      store.execute('INSERT INTO surface VALUES (?, ?, ?, ?)', [
        child.id,
        'original bytes',
        'broken',
        'then',
      ]);
      store.execute('''
CREATE TRIGGER fail_second BEFORE DELETE ON workspace
WHEN (SELECT COUNT(*) FROM workspace) = 1
BEGIN SELECT RAISE(ABORT, 'second deletion failed'); END''');
    });
    ProjectForgetParams decision(WorkbenchLoadResult loaded) => forgetDecision(
      loaded.workspaces.first,
      revision: 5,
      ids: ids,
      acknowledgedUnreadable: [child.id],
    );
    final before = await reopen();
    expect(
      await failureReason(() => desktop.forgetProject(decision(before))),
      ErrorCode.storeError,
    );
    final rolledBack = await desktop.loadWorkbench();
    expect(
      rolledBack.workspaces.map((r) => r.toJson()),
      before.workspaces.map((r) => r.toJson()),
    );
    expect(rolledBack.workbench, workbenchToJson(saved));
    expect(rolledBack.revision, 5);
    expect(rolledBack.unreadable.single.workspace, child.id);
    expect((await desktop.preferences(5)).hiddenPanels, unorderedEquals(ids));
    await desktop.session.quit();
    await withStore(profile, (store) {
      expect(
        store.select('SELECT layout FROM surface').single['layout'],
        'original bytes',
      );
      store.execute('DROP TRIGGER fail_second');
    });
    final loaded = await reopen();
    // Both resolutions must remain pending: a published newer generation
    // would correctly invalidate the decision instead of allowing removal.
    for (final row in loaded.workspaces) {
      await desktop.resolveFault(row.path, hang: true);
    }
    final check = failureReason(() => desktop.checkWorkspace(parent.id));
    for (final row in loaded.workspaces) {
      await waitHeld(row.path);
    }
    final removed = await desktop.forgetProject(decision(loaded));
    expect(removed.removed, unorderedEquals(ids));
    expect(removed.selected, isNull);
    expect(removed.revision, 6);
    for (final row in loaded.workspaces) {
      await desktop.releaseResolve(row.path);
    }
    expect(await check, ErrorCode.unknownWorkspace);
    for (final id in ids) {
      expect(
        desktop.changesOf(id).last.workspace.availability,
        Availability.checking,
      );
    }
    expect((await desktop.listWorkspaces()).workspaces, isEmpty);
    await desktop.session.quit();
    final restored = await reopen();
    expect(restored.workspaces, isEmpty);
    expect(
      restored.workbench,
      workbenchToJson(const WorkbenchDocument.initial()),
    );
    expect(restored.revision, 6);
    expect((await desktop.preferences(6)).hiddenPanels, isEmpty);
    expect(file.readAsStringSync(), 'my edits');
    expect(await git(['show-ref']), refs);
    expect(await git(['worktree', 'list', '--porcelain']), listing);
  });

  test(
    'pending and live launches block forget even without a saved tab',
    () async {
      final row = await open(folder('shell'));
      final decision = forgetDecision(row, revision: 0);
      final shell = await desktop.saveFixtureProfile();
      await desktop.resolveFault(row.path, hang: true);
      final opening = desktop.openTerminal(shell.id, workspaceId: row.id);
      await waitHeld(row.path);
      final pending = await failureReason(
        () => desktop.forgetProject(decision),
      );
      await desktop.releaseResolve(row.path);
      final terminal = await opening;
      expect(pending, ErrorCode.workspaceInUse);
      await terminal.waitForText('READY;', within: const Duration(minutes: 2));
      expect(
        await failureReason(() => desktop.forgetProject(decision)),
        ErrorCode.workspaceInUse,
      );
      await terminal.close();
      await terminal.waitExited(within: const Duration(minutes: 2));
      expect((await desktop.forgetProject(decision)).removed, [row.id]);
    },
  );
}
