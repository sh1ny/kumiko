import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:desktop/src/workbench_controller.dart';
import 'package:desktop/src/workbench_page.dart';
import 'package:domain/domain.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:host_protocol/host_protocol.dart';

import 'support/fake_host.dart';
import 'support/workbench_support.dart';

const _capabilities = {
  Capability.workbench,
  Capability.projectFrame,
  Capability.terminal,
  Capability.agent,
};

/// A scripted host with workspaces [ids] and the stored [layout].
FakeHostLink _host(
  LayoutDocument? layout, {
  List<String> ids = const ['A', 'B'],
}) => linkWith(
  layout,
  records: [for (final id in ids) workspaceRecord(id)],
  hello: helloResult(capabilities: _capabilities),
);

/// A tab of [count] panes bound to [ws], in a balanced tree of splits.
LayoutTabNode _grid(String id, int count, String? ws) {
  var n = 0;
  LayoutNode build(int panes, SplitDirection direction) {
    if (panes == 1) return paneOf('$id-p${++n}', ws: ws);
    final other = direction == SplitDirection.horizontal
        ? SplitDirection.vertical
        : SplitDirection.horizontal;
    final first = build(panes ~/ 2, other);
    final second = build(panes - panes ~/ 2, other);
    return splitOf(
      '$id-s${n}x${first.id}',
      first,
      second,
      direction: direction,
    );
  }

  return tabOf(id, build(count, SplitDirection.horizontal));
}

/// A's two tabs, the second split at 0.3 with its right pane focused, and
/// B's one tab.
LayoutDocument _twoSurfaces({String? selected = 'A'}) => docOf(
  [
    tabOf('a1', overviewOf('pa1', 'A')),
    tabOf(
      'a2',
      splitOf(
        'sa2',
        paneOf('pa2', ws: 'A'),
        paneOf('pa3', ws: 'A'),
        ratio: 0.3,
      ),
      focused: 'pa3',
    ),
    tabOf('b1', overviewOf('pb1', 'B')),
  ],
  active: 'a2',
  selected: selected,
);

BuildContext _page(WidgetTester tester) =>
    tester.element(find.byType(WorkbenchPage));

Uint8List _bytes(String s) => Uint8List.fromList(utf8.encode(s));

