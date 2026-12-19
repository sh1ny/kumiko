import 'dart:async';

import 'package:desktop/src/workbench_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:host_protocol/host_protocol.dart';

import 'support/fake_host.dart';
import 'support/workbench_support.dart';

WorkspaceRecord _checkout(String id, {int generation = 1, int seq = 1}) =>
    WorkspaceRecord(
      id: id,
      path: '/work/$id',
      label: id,
      identity: 'identity-$id',
      availability: Availability.available,
      seq: seq,
      cleanup: const WorkspaceCleanup(groups: 0),
      generation: generation,
      membership: ProjectMembership(
        group: 'repo',
        repository: 'repo',
        checkout: 'checkout-$id',
        kind: id == 'root' ? ProjectRowKind.main : ProjectRowKind.worktree,
        branch: id,
      ),
    );

const _linked = ProjectListEntry(
  handle: 'checkout-linked',
  path: '/work/linked',
);
const _page = ProjectListResult(generation: 1, entries: [_linked]);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakeHostLink host;
  late WorkbenchController c;
  late FakePicker picker;
  setUp(() {
    host = FakeHostLink()..records.add(_checkout('root'));
    picker = FakePicker();
    c = WorkbenchController(picker: picker);
    addTearDown(c.dispose);
  });

  Future<ProjectPages> linked() async {
    await c.attach(host);
    c.selectWorkspace('root');
    host.projectListAnswers.add(_page);
    final pages = c.projectPages('repo')!;
    await pages.load(0);
    return pages;
  }

  Future<void> publish(WorkspaceRecord row) async {
    final applied = Completer<void>();
    void observe() {
      if (c.workspace(row.id)?.seq == row.seq) applied.complete();
    }

    c.addListener(observe);
    host.emitWorkspaceChanged(row);
    await applied.future;
    c.removeListener(observe);
  }

  test('P1 Discovery spans replies', () async {
    await c.attach(host);
    final pages = c.projectPages('repo')!;
    expect(pages.itemCount, 1, reason: 'one initial loading row');
    expect(host.projectLists, isEmpty);
    final prefix = '/${'x' * 4096}';
    ProjectListResult page(int start) => ProjectListResult.fromJson(
      ProjectListResult(
        generation: 1,
        entries: [
          for (var i = start; i < start + 60; i++)
            ProjectListEntry(handle: 'item-$i', path: '$prefix/$i'),
        ],
        nextCursor: start < 240 ? 'after-$start' : null,
      ).toJson(),
    );

    for (var start = 0; start < 300; start += 60) {
      host.projectListAnswers.add(page(start));
      final gate = host.projectListGate = Completer<void>();
      final first = pages.load(start);
      final repeated = pages.load(start);
      expect(host.projectLists, hasLength(1 + start ~/ 60));
      final request = host.projectLists.last;
      expect(request.cursor, start == 0 ? null : 'after-${start - 60}');
      expect(request.generation, 1);
      expect(request.kind, ProjectListKind.worktrees);
      expect((await host.workspaceList()).workspaces.single.id, 'root');
      gate.complete();
      await Future.wait([first, repeated]);
      for (var i = start; i < start + 60; i++) {
        expect(pages.entryAt(i)?.path, '$prefix/$i');
      }
      expect(pages.itemCount, start == 240 ? 300 : start + 61);
    }
    expect(pages.entryAt(0), isNull);
    expect(pages.entryAt(179), isNull);
    expect(pages.entryAt(180)?.handle, 'item-180');
    host.projectListAnswers.add(page(60));
    await pages.load(72);
    expect(host.projectLists.last.cursor, 'after-0');
    expect(pages.entryAt(72)?.handle, 'item-72');
    expect(pages.entryAt(299), isNull);
    expect(pages.itemCount, 300);
    expect(host.saves, isEmpty);
    expect(host.projectOpens, isEmpty);
  });

  test('E16 More rows than slots', () async {
    await c.attach(host);
    final pages = c.projectPages('repo')!;
    host.projectListAnswers.add(
      ProjectListResult(
        generation: 1,
        entries: [
          const ProjectListEntry(
            handle: 'checkout-root',
            path: '/work/root',
            savedId: 'root',
            main: true,
          ),
          for (var i = 1; i < 80; i++)
            ProjectListEntry(handle: 'checkout-$i', path: '/work/$i'),
          _linked,
        ],
      ),
    );
    await pages.load(0);
    expect(pages.itemCount, 81);
    expect(c.workspaces.single.id, 'root');
    expect(host.saves, isEmpty);
    expect(c.selectedWorkspace, isNull);
    await c.openDiscovery(pages, pages.entryAt(0)!);
    expect(c.selectedWorkspace, 'root');
    expect(host.projectOpens, isEmpty);
    final gate = host.projectOpenGate = Completer<void>();
    host.projectOpenAnswers.add(
      ProjectOpenResult(
        workspace: _checkout('linked', generation: 2),
        existing: false,
        cleanupRevision: 1,
      ),
    );
    final opening = c.openDiscovery(pages, pages.entryAt(80)!);
    expect(host.projectOpens.single.handle, 'checkout-linked');
    expect(host.projectOpens.single.generation, 1);
    expect(c.selectedWorkspace, 'root');
    expect(c.workspaces.single.id, 'root');
    gate.complete();
    await opening;
    expect(c.workspaces.map((w) => w.id), ['root', 'linked']);
    expect(c.selectedWorkspace, 'linked');
    expect(c.document!.panes, isEmpty);
    expect(picker.calls, 0);
  });

  test('E17 At capacity', () async {
    host.records.addAll([for (var i = 1; i < 64; i++) workspaceRecord('$i')]);
    final pages = await linked();
    final selected = c.document;
    host.projectOpenAnswers.add(
      RpcException(ErrorCode.workspaceCap, 'At capacity'),
    );
    await c.openDiscovery(pages, pages.entryAt(0)!);
    expect(c.notOpened?.entry.path, '/work/linked');
    expect(c.notOpened?.reason, contains('64'));
    expect(c.notOpened?.reason, contains('Remove a project'));
    expect(c.document, same(selected));
    expect(c.workspaces, hasLength(64));
    c.selectWorkspace('root');
    expect(c.notOpened, isNull);
    c.selectWorkspace('2');
    expect(c.selectedWorkspace, '2');
    picker.next = '/work/linked';
    host.openAnswers.add(RpcException(ErrorCode.workspaceCap, 'At capacity'));
    await c.openFolder();
    expect(c.message, contains('64'));
    expect(c.message, contains('Remove a project'));
  });

  test('E18 Discovery becomes stale', () async {
    final pages = await linked();
    host.projectOpenAnswers.add(
      RpcException(ErrorCode.staleGeneration, 'Changed'),
    );
    host.checkAnswers.add(
      ProjectCheckResult(
        workspace: _checkout('root', generation: 2, seq: 2),
        cleanupRevision: 1,
      ),
    );
    final old = pages.entryAt(0)!;
    await c.openDiscovery(pages, old);
    expect(c.selectedWorkspace, 'root');
    expect(host.calls, contains('project/check root'));
    expect(c.message, contains('Changed'));
    expect(c.workspaces.single.generation, 2);
    expect(c.document!.panes, isEmpty);
    await c.openDiscovery(pages, old);
    expect(host.projectOpens, hasLength(1));
  });

  test('an old page cannot repopulate a refreshed list', () async {
    await c.attach(host);
    final pages = c.projectPages('repo')!;
    final gate = host.projectListGate = Completer<void>();
    host.projectListAnswers.add(_page);
    final pending = pages.load(0);
    await publish(_checkout('root', generation: 2, seq: 3));
    host.projectListAnswers.add(
      const ProjectListResult(
        generation: 2,
        entries: [ProjectListEntry(handle: 'other', path: '/other')],
      ),
    );
    final fresh = c.projectPages('repo')!;
    final next = fresh.load(0);
    expect(host.projectLists, hasLength(1));
    gate.complete();
    await Future.wait([pending, next]);
    expect(host.projectLists.last.generation, 2);
    expect(fresh.entryAt(0)?.handle, 'other');
    expect(fresh.itemCount, 1);
  });

  test(
    'rechecking retains placement but not branch or open authority',
    () async {
      final pages = await linked();
      final old = pages.entryAt(0)!;
      await publish(
        workspaceRecord('root', seq: 2, availability: Availability.checking),
      );
      final checking = c.workspace('root')!;
      expect(checking.membership, isNull);
      expect(c.displayMembership(checking)?.checkout, 'checkout-root');
      expect(c.displayMembership(checking)?.branch, isNull);
      expect(c.projectPages('repo'), isNull);
      await c.openDiscovery(pages, old);
      expect(host.projectOpens, isEmpty);
      await publish(
        workspaceRecord('root', seq: 3, availability: Availability.unavailable),
      );
      final failed = c.displayMembership(c.workspace('root')!)!;
      expect(failed.kind, ProjectRowKind.standalone);
      expect(failed.checkout, isNull);
      expect(failed.branch, isNull);
      expect(c.selectedWorkspace, 'root');
    },
  );

  test('local bases are independent and cannot open a surface', () async {
    final trees = await linked();
    final branches = c.projectPages(
      'repo',
      kind: ProjectListKind.localBranches,
    )!;
    host.projectListAnswers.add(
      const ProjectListResult(
        generation: 1,
        entries: [
          ProjectListEntry(handle: 'base', branch: 'main', commit: 'abc'),
        ],
      ),
    );
    await branches.load(0);
    expect(host.projectLists.last.kind, ProjectListKind.localBranches);
    expect(branches.entryAt(0)?.branch, 'main');
    expect(trees.entryAt(0), same(_linked));
    await c.openDiscovery(branches, branches.entryAt(0)!);
    expect(host.projectOpens, isEmpty);
    expect(c.selectedWorkspace, 'root');
  });

  test('a mismatched reply invalidates the entire view', () async {
    await c.attach(host);
    final pages = c.projectPages('repo')!;
    host.projectListAnswers.addAll([
      const ProjectListResult(
        generation: 1,
        entries: [_linked],
        nextCursor: 'more',
      ),
      const ProjectListResult(generation: 2, entries: [_linked]),
    ]);
    await pages.load(0);
    final old = pages.entryAt(0)!;
    await pages.load(1);
    expect(pages.error, contains('Check again'));
    expect(pages.entryAt(0), isNull);
    await c.openDiscovery(pages, old);
    expect(host.projectOpens, isEmpty);
  });

  test('a sibling finishing startup can replace a suppressed row', () async {
    host.records.add(
      workspaceRecord('linked', availability: Availability.checking),
    );
    await c.attach(host);
    final pages = c.projectPages('repo')!;
    host.projectListAnswers.add(
      const ProjectListResult(generation: 1, entries: []),
    );
    await pages.load(0);
    expect(pages.itemCount, 0);
    await publish(_checkout('linked', seq: 2));
    host.projectListAnswers.add(
      const ProjectListResult(
        generation: 1,
        entries: [
          ProjectListEntry(
            handle: 'checkout-linked',
            path: '/work/linked',
            savedId: 'linked',
          ),
        ],
      ),
    );
    final refreshed = c.projectPages('repo')!;
    await refreshed.load(0);
    expect(refreshed.entryAt(0)?.savedId, 'linked');
  });

  testWidgets('a timed-out page keeps the wire slot until its reply', (
    tester,
  ) async {
    await c.attach(host);
    final pages = c.projectPages('repo')!;
    host.projectListAnswers.add(_page);
    final gate = host.projectListGate = Completer<void>();
    final slow = pages.load(0);
    await tester.pump(const Duration(seconds: 5));
    expect(pages.error, contains('timed out'));
    expect(pages.entryAt(0), isNull);
    host.checkAnswers.add(
      ProjectCheckResult(
        workspace: _checkout('root', generation: 2, seq: 3),
        cleanupRevision: 1,
      ),
    );
    await c.checkAgain('root');
    host.projectListAnswers.add(
      const ProjectListResult(
        generation: 2,
        entries: [ProjectListEntry(handle: 'fresh', path: '/fresh')],
      ),
    );
    final current = c.projectPages('repo')!;
    final next = current.load(0);
    final requestsBeforeRelease = host.projectLists.length;
    gate.complete();
    await Future.wait([slow, next]);
    expect(requestsBeforeRelease, 1);
    expect(current.entryAt(0)?.handle, 'fresh');
  });

  test(
    'restart invalidates the old connection even with equal generations',
    () async {
      final pages = await linked();
      final old = pages.entryAt(0)!;
      final replacement = FakeHostLink()..records.add(_checkout('root'));
      await c.attach(replacement);
      await c.openDiscovery(pages, old);
      expect(replacement.projectOpens, isEmpty);
      expect(host.projectOpens, isEmpty);
      expect(c.projectPages('repo')!.entryAt(0), isNull);
    },
  );

  test('bare parents and missing discoveries are not open targets', () async {
    await c.attach(host);
    final pages = c.projectPages('repo')!;
    host.projectListAnswers.add(
      const ProjectListResult(
        generation: 1,
        entries: [
          ProjectListEntry(
            handle: 'bare',
            path: '/bare',
            main: true,
            bare: true,
          ),
          ProjectListEntry(handle: 'missing', path: '/gone', reason: 'Missing'),
        ],
      ),
    );
    await pages.load(0);
    for (var i = 0; i < 2; i++) {
      await c.openDiscovery(pages, pages.entryAt(i)!);
    }
    expect(host.projectOpens, isEmpty);
    expect(c.selectedWorkspace, isNull);
    expect(c.workspaces.single.id, 'root');
  });

  test(
    'a superseded capacity refusal cannot show an obsolete branch',
    () async {
      final pages = await linked();
      final gate = host.projectOpenGate = Completer<void>();
      host.projectOpenAnswers.add(
        RpcException(ErrorCode.workspaceCap, 'At capacity'),
      );
      final opening = c.openDiscovery(pages, pages.entryAt(0)!);
      await publish(_checkout('root', generation: 2, seq: 3));
      gate.complete();
      await opening;
      expect(c.notOpened, isNull);
      expect(c.selectedWorkspace, 'root');
    },
  );

  test('late verified open does not undo a later selection', () async {
    final pages = await linked();
    final gate = host.projectOpenGate = Completer<void>();
    host.projectOpenAnswers.add(
      ProjectOpenResult(
        workspace: _checkout('linked', generation: 2),
        existing: false,
        cleanupRevision: 1,
      ),
    );
    final opening = c.openDiscovery(pages, pages.entryAt(0)!);
    c.selectScratch();
    gate.complete();
    await opening;
    expect(c.workspace('linked'), isNotNull);
    expect(c.selectedWorkspace, isNull);
  });
}
