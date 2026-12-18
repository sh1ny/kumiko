import 'dart:async';

import 'package:desktop/src/agent/agent_controller.dart';
import 'package:desktop/src/terminal/terminal_controller.dart';
import 'package:desktop/src/workbench_controller.dart';
import 'package:domain/domain.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:host_protocol/host_protocol.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_host.dart';
import 'support/workbench_support.dart';

const _capabilities = {
  Capability.workbench,
  Capability.projectFrame,
  Capability.terminal,
  Capability.agent,
};

/// Workspaces A, B and C, labelled alpha, bravo and charlie, none with tabs.
FakeHostLink _host({List<WorkspaceRecord>? records}) => linkWith(
  docOf(const [], selected: 'A'),
  records:
      records ??
      [
        workspaceRecord('A', label: 'alpha'),
        workspaceRecord('B', label: 'bravo'),
        workspaceRecord('C', label: 'charlie'),
      ],
  hello: helloResult(capabilities: _capabilities),
);

/// Opens a terminal in [workspace]'s surface and returns its pane id.
Future<String> _terminalIn(
  WidgetTester tester,
  Rig rig,
  String workspace,
) async {
  rig.controller.selectWorkspace(workspace);
  await tester.pump();
  final launched = await rig.controller.launchTerminal();
  expect(launched.kind, TerminalLaunchKind.opened);
  await flush(tester);
  await tester.pumpAndSettle();
  return rig.controller.document!.surface(workspace).panes.last.id;
}

TerminalLink _terminal(Rig rig, String pane) =>
    rig.controller.terminals.linkOf(pane)!;

/// The close warning's line for [pane].
String _item(WidgetTester tester, String pane) =>
    tester.widget<Text>(key('close-warning-item-$pane')).data!;

Future<void> _confirm(WidgetTester tester) async {
  await tester.tap(key('close-warning-confirm'));
  await flush(tester);
  await tester.pumpAndSettle();
}

