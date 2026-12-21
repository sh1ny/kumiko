import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:host_protocol/host_protocol.dart';

import 'agent_test.dart'
    show agentCapabilities, agentHost, agents, chat, session;
import 'support/fake_host.dart';
import 'support/workbench_support.dart';

Future<void> editor(WidgetTester tester) async {
  await tester.tap(key('add-tab'));
  await tester.pumpAndSettle();
  await tester.tap(key('agent-settings'));
  await flush(tester);
}

const _originalRuntime = RuntimeProfile(
  id: 'P',
  name: 'Original runtime',
  runtimeKind: 'claude-code',
  executable: '/original-adapter',
);
const _currentRuntime = RuntimeProfile(
  id: 'Q',
  name: 'Current runtime',
  runtimeKind: 'claude-code',
  executable: '/current-adapter',
);

/// Enforces the host's profile-selection contract instead of accepting a
/// deleted explicit id, and retains the immutable launch behind each saved id.
class _RecoveryProfileHost extends FakeHostLink {
  _RecoveryProfileHost({Set<String> extra = const {}})
    : super(
        hello: helloResult(capabilities: {...agentCapabilities, ...extra}),
      ) {
    records.addAll([workspaceRecord('A'), workspaceRecord('B')]);
    storedLayout = jsonOf(docOf([], selected: 'A'));
    runtimes = const RuntimeListResult(
      profiles: [_originalRuntime, _currentRuntime],
      defaults: [
        RuntimeDefault(
          runtimeKind: 'claude-code',
          available: true,
          profileId: 'P',
        ),
      ],
    );
  }

  final savedLaunches = <String, AgentStartParams>{};

  @override
  Future<AgentStartResult> startAgent(AgentStartParams params) async {
    final wanted =
        params.runtimeProfileId ??
        (runtimes.defaultFor('claude-code')?.available == true
            ? runtimes.defaultFor('claude-code')?.profileId
            : null);
    final profile = runtimes.profiles.where((p) => p.id == wanted).firstOrNull;
    if (profile == null) {
      agentStartAnswers.addFirst(
        RpcException(
          ErrorCode.noRuntimeProfile,
          'The requested runtime profile is unavailable.',
        ),
      );
    }
    final result = await super.startAgent(params);
    savedLaunches[result.sessionId] = AgentStartParams(
      workspaceId: params.workspaceId,
      runtimeProfileId: profile!.id,
    );
    return result;
  }
}

Future<Rig> _endedProfileChat(
  WidgetTester tester,
  _RecoveryProfileHost host,
) async {
  final rig = await pumpRig(tester, host);
  await rig.controller.launchAgent(profileId: 'P');
  await flush(tester);
  expect(agents(rig).linkOf(chat(rig).id)!.canSend, isTrue);
  host.agentExit(session(rig), reason: AgentExitReason.ended);
  await flush(tester);
  return rig;
}

Future<void> _continueUnavailable(WidgetTester tester, Rig rig) async {
  rig.link.agentContinueAnswers.add(
    resumeUnavailable('history-unavailable', detail: 'saved history is gone'),
  );
  await tester.tap(key('agent-continue-${chat(rig).id}'));
  await flush(tester);
  expect(find.textContaining('history-unavailable'), findsOneWidget);
}

const _codexWork = RuntimeProfile(
  id: 'codex-work',
  name: 'Codex work',
  runtimeKind: 'codex',
  executable: '/codex',
);
const _codexOther = RuntimeProfile(
  id: 'codex-other',
  name: 'Codex other',
  runtimeKind: 'codex',
  executable: '/other',
);
const _ompDev = RuntimeProfile(
  id: 'omp-dev',
  name: 'OMP dev',
  runtimeKind: 'omp',
  executable: '/omp',
);

class _ProfileFlowHost extends FakeHostLink {
  _ProfileFlowHost({bool scratch = false})
    : super(
        hello: helloResult(
          capabilities: {
            ...agentCapabilities,
            Capability.codex,
            Capability.agentExtensionsV1,
            Capability.omp,
          },
        ),
      ) {
    records.add(workspaceRecord('A'));
    storedLayout = jsonOf(docOf([], selected: scratch ? null : 'A'));
    runtimes = const RuntimeListResult(
      profiles: [_originalRuntime, _codexWork, _codexOther, _ompDev],
      defaults: [
        RuntimeDefault(
          runtimeKind: 'claude-code',
          available: true,
          profileId: 'P',
          profileName: 'Original runtime',
        ),
        RuntimeDefault(
          runtimeKind: 'codex',
          available: true,
          profileId: 'codex-work',
          profileName: 'Codex work',
        ),
        RuntimeDefault(
          runtimeKind: 'omp',
          available: true,
          profileId: 'omp-dev',
          profileName: 'OMP dev',
        ),
      ],
    );
  }

