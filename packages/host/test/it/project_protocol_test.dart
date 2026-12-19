import 'dart:convert';
import 'dart:io';

import 'package:domain/domain.dart';
import 'package:host/src/project_page.dart';
import 'package:host/src/workbench_store.dart';
import 'package:host_protocol/host_protocol.dart';
import 'package:test/test.dart';

import '../store/frame_snapshot.dart';
import 'support/harness.dart';

int _bytes(Object value) => utf8.encode(jsonEncode(value)).length;

void main() {
  setUpAll(buildTestHost);

  late Directory profile;
  setUp(() => profile = tempDir('project_protocol_'));
  tearDown(() => deleteTree(profile));

  Future<Desktop> start({Set<String> capabilities = testCapabilities}) async {
    final desktop = await Desktop.start(
      profile,
      capabilities: capabilities,
      helloTimeout: const Duration(minutes: 2),
    );
    addTearDown(desktop.dispose);
    return desktop;
  }

  Future<String> gitIn(Directory root, List<String> args) async {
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
      workingDirectory: root.path,
      environment: {
        for (final entry in Platform.environment.entries)
          if (!entry.key.toUpperCase().startsWith('GIT_'))
            entry.key: entry.value,
        'GIT_CONFIG_NOSYSTEM': '1',
        'GIT_CONFIG_GLOBAL': joinPath(root.path, 'no-global'),
      },
      includeParentEnvironment: false,
    );
    expect(result.exitCode, 0, reason: 'git $args: ${result.stderr}');
    return (result.stdout as String).trim();
  }

  test('P1 Discovery spans replies', () async {
    final root = tempDir('paged_project_');
    addTearDown(() => deleteTree(root));
    Future<String> git(List<String> args) => gitIn(root, args);
    await git(['init', '-b', 'trunk']);
    await git(['commit', '--allow-empty', '-m', 'base']);
    final tip = await git(['rev-parse', 'HEAD']);
    final names = [
      for (var i = 0; i < 300; i++) 'topic/${i.toString().padLeft(3, '0')}',
    ];
    File(joinPath(root.path, '.git/packed-refs')).writeAsStringSync(
      [
        for (final name in names) '$tip refs/heads/$name\n',
        '$tip refs/remotes/origin/not-a-base\n',
        '$tip refs/tags/not-a-base\n',
      ].join(),
    );
    final desktop = await start();
    await desktop.waitState();
    final row = (await desktop.openWorkspace(root.path)).workspace;
    final generation = row.generation!;
    // Exercise the host's actual pager with paths longer than the platform
    // can create. The same generation and control connection remain live.
    final entries = [
      for (var i = 0; i < 300; i++)
        ProjectListEntry(
          handle: 'checkout-$i',
          path: '/${'x' * 4092}${i.toString().padLeft(3, '0')}',
          commit: tip,
        ),
    ];
    expect(
      _bytes([for (final entry in entries) entry.toJson()]),
      greaterThan(maxControlMessage),
    );
    final paths = <String?>[];
    String? next;
    do {
      final result = projectPage(
        ProjectListParams(
          repository: row.membership!.repository!,
          generation: generation,
          kind: ProjectListKind.worktrees,
          cursor: next,
        ),
        entries,
      );
      final raw = result.toJson();
      expect(_bytes(raw), lessThanOrEqualTo(maxProjectPageBytes));
      final decoded = ProjectListResult.fromJson(raw);
      expect(decoded.generation, generation);
      paths.addAll(decoded.entries.map((entry) => entry.path));
      next = decoded.nextCursor;
      expect((await desktop.listWorkspaces()).workspaces.single.id, row.id);
    } while (next != null);
    expect(paths, entries.map((entry) => entry.path));
    Future<ProjectListResult> page(ProjectListKind kind, String? cursor) async {
      final params = ProjectListParams(
        repository: row.membership!.repository!,
        generation: generation,
        kind: kind,
        cursor: cursor,
      );
      final raw = await desktop.connection.request(
        Method.projectList,
        params.toJson(),
      ) as Json;
      expect(_bytes(raw), lessThanOrEqualTo(maxProjectPageBytes));
      final result = ProjectListResult.fromJson(raw);
      expect(result.generation, generation);
      expect(result.entries.length, lessThanOrEqualTo(maxProjectPageEntries));
      return result;
    }

    final branches = <ProjectListEntry>[];
    String? cursor;
    final cursors = <String>{};
    do {
      final pending = page(ProjectListKind.localBranches, cursor);
      final unrelated = desktop.listWorkspaces();
      final result = await pending;
      expect((await unrelated).workspaces.single.id, row.id);
      branches.addAll(result.entries);
      cursor = result.nextCursor;
      if (cursor != null) expect(cursors.add(cursor), isTrue);
    } while (cursor != null);
    expect(branches.map((e) => e.branch), [...names, 'trunk']);
    expect(branches.map((e) => e.commit), everyElement(tip));
    expect(branches.map((e) => e.handle).toSet(), hasLength(branches.length));
    expect(
      await failureReason(() => page(ProjectListKind.worktrees, cursors.first)),
      ErrorCode.staleGeneration,
    );
    await desktop.checkWorkspace(row.id);
    expect(
      await failureReason(
        () => page(ProjectListKind.localBranches, cursors.first),
      ),
      ErrorCode.staleGeneration,
    );
    expect(LedgerView(profile).workspaces().single['id'], row.id);
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('P4 Verified open', () async {
    final parent = tempDir('verified_project_');
    addTearDown(() => deleteTree(parent));
    final main = Directory(joinPath(parent.path, 'main'))..createSync();
    await gitIn(main, ['init', '-b', 'trunk']);
    await gitIn(main, ['commit', '--allow-empty', '-m', 'base']);
    final desktop = await start();
    final source = (await desktop.openWorkspace(main.path)).workspace;
    final repository = source.membership!.repository!;
    final branches = ProjectListResult.fromJson(
      await desktop.connection.request(
        Method.projectList,
        ProjectListParams(
          repository: repository,
          generation: source.generation!,
          kind: ProjectListKind.localBranches,
        ).toJson(),
      ) as Json,
    );
    final path = joinPath('${source.path}-wt', 'search');
    final params = ProjectCreateParams(
      repository: repository,
      generation: source.generation!,
      base: branches.entries.single.handle,
      branch: 'feat/search',
      destination: path,
    );
    final result = ProjectCreateResult.fromJson(
      await desktop.connection.request(Method.projectCreate, params.toJson())
          as Json,
    );
    expect(result.generation, params.generation);
    expect(result.outcome, ProjectCreateOutcome.opened, reason: result.reason);
    expect(result.path, path);
    expect(result.opened!.existing, isFalse);
    final saved = result.opened!.workspace;
    expect(saved.path, path);
    expect(saved.membership!.repository, repository);
    expect(saved.membership!.kind, ProjectRowKind.worktree);
    expect(saved.membership!.checkout, isNot(source.membership!.checkout));
    expect(saved.membership!.branch, params.branch);
    expect(saved.membership!.commit, branches.entries.single.commit);
    final row = LedgerView(profile)
        .workspaces()
        .singleWhere((row) => row['id'] == saved.id);
    expect(row['identity'], saved.identity);
    expect(row['path'], path);
    final reopened = (await desktop.openWorkspace(path)).workspace;
    expect(reopened.id, saved.id);
    expect(reopened.membership!.checkout, saved.membership!.checkout);
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('P5 Stale removal', () async {
    final root = tempDir('forget_project_');
    addTearDown(() => deleteTree(root));
    await gitIn(root, ['init', '-b', 'trunk']);
    await gitIn(root, ['commit', '--allow-empty', '-m', 'base']);
    final sub = Directory(joinPath(root.path, 'child'))..createSync();
    final desktop = await start();
    await desktop.waitState();
    await desktop.loadWorkbench();
    final first = (await desktop.openWorkspace(root.path)).workspace;
    final child = (await desktop.openWorkspace(sub.path)).workspace;
    final ids = [first.id, child.id];
    expect(child.membership!.group, first.membership!.group);
    final rows = LedgerView(profile).workspaces();

    Future<void> refuse(ProjectForgetParams decision, String reason) async {
      expect(
        await failureReason(() => desktop.forgetProject(decision)),
        reason,
      );
      expect(LedgerView(profile).workspaces(), rows);
    }

    // Joining changed both the generation and the exact membership. Check
    // them independently so neither can stand in for the other.
    await refuse(forgetDecision(first, revision: 0), ErrorCode.staleGeneration);
    await refuse(
      forgetDecision(first, revision: 0, ids: ids),
      ErrorCode.staleGeneration,
    );
    await refuse(forgetDecision(child, revision: 0), ErrorCode.staleGeneration);
    await refuse(
      forgetDecision(child, revision: 0, ids: [child.id, 'stranger']),
      ErrorCode.staleGeneration,
    );
    final old = forgetDecision(child, revision: 0, ids: ids);
    final selected = const WorkbenchDocument.initial().select(child.id);
    await desktop.saveWorkbench(
      workbenchToJson(selected),
      1,
      hiddenPanels: ids,
    );
    await refuse(old, ErrorCode.staleRevision);
    await refuse(
      forgetDecision(
        child,
        revision: 1,
        ids: ids,
        acknowledgedUnreadable: [first.id],
      ),
      ErrorCode.staleGeneration,
    );
    final withTab = selected
        .openTab(
          child.id,
          PaneNode(
            id: 'p',
            kind: 'workspace-overview',
            workspace: child.id,
            item: child.id,
          ),
          tabId: 't',
        )
        .document!;
    await desktop.saveWorkbench(workbenchToJson(withTab), 2, hiddenPanels: ids);
    await refuse(
      forgetDecision(child, revision: 2, ids: ids),
      ErrorCode.workspaceInUse,
    );
    final after = await desktop.loadWorkbench();
    expect(after.revision, 2);
    expect(after.workbench, workbenchToJson(withTab));
    expect((await desktop.preferences(2)).hiddenPanels, unorderedEquals(ids));
  }, timeout: const Timeout(Duration(minutes: 3)));

  group('P2 Stale or incompatible peer', () {
    test('a version 2 peer cannot start a session', () async {
      final host = await RawHost.start(
        profile,
        versions: const VersionRange(2, 2),
      );
      addTearDown(host.dispose);
      expect(await failureReason(host.hello), ErrorCode.incompatibleVersion);
      expect(host.connection.negotiated, isNull);
    });

    test('workbench alone cannot read or change the frame', () async {
      final desktop = await start(capabilities: {Capability.workbench});
      final empty = workbenchToJson(const WorkbenchDocument.initial());
      expect(
        await failureReason(() => desktop.saveWorkbench(empty, 1)),
        ErrorCode.methodNotAvailable,
      );
      expect(
        await failureReason(desktop.loadWorkbench),
        ErrorCode.methodNotAvailable,
      );
      expect(
        await failureReason(() => desktop.preferences(0)),
        ErrorCode.methodNotAvailable,
      );
      expect(
        await failureReason(() => desktop.openWorkspace(profile.path)),
        ErrorCode.methodNotAvailable,
      );
      expect(LedgerView(profile).workspaces(), isEmpty);
    });

    test('an invalid discovery generation cannot change the tree', () async {
      final desktop = await start();
      final before = await desktop.loadWorkbench();
      expect(
        await failureReason(
          () => desktop.connection.request(Method.projectList, {
            'repository': 'r',
            'kind': 'worktrees',
            'generation': -1,
          }),
        ),
        ErrorCode.invalidParams,
      );
      final after = await desktop.loadWorkbench();
      expect(after.revision, before.revision);
      expect(after.workspaces, isEmpty);
      expect(after.workbench, before.workbench);
    });
  });

  test('P3 Preferences load separately', () async {
    // Escaped paths fill the space between the snapshot and control limits.
    final hidden = ['A', for (var i = 1; i < 30; i++) '$i'.padLeft(60, '0')];
    await withStore(profile, (store) {
      for (var i = 0; i < hidden.length; i++) {
        final path =
            '${'\u0001' * (maxPathBytes - 2)}${i.toString().padLeft(2, '0')}';
        store.execute('INSERT INTO workspace VALUES (?, ?, ?, ?, ?)', [
          hidden[i],
          path,
          'identity-$i',
          'folder-$i',
          'x',
        ]);
      }
    });
    final desktop = await start();
    await desktop.loadWorkbench();
    // Size both replies with the same settled membership. Otherwise checks
    // finishing during the save can push the layout over the frame limit.
    for (final id in hidden) {
      await desktop.waitChange(
        id,
        where: (w) => w.availability != Availability.checking,
      );
    }
    final initial = await desktop.loadWorkbench();
    expect((await desktop.preferences(initial.revision)).hiddenPanels, isEmpty);
    // Leave room for the revision, but not the preferences.
    final padding =
        loadAnswerBudget -
        _bytes(initial.toJson()) +
        _bytes(initial.workbench) -
        _bytes(snapshot(tabs: 100)) -
        128;
    final full = snapshot(tabs: 100, padding: padding);
    expect(_bytes(full), lessThanOrEqualTo(maxWorkbenchBytes));
    final revision = initial.revision + 1;
    await desktop.saveWorkbench(full, revision, hiddenPanels: hidden);
    final reply =
        await desktop.connection.request(Method.workbenchLoad, {}) as Json;
    expect(reply, isNot(contains('hiddenPanels')));
    final size = _bytes(reply);
    expect(size, lessThanOrEqualTo(loadAnswerBudget));
    expect(size + _bytes(hidden), greaterThan(maxControlMessage));
    final loaded = WorkbenchLoadResult.fromJson(reply);
    expect(loaded.unreadable, isEmpty);
    expect(loaded.workbench, full);
    expect(loaded.revision, revision);

    await expectLater(
      desktop.preferences(initial.revision),
      throwsA(
        isA<RpcException>()
            .having((e) => e.reason, 'reason', ErrorCode.staleRevision)
            .having(storedRevisionOf, 'stored revision', revision),
      ),
    );
    final fresh = await desktop.loadWorkbench();
    expect(fresh.workbench, full);
    final preferences = await desktop.preferences(fresh.revision);
    expect(preferences.hiddenPanels, unorderedEquals(hidden));
    await desktop.saveWorkbench(snapshot(), fresh.revision + 1);
    final cleared = await desktop.loadWorkbench();
    expect(cleared.workbench, snapshot());
    expect((await desktop.preferences(cleared.revision)).hiddenPanels, isEmpty);
  }, timeout: const Timeout(Duration(minutes: 3)));

  group('Panel widths', () {
    // The snapshots bind panes to folder A, so the store must know it.
    Future<void> addFolderA() => withStore(profile, (store) {
      store.execute('INSERT INTO workspace VALUES (?, ?, ?, ?, ?)', [
        'A',
        '/work/a',
        'identity-a',
        'folder-a',
        'x',
      ]);
    });

    Matcher invalid() => throwsA(
      isA<RpcException>().having(
        (e) => e.reason,
        'reason',
        ErrorCode.invalidParams,
      ),
    );

    test('PW1 widths round trip through save and preferences', () async {
      final desktop = await start();
      final initial = await desktop.loadWorkbench();
      final revision = initial.revision + 1;
      await desktop.saveWorkbench(
        snapshot(),
        revision,
        panelWidths: const PanelWidths(sidebar: 360, sessions: 420),
      );
      expect(
        (await desktop.preferences(revision)).panelWidths,
        const PanelWidths(sidebar: 360, sessions: 420),
      );
    }, timeout: const Timeout(Duration(minutes: 3)));

    test(
      'PW3 and PS5 malformed widths are refused and store nothing',
      () async {
        await addFolderA();
        final desktop = await start();
        final initial = await desktop.loadWorkbench();
        final stored = initial.revision + 1;
        await desktop.saveWorkbench(
          snapshot(),
          stored,
          panelWidths: const PanelWidths(sidebar: 300),
        );
        for (final bad in <Object?>[
          {'sidebar': '360'},
          {'sessions': -1},
          {'sidebar': 360, 'centre': 600},
        ]) {
          await expectLater(
            desktop.connection.request(Method.workbenchSave, {
              'workbench': snapshot(tabs: 1),
              'revision': stored + 1,
              'hiddenPanels': <String>[],
              'panelWidths': bad,
            }),
            invalid(),
          );
        }
        final after = await desktop.loadWorkbench();
        expect(after.revision, stored);
        expect(after.workbench, snapshot());
        expect(
          (await desktop.preferences(stored)).panelWidths,
          const PanelWidths(sidebar: 300),
        );
      },
      timeout: const Timeout(Duration(minutes: 3)),
    );

    test('PW4 a save without panelWidths keeps working', () async {
      await addFolderA();
      final desktop = await start();
      final initial = await desktop.loadWorkbench();
      await desktop.saveWorkbench(
        snapshot(),
        initial.revision + 1,
        panelWidths: const PanelWidths(sidebar: 360, sessions: 420),
      );
      // An older desktop sends no field: the save works and keeps the widths.
      final revision = initial.revision + 2;
      await desktop.connection.request(Method.workbenchSave, {
        'workbench': snapshot(tabs: 1),
        'revision': revision,
        'hiddenPanels': <String>[],
      });
      final loaded = await desktop.loadWorkbench();
      expect(loaded.revision, revision);
      expect(loaded.workbench, snapshot(tabs: 1));
      expect(
        (await desktop.preferences(revision)).panelWidths,
        const PanelWidths(sidebar: 360, sessions: 420),
      );
    }, timeout: const Timeout(Duration(minutes: 3)));

    test('S6 width change in a workbench at its size limit', () async {
      await addFolderA();
      final desktop = await start();
      final initial = await desktop.loadWorkbench();
      final overhead = _bytes(snapshot(tabs: 100));
      final full = snapshot(tabs: 100, padding: maxWorkbenchBytes - overhead);
      expect(_bytes(full), maxWorkbenchBytes);
      await desktop.saveWorkbench(full, initial.revision + 1);
      final without = await desktop.loadWorkbench();
      final revision = without.revision + 1;
      await desktop.saveWorkbench(
        full,
        revision,
        panelWidths: const PanelWidths(
          sidebar: double.maxFinite,
          sessions: double.maxFinite,
        ),
      );
      final withWidths = await desktop.loadWorkbench();
      expect(withWidths.revision, revision);
      expect(withWidths.workbench, without.workbench);
      expect(withWidths.unreadable, without.unreadable);
      expect(withWidths.upgradeNotice, without.upgradeNotice);
      expect(
        (await desktop.preferences(revision)).panelWidths,
        const PanelWidths(
          sidebar: double.maxFinite,
          sessions: double.maxFinite,
        ),
      );
    }, timeout: const Timeout(Duration(minutes: 3)));
  });
}
