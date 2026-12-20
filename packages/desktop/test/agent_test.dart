import 'dart:async';
import 'dart:convert';

import 'package:desktop/src/agent/agent_controller.dart';
import 'package:desktop/src/agent/agent_pane_view.dart';
import 'package:desktop/src/theme/kumiko_theme.dart';
import 'package:desktop/src/workbench_controller.dart';
import 'package:domain/domain.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:host_protocol/host_protocol.dart';

import 'support/fake_host.dart';
import 'support/fake_terminal_surface.dart';
import 'support/workbench_support.dart';

const agentCapabilities = {
  Capability.workbench,
  Capability.projectFrame,
  Capability.terminal,
  Capability.agent,
};
FakeHostLink agentHost({LayoutDocument? layout}) => linkWith(
  layout ?? docOf([], selected: 'A'),
  records: [workspaceRecord('A'), workspaceRecord('B')],
  hello: helloResult(capabilities: agentCapabilities),
);

/// The first chat pane of any surface, shown or not.
PaneNode chat(Rig rig) =>
    rig.controller.document!.panes.firstWhere((p) => p.kind == 'agent-chat');
AgentController agents(Rig rig) => rig.controller.agents;
Future<void> start(Rig rig, WidgetTester tester) async {
  await rig.controller.launchAgent();
  await flush(tester);
}

String session(Rig rig) => agents(rig).linkOf(chat(rig).id)!.sessionId!;
String transcript(Rig rig) =>
    agents(rig)
        .linkOf(chat(rig).id)!
        .transcript
        .entries
        .where((entry) => entry.kind != AgentEventKind.settings)
        .map((entry) => entry.plainText)
        .join();

/// Application-layer permutations: no workbench widget tree is mounted.
Future<Rig> controllerRig(WidgetTester tester, FakeHostLink host) async {
  final surfaces = FakeSurfaces();
  var id = 0;
  final controller = track(
    WorkbenchController(
      picker: NoPicker(),
      newId: (prefix) => '$prefix${++id}',
      surfaceFactory: surfaces.call,
    ),
  );
  await controller.attach(host);
  return Rig(controller, host, surfaces);
}

class _GatedReleaseHost extends FakeHostLink {
  _GatedReleaseHost()
    : super(hello: helloResult(capabilities: agentCapabilities));
  final releaseGate = Completer<void>();
  @override
  Future<void> releaseAgent(String id) async {
    await releaseGate.future;
    await super.releaseAgent(id);
  }
}

/// Completes the RPC and dispatches its terminal notification in the same
/// synchronous turn, as a protocol read containing both frames does.
class _PendingContinueHost extends FakeHostLink {
  _PendingContinueHost()
    : super(hello: helloResult(capabilities: agentCapabilities)) {
    storedLayout = jsonOf(
      docOf([
        tabOf(
          'saved-tab',
          paneOf(
            'saved-pane',
            kind: 'agent-chat',
            ws: 'A',
            item: 'saved-item',
            state: {'sessionId': 'saved', 'runtimeName': 'Claude Code'},
          ),
        ),
      ], selected: 'A'),
    );
    records.add(workspaceRecord('A'));
    agentRecordMap['saved'] = const AgentRecord(
      known: true,
      workspaceAvailable: true,
      workspace: 'A',
    );
  }

  final continueResult = Completer<AgentContinueResult>();
  final releaseGate = Completer<void>();
  bool _firstContinue = true;

  @override
  Future<AgentContinueResult> continueAgent(
    String id, {
    String? runtimeProfileId,
  }) {
    if (!_firstContinue) {
      return super.continueAgent(id, runtimeProfileId: runtimeProfileId);
    }
    _firstContinue = false;
    calls.add('agent/continue $id');
    return continueResult.future;
  }

  @override
  Future<void> releaseAgent(String id) async {
    await super.releaseAgent(id);
    await releaseGate.future;
  }

  void completeWithFailedExit() {
    continueResult.complete(
      const AgentContinueResult(
        eventChannel: 120,
        adapter: AgentAdapter(name: 'scripted-acp', version: 'test-only'),
        capabilities: ['load'],
        mode: AgentContinueMode.load,
      ),
    );
    agentExitSource.add(
      AgentExitedParams(
        sessionId: 'saved',
        reason: AgentExitReason.failed,
        eventCount: 0,
        status: 1,
        error: ErrorCode.resumeUnavailable,
        resumeReason: ErrorCode.authRequired,
        message: 'session/load native sign-in detail',
      ),
    );
  }
}

class _RejectingPromptHost extends FakeHostLink {
  _RejectingPromptHost()
    : super(hello: helloResult(capabilities: agentCapabilities));

  @override
  Future<void> promptAgent(AgentPromptParams params) async {
    await super.promptAgent(params);
    throw RpcException(ErrorCode.turnRunning, 'a turn is already running');
  }
}

class _PendingPromptHost extends FakeHostLink {
  _PendingPromptHost()
    : super(hello: helloResult(capabilities: agentCapabilities));
  final acknowledgement = Completer<void>();

  @override
  Future<void> promptAgent(AgentPromptParams params) async {
    await super.promptAgent(params);
    await acknowledgement.future;
  }
}

AgentEvent runSettingsEvent({
  PermissionLevel level = PermissionLevel.acceptEdits,
  String? model,
  ReasoningEffort? effort,
}) => AgentEvent.runSettings(
  AgentRunSettings(
    settings: RuntimeSettingsApplied(
      level: level,
      appliedBy: RuntimeSettingsApplication.confirmed,
    ),
    fingerprint: 'a' * 64,
    model: model,
    effort: effort,
  ),
);

void _settingsCases() {
  uiTest('Applying settings keeps the tab Starting and the composer disabled', (
    tester,
  ) async {
    final host = agentHost()..emitRunSettingsOnAttach = false;
    final rig = await pumpRig(tester, host);
    await start(rig, tester);
    final pane = chat(rig).id;
    host.agentStateSource.add(
      AgentStateParams(
        sessionId: session(rig),
        state: AgentState.starting,
        seq: 1,
        applyingSettings: true,
      ),
    );
    await flush(tester);
    final tab = key('tab-agent-status-${rig.layout.activeTab}');
    expect(
      find.descendant(of: tab, matching: find.text('Starting')),
      findsOneWidget,
    );
    expect(find.text('Applying settings'), findsOneWidget);
    expect(
      tester.widget<TextField>(key('agent-prompt-$pane')).enabled,
      isFalse,
    );
  });

  for (final delayed in [false, true]) {
    uiTest(
      'ready cannot admit a prompt before the run settings (credit held: $delayed)',
      (tester) async {
        final host = agentHost()..emitRunSettingsOnAttach = false;
        final rig = await pumpRig(tester, host);
        await start(rig, tester);
        final pane = chat(rig).id;
        final id = session(rig);
        final link = agents(rig).linkOf(pane)!;
        expect(link.state, AgentState.idle);
        expect(find.text('Waiting for the session’s settings'), findsOneWidget);
        expect(
          tester.widget<TextField>(key('agent-prompt-$pane')).enabled,
          isFalse,
        );
        await agents(rig).send(pane, 'before settings');
        expect(host.agentPrompts, isEmpty);
        final gate = Completer<void>();
        final report = gate.future.then(
          (_) => host.agentEvent(
            id,
            runSettingsEvent(model: 'opus', effort: ReasoningEffort.high),
          ),
        );
        if (delayed) {
          host.agentEvent(id, AgentEvent.replay(AgentReplayPhase.start));
          host.agentEvent(
            id,
            AgentEvent.text(AgentEventKind.agentText, 'Replay text'),
          );
          host.agentEvent(id, AgentEvent.replay(AgentReplayPhase.end));
          await flush(tester);
          expect(link.canSend, isFalse);
          expect(find.textContaining('Replay text'), findsOneWidget);
        }
        gate.complete();
        await report;
        await flush(tester);
        expect(
          find.text(
            'Started with Accept edits · model opus · effort high, confirmed by Claude Code',
          ),
          findsOneWidget,
        );
        expect(
          tester.widget<TextField>(key('agent-prompt-$pane')).enabled,
          isTrue,
        );
        await agents(rig).send(pane, 'after settings');
        expect(host.agentPrompts.single.text, 'after settings');
      },
    );
  }

  uiTest(
    'Continue waits for its own settings rather than the previous run’s line',
    (tester) async {
      final host = agentHost()..emitRunSettingsOnAttach = false;
      final rig = await pumpRig(tester, host);
      await start(rig, tester);
      final pane = chat(rig).id;
      final id = session(rig);
      host.agentEvent(id, runSettingsEvent(level: PermissionLevel.ask));
      await flush(tester);
      final link = agents(rig).linkOf(pane)!;
      expect(link.canSend, isTrue);
      host.agentExit(id, reason: AgentExitReason.ended);
      await flush(tester);
      await agents(rig).continueSession(pane);
      await flush(tester);
      expect(link.canSend, isFalse);
      host.agentEvent(id, runSettingsEvent(level: PermissionLevel.fullAccess));
      await flush(tester);
      expect(link.canSend, isTrue);
      expect(find.textContaining('Started with Full access'), findsOneWidget);
    },
  );

  for (final exitFirst in [false, true]) {
    for (final count in [0, 1]) {
      uiTest(
        'settings failure is not a stream failure (exit first: $exitFirst, events: $count)',
        (tester) async {
          final host = agentHost()..emitRunSettingsOnAttach = false;
          final rig = await pumpRig(tester, host);
          await start(rig, tester);
          final id = session(rig);
          final pane = chat(rig).id;
          void exit() => host.agentExitSource.add(
            AgentExitedParams(
              sessionId: id,
              reason: AgentExitReason.failed,
              eventCount: count,
              error: ErrorCode.settingsNotApplied,
              message: 'Reasoning effort was refused',
            ),
          );
          if (exitFirst) exit();
          if (count != 0) {
            host.agentEvent(id, AgentEvent.notice('final record'));
          }
          if (!exitFirst) exit();
          await flush(tester);
          final link = agents(rig).linkOf(pane)!;
          expect(link.canSend, isFalse);
          expect(link.streamFailed, isFalse);
          expect(
            find.textContaining('Reasoning effort was refused'),
            findsOneWidget,
          );
          expect(find.text('Start anyway'), findsNothing);
          expect(key('agent-edit-profile-$pane'), findsOneWidget);
        },
      );
    }
  }

  uiTest(
    'Continue that cannot apply settings keeps its record without Start anyway',
    (tester) async {
      final host = agentHost();
      final rig = await pumpRig(tester, host);
      await start(rig, tester);
      final pane = chat(rig).id;
      final id = session(rig);
      host.agentExit(id, reason: AgentExitReason.ended);
      await flush(tester);
      host.emitRunSettingsOnAttach = false;
      await agents(rig).continueSession(pane);
      await flush(tester);
      host.agentExitSource.add(
        AgentExitedParams(
          sessionId: id,
          reason: AgentExitReason.failed,
          eventCount: 0,
          error: ErrorCode.settingsNotApplied,
          message: 'Reasoning effort was refused',
        ),
      );
      await flush(tester);
      expect(session(rig), id);
      expect(
        find.textContaining('Reasoning effort was refused'),
        findsOneWidget,
      );
      expect(find.text('Start anyway'), findsNothing);
      expect(agents(rig).linkOf(pane)!.canContinue, isTrue);
      expect(host.agentStarts, hasLength(1));
    },
  );

  uiTest('a premature event channel close prevents prompts and offers Close', (
    tester,
  ) async {
    final host = agentHost()..emitRunSettingsOnAttach = false;
    final rig = await pumpRig(tester, host);
    await start(rig, tester);
    final pane = chat(rig).id;
    unawaited(host.agentChannels[session(rig)]!.close());
    await flush(tester);
    expect(agents(rig).linkOf(pane)!.canSend, isFalse);
    expect(
      find.textContaining(
        'event stream ended before final transcript delivery',
      ),
      findsOneWidget,
    );
    expect(key('agent-close-stream-$pane'), findsOneWidget);
  });

  uiTest(
    'Start anyway is one explicit retry in the same pane and waits for the warning',
    (tester) async {
      final host = agentHost()..emitRunSettingsOnAttach = false;
      host.agentStartAnswers.add(
        RpcException(
          ErrorCode.settingsUnqualified,
          'Settings are not qualified for adapter 0.80.0',
        ),
      );
      final rig = await pumpRig(tester, host);
      await start(rig, tester);
      final pane = chat(rig).id;
      expect(find.textContaining('0.80.0'), findsOneWidget);
      expect(key('agent-edit-profile-$pane'), findsOneWidget);
      await tester.tap(key('agent-start-anyway-$pane'));
      await flush(tester);
      expect(rig.layout.tabs, hasLength(1));
      expect(chat(rig).id, pane);
      expect(host.agentStarts.map((start) => start.startAnyway), [false, true]);
      expect(
        host.agentStarts.last.runtimeProfileId,
        host.agentStarts.first.runtimeProfileId,
      );
      expect(agents(rig).linkOf(pane)!.canSend, isFalse);
      host.agentEvent(
        session(rig),
        AgentEvent.runSettings(
          AgentRunSettings(
            settings: const RuntimeSettingsNotApplied(
              reason: 'adapter-unqualified',
              adapterVersion: '0.80.0',
            ),
            fingerprint: 'b' * 64,
          ),
        ),
      );
      await flush(tester);
      expect(
        find.textContaining(
          'Kumiko’s settings were not applied (adapter 0.80.0)',
        ),
        findsOneWidget,
      );
      expect(agents(rig).linkOf(pane)!.canSend, isTrue);
    },
  );

  uiTest(
    'Edit profile from a failed pane opens the current form, or names a profile removed meanwhile',
    (tester) async {
      final host = agentHost();
      host.agentStartAnswers.add(
        RpcException(ErrorCode.executableNotFound, 'adapter not found'),
      );
      final rig = await pumpRig(tester, host);
      await start(rig, tester);
      final pane = chat(rig).id;
      final profileId = host.agentStarts.single.runtimeProfileId!;
      await tester.tap(key('agent-edit-profile-$pane'));
      await tester.pumpAndSettle();
      expect(key('settings-page'), findsOneWidget);
      expect(key('runtime-profile-name'), findsOneWidget);
      await tester.tap(key('close-settings'));
      await tester.pumpAndSettle();
      await host.removeRuntimeProfile(profileId);
      await tester.tap(key('agent-edit-profile-$pane'));
      await tester.pumpAndSettle();
      expect(
        find.text('Runtime profile $profileId no longer exists.'),
        findsOneWidget,
      );
      expect(key('runtime-profile-name'), findsNothing);
    },
  );
}

