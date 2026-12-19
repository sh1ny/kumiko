import 'dart:async';

import 'package:desktop/src/agent/agent_controller.dart';
import 'package:desktop/src/layout_geometry.dart';
import 'package:domain/domain.dart';
import 'package:flutter/widgets.dart';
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

/// A restored Claude Code chat pane [id] in [ws] naming [session].
PaneNode _chat(String id, String ws, String session) => paneOf(
  id,
  kind: agentChatKind,
  ws: ws,
  item: 'item-$id',
  state: {'sessionId': session, 'runtimeName': 'Claude Code'},
);

/// Workspaces A, B and C (alpha, bravo, charlie) holding [tabs]. Each of
/// [sessions] has a saved record naming its workspace (null for none) and
/// the path `/saved/<id>`, and a stored draft `draft of <id>`.
FakeHostLink _host(
  List<LayoutTabNode> tabs,
  Map<String, String?> sessions, {
  String? active,
  String selected = 'A',
  String aPath = '/work/A',
}) {
  final host = linkWith(
    docOf(tabs, active: active, selected: selected),
    records: [
      workspaceRecord('A', label: 'alpha', path: aPath),
      workspaceRecord('B', label: 'bravo'),
      workspaceRecord('C', label: 'charlie'),
    ],
    hello: helloResult(capabilities: _capabilities),
  );
  for (final MapEntry(key: id, value: ws) in sessions.entries) {
    host.agentRecordMap[id] = AgentRecord(
      known: true,
      workspaceAvailable: true,
      workspace: ws,
      targetPath: '/saved/$id',
    );
    host.storedDrafts[id] = (text: 'draft of $id', revision: 3);
  }
  return host;
}

AgentLink _link(Rig rig, String pane) => rig.controller.agents.linkOf(pane)!;

/// [pane] runs [session] here: its composer shows the session's draft and
/// Continue is offered.
void _owns(Rig rig, String pane, String session) {
  final link = _link(rig, pane);
  expect(link.mismatch, isNull, reason: pane);
  expect(link.composerHidden, isFalse, reason: pane);
  expect(link.prompt.text, 'draft of $session', reason: pane);
  expect(link.canContinue, isTrue, reason: pane);
}

/// [pane] names [session] but may not run it: it shows the saved path and
/// [reason], with no composer, no draft and no Continue.
void _readOnly(Rig rig, String pane, String session, String reason) {
  final link = _link(rig, pane);
  expect(link.mismatch, contains(reason), reason: pane);
  expect(link.savedPath, '/saved/$session', reason: pane);
  expect(link.composerHidden, isTrue, reason: pane);
  expect(link.draft.bound, isFalse, reason: pane);
  expect(link.prompt.text, isEmpty, reason: pane);
  expect(link.canContinue, isFalse, reason: pane);
}

/// The shown [pane] has no composer and no Continue, and its notice gives
/// the saved path.
void _shownReadOnly(String pane, String session) {
  expect(key('agent-prompt-$pane'), findsNothing);
  expect(key('agent-continue-$pane'), findsNothing);
  expect(
    find.descendant(
      of: key('agent-mismatch-$pane'),
      matching: find.textContaining('/saved/$session'),
    ),
    findsOneWidget,
  );
}

/// Quits [rig] and opens a new workbench over the same host and store.
Future<Rig> _reopen(WidgetTester tester, Rig rig) async {
  rig.controller.detach();
  return pumpRig(tester, rig.link);
}