  Object? setError;
  bool failList = false;
  bool failListAfterSet = false;
  bool removeAfterSet = false;

  @override
  Future<RuntimeListResult> runtimeList() async {
    final result = await super.runtimeList();
    if (failList) throw RpcException(ErrorCode.storeError, 'test list failure');
    return result;
  }

  @override
  Future<RuntimeListResult> setDefaultRuntimeProfile(
    String id,
    String runtimeKind,
  ) async {
    if (setError case final error?) throw error;
    final result = await super.setDefaultRuntimeProfile(id, runtimeKind);
    if (failListAfterSet) failList = true;
    if (removeAfterSet) await removeRuntimeProfile(id);
    return result;
  }

  @override
  Future<AgentStartResult> startAgent(AgentStartParams params) {
    if (!runtimes.profiles.any(
      (p) =>
          p.id == params.runtimeProfileId &&
          p.runtimeKind == params.runtimeKind,
    )) {
      agentStartAnswers.addFirst(
        RpcException(
          ErrorCode.noRuntimeProfile,
          'The selected runtime profile is unavailable.',
        ),
      );
    }
    return super.startAgent(params);
  }
}

void _launcherCases() {
  for (final (label, keyName, kind, expected) in [
    (
      'launcher: Open Claude Code from the launcher',
      'launch-agent-chat',
      'claude-code',
      'P',
    ),
    (
      'launcher: Codex starts its own default in one click',
      'launch-codex',
      'codex',
      'codex-work',
    ),
    (
      'empty state: Start Codex from an empty folder',
      'new-agent-codex',
      'codex',
      'codex-work',
    ),
  ]) {
    uiTest(label, (tester) async {
      final host = _ProfileFlowHost();
      final rig = await pumpRig(tester, host);
      if (keyName.startsWith('new-')) {
        await tester.tap(key(keyName));
        await flush(tester);
      } else {
        await launch(tester, entry: keyName);
      }
      expect(host.agentStarts.single.runtimeKind, kind);
      expect(host.agentStarts.single.runtimeProfileId, expected);
      expect(rig.layout.tabs, hasLength(1));
      expect(key('runtime-profile-picker'), findsNothing);
    });
  }

  uiTest('launcher: The entry names the default', (tester) async {
    await pumpRig(tester, _ProfileFlowHost());
    await tester.tap(key('add-tab'));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: key('launch-codex'),
        matching: find.text('Codex work'),
      ),
      findsOneWidget,
    );
  });

  uiTest('launcher: Second session in the same workspace', (tester) async {
    final host = _ProfileFlowHost();
    final rig = await pumpRig(tester, host);
    await launch(tester, entry: 'launch-agent-chat');
    final first = session(rig);
    await launch(tester, entry: 'launch-agent-chat');
    expect(
      rig.layout.panes.map((pane) => agents(rig).linkOf(pane.id)?.sessionId),
      unorderedEquals([first, 'agent-2']),
    );
    expect(rig.layout.tabs, hasLength(2));
    expect(host.agentStarts.map((start) => start.workspaceId), ['A', 'A']);
  });

  for (final empty in [true, false]) {
    uiTest(
      empty
          ? 'empty state: Agent with no profile'
          : 'launcher: No runtime profile',
      (tester) async {
        final host = _ProfileFlowHost();
        await host.removeRuntimeProfile('omp-dev');
        host.runtimes = RuntimeListResult(
          profiles: host.runtimes.profiles,
          defaults: host.runtimes.defaults
              .where((d) => d.runtimeKind != 'omp')
              .toList(),
        );
        final rig = await pumpRig(tester, host);
        if (empty) {
          await tester.tap(key('new-agent-omp'));
          await flush(tester);
        } else {
          await launch(tester, entry: 'launch-omp');
        }
        expect(find.textContaining('Install the native OMP'), findsOneWidget);
        await tester.tap(find.text('Add OMP profile'));
        await flush(tester);
        expect(key('runtime-kind'), findsNothing);
        expect(
          find.descendant(
            of: key('settings-content-heading'),
            matching: find.text('Add OMP profile'),
          ),
          findsOneWidget,
        );
        expect(rig.layout.tabs, isEmpty);
      },
    );
  }

  uiTest('launcher: Default names a missing profile', (tester) async {
    final host = _ProfileFlowHost();
    await host.removeRuntimeProfile('codex-work');
    await pumpRig(tester, host);
    await launch(tester, entry: 'launch-codex');
    expect(
      find.text('The default profile Codex work is missing.'),
      findsOneWidget,
    );
    expect(key('pick-runtime-P'), findsNothing);
    expect(
      tester.widget<CheckboxListTile>(key('make-runtime-default')).value,
      isTrue,
    );
    await tester.tap(key('pick-runtime-codex-other'));
    await flush(tester);
    expect(host.agentStarts.single.runtimeProfileId, 'codex-other');
    expect(host.runtimes.defaultFor('codex')?.profileId, 'codex-other');
  });

  for (final makeDefault in [true, false]) {
    uiTest('launcher: Add from missing default picker, default=$makeDefault', (
      tester,
    ) async {
      final host = _ProfileFlowHost();
      await host.removeRuntimeProfile('codex-work');
      await pumpRig(tester, host);
      await launch(tester, entry: 'launch-codex');
      if (!makeDefault) await tester.tap(key('make-runtime-default'));
      await tester.tap(find.text('Add profile'));
      await flush(tester);
      await tester.enterText(key('runtime-profile-name'), 'New Codex');
      await tester.enterText(key('runtime-profile-executable'), '/codex');
      await tester.ensureVisible(key('runtime-profile-save'));
      await tester.tap(key('runtime-profile-save'));
      await flush(tester);
      final added = host.runtimes.profiles.singleWhere(
        (p) => p.name == 'New Codex',
      );
      expect(host.agentStarts.single.runtimeProfileId, added.id);
      expect(
        host.runtimes.defaultFor('codex')?.profileId,
        makeDefault ? added.id : 'codex-work',
      );
    });
  }

  uiTest('launcher: Missing default and no other profile of that agent', (
    tester,
  ) async {
    final host = _ProfileFlowHost();
    await host.removeRuntimeProfile('omp-dev');
    await pumpRig(tester, host);
    await launch(tester, entry: 'launch-omp');
    expect(
      find.textContaining('The default profile OMP dev is missing.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Add OMP profile'));
    await flush(tester);
    expect(
      tester.widget<CheckboxListTile>(key('make-runtime-default')).value,
      isTrue,
    );
    await tester.tap(key('make-runtime-default'));
    await tester.enterText(key('runtime-profile-name'), 'New OMP');
    await tester.enterText(key('runtime-profile-executable'), '/omp');
    await tester.ensureVisible(key('runtime-profile-save'));
    await tester.tap(key('runtime-profile-save'));
    await flush(tester);
    expect(host.runtimes.defaultFor('omp')?.profileId, 'omp-dev');
    expect(
      host.agentStarts.single.runtimeProfileId,
      host.runtimes.profiles.last.id,
    );
  });

  uiTest('empty state: Labels before the first list', (tester) async {
    final barrier = Completer<void>();
    final host = _ProfileFlowHost()..runtimeListGate = barrier;
    await pumpRig(tester, host);
    expect(key('new-agent-codex'), findsOneWidget);
    expect(find.text('Codex work'), findsNothing);
    expect(host.calls, contains('runtime/list'));
    barrier.complete();
    await flush(tester);
    expect(find.text('Codex work'), findsOneWidget);
  });

  uiTest('empty state: Listing fails', (tester) async {
    final host = _ProfileFlowHost()..failList = true;
    final rig = await pumpRig(tester, host);
    expect(find.text('Codex work'), findsNothing);
    await tester.tap(key('new-agent-codex'));
    await flush(tester);
    expect(host.agentStarts, isEmpty);
    expect(rig.controller.message, contains('Could not list runtime profiles'));
    host.failList = false;
    await tester.tap(key('new-agent-codex'));
    await flush(tester);
    expect(host.agentStarts.single.runtimeProfileId, 'codex-work');
  });

  uiTest('empty state: Scratch shows no agent buttons', (tester) async {
    await pumpRig(tester, _ProfileFlowHost(scratch: true));
    expect(find.text('New terminal'), findsOneWidget);
    for (final kind in supportedRuntimeKinds) {
      expect(key('new-agent-$kind'), findsNothing);
    }
  });
}