void main() {
  group('switching surfaces', () {
    uiTest("switching to B and back shows A's tab 2 with its right pane "
        'focused and the same splits and ratios', (tester) async {
      final rig = await pumpRig(tester, _host(_twoSurfaces()));
      final before = jsonOf(rig.controller.document!);
      expect(key('focused-pane-pa3'), findsOneWidget);

      await tester.tap(key('ws-B'));
      await tester.pump();
      expect(rig.layout.tabs.single.id, 'b1');
      expect(key('pane-pb1'), findsOneWidget);
      expect(key('tab-a2'), findsNothing);

      await tester.tap(key('ws-A'));
      await tester.pump();
      expect(rig.layout.activeTab, 'a2');
      expect(rig.layout.focusedPane, 'pa3');
      expect(rig.controller.ratioOf('sa2'), 0.3);
      expect(key('focused-pane-pa3'), findsOneWidget);
      expect(key('split-handle-sa2'), findsOneWidget);
      expect(jsonOf(rig.controller.document!), before);
    });

    uiTest("a workspace with no tabs shows the empty state, and A's tabs are "
        'unchanged', (tester) async {
      final rig = await pumpRig(
        tester,
        _host(_twoSurfaces(), ids: ['A', 'B', 'C']),
      );
      final a = rig.controller.document!.surface('A');

      rig.controller.selectWorkspace('C');
      await tester.pump();
      expect(rig.layout.tabs, isEmpty);
      expect(key('empty-state'), findsOneWidget);
      expect(key('tab-a1'), findsNothing);
      expect(identical(rig.controller.document!.surface('A'), a), isTrue);
    });

    uiTest('an unavailable workspace shows its own tabs, each bound to it, '
        "and no other surface's tab", (tester) async {
      final link = _host(_twoSurfaces(selected: 'B'));
      link.records[0] = workspaceRecord(
        'A',
        availability: Availability.unavailable,
        reason: 'the folder is gone',
      );
      final rig = await pumpRig(tester, link);

      rig.controller.selectWorkspace('A');
      await tester.pump();
      expect(rig.layout.tabs.map((t) => t.id), ['a1', 'a2']);
      expect(rig.layout.panes.map((p) => p.workspace).toSet(), {'A'});
      expect(key('tab-b1'), findsNothing);
    });

    uiTest('opening a folder selects it and shows its own surface; new tabs '
        'bind to it', (tester) async {
      final picker = FakePicker()..next = '/work/new';
      final link = _host(_twoSurfaces());
      final rig = await pumpRig(tester, link, picker: picker);

      await tester.tap(find.byTooltip('Open folder'));
      await flush(tester);
      final opened = rig.controller.selectedWorkspace!;
      expect(opened, isNot('A'));
      expect(rig.layout.tabs, isEmpty);
      expect(key('empty-state'), findsOneWidget);

      await tester.tap(key('add-tab'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Workspace overview'));
      await tester.pumpAndSettle();
      expect((rig.layout.tabs.single.root as PaneNode).workspace, opened);
      expect(rig.controller.document!.surface('A').tabs, hasLength(2));
    });
    uiTest("switching between A's long tab strip and B's short one keeps "
        "A's scroll position", (tester) async {
      await pumpRig(
        tester,
        _host(
          docOf(
            [
              for (var i = 1; i <= 30; i++)
                tabOf('a$i', paneOf('pa$i', ws: 'A')),
              tabOf('b1', overviewOf('pb1', 'B')),
            ],
            active: 'a30',
            selected: 'A',
          ),
        ),
      );
      ScrollPosition strip() => tester
          .state<ScrollableState>(
            find.descendant(
              of: key('tab-strip'),
              matching: find.byType(Scrollable),
            ),
          )
          .position;

      final end = strip().maxScrollExtent;
      expect(end, greaterThan(0));
      strip().jumpTo(end);
      await tester.pump();

      await tester.tap(key('ws-B'));
      await tester.pump();
      expect(strip().pixels, 0);

      await tester.tap(key('ws-A'));
      await tester.pump();
      expect(strip().pixels, end);
      expect(
        tester.getRect(key('tab-a30')).right,
        lessThanOrEqualTo(tester.getRect(key('tab-strip')).right),
      );
    });
  });

  group('hidden surfaces', () {
    uiTest("a reply streamed and finished while B is shown sends nothing to "
        "A's session and shows once in A", (tester) async {
      final link = _host(docOf(const [], selected: 'A'));
      final rig = await pumpRig(tester, link);
      await rig.controller.launchAgent();
      await flush(tester);
      final pane = rig.layout.panes.single.id;
      final agent = rig.controller.agents.linkOf(pane)!;
      final id = agent.sessionId!;
      link.agentState(id, AgentState.running, 1);
      await flush(tester);

      rig.controller.selectWorkspace('B');
      await tester.pump();
      final calls = List<String>.of(link.calls);
      for (final part in ['Built while ', 'A was hidden.']) {
        link.agentEvent(id, AgentEvent.text(AgentEventKind.agentText, part));
      }
      link.agentEvent(id, AgentEvent.turn('end_turn'));
      link.agentTurnSource.add(AgentTurnEndedParams(sessionId: id));
      link.agentState(id, AgentState.idle, 2);
      await flush(tester);

      expect(rig.controller.selectedWorkspace, 'B');
      expect(key('pane-pb1'), findsNothing);
      expect(key('agent-transcript-$pane'), findsNothing);
      expect(link.calls, calls, reason: 'nothing is sent to the host');
      expect(link.agentPrompts, isEmpty);
      expect(identical(rig.controller.agents.linkOf(pane), agent), isTrue);
      expect(agent.statusLabel, 'Idle');

      rig.controller.selectWorkspace('A');
      await flush(tester);
      expect(rig.layout.panes.single.id, pane);
      expect(agent.sessionId, id);
      expect(agent.workspaceId, 'A');
      expect(
        inside(
          'agent-transcript-$pane',
          find.textContaining('Built while A was hidden.'),
        ),
        findsOneWidget,
      );
      expect(link.agentStarts, hasLength(1));
      expect(link.agentPrompts, isEmpty);
    });

    uiTest('a shell in a hidden surface keeps running and its output is '
        'there on return', (tester) async {
      final link = _host(docOf(const [], selected: 'A'));
      final rig = await pumpRig(tester, link);
      await launch(tester);
      final pane = rig.layout.panes.single.id;
      final terminal = link.lastTerminal;
      final surfaces = rig.surfaces.made.length;

      rig.controller.selectWorkspace('B');
      await tester.pump();
      terminal.send(_bytes('built while hidden'));
      await flush(tester);

      expect(link.closed, isEmpty);
      expect(rig.surfaces.last.fedAll, utf8.encode('built while hidden'));

      rig.controller.selectWorkspace('A');
      await tester.pump();
      expect(rig.layout.panes.single.id, pane);
      expect(rig.surfaces.made, hasLength(surfaces), reason: 'not recreated');
      expect(rig.controller.terminals.linkOf(pane), isNotNull);
    });

    uiTest("a shell that exits in a hidden surface removes only its pane; B's "
        'tabs, active tab and focus are unchanged', (tester) async {
      final link = _host(_twoSurfaces());
      final rig = await pumpRig(tester, link);
      await tester.tap(key('tab-a1'));
      await tester.pump();
      await rig.controller.splitWithTerminal('pa1', SplitDirection.vertical);
      await flush(tester);
      final shell = rig.layout.tab('a1')!.paneCount;
      expect(shell, 2);

      rig.controller.selectWorkspace('B');
      await tester.pump();
      final b = jsonEncode(layoutToJson(rig.layout));
      link.emitExit(link.lastTerminal.id);
      await flush(tester);
      await tester.pumpAndSettle();

      expect(jsonEncode(layoutToJson(rig.layout)), b);
      expect(rig.controller.selectedWorkspace, 'B');
      final a = rig.controller.document!.surface('A');
      expect(a.tab('a1')!.root.id, 'pa1');
      expect(a.tabs.map((t) => t.id), ['a1', 'a2']);
    });
  });

  group("a session's execution target never changes", () {
    uiTest('selecting B and then A sends the session nothing, and the next '
        "prompt reaches the same session in A's path", (tester) async {
      final link = _host(docOf(const [], selected: 'A'));
      final rig = await pumpRig(tester, link);
      await rig.controller.launchAgent();
      await flush(tester);
      final pane = rig.layout.panes.single.id;
      final agent = rig.controller.agents.linkOf(pane)!;
      final id = agent.sessionId!;
      link.agentState(id, AgentState.idle, 1);
      await flush(tester);
      final calls = List<String>.of(link.calls);

      rig.controller.selectWorkspace('B');
      await tester.pump();
      rig.controller.selectWorkspace('A');
      await tester.pump();
      await flush(tester);
      expect(link.calls, calls, reason: 'nothing is sent to the host');

      await rig.controller.agents.send(pane, 'next step');
      await flush(tester);
      expect(link.agentPrompts.single.sessionId, id);
      expect(link.agentPrompts.single.text, 'next step');
      expect(link.agentStarts.single.workspaceId, 'A');
      expect(link.records.firstWhere((r) => r.id == 'A').path, '/work/A');
      expect(identical(rig.controller.agents.linkOf(pane), agent), isTrue);
      expect(agent.workspaceId, 'A');
    });

    uiTest('moving a running chat pane within A and selecting B keeps its '
        'process, session and target', (tester) async {
      final link = _host(_twoSurfaces());
      final rig = await pumpRig(tester, link);
      await rig.controller.launchAgent();
      await flush(tester);
      final chat = rig.layout.panes.firstWhere((p) => p.kind == agentChatKind);
      final agent = rig.controller.agents.linkOf(chat.id)!;
      final id = agent.sessionId!;
      link.agentState(id, AgentState.running, 1);
      await flush(tester);
      final tab = rig.layout.tabOf(chat.id)!.id;
      final calls = link.calls.length;

      rig.controller.activateTab('a1');
      expect(rig.controller.canMoveIntoSplit(tab), isTrue);
      rig.controller.moveTabIntoSplit(tab, SplitDirection.horizontal);
      await flush(tester);
      final holder = rig.controller.document!.surface('A').tabOf(chat.id)!;
      expect(holder.id, 'a1', reason: 'moved into another tab of A');
      rig.controller.selectWorkspace('B');
      await tester.pump();
      await flush(tester);

      expect(
        link.calls.skip(calls).where((c) => c.startsWith('agent/')),
        isEmpty,
      );
      expect(identical(rig.controller.agents.linkOf(chat.id), agent), isTrue);
      expect(agent.sessionId, id);
      expect(agent.workspaceId, 'A');
      expect(agent.statusLabel, 'Running');
      expect(link.agentStarts.single.workspaceId, 'A');
      expect(rig.controller.document!.surfaceOf(chat.id)?.workspace, 'A');
    });
  });

  group('launches', () {
    uiTest('a terminal launch held at profile/list opens in A after B is '
        'selected; B stays selected', (tester) async {
      final link = _host(_twoSurfaces());
      final rig = await pumpRig(tester, link);
      link.profileListGate = Completer<void>();
      final launched = rig.controller.launchTerminal();
      await tester.pump();

      rig.controller.selectWorkspace('B');
      await tester.pump();
      final b = jsonEncode(layoutToJson(rig.layout));
      link.profileListGate!.complete();
      expect((await launched).kind, TerminalLaunchKind.opened);
      await flush(tester);

      expect(rig.controller.selectedWorkspace, 'B');
      expect(jsonEncode(layoutToJson(rig.layout)), b);
      final a = rig.controller.document!.surface('A');
      expect(a.tabs, hasLength(3));
      expect((a.tabs.last.root as PaneNode).kind, terminalKind);
      expect(link.opened.single.workspaceId, 'A');
    });

    uiTest('a profile choice opened from Scratch opens the terminal in '
        'Scratch after A is selected', (tester) async {
      final link = _host(_twoSurfaces(selected: null));
      final rig = await pumpRig(tester, link);
      expect(rig.controller.selectedWorkspace, isNull);

      unawaited(
        launchTerminalFlow(_page(tester), rig.controller, choose: true),
      );
      await tester.pumpAndSettle();
      expect(key('pick-builtin:bash'), findsOneWidget);

      rig.controller.selectWorkspace('A');
      await tester.pump();
      await tester.tap(key('pick-builtin:bash'));
      await flush(tester);
      await tester.pumpAndSettle();

      expect(rig.controller.selectedWorkspace, 'A');
      final scratch = rig.controller.document!.surface(null);
      expect(scratch.panes.single.kind, terminalKind);
      expect(link.opened.single.workspaceId, isNull);
      expect(link.opened.single.profileId, 'builtin:bash');
      expect(rig.controller.document!.surface('A').tabs, hasLength(2));
    });

    uiTest('an agent launch held at the profile answer opens in A after B is '
        'selected; B keeps its focus', (tester) async {
      final link = _host(_twoSurfaces());
      final rig = await pumpRig(tester, link);
      link.runtimeListGate = Completer<void>();
      final launched = rig.controller.launchAgent();
      await tester.pump();

      rig.controller.selectWorkspace('B');
      await tester.pump();
      final b = jsonEncode(layoutToJson(rig.layout));
      link.runtimeListGate!.complete();
      await launched;
      await flush(tester);

      expect(rig.controller.selectedWorkspace, 'B');
      expect(jsonEncode(layoutToJson(rig.layout)), b);
      expect(rig.layout.focusedPane, 'pb1');
      expect(link.agentStarts.single.workspaceId, 'A');
      final a = rig.controller.document!.surface('A');
      expect((a.tabs.last.root as PaneNode).kind, 'agent-chat');
    });

    uiTest("a profile choice needed after a switch from A's empty state is "
        'shown over B and opens the terminal in A', (tester) async {
      final link = _host(
        docOf([tabOf('b1', overviewOf('pb1', 'B'))], selected: 'A'),
      );
      link.profiles = ProfileListResult(
        profiles: link.profiles.profiles,
        defaultId: 'builtin:gone',
        defaultAvailable: false,
      );
      final rig = await pumpRig(tester, link);
      link.profileListGate = Completer<void>();
      // The button that started the launch leaves the tree with A's empty
      // state.
      await tester.tap(key('new-terminal'));
      await tester.pump();

      rig.controller.selectWorkspace('B');
      await tester.pump();
      expect(key('new-terminal'), findsNothing);
      await tester.pump();
      link.profileListGate!.complete();
      await flush(tester);
      await tester.pumpAndSettle();
      expect(key('pick-builtin:pwsh'), findsOneWidget);
      expect(key('pane-pb1'), findsOneWidget, reason: 'shown over B');

      await tester.tap(key('pick-builtin:pwsh'));
      await flush(tester);
      await tester.pumpAndSettle();

      expect(rig.controller.selectedWorkspace, 'B');
      expect(link.opened.single.workspaceId, 'A');
      expect(rig.controller.document!.surface('A').tabs, hasLength(1));
      expect(rig.layout.tabs.single.id, 'b1');
    });

    uiTest('resuming a profile choice after removal opens no pane, starts '
        'nothing and reports the failure', (tester) async {
      final link = _host(docOf(const [], selected: 'A'));
      final rig = await pumpRig(tester, link);
      final c = rig.controller;
      final choice = await c.launchTerminal(choose: true);
      expect(choice.kind, TerminalLaunchKind.chooseProfile);
      expect(choice.target?.workspace, 'A');
      await c.forgetProject(c.projectRemoval('A')!);
      expect(c.workspace('A'), isNull);
      final result = await c.launchTerminal(
        profileId: choice.profiles.first.id,
        target: choice.target,
      );
      await tester.pump();

      expect(result.kind, TerminalLaunchKind.failed);
      expect(result.message, contains('workspace was removed'));
      expect(rig.controller.document!.panes, isEmpty);
      expect(link.opened, isEmpty);
      expect(find.textContaining('workspace was removed'), findsOneWidget);
    });
    uiTest('a pending launch blocks removal until the profile choice is '
        'offered; stale targets cannot start a second choice', (tester) async {
      for (final agent in [false, true]) {
        final link = _host(docOf(const [], selected: 'A'));
        link.profiles = ProfileListResult(
          profiles: link.profiles.profiles,
          defaultId: 'builtin:gone',
          defaultAvailable: false,
        );
        final rig = await pumpRig(tester, link);
        final gate = Completer<void>();
        if (agent) {
          link.runtimeListGate = gate;
        } else {
          link.profileListGate = gate;
        }
        final launched = agent
            ? rig.controller
                  .launchAgent(choose: true)
                  .then((r) => (r.kind.name, r.message))
            : rig.controller.launchTerminal().then(
                (r) => (r.kind.name, r.message),
              );
        await tester.pump();

        await tester.tap(key('project-menu-A'));
        await tester.pumpAndSettle();
        expect(
          tester.widget<PopupMenuItem<VoidCallback>>(key('remove-A')).enabled,
          isFalse,
        );
        expect(
          inside('blocker-A', find.text('1 pending launch')),
          findsOneWidget,
        );
        expect(link.projectForgets, isEmpty);
        expect(rig.controller.workspace('A'), isNotNull);
        await tester.tap(key('blocker-A'));
        await tester.pumpAndSettle();
        gate.complete();
        expect((await launched).$1, 'chooseProfile');

        final c = rig.controller;
        await c.forgetProject(c.projectRemoval('A')!);
        expect(c.workspace('A'), isNull);
        final (kind, message) = agent
            ? await c
                  .launchAgent(choose: true, workspaceId: 'A')
                  .then((r) => (r.kind.name, r.message))
            : await c
                  .launchTerminal(target: (workspace: 'A'))
                  .then((r) => (r.kind.name, r.message));
        await tester.pump();

        expect(kind, 'failed', reason: agent ? 'agent' : 'terminal');
        expect(message, contains('workspace was removed'));
        expect(rig.controller.document!.panes, isEmpty);
        expect(link.opened, isEmpty);
        expect(link.agentStarts, isEmpty);
      }
    });
  });

  group('removal', () {
    uiTest('removing the selected workspace selects Scratch with its own '
        'tabs, and the next save names no tab of it', (tester) async {
      final link = _host(docOf([tabOf('s1', paneOf('ps1'))], selected: 'B'));
      final rig = await pumpRig(tester, link);

      await tester.tap(key('project-menu-B'));
      await tester.pumpAndSettle();
      await tester.tap(key('remove-B'));
      await tester.pumpAndSettle();
      await tester.tap(key('confirm-forget'));
      await tester.pumpAndSettle();
      rig.controller.setSidebarCollapsed(true);
      await rig.controller.flush();
      await tester.pump();

      expect(rig.controller.selectedWorkspace, isNull);
      expect(rig.layout.tabs.single.id, 's1');
      expect(key('pane-ps1'), findsOneWidget);
      final saved = storedOf(link.saves.last.layout);
      expect(saved.surfaces.keys, [null]);
      expect(saved.selected, isNull);
    });

    uiTest('a workspace with panes in its surface cannot be removed, '
        'selected or not, and the action says why', (tester) async {
      final rig = await pumpRig(tester, _host(_twoSurfaces()));

      for (final selected in ['A', 'B']) {
        rig.controller.selectWorkspace(selected);
        await tester.pump();
        for (final ws in ['A', 'B']) {
          await tester.tap(key('project-menu-$ws'));
          await tester.pumpAndSettle();
          expect(
            tester
                .widget<PopupMenuItem<VoidCallback>>(key('remove-$ws'))
                .enabled,
            isFalse,
          );
          expect(find.textContaining('Close the tabs'), findsOneWidget);
          expect(
            inside('blocker-$ws', find.text(ws == 'A' ? '2 tabs' : '1 tab')),
            findsOneWidget,
          );
          await tester.tapAt(Offset.zero);
          await tester.pumpAndSettle();
        }
      }
    });
  });

  group('pane limit', () {
    uiTest('the launcher in A states the limit and changes nothing', (
      tester,
    ) async {
      // Scratch holds every pane; A has none of its own.
      final tabs = [for (var i = 1; i <= 8; i++) _grid('s$i', 16, null)];
      final link = _host(docOf(tabs, selected: 'A'));
      final rig = await pumpRig(tester, link);
      expect(rig.layout.paneCount, 0);
      expect(rig.controller.document!.paneCount, maxPanes);
      final before = jsonOf(rig.controller.document!);

      await tester.tap(key('add-tab'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Workspace overview'));
      await tester.pumpAndSettle();

      expect(rig.layout.tabs, isEmpty);
      expect(jsonOf(rig.controller.document!), before);
      expect(find.textContaining('128 panes'), findsOneWidget);
    });

    uiTest('closing a pane in B at the limit lets a terminal open in A', (
      tester,
    ) async {
      final tabs = [for (var i = 1; i <= 8; i++) _grid('b$i', 16, 'B')];
      final link = _host(docOf(tabs, selected: 'A'));
      final rig = await pumpRig(tester, link);
      expect(rig.controller.document!.paneCount, maxPanes);

      final refused = await rig.controller.launchTerminal();
      expect(refused.kind, TerminalLaunchKind.failed);
      expect(rig.controller.message, contains('128 panes'));
      expect(link.opened, isEmpty);

      rig.controller.selectWorkspace('B');
      await tester.pump();
      await rig.controller.requestClose(['b1-p1'], (_) async => true);
      await flush(tester);
      rig.controller.selectWorkspace('A');
      await tester.pump();

      final opened = await rig.controller.launchTerminal();
      await flush(tester);
      expect(opened.kind, TerminalLaunchKind.opened);
      expect(rig.layout.panes.single.workspace, 'A');
      expect(link.opened.single.workspaceId, 'A');
      expect(rig.controller.document!.paneCount, maxPanes);
    });

    uiTest('the change stays on screen as not saved and saves once panes are '
        'closed', (tester) async {
      final link = _host(_twoSurfaces());
      link.saveAnswers.add(
        RpcException(ErrorCode.layoutInvalid, 'the workbench exceeds 393216'),
      );
      final rig = await pumpRig(tester, link);

      await rig.controller.splitWithTerminal('pa2', SplitDirection.vertical);
      await flush(tester);
      await tester.pump(const Duration(milliseconds: 500));
      await flush(tester);
      final pane = rig.layout.tab('a2')!.panes.last.id;
      expect(find.textContaining('Layout not saved'), findsOneWidget);
      expect(rig.controller.document!.pane(pane), isNotNull);
      expect(link.layoutRevision, 0);

      await rig.controller.requestClose([pane], (_) async => true);
      await flush(tester);
      await tester.pump(const Duration(milliseconds: 500));
      await flush(tester);
      expect(find.textContaining('Layout not saved'), findsNothing);
      expect(storedOf(link.storedLayout!).pane(pane), isNull);
    });
  });

  group('unreadable surfaces', () {
    uiTest('a tab opened and closed in an unreadable surface before a save '
        'sends no save that holds A', (tester) async {
      final link = _host(docOf([tabOf('b1', overviewOf('pb1', 'B'))]));
      link.unreadable = [
        const UnreadableSurface(workspace: 'A', reason: 'bad split ratio'),
      ];
      final rig = await pumpRig(tester, link);

      rig.controller.selectWorkspace('A');
      await tester.pump();
      // Opened and closed within one quiet period: no save runs between.
      rig.controller.openView(workspaceOverviewKind);
      await tester.pump();
      expect(link.saves, isEmpty);
      final pane = rig.layout.panes.single.id;
      expect(rig.layout.panes.single.workspace, 'A');
      await rig.controller.requestClose([pane], (_) async => true);
      await tester.pump();
      expect(rig.layout.tabs, isEmpty);
      await tester.pump(const Duration(seconds: 3));
      await flush(tester);

      for (final save in link.saves) {
        expect(storedOf(save.layout).surfaces.keys, isNot(contains('A')));
      }
      expect(link.unreadable.single.workspace, 'A', reason: 'still kept');
    });
  });

  group('upgrade notice', () {
    Future<Rig> reopen(WidgetTester tester, FakeHostLink from) async {
      final next = _host(null)
        ..storedLayout = from.storedLayout
        ..layoutRevision = from.layoutRevision
        ..upgradeNotice = from.upgradeNotice;
      await tester.pumpWidget(const SizedBox());
      return pumpRig(tester, next);
    }

    String noticeText(WidgetTester tester) => tester
        .widgetList<Text>(inside('upgrade-notice', find.byType(Text)))
        .map((t) => t.data ?? '')
        .join(' ');

    uiTest('once dismissed it is not shown after a reopen', (tester) async {
      final link = _host(_twoSurfaces())
        ..upgradeNotice = {'splitTabs': 2, 'leftOut': 0, 'unreadable': null};
      await pumpRig(tester, link);
      expect(noticeText(tester), contains('2 tabs were split'));

      await tester.tap(key('upgrade-notice-ok'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await flush(tester);
      expect(key('upgrade-notice'), findsNothing);
      expect(link.saves.last.dismissNotice, isTrue);
      expect(link.upgradeNotice, isNull);

      await reopen(tester, link);
      expect(key('upgrade-notice'), findsNothing);
    });

    uiTest('a move without a split says nothing was closed and gives no '
        'number of splits', (tester) async {
      await pumpRig(
        tester,
        _host(_twoSurfaces())
          ..upgradeNotice = {'splitTabs': 0, 'leftOut': 0, 'unreadable': null},
      );
      final text = noticeText(tester);
      expect(text, contains('Nothing was closed.'));
      expect(text, isNot(contains('split')));
    });

    uiTest('with a pane left out the notice gives the number and the kept '
        'copy, and does not say nothing was closed', (tester) async {
      await pumpRig(
        tester,
        _host(_twoSurfaces())
          ..upgradeNotice = {'splitTabs': 1, 'leftOut': 3, 'unreadable': null},
      );
      final text = noticeText(tester);
      expect(text, contains('3 panes were left out'));
      expect(text, contains('The old copy is kept.'));
      expect(text, isNot(contains('Nothing was closed.')));
    });

    uiTest('a notice not dismissed is shown again on the next start', (
      tester,
    ) async {
      final link = _host(_twoSurfaces())
        ..upgradeNotice = {'splitTabs': 1, 'leftOut': 0, 'unreadable': null};
      await pumpRig(tester, link);
      expect(key('upgrade-notice'), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
      await flush(tester);

      await reopen(tester, link);
      expect(key('upgrade-notice'), findsOneWidget);
    });

    uiTest('an unreadable v7 layout shows its reason in the notice; '
        'workspaces stay', (tester) async {
      final rig = await pumpRig(
        tester,
        _host(null)
          ..upgradeNotice = {
            'splitTabs': 0,
            'leftOut': 0,
            'unreadable': 'layout is not valid JSON',
          },
      );
      expect(noticeText(tester), contains('layout is not valid JSON'));
      expect(rig.controller.document!.surfaces, isEmpty);
      expect(key('ws-A'), findsOneWidget);
      expect(key('ws-B'), findsOneWidget);
    });
  });
}