void main() {
  group('a saved chat opens only in its own workspace', () {
    uiTest("a restored chat whose record names its pane's workspace shows its "
        'draft and offers Continue', (tester) async {
      final host = _host([tabOf('t1', _chat('p1', 'A', 's1'))], {'s1': 'A'});
      final rig = await pumpRig(tester, host);

      _owns(rig, 'p1', 's1');
      expect(key('agent-continue-p1'), findsOneWidget);
      expect(key('agent-prompt-p1'), findsOneWidget);
      expect(key('agent-mismatch-p1'), findsNothing);
    });

    uiTest('a chat without a composer leaves keys with the centre when a '
        'floating Sessions closes', (tester) async {
      final host = _host([tabOf('t1', _chat('p1', 'A', 'sb'))], {'sb': 'B'})
        ..agentRecordsGate = Completer<void>();
      await pumpRig(tester, host, size: const Size(1024, 640));
      expect(key('agent-prompt-p1'), findsNothing);
      await tester.tap(key('sessions-toggle'));
      await tester.pump();
      expect(key('panel-float'), findsOneWidget);
      tester.view.physicalSize = const Size(1920, 900);
      await tester.pump();
      await tester.pump();
      expect(key('panel-float'), findsNothing);
      expect(FocusManager.instance.primaryFocus?.debugLabel, 'centre');
      host.agentRecordsGate!.complete();
      await flush(tester);
    });

    uiTest("a restored chat takes no text until its record says it is this "
        "folder's", (tester) async {
      final host = _host([tabOf('t1', _chat('p1', 'A', 'sb'))], {'sb': 'B'})
        ..agentRecordsGate = Completer<void>();
      final rig = await pumpRig(tester, host);
      expect(host.agentRecordRequests, isNotEmpty);
      final link = _link(rig, 'p1');
      expect(link.composerHidden, isTrue);
      expect(link.canContinue, isFalse);
      expect(key('agent-prompt-p1'), findsNothing);
      expect(key('agent-awaiting-record-p1'), findsOneWidget);

      host.agentRecordsGate!.complete();
      await flush(tester);
      _readOnly(rig, 'p1', 'sb', 'bravo');
      _shownReadOnly('p1', 'sb');
      expect(key('agent-awaiting-record-p1'), findsNothing);
    });

    uiTest('a restored chat whose record never comes stays without a '
        'composer', (tester) async {
      final host = _host([tabOf('t1', _chat('p1', 'A', 's1'))], {'s1': 'A'})
        ..agentRecordsPerAnswer = 0;
      final rig = await pumpRig(tester, host);
      final link = _link(rig, 'p1');
      expect(link.composerHidden, isTrue);
      expect(link.canContinue, isFalse);
      expect(key('agent-prompt-p1'), findsNothing);
      expect(key('agent-awaiting-record-p1'), findsOneWidget);
    });

    uiTest("a mismatched chat's notice with a long saved path stays within "
        'its bound in a split pane and scrolls', (tester) async {
      final host = _host(
        [
          tabOf(
            't1',
            splitOf(
              's1',
              _chat('pa', 'A', 'sb'),
              _chat('p2', 'A', 's2'),
              direction: SplitDirection.vertical,
            ),
          ),
        ],
        {'sb': 'B', 's2': 'A'},
      );
      final long = '/${'deep/' * 800}end';
      host.agentRecordMap['sb'] = AgentRecord(
        known: true,
        workspaceAvailable: true,
        workspace: 'B',
        targetPath: long,
      );
      final rig = await pumpRig(tester, host);
      expect(_link(rig, 'pa').mismatch, contains('bravo'));

      final notice = tester.getRect(key('agent-mismatch-pa'));
      expect(notice.height, lessThanOrEqualTo(LayoutGeometry.agentErrorHeight));
      expect(
        find.descendant(
          of: key('agent-mismatch-pa'),
          matching: find.byType(SingleChildScrollView),
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    uiTest("a chat naming another workspace's session shows that folder with "
        "no draft or Continue across two reopens, and B's draft is "
        'unchanged', (tester) async {
      final host = _host(
        [
          tabOf('ta', _chat('pa', 'A', 'sb')),
          tabOf('t2', _chat('p2', 'A', 's2')),
        ],
        {'sb': 'B', 's2': 'A'},
        active: 'ta',
      );
      var rig = await pumpRig(tester, host);
      for (var open = 1; open <= 2; open++) {
        expect(rig.controller.document!.surface('A').pane('pa'), isNotNull);
        _readOnly(rig, 'pa', 'sb', 'bravo');
        _shownReadOnly('pa', 'sb');
        _owns(rig, 'p2', 's2');
        if (open == 1) rig = await _reopen(tester, rig);
      }

      expect(host.storedDrafts['sb'], (text: 'draft of sb', revision: 3));
      expect(host.draftSaves.where((s) => s.sessionId == 'sb'), isEmpty);
      expect(host.draftLoads, isNot(contains('sb')));
      expect(host.agentContinues, isEmpty);
    });

    uiTest('a record with no workspace counts as not matching: saved path and '
        'reason, no draft and no Continue across two reopens', (tester) async {
      final host = _host([tabOf('ta', _chat('pa', 'A', 'sn'))], {'sn': null});
      var rig = await pumpRig(tester, host);
      for (var open = 1; open <= 2; open++) {
        expect(rig.controller.document!.surface('A').pane('pa'), isNotNull);
        _readOnly(rig, 'pa', 'sn', 'no recorded folder');
        _shownReadOnly('pa', 'sn');
        if (open == 1) rig = await _reopen(tester, rig);
      }
      expect(host.draftLoads, isEmpty);
    });

    for (final bFirst in [false, true]) {
      uiTest("with panes in A and B naming B's session, in either order, only "
          "B's pane owns the composer and closing A's changes nothing in "
          "B's (${bFirst ? 'B' : 'A'} first)", (tester) async {
        final tabs = [
          tabOf('ta', _chat('pa', 'A', 'sb')),
          tabOf('tb', _chat('pb', 'B', 'sb')),
        ];
        final host = _host(bFirst ? tabs.reversed.toList() : tabs, {
          'sb': 'B',
        }, active: 'ta');
        final rig = await pumpRig(tester, host);
        _readOnly(rig, 'pa', 'sb', 'bravo');
        _owns(rig, 'pb', 'sb');
        final b = _link(rig, 'pb');
        final calls = host.calls.length;

        await rig.controller.requestClose(['pa'], (_) async => true);
        await flush(tester);

        expect(rig.controller.document!.pane('pa'), isNull);
        expect(identical(_link(rig, 'pb'), b), isTrue);
        _owns(rig, 'pb', 'sb');
        expect(b.draft.bound, isTrue);
        expect(host.storedDrafts['sb'], (text: 'draft of sb', revision: 3));
        expect(
          host.calls
              .skip(calls)
              .where((c) => c.startsWith('agent/') && c.contains('sb')),
          isEmpty,
        );

        rig.controller.selectWorkspace('B');
        await tester.pump();
        expect(key('agent-prompt-pb'), findsOneWidget);
        expect(key('agent-continue-pb'), findsOneWidget);
      });
    }

    uiTest('after host loss and restart a mismatched chat still names its '
        'folder with no composer, draft or Continue', (tester) async {
      final host = _host([tabOf('ta', _chat('pa', 'A', 'sb'))], {'sb': 'B'});
      final rig = await pumpRig(tester, host);
      _readOnly(rig, 'pa', 'sb', 'bravo');

      rig.controller.detach();
      await flush(tester);
      expect(_link(rig, 'pa').statusLabel, 'Stopped or unknown');
      await rig.controller.attach(host);
      await flush(tester);

      _readOnly(rig, 'pa', 'sb', 'bravo');
      _shownReadOnly('pa', 'sb');
      expect(host.draftLoads, isEmpty);
    });

    uiTest('a saved-session answer holds back records past one control '
        'message and names them; 96 chats in a folder with a heavily '
        'escaped path all restore, and the mismatched pane in C gets neither '
        'draft nor Continue', (tester) async {
      final ids = [for (var i = 0; i < 96; i++) 's$i'];
      final host = _host(
        [
          for (final id in ids) tabOf('t-$id', _chat('p-$id', 'A', id)),
          tabOf('tc', _chat('pc', 'C', 'sx')),
        ],
        {for (final id in ids) id: 'A', 'sx': 'A'},
        aPath: '/work/${'"\\\u0001é' * 60}',
      )..agentRecordsPerAnswer = 40;
      final rig = await pumpRig(tester, host);
      for (var i = 0; i < 40 && host.draftLoads.length < 96; i++) {
        await flush(tester);
      }

      expect(host.agentRecordRequests.length, greaterThanOrEqualTo(3));
      expect({for (final r in host.agentRecordRequests) ...r}, {...ids, 'sx'});
      for (final id in ids) {
        _owns(rig, 'p-$id', id);
      }
      _readOnly(rig, 'pc', 'sx', 'alpha');
      expect(host.draftLoads, isNot(contains('sx')));
    });
  });
}
