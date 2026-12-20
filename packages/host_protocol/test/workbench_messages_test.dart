import 'package:host_protocol/host_protocol.dart';
import 'package:test/test.dart';

WorkspaceRecord record({
  Availability availability = Availability.available,
  String? reason,
}) => WorkspaceRecord(
  id: 'w1',
  path: '/a/b',
  label: 'b',
  identity: 'dev:1',
  availability: availability,
  reason: reason,
  seq: 3,
  cleanup: const WorkspaceCleanup(groups: 2),
);

void expectInvalid(void Function() f) => expect(
  f,
  throwsA(
    isA<RpcException>().having(
      (e) => e.reason,
      'reason',
      ErrorCode.invalidParams,
    ),
  ),
);

void main() {
  test('workbench capability and method gating', () {
    expect(Capability.workbench, 'workbench');
    for (final m in [
      Method.workbenchLoad,
      Method.workbenchSave,
      Method.workspaceOpen,
      Method.projectCheck,
      Method.workspaceList,
      Method.projectForget,
    ]) {
      expect(methodCapability[m], 'projectFrame', reason: m);
    }
    expect(Method.workbenchLoad, 'workbench/load');
    expect(Method.workbenchSave, 'workbench/save');
    expect(Method.workspaceOpen, 'workspace/open');
    expect(Method.projectCheck, 'project/check');
    expect(Method.workspaceList, 'workspace/list');
    expect(Method.projectForget, 'project/forget');
    expect(Method.workspaceChanged, 'workspace/changed');
    // Notifications are not gated, like cleanup/state.
    expect(methodCapability.containsKey(Method.workspaceChanged), isFalse);
  });

  test('error reasons round-trip through RpcException', () {
    const reasons = {
      ErrorCode.layoutInvalid: 'layout-invalid',
      ErrorCode.staleRevision: 'stale-revision',
      ErrorCode.resolveTimeout: 'resolve-timeout',
      ErrorCode.workspaceCap: 'workspace-cap',
      ErrorCode.workspaceInUse: 'workspace-in-use',
      ErrorCode.unknownWorkspace: 'unknown-workspace',
    };
    reasons.forEach((constant, wire) {
      expect(constant, wire);
      final back = RpcException.fromJson(RpcException(constant, 'm').toJson());
      expect(back.reason, wire);
      expect(back.message, 'm');
    });
  });

  test('stale-revision carries storedRevision', () {
    final e = staleRevision(7);
    final back = RpcException.fromJson(e.toJson());
    expect(back.reason, ErrorCode.staleRevision);
    expect(storedRevisionOf(back), 7);
    expect(storedRevisionOf(RpcException(ErrorCode.staleRevision)), isNull);
  });

  test('WorkspaceRecord round-trips', () {
    for (final r in [
      record(),
      record(availability: Availability.checking),
      record(availability: Availability.unavailable, reason: 'resolve-timeout'),
    ]) {
      final json = r.toJson();
      expect(json['cleanup'], {'groups': 2});
      final back = WorkspaceRecord.fromJson(json);
      expect(back.toJson(), json);
      expect(back.availability, r.availability);
      expect(back.reason, r.reason);
      expect(back.seq, 3);
      expect(back.cleanup.groups, 2);
    }
    expect(record().toJson().containsKey('reason'), isFalse);
    expect(record().toJson()['availability'], 'available');
  });

  test('P2 checked folders retain their generation and membership', () {
    final json = {
      ...record().toJson(),
      'generation': 12,
      'membership': {
        'group': 'g',
        'repository': 'r',
        'checkout': 'c',
        'kind': 'folder',
        'relativePath': 'b',
        'branch': 'main',
      },
    };
    final change = WorkspaceChanged.fromJson({
      'workspace': json,
      'cleanupRevision': 1,
    });
    expect(change.workspace.toJson(), json);
    for (final bad in [null, -1, 0, '12', false]) {
      expectInvalid(
        () => WorkspaceRecord.fromJson({...json, 'generation': bad}),
      );
    }
  });

  test('WorkspaceRecord rejects bad input', () {
    final good = record().toJson();
    expectInvalid(
      () => WorkspaceRecord.fromJson({...good, 'availability': 'x'}),
    );
    expectInvalid(() => WorkspaceRecord.fromJson({...good, 'seq': 'x'}));
    expectInvalid(() => WorkspaceRecord.fromJson({...good}..remove('cleanup')));
    expectInvalid(
      () => WorkspaceRecord.fromJson({...good, 'cleanup': <String, Object?>{}}),
    );
    expectInvalid(() => WorkspaceRecord.fromJson({...good}..remove('id')));
  });

  Map<String, Object?> workbench() => {
    'selected': 'w1',
    'sidebarCollapsed': false,
    'surfaces': [
      {
        'workspace': null,
        'layout': {'format': 3, 'tabs': <Object?>[]},
      },
      {
        'workspace': 'w1',
        'layout': {'format': 3, 'tabs': <Object?>[]},
      },
    ],
  };

  test('workbench/load carries the surfaces, the unreadable reasons, the '
      'window state and the upgrade notice', () {
    final full = WorkbenchLoadResult(
      workbench: workbench(),
      unreadable: const [
        UnreadableSurface(workspace: 'w2', reason: 'too large to load'),
        UnreadableSurface(workspace: null, reason: 'bad json'),
      ],
      upgradeNotice: const {'splitTabs': 2, 'leftOut': 0, 'unreadable': null},
      revision: 4,
      workspaces: [record()],
      cleanupRevision: 9,
    );
    final json = full.toJson();
    expect(json.containsKey('layout'), isFalse);
    expect(json.containsKey('restoreError'), isFalse);
    expect(json['unreadable'], [
      {'workspace': 'w2', 'reason': 'too large to load'},
      {'workspace': null, 'reason': 'bad json'},
    ]);
    final back = WorkbenchLoadResult.fromJson(json);
    expect(back.toJson(), json);
    expect(back.workbench, workbench());
    expect(back.unreadable.first.workspace, 'w2');
    expect(back.unreadable.last.workspace, isNull);
    expect(back.upgradeNotice?['splitTabs'], 2);
    expect(back.workspaces.single.id, 'w1');

    final fresh = WorkbenchLoadResult(
      workbench: const {
        'selected': null,
        'sidebarCollapsed': false,
        'surfaces': <Object?>[],
      },
      revision: 0,
      workspaces: const [],
      cleanupRevision: 0,
    );
    final f = WorkbenchLoadResult.fromJson(fresh.toJson());
    expect(f.unreadable, isEmpty);
    expect(f.upgradeNotice, isNull);
    expect(fresh.toJson().containsKey('upgradeNotice'), isFalse);
  });

  test('an unreadable reason is clamped and the list is bounded', () {
    final long = UnreadableSurface(workspace: 'w', reason: 'x' * 1000);
    expect(
      (long.toJson()['reason']! as String).length,
      lessThanOrEqualTo(maxReasonBytes),
    );
    final base = {
      'workbench': workbench(),
      'revision': 1,
      'workspaces': <Object?>[],
      'cleanupRevision': 1,
    };
    final many = [
      for (var i = 0; i <= maxUnreadableSurfaces; i++)
        {'workspace': 'w$i', 'reason': 'r'},
    ];
    expectInvalid(
      () => WorkbenchLoadResult.fromJson({...base, 'unreadable': many}),
    );
    expect(
      WorkbenchLoadResult.fromJson({
        ...base,
        'unreadable': many.take(maxUnreadableSurfaces).toList(),
      }).unreadable.length,
      maxUnreadableSurfaces,
    );
  });

  test('workbench/load in the version 1 shape is refused', () {
    expectInvalid(
      () => WorkbenchLoadResult.fromJson({
        'layout': {'format': 2},
        'revision': 1,
        'workspaces': <Object?>[],
        'cleanupRevision': 1,
      }),
    );
    expectInvalid(
      () => WorkbenchLoadResult.fromJson({
        'restoreError': 'x',
        'revision': 1,
        'workspaces': <Object?>[],
        'cleanupRevision': 1,
      }),
    );
    expectInvalid(
      () => WorkbenchLoadResult.fromJson({
        'workbench': workbench(),
        'unreadable': [
          {'workspace': 'w', 'reason': 3},
        ],
        'revision': 1,
        'workspaces': <Object?>[],
        'cleanupRevision': 1,
      }),
    );
  });

  test('workbench/save carries the whole workbench and the notice dismissal; '
      'the version 1 shape is refused', () {
    final p = WorkbenchSaveParams(
      workbench: workbench(),
      revision: 2,
      dismissNotice: true,
    );
    final back = WorkbenchSaveParams.fromJson(p.toJson());
    expect(back.workbench, workbench());
    expect(back.revision, 2);
    expect(back.dismissNotice, isTrue);
    expect(
      WorkbenchSaveParams.fromJson({'workbench': workbench(), 'revision': 2})
          .dismissNotice,
      isFalse,
    );
    expectInvalid(() => WorkbenchSaveParams.fromJson({'revision': 2}));
    expectInvalid(
      () => WorkbenchSaveParams.fromJson({
        'layout': {'format': 2},
        'revision': 2,
      }),
    );
    expectInvalid(
      () => WorkbenchSaveParams.fromJson({'workbench': 'x', 'revision': 2}),
    );
    expect(
      WorkbenchSaveResult.fromJson(const WorkbenchSaveResult(3).toJson())
          .revision,
      3,
    );
    expectInvalid(() => WorkbenchSaveResult.fromJson({}));
  });

  test('P3 Preferences load separately: save beside the snapshot', () {
    final snapshot = workbench();
    final json = {
      'workbench': snapshot,
      'revision': 2,
      'hiddenPanels': ['w1'],
    };
    final saved = WorkbenchSaveParams.fromJson(json);
    expect(saved.toJson()['hiddenPanels'], ['w1']);
    expect(saved.workbench, snapshot);
    expect(
      WorkbenchSaveParams(
        workbench: snapshot,
        revision: 2,
      ).toJson()['hiddenPanels'],
      isEmpty,
    );
  });

  test('P3 malformed and oversized panel sets cannot replace preferences', () {
    final json = {'workbench': workbench(), 'revision': 2};
    // Array, quotes and 8190 escaped backslashes: exactly 16 KiB.
    final full = ['\\' * 8190];
    for (final bad in [
      null,
      'w1',
      [false],
      [''],
      ['w1', 'w1'],
      ['${full.single}a'],
    ]) {
      expectInvalid(
        () => WorkbenchSaveParams.fromJson({...json, 'hiddenPanels': bad}),
      );
    }
    expect(
      WorkbenchSaveParams.fromJson({...json, 'hiddenPanels': full})
          .toJson()['hiddenPanels'],
      full,
    );
  });

  test('PW2 widths decode beside a 16 KiB hidden-panel list', () {
    // Array, quotes and 8190 escaped backslashes: exactly 16 KiB.
    final full = ['\\' * 8190];
    final saved = WorkbenchSaveParams.fromJson({
      'workbench': workbench(),
      'revision': 2,
      'hiddenPanels': full,
      'panelWidths': {
        'sidebar': double.maxFinite,
        'sessions': double.maxFinite,
      },
    });
    expect(saved.hiddenPanels, full);
    expect(saved.panelWidths?.sidebar, double.maxFinite);
    expect(saved.panelWidths?.sessions, double.maxFinite);
    final round = WorkbenchSaveParams.fromJson(saved.toJson());
    expect(round.hiddenPanels, full);
    expect(round.panelWidths, saved.panelWidths);
  });

  test('PW3 malformed widths are invalid parameters', () {
    final json = {'workbench': workbench(), 'revision': 2};
    for (final bad in <Object?>[
      'wide',
      [360],
      {'sidebar': '360'},
      {'sidebar': -1},
      {'sidebar': 0},
      {'sessions': double.nan},
      {'sessions': double.infinity},
      {'sidebar': 360, 'centre': 600},
    ]) {
      expectInvalid(
        () => WorkbenchSaveParams.fromJson({...json, 'panelWidths': bad}),
      );
      expectInvalid(
        () => ProjectPreferencesResult.fromJson({
          'hiddenPanels': <String>[],
          'panelWidths': bad,
        }),
      );
    }
  });

  test('PW4 a save or an answer without panelWidths keeps working', () {
    final saved = WorkbenchSaveParams.fromJson({
      'workbench': workbench(),
      'revision': 2,
    });
    expect(saved.panelWidths, isNull);
    expect(saved.toJson().containsKey('panelWidths'), isFalse);
    final answer = ProjectPreferencesResult.fromJson({'hiddenPanels': []});
    expect(answer.panelWidths, isNull);
    expect(answer.toJson().containsKey('panelWidths'), isFalse);
    // One side only: the other is cleared, not left as it was.
    final one = WorkbenchSaveParams.fromJson({
      'workbench': workbench(),
      'revision': 2,
      'panelWidths': {'sessions': 420},
    });
    expect(one.panelWidths, const PanelWidths(sessions: 420));
    expect(one.toJson()['panelWidths'], {'sessions': 420.0});
  });

  test('WorkspaceOpenParams is bounded by maxPathBytes', () {
    expect(WorkspaceOpenParams.fromJson({'path': '/a'}).path, '/a');
    expect(const WorkspaceOpenParams('/a').toJson(), {'path': '/a'});
    expectInvalid(() => WorkspaceOpenParams.fromJson({}));
    expectInvalid(() => WorkspaceOpenParams.fromJson({'path': 3}));
    expectInvalid(
      () => WorkspaceOpenParams.fromJson({'path': 'a' * (maxPathBytes + 1)}),
    );
    expect(
      WorkspaceOpenParams.fromJson({'path': 'a' * maxPathBytes}).path.length,
      maxPathBytes,
    );
  });

  test('workspace results round-trip', () {
    final open = WorkspaceOpenResult(
      workspace: record(),
      existing: true,
      cleanupRevision: 5,
    );
    final o = WorkspaceOpenResult.fromJson(open.toJson());
    expect(o.existing, isTrue);
    expect(o.cleanupRevision, 5);
    expect(o.toJson(), open.toJson());
    expectInvalid(
      () => WorkspaceOpenResult.fromJson({
        'workspace': record().toJson(),
        'cleanupRevision': 1,
      }),
    );

    final list = WorkspaceListResult(
      workspaces: [record()],
      cleanupRevision: 7,
    );
    final l = WorkspaceListResult.fromJson(list.toJson());
    expect(l.workspaces.single.id, 'w1');
    expect(l.cleanupRevision, 7);
    expectInvalid(() => WorkspaceListResult.fromJson({'workspaces': []}));
  });

  test('ProjectCheck params round-trip', () {
    expect(
      ProjectCheckParams.fromJson(const ProjectCheckParams('w').toJson()).id,
      'w',
    );
    expectInvalid(() => ProjectCheckParams.fromJson({}));
  });

  test('WorkspaceChanged round-trips', () {
    final n = WorkspaceChanged(workspace: record(), cleanupRevision: 11);
    final back = WorkspaceChanged.fromJson(n.toJson());
    expect(back.workspace.id, 'w1');
    expect(back.cleanupRevision, 11);
    expectInvalid(() => WorkspaceChanged.fromJson({'cleanupRevision': 1}));
  });

  test('CleanupListParams workspace filter round-trips', () {
    final none = CleanupListParams.fromJson(const CleanupListParams().toJson());
    expect(none.workspace, isNull);
    expect(
      const CleanupListParams().toJson().containsKey('workspace'),
      isFalse,
    );
    final some = CleanupListParams.fromJson(
      const CleanupListParams(workspace: 'w1').toJson(),
    );
    expect(some.workspace, 'w1');
    expectInvalid(() => CleanupListParams.fromJson({'workspace': 3}));
  });

  test('the saved-session answer names each workspace and the ids held '
      'back', () {
    const result = AgentRecordsResult(
      {
        'a': AgentRecord(
          known: true,
          workspaceAvailable: true,
          workspace: 'w1',
          targetPath: '/a',
        ),
        'old': AgentRecord(known: true, workspaceAvailable: false),
        'gone': AgentRecord(known: false, workspaceAvailable: false),
      },
      heldBack: ['b', 'c'],
    );
    final json = result.toJson();
    expect((json['records']! as Map)['a'], containsPair('workspace', 'w1'));
    expect((json['records']! as Map)['old'], isNot(contains('workspace')));
    expect(json['heldBack'], ['b', 'c']);
    final back = AgentRecordsResult.fromJson(json);
    expect(back.records['a']!.workspace, 'w1');
    expect(back.records['old']!.workspace, isNull);
    expect(back.heldBack, ['b', 'c']);
    expect(back.toJson(), json);

    final whole = AgentRecordsResult.fromJson({
      'records': <String, Object?>{},
      'heldBack': <Object?>[],
    });
    expect(whole.heldBack, isEmpty);
    expectInvalid(
      () => AgentRecordsResult.fromJson({'records': <String, Object?>{}}),
    );
    expectInvalid(
      () => AgentRecordsResult.fromJson({
        'records': <String, Object?>{},
        'heldBack': List.filled(maxAgentRecordIds + 1, 's'),
      }),
    );
  });
}
