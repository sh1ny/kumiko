import 'dart:async';

import 'package:desktop/src/folder_picker.dart';
import 'package:desktop/src/workbench_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:host_protocol/host_protocol.dart';

import 'support/fake_host.dart';

const _branch = 'feat/search';
const _path = r'C:\Work Area\app-wt\search';
const _base = ProjectListEntry(
  handle: 'tip',
  branch: 'fix/parser',
  commit: 'abc1234',
);
const _preview = ProjectPreviewResult(generation: 1, destination: _path);

WorkspaceRecord _checkout({int generation = 1, bool created = false}) =>
    workspaceRecord(
      created ? 'new' : 'source',
      path: created ? _path : r'C:\Work Area\app-wt\parser',
      seq: generation,
      generation: generation,
      membership: ProjectMembership(
        group: 'project',
        kind: ProjectRowKind.worktree,
        repository: 'repo',
        checkout: created ? 'search' : 'parser',
        branch: created ? _branch : _base.branch,
      ),
    );

ProjectCreateResult _opened() => ProjectCreateResult(
  generation: 1,
  outcome: ProjectCreateOutcome.opened,
  path: _path,
  opened: ProjectOpenResult(
    workspace: _checkout(generation: 2, created: true),
    existing: false,
    cleanupRevision: 1,
  ),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakeHostLink host;
  late WorkbenchController c;
  setUp(() {
    host = FakeHostLink()..records.add(_checkout());
    c = WorkbenchController(picker: const FileSelectorFolderPicker());
    addTearDown(c.dispose);
  });

  Future<WorktreePreview> prepare() async {
    await c.attach(host);
    c.selectWorkspace('source');
    host.projectListAnswers.add(
      const ProjectListResult(generation: 1, entries: [_base]),
    );
    await c.defaultBase('repo', _base.branch);
    host.projectPreviewAnswers.add(_preview);
    return c.previewWorktree('repo', _branch);
  }

  test('E24 the selected local tip can be beyond the first page', () async {
    await c.attach(host);
    host.projectListAnswers.addAll(const [
      ProjectListResult(
        generation: 1,
        entries: [
          ProjectListEntry(handle: 'first', branch: 'aa', commit: 'aaa'),
        ],
        nextCursor: 'next',
      ),
      ProjectListResult(generation: 1, entries: [_base]),
    ]);
    final base = await c.defaultBase('repo', _base.branch);
    expect(base?.handle, _base.handle);
    expect(base?.commit, _base.commit);
    expect(
      host.projectLists.map((p) => p.kind),
      everyElement(ProjectListKind.localBranches),
    );
    expect(host.projectLists.map((p) => p.cursor), [null, 'next']);
    expect(await c.defaultBase('repo', 'disappeared'), isNull);
    expect(host.projectCreates, isEmpty);
  });

  test(
    'E24 superseded previews cannot authorize a write or queue reads',
    () async {
      await c.attach(host);
      final gate = host.projectPreviewGate = Completer<void>();
      host.projectPreviewAnswers.addAll(const [
        ProjectPreviewResult(
          generation: 1,
          destination: r'C:\Work Area\app-wt\a',
        ),
        _preview,
        _preview,
      ]);
      final old = c.previewWorktree('repo', 'a');
      final skipped = c.previewWorktree('repo', 'ab');
      final current = c.previewWorktree('repo', _branch);
      final pending = host.projectPreviews.length;
      gate.complete();
      expect((await old).valid, isFalse);
      expect((await skipped).valid, isFalse);
      expect((await current).destination, _path);
      expect(pending, 1);
      expect(host.projectPreviews.map((p) => p.branch), ['a', _branch]);
      expect(host.projectCreates, isEmpty);
    },
  );

  test('E25 only the verified result opens an empty surface', () async {
    final preview = await prepare();
    c.openView(workspaceOverviewKind);
    final original = c.layout!.panes.single.id;
    host.projectCreateAnswers.add(_opened());
    final result = await c.createWorktree(preview, _base);
    expect(result.outcome, ProjectCreateOutcome.opened);
    expect(host.projectCreates.single.toJson(), {
      'repository': 'repo',
      'generation': 1,
      'base': _base.handle,
      'branch': _branch,
      'destination': _path,
    });
    expect(c.selectedWorkspace, 'new');
    expect(c.layout!.panes, isEmpty);
    expect(c.document!.surface('source').panes.single.id, original);
    expect(host.projectOpens, isEmpty);
  });

  test(
    'D7 pending creation excludes a second write but not navigation',
    () async {
      final preview = await prepare();
      final gate = host.projectCreateGate = Completer<void>();
      host.projectCreateAnswers.addAll([_opened(), _opened()]);
      final pending = c.createWorktree(preview, _base);
      final blocker = c.creationBlocker('repo');
      final removal = c.projectRemoval('source');
      final duplicate = c.createWorktree(preview, _base);
      c.selectScratch();
      gate.complete();
      await pending;
      expect((await duplicate).outcome, ProjectCreateOutcome.refused);
      expect(blocker, isNotNull);
      expect(removal, isNull);
      expect(host.projectCreates, hasLength(1));
      expect(c.workspace('new')?.path, _path);
      expect(c.selectedWorkspace, isNull);
      expect(c.creationBlocker('repo'), isNull);
    },
  );

  test('E26 capacity stops creation before a write', () async {
    host.records.addAll([for (var i = 1; i < 64; i++) workspaceRecord('$i')]);
    await c.attach(host);
    expect(c.creationBlocker('repo'), savedFolderLimitReason);
    expect(host.projectCreates, isEmpty);
  });

  test('E26 a changed generation invalidates preview and local tip', () async {
    final preview = await prepare();
    host.checkAnswers.add(
      ProjectCheckResult(
        workspace: _checkout(generation: 2),
        cleanupRevision: 1,
      ),
    );
    await c.checkAgain('source');
    host.projectCreateAnswers.add(_opened());
    final outcome = await c.createWorktree(preview, _base);
    expect(outcome.outcome, ProjectCreateOutcome.refused);
    expect(outcome.reason, isNotEmpty);
    expect(host.projectCreates, isEmpty);
    expect(c.selectedWorkspace, 'source');
  });

  test('E26 rejected destination stays read-only', () async {
    await prepare();
    host.projectPreviewAnswers.add(
      const ProjectPreviewResult(
        generation: 1,
        destination: _path,
        destinationError: 'Already exists',
      ),
    );
    final preview = await c.previewWorktree('repo', _branch);
    expect(preview.destinationError, 'Already exists');
    host.projectCreateAnswers.add(_opened());
    expect(
      (await c.createWorktree(preview, _base)).outcome,
      ProjectCreateOutcome.refused,
    );
    expect(host.projectCreates, isEmpty);
  });

  test('P6 disconnect reports the path and reconnect never resends', () async {
    final preview = await prepare();
    final gate = host.projectCreateGate = Completer<void>();
    host.projectCreateAnswers.add(_opened());
    final pending = c.createWorktree(preview, _base);
    c.detach();
    final lost = c.message;
    final next = FakeHostLink()..records.add(_checkout());
    await c.attach(next);
    gate.complete();
    final outcome = await pending;
    expect(outcome.outcome, ProjectCreateOutcome.unknown);
    expect(outcome.path, _path);
    expect(lost, contains(_path));
    expect(c.message, contains(_path));
    expect(c.selectedWorkspace, 'source');
    expect(c.workspace('new'), isNull);
    expect(host.projectCreates, hasLength(1));
    next.projectCreateAnswers.add(_opened());
    expect(
      (await c.createWorktree(preview, _base)).outcome,
      ProjectCreateOutcome.refused,
    );
    expect(next.projectCreates, isEmpty);
  });

  test('P6 connection closes before detach', () async {
    final preview = await prepare();
    host.projectCreateAnswers.add(
      ConnectionClosedException(const CloseReason(CloseReason.inputClosed)),
    );
    final result = await c.createWorktree(preview, _base);
    expect(result.outcome, ProjectCreateOutcome.unknown);
    expect(result.path, _path);
    expect(c.message, contains(_path));
    expect(c.selectedWorkspace, 'source');
    expect(host.projectCreates, hasLength(1));
  });

  test('E26 stale validation and evicted tips stay generation-bound', () async {
    await prepare();
    final gate = host.projectPreviewGate = Completer<void>();
    host.projectPreviewAnswers.add(_preview);
    final stale = c.previewWorktree('repo', _branch);
    host.checkAnswers.add(
      ProjectCheckResult(
        workspace: _checkout(generation: 2),
        cleanupRevision: 1,
      ),
    );
    await c.checkAgain('source');
    gate.complete();
    expect((await stale).valid, isFalse);
    host.projectPreviewAnswers.add(
      const ProjectPreviewResult(generation: 2, destination: _path),
    );
    final fresh = await c.previewWorktree('repo', _branch);
    host.projectCreateAnswers.add(_opened());
    expect(
      (await c.createWorktree(fresh, _base)).outcome,
      ProjectCreateOutcome.refused,
    );
    expect(host.projectCreates, isEmpty);
  });

  test('E27 unknown write can appear later only as a discovery', () async {
    final preview = await prepare();
    final pages = c.projectPages('repo')!;
    await pages.load(0);
    host.projectCreateAnswers.add(
      const ProjectCreateResult(
        generation: 1,
        path: _path,
        outcome: ProjectCreateOutcome.unknown,
        reason: 'Git is still running.',
      ),
    );
    final result = await c.createWorktree(preview, _base);
    expect(result.reason, contains('still running'));
    host.projectCreateAnswers.add(_opened());
    expect(
      (await c.createWorktree(preview, _base)).outcome,
      ProjectCreateOutcome.refused,
    );
    final applied = Completer<void>();
    void observe() {
      if (pages.generation == 2) applied.complete();
    }

    c.addListener(observe);
    host.emitWorkspaceChanged(_checkout(generation: 2));
    await applied.future;
    c.removeListener(observe);
    host.projectListAnswers.add(
      const ProjectListResult(
        generation: 2,
        entries: [
          ProjectListEntry(handle: 'late', path: _path, branch: _branch),
        ],
      ),
    );
    await pages.load(0);
    expect(pages.entryAt(0)?.path, _path);
    expect(c.workspaces.single.id, 'source');
    expect(c.selectedWorkspace, 'source');
    expect(c.document!.panes, isEmpty);
    expect(host.projectCreates, hasLength(1));
    expect(host.projectOpens, isEmpty);
  });

  test('E27 mismatched verification never opens a checkout', () async {
    final preview = await prepare();
    host.projectCreateAnswers.add(
      ProjectCreateResult(
        generation: 2,
        path: _path,
        outcome: ProjectCreateOutcome.opened,
        opened: _opened().opened,
      ),
    );
    final result = await c.createWorktree(preview, _base);
    expect(result.outcome, ProjectCreateOutcome.unknown);
    expect(result.path, _path);
    expect(c.selectedWorkspace, 'source');
    expect(c.workspace('new'), isNull);
    expect(host.projectCreates, hasLength(1));
  });
}