void _pickerCases() {
  for (final (scenario, tick, removed, failStore, failList, removeAfter, close)
      in [
        (
          'Start a non-default profile once',
          false,
          false,
          false,
          false,
          false,
          false,
        ),
        ('Pick and make default', true, false, false, false, false, false),
        (
          'The picked profile was removed meanwhile',
          false,
          true,
          false,
          false,
          false,
          false,
        ),
        (
          'The pick is no longer valid when setting the default',
          true,
          true,
          false,
          false,
          false,
          false,
        ),
        (
          'Storing the default fails for a valid pick',
          true,
          false,
          true,
          false,
          false,
          false,
        ),
        (
          'Default stored but the list after it fails',
          true,
          false,
          false,
          true,
          false,
          false,
        ),
        (
          'Removed after the default is stored, before the start',
          true,
          false,
          false,
          false,
          true,
          false,
        ),
        (
          'The host is lost while making it the default',
          true,
          false,
          false,
          false,
          false,
          true,
        ),
      ]) {
    uiTest('picker: $scenario', (tester) async {
      final host = _ProfileFlowHost()
        ..setError = close
            ? ConnectionClosedException(
                const CloseReason(CloseReason.inputClosed),
              )
            : failStore
            ? RpcException(ErrorCode.storeError, 'disk write failed')
            : null
        ..failListAfterSet = failList
        ..removeAfterSet = removeAfter;
      final rig = await pumpRig(tester, host);
      await launch(tester, entry: 'launch-agent-profile');
      expect(
        tester.widget<CheckboxListTile>(key('make-runtime-default')).value,
        isFalse,
      );
      if (removed) await host.removeRuntimeProfile('codex-other');
      if (tick) await tester.tap(key('make-runtime-default'));
      await tester.tap(key('pick-runtime-codex-other'));
      await flush(tester);
      if (removed || close) {
        expect(host.agentStarts, isEmpty);
        expect(
          find.textContaining(
            close ? 'Host lost' : 'Codex other is no longer a Codex profile',
          ),
          findsOneWidget,
        );
      } else {
        expect(host.agentStarts.single.runtimeProfileId, 'codex-other');
      }
      final expected = tick && !removed && !failStore && !close
          ? 'codex-other'
          : 'codex-work';
      expect(host.runtimes.defaultFor('codex')?.profileId, expected);
      expect(host.runtimes.defaultFor('claude-code')?.profileId, 'P');
      if (failStore) {
        expect(find.textContaining('disk write failed'), findsOneWidget);
      }
      if (removeAfter) {
        expect(host.runtimes.defaultFor('codex')?.available, isFalse);
        expect(
          agents(rig).linkOf(chat(rig).id)?.errorCode,
          ErrorCode.noRuntimeProfile,
        );
      }
      if (failList) {
        expect(rig.controller.runtimeDefaultLabel('codex'), 'Codex other');
        expect(host.failList, isTrue);
      }
    });
  }

  uiTest('picker: Keyboard use', (tester) async {
    final host = _ProfileFlowHost();
    await pumpRig(tester, host);
    await launch(tester, entry: 'launch-agent-profile');
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    expect(
      tester
          .widget<ListTile>(key('pick-runtime-codex-other'))
          .focusNode
          ?.hasFocus,
      isTrue,
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(
      tester.widget<CheckboxListTile>(key('make-runtime-default')).value,
      isTrue,
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await flush(tester);
    expect(host.agentStarts.single.runtimeProfileId, 'codex-other');
    expect(host.runtimes.defaultFor('codex')?.profileId, 'codex-other');
  });
}

void _snapshotCases() {
  uiTest(
    'profile generations: an older answer never replaces a mutation snapshot',
    (tester) async {
      final host = _ProfileFlowHost();
      final rig = await pumpRig(tester, host);
      final pending = Completer<void>();
      host.runtimeListGate = pending;
      final old = rig.controller.refreshRuntimes();
      final before = rig.controller.runtimes!.generation;
      await rig.controller.setDefaultRuntimeProfile('codex-other', 'codex');
      expect(rig.controller.runtimes!.generation, greaterThan(before));
      pending.complete();
      await old;
      expect(rig.controller.runtimeDefaultLabel('codex'), 'Codex other');
    },
  );

  uiTest(
    'profile generations: a later list failure retains the name but blocks a failed launch',
    (tester) async {
      final host = _ProfileFlowHost();
      final rig = await pumpRig(tester, host);
      host.failList = true;
      expect(await rig.controller.refreshRuntimes(), isNull);
      expect(rig.controller.runtimeDefaultLabel('codex'), 'Codex work');
      await tester.tap(key('new-agent-codex'));
      await flush(tester);
      expect(host.agentStarts, isEmpty);
      expect(
        find.textContaining('Could not list runtime profiles'),
        findsWidgets,
      );
    },
  );

  uiTest(
    'profile generations: first list failure leaves no name and a launch requests a fresh list',
    (tester) async {
      final host = _ProfileFlowHost()..failList = true;
      final rig = await pumpRig(tester, host);
      expect(rig.controller.runtimeDefaultLabel('codex'), isNull);
      await tester.tap(key('new-agent-codex'));
      await flush(tester);
      expect(host.agentStarts, isEmpty);
      expect(
        find.textContaining('Could not list runtime profiles'),
        findsWidgets,
      );
      host.failList = false;
      await tester.tap(key('new-agent-codex'));
      await flush(tester);
      expect(host.agentStarts.single.runtimeProfileId, 'codex-work');
    },
  );

  uiTest(
    'profile generations: host replacement does not show names from the old host',
    (tester) async {
      final first = _ProfileFlowHost();
      final rig = await pumpRig(tester, first);
      expect(rig.controller.runtimeDefaultLabel('codex'), 'Codex work');
      final pending = Completer<void>();
      final second = _ProfileFlowHost()..runtimeListGate = pending;
      first.lose();
      rig.controller.detach();
      await rig.controller.attach(second);
      expect(rig.controller.runtimeDefaultLabel('codex'), isNull);
      pending.complete();
      await flush(tester);
      expect(rig.controller.runtimeDefaultLabel('codex'), 'Codex work');
    },
  );
}

void _sectionCases() {
  uiTest('profiles section: Set the OMP default', (tester) async {
    final host = _ProfileFlowHost();
    await host.saveRuntimeProfile(
      const RuntimeProfile(
        id: 'omp-other',
        name: 'OMP other',
        runtimeKind: 'omp',
        executable: '/other',
      ),
    );
    await pumpRig(tester, host);
    await editor(tester);
    await tester.ensureVisible(key('runtime-set-default-omp-other'));
    await tester.tap(key('runtime-set-default-omp-other'));
    await flush(tester);
    expect(
      find.descendant(
        of: key('runtime-row-omp-other'),
        matching: find.text('default'),
      ),
      findsOneWidget,
    );
    expect(host.runtimes.defaultFor('codex')?.profileId, 'codex-work');
    expect(host.runtimes.defaultFor('claude-code')?.profileId, 'P');
  });

  uiTest('profiles section: Start from the list', (tester) async {
    final host = _ProfileFlowHost();
    await pumpRig(tester, host);
    await editor(tester);
    await tester.tap(key('runtime-start-codex-other'));
    await flush(tester);
    expect(host.agentStarts.single.runtimeProfileId, 'codex-other');
    expect(host.runtimes.defaultFor('codex')?.profileId, 'codex-work');
  });

  uiTest('profiles section: Start with no workspace selected', (tester) async {
    await pumpRig(tester, _ProfileFlowHost(scratch: true));
    await editor(tester);
    expect(
      tester.widget<OutlinedButton>(key('runtime-start-codex-work')).onPressed,
      isNull,
    );
    expect(
      tester
          .widget<Tooltip>(
            find
                .ancestor(
                  of: key('runtime-start-codex-work'),
                  matching: find.byType(Tooltip),
                )
                .first,
          )
          .message,
      contains('project folder'),
    );
  });

  uiTest('profiles section: Missing default shown on its group', (
    tester,
  ) async {
    final host = _ProfileFlowHost();
    await host.removeRuntimeProfile('codex-work');
    await pumpRig(tester, host);
    await editor(tester);
    expect(
      find.descendant(
        of: key('runtime-group-codex'),
        matching: find.text('Default missing: Codex work'),
      ),
      findsOneWidget,
    );
  });

  uiTest('profiles section: Profile of an unsupported kind', (tester) async {
    final host = _ProfileFlowHost();
    await host.saveRuntimeProfile(
      const RuntimeProfile(
        id: 'old',
        name: 'Old',
        runtimeKind: 'agy',
        executable: '/agy',
      ),
    );
    await pumpRig(tester, host);
    await editor(tester);
    expect(find.textContaining('This version cannot run agy.'), findsOneWidget);
    expect(key('runtime-start-old'), findsNothing);
    expect(key('runtime-edit-old'), findsNothing);
    expect(key('runtime-set-default-old'), findsNothing);
    final copy = key('runtime-copy-old');
    final remove = key('runtime-remove-old');
    expect(copy, findsOneWidget);
    expect(remove, findsOneWidget);
    await tester.ensureVisible(copy);
    await tester.tap(copy);
    await flush(tester);
    final kind = tester.widget<DropdownButtonFormField<String>>(
      key('runtime-kind'),
    );
    expect(kind.initialValue, 'claude-code');
    kind.onChanged!('omp');
    await flush(tester);
    await tester.ensureVisible(key('runtime-profile-save'));
    await tester.tap(key('runtime-profile-save'));
    await flush(tester);
    final copied = host.runtimes.profiles.singleWhere(
      (p) => p.name == 'Old copy',
    );
    expect(copied.id, isNot('old'));
    expect((copied.runtimeKind, copied.executable), ('omp', '/agy'));
    expect(
      host.runtimes.profiles.singleWhere((p) => p.id == 'old').runtimeKind,
      'agy',
    );

    await tester.ensureVisible(remove);
    await tester.tap(remove);
    await flush(tester);
    expect(
      host.runtimes.profiles.map((profile) => profile.id),
      isNot(contains('old')),
    );
    expect(
      host.runtimes.profiles.map((profile) => profile.id),
      contains(copied.id),
    );
  });

  uiTest('profile kind: Copy to change the kind', (tester) async {
    final host = _ProfileFlowHost();
    await pumpRig(tester, host);
    await editor(tester);
    await tester.tap(key('runtime-edit-codex-work'));
    await flush(tester);
    expect(key('runtime-kind'), findsNothing);
    expect(
      find.descendant(
        of: key('settings-content-heading'),
        matching: find.text(_codexWork.name),
      ),
      findsOneWidget,
    );
    await tester.ensureVisible(key('runtime-copy-editing'));
    await tester.tap(key('runtime-copy-editing'));
    await flush(tester);
    final kind = tester.widget<DropdownButtonFormField<String>>(
      key('runtime-kind'),
    );
    kind.onChanged!('omp');
    await flush(tester);
    await tester.ensureVisible(key('runtime-profile-save'));
    await tester.tap(key('runtime-profile-save'));
    await flush(tester);
    final copied = host.runtimes.profiles.last;
    expect(copied.id, isNot('codex-work'));
    expect(copied.runtimeKind, 'omp');
    expect(
      host.runtimes.profiles.singleWhere((p) => p.id == 'codex-work'),
      same(_codexWork),
    );
    expect(host.runtimes.defaultFor('codex')?.profileId, 'codex-work');
  });
}

void main() {
  _launcherCases();
  _pickerCases();
  _sectionCases();
  _snapshotCases();
  uiTest(
    'fresh recovery replaces deleted runtime with current default in the same workspace',
    (tester) async {
      final host = _RecoveryProfileHost();
      final rig = await _endedProfileChat(tester, host);
      final pane = chat(rig).id;
      final old = session(rig);
      final saved = host.savedLaunches[old]!;
      await rig.controller.removeRuntimeProfile('P');
      await rig.controller.setDefaultRuntimeProfile('Q', 'claude-code');
      await _continueUnavailable(tester, rig);

      await tester.tap(key('agent-new-$pane'));
      await flush(tester);

      final recovered = agents(rig).linkOf(pane)!;
      expect(recovered.statusLabel, 'Idle');
      expect(recovered.canSend, isTrue);
      expect(recovered.sessionId, isNot(old));
      expect(recovered.workspaceId, 'A');
      expect(
        rig.layout.panes.where((p) => p.kind == 'agent-chat'),
        hasLength(1),
      );
      expect(host.savedLaunches[recovered.sessionId]!.runtimeProfileId, 'Q');
      expect(host.savedLaunches[old], same(saved));
      expect(saved.runtimeProfileId, 'P');
      expect(saved.workspaceId, 'A');
      expect(host.agentRecordMap[old]!.known, isTrue);
      expect(host.agentCloses, isNot(contains(old)));
      await tester.enterText(key('agent-prompt-$pane'), 'new conversation');
      await tester.tap(key('agent-send-$pane'));
      await flush(tester);
      expect(host.agentPrompts.single.sessionId, recovered.sessionId);
      expect(host.agentPrompts.single.text, 'new conversation');
    },
  );

  uiTest(
    'fresh recovery retains an existing explicit runtime despite a new default',
    (tester) async {
      final host = _RecoveryProfileHost();
      final rig = await _endedProfileChat(tester, host);
      final pane = chat(rig).id;
      final old = session(rig);
      final saved = host.savedLaunches[old]!;
      await rig.controller.setDefaultRuntimeProfile('Q', 'claude-code');
      await _continueUnavailable(tester, rig);

      await tester.tap(key('agent-new-$pane'));
      await flush(tester);

      final recovered = agents(rig).linkOf(pane)!;
      expect(recovered.statusLabel, 'Idle');
      expect(recovered.sessionId, isNot(old));
      expect(host.savedLaunches[recovered.sessionId]!.runtimeProfileId, 'P');
      expect(host.savedLaunches[old], same(saved));
      expect(key('runtime-profile-picker'), findsNothing);
    },
  );

  uiTest(
    'fresh recovery with a deleted runtime and missing default requires an explicit picker choice',
    (tester) async {
      final host = _RecoveryProfileHost();
      final rig = await _endedProfileChat(tester, host);
      final pane = chat(rig).id;
      final old = session(rig);
      final original = agents(rig).linkOf(pane)!;
      final saved = host.savedLaunches[old]!;
      await rig.controller.removeRuntimeProfile('P');
      await _continueUnavailable(tester, rig);
      original.prompt.text = 'keep my unsent recovery draft';

      await tester.tap(key('agent-new-$pane'));
      await flush(tester);

      expect(key('runtime-profile-picker'), findsOneWidget);
      expect(key('pick-runtime-Q'), findsOneWidget);
      expect(host.agentStarts, hasLength(1));
      await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
      await flush(tester);
      expect(agents(rig).linkOf(pane), same(original));
      expect(session(rig), old);
      expect(original.prompt.text, 'keep my unsent recovery draft');
      expect(host.savedLaunches[old], same(saved));

      await tester.tap(key('agent-new-$pane'));
      await flush(tester);
      await tester.tap(key('pick-runtime-Q'));
      await flush(tester);
      final recovered = agents(rig).linkOf(pane)!;
      expect(recovered.statusLabel, 'Idle');
      expect(recovered.workspaceId, 'A');
      expect(recovered.sessionId, isNot(old));
      expect(host.savedLaunches[recovered.sessionId]!.runtimeProfileId, 'Q');
      expect(
        rig.layout.panes.where((p) => p.kind == 'agent-chat'),
        hasLength(1),
      );
      expect(host.savedLaunches[old], same(saved));
    },
  );

  uiTest(
    'fresh recovery refuses a picker choice deleted while the picker is open',
    (tester) async {
      final host = _RecoveryProfileHost();
      final rig = await _endedProfileChat(tester, host);
      final pane = chat(rig).id;
      final old = session(rig);
      final saved = host.savedLaunches[old]!;
      final original = agents(rig).linkOf(pane)!;
      await rig.controller.removeRuntimeProfile('P');
      await _continueUnavailable(tester, rig);
      original.prompt.text = 'do not discard this draft';
      await tester.tap(key('agent-new-$pane'));
      await flush(tester);
      expect(key('runtime-profile-picker'), findsOneWidget);
      await rig.controller.saveRuntimeProfile(
        const RuntimeProfile(
          id: 'R',
          name: 'Different default',
          runtimeKind: 'claude-code',
          executable: '/different-adapter',
        ),
      );
      await rig.controller.removeRuntimeProfile('Q');
      await rig.controller.setDefaultRuntimeProfile('R', 'claude-code');

      await tester.tap(key('make-runtime-default'));
      await tester.tap(key('pick-runtime-Q'));
      await flush(tester);

      expect(agents(rig).linkOf(pane), same(original));
      expect(original.errorCode, ErrorCode.noRuntimeProfile);
      expect(
        // The Sessions row repeats the error; this checks the chat's own.
        inside(
          'pane-$pane',
          find.textContaining('selected runtime profile is unavailable'),
        ),
        findsOneWidget,
      );
      expect(original.prompt.text, 'do not discard this draft');
      expect(session(rig), old);
      expect(host.agentStarts, hasLength(1));
      expect(host.savedLaunches[old], same(saved));
    },
  );

  uiTest(
    'fresh recovery without any runtime offers configuration without discarding the saved chat',
    (tester) async {
      final host = _RecoveryProfileHost();
      final rig = await _endedProfileChat(tester, host);
      final pane = chat(rig).id;
      final old = session(rig);
      final original = agents(rig).linkOf(pane)!;
      final saved = host.savedLaunches[old]!;
      await rig.controller.removeRuntimeProfile('P');
      await rig.controller.removeRuntimeProfile('Q');
      await _continueUnavailable(tester, rig);

      await tester.tap(key('agent-new-$pane'));
      await flush(tester);

      expect(key('no-runtime-profile-prompt'), findsOneWidget);
      expect(host.agentStarts, hasLength(1));
      await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
      await flush(tester);
      expect(agents(rig).linkOf(pane), same(original));
      expect(session(rig), old);
      expect(host.savedLaunches[old], same(saved));
      await tester.tap(key('agent-new-$pane'));
      await flush(tester);
      await tester.tap(
        find.widgetWithText(FilledButton, 'Add Claude Code profile'),
      );
      await flush(tester);
      expect(key('settings-page'), findsOneWidget);
      expect(key('runtime-profile-executable'), findsOneWidget);
      expect(host.agentStarts, hasLength(1));
      expect(host.savedLaunches[old], same(saved));
    },
  );

  uiTest(
    'recovery without any runtime keeps the saved Codex kind in its guidance',
    (tester) async {
      final host = _RecoveryProfileHost(
        extra: {Capability.codex, Capability.agentExtensionsV1},
      );
      final rig = await _endedProfileChat(tester, host);
      final pane = chat(rig).id;
      await rig.controller.removeRuntimeProfile('P');
      await rig.controller.removeRuntimeProfile('Q');
      await _continueUnavailable(tester, rig);
      // The saved conversation is a Codex one.
      agents(rig).linkOf(pane)!.runtimeKind = 'codex';

      await tester.tap(key('agent-new-$pane'));
      await flush(tester);

      expect(key('no-runtime-profile-prompt'), findsOneWidget);
      expect(find.textContaining('Install Codex CLI'), findsOneWidget);
      expect(find.textContaining('claude-agent-acp'), findsNothing);
      await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
      await flush(tester);
    },
  );

  uiTest(
    'fresh recovery Retry reselects a deleted runtime and preserves the draft',
    (tester) async {
      final host = _RecoveryProfileHost();
      final rig = await _endedProfileChat(tester, host);
      final pane = chat(rig).id;
      final old = session(rig);
      final saved = host.savedLaunches[old]!;
      await rig.controller.removeRuntimeProfile('P');
      await rig.controller.setDefaultRuntimeProfile('Q', 'claude-code');
      await _continueUnavailable(tester, rig);
      host.agentStartAnswers.add(
        RpcException(ErrorCode.authRequired, 'native authentication required'),
      );
      await tester.tap(key('agent-new-$pane'));
      await flush(tester);
      expect(agents(rig).linkOf(pane)!.canRetry, isTrue);
      await tester.enterText(
        key('agent-prompt-$pane'),
        'retry draft stays unsent',
      );
      await rig.controller.saveRuntimeProfile(
        const RuntimeProfile(
          id: 'R',
          name: 'Replacement runtime',
          runtimeKind: 'claude-code',
          executable: '/replacement-adapter',
        ),
      );
      await rig.controller.removeRuntimeProfile('Q');
      await rig.controller.setDefaultRuntimeProfile('R', 'claude-code');

      await tester.tap(key('agent-retry-$pane'));
      await flush(tester);

      final recovered = agents(rig).linkOf(pane)!;
      expect(recovered.statusLabel, 'Idle');
      expect(recovered.prompt.text, 'retry draft stays unsent');
      expect(recovered.workspaceId, 'A');
      expect(host.savedLaunches[recovered.sessionId]!.runtimeProfileId, 'R');
      expect(host.agentPrompts, isEmpty);
      expect(host.savedLaunches[old], same(saved));
    },
  );

  uiTest(
    'runtime editor validates argv profiles adds edits sets default and removes',
    (tester) async {
      final host = agentHost();
      await pumpRig(tester, host);
      await editor(tester);
      await tester.tap(key('add-runtime-profile'));
      await tester.pump();
      expect(
        find.textContaining('@agentclientprotocol/claude-agent-acp@<version>'),
        findsOneWidget,
      );
      await tester.tap(key('runtime-profile-save'));
      await tester.pump();
      expect(find.text('The executable is required.'), findsOneWidget);
      await tester.enterText(key('runtime-profile-name'), 'My runtime');
      await tester.enterText(key('runtime-profile-executable'), 'node');
      await tester.enterText(
        key('runtime-profile-args'),
        '/path with spaces/adapter.js\n--setting="a b"',
      );
      await tester.enterText(key('runtime-profile-env'), 'LOCAL_ONLY=value');
      await tester.tap(key('runtime-profile-save'));
      await flush(tester);
      final profile = host.runtimes.profiles.last;
      expect(profile.args, ['/path with spaces/adapter.js', '--setting="a b"']);
      expect(profile.env, {'LOCAL_ONLY': 'value'});
      expect(profile.runtimeKind, 'claude-code');
      await tester.tap(key('runtime-set-default-${profile.id}'));
      await flush(tester);
      expect(
        host.runtimes.defaultFor(profile.runtimeKind)?.profileId,
        profile.id,
      );
      await tester.tap(key('runtime-edit-${profile.id}'));
      await tester.pump();
      await tester.enterText(key('runtime-profile-name'), 'Edited runtime');
      await tester.tap(key('runtime-profile-save'));
      await flush(tester);
      expect(host.runtimes.profiles.last.name, 'Edited runtime');
      await tester.tap(key('runtime-remove-${profile.id}'));
      await flush(tester);
      expect(host.runtimes.profiles.any((p) => p.id == profile.id), isFalse);
    },
  );

  uiTest('built-in copy preserves unrepresentable exact argv and env', (
    tester,
  ) async {
    final host = agentHost();
    host.runtimes = const RuntimeListResult(
      profiles: [
        RuntimeProfile(
          id: 'builtin:claude',
          name: 'Claude Code',
          runtimeKind: 'claude-code',
          executable: '/node',
          args: ['', 'line\nbreak'],
          env: {'VALUE': 'one\ntwo'},
        ),
      ],
      defaults: [
        RuntimeDefault(
          runtimeKind: 'claude-code',
          available: true,
          profileId: 'builtin:claude',
        ),
      ],
    );
    await pumpRig(tester, host);
    await editor(tester);
    expect(key('runtime-edit-builtin:claude'), findsOneWidget);
    expect(key('runtime-remove-builtin:claude'), findsNothing);
    await tester.tap(key('runtime-copy-builtin:claude'));
    await tester.pump();
    expect(
      tester.widget<TextField>(key('runtime-profile-args')).readOnly,
      isTrue,
    );
    expect(
      tester.widget<TextField>(key('runtime-profile-env')).readOnly,
      isTrue,
    );
    await tester.tap(key('runtime-profile-save'));
    await flush(tester);
    final copy = host.runtimes.profiles.last;
    expect(copy.isBuiltin, isFalse);
    expect(copy.args, ['', 'line\nbreak']);
    expect(copy.env, {'VALUE': 'one\ntwo'});
    expect(copy.name, 'Claude Code copy');
  });
}
