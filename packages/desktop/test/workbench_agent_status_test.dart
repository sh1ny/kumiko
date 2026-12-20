import 'package:desktop/src/agent/agent_pane_view.dart';
import 'package:domain/domain.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:host_protocol/host_protocol.dart';

import 'support/fake_host.dart';
import 'support/workbench_support.dart';

/// Workspaces A and B, no tabs, A selected; OMP-capable when [omp].
FakeHostLink _folders({bool omp = false}) {
  final host = linkWith(
    docOf([], selected: 'A'),
    records: [workspaceRecord('A'), workspaceRecord('B')],
    hello: helloResult(
      capabilities: {
        Capability.workbench,
        Capability.projectFrame,
        Capability.terminal,
        Capability.agent,
        if (omp) Capability.omp,
      },
    ),
  );
  if (omp) {
    host.runtimes = const RuntimeListResult(
      profiles: [
        RuntimeProfile(
          id: 'native-omp',
          name: 'Native OMP',
          runtimeKind: 'omp',
          executable: '/omp',
        ),
      ],
      defaults: [
        RuntimeDefault(
          runtimeKind: 'omp',
          available: true,
          profileId: 'native-omp',
        ),
      ],
    );
  }
  return host;
}

/// Starts a chat in A and returns its pane id and session id.
Future<(String, String)> _chatInA(
  WidgetTester tester,
  Rig rig, {
  String runtimeKind = 'claude-code',
}) async {
  rig.controller.selectWorkspace('A');
  Set<String> chats() => {
    for (final p in rig.controller.document!.surface('A').panes)
      if (p.kind == 'agent-chat') p.id,
  };
  final before = chats();
  await rig.controller.launchAgent(runtimeKind: runtimeKind);
  await flush(tester);
  final pane = chats().difference(before).single;
  return (pane, rig.controller.agents.linkOf(pane)!.sessionId!);
}

void _request(FakeHostLink host, String session, String id) =>
    host.agentRequestSource.add(
      AgentPermissionRequestedParams(
        sessionId: session,
        requestId: id,
        title: 'npm test',
        options: const [
          AgentPermissionOption(
            optionId: 'allow',
            name: 'Allow',
            kind: 'allow_once',
          ),
          AgentPermissionOption(
            optionId: 'reject',
            name: 'Reject',
            kind: 'reject_once',
          ),
        ],
      ),
    );

/// The status line of [workspace]'s sidebar entry, or null when it has none.
String? _status(WidgetTester tester, String workspace) {
  final line = find.descendant(
    of: key('ws-status-$workspace'),
    matching: find.byType(Text),
  );
  if (line.evaluate().isEmpty) return null;
  return tester.widget<Text>(line).data;
}

