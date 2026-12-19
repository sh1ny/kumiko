import 'dart:async';

import 'package:desktop/src/workbench_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:host_protocol/host_protocol.dart';

import 'support/fake_host.dart';
import 'support/fake_terminal_surface.dart';
import 'support/workbench_support.dart';

WorkspaceRecord _member(String id, {int generation = 7}) => workspaceRecord(
  id,
  seq: generation,
  generation: generation,
  membership: ProjectMembership(
    group: 'project',
    kind: id == 'main' ? ProjectRowKind.main : ProjectRowKind.worktree,
    repository: 'repo',
    checkout: id,
  ),
);

FakeHostLink _host() =>
    linkWith(
        docOf([tabOf('scratch', paneOf('note'))], selected: 'child'),
        records: [_member('main'), _member('child'), workspaceRecord('other')],
        hello: helloResult(
          capabilities: {...terminalCapabilities, Capability.agent},
        ),
      )
      ..layoutRevision = 3
      ..hiddenPanels = ['child', 'other'];

Future<WorkbenchController> _attach(FakeHostLink link) async {
  final controller = track(
    WorkbenchController(
      picker: NoPicker(),
      surfaceFactory: FakeSurfaces().call,
    ),
  );
  await controller.attach(link);
  return controller;
}

void main() {
  uiTest('E19 removes the whole selection despite a late check', (
    tester,
  ) async {
    final link = _host()..checkGate = Completer<void>();
    link.checkAnswers.add(
      ProjectCheckResult(
        workspace: _member('child', generation: 8),
        cleanupRevision: 2,
      ),
    );
    final c = await _attach(link);
    final checking = c.checkAgain('child');
    await c.forgetProject(c.projectRemoval('main')!);
    expect(link.projectForgets.single.ids, ['main', 'child']);
    expect(link.projectForgets.single.generation, 7);
    link.checkGate!.complete();
    await checking;
    expect(c.workspaces.map((w) => w.id), ['other']);
    expect(c.selectedWorkspace, isNull);
    expect(c.layout!.activeTab, 'scratch');
    expect(c.panelHidden('child'), isFalse);
    expect(c.panelHidden('other'), isTrue);
    expect(c.saver.dirty, isFalse);
    expect(link.layoutRevision, 4);
    c.selectWorkspace('other');
    await c.flush();
    expect(link.saves.single.revision, 5);
    expect(link.hiddenPanels, ['other']);
  });

  uiTest('E20 only the confirmed unreadable copies are deleted', (
    tester,
  ) async {
    final link = _host()
      ..unreadable = [
        const UnreadableSurface(workspace: 'main', reason: 'invalid'),
        const UnreadableSurface(workspace: 'other', reason: 'invalid'),
      ];
    final c = await _attach(link);
    c.dismissRestoreNotice();
    final confirmed = c.projectRemoval('main')!;
    expect(confirmed.unreadable, {'main'});
    await c.forgetProject(confirmed);
    expect(link.projectForgets.single.acknowledgedUnreadable, ['main']);
    expect(link.unreadable.map((u) => u.workspace), ['other']);
    expect(c.restoreNotice, isNull);
  });

  uiTest('E23 launches in a hidden child block confirmation', (tester) async {
    final link = _host();
    final c = await _attach(link);
    final confirmed = c.projectRemoval('main')!;
    link.profileListGate = Completer<void>();
    link.runtimeListGate = Completer<void>();
    final shell = c.launchTerminal(choose: true);
    final chat = c.launchAgent(choose: true);
    c.selectWorkspace('other');
    final blocker = c.projectRemoval('main')!.blockers.single;
    expect(blocker.row.id, 'child');
    expect(blocker.pending, 2);
    await c.forgetProject(confirmed);
    expect(c.workspace('main'), isNotNull);
    link.profileListGate!.complete();
    await shell;
    expect(c.projectRemoval('main')!.blockers.single.pending, 1);
    await c.forgetProject(confirmed);
    expect(c.workspace('main'), isNotNull);
    expect(link.projectForgets, isEmpty);
    link.runtimeListGate!.complete();
    await chat;
    await c.forgetProject(c.projectRemoval('main')!);
    expect(c.workspace('main'), isNull);
    expect(c.selectedWorkspace, 'other');
  });

  uiTest('D7 freezes edits from the first flush until the reply', (
    tester,
  ) async {
    final link = _host()
      ..saveGate = Completer<void>()
      ..projectForgetGate = Completer<void>();
    final c = await _attach(link);
    c.setSidebarCollapsed(true);
    final removing = c.forgetProject(c.projectRemoval('main')!);
    expect(link.saves.single.revision, 4);
    expect(link.projectForgets, isEmpty);
    c.selectWorkspace('other');
    c.setPanelHidden('other', false);
    c.openView(workspaceOverviewKind);
    expect(c.selectedWorkspace, 'child');
    expect(c.panelHidden('other'), isTrue);
    expect(c.layout!.tabs, isEmpty);
    link.saveGate!.complete();
    await tester.pump();
    expect(link.projectForgets.single.revision, 4);
    c.selectScratch();
    c.setSidebarCollapsed(false);
    expect((await c.launchTerminal()).kind, isNot(TerminalLaunchKind.opened));
    expect(
      (await c.launchAgent(workspaceId: 'other')).kind,
      isNot(AgentLaunchKind.opened),
    );
    expect(c.selectedWorkspace, 'child');
    expect(c.document!.sidebarCollapsed, isTrue);
    link.projectForgetGate!.complete();
    await removing;
    expect(c.selectedWorkspace, isNull);
    expect(link.layoutRevision, 5);
    expect(c.saver.dirty, isFalse);
  });

  uiTest('D7 a restored chat cannot continue or restart during removal', (
    tester,
  ) async {
    final link = _host()..projectForgetGate = Completer<void>();
    link.storedLayout = jsonOf(
      docOf([
        tabOf(
          'chat',
          paneOf(
            'pane',
            kind: agentChatKind,
            ws: 'other',
            item: 'saved-item',
            state: {'sessionId': 'saved', 'runtimeName': 'Claude Code'},
          ),
        ),
      ], selected: 'child'),
    );
    link.agentRecordMap['saved'] = const AgentRecord(
      known: true,
      workspaceAvailable: true,
      workspace: 'other',
    );
    final c = await _attach(link);
    expect(c.agents.linkOf('pane')!.canContinue, isTrue);
    final removing = c.forgetProject(c.projectRemoval('main')!);
    await tester.pump();
    expect(link.projectForgets.single.revision, 3);
    await c.agents.continueSession('pane');
    await c.agents.newSession('pane');
    expect(link.agentContinues, isEmpty);
    expect(link.agentStarts, isEmpty);
    link.projectForgetGate!.complete();
    await removing;
    await c.agents.continueSession('pane');
    expect(link.agentContinues.single.sessionId, 'saved');
  });

  uiTest(
    'D7 an earlier chat start keeps its session when another project is removed',
    (tester) async {
      final link = _host()
        ..agentStartGate = Completer<void>()
        ..projectForgetGate = Completer<void>();
      final c = await _attach(link);
      await c.launchAgent(workspaceId: 'other');
      final pane = c.document!.surface('other').panes.single.id;
      final removing = c.forgetProject(c.projectRemoval('main')!);
      await tester.pump();
      expect(link.projectForgets.single.revision, 4);
      link.agentStartGate!.complete();
      await tester.pump();
      final session = c.agents.linkOf(pane)!.sessionId;
      expect(session, isNotNull);
      expect(link.saves, hasLength(1));
      link.projectForgetGate!.complete();
      await removing;
      await c.flush();
      expect(
        storedOf(link.storedLayout!).pane(pane)!.state['sessionId'],
        session,
      );
      expect(link.layoutRevision, 6);
    },
  );

  uiTest('D7 failed flush leaves the whole project intact', (tester) async {
    final link = _host();
    link.saveAnswers.add(RpcException(ErrorCode.internalError, 'disk full'));
    final c = await _attach(link);
    c.selectWorkspace('main');
    await c.forgetProject(c.projectRemoval('main')!);
    expect(link.projectForgets, isEmpty);
    expect(link.records.map((w) => w.id), ['main', 'child', 'other']);
    expect(c.selectedWorkspace, 'main');
    expect(c.saver.dirty, isTrue);
    expect(c.message, contains('disk full'));
  });

  uiTest('P5 changed membership during the flush invalidates consent', (
    tester,
  ) async {
    final link = _host()..saveGate = Completer<void>();
    final c = await _attach(link);
    c.selectWorkspace('main');
    final removing = c.forgetProject(c.projectRemoval('main')!);
    link.emitWorkspaceChanged(_member('child', generation: 8));
    await tester.pump();
    expect(c.workspace('child')!.generation, 8);
    link.saveGate!.complete();
    await removing;
    expect(c.workspace('main'), isNotNull);
    expect(c.selectedWorkspace, 'main');
  });

  uiTest('D7 lost reply requires reconciliation before saving', (tester) async {
    final link = _host();
    link.projectForgetAnswers.add(
      ConnectionClosedException(
        const CloseReason(CloseReason.closedLocally, 'lost'),
      ),
    );
    final c = await _attach(link);
    await c.forgetProject(c.projectRemoval('main')!);
    c.setSidebarCollapsed(true);
    await c.flush();
    expect(link.saves, isEmpty);
    expect(c.message, contains('could not be confirmed'));
    c.detach();
    final next = _host()
      ..layoutRevision = 4
      ..hiddenPanels = ['other'];
    next.records.removeWhere((w) => w.id != 'other');
    next.storedLayout = jsonOf(docOf([tabOf('scratch', paneOf('note'))]));
    await c.attach(next);
    expect(c.selectedWorkspace, isNull);
    expect(c.panelHidden('child'), isFalse);
    expect(c.saver.dirty, isFalse);
    c.selectWorkspace('other');
    await c.flush();
    expect(next.projectForgets, isEmpty);
    expect(next.saves.single.revision, 5);
    expect(next.hiddenPanels, ['other']);
    expect(storedOf(next.saves.single.layout).selected, 'other');
  });
}