void main() {
  group('a close warning names its folder and closes only its own panes', () {
    uiTest("a held activity answer's warning names A, and confirming over B "
        "ends only A's shell", (tester) async {
      final link = _host();
      final rig = await pumpRig(tester, link);
      final a = await _terminalIn(tester, rig, 'A');
      final b = await _terminalIn(tester, rig, 'B');
      final ta = _terminal(rig, a).terminalId!;
      final tb = _terminal(rig, b).terminalId!;
      link.setBusy(ta, ['vim']);
      link.setBusy(tb, ['vim']);

      rig.controller.selectWorkspace('A');
      await tester.pump();
      link.activityGate = Completer<void>();
      await tester.tap(key('close-pane-$a'));
      await tester.pump();
      rig.controller.selectWorkspace('B');
      await tester.pump();
      link.activityGate!.complete();
      await flush(tester);
      await tester.pumpAndSettle();

      expect(key('close-warning'), findsOneWidget);
      expect(_item(tester, a), allOf(contains('alpha'), contains('vim')));
      expect(key('close-warning-item-$b'), findsNothing);
      await _confirm(tester);
      expect(link.closed, [ta]);
      link.emitExit(ta);
      await flush(tester);
      await tester.pumpAndSettle();

      expect(rig.controller.document!.surface('A').panes, isEmpty);
      expect(rig.controller.selectedWorkspace, 'B');
      expect(rig.layout.panes.single.id, b);
      expect(_terminal(rig, b).status, TerminalStatus.live);
    });

    uiTest('Cancel on a warning shown over B keeps both terminals and every '
        'pane', (tester) async {
      final link = _host();
      final rig = await pumpRig(tester, link);
      final a = await _terminalIn(tester, rig, 'A');
      final b = await _terminalIn(tester, rig, 'B');
      link.setBusy(_terminal(rig, a).terminalId!, ['vim']);
      link.setBusy(_terminal(rig, b).terminalId!, ['vim']);

      rig.controller.selectWorkspace('A');
      await tester.pump();
      link.activityGate = Completer<void>();
      await tester.tap(key('close-pane-$a'));
      await tester.pump();
      rig.controller.selectWorkspace('B');
      await tester.pump();
      link.activityGate!.complete();
      await flush(tester);
      await tester.pumpAndSettle();
      await tester.tap(key('close-warning-cancel'));
      await flush(tester);
      await tester.pumpAndSettle();

      expect(link.closed, isEmpty);
      expect(rig.controller.document!.surface('A').panes.single.id, a);
      expect(rig.controller.document!.surface('B').panes.single.id, b);
      expect(_terminal(rig, a).status, TerminalStatus.live);
      expect(_terminal(rig, b).status, TerminalStatus.live);
      expect(rig.controller.selectedWorkspace, 'B');
    });

    uiTest('a tab close whose chip has left the strip shows its warning over '
        "C's empty state and closes A's tab on confirm", (tester) async {
      final link = _host();
      final rig = await pumpRig(tester, link);
      final a = await _terminalIn(tester, rig, 'A');
      final ta = _terminal(rig, a).terminalId!;
      link.setBusy(ta, ['vim']);
      final tab = rig.controller.document!.surface('A').tabs.single.id;

      link.activityGate = Completer<void>();
      await tester.tap(key('close-$tab'));
      await tester.pump();
      rig.controller.selectWorkspace('C');
      await tester.pump();
      expect(key('empty-state'), findsOneWidget);
      link.activityGate!.complete();
      await flush(tester);
      await tester.pumpAndSettle();

      expect(key('close-warning'), findsOneWidget);
      expect(key('empty-state'), findsOneWidget);
      expect(_item(tester, a), contains('alpha'));
      await _confirm(tester);
      expect(link.closed, [ta]);
      link.emitExit(ta);
      await flush(tester);
      await tester.pumpAndSettle();

      expect(rig.controller.document!.surface('A').tabs, isEmpty);
      expect(rig.controller.selectedWorkspace, 'C');
    });

    uiTest('a workspace with the same name as another, or named Scratch, is '
        'named with its path', (tester) async {
      final link = _host(
        records: [
          workspaceRecord('A', label: 'app', path: '/one/app'),
          workspaceRecord('B', label: 'app', path: '/two/app'),
          workspaceRecord('C', label: 'Scratch', path: '/work/Scratch'),
          workspaceRecord('D', label: 'docs'),
        ],
      );
      final rig = await pumpRig(tester, link);

      expect(rig.controller.folderName('A'), 'app (/one/app)');
      expect(rig.controller.folderName('B'), 'app (/two/app)');
      expect(rig.controller.folderName('C'), 'Scratch (/work/Scratch)');
      expect(
        rig.controller.folderName(null),
        rig.controller.scratchPath == null
            ? 'Scratch'
            : 'Scratch (${rig.controller.scratchPath})',
      );
      expect(rig.controller.folderName('D'), 'docs');
    });
  });

  group('a close ends only the shell or chat it checked', () {
    uiTest('a shell started in the pane before confirmation keeps running '
        'and its pane stays', (tester) async {
      final link = _host();
      final rig = await pumpRig(tester, link);
      final a = await _terminalIn(tester, rig, 'A');
      final first = _terminal(rig, a).terminalId!;
      link.setBusy(first, ['vim']);

      link.activityGate = Completer<void>();
      await tester.tap(key('close-pane-$a'));
      await tester.pump();
      link.emitExit(first, status: 1);
      await flush(tester);
      await tester.pumpAndSettle();
      await tester.tap(key('start-shell-$a'));
      await flush(tester);
      await tester.pumpAndSettle();
      final second = _terminal(rig, a).terminalId!;
      expect(second, isNot(first));
      expect(_terminal(rig, a).status, TerminalStatus.live);
      rig.controller.selectWorkspace('B');
      await tester.pump();
      link.activityGate!.complete();
      await flush(tester);
      await tester.pumpAndSettle();

      expect(_item(tester, a), contains('vim'));
      await _confirm(tester);

      expect(link.closed, isEmpty);
      expect(_terminal(rig, a).terminalId, second);
      expect(_terminal(rig, a).status, TerminalStatus.live);
      expect(rig.controller.document!.surface('A').panes.single.id, a);
      expect(rig.controller.selectedWorkspace, 'B');
    });

    uiTest('a chat continued before confirmation keeps running while the '
        "checked terminal's shell ends", (tester) async {
      final link = _host();
      final rig = await pumpRig(tester, link);
      await rig.controller.launchAgent();
      await flush(tester);
      await tester.pumpAndSettle();
      final chat = rig.layout.panes.single.id;
      final agent = rig.controller.agents.linkOf(chat)!;
      final id = agent.sessionId!;
      link.agentState(id, AgentState.running, 1);
      await rig.controller.splitWithTerminal(chat, SplitDirection.vertical);
      await flush(tester);
      await tester.pumpAndSettle();
      final shell = rig.layout.panes.firstWhere((p) => p.id != chat).id;
      final terminal = _terminal(rig, shell).terminalId!;
      link.setBusy(terminal, ['vim']);
      final tab = rig.layout.tabs.single.id;

      link.activityGate = Completer<void>();
      await tester.tap(key('close-$tab'));
      await tester.pump();
      link.agentExit(id, reason: AgentExitReason.failed);
      await flush(tester);
      expect(agent.canContinue, isTrue);
      link.activityGate!.complete();
      await flush(tester);
      await tester.pumpAndSettle();
      expect(_item(tester, shell), contains('vim'));

      await rig.controller.agents.continueSession(chat);
      await flush(tester);
      expect(agent.phase, AgentLinkPhase.live);
      final calls = link.calls.length;
      await _confirm(tester);

      expect(link.closed, [terminal]);
      expect(
        link.calls.skip(calls).where((c) => c.startsWith('agent/close')),
        isEmpty,
      );
      expect(identical(rig.controller.agents.linkOf(chat), agent), isTrue);
      expect(agent.phase, AgentLinkPhase.live);
      expect(rig.controller.document!.surface('A').pane(chat), isNotNull);
    });

    uiTest('a chat continued while its confirmed close waits on the draft '
        'save keeps its new run', (tester) async {
      final link = _host();
      final rig = await pumpRig(tester, link);
      await rig.controller.launchAgent();
      await flush(tester);
      await tester.pumpAndSettle();
      final chat = rig.layout.panes.single.id;
      final agent = rig.controller.agents.linkOf(chat)!;
      final id = agent.sessionId!;
      link.agentExit(id, reason: AgentExitReason.failed);
      await flush(tester);
      expect(agent.canContinue, isTrue);

      agent.prompt.text = 'a note to keep';
      link.draftSaveGate = Completer<void>();
      final calls = link.calls.length;
      final closing = rig.controller.agents.closeConfirmed(chat);
      await tester.pump();
      expect(link.draftSaves, isNotEmpty, reason: 'the close waits on it');

      await rig.controller.agents.continueSession(chat);
      await flush(tester);
      expect(agent.phase, AgentLinkPhase.live);
      link.draftSaveGate!.complete();
      await closing;
      await flush(tester);

      expect(
        link.calls.skip(calls).where((c) => c.startsWith('agent/close')),
        isEmpty,
      );
      expect(identical(rig.controller.agents.linkOf(chat), agent), isTrue);
      expect(agent.phase, AgentLinkPhase.live);
      expect(rig.controller.document!.surface('A').pane(chat), isNotNull);
    });
  });
}