void main() {
  uiTest('chat pane shows each Kumiko tools status line', (tester) async {
    final host = linkWith(
      docOf([], selected: 'A'),
      records: [workspaceRecord('A')],
      hello: helloResult(
        capabilities: {
          Capability.workbench,
          Capability.projectFrame,
          Capability.terminal,
          Capability.agent,
        },
      ),
    );
    final rig = await pumpRig(tester, host);
    await rig.controller.launchAgent();
    await flush(tester);
    final pane = rig.layout.active!.panes.single.id;
    final session = rig.controller.agents.linkOf(pane)!.sessionId!;
    Iterable<String> tools() => tester
        .widgetList<AgentDetailItem>(find.byType(AgentDetailItem))
        .map((item) => item.text)
        .where((text) => text.startsWith('Tools'));
    final notice = find.byKey(Key('agent-tools-notice-$pane'));
    var seq = 0;
    for (final (tools_, short, text) in [
      (
        const AgentTools(AgentToolsStatus.notYetUsed),
        'Tools not yet used',
        null,
      ),
      (const AgentTools(AgentToolsStatus.connected), 'Tools connected', null),
      (
        const AgentTools(AgentToolsStatus.notStarted),
        'Tools not started by the adapter',
        null,
      ),
      (
        const AgentTools(
          AgentToolsStatus.unavailable,
          reason: 'endpoint-unavailable: path too long',
        ),
        'Tools unavailable',
        'Kumiko tools unavailable: endpoint-unavailable: path too long',
      ),
      (
        const AgentTools(
          AgentToolsStatus.unavailable,
          reason: 'for claude-agent-acp 0.99.1: no MCP server started',
        ),
        'Tools unavailable',
        'Kumiko tools unavailable for claude-agent-acp 0.99.1: '
            'no MCP server started',
      ),
    ]) {
      host.agentState(session, AgentState.idle, ++seq, tools_);
      await tester.pump();
      expect(tools(), [short], reason: 'status ${tools_.status.name}');
      if (text == null) {
        expect(notice, findsNothing, reason: 'status ${tools_.status.name}');
      } else {
        expect(tester.widget<Text>(notice).data, text);
      }
    }
  });

  uiTest('no tools line before the host reports a status', (tester) async {
    final host = linkWith(
      docOf([], selected: 'A'),
      records: [workspaceRecord('A')],
      hello: helloResult(
        capabilities: {
          Capability.workbench,
          Capability.projectFrame,
          Capability.terminal,
          Capability.agent,
        },
      ),
    );
    final rig = await pumpRig(tester, host);
    await rig.controller.launchAgent();
    await flush(tester);
    expect(
      tester
          .widgetList<AgentDetailItem>(find.byType(AgentDetailItem))
          .where((item) => item.text.startsWith('Tools')),
      isEmpty,
    );
  });

  uiTest(
    'inactive split tab reports later agent activity and failure over first idle agent',
    (tester) async {
      final host = linkWith(
        docOf([
          tabOf('overview', overviewOf('overview-pane', 'A')),
        ], selected: 'A'),
        records: [workspaceRecord('A')],
        hello: helloResult(
          capabilities: {
            Capability.workbench,
            Capability.projectFrame,
            Capability.terminal,
            Capability.agent,
          },
        ),
      );
      final rig = await pumpRig(tester, host);
      await rig.controller.launchAgent();
      await flush(tester);
      final first = rig.layout.active!.panes.single;
      final splitTab = rig.layout.activeTab!;
      final firstSession = rig.controller.agents.linkOf(first.id)!.sessionId!;
      await rig.controller.launchAgent();
      await flush(tester);
      final second = rig.layout.active!.panes.single;
      final secondTab = rig.layout.activeTab!;
      final secondSession = rig.controller.agents.linkOf(second.id)!.sessionId!;

      rig.controller.activateTab(splitTab);
      rig.controller.moveTabIntoSplit(secondTab, SplitDirection.horizontal);
      rig.controller.activateTab('overview');
      await flush(tester);
      expect(rig.layout.tab(splitTab)!.panes.map((pane) => pane.id), [
        first.id,
        second.id,
      ]);
      expect(rig.controller.agents.linkOf(first.id)!.statusLabel, 'Idle');
      final badge = 'tab-agent-status-$splitTab';
      expect(inside(badge, find.text('Idle')), findsOneWidget);

      var seq = 0;
      for (final (state, label) in [
        (AgentState.running, 'Running'),
        (AgentState.stopping, 'Stopping'),
        (AgentState.failed, 'Failed'),
      ]) {
        host.agentState(secondSession, state, ++seq);
        await tester.pump();
        expect(
          inside(badge, find.text(label)),
          findsOneWidget,
          reason: '$label in a later pane must not be masked by Idle',
        );
        expect(inside(badge, find.text('Idle')), findsNothing);
        expect(rig.layout.activeTab, 'overview');
      }

      // Approval stays visible even when another contained session failed.
      host.agentState(firstSession, AgentState.waitingApproval);
      await tester.pump();
      expect(inside(badge, find.text('Waiting for approval')), findsOneWidget);
      expect(rig.layout.activeTab, 'overview');

      // The aggregate must depend on urgency, not the order of the panes.
      host.agentState(firstSession, AgentState.failed, 2);
      host.agentState(secondSession, AgentState.running, ++seq);
      await tester.pump();
      expect(inside(badge, find.text('Failed')), findsOneWidget);
      expect(rig.layout.activeTab, 'overview');
    },
  );

  group('agent status on the folder list', () {
    uiTest('a pending request survives moving its chat into another tab, '
        "shows on A's entry while B is selected, and is still pending with "
        'its options and unanswered after A is selected', (tester) async {
      final host = _folders();
      final rig = await pumpRig(tester, host);
      final (pane, id) = await _chatInA(tester, rig);
      final chatTab = rig.layout.activeTab!;
      host.agentState(id, AgentState.waitingApproval, 1);
      _request(host, id, 'request');
      await tester.pump();

      // The chat moves into a split of another of A's tabs.
      await rig.controller.launchTerminal();
      await flush(tester);
      final otherTab = rig.layout.activeTab!;
      expect(otherTab, isNot(chatTab));
      rig.controller.moveTabIntoSplit(chatTab, SplitDirection.horizontal);
      await flush(tester);
      expect(rig.layout.tab(chatTab), isNull);
      expect(rig.layout.tab(otherTab)!.panes.map((p) => p.id), contains(pane));

      rig.controller.selectWorkspace('B');
      await tester.pump();
      expect(_status(tester, 'A'), 'Waiting for approval');
      expect(_status(tester, 'B'), isNull);

      rig.controller.selectWorkspace('A');
      await tester.pump();
      final link = rig.controller.agents.linkOf(pane)!;
      expect(link.permissions.single.pending, isTrue);
      expect(link.permissions.single.request.options.map((o) => o.optionId), [
        'allow',
        'reject',
      ]);
      expect(_status(tester, 'A'), 'Waiting for approval');
      expect(rig.layout.tab(otherTab)!.panes.map((p) => p.id), contains(pane));
      expect(host.agentReplies, isEmpty);
    });

    uiTest('approval waiting in hidden A shows on A\'s entry and B stays '
        'selected', (tester) async {
      final host = _folders();
      final rig = await pumpRig(tester, host);
      final (_, first) = await _chatInA(tester, rig);
      final (_, second) = await _chatInA(tester, rig);
      host.agentState(second, AgentState.running, 1);
      rig.controller.selectWorkspace('B');
      await tester.pump();
      expect(_status(tester, 'A'), 'Running');

      host.agentState(first, AgentState.waitingApproval, 1);
      _request(host, first, 'request');
      await tester.pump();

      expect(_status(tester, 'A'), 'Waiting for approval');
      expect(rig.controller.selectedWorkspace, 'B');
    });

    uiTest('the collapsed sidebar\'s expand control marks a waiting approval '
        'until it is answered', (tester) async {
      final host = _folders();
      final rig = await pumpRig(tester, host);
      final (pane, id) = await _chatInA(tester, rig);
      host.agentState(id, AgentState.running, 1);
      rig.controller.selectWorkspace('B');
      rig.controller.setSidebarCollapsed(true);
      await tester.pump();
      expect(key('expand-sidebar'), findsOneWidget);
      expect(key('expand-approval'), findsNothing);

      host.agentState(id, AgentState.waitingApproval, 2);
      _request(host, id, 'request');
      await tester.pump();
      expect(key('expand-approval'), findsOneWidget);
      expect(
        tester.widget<IconButton>(key('expand-sidebar')).tooltip,
        'Expand sidebar. A chat is waiting for approval.',
      );

      await rig.controller.agents.replyPermission(pane, 'request', 'allow');
      host.agentResolvedSource.add(
        AgentPermissionResolvedParams(
          sessionId: id,
          requestId: 'request',
          outcome: AgentPermissionOutcome.selected,
          optionId: 'allow',
        ),
      );
      host.agentState(id, AgentState.running, 3);
      await flush(tester);
      expect(key('expand-approval'), findsNothing);
      expect(rig.controller.selectedWorkspace, 'B');
    });

    uiTest('an idle root with a running child shows delegated work on its '
        'folder', (tester) async {
      final host = _folders();
      final rig = await pumpRig(tester, host);
      final (_, id) = await _chatInA(tester, rig);
      rig.controller.selectWorkspace('B');
      host.agentStateSource.add(
        AgentStateParams(
          sessionId: id,
          seq: 1,
          state: AgentState.idle,
          delegated: const AgentDelegated(activeChildren: 1),
        ),
      );
      await tester.pump();

      expect(_status(tester, 'A'), 'Delegated work running');
    });

    uiTest('an idle OMP root with unconfirmed work shows that OMP may still be '
        'working', (tester) async {
      final host = _folders(omp: true);
      final rig = await pumpRig(tester, host);
      final (_, id) = await _chatInA(tester, rig, runtimeKind: 'omp');
      rig.controller.selectWorkspace('B');
      host.agentStateSource.add(
        AgentStateParams(
          sessionId: id,
          seq: 1,
          state: AgentState.idle,
          delegated: const AgentDelegated(incomplete: true),
        ),
      );
      await tester.pump();

      expect(_status(tester, 'A'), 'OMP may still be working');
    });

    uiTest('a folder whose only working chat goes idle with no delegated work '
        'shows no status', (tester) async {
      final host = _folders();
      final rig = await pumpRig(tester, host);
      final (_, id) = await _chatInA(tester, rig);
      host.agentState(id, AgentState.running, 1);
      await tester.pump();
      expect(_status(tester, 'A'), 'Running');

      host.agentStateSource.add(
        AgentStateParams(
          sessionId: id,
          seq: 2,
          state: AgentState.idle,
          delegated: const AgentDelegated(),
        ),
      );
      await tester.pump();

      expect(_status(tester, 'A'), isNull);
      expect(key('ws-status-A'), findsNothing);
    });
  });
}
