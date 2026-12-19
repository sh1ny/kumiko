import 'package:host_protocol/host_protocol.dart';
import 'package:test/test.dart';

final _invalid = throwsA(
  isA<RpcException>().having(
    (e) => e.reason,
    'reason',
    ErrorCode.invalidParams,
  ),
);

const _checked = WorkspaceRecord(
  id: 'w1',
  path: '/linked',
  label: 'linked',
  identity: 'dev:2',
  availability: Availability.available,
  seq: 14,
  cleanup: WorkspaceCleanup(groups: 0),
  generation: 7,
  membership: ProjectMembership(
    group: 'g',
    kind: ProjectRowKind.worktree,
    repository: 'r',
    checkout: 'c',
    commit: 'abc',
  ),
);

void main() {
  test('P3 a preference answer must supply the complete set', () {
    expect(ProjectPreferencesParams.fromJson({'revision': 0}).revision, 0);
    expect(() => ProjectPreferencesParams.fromJson({}), _invalid);
    expect(() => ProjectPreferencesParams.fromJson({'revision': -1}), _invalid);
    expect(() => ProjectPreferencesResult.fromJson({}), _invalid);
    expect(
      () => ProjectPreferencesResult.fromJson({
        'hiddenPanels': ['a', 'a'],
      }),
      _invalid,
    );
    expect(
      ProjectPreferencesResult.fromJson({
        'hiddenPanels': ['b', 'a'],
      }).hiddenPanels,
      ['b', 'a'],
    );
  });

  test('P2 a check distinguishes a standalone group and a checkout', () {
    final json = const ProjectCheckResult(
      workspace: _checked,
      cleanupRevision: 3,
    ).toJson();
    final checked = ProjectCheckResult.fromJson(json).workspace;
    expect(checked.generation, 7);
    expect(checked.membership!.checkout, 'c');
    expect(checked.membership!.commit, 'abc');
    final standalone = ProjectCheckResult.fromJson({
      ...json,
      'workspace': {
        ..._checked.toJson(),
        'availability': 'unavailable',
        'reason': 'missing',
        'membership': {'group': 'single', 'kind': 'standalone'},
      },
    }).workspace;
    expect(standalone.membership!.group, 'single');
    expect(standalone.membership!.repository, isNull);
    expect(
      () => ProjectCheckResult.fromJson({
        ...json,
        'workspace': _checked.toJson()
          ..remove('membership')
          ..remove('generation'),
      }),
      _invalid,
    );
  });

  test('P2 malformed pages cannot replace the current generation', () {
    const entry = ProjectListEntry(handle: 'h', path: '/linked', savedId: 'w1');
    final page = const ProjectListResult(
      generation: 7,
      entries: [entry],
      nextCursor: 'next',
    ).toJson();
    final decoded = ProjectListResult.fromJson(page);
    expect(decoded.entries.single.savedId, 'w1');
    expect(decoded.nextCursor, 'next');
    for (final bad in [
      {...page}..remove('generation'),
      {...page, 'generation': 0},
      {...page, 'entries': List.filled(129, entry.toJson())},
      {
        ...page,
        'entries': [
          {'handle': 'h', 'path': '\\' * (128 * 1024)},
        ],
      },
    ]) {
      expect(() => ProjectListResult.fromJson(bad), _invalid);
    }
  });

  test('a valid preview must identify a destination', () {
    final refused = const ProjectPreviewResult(
      generation: 1,
      destination: '',
      branchError: 'Invalid branch',
    ).toJson();
    expect(
      ProjectPreviewResult.fromJson(refused).branchError,
      'Invalid branch',
    );
    expect(
      () => ProjectPreviewResult.fromJson({...refused}..remove('branchError')),
      _invalid,
    );
  });

  test('a Git failure is distinct from losing the creation reply', () {
    final failed = const ProjectCreateResult(
      generation: 1,
      outcome: ProjectCreateOutcome.unknown,
      path: '/linked',
      reason: 'Git failed',
      gitExitCode: 128,
    ).toJson();
    expect(ProjectCreateResult.fromJson(failed).gitExitCode, 128);
    expect(
      () => ProjectCreateResult.fromJson({...failed, 'gitExitCode': 0}),
      _invalid,
    );
  });

  test('P2 only checked opens can report successful creation', () {
    const opened = ProjectOpenResult(
      workspace: _checked,
      existing: false,
      cleanupRevision: 1,
    );
    final result = const ProjectCreateResult(
      generation: 7,
      outcome: ProjectCreateOutcome.opened,
      path: '/linked',
      opened: opened,
    ).toJson();
    final workspace = ProjectCreateResult.fromJson(result).opened!.workspace;
    expect(workspace.id, 'w1');
    expect(workspace.membership!.checkout, 'c');
    expect(
      () => ProjectCreateResult.fromJson({...result}..remove('opened')),
      _invalid,
    );
    for (final outcome in ['refused', 'createdNotOpened', 'unknown']) {
      final failed = {
        'generation': 7,
        'outcome': outcome,
        'path': '/linked',
        'reason': 'failure',
      };
      expect(ProjectCreateResult.fromJson(failed).opened, isNull);
      expect(
        () => ProjectCreateResult.fromJson({
          ...failed,
          'opened': opened.toJson(),
        }),
        _invalid,
      );
    }
  });

  test('P2 a missing selection is not a switch to Scratch', () {
    final result = const ProjectForgetResult(
      generation: 7,
      revision: 13,
      removed: ['w1', 'w2'],
      selected: null,
    ).toJson();
    expect(ProjectForgetResult.fromJson(result).selected, isNull);
    expect(
      () => ProjectForgetResult.fromJson({...result}..remove('selected')),
      _invalid,
    );
  });

  test('P2 forget binds unreadable acknowledgement to the exact group', () {
    final json = const ProjectForgetParams(
      group: 'g',
      generation: 7,
      revision: 12,
      ids: ['w1', 'w2'],
      acknowledgedUnreadable: ['w2'],
    ).toJson();
    expect(ProjectForgetParams.fromJson(json).acknowledgedUnreadable, ['w2']);
    expect(
      () => ProjectForgetParams.fromJson({...json}..remove('revision')),
      _invalid,
    );
    expect(
      () => ProjectForgetParams.fromJson({
        ...json,
        'ids': ['w1'],
      }),
      _invalid,
    );
    expect(
      () => ProjectForgetParams.fromJson({
        ...json,
        'ids': ['w2', 'w2'],
      }),
      _invalid,
    );
  });
}