void main() {
  _settingsCases();
  for (final (label, action) in [
    ('Default Codex executable is gone', 'none'),
    ('Another profile in the same pane', 'pick'),
    ('The user cancels', 'cancel'),
  ]) {
    uiTest('failed start: $label', (tester) async {
      final host =
          linkWith(
              docOf([], selected: 'A'),
              records: [workspaceRecord('A')],
              hello: helloResult(
                capabilities: {
                  ...agentCapabilities,
                  Capability.codex,
                  Capability.agentExtensionsV1,
                },
              ),
            )
            ..runtimes = const RuntimeListResult(
              profiles: [
                RuntimeProfile(
                  id: 'old',
                  name: 'Old Codex',
                  runtimeKind: 'codex',
                  executable: r'C:\tools\codex-old\codex.exe',
                ),
                RuntimeProfile(
                  id: 'builtin:codex',
                  name: 'Codex',
                  runtimeKind: 'codex',
                  executable: '/codex',
                ),
              ],
              defaults: [
                RuntimeDefault(
                  runtimeKind: 'codex',
                  available: true,
                  profileId: 'old',
                  profileName: 'Old Codex',
                ),
              ],
            );
      host.agentStartAnswers.add(
        RpcException(
          ErrorCode.executableNotFound,
          r'executable not found: C:\tools\codex-old\codex.exe',
        ),
      );
      final rig = await pumpRig(tester, host);
      await launch(tester, entry: 'launch-codex');
      final pane = chat(rig).id;
      // The Sessions row beside the centre shows the same error; this checks
      // the pane's own notice.
      expect(
        find.descendant(
          of: key('pane-$pane'),
          matching: find.textContaining(r'C:\tools\codex-old\codex.exe'),
        ),
        findsOneWidget,
      );
      expect(key('agent-another-profile-$pane'), findsOneWidget);
      expect(key('agent-edit-profile-$pane'), findsOneWidget);
      if (action == 'none') return;
      await tester.tap(key('agent-another-profile-$pane'));
      await flush(tester);
      if (action == 'pick') {
        await tester.tap(key('pick-runtime-builtin:codex'));
        await flush(tester);
        expect(host.agentStarts.last.runtimeProfileId, 'builtin:codex');
        expect(host.agentStarts, hasLength(2));
        expect(host.runtimes.defaultFor('codex')?.profileId, 'old');
      } else {
        await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
        await flush(tester);
        expect(
          find.textContaining(r'C:\tools\codex-old\codex.exe'),
          findsWidgets,
        );
        expect(host.agentStarts, hasLength(1));
      }
      expect(chat(rig).id, pane);
      expect(rig.layout.tabs, hasLength(1));
    });
  }

  group('agent controller', () {
    uiTest(
      'launcher Claude Code opens a new tab with a chat pane bound to the selected workspace',
      (tester) async {
        final host = agentHost()..agentStartGate = Completer<void>();
        final rig = await controllerRig(tester, host);
        await start(rig, tester);
        final first = chat(rig);
        expect(first.workspace, 'A');
        expect(rig.layout.focusedPane, first.id);
        expect(agents(rig).linkOf(first.id)!.statusLabel, 'Starting');
        await start(rig, tester);
        final panes = rig.layout.panes
            .where((p) => p.kind == 'agent-chat')
            .toList();
        expect(panes, hasLength(2));
        expect(panes[0].item, isNot(panes[1].item));
        expect(host.agentStarts.every((p) => p.workspaceId == 'A'), isTrue);
        host.agentStartGate!.complete();
        await flush(tester);
      },
    );

    uiTest(
      'orphan pending start closes and releases without resurrecting its pane',
      (tester) async {
        final host = agentHost()..agentStartGate = Completer<void>();
        final rig = await controllerRig(tester, host);
        await start(rig, tester);
        final id = chat(rig).id;
        await rig.controller.requestClose([
          id,
        ], (_) async => fail('pending start must not warn'));
        expect(rig.layout.panes, isEmpty);
        host.agentStartGate!.complete();
        await flush(tester);
        expect(host.agentCloses, ['agent-1']);
        host.agentExit('agent-1');
        await flush(tester);
        expect(host.agentReleases, ['agent-1']);
        expect(rig.layout.panes, isEmpty);
      },
    );

    uiTest('state seq ordering ignores stale state notifications', (
      tester,
    ) async {
      final host = agentHost();
      final rig = await controllerRig(tester, host);
      await start(rig, tester);
      host.agentState(session(rig), AgentState.waitingApproval, 5);
      host.agentState(session(rig), AgentState.idle, 4);
      expect(
        agents(rig).linkOf(chat(rig).id)!.statusLabel,
        'Waiting for approval',
      );
    });

    uiTest('stale tools status ignored by sequence', (tester) async {
      final host = agentHost();
      final rig = await pumpRig(tester, host);
      await start(rig, tester);
      final id = session(rig);
      final pane = chat(rig).id;
      host.agentState(
        id,
        AgentState.idle,
        6,
        const AgentTools(AgentToolsStatus.connected),
      );
      await tester.pump();
      expect(agents(rig).linkOf(pane)!.toolsLabel, 'Kumiko tools: connected');
      // An older message, including its tools status, is ignored whole.
      host.agentState(
        id,
        AgentState.running,
        5,
        const AgentTools(AgentToolsStatus.notStarted),
      );
      await tester.pump();
      expect(agents(rig).linkOf(pane)!.toolsLabel, 'Kumiko tools: connected');
      expect(
        find.byWidgetPredicate(
          (w) => w is AgentDetailItem && w.text == 'Tools connected',
        ),
        findsOneWidget,
      );
      expect(agents(rig).linkOf(pane)!.statusLabel, 'Idle');
      // A repeat of the current sequence is stale too.
      host.agentState(
        id,
        AgentState.idle,
        6,
        const AgentTools(AgentToolsStatus.notStarted),
      );
      await tester.pump();
      expect(agents(rig).linkOf(pane)!.toolsLabel, 'Kumiko tools: connected');
    });

    uiTest('start and Continue results seed the tools status', (tester) async {
      final host = agentHost();
      host.agentStartAnswers.add(
        const AgentStartResult(
          sessionId: 'agent-x',
          eventChannel: 101,
          adapter: AgentAdapter(name: 'scripted-acp', version: 'test-only'),
          capabilities: [],
          tools: AgentTools(AgentToolsStatus.notYetUsed),
        ),
      );
      final rig = await pumpRig(tester, host);
      await start(rig, tester);
      // The header shows the short status; the full one is in the details.
      expect(
        agents(rig).linkOf(chat(rig).id)!.toolsLabel,
        'Kumiko tools: not yet used',
      );
      expect(
        find.byWidgetPredicate(
          (w) => w is AgentDetailItem && w.text == 'Tools not yet used',
        ),
        findsOneWidget,
      );
    });

    uiTest('Scripted deltas retain all text in order at the turn boundary', (
      tester,
    ) async {
      final host = agentHost();
      final rig = await controllerRig(tester, host);
      await start(rig, tester);
      final chunks = [for (var i = 0; i < 40; i++) 'chunk-$i '];
      for (final chunk in chunks) {
        host.agentEvent(
          session(rig),
          AgentEvent.text(AgentEventKind.agentText, chunk),
        );
      }
      host.agentEvent(session(rig), AgentEvent.turn('end_turn'));
      expect(transcript(rig), chunks.join());
    });

    uiTest(
      'tool updates preserve title status history and sparse content in one card',
      (tester) async {
        final host = agentHost();
        final rig = await controllerRig(tester, host);
        await start(rig, tester);
        final id = session(rig);
        host.agentEvent(
          id,
          AgentEvent.tool(
            toolCallId: 'edit',
            title: 'Edit lib/a.dart',
            status: 'pending',
            toolKind: 'edit',
          ),
        );
        host.agentEvent(
          id,
          AgentEvent.tool(
            toolCallId: 'edit',
            update: true,
            status: 'in_progress',
          ),
        );
        host.agentEvent(
          id,
          AgentEvent.tool(
            toolCallId: 'edit',
            update: true,
            status: 'completed',
            content: [
              {
                'type': 'diff',
                'path': 'lib/a.dart',
                'oldText': 'old',
                'newText': 'new',
              },
            ],
          ),
        );
        final model = agents(rig).linkOf(chat(rig).id)!.transcript;
        final card = model.entries.singleWhere(
          (entry) => entry.kind == AgentEventKind.tool,
        );
        expect(card.fields['title'], 'Edit lib/a.dart');
        expect(card.statuses, ['pending', 'in_progress', 'completed']);
        expect(transcript(rig), contains('new'));
        host.agentEvent(
          id,
          AgentEvent.tool(
            toolCallId: 'edit',
            update: true,
            status: 'completed',
          ),
        );
        expect(transcript(rig), contains('new'));
      },
    );

    uiTest(
      'replacement tool output clears obsolete loss markers while sparse status preserves them',
      (tester) async {
        final host = agentHost();
        final rig = await pumpRig(tester, host);
        await start(rig, tester);
        final id = session(rig);
        host.agentEvent(
          id,
          AgentEvent.fromJson({
            'kind': 'tool',
            'toolCallId': 'replacement',
            'title': 'Read result',
            'status': 'in_progress',
            'content': [
              {
                'type': 'content',
                'content': {'type': 'text', 'text': 'partial old output'},
              },
            ],
            'truncated': true,
            'contentTruncated': true,
            'omittedItems': 2,
          }),
        );
        await tester.pump();
        expect(find.text('Output was cut · 2 items omitted'), findsOneWidget);
        host.agentEvent(
          id,
          AgentEvent.tool(
            toolCallId: 'replacement',
            update: true,
            status: 'completed',
          ),
        );
        await tester.pump();
        expect(find.text('Output was cut · 2 items omitted'), findsOneWidget);
        host.agentEvent(
          id,
          AgentEvent.tool(
            toolCallId: 'replacement',
            update: true,
            content: [
              {
                'type': 'content',
                'content': {'type': 'text', 'text': 'complete replacement'},
              },
            ],
          ),
        );
        await tester.pump();
        expect(find.text('complete replacement'), findsOneWidget);
        expect(find.textContaining('Output was cut'), findsNothing);
        expect(find.textContaining('items omitted'), findsNothing);
        host.agentEvent(
          id,
          AgentEvent.tool(
            toolCallId: 'replacement',
            update: true,
            status: 'completed',
          ),
        );
        await tester.pump();
        expect(find.text('complete replacement'), findsOneWidget);
        expect(find.textContaining('Output was cut'), findsNothing);
        expect(
          agents(rig)
              .linkOf(chat(rig).id)!
              .transcript
              .entries
              .singleWhere((entry) => entry.kind == AgentEventKind.tool)
              .statuses,
          ['in_progress', 'completed'],
        );
      },
    );

    uiTest(
      'sparse tool updates preserve loss only for fields not completely replaced',
      (tester) async {
        final host = agentHost();
        final rig = await pumpRig(tester, host);
        await start(rig, tester);
        final id = session(rig);
        void emit(AgentEvent event) {
          final decoder = AgentEventDecoder();
          for (final line in encodeAgentEvent(event)) {
            for (final bounded in decoder.add(line)) {
              host.agentEvent(id, bounded);
            }
          }
          decoder.close();
        }

        emit(
          AgentEvent.tool(
            toolCallId: 'located',
            title: 'Located output',
            locations: [
              for (var i = 0; i < 65; i++)
                {'path': 'file-$i.dart', 'line': i + 1},
            ],
            content: [
              {
                'type': 'content',
                'content': {'type': 'text', 'text': 'initial complete content'},
              },
            ],
          ),
        );
        await tester.pump();
        expect(find.text('Locations were cut'), findsOneWidget);
        expect(find.text('Output was cut'), findsNothing);
        emit(
          AgentEvent.tool(
            toolCallId: 'located',
            update: true,
            content: [
              {
                'type': 'content',
                'content': {'type': 'text', 'text': 'complete replacement'},
              },
            ],
          ),
        );
        await tester.pump();
        expect(find.text('complete replacement'), findsOneWidget);
        expect(find.text('Locations were cut'), findsOneWidget);
        expect(find.text('Output was cut'), findsNothing);
        emit(
          AgentEvent.tool(
            toolCallId: 'located',
            update: true,
            status: 'completed',
          ),
        );
        await tester.pump();
        expect(find.text('Locations were cut'), findsOneWidget);
        expect(find.text('Output was cut'), findsNothing);
        emit(
          AgentEvent.tool(
            toolCallId: 'located',
            update: true,
            locations: [
              {'path': 'complete.dart', 'line': 1},
            ],
          ),
        );
        await tester.pump();
        expect(find.text('Output was cut'), findsNothing);
        expect(find.text('Locations were cut'), findsNothing);
        emit(
          AgentEvent.tool(
            toolCallId: 'located',
            update: true,
            content: [
              {
                'type': 'content',
                'content': {
                  'type': 'text',
                  'text': 'x' * (maxAgentToolItemBytes + 1),
                },
              },
            ],
          ),
        );
        await tester.pump();
        expect(find.text('Output was cut'), findsOneWidget);
        emit(
          AgentEvent.tool(
            toolCallId: 'located',
            update: true,
            locations: [
              {'path': 'replacement.dart'},
            ],
          ),
        );
        await tester.pump();
        expect(find.text('Output was cut'), findsOneWidget);
        emit(AgentEvent.tool(toolCallId: 'located', update: true, content: []));
        await tester.pump();
        expect(find.text('Output was cut'), findsNothing);
      },
    );

    uiTest(
      'moving a running chat pane keeps link transcript session and pending permissions and sends nothing',
      (tester) async {
        final host = agentHost();
        final rig = await controllerRig(tester, host);
        await start(rig, tester);
        final pane = chat(rig);
        final link = agents(rig).linkOf(pane.id)!;
        final id = session(rig);
        host.agentEvent(id, AgentEvent.text(AgentEventKind.agentText, 'kept'));
        host.agentState(id, AgentState.waitingApproval);
        host.agentRequestSource.add(
          AgentPermissionRequestedParams(
            sessionId: id,
            requestId: 'request',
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
        await rig.controller.splitWithTerminal(
          pane.id,
          SplitDirection.horizontal,
        );
        await flush(tester);
        final calls = List<String>.of(host.calls);
        final transcriptBefore = link.transcript.plainText;
        final entriesBefore = link.transcript.entries.toList();
        final permissionBefore = link.permissions.single;
        rig.controller.movePaneToNewTab(pane.id);
        rig.controller.moveTabIntoSplit(
          rig.layout.tabs.first.id,
          SplitDirection.vertical,
        );
        rig.controller.selectWorkspace('B');
        expect(identical(agents(rig).linkOf(pane.id)!, link), isTrue);
        expect(link.sessionId, id);
        expect(link.transcript.plainText, transcriptBefore);
        expect(link.transcript.entries, orderedEquals(entriesBefore));
        expect(
          link.transcript.entries
              .singleWhere((entry) => entry.kind == AgentEventKind.agentText)
              .text,
          'kept',
        );
        expect(identical(link.permissions.single, permissionBefore), isTrue);
        expect(link.permissions.single.pending, isTrue);
        expect(link.permissions.single.request.options.map((p) => p.optionId), [
          'allow',
          'reject',
        ]);
        expect(link.workspaceId, 'A');
        expect(host.calls, calls);
      },
    );

    uiTest(
      'selecting workspace B then sending a prompt sends the same session id',
      (tester) async {
        final host = agentHost();
        final rig = await controllerRig(tester, host);
        await start(rig, tester);
        final id = session(rig);
        host.agentState(id, AgentState.idle);
        rig.controller.selectWorkspace('B');
        await agents(rig).send(chat(rig).id, 'explain');
        expect(host.agentPrompts.single.sessionId, id);
        expect(host.agentStarts.single.workspaceId, 'A');
        expect(chat(rig).state.keys.toSet(), {'sessionId', 'runtimeName'});
        expect(
          jsonEncode(layoutToJson(rig.layout)),
          isNot(contains('explain')),
        );
      },
    );

    uiTest('host canonical prompt appears once in channel order after Send', (
      tester,
    ) async {
      final host = agentHost();
      final rig = await controllerRig(tester, host);
      await start(rig, tester);
      final pane = chat(rig).id;
      final id = session(rig);
      final link = agents(rig).linkOf(pane)!;
      link.prompt.text = 'sent prompt';
      await agents(rig).send(pane, link.prompt.text);
      expect(host.agentPrompts.single.text, 'sent prompt');
      expect(link.prompt.text, isEmpty);

      // Control acceptance can precede trailing data from the previous turn.
      host.agentEvent(
        id,
        AgentEvent.text(AgentEventKind.agentText, 'previous trailing reply'),
      );
      expect(
        link.transcript.entries.where(
          (entry) => entry.kind == AgentEventKind.user,
        ),
        isEmpty,
      );
      host.agentEvent(id, AgentEvent.text(AgentEventKind.user, 'sent prompt'));
      host.agentEvent(
        id,
        AgentEvent.text(AgentEventKind.agentText, 'next reply'),
      );
      host.agentEvent(id, AgentEvent.turn('end_turn'));
      expect(link.transcript.entries.map((entry) => entry.kind), [
        AgentEventKind.settings,
        AgentEventKind.agentText,
        AgentEventKind.user,
        AgentEventKind.agentText,
        AgentEventKind.turn,
      ]);
      expect(link.transcript.entries.skip(1).map((entry) => entry.text), [
        'previous trailing reply',
        'sent prompt',
        'next reply',
        '',
      ]);
    });

    uiTest(
      'host canonical identical prompts remain distinct across accepted turns',
      (tester) async {
        final host = agentHost();
        final rig = await controllerRig(tester, host);
        await start(rig, tester);
        final pane = chat(rig).id;
        final id = session(rig);
        final link = agents(rig).linkOf(pane)!;
        for (var turn = 1; turn <= 2; turn++) {
          await agents(rig).send(pane, 'same prompt');
          host.agentState(id, AgentState.running, turn * 2 - 1);
          host.agentEvent(
            id,
            AgentEvent.text(AgentEventKind.user, 'same prompt'),
          );
          host.agentEvent(
            id,
            AgentEvent.text(AgentEventKind.agentText, 'reply $turn'),
          );
          host.agentTurnSource.add(
            AgentTurnEndedParams(sessionId: id, stopReason: 'end_turn'),
          );
          host.agentState(id, AgentState.idle, turn * 2);
          host.agentEvent(id, AgentEvent.turn('end_turn'));
        }
        expect(host.agentPrompts.map((prompt) => prompt.text), [
          'same prompt',
          'same prompt',
        ]);
        expect(
          link.transcript.entries
              .where((entry) => entry.kind == AgentEventKind.user)
              .map((entry) => entry.text),
          ['same prompt', 'same prompt'],
        );
        expect(link.transcript.entries.skip(1).map((entry) => entry.text), [
          'same prompt',
          'reply 1',
          '',
          'same prompt',
          'reply 2',
          '',
        ]);
      },
    );

    uiTest('host canonical prompt survives adapter failure after acceptance', (
      tester,
    ) async {
      final host = agentHost();
      final rig = await controllerRig(tester, host);
      await start(rig, tester);
      final pane = chat(rig).id;
      final id = session(rig);
      final link = agents(rig).linkOf(pane)!;
      link.prompt.text = 'accepted prompt';
      await agents(rig).send(pane, link.prompt.text);
      host.agentEvent(
        id,
        AgentEvent.text(AgentEventKind.user, 'accepted prompt'),
      );
      host.agentTurnSource.add(
        AgentTurnEndedParams(
          sessionId: id,
          error: 'adapter-error',
          message: 'native prompt failed',
        ),
      );
      host.agentState(id, AgentState.idle, 2);
      host.agentEvent(
        id,
        AgentEvent.notice('adapter-error: native prompt failed'),
      );
      expect(
        link.transcript.entries
            .where((entry) => entry.kind == AgentEventKind.user)
            .map((entry) => entry.text),
        ['accepted prompt'],
      );
      expect(link.transcript.entries.map((entry) => entry.kind), [
        AgentEventKind.settings,
        AgentEventKind.user,
        AgentEventKind.notice,
      ]);
      expect(
        link.transcript.entries.last.text,
        'adapter-error: native prompt failed',
      );
      expect(link.prompt.text, isEmpty);
      expect(link.canSend, isTrue);
    });

    uiTest(
      'host canonical RPC rejection keeps draft without accepted prompt history',
      (tester) async {
        final host = _RejectingPromptHost()
          ..storedLayout = jsonOf(docOf([], selected: 'A'))
          ..records.addAll([workspaceRecord('A'), workspaceRecord('B')]);
        final rig = await controllerRig(tester, host);
        await start(rig, tester);
        final pane = chat(rig).id;
        final link = agents(rig).linkOf(pane)!;
        link.prompt.text = 'rejected draft';
        await agents(rig).send(pane, link.prompt.text);
        expect(host.agentPrompts.single.text, 'rejected draft');
        expect(link.prompt.text, 'rejected draft');
        expect(
          link.transcript.entries.where(
            (entry) => entry.kind == AgentEventKind.user,
          ),
          isEmpty,
        );
        expect(link.errorCode, ErrorCode.turnRunning);
        expect(link.error, contains('a turn is already running'));
        expect(link.canSend, isTrue);
      },
    );

    for (final outcome in AgentStopOutcome.values) {
      uiTest(
        'Stop outcome ${outcome.name} is visible and late result replaces deadline line',
        (tester) async {
          final host = agentHost();
          final rig = await controllerRig(tester, host);
          await start(rig, tester);
          final id = session(rig);
          host.agentStopSource.add(
            AgentStopResultParams(
              sessionId: id,
              outcome: outcome,
              message: 'adapter detail',
            ),
          );
          expect(
            agents(rig).linkOf(chat(rig).id)!.stopResult!.outcome,
            outcome,
          );
          host.agentStopSource.add(
            AgentStopResultParams(
              sessionId: id,
              outcome: AgentStopOutcome.notConfirmed,
            ),
          );
          host.agentStopSource.add(
            AgentStopResultParams(
              sessionId: id,
              outcome: AgentStopOutcome.stopped,
              late: true,
            ),
          );
          expect(
            agents(rig).linkOf(chat(rig).id)!.stopLabel,
            'Stopped (after the deadline)',
          );
        },
      );
    }

    uiTest(
      'close failure ends transport ownership and remains dismissible without a fabricated exit',
      (tester) async {
        final host = agentHost();
        final rig = await controllerRig(tester, host);
        await start(rig, tester);
        final pane = chat(rig);
        final id = session(rig);
        host.agentState(id, AgentState.idle);
        await rig.controller.requestClose([
          pane.id,
        ], (_) async => fail('idle must not warn'));
        expect(host.agentCloses, [id]);
        expect(rig.layout.pane(pane.id), isNotNull);
        host.agentCloseFailureSource.add(
          AgentCloseFailedParams(sessionId: id, reason: 'cleanup-unresolved'),
        );
        expect(rig.layout.pane(pane.id), isNotNull);
        expect(
          agents(rig).linkOf(pane.id)!.error,
          contains('cleanup-unresolved'),
        );
        final link = agents(rig).linkOf(pane.id)!;
        expect(link.phase, AgentLinkPhase.ended);
        expect(link.state, AgentState.failed);
        expect(link.canSend, isFalse);
        expect(link.canContinue, isTrue);
        expect(link.canNewSession, isTrue);
        expect(link.known, isTrue);
        await rig.controller.requestClose([pane.id], (_) async => true);
        expect(rig.layout.pane(pane.id), isNull);
        expect(host.agentCloses, [
          id,
        ], reason: 'the service has forgotten this transport');
        expect(host.agentReleases, isEmpty);
      },
    );

    uiTest(
      'close-failed saved session can retry Continue after cleanup gate is resolved',
      (tester) async {
        final host = agentHost();
        final rig = await controllerRig(tester, host);
        await start(rig, tester);
        final pane = chat(rig).id;
        final id = session(rig);
        await agents(rig).closeConfirmed(pane);
        host.agentCloseFailureSource.add(
          AgentCloseFailedParams(sessionId: id, reason: 'cleanup-unresolved'),
        );
        host.agentContinueAnswers.add(
          resumeUnavailable(
            'cleanup-unresolved',
            detail: 'cleanup is required',
          ),
        );
        await agents(rig).continueSession(pane);
        final link = agents(rig).linkOf(pane)!;
        expect(link.phase, AgentLinkPhase.ended);
        expect(link.error, contains('cleanup-unresolved'));
        expect(link.known, isTrue);
        expect(
          host.agentStarts,
          hasLength(1),
          reason: 'no substitute conversation',
        );
        await agents(rig).continueSession(pane);
        await flush(tester);
        expect(link.phase, AgentLinkPhase.live);
        expect(link.sessionId, id);
        expect(host.agentCloses, [id]);
        expect(host.agentReleases, isEmpty);
      },
    );

    uiTest(
      'unexpected exit reports Failed immediately but drains final events before release and Continue',
      (tester) async {
        final host = agentHost();
        final rig = await controllerRig(tester, host);
        await start(rig, tester);
        final id = session(rig);
        final link = agents(rig).linkOf(chat(rig).id)!;
        host.agentExitSource.add(
          AgentExitedParams.fromJson({
            'sessionId': id,
            'reason': 'failed',
            'status': 7,
            'eventCount': 2,
          }),
        );
        expect(link.statusLabel, 'Failed');
        expect(
          link.canContinue,
          isFalse,
          reason: 'recovery must not replace a draining stream',
        );
        expect(host.agentReleases, isEmpty);
        host.agentEvent(
          id,
          AgentEvent.text(AgentEventKind.agentText, 'final output'),
        );
        expect(link.transcript.entries.last.text, 'final output');
        await flush(tester);
        expect(link.streamFailed, isFalse);
        expect(host.agentReleases, [id]);
        expect(link.canContinue, isTrue);
        await agents(rig).continueSession(link.paneId);
        await flush(tester);
        expect(link.phase, AgentLinkPhase.live);
        expect(link.sessionId, id);
        expect(
          host.calls.where((call) => call == 'agent/continue $id'),
          hasLength(1),
        );
      },
    );

    uiTest('Continue waits for host release after final event consumption', (
      tester,
    ) async {
      final host = _GatedReleaseHost()
        ..storedLayout = jsonOf(docOf([], selected: 'A'))
        ..records.addAll([workspaceRecord('A'), workspaceRecord('B')]);
      final rig = await controllerRig(tester, host);
      await start(rig, tester);
      final id = session(rig);
      final link = agents(rig).linkOf(chat(rig).id)!;
      host.agentExitSource.add(
        AgentExitedParams.fromJson({
          'sessionId': id,
          'reason': 'failed',
          'eventCount': 2,
        }),
      );
      host.agentEvent(id, AgentEvent.notice('last'));
      await flush(tester);
      expect(host.agentReleases, isEmpty);
      expect(link.canContinue, isFalse);
      await agents(rig).continueSession(link.paneId);
      expect(
        host.calls.where((call) => call.startsWith('agent/continue')),
        isEmpty,
      );
      host.releaseGate.complete();
      await flush(tester);
      expect(host.agentReleases, [id]);
      expect(link.canContinue, isTrue);
      await agents(rig).continueSession(link.paneId);
      await flush(tester);
      expect(link.phase, AgentLinkPhase.live);
      expect(link.sessionId, id);
    });

    uiTest(
      'pending Continue zero-event exit preserves failure and recovers only after release',
      (tester) async {
        final host = _PendingContinueHost();
        addTearDown(() {
          if (!host.releaseGate.isCompleted) host.releaseGate.complete();
        });
        final rig = await controllerRig(tester, host);
        final controller = agents(rig);
        final link = controller.linkOf('saved-pane')!;
        final continuing = controller.continueSession(link.paneId);
        expect(link.phase, AgentLinkPhase.pending);

        host.completeWithFailedExit();
        await continuing;
        await tester.idle();

        expect(link.phase, AgentLinkPhase.ended);
        expect(link.state, AgentState.failed);
        expect(link.statusLabel, 'Failed');
        expect(link.errorCode, ErrorCode.resumeUnavailable);
        expect(
          link.error,
          'resume-unavailable (status 1): auth-required: session/load native sign-in detail',
        );
        expect(link.streamFailed, isFalse);
        expect(link.canSend, isFalse);
        expect(link.canContinue, isFalse);
        expect(link.canNewSession, isFalse);
        expect(link.canRetry, isFalse);
        expect(host.agentReleases, ['saved']);
        expect(host.calls.where((c) => c.startsWith('agent/attach')), isEmpty);
        expect(host.agentCloses, isEmpty);
        await controller.continueSession(link.paneId);
        await controller.newSession(link.paneId);
        expect(
          host.calls.where((c) => c == 'agent/continue saved'),
          hasLength(1),
        );
        expect(host.agentStarts, isEmpty);

        host.releaseGate.complete();
        await tester.idle();
        expect(link.canContinue, isTrue);
        expect(link.canNewSession, isTrue);
        expect(link.canRetry, isTrue);
        expect(link.error, contains('session/load native sign-in detail'));

        await controller.retry(link.paneId);
        await tester.idle();
        expect(link.phase, AgentLinkPhase.live);
        expect(link.canSend, isTrue);
        expect(link.error, isNull);
        expect(link.sessionId, 'saved');
        expect(host.agentReleases, ['saved']);
        expect(
          host.calls.where((c) => c == 'agent/attach saved'),
          hasLength(1),
        );
        host.agentEvent('saved', AgentEvent.notice('new run stays subscribed'));
        await tester.idle();
        expect(link.transcript.entries.last.text, 'new run stays subscribed');
        expect(host.agentCloses, isEmpty);
        expect(host.agentStarts, isEmpty);
      },
    );

    uiTest(
      'pending Continue zero-event exit remains dismissible while release is pending',
      (tester) async {
        final host = _PendingContinueHost();
        addTearDown(() {
          if (!host.releaseGate.isCompleted) host.releaseGate.complete();
        });
        final rig = await controllerRig(tester, host);
        final controller = agents(rig);
        final continuing = controller.continueSession('saved-pane');
        host.completeWithFailedExit();
        // Dismiss before the awaiting Continue can bind its returned channel.
        final closing = rig.controller.requestClose([
          'saved-pane',
        ], (_) async => fail('an exited Continue must not warn'));
        await continuing;
        expect(host.calls.where((c) => c.startsWith('agent/attach')), isEmpty);
        host.releaseGate.complete();
        await closing;
        await tester.idle();
        expect(rig.layout.pane('saved-pane'), isNull);
        expect(host.agentReleases, ['saved']);
        expect(host.agentCloses, isEmpty);
        expect(controller.linkOf('saved-pane'), isNull);
      },
    );

    uiTest('pending Continue old release cannot cancel a recovered host run', (
      tester,
    ) async {
      final host = _PendingContinueHost();
      addTearDown(() {
        if (!host.releaseGate.isCompleted) host.releaseGate.complete();
      });
      final rig = await controllerRig(tester, host);
      final controller = agents(rig);
      final continuing = controller.continueSession('saved-pane');
      host.completeWithFailedExit();
      await continuing;
      rig.controller.detach();

      final next = agentHost()
        ..agentRecordMap['saved'] = const AgentRecord(
          known: true,
          workspaceAvailable: true,
          workspace: 'A',
        );
      await rig.controller.attach(next);
      await controller.continueSession('saved-pane');
      await tester.idle();
      final link = controller.linkOf('saved-pane')!;
      expect(link.canSend, isTrue);

      host.releaseGate.complete();
      await tester.idle();
      host.agentState('saved', AgentState.failed, 99);
      next.agentEvent('saved', AgentEvent.notice('replacement host output'));
      expect(link.transcript.entries.last.text, 'replacement host output');
      expect(link.phase, AgentLinkPhase.live);
      expect(link.canSend, isTrue);
      expect(link.error, isNull);
      expect(next.agentReleases, isEmpty);
      expect(next.agentCloses, isEmpty);
    });

    uiTest(
      'premature EOF while draining is a stream failure and releases exited ownership',
      (tester) async {
        final host = agentHost();
        final rig = await controllerRig(tester, host);
        await start(rig, tester);
        final id = session(rig);
        final link = agents(rig).linkOf(chat(rig).id)!;
        host.agentExitSource.add(
          AgentExitedParams.fromJson({
            'sessionId': id,
            'reason': 'failed',
            'eventCount': 2,
          }),
        );
        await host.agentChannels[id]!.close();
        await flush(tester);
        expect(link.streamFailed, isTrue);
        expect(link.statusLabel, 'Failed');
        expect(link.error, contains('event stream'));
        expect(host.agentReleases, [id]);
        expect(host.agentCloses, isEmpty);
        expect(link.canContinue, isTrue);
        await agents(rig).continueSession(link.paneId);
        await flush(tester);
        expect(link.phase, AgentLinkPhase.live);
        expect(link.streamFailed, isFalse);
      },
    );

    uiTest(
      'explicit close during unexpected-exit drain releases without waiting for more credit',
      (tester) async {
        final host = agentHost();
        final rig = await controllerRig(tester, host);
        await start(rig, tester);
        final id = session(rig);
        final pane = chat(rig).id;
        host.agentExitSource.add(
          AgentExitedParams.fromJson({
            'sessionId': id,
            'reason': 'failed',
            'status': 7,
            'eventCount': 2,
          }),
        );
        expect(host.agentReleases, isEmpty);
        await rig.controller.requestClose([pane], (_) async => true);
        await flush(tester);
        expect(rig.layout.pane(pane), isNull);
        expect(host.agentCloses, isEmpty, reason: 'process already exited');
        expect(host.agentReleases, [id]);
      },
    );

    uiTest(
      'host loss during unexpected-exit drain does not release through the lost host',
      (tester) async {
        final host = agentHost();
        final rig = await controllerRig(tester, host);
        await start(rig, tester);
        final id = session(rig);
        final link = agents(rig).linkOf(chat(rig).id)!;
        host.agentExitSource.add(
          AgentExitedParams.fromJson({
            'sessionId': id,
            'reason': 'failed',
            'status': 7,
            'eventCount': 2,
          }),
        );
        expect(host.agentReleases, isEmpty);
        rig.controller.detach();
        await host.agentChannels[id]!.close();
        await flush(tester);
        expect(link.statusLabel, 'Stopped or unknown');
        expect(host.agentReleases, isEmpty);
      },
    );

    uiTest(
      'pending prompt submission requires pane and mixed-tab close confirmation',
      (tester) async {
        final host = _PendingPromptHost();
        addTearDown(() {
          if (!host.acknowledgement.isCompleted) {
            host.acknowledgement.complete();
          }
        });
        host.records.add(workspaceRecord('A'));
        host.storedLayout = jsonOf(docOf([], selected: 'A'));
        final rig = await controllerRig(tester, host);
        await start(rig, tester);
        final pane = chat(rig);
        final id = session(rig);
        final link = agents(rig).linkOf(pane.id)!;
        final submitting = agents(rig)
            .send(pane.id, 'work not yet acknowledged');
        expect(link.sending, isTrue);
        expect(link.state, AgentState.idle);
        final before = jsonOf(rig.controller.document!);
        await rig.controller.requestClose([pane.id], (warnings) async {
          expect(warnings.single.reason, agentCloseWarning);
          return false;
        });
        expect(jsonOf(rig.controller.document!), before);
        expect(host.agentCloses, isEmpty);
        expect(host.agentStops, isEmpty);
        await rig.controller.splitWithTerminal(
          pane.id,
          SplitDirection.horizontal,
        );
        await flush(tester);
        host.setBusy(host.lastTerminal.id);
        await rig.controller.requestClose(
          rig.controller.panesOfTab(rig.layout.activeTab!),
          (warnings) async {
            expect(warnings, hasLength(2));
            expect(
              warnings.map((warning) => warning.reason),
              contains(agentCloseWarning),
            );
            return false;
          },
        );
        expect(host.agentCloses, isEmpty);
        expect(host.closed, isEmpty);
        host.acknowledgement.complete();
        await submitting;
        expect(link.sending, isTrue);
        await rig.controller.requestClose(
          rig.controller.panesOfTab(rig.layout.activeTab!),
          (warnings) async {
            expect(
              warnings.map((warning) => warning.reason),
              contains(agentCloseWarning),
            );
            return true;
          },
        );
        expect(host.agentCloses, [id]);
        expect(host.closed, hasLength(1));
      },
    );

    uiTest('rejected pending prompt restores idle close without confirmation', (
      tester,
    ) async {
      final host = _PendingPromptHost();
      addTearDown(() {
        if (!host.acknowledgement.isCompleted) host.acknowledgement.complete();
      });
      host.records.add(workspaceRecord('A'));
      host.storedLayout = jsonOf(docOf([], selected: 'A'));
      final rig = await controllerRig(tester, host);
      await start(rig, tester);
      final pane = chat(rig);
      final id = session(rig);
      final link = agents(rig).linkOf(pane.id)!;
      link.prompt.text = 'rejected draft';
      final submitting = agents(rig).send(pane.id, link.prompt.text);
      host.acknowledgement.completeError(
        RpcException(ErrorCode.invalidParams, 'rejected'),
      );
      await submitting;
      expect(link.sending, isFalse);
      expect(link.prompt.text, 'rejected draft');
      await rig.controller.requestClose([
        pane.id,
      ], (_) async => fail('rejected idle work must not warn'));
      expect(host.agentCloses, [id]);
      expect(host.agentStops, isEmpty);
    });

    for (final state in [
      AgentState.running,
      AgentState.waitingApproval,
      AgentState.stopping,
    ]) {
      uiTest(
        'cancel close of ${state.name} keeps split and sends nothing; idle confirmation rechecks evidence',
        (tester) async {
          final host = agentHost();
          final rig = await controllerRig(tester, host);
          await start(rig, tester);
          final pane = chat(rig);
          final id = session(rig);
          host.agentState(id, state);
          final before = jsonOf(rig.controller.document!);
          await rig.controller.requestClose([pane.id], (warnings) async {
            expect(
              warnings.single.reason,
              'Are you sure you want to stop the running agent?',
            );
            return false;
          });
          expect(jsonOf(rig.controller.document!), before);
          expect(host.agentCloses, isEmpty);
          expect(host.agentStops, isEmpty);
          await rig.controller.requestClose([pane.id], (_) async {
            host.agentState(id, AgentState.idle, 2);
            return true;
          });
          expect(host.agentCloses, [id]);
          expect(host.agentStops, isEmpty);
        },
      );
    }

    uiTest(
      'mixed running agent and live terminal uses one generic close confirmation',
      (tester) async {
        final host = agentHost();
        final rig = await controllerRig(tester, host);
        await start(rig, tester);
        final pane = chat(rig);
        host.agentState(session(rig), AgentState.running);
        await rig.controller.splitWithTerminal(
          pane.id,
          SplitDirection.horizontal,
        );
        await flush(tester);
        host.setBusy(host.lastTerminal.id);
        var dialogs = 0;
        await rig.controller.requestClose(
          rig.controller.panesOfTab(rig.layout.activeTab!),
          (warnings) async {
            dialogs++;
            expect(warnings, hasLength(2));
            expect(
              warnings.map((w) => w.reason),
              contains('Are you sure you want to stop the running agent?'),
            );
            return true;
          },
        );
        expect(dialogs, 1);
        expect(host.agentCloses, hasLength(1));
        expect(host.closed, hasLength(1));
        host.agentExit(session(rig));
        host.emitExit(host.lastTerminal.id);
        await flush(tester);
        expect(rig.layout.tabs, isEmpty);
      },
    );

    uiTest(
      "host loss disables actions; restart restores Saved without automatic Continue or stale mutation (record names the pane's workspace)",
      (tester) async {
        final host = agentHost();
        final rig = await controllerRig(tester, host);
        await start(rig, tester);
        final pane = chat(rig);
        final id = session(rig);
        host.agentState(id, AgentState.running, 10);
        rig.controller.detach();
        expect(agents(rig).linkOf(pane.id)!.statusLabel, 'Stopped or unknown');
        expect(agents(rig).linkOf(pane.id)!.canSend, isFalse);
        expect(agents(rig).linkOf(pane.id)!.canStop, isFalse);
        final next = agentHost()
          ..agentRecordMap[id] = const AgentRecord(
            known: true,
            workspaceAvailable: true,
            workspace: 'A',
          );
        await rig.controller.attach(next);
        expect(agents(rig).linkOf(pane.id)!.statusLabel, 'Saved, not running');
        expect(agents(rig).linkOf(pane.id)!.canContinue, isTrue);
        expect(
          next.calls.where((c) => c.startsWith('agent/continue')),
          isEmpty,
        );
        host.agentState(id, AgentState.running, 100);
        expect(agents(rig).linkOf(pane.id)!.statusLabel, 'Saved, not running');
      },
    );

    uiTest('restored missing records show Ended New session and no Continue', (
      tester,
    ) async {
      final layout = docOf([
        tabOf(
          't1',
          paneOf(
            'p1',
            kind: 'agent-chat',
            ws: 'A',
            item: 'one',
            state: {'runtimeName': 'Claude Code'},
          ),
        ),
        tabOf(
          't2',
          paneOf(
            'p2',
            kind: 'agent-chat',
            ws: 'A',
            item: 'two',
            state: {'runtimeName': 'Claude Code', 'sessionId': 'unknown'},
          ),
        ),
      ]);
      final rig = await pumpRig(tester, agentHost(layout: layout));
      for (final id in ['p1', 'p2']) {
        expect(agents(rig).linkOf(id)!.statusLabel, 'Ended');
        expect(agents(rig).linkOf(id)!.canContinue, isFalse);
      }
      expect(find.text('New session'), findsOneWidget);
      expect(find.text('Continue'), findsNothing);
    });

    uiTest(
      'Continue load shows ordered history and resume notice without sending a prompt',
      (tester) async {
        final host = agentHost();
        final rig = await controllerRig(tester, host);
        await start(rig, tester);
        final id = session(rig);
        host.agentExit(id, reason: AgentExitReason.ended);
        await flush(tester);
        await agents(rig).continueSession(chat(rig).id);
        host.agentEvent(id, AgentEvent.replay(AgentReplayPhase.start));
        host.agentEvent(
          id,
          AgentEvent.text(AgentEventKind.user, 'old question'),
        );
        host.agentEvent(
          id,
          AgentEvent.text(AgentEventKind.agentText, 'old answer'),
        );
        host.agentEvent(id, AgentEvent.replay(AgentReplayPhase.end));
        host.agentState(id, AgentState.idle);
        expect(transcript(rig), contains('old question'));
        expect(transcript(rig), contains('old answer'));
        expect(transcript(rig), contains('Replay'));
        expect(host.agentPrompts, isEmpty);
        host.agentExit(id, reason: AgentExitReason.ended);
        await flush(tester);
        host.agentContinueAnswers.add(
          const AgentContinueResult(
            eventChannel: 121,
            adapter: AgentAdapter(name: 'scripted-acp', version: 'test-only'),
            capabilities: ['resume'],
            mode: AgentContinueMode.resume,
          ),
        );
        await agents(rig).continueSession(chat(rig).id);
        host.agentEvent(id, AgentEvent.notice('earlier messages not shown'));
        expect(transcript(rig), contains('earlier messages not shown'));
      },
    );

    for (final mode in AgentContinueMode.values) {
      uiTest(
        '${mode.name} authentication failure Retry continues the same saved conversation',
        (tester) async {
          final host = agentHost();
          final rig = await controllerRig(tester, host);
          await start(rig, tester);
          final pane = chat(rig).id;
          final id = session(rig);
          host.agentExit(id, reason: AgentExitReason.ended);
          await flush(tester);
          host.agentContinueAnswers.add(
            AgentContinueResult(
              eventChannel: 121,
              adapter: const AgentAdapter(
                name: 'scripted-acp',
                version: 'test-only',
              ),
              capabilities: [mode.name],
              mode: mode,
            ),
          );
          await agents(rig).continueSession(pane);
          await flush(tester);
          host.agentExitSource.add(
            AgentExitedParams(
              sessionId: id,
              reason: AgentExitReason.failed,
              eventCount: 0,
              status: 1,
              error: ErrorCode.resumeUnavailable,
              resumeReason: ErrorCode.authRequired,
              message: 'session/${mode.name} native sign-in detail',
            ),
          );
          await flush(tester);
          final link = agents(rig).linkOf(pane)!;
          expect(link.state, AgentState.failed);
          expect(link.known, isTrue);
          expect(link.sessionId, id);
          expect(link.errorCode, ErrorCode.resumeUnavailable);
          expect(link.error, contains(ErrorCode.resumeUnavailable));
          expect(link.error, contains(ErrorCode.authRequired));
          expect(
            link.error,
            contains('session/${mode.name} native sign-in detail'),
          );
          expect(link.canRetry, isTrue);
          expect(host.agentReleases, [id, id]);

          await agents(rig).retry(pane);
          await flush(tester);
          expect(link.phase, AgentLinkPhase.live);
          expect(link.state, AgentState.idle);
          expect(link.sessionId, id);
          expect(link.errorCode, isNull);
          expect(link.error, isNull);
          expect(
            host.calls.where((call) => call == 'agent/continue $id'),
            hasLength(2),
          );
          expect(host.agentStarts, hasLength(1));
        },
      );
    }

    uiTest(
      'resume unavailable shows reason; New session uses original workspace and never old id',
      (tester) async {
        final host = agentHost();
        final rig = await controllerRig(tester, host);
        await start(rig, tester);
        final old = session(rig);
        host.agentExit(old, reason: AgentExitReason.ended);
        await flush(tester);
        host.agentContinueAnswers.add(
          resumeUnavailable('not-qualified', detail: 'test-only'),
        );
        await agents(rig).continueSession(chat(rig).id);
        expect(
          agents(rig).linkOf(chat(rig).id)!.error,
          contains('not-qualified'),
        );
        rig.controller.selectWorkspace('B');
        await agents(rig).newSession(chat(rig).id);
        expect(host.agentStarts.last.workspaceId, 'A');
        expect(session(rig), isNot(old));
      },
    );

    uiTest(
      'event stream errors show Failed and close only affected agent while record remains continuable',
      (tester) async {
        final host = agentHost();
        final rig = await controllerRig(tester, host);
        await start(rig, tester);
        final id = session(rig);
        final pane = chat(rig).id;
        host.agentChannels[id]!.addError(const FormatException('bad NDJSON'));
        await flush(tester);
        expect(agents(rig).linkOf(pane)!.statusLabel, 'Failed');
        expect(agents(rig).linkOf(pane)!.error, contains('event stream error'));
        expect(host.agentCloses, [id]);
        expect(agents(rig).linkOf(pane)!.canContinue, isFalse);
        host.agentExit(id);
        await flush(tester);
        expect(rig.layout.pane(pane), isNotNull);
        expect(agents(rig).linkOf(pane)!.canContinue, isTrue);
      },
    );

    uiTest(
      'eviction never hides an unanswered permission or loses its exact options',
      (tester) async {
        final host = agentHost();
        final rig = await controllerRig(tester, host);
        await start(rig, tester);
        final id = session(rig);
        final pane = chat(rig).id;
        host.agentRequestSource.add(
          AgentPermissionRequestedParams(
            sessionId: id,
            requestId: 'kept',
            title: 'Approval',
            options: const [
              AgentPermissionOption(
                optionId: 'exact-id',
                name: 'Allow',
                kind: 'allow_once',
              ),
            ],
          ),
        );
        for (var i = 0; i < 2001; i++) {
          host.agentEvent(id, AgentEvent.notice('entry $i'));
        }
        final link = agents(rig).linkOf(pane)!;
        expect(link.transcript.entries, hasLength(2000));
        expect(link.hiddenPendingPermissions.single.request.requestId, 'kept');
        expect(
          link.permissions.single.request.options.single.optionId,
          'exact-id',
        );
        await agents(rig).replyPermission(pane, 'kept', 'exact-id');
        expect(host.agentReplies.single.optionId, 'exact-id');
      },
    );

    uiTest(
      'control idle arriving before trailing channel data never reorders transcript or derives status',
      (tester) async {
        final host = agentHost();
        final rig = await controllerRig(tester, host);
        await start(rig, tester);
        final id = session(rig);
        host.agentState(id, AgentState.running);
        host.agentEvent(
          id,
          AgentEvent.text(AgentEventKind.agentText, 'first '),
        );
        host.agentTurnSource.add(
          AgentTurnEndedParams(sessionId: id, stopReason: 'end_turn'),
        );
        host.agentState(id, AgentState.idle, 2);
        expect(agents(rig).linkOf(chat(rig).id)!.statusLabel, 'Idle');
        host.agentEvent(
          id,
          AgentEvent.text(AgentEventKind.agentText, 'trailing'),
        );
        host.agentEvent(id, AgentEvent.turn('end_turn'));
        expect(transcript(rig), 'first trailing');
        expect(agents(rig).linkOf(chat(rig).id)!.statusLabel, 'Idle');
      },
    );

    for (final outcome in [
      (
        name: 'refusal',
        stopReason: 'refusal',
        error: null,
        message: null,
        canonical: AgentEvent.turn('refusal'),
      ),
      (
        name: 'native error',
        stopReason: null,
        error: 'adapter-error',
        message: 'native prompt failed',
        canonical: AgentEvent.notice('adapter-error: native prompt failed'),
      ),
    ]) {
      uiTest(
        'priority ${outcome.name} control preserves one canonical ordered outcome',
        (tester) async {
          final host = agentHost();
          final rig = await controllerRig(tester, host);
          await start(rig, tester);
          final pane = chat(rig).id;
          final id = session(rig);
          final link = agents(rig).linkOf(pane)!;
          await agents(rig).send(pane, 'accepted prompt');
          host.agentState(id, AgentState.running);
          host.agentTurnSource.add(
            AgentTurnEndedParams(
              sessionId: id,
              stopReason: outcome.stopReason,
              error: outcome.error,
              message: outcome.message,
            ),
          );
          host.agentState(id, AgentState.idle, 2);

          expect(link.sending, isFalse);
          expect(link.canSend, isTrue);
          expect(link.transcript.entries.single.kind, AgentEventKind.settings);

          host.agentEvent(
            id,
            AgentEvent.text(AgentEventKind.user, 'accepted prompt'),
          );
          host.agentEvent(
            id,
            AgentEvent.text(AgentEventKind.agentText, 'trailing reply'),
          );
          host.agentEvent(id, outcome.canonical);
          expect(link.transcript.entries.map((entry) => entry.kind), [
            AgentEventKind.settings,
            AgentEventKind.user,
            AgentEventKind.agentText,
            outcome.canonical.kind,
          ]);
          expect(
            link.transcript.entries.skip(1).take(2).map((entry) => entry.text),
            ['accepted prompt', 'trailing reply'],
          );
          if (outcome.canonical.kind == AgentEventKind.turn) {
            expect(
              link.transcript.entries.last.fields['stopReason'],
              outcome.stopReason,
            );
          } else {
            expect(link.transcript.entries.last.text, outcome.canonical.text);
          }
          expect(link.statusLabel, 'Idle');
        },
      );
    }

    uiTest(
      'Continue for a record already live focuses existing pane and creates no duplicate link',
      (tester) async {
        final layout = docOf([
          tabOf(
            'one',
            paneOf(
              'p1',
              kind: 'agent-chat',
              ws: 'A',
              item: 'one',
              state: {'sessionId': 'saved', 'runtimeName': 'Claude Code'},
            ),
          ),
          tabOf(
            'two',
            paneOf(
              'p2',
              kind: 'agent-chat',
              ws: 'A',
              item: 'two',
              state: {'sessionId': 'saved', 'runtimeName': 'Claude Code'},
            ),
          ),
        ], selected: 'A');
        final host = agentHost(layout: layout);
        host.agentRecordMap['saved'] = const AgentRecord(
          known: true,
          workspaceAvailable: true,
          workspace: 'A',
        );
        final rig = await controllerRig(tester, host);
        await agents(rig).continueSession('p1');
        host.agentState('saved', AgentState.idle);
        rig.controller.activateTab('two');
        await agents(rig).continueSession('p2');
        expect(rig.layout.focusedPane, 'p1');
        expect(rig.layout.activeTab, 'one');
        expect(
          host.calls.where((c) => c == 'agent/continue saved'),
          hasLength(1),
        );
        expect(agents(rig).linkOf('p2')!.statusLabel, 'Saved, not running');
      },
    );

    test('past 2,000 entries or 8 MiB oldest entries are hidden and new events still render without retained tools', () {
      final model = AgentTranscript();
      for (var i = 0; i < 2100; i++) {
        model.add(AgentEvent.tool(toolCallId: 'tool-$i', title: '$i'));
      }
      expect(model.entries.length, lessThanOrEqualTo(2000));
      expect(model.hiddenEntries, greaterThanOrEqualTo(100));
      expect(model.retainedTools, lessThanOrEqualTo(2000));
      for (var i = 0; i < 150; i++) {
        model.add(AgentEvent.text(AgentEventKind.agentText, 'x' * 65500));
      }
      expect(model.bytes, lessThanOrEqualTo(8 * 1024 * 1024));
      model.add(AgentEvent.notice('newest still arrives'));
      expect(model.plainText, endsWith('newest still arrives'));
      expect(model.retainedTools, 0);
    });

    test('attributed text events charge their retained identity metadata', () {
      final model = AgentTranscript();
      for (var i = 0; i < 2000; i++) {
        final id = '$i'.padLeft(4000, 'c');
        model.add(
          AgentEvent.fromJson({
            'kind': 'child',
            'text': '',
            'rootThreadId': 'r' * 4000,
            'threadId': id,
            'parentThreadId': 'p' * 4000,
            'status': 'running',
          }),
        );
      }
      final retained = model.entries.fold<int>(
        0,
        (n, e) => n + utf8.encode(jsonEncode(e.fields)).length,
      );
      expect(retained, lessThanOrEqualTo(maxTranscriptBytes));
      expect(model.bytes, lessThanOrEqualTo(maxTranscriptBytes));
      expect(model.hiddenEntries, greaterThan(0));
    });

    uiTest('evicted transcript shows a visible hidden-entry marker', (
      tester,
    ) async {
      final host = agentHost();
      final rig = await pumpRig(tester, host);
      await start(rig, tester);
      final id = session(rig);
      for (var i = 0; i < 2001; i++) {
        host.agentEvent(id, AgentEvent.notice('entry $i'));
      }
      await tester.pump();
      expect(find.textContaining('Earlier messages hidden'), findsOneWidget);
    });
  });

  group('focused agent UI', () {
    uiTest(
      'Send disabled while running keeps unsent text; refusal and errors retain sent prompt',
      (tester) async {
        final host = agentHost();
        final rig = await pumpRig(tester, host);
        await start(rig, tester);
        final id = session(rig);
        final pane = chat(rig).id;
        host.agentState(id, AgentState.idle);
        await tester.pump();
        await tester.enterText(key('agent-prompt-$pane'), 'sent prompt');
        await tester.tap(key('agent-send-$pane'));
        await flush(tester);
        expect(host.agentPrompts.single.text, 'sent prompt');
        host.agentEvent(
          id,
          AgentEvent.text(AgentEventKind.user, 'sent prompt'),
        );
        host.agentState(id, AgentState.running, 2);
        await tester.pump();
        await tester.enterText(key('agent-prompt-$pane'), 'unsent draft');
        expect(
          tester.widget<FilledButton>(key('agent-send-$pane')).onPressed,
          isNull,
        );
        host.agentTurnSource.add(
          AgentTurnEndedParams(sessionId: id, stopReason: 'refusal'),
        );
        host.agentState(id, AgentState.idle, 3);
        host.agentEvent(id, AgentEvent.turn('refusal'));
        await tester.pump();
        expect(find.textContaining('refusal'), findsOneWidget);
        expect(find.text('sent prompt'), findsOneWidget);
        expect(
          tester.widget<TextField>(key('agent-prompt-$pane')).controller!.text,
          'unsent draft',
        );
        host.agentTurnSource.add(
          AgentTurnEndedParams(
            sessionId: id,
            error: 'adapter-error',
            message: 'exact adapter error',
          ),
        );
        host.agentEvent(
          id,
          AgentEvent.notice('adapter-error: exact adapter error'),
        );
        await tester.pump();
        expect(find.textContaining('exact adapter error'), findsOneWidget);
      },
    );

    uiTest(
      'thinking fenced code diff terminal plan and truncated marks render as selectable text',
      (tester) async {
        final host = agentHost();
        final rig = await pumpRig(tester, host);
        await start(rig, tester);
        final id = session(rig);
        host.agentEvent(
          id,
          AgentEvent.text(AgentEventKind.thought, 'thinking text'),
        );
        host.agentEvent(
          id,
          AgentEvent.text(
            AgentEventKind.agentText,
            '```dart\nfinal answer = 42;\n```',
          ),
        );
        host.agentEvent(
          id,
          AgentEvent.fromJson({
            'kind': 'tool',
            'toolCallId': 'tool',
            'title': 'Edit a.dart',
            'status': 'completed',
            'truncated': true,
            'contentTruncated': true,
            'content': [
              {
                'type': 'diff',
                'path': 'a.dart',
                'oldText': 'before',
                'newText': 'after',
              },
              {'type': 'terminal', 'terminalId': 'terminal-1'},
            ],
          }),
        );
        host.agentEvent(
          id,
          AgentEvent.plan([
            {
              'content': 'Review changes',
              'status': 'pending',
              'priority': 'high',
            },
          ]),
        );
        await tester.pump();
        final link = agents(rig).linkOf(chat(rig).id)!;
        link.folds.toggleAll(link.transcript.entries);
        await tester.pump();
        expect(find.textContaining('Thinking'), findsWidgets);
        expect(find.textContaining('thinking text'), findsWidgets);
        expect(find.textContaining('final answer = 42;'), findsOneWidget);
        expect(find.textContaining('after'), findsWidgets);
        expect(find.textContaining('terminal-1'), findsWidgets);
        expect(
          find.byWidgetPredicate(
            (w) => w is SelectableText && (w.data ?? '').contains('terminal-1'),
          ),
          findsOneWidget,
          reason: 'the terminal id can be selected for copying',
        );
        expect(find.textContaining('Output was cut'), findsWidgets);
        expect(find.textContaining('Review changes'), findsWidgets);
        expect(find.byType(SelectableText), findsWidgets);
        host.agentEvent(id, AgentEvent.notice('later still renders'));
        await tester.pump();
        expect(find.textContaining('later still renders'), findsWidgets);
      },
    );

    uiTest(
      'Stop button sends once, cancellation is visible, and late result replaces the deadline',
      (tester) async {
        final host = agentHost();
        final rig = await pumpRig(tester, host);
        await start(rig, tester);
        final pane = chat(rig).id;
        final id = session(rig);
        host.agentState(id, AgentState.waitingApproval, 1);
        host.agentRequestSource.add(
          AgentPermissionRequestedParams(
            sessionId: id,
            requestId: 'r',
            title: 'Tool approval',
            options: const [
              AgentPermissionOption(
                optionId: 'yes',
                name: 'Allow',
                kind: 'allow_once',
              ),
            ],
          ),
        );
        await tester.pump();
        await tester.tap(key('agent-stop-$pane'));
        await flush(tester);
        expect(host.agentStops, [id]);
        host.agentResolvedSource.add(
          AgentPermissionResolvedParams(
            sessionId: id,
            requestId: 'r',
            outcome: AgentPermissionOutcome.cancelled,
          ),
        );
        host.agentState(id, AgentState.stopping, 2);
        host.agentStopSource.add(
          AgentStopResultParams(
            sessionId: id,
            outcome: AgentStopOutcome.notConfirmed,
          ),
        );
        await tester.pump();
        expect(find.text('Cancelled'), findsOneWidget);
        expect(find.text('Stop not confirmed'), findsOneWidget);
        host.agentStopSource.add(
          AgentStopResultParams(
            sessionId: id,
            outcome: AgentStopOutcome.endedWithError,
            late: true,
            message: 'adapter failure',
          ),
        );
        host.agentState(id, AgentState.idle, 3);
        await tester.pump();
        expect(
          find.textContaining(
            'Turn ended with an error after Stop (after the deadline): adapter failure',
          ),
          findsOneWidget,
        );
        expect(find.text('Stop not confirmed'), findsNothing);
      },
    );

    uiTest('host loss disables pending permission options and Send and Stop', (
      tester,
    ) async {
      final host = agentHost();
      final rig = await pumpRig(tester, host);
      await start(rig, tester);
      final pane = chat(rig).id;
      final id = session(rig);
      host.agentRequestSource.add(
        AgentPermissionRequestedParams(
          sessionId: id,
          requestId: 'r',
          title: 'Tool approval',
          options: const [
            AgentPermissionOption(
              optionId: 'yes',
              name: 'Allow',
              kind: 'allow_once',
            ),
          ],
        ),
      );
      host.agentState(id, AgentState.waitingApproval);
      rig.controller.detach();
      await tester.pump();
      expect(
        tester
            .widget<OutlinedButton>(key('agent-option-$pane-r-yes'))
            .onPressed,
        isNull,
      );
      expect(
        tester.widget<FilledButton>(key('agent-send-$pane')).onPressed,
        isNull,
      );
      expect(
        tester.widget<OutlinedButton>(key('agent-stop-$pane')).onPressed,
        isNull,
      );
      expect(find.text('Stopped or unknown'), findsWidgets);
    });

    uiTest(
      'permission choices use exact adapter ids; inactive tab status never activates it',
      (tester) async {
        final host = agentHost();
        final rig = await pumpRig(tester, host);
        await start(rig, tester);
        final first = chat(rig);
        final id = session(rig);
        await start(rig, tester);
        final active = rig.layout.activeTab;
        host.agentRequestSource.add(
          AgentPermissionRequestedParams(
            sessionId: id,
            requestId: 'r',
            title: 'npm test',
            options: const [
              AgentPermissionOption(
                optionId: 'exact-allow',
                name: 'Allow',
                kind: 'allow_once',
              ),
              AgentPermissionOption(
                optionId: 'exact-always',
                name: 'Always allow',
                kind: 'allow_always',
              ),
              AgentPermissionOption(
                optionId: 'exact-reject',
                name: 'Reject',
                kind: 'reject_once',
              ),
            ],
          ),
        );
        host.agentState(id, AgentState.waitingApproval);
        await tester.pump();
        expect(rig.layout.activeTab, active);
        expect(find.text('Waiting for approval'), findsWidgets);
        expect(host.agentReplies, isEmpty);
        rig.controller.activateTab(rig.layout.tabOf(first.id)!.id);
        await tester.pump();
        await tester.tap(key('agent-option-${first.id}-r-exact-allow'));
        await flush(tester);
        expect(host.agentReplies.single.optionId, 'exact-allow');
        host.agentResolvedSource.add(
          AgentPermissionResolvedParams(
            sessionId: id,
            requestId: 'r',
            outcome: AgentPermissionOutcome.selected,
            optionId: 'exact-allow',
          ),
        );
        host.agentState(id, AgentState.running, 2);
        await tester.pump();
        expect(find.textContaining('Answered: Allow'), findsOneWidget);
      },
    );

    uiTest(
      'priority authentication control keeps guidance and Retry outside canonical transcript',
      (tester) async {
        final host = agentHost();
        final rig = await controllerRig(tester, host);
        await start(rig, tester);
        final pane = chat(rig).id;
        final id = session(rig);
        final link = agents(rig).linkOf(pane)!;
        await agents(rig).send(pane, 'retry this prompt');
        host.agentState(id, AgentState.running);
        await tester.pumpWidget(
          MaterialApp(
            theme: latticeMaterialTheme,
            home: Scaffold(
              body: AgentPaneView(
                controller: agents(rig),
                paneId: pane,
                focused: false,
              ),
            ),
          ),
        );
        host.agentTurnSource.add(
          AgentTurnEndedParams(
            sessionId: id,
            error: ErrorCode.authRequired,
            message: 'native sign-in expired',
          ),
        );
        host.agentState(id, AgentState.idle, 2);
        await tester.pump();

        expect(find.textContaining(agentAuthGuidance), findsOneWidget);
        expect(key('agent-retry-$pane'), findsOneWidget);
        expect(link.error, isNull);
        expect(link.transcript.entries.single.kind, AgentEventKind.settings);
        expect(find.textContaining('native sign-in expired'), findsNothing);

        host.agentEvent(
          id,
          AgentEvent.text(AgentEventKind.user, 'retry this prompt'),
        );
        host.agentEvent(
          id,
          AgentEvent.text(AgentEventKind.agentText, 'trailing reply'),
        );
        host.agentEvent(
          id,
          AgentEvent.notice('auth-required: native sign-in expired'),
        );
        await tester.pump();
        expect(link.transcript.entries.map((entry) => entry.kind), [
          AgentEventKind.settings,
          AgentEventKind.user,
          AgentEventKind.agentText,
          AgentEventKind.notice,
        ]);
        expect(link.transcript.entries.skip(1).map((entry) => entry.text), [
          'retry this prompt',
          'trailing reply',
          'auth-required: native sign-in expired',
        ]);
        expect(find.textContaining('native sign-in expired'), findsOneWidget);
        expect(find.textContaining(agentAuthGuidance), findsOneWidget);

        await tester.enterText(key('agent-prompt-$pane'), 'unsent draft');
        await tester.tap(key('agent-retry-$pane'));
        await flush(tester);
        expect(host.agentPrompts.map((prompt) => prompt.text), [
          'retry this prompt',
          'retry this prompt',
        ]);
        expect(link.prompt.text, 'unsent draft');
        expect(link.transcript.entries, hasLength(4));
        expect(find.textContaining('native sign-in expired'), findsOneWidget);
        expect(find.textContaining(agentAuthGuidance), findsNothing);
        expect(key('agent-retry-$pane'), findsNothing);
      },
    );

    uiTest('Retry leaves a composer that holds the failed prompt unchanged', (
      tester,
    ) async {
      final host = agentHost();
      final rig = await controllerRig(tester, host);
      await start(rig, tester);
      final pane = chat(rig).id;
      final id = session(rig);
      final link = agents(rig).linkOf(pane)!;
      await agents(rig).send(pane, 'failed prompt');
      host.agentState(id, AgentState.running);
      await tester.pumpWidget(
        MaterialApp(
          theme: latticeMaterialTheme,
          home: Scaffold(
            body: AgentPaneView(
              controller: agents(rig),
              paneId: pane,
              focused: false,
            ),
          ),
        ),
      );
      host.agentTurnSource.add(
        AgentTurnEndedParams(
          sessionId: id,
          error: ErrorCode.authRequired,
          message: 'native sign-in expired',
        ),
      );
      host.agentState(id, AgentState.idle, 2);
      await tester.pump();

      await tester.enterText(key('agent-prompt-$pane'), 'failed prompt');
      await tester.tap(key('agent-retry-$pane'));
      await flush(tester);
      expect(host.agentPrompts.map((prompt) => prompt.text), [
        'failed prompt',
        'failed prompt',
      ]);
      expect(link.prompt.text, 'failed prompt');
    });

    uiTest(
      'restoration authentication guidance Retry invokes Continue for the saved session',
      (tester) async {
        final host = agentHost();
        final rig = await controllerRig(tester, host);
        await start(rig, tester);
        final pane = chat(rig).id;
        final id = session(rig);
        host.agentExit(id, reason: AgentExitReason.ended);
        await flush(tester);
        await agents(rig).continueSession(pane);
        await flush(tester);
        await tester.pumpWidget(
          MaterialApp(
            theme: latticeMaterialTheme,
            home: Scaffold(
              body: AgentPaneView(
                controller: agents(rig),
                paneId: pane,
                focused: false,
              ),
            ),
          ),
        );
        host.agentExitSource.add(
          AgentExitedParams(
            sessionId: id,
            reason: AgentExitReason.failed,
            eventCount: 0,
            error: ErrorCode.resumeUnavailable,
            resumeReason: ErrorCode.authRequired,
            message: 'session/load native sign-in detail',
          ),
        );
        await flush(tester);

        expect(find.textContaining(agentAuthGuidance), findsOneWidget);
        expect(
          find.textContaining('resume-unavailable: auth-required'),
          findsOneWidget,
        );
        expect(
          find.textContaining('session/load native sign-in detail'),
          findsOneWidget,
        );
        expect(key('agent-retry-$pane'), findsOneWidget);
        await tester.tap(key('agent-retry-$pane'));
        await flush(tester);
        expect(
          host.calls.where((call) => call == 'agent/continue $id'),
          hasLength(2),
        );
        expect(host.agentStarts, hasLength(1));
        expect(agents(rig).linkOf(pane)!.sessionId, id);
        expect(agents(rig).linkOf(pane)!.state, AgentState.idle);
        expect(find.textContaining(agentAuthGuidance), findsNothing);
        expect(key('agent-retry-$pane'), findsNothing);
      },
    );

    uiTest(
      'start failure Retry and typed authentication guidance preserve native error',
      (tester) async {
        final host = agentHost()
          ..agentStartAnswers.add(
            RpcException(ErrorCode.authRequired, 'native sign-in detail'),
          );
        final rig = await pumpRig(tester, host);
        await start(rig, tester);
        expect(
          find.textContaining('Claude Code is not signed in'),
          findsWidgets,
        );
        expect(find.textContaining('native sign-in detail'), findsWidgets);
        expect(find.textContaining('claude'), findsWidgets);
        await tester.tap(key('agent-retry-${chat(rig).id}'));
        await flush(tester);
        expect(host.agentStarts, hasLength(2));
        final id = session(rig);
        host.agentState(id, AgentState.idle);
        host.agentTurnSource.add(
          AgentTurnEndedParams(
            sessionId: id,
            error: ErrorCode.authRequired,
            message: 'expired detail',
          ),
        );
        host.agentEvent(id, AgentEvent.notice('auth-required: expired detail'));
        await tester.pump();
        expect(find.textContaining('expired detail'), findsOneWidget);
        host.agentExit(id, reason: AgentExitReason.failed, status: 1);
        await tester.pump();
        expect(find.textContaining('status 1'), findsWidgets);
        expect(find.text('Continue'), findsOneWidget);
      },
    );

    uiTest(
      'launcher with no runtime profile offers Add profile naming package and Node >= 22',
      (tester) async {
        final host = agentHost()
          ..runtimes = const RuntimeListResult(
            profiles: [],
            defaults: [
              RuntimeDefault(
                runtimeKind: 'claude-code',
                available: false,
                reason: 'adapter not installed',
              ),
            ],
          );
        final rig = await pumpRig(tester, host);
        await launch(tester, entry: 'launch-agent-chat');
        expect(rig.layout.tabs, isEmpty);
        expect(
          find.textContaining('@agentclientprotocol/claude-agent-acp'),
          findsWidgets,
        );
        expect(find.textContaining('22'), findsWidgets);
        expect(find.text('Add Claude Code profile'), findsOneWidget);
        expect(host.agentStarts, isEmpty);
      },
    );

    uiTest(
      'unavailable default asks to choose or add without silent fallback',
      (tester) async {
        final host = agentHost();
        host.runtimes = RuntimeListResult(
          profiles: host.runtimes.profiles,
          defaults: const [
            RuntimeDefault(
              runtimeKind: 'claude-code',
              available: false,
              profileId: 'missing',
              reason: 'adapter removed from PATH',
            ),
          ],
        );
        final rig = await pumpRig(tester, host);
        await launch(tester, entry: 'launch-agent-chat');
        expect(
          find.textContaining('The default profile missing is missing.'),
          findsOneWidget,
        );
        expect(find.text('Add profile'), findsOneWidget);
        expect(rig.layout.tabs, isEmpty);
        expect(host.agentStarts, isEmpty);
      },
    );

    uiTest('Scratch needs workspace and Open folder sends no agent start', (
      tester,
    ) async {
      final rig = await pumpRig(tester, agentHost());
      rig.controller.selectScratch();
      await tester.pump();
      await tester.tap(key('add-tab'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<PopupMenuItem<String>>(key('launch-agent-chat')).enabled,
        isFalse,
      );
      expect(
        inside(
          'launch-agent-chat',
          find.textContaining(RegExp('workspace', caseSensitive: false)),
        ),
        findsOneWidget,
      );
      expect(key('open-folder').hitTestable(), findsOneWidget);
      expect(
        tester.widget<PopupMenuItem<String>>(key('open-folder')).enabled,
        isTrue,
      );
      expect(rig.link.agentStarts, isEmpty);
      expect(rig.layout.tabs, isEmpty);
    });

    uiTest(
      'host without agent disables launcher with reason and terminals keep working',
      (tester) async {
        final host = agentHost();
        final noAgent = linkWith(
          docOf([], selected: 'A'),
          records: host.records,
          hello: helloResult(capabilities: terminalCapabilities),
        );
        final rig = await pumpRig(tester, noAgent);
        await tester.tap(key('add-tab'));
        await tester.pumpAndSettle();
        final entry = tester.widget<PopupMenuItem<String>>(
          key('launch-agent-chat'),
        );
        expect(entry.enabled, isFalse);
        expect(find.textContaining('does not support agents'), findsWidgets);
        await tester.tap(key('launch-terminal'));
        await flush(tester);
        expect(rig.terminalPanes, hasLength(1));
      },
    );
  });

  group('normalized tool fields', () {
    AgentTranscriptEntry only(AgentTranscript model) => model.entries.single;

    test('a card first seen as an update keeps its name and input', () {
      // An OMP child pane opened during a call sees no start event.
      final model = AgentTranscript()
        ..add(
          AgentEvent.tool(
            toolCallId: 'read',
            update: true,
            title: 'read',
            status: 'completed',
            category: AgentToolCategory.read,
            subject: 'lib/a.dart',
            state: AgentToolState.succeeded,
            input: const [AgentToolInput('path', 'lib/a.dart')],
            content: const [
              {'type': 'text', 'text': 'contents'},
            ],
          ),
        );
      final fields = only(model).fields;
      expect(fields['title'], 'read');
      expect(fields['category'], 'read');
      expect(fields['subject'], 'lib/a.dart');
      expect(fields['input'], [
        {'name': 'path', 'value': 'lib/a.dart'},
      ]);
    });

    test('status-only update keeps category and subject', () {
      final model = AgentTranscript()
        ..add(
          AgentEvent.tool(
            toolCallId: 'read',
            title: 'Read lib/a.dart',
            status: 'in_progress',
            category: AgentToolCategory.read,
            verb: 'Read',
            subject: 'lib/a.dart',
            state: AgentToolState.running,
          ),
        )
        ..add(
          AgentEvent.tool(
            toolCallId: 'read',
            update: true,
            status: 'completed',
            state: AgentToolState.succeeded,
          ),
        );
      final fields = only(model).fields;
      expect(fields['category'], 'read');
      expect(fields['verb'], 'Read');
      expect(fields['subject'], 'lib/a.dart');
      expect(fields['state'], 'succeeded');
    });

    test(
      'content update clears diff counts that a status-only update kept',
      () {
        final model = AgentTranscript()
          ..add(
            AgentEvent.tool(
              toolCallId: 'edit',
              title: 'Edit',
              category: AgentToolCategory.edit,
              content: [
                {'type': 'diff', 'path': 'a', 'oldText': 'x', 'newText': 'y'},
              ],
              linesAdded: 8,
              linesRemoved: 2,
              diffFormat: AgentDiffFormat.texts,
            ),
          )
          ..add(
            AgentEvent.tool(
              toolCallId: 'edit',
              update: true,
              status: 'in_progress',
              state: AgentToolState.running,
            ),
          );
        expect(only(model).fields['linesAdded'], 8);
        expect(only(model).fields['linesRemoved'], 2);
        model.add(
          AgentEvent.tool(
            toolCallId: 'edit',
            update: true,
            content: [
              {'type': 'text', 'text': 'replaced'},
            ],
          ),
        );
        final fields = only(model).fields;
        expect(fields.containsKey('linesAdded'), isFalse);
        expect(fields.containsKey('linesRemoved'), isFalse);
        expect(fields.containsKey('diffFormat'), isFalse);
        expect(
          only(model).lineText(only(model).preview.tail.single),
          'replaced',
        );
      },
    );

    test('a decoded update with malformed input leaves the input and its mark', () {
      for (final clipped in [true, false]) {
        final model = AgentTranscript()
          ..add(
            AgentEvent.tool(
              toolCallId: 'run',
              title: 'Run',
              input: const [AgentToolInput('command', 'dart te')],
              inputClipped: clipped ? true : null,
            ),
          );
        final update = AgentEventDecoder()
            .add(
              utf8.encode(
                '${jsonEncode({'kind': 'toolUpdate', 'toolCallId': 'run', 'input': 'invalid', 'inputClipped': !clipped})}\n',
              ),
            )
            .single;
        model.add(update);
        final fields = only(model).fields;
        expect(fields['input'], [
          {'name': 'command', 'value': 'dart te'},
        ]);
        expect(fields['inputClipped'] == true, clipped);
      }
    });

    test('an update with a clipped mark and no input leaves the mark', () {
      final model = AgentTranscript()
        ..add(
          AgentEvent.tool(
            toolCallId: 'run',
            title: 'Run',
            input: const [AgentToolInput('command', 'dart te')],
            inputClipped: true,
          ),
        )
        ..add(
          AgentEvent.fromJson({
            'kind': 'toolUpdate',
            'toolCallId': 'run',
            'inputClipped': false,
          }),
        );
      expect(only(model).fields['inputClipped'], isTrue);
    });

    test('complete input replaces clipped input and its mark', () {
      final model = AgentTranscript()
        ..add(
          AgentEvent.tool(
            toolCallId: 'run',
            title: 'Run',
            input: const [AgentToolInput('command', 'dart te')],
            inputClipped: true,
          ),
        )
        ..add(
          AgentEvent.tool(
            toolCallId: 'run',
            update: true,
            input: const [AgentToolInput('command', 'dart test')],
          ),
        );
      final fields = only(model).fields;
      expect(fields['input'], [
        {'name': 'command', 'value': 'dart test'},
      ]);
      expect(fields.containsKey('inputClipped'), isFalse);
    });

    test('new input without a subject entry clears the earlier one', () {
      final model = AgentTranscript()
        ..add(
          AgentEvent.tool(
            toolCallId: 'w',
            title: 'write',
            subject: 'a.txt',
            input: const [AgentToolInput('path', 'a.txt')],
            subjectInput: 'path',
          ),
        )
        ..add(
          AgentEvent.tool(
            toolCallId: 'w',
            update: true,
            state: AgentToolState.succeeded,
          ),
        );
      expect(only(model).fields['subjectInput'], 'path');
      model.add(
        AgentEvent.tool(
          toolCallId: 'w',
          update: true,
          input: const [
            AgentToolInput('path', 'a.txt'),
            AgentToolInput('content', 'a.txt'),
          ],
        ),
      );
      expect(only(model).fields.containsKey('subjectInput'), isFalse);
    });

    test('new input with a malformed subject entry clears the earlier one', () {
      final model = AgentTranscript()
        ..add(
          AgentEvent.tool(
            toolCallId: 'w',
            title: 'write',
            subject: 'a.txt',
            input: const [AgentToolInput('path', 'a.txt')],
            subjectInput: 'path',
          ),
        );
      final update = AgentEventDecoder()
          .add(
            utf8.encode(
              '${jsonEncode({
                'kind': 'toolUpdate',
                'toolCallId': 'w',
                'input': [
                  {'name': 'path', 'value': 'a.txt'},
                ],
                'subjectInput': 7,
              })}\n',
            ),
          )
          .single;
      model.add(update);
      expect(only(model).fields.containsKey('subjectInput'), isFalse);
    });

    test('status-only success switches the edit preview from tail to diff head without a rescan', () {
      final diff = [for (var i = 0; i < 100; i++) '+line $i'].join('\n');
      final model = AgentTranscript()
        ..add(
          AgentEvent.tool(
            toolCallId: 'edit',
            title: 'Edit',
            category: AgentToolCategory.edit,
            state: AgentToolState.running,
            content: [
              {'type': 'diff', 'path': 'a', 'newText': diff},
            ],
            diffFormat: AgentDiffFormat.unified,
          ),
        );
      final entry = only(model);
      List<String> shown() => [
        for (final line in agentPreviewLines(entry)) entry.lineText(line),
      ];
      expect(shown(), ['+line 96', '+line 97', '+line 98', '+line 99']);
      expect(entry.previewScans, 1);
      model.add(
        AgentEvent.tool(
          toolCallId: 'edit',
          update: true,
          status: 'completed',
          state: AgentToolState.succeeded,
        ),
      );
      expect(shown(), [for (var i = 0; i < 12; i++) '+line $i']);
      expect(entry.previewScans, 1);
      expect(entry.preview.lines, 100);
    });

    test(
      'status-only failure keeps the edit preview on its tail without a rescan',
      () {
        final diff = [for (var i = 0; i < 100; i++) '+line $i'].join('\n');
        final model = AgentTranscript()
          ..add(
            AgentEvent.tool(
              toolCallId: 'edit',
              title: 'Edit',
              category: AgentToolCategory.edit,
              state: AgentToolState.running,
              content: [
                {'type': 'diff', 'path': 'a', 'newText': diff},
              ],
              diffFormat: AgentDiffFormat.unified,
            ),
          );
        final entry = only(model);
        List<String> shown() => [
          for (final line in agentPreviewLines(entry)) entry.lineText(line),
        ];
        final tail = ['+line 96', '+line 97', '+line 98', '+line 99'];
        expect(shown(), tail);
        expect(entry.previewScans, 1);
        model.add(
          AgentEvent.tool(
            toolCallId: 'edit',
            update: true,
            status: 'failed',
            state: AgentToolState.failed,
          ),
        );
        expect(entry.fields['state'], 'failed');
        expect(shown(), tail);
        expect(entry.previewScans, 1);
        expect(entry.preview.lines, 100);
      },
    );

    test('a pure deletion counts and previews its removed lines', () {
      final model = AgentTranscript()
        ..add(
          AgentEvent.tool(
            toolCallId: 'edit',
            title: 'Edit',
            category: AgentToolCategory.edit,
            state: AgentToolState.succeeded,
            content: [
              {
                'type': 'diff',
                'path': 'a',
                'oldText': 'one\ntwo\nthree',
                'newText': '',
              },
            ],
            diffFormat: AgentDiffFormat.texts,
          ),
        );
      final entry = only(model);
      expect(entry.preview.lines, 3);
      final shown = agentPreviewLines(entry);
      expect(
        [for (final line in shown) entry.lineText(line)],
        ['one', 'two', 'three'],
      );
      expect(shown.every((line) => line.old), isTrue);
    });

    test('a replacement counts and previews old lines before new ones', () {
      final model = AgentTranscript()
        ..add(
          AgentEvent.tool(
            toolCallId: 'edit',
            title: 'Edit',
            category: AgentToolCategory.edit,
            state: AgentToolState.succeeded,
            content: [
              {
                'type': 'diff',
                'path': 'a',
                'oldText': 'before',
                'newText': 'after\nmore',
              },
            ],
            diffFormat: AgentDiffFormat.texts,
          ),
        );
      final entry = only(model);
      expect(entry.preview.lines, 3);
      final shown = agentPreviewLines(entry);
      expect(
        [for (final line in shown) (entry.lineText(line), line.old)],
        [('before', true), ('after', false), ('more', false)],
      );
    });

    test('a replacement previews only its changed lines', () {
      final context = [for (var i = 0; i < 20; i++) 'same $i'].join('\n');
      final model = AgentTranscript()
        ..add(
          AgentEvent.tool(
            toolCallId: 'edit',
            title: 'Edit',
            category: AgentToolCategory.edit,
            state: AgentToolState.succeeded,
            content: [
              {
                'type': 'diff',
                'path': 'a',
                'oldText': '$context\nold line\nend 1\nend 2\n',
                'newText': '$context\nnew line\nadded line\nend 1\nend 2\n',
              },
            ],
            diffFormat: AgentDiffFormat.texts,
          ),
        );
      final entry = only(model);
      final shown = agentPreviewLines(entry);
      expect(
        [for (final line in shown) (entry.lineText(line), line.old)],
        [('old line', true), ('new line', false), ('added line', false)],
      );
      expect(entry.preview.lines, 3);
    });

    test('a cut texts diff previews its received lines, not deletions', () {
      // A long file with one replacement: the encoder fills old text first,
      // so the new text it keeps is short or empty.
      final context = [for (var i = 0; i < 40000; i++) 'same $i'].join('\n');
      final event = AgentEvent.tool(
        toolCallId: 'edit',
        title: 'Edit',
        category: AgentToolCategory.edit,
        state: AgentToolState.succeeded,
        content: [
          {
            'type': 'diff',
            'path': 'a',
            'oldText': '$context\nold line\n',
            'newText': '$context\nnew line\n',
          },
        ],
        linesAdded: 1,
        linesRemoved: 1,
        diffFormat: AgentDiffFormat.texts,
      );
      final received = AgentEventDecoder()
          .add(encodeAgentEvent(event, markCutItems: true).single)
          .single;
      expect(received.toJson()['contentTruncated'], true);
      expect((received.content.single as Map)['truncated'], true);
      final model = AgentTranscript()..add(received);
      final entry = only(model);
      expect(agentPreviewLines(entry).where((line) => line.old), isEmpty);
      final item = (entry.fields['content']! as List).single as Map;
      final kept = item['newText']! as String;
      expect(
        entry.preview.lines,
        kept.isEmpty
            ? 0
            : '\n'.allMatches(kept).length + (kept.endsWith('\n') ? 0 : 1),
      );
    });

    test('a whole pair keeps its changed region beside a cut item', () {
      final event = AgentEvent.tool(
        toolCallId: 'edit',
        title: 'Edit',
        category: AgentToolCategory.edit,
        state: AgentToolState.succeeded,
        content: [
          {
            'type': 'diff',
            'path': 'a',
            'oldText': 'keep\nold\nend\n',
            'newText': 'keep\nnew\nend\n',
          },
          {
            'type': 'diff',
            'path': 'b',
            'oldText': 'x\n' * 40000,
            'newText': 'y\n',
          },
        ],
        diffFormat: AgentDiffFormat.texts,
      );
      final received = AgentEventDecoder()
          .add(encodeAgentEvent(event, markCutItems: true).single)
          .single;
      expect(received.toJson()['contentTruncated'], true);
      final entry = only(AgentTranscript()..add(received));
      final whole = [
        for (final line in agentPreviewLines(entry))
          if (line.item == 0) (entry.lineText(line), line.old),
      ];
      expect(whole, [('old', true), ('new', false)]);
      expect(
        agentPreviewLines(entry).where((l) => l.item == 1 && l.old),
        isEmpty,
      );
    });

    test('an older host\'s cut pair is not read as a deletion', () {
      // An older host sends no diffFormat and marks no cut item: its old text
      // can fill the item bound and leave the new text empty.
      final context = [for (var i = 0; i < 40000; i++) 'same $i'].join('\n');
      final event = AgentEvent.tool(
        toolCallId: 'edit',
        title: 'Edit',
        state: AgentToolState.succeeded,
        content: [
          {
            'type': 'diff',
            'path': 'a',
            'oldText': '$context\nold line\n',
            'newText': '$context\nnew line\n',
          },
        ],
      );
      final received = AgentEventDecoder()
          .add(encodeAgentEvent(event).single)
          .single;
      expect(received.toJson()['contentTruncated'], true);
      final item = received.content.single as Map;
      expect(item['truncated'], isNull);
      final entry = only(AgentTranscript()..add(received));
      expect(agentLegacyCut(entry.fields), true);
      expect(agentPreviewLines(entry).where((line) => line.old), isEmpty);
      expect(agentTextsPair(item, legacyCut: true), false);
    });

    test('a diff without new text is not read as a deletion', () {
      AgentTranscriptEntry edit(Map<String, Object?> item) => only(
        AgentTranscript()..add(
          AgentEvent.tool(
            toolCallId: 'edit',
            title: 'Edit',
            category: AgentToolCategory.edit,
            state: AgentToolState.succeeded,
            content: [item],
            diffFormat: AgentDiffFormat.texts,
          ),
        ),
      );
      final absent = edit({'type': 'diff', 'path': 'a', 'oldText': 'a\nb\n'});
      expect(absent.preview.lines, 0);
      expect(agentPreviewLines(absent), isEmpty);
      final empty = edit({
        'type': 'diff',
        'path': 'a',
        'oldText': 'a\nb\n',
        'newText': '',
      });
      expect(
        [for (final l in agentPreviewLines(empty)) (empty.lineText(l), l.old)],
        [('a', true), ('b', true)],
      );
    });

    test('a sparse diff format update rescans the preview', () {
      final model = AgentTranscript()
        ..add(
          AgentEvent.tool(
            toolCallId: 'edit',
            title: 'Edit',
            category: AgentToolCategory.edit,
            state: AgentToolState.succeeded,
            content: [
              {'type': 'diff', 'path': 'a', 'newText': '@@ -1 +1 @@\n-a\n+b\n'},
            ],
          ),
        );
      final entry = only(model);
      expect(agentPreviewLines(entry).any((line) => line.hunk), false);
      model.add(
        AgentEvent.fromJson({
          'kind': 'toolUpdate',
          'toolCallId': 'edit',
          'diffFormat': 'unified',
        }),
      );
      expect(
        [for (final line in agentPreviewLines(only(model))) line.hunk],
        [false, true, true],
      );
      // A status-only update keeps the scan.
      final scans = only(model).previewScans;
      model.add(
        AgentEvent.fromJson({
          'kind': 'toolUpdate',
          'toolCallId': 'edit',
          'status': 'completed',
        }),
      );
      only(model).preview;
      expect(only(model).previewScans, scans);
    });

    test('a bare CR is text, as the host counts lines', () {
      final model = AgentTranscript()
        ..add(
          AgentEvent.tool(
            toolCallId: 'edit',
            title: 'Edit',
            category: AgentToolCategory.edit,
            state: AgentToolState.succeeded,
            content: [
              {
                'type': 'diff',
                'path': 'a',
                'oldText': 'keep\rold\rend',
                'newText': 'keep\rnew\rend',
              },
            ],
            linesAdded: 1,
            linesRemoved: 1,
            diffFormat: AgentDiffFormat.texts,
          ),
        );
      final entry = only(model);
      // One changed line on each side, matching the host's 1 and 1.
      expect(
        [
          for (final line in agentPreviewLines(entry))
            (entry.lineText(line), line.old),
        ],
        [('keep\rold\rend', true), ('keep\rnew\rend', false)],
      );
    });

    test('a final CR is the last line\'s text', () {
      final model = AgentTranscript()
        ..add(
          AgentEvent.tool(
            toolCallId: 'edit',
            title: 'Edit',
            category: AgentToolCategory.edit,
            state: AgentToolState.succeeded,
            content: [
              {
                'type': 'diff',
                'path': 'a',
                'oldText': 'abc',
                'newText': 'abc\r',
              },
            ],
            linesAdded: 1,
            linesRemoved: 1,
            diffFormat: AgentDiffFormat.texts,
          ),
        );
      final entry = only(model);
      expect(
        [
          for (final line in agentPreviewLines(entry))
            (entry.lineText(line), line.old),
        ],
        [('abc', true), ('abc\r', false)],
      );
      expect(changedTextRegion('abc', 'abc\r'), (
        oldStart: 0,
        oldLines: 1,
        newStart: 0,
        newLines: 1,
      ));
    });

    test('CRLF and LF lines with the same text are shared context', () {
      final model = AgentTranscript()
        ..add(
          AgentEvent.tool(
            toolCallId: 'edit',
            title: 'Edit',
            category: AgentToolCategory.edit,
            state: AgentToolState.succeeded,
            content: [
              {
                'type': 'diff',
                'path': 'a',
                'oldText': 'keep\r\nold\r\nend\r\n',
                'newText': 'keep\nnew\nend\n',
              },
            ],
            diffFormat: AgentDiffFormat.texts,
          ),
        );
      final entry = only(model);
      expect(
        [
          for (final line in agentPreviewLines(entry))
            (entry.lineText(line), line.old),
        ],
        [('old', true), ('new', false)],
      );
      expect(entry.preview.lines, 2);
    });

    test('a running edit previews the last lines of its changed region', () {
      final context = [for (var i = 0; i < 20; i++) 'same $i'].join('\n');
      final model = AgentTranscript()
        ..add(
          AgentEvent.tool(
            toolCallId: 'edit',
            title: 'Edit',
            category: AgentToolCategory.edit,
            state: AgentToolState.running,
            content: [
              {
                'type': 'diff',
                'path': 'a',
                'oldText': '$context\nold 1\nold 2\n$context\n',
                'newText': '$context\nnew 1\nnew 2\nnew 3\n$context\n',
              },
            ],
            diffFormat: AgentDiffFormat.texts,
          ),
        );
      final entry = only(model);
      expect(
        [
          for (final line in agentPreviewLines(entry))
            (entry.lineText(line), line.old),
        ],
        [('old 2', true), ('new 1', false), ('new 2', false), ('new 3', false)],
      );
      expect(entry.preview.lines, 5);
    });

    test('unified hunk counts tell changed lines from file headers', () {
      final model = AgentTranscript()
        ..add(
          AgentEvent.tool(
            toolCallId: 'edit',
            title: 'Edit',
            category: AgentToolCategory.edit,
            state: AgentToolState.succeeded,
            content: [
              {
                'type': 'diff',
                'path': 'a',
                'newText':
                    '--- a/a.c\n+++ b/a.c\n@@ -1,2 +1,2 @@\n---counter;\n'
                    '+++counter;\n same\n--- a/b.c\n+++ b/b.c\n',
              },
            ],
            diffFormat: AgentDiffFormat.unified,
          ),
        );
      final entry = only(model);
      expect(
        [
          for (final line in agentPreviewLines(entry))
            (entry.lineText(line), line.hunk),
        ],
        [
          ('--- a/a.c', false),
          ('+++ b/a.c', false),
          ('@@ -1,2 +1,2 @@', false),
          ('---counter;', true),
          ('+++counter;', true),
          (' same', true),
          ('--- a/b.c', false),
          ('+++ b/b.c', false),
        ],
      );
    });

    group('a trailing blank line stays in the changed region', () {
      List<(String, bool)> shown(String old, String next) {
        final model = AgentTranscript()
          ..add(
            AgentEvent.tool(
              toolCallId: 'edit',
              title: 'Edit',
              category: AgentToolCategory.edit,
              state: AgentToolState.succeeded,
              content: [
                {'type': 'diff', 'path': 'a', 'oldText': old, 'newText': next},
              ],
              diffFormat: AgentDiffFormat.texts,
            ),
          );
        final entry = only(model);
        final lines = agentPreviewLines(entry);
        expect(entry.preview.lines, lines.length);
        return [for (final line in lines) (entry.lineText(line), line.old)];
      }

      test('when removed', () {
        expect(shown('a\n\n', 'a\n'), [('', true)]);
      });

      test('when added', () {
        expect(shown('a\n', 'a\n\n'), [('', false)]);
      });

      test('between shared lines', () {
        expect(shown('a\n\nb\n', 'a\nb\n'), [('', true)]);
      });
    });

    group('hunk headers', () {
      AgentTranscriptEntry entry(
        Map<String, Object?> item,
        AgentDiffFormat format,
      ) => only(
        AgentTranscript()..add(
          AgentEvent.tool(
            toolCallId: 'edit',
            title: 'Edit',
            category: AgentToolCategory.edit,
            state: AgentToolState.succeeded,
            content: [item],
            diffFormat: format,
          ),
        ),
      );

      test('a huge count opens no hunk and throws nothing', () {
        final huge = '9' * 40;
        final e = entry({
          'type': 'diff',
          'path': 'a',
          'newText': '@@ -1,$huge +1,$huge @@\n---x\n',
        }, AgentDiffFormat.unified);
        expect([for (final l in agentPreviewLines(e)) l.hunk], [false, false]);
      });

      test('a header-like line in a texts diff is file text', () {
        final e = entry({
          'type': 'diff',
          'path': 'a',
          'oldText': 'x\n',
          'newText': '@@ -1,2 +1,2 @@\n---y\n',
        }, AgentDiffFormat.texts);
        expect(agentPreviewLines(e).every((l) => !l.hunk), isTrue);
      });

      test('a header-like line in a new file is file text', () {
        final e = entry({
          'type': 'diff',
          'path': 'a',
          'newText': '@@ -1,2 +1,2 @@\n---y\n',
        }, AgentDiffFormat.texts);
        expect(agentPreviewLines(e).every((l) => !l.hunk), isTrue);
      });

      test('a malformed header opens no hunk', () {
        for (final header in ['@@ -1, +1 @@', '@@ -a +1 @@', '@@ -1 +1']) {
          final e = entry({
            'type': 'diff',
            'path': 'a',
            'newText': '$header\n---x\n',
          }, AgentDiffFormat.unified);
          expect(
            [for (final l in agentPreviewLines(e)) l.hunk],
            [false, false],
            reason: header,
          );
        }
      });
    });

    test('a cut text pair previews its first new lines, not its last', () {
      final newText = [for (var i = 0; i < 20; i++) 'line $i'].join('\n');
      final model = AgentTranscript()
        ..add(
          AgentEvent.tool(
            toolCallId: 'edit',
            title: 'Edit',
            category: AgentToolCategory.edit,
            subject: 'a.txt',
            state: AgentToolState.succeeded,
            diffFormat: AgentDiffFormat.texts,
            content: [
              {
                'type': 'diff',
                'path': 'a.txt',
                'oldText': 'old',
                'newText': newText,
                'truncated': true,
              },
            ],
          ),
        );
      final entry = only(model);
      final shown = agentPreviewLines(entry);
      expect(
        [for (final l in shown) entry.lineText(l)],
        [for (var i = 0; i < maxPreviewHeadLines; i++) 'line $i'],
      );
      // No line of the old text is inferred as removed.
      expect(shown.where((l) => l.old), isEmpty);
    });

    test('empty and CRLF output count lines once', () {
      AgentToolPreview scan(String text) => AgentToolPreview.scan([
        {'type': 'text', 'text': text},
      ]);
      expect(scan('').lines, 0);
      final crlf = AgentToolPreview.scan([
        {'type': 'text', 'text': 'one\r\ntwo\r\nthree'},
      ]);
      expect(crlf.lines, 3);
      expect(crlf.tail.map((l) => l.end - l.start), [3, 3, 5]);
      expect(scan('one\r\ntwo\r\n').lines, 2);
      expect(scan('\n').lines, 1);
    });

    test('20000-line Run output keeps a count and four tail offsets', () {
      final model = AgentTranscript()
        ..add(
          AgentEvent.tool(
            toolCallId: 'run',
            title: 'Run',
            category: AgentToolCategory.run,
            content: [
              {'type': 'text', 'text': List.filled(20000, 'x').join('\n')},
            ],
          ),
        );
      final preview = only(model).preview;
      expect(preview.lines, 20000);
      // Plain Run text has no diff lines to show first: only its tail.
      expect(preview.head, isEmpty);
      expect(preview.offsets, lessThanOrEqualTo(4));
      expect(preview.tail, hasLength(4));
      expect(preview.tail.last.item, 0);
      expect(preview.tail.last.end, 39999);
    });
  });
}
