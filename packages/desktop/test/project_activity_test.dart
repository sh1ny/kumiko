import 'dart:async';

import 'package:desktop/src/agent/agent_controller.dart';
import 'package:desktop/src/terminal/terminal_controller.dart';
import 'package:desktop/src/workbench_controller.dart';
import 'package:domain/domain.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:host_protocol/host_protocol.dart';

import 'support/fake_host.dart';
import 'support/fake_terminal_surface.dart';
import 'support/workbench_support.dart';

Future<(WorkbenchController, FakeHostLink)> _attach() async {
  final host = linkWith(
    docOf([tabOf('tab', restoredTerminal('shell', ws: 'A'))]),
    records: [workspaceRecord('A'), workspaceRecord('B')],
    hello: helloResult(
      capabilities: {...terminalCapabilities, Capability.agent},
    ),
  );
  final controller = track(
    WorkbenchController(
      picker: NoPicker(),
      surfaceFactory: FakeSurfaces().call,
    ),
  );
  await controller.attach(host);
  return (controller, host);
}

void main() {
  uiTest('a delegated request is counted once alongside active children', (
    tester,
  ) async {
    final (c, host) = await _attach();
    await c.launchAgent();
    await tester.pump();
    final id = c.allChats.single.sessionId!;
    host.agentStateSource.add(
      AgentStateParams(
        sessionId: id,
        seq: 1,
        state: AgentState.idle,
        delegated: const AgentDelegated(activeChildren: 2, waitingRequests: 1),
      ),
    );
    final request = AgentPermissionRequestedParams(
      sessionId: id,
      requestId: 'delegated',
      title: 'Run tests',
      options: const [
        AgentPermissionOption(
          optionId: 'allow',
          name: 'Allow',
          kind: 'allow_once',
        ),
      ],
    );
    host.agentRequestSource.add(request);
    host.agentRequestSource.add(request);
    expect(c.projectStatus('A').status, FolderAgentStatus.approval);
    expect(c.waitingTotal, 1);
    expect(c.hiddenStatus(['A']).working, 1);
    host.agentResolvedSource.add(
      AgentPermissionResolvedParams(
        sessionId: id,
        requestId: 'delegated',
        outcome: AgentPermissionOutcome.cancelled,
      ),
    );
    expect(c.projectStatus('A').status, FolderAgentStatus.delegated);
    expect(c.waitingTotal, 0);
    expect(c.hasWaitingApproval, isFalse);
  });
  uiTest(
    'a failed check without a replacement record cannot reuse the old repository',
    (tester) async {
      final (c, host) = await _attach();
      final root = workspaceRecord(
        'A',
        seq: 2,
        membership: const ProjectMembership(
          group: 'project',
          repository: 'repo',
          checkout: 'main',
          kind: ProjectRowKind.main,
          branch: 'trunk',
        ),
      );
      host.emitWorkspaceChanged(root);
      await tester.pump();
      expect(c.creationBlocker('repo'), isNull);
      host.checkAnswers.add(RpcException(ErrorCode.busy, 'Git did not answer'));
      await c.checkAgain('A');
      expect(
        c.effectiveAvailability(c.workspace('A')!),
        Availability.unavailable,
      );
      expect(c.launchBlockedReason('A'), contains('Git did not answer'));
      expect(c.displayMembership(c.workspace('A')!), isNull);
      expect(c.creationBlocker('repo'), isNotNull);
      expect(c.projectRemoval('A'), isNull);
      host.checkAnswers.add(
        ProjectCheckResult(workspace: root, cleanupRevision: 1),
      );
      await c.checkAgain('A');
      expect(c.launchBlockedReason('A'), isNull);
      expect(c.creationBlocker('repo'), isNull);
    },
  );

  uiTest('a recheck blocks launches before the first host update', (
    tester,
  ) async {
    final (c, host) = await _attach();
    host.checkGate = Completer<void>();
    final check = c.checkAgain('A');
    final chat = await c.launchAgent();
    final terminal = await c.launchTerminal();
    host.checkGate!.complete();
    await check;
    expect(chat.kind, AgentLaunchKind.unavailable);
    expect(terminal.kind, TerminalLaunchKind.unavailable);
    expect(host.agentStarts, isEmpty);
    expect(host.opened, isEmpty);
    expect((await c.launchTerminal()).kind, TerminalLaunchKind.opened);
  });

  uiTest(
    'pending profile answers recheck the original folder, including split and restart',
    (tester) async {
      final (c, host) = await _attach();
      final gate = Completer<void>();
      host.profileListGate = gate;
      host.runtimeListGate = gate;
      final chat = c.launchAgent();
      final terminal = c.launchTerminal();
      final split = c.splitWithTerminal('shell', SplitDirection.horizontal);
      final restart = c.startShell('shell', 'builtin:pwsh');
      c.selectWorkspace('B');
      host.emitWorkspaceChanged(
        workspaceRecord('A', seq: 2, availability: Availability.checking),
      );
      await tester.pump();
      gate.complete();
      await restart;
      expect((await chat).kind, AgentLaunchKind.unavailable);
      expect((await terminal).kind, TerminalLaunchKind.unavailable);
      expect((await split).kind, TerminalLaunchKind.unavailable);
      expect(c.document!.surface('A').panes.single.id, 'shell');
      expect(host.agentStarts, isEmpty);
      expect(host.opened, isEmpty);
      expect((await c.launchTerminal()).kind, TerminalLaunchKind.opened);
      await tester.pump(); // Deliver the fake surface's initial grid size.
      expect(host.opened.single.workspaceId, 'B');
    },
  );

  uiTest('a shell awaiting its first grid size rechecks before opening', (
    tester,
  ) async {
    final (c, host) = await _attach();
    host.checkGate = Completer<void>();
    late Future<void> check;
    void startCheck() {
      if (c.terminals.linkOf('shell')?.status != TerminalStatus.starting) {
        return;
      }
      c.terminals.removeListener(startCheck);
      check = c.checkAgain('A');
    }

    c.terminals.addListener(startCheck);
    await c.startShell('shell', 'builtin:pwsh');
    expect(host.opened, isEmpty);
    expect(c.terminals.linkOf('shell')!.status, TerminalStatus.ended);
    host.checkGate!.complete();
    await check;
    await c.startShell('shell', 'builtin:pwsh');
    expect(host.opened.single.workspaceId, 'A');
    expect(c.terminals.linkOf('shell')!.status, TerminalStatus.live);
  });

  uiTest(
    'unavailable folders keep live controls but cannot start another session in place',
    (tester) async {
      final (c, host) = await _attach();
      await c.launchAgent();
      await tester.pump();
      final chat = c.allChats.single;
      final id = chat.sessionId!;
      host.emitWorkspaceChanged(
        workspaceRecord(
          'A',
          seq: 2,
          availability: Availability.unavailable,
          reason: 'Git did not answer',
        ),
      );
      host.agentState(id, AgentState.running);
      await tester.pump();
      expect(chat.canStop, isTrue);
      host.agentExit(id);
      await tester.pump();
      await c.agents.continueSession(chat.paneId);
      await c.agents.newSession(chat.paneId);
      expect(chat.live, isFalse);
      expect(host.agentContinues, isEmpty);
      expect(host.agentStarts, hasLength(1));
      expect(c.allChats.single.sessionId, id);
    },
  );

  uiTest('failure retires requests before exit and rejects late requests', (
    tester,
  ) async {
    final (c, host) = await _attach();
    await c.launchAgent();
    await tester.pump();
    final chat = c.allChats.single;
    final id = chat.sessionId!;
    void request(String key) => host.agentRequestSource.add(
      AgentPermissionRequestedParams(
        sessionId: id,
        requestId: key,
        title: 'Run tests',
        options: const [
          AgentPermissionOption(
            optionId: 'allow',
            name: 'Allow',
            kind: 'allow_once',
          ),
        ],
      ),
    );
    request('first');
    expect(chat.folderStatus, FolderAgentStatus.approval);
    host.agentState(id, AgentState.failed);
    request('late');
    await tester.pump();
    expect(chat.folderStatus, FolderAgentStatus.failed);
    expect(chat.permissions.where((request) => request.pending), isEmpty);
    expect(host.agentReplies, isEmpty);
  });
}
