import 'dart:async';

import 'package:desktop/src/agent/agent_controller.dart';
import 'package:desktop/src/agent/agent_pane_view.dart';
import 'package:domain/domain.dart';
import 'package:flutter/gestures.dart' show PointerScrollEvent;
import 'package:flutter_test/flutter_test.dart';
import 'package:host_protocol/host_protocol.dart';
import 'package:material_ui/material_ui.dart';

import 'agent_test.dart' show agentCapabilities;
import 'support/fake_host.dart';
import 'support/workbench_support.dart';

class _BatchTimer implements Timer {
  _BatchTimer(this._callback);
  void Function()? _callback;
  @override
  bool get isActive => _callback != null;
  @override
  int get tick => 0;
  @override
  void cancel() => _callback = null;
  void fire() {
    final callback = _callback;
    cancel();
    callback?.call();
  }
}

class _BatchClock {
  final _pending = <_BatchTimer>[];
  Timer start(Duration delay, void Function() fire) {
    expect(delay, const Duration(milliseconds: 16));
    final timer = _BatchTimer(fire);
    _pending.add(timer);
    return timer;
  }

  void fire() {
    final pending = _pending.toList();
    _pending.clear();
    for (final timer in pending) {
      timer.fire();
    }
  }
}

Future<(Rig, List<AgentLink>, _BatchClock)> _open(
  WidgetTester tester,
  int count, {
  bool streamOrder = true,
}) async {
  final host = linkWith(
    docOf([], selected: 'A'),
    records: [workspaceRecord('A')],
    hello: helloResult(
      capabilities: {
        ...agentCapabilities,
        if (streamOrder) Capability.agentStreamOrder,
      },
    ),
  );
  final clock = _BatchClock();
  final rig = await pumpRig(tester, host, startAgentBatchTimer: clock.start);
  final chats = <AgentLink>[];
  for (var i = 0; i < count; i++) {
    await rig.controller.launchAgent();
    await flush(tester);
    chats.add(rig.controller.agents.linkOf(rig.layout.focusedPane!)!);
  }
  if (count == 3) {
    rig.controller.activateTab(rig.layout.tabOf(chats[0].paneId)!.id);
    rig.controller.moveTabIntoSplit(
      rig.layout.tabOf(chats[1].paneId)!.id,
      SplitDirection.horizontal,
    );
    await flush(tester);
  }
  return (rig, chats, clock);
}

void _text(Rig rig, AgentLink link, String text) => rig.link.agentEvent(
  link.sessionId!,
  AgentEvent.text(AgentEventKind.agentText, text),
);

Future<void> _releaseBatch(WidgetTester tester, _BatchClock clock) {
  clock.fire();
  return tester.pump();
}

Map<String, int> _builds() {
  final counts = <String, int>{};
  final previous = debugOnRebuildDirtyWidget;
  debugOnRebuildDirtyWidget = (element, builtOnce) {
    previous?.call(element, builtOnce);
    final widget = element.widget;
    final key = widget.key;
    final type = widget.runtimeType.toString();
    final label = switch (widget) {
      ListView()
          when key is ValueKey<String> &&
              key.value.startsWith('agent-transcript-') =>
        key.value.substring('agent-transcript-'.length),
      _ when type == '_Sidebar' || type == '_TabStrip' => type,
      // The sidebar's agent status controls, open and collapsed.
      _
          when key is ValueKey<String> &&
              (key.value.startsWith('ws-status-watch-') ||
                  key.value == 'expand-approval-watch') =>
        key.value,
      _ => null,
    };
    if (label != null) {
      counts.update(label, (count) => count + 1, ifAbsent: () => 1);
    }
  };
  addTearDown(() => debugOnRebuildDirtyWidget = previous);
  return counts;
}

AgentPermissionRequestedParams _request(
  AgentLink link,
  String id,
  Object? position,
) => AgentPermissionRequestedParams.fromJson({
  'sessionId': link.sessionId,
  'requestId': id,
  'title': 'Approval $id',
  'options': [
    {'optionId': 'yes', 'name': 'Allow', 'kind': 'allow_once'},
  ],
  'afterEventCount': position,
});

void _resolve(Rig rig, AgentLink link, String id) =>
    rig.link.agentResolvedSource.add(
      AgentPermissionResolvedParams(
        sessionId: link.sessionId!,
        requestId: id,
        outcome: AgentPermissionOutcome.selected,
        optionId: 'yes',
      ),
    );

List<Object?> _history(AgentLink link) => [
  for (final entry in link.transcript.entries)
    if (entry.kind != AgentEventKind.settings)
      entry.permission?.request.requestId ??
          (entry.kind == AgentEventKind.agentText ? entry.text : entry.kind),
];

Finder _scrollOf(AgentLink link) => key('agent-transcript-${link.paneId}');

ScrollPosition _position(WidgetTester tester, AgentLink link) => tester
    .state<ScrollableState>(
      find
          .descendant(of: _scrollOf(link), matching: find.byType(Scrollable))
          .first,
    )
    .position;

Future<void> _wheel(WidgetTester tester, AgentLink link, double delta) async {
  await tester.sendEventToBinding(
    PointerScrollEvent(
      position: tester.getCenter(_scrollOf(link)),
      scrollDelta: Offset(0, delta),
    ),
  );
  await tester.pumpAndSettle();
}

String _paragraphs(String prefix, int count) =>
    [for (var i = 0; i < count; i++) '$prefix $i\n\n'].join();

void main() {
  uiTest('Jump follows new output, restores focus and clears the line count', (
    tester,
  ) async {
    final (rig, [link], clock) = await _open(tester, 1);
    _text(rig, link, _paragraphs('Early', 80));
    await _releaseBatch(tester, clock);
    await tester.pumpAndSettle();
    final position = _position(tester, link);
    expect(position.extentAfter, 0);
    await _wheel(tester, link, -600);
    expect(find.text('Jump to latest'), findsOneWidget);
    expect(find.textContaining(RegExp(r'\d+ new')), findsNothing);
    final reader = position.pixels;
    _text(rig, link, 'Partial');
    await _releaseBatch(tester, clock);
    await tester.pumpAndSettle();
    expect(position.pixels, reader);
    expect(find.textContaining(RegExp(r'\d+ new')), findsNothing);
    _text(rig, link, '\n\nLater\nnext\n');
    rig.link.agentEvent(link.sessionId!, AgentEvent.notice('Does not count'));
    await _releaseBatch(tester, clock);
    await tester.pumpAndSettle();
    expect(position.pixels, reader);
    expect(find.text('4 new'), findsOneWidget);
    await tester.tap(find.text('Jump to latest'));
    await tester.pumpAndSettle();
    expect(position.extentAfter, 0);
    expect(find.text('Jump to latest'), findsNothing);
    expect(
      FocusManager.instance.primaryFocus?.debugLabel,
      'agent-transcript-${link.paneId}',
    );
    _text(rig, link, _paragraphs('Latest', 20));
    await _releaseBatch(tester, clock);
    await tester.pumpAndSettle();
    expect(position.extentAfter, 0);
    expect(find.text('Latest 19', findRichText: true), findsOneWidget);
  });

  uiTest('Manual return to bottom resumes following', (tester) async {
    final (rig, [link], clock) = await _open(tester, 1);
    _text(rig, link, _paragraphs('Early', 80));
    await _releaseBatch(tester, clock);
    await tester.pumpAndSettle();
    await _wheel(tester, link, -500);
    _text(rig, link, '\nA new line\n');
    await _releaseBatch(tester, clock);
    await tester.pumpAndSettle();
    expect(find.text('2 new'), findsOneWidget);
    await _wheel(tester, link, 100000);
    expect(_position(tester, link).extentAfter, 0);
    expect(find.text('Jump to latest'), findsNothing);
    _text(rig, link, _paragraphs('After manual return', 20));
    await _releaseBatch(tester, clock);
    await tester.pumpAndSettle();
    expect(_position(tester, link).extentAfter, 0);
    expect(
      find.text('After manual return 19', findRichText: true),
      findsOneWidget,
    );
  });

  uiTest(
    'A hidden reader keeps the retained anchor and counts only newly arrived lines',
    (tester) async {
      final (rig, [link, _, hidden], clock) = await _open(tester, 3);
      final id = link.sessionId!;
      for (var i = 0; i < 80; i++) {
        rig.link.agentEvent(id, AgentEvent.notice('Retained entry $i'));
      }
      await tester.pumpAndSettle();
      await _wheel(tester, link, -500);
      expect(find.text('Jump to latest'), findsOneWidget);
      final viewport = tester.getRect(_scrollOf(link));
      // Each notice is a folded line reading "Notice  Retained entry <i>".
      final visible = find.byWidgetPredicate(
        (widget) =>
            widget is Text &&
            (widget.textSpan?.toPlainText().startsWith(
                  'Notice  Retained entry ',
                ) ??
                false),
      );
      final label = tester
          .widgetList<Text>(visible)
          .firstWhere((text) {
            final rect = tester.getRect(find.byWidget(text));
            return viewport.top <= rect.top && rect.bottom < viewport.bottom;
          })
          .textSpan!
          .toPlainText();
      double offset() =>
          tester.getTopLeft(find.text(label, findRichText: true)).dy -
          tester.getTopLeft(_scrollOf(link)).dy;
      final before = offset();

      rig.controller.activateTab(rig.layout.tabOf(hidden.paneId)!.id);
      await tester.pumpAndSettle();
      for (var i = 0; i < 3; i++) {
        link.transcript.dropOldest();
      }
      _text(rig, link, 'New\nlines\n');
      await _releaseBatch(tester, clock);
      tester.view.physicalSize = const Size(1100, 780);
      await tester.pumpAndSettle();
      rig.controller.activateTab(rig.layout.tabOf(link.paneId)!.id);
      await tester.pumpAndSettle();
      expect(find.text('Jump to latest'), findsOneWidget);
      expect(find.text('2 new'), findsOneWidget);
      expect(offset(), closeTo(before, 1));
      expect(find.text('Earlier messages hidden (3 entries)'), findsOneWidget);
    },
  );

  uiTest('Interleaved deltas build only the owning visible chat', (
    tester,
  ) async {
    final (rig, [left, right, hidden], clock) = await _open(tester, 3);
    final builds = _builds();
    _text(rig, left, 'first ');
    _text(rig, hidden, 'hidden ');
    _text(rig, left, 'response');
    await _releaseBatch(tester, clock);
    expect(builds, {left.paneId: 1});
    expect(_history(left), ['first response']);
    builds.clear();
    _text(rig, right, 'second ');
    _text(rig, hidden, 'reply');
    _text(rig, right, 'response');
    await _releaseBatch(tester, clock);
    expect(builds, {right.paneId: 1});
    expect(_history(right), ['second response']);
    expect(_history(hidden), ['hidden reply']);
  });

  uiTest('Hidden chat drains and reveals the current transcript once', (
    tester,
  ) async {
    final (rig, [_, _, hidden], clock) = await _open(tester, 3);
    final builds = _builds();
    _text(rig, hidden, 'background ');
    await _releaseBatch(tester, clock);
    _text(rig, hidden, 'reply');
    rig.link.agentEvent(hidden.sessionId!, AgentEvent.turn('end_turn'));
    await _releaseBatch(tester, clock);
    expect(builds, isEmpty);
    expect(_history(hidden), ['background reply', AgentEventKind.turn]);
    rig.controller.activateTab(rig.layout.tabOf(hidden.paneId)!.id);
    await tester.pump();
    expect(builds[hidden.paneId], 1);
    expect(find.text('background reply', findRichText: true), findsOneWidget);
    expect(rig.link.agentStarts, hasLength(3));
  });

  uiTest('Sidebar status, open or collapsed, changes on control but ignores '
      'text batches', (tester) async {
    final (rig, [link], clock) = await _open(tester, 1);
    expect(key('ws-status-watch-A'), findsOneWidget);
    final builds = _builds();
    _text(rig, link, 'working');
    await _releaseBatch(tester, clock);
    expect(builds, {link.paneId: 1});
    builds.clear();
    rig.link.agentState(link.sessionId!, AgentState.waitingApproval, 3);
    await tester.pump();
    expect(builds['ws-status-watch-A'], 1);

    rig.controller.setSidebarCollapsed(true);
    await tester.pumpAndSettle();
    expect(key('expand-approval'), findsOneWidget);
    builds.clear();
    _text(rig, link, ' while collapsed');
    await _releaseBatch(tester, clock);
    expect(builds, {link.paneId: 1});
    rig.link.agentState(link.sessionId!, AgentState.running, 4);
    await tester.pump();
    expect(builds['expand-approval-watch'], 1);
    expect(key('expand-approval'), findsNothing);
  });

  uiTest('Tab status changes on control but ignores text batches', (
    tester,
  ) async {
    final (rig, [link], clock) = await _open(tester, 1);
    final builds = _builds();
    _text(rig, link, 'working');
    await _releaseBatch(tester, clock);
    expect(builds, {link.paneId: 1});
    builds.clear();
    rig.link.agentState(link.sessionId!, AgentState.waitingApproval, 3);
    await tester.pump();
    final chip = tester.widget<AgentStatusChip>(
      key('tab-agent-status-${rig.layout.activeTab}'),
    );
    expect(chip.label, 'Waiting for approval');
    expect(builds['_TabStrip'], 1);
    builds.clear();
    _text(rig, link, ' after status');
    await _releaseBatch(tester, clock);
    expect(builds, {link.paneId: 1});
  });

  uiTest('Desktop batches split at tool, permission and turn boundaries', (
    tester,
  ) async {
    final (rig, [link], clock) = await _open(tester, 1);
    final builds = _builds();
    for (final delta in ['a', 'b', 'c']) {
      _text(rig, link, delta);
      await tester.pump();
    }
    expect(_history(link), isEmpty);
    expect(builds, isEmpty);
    rig.link.agentEvent(
      link.sessionId!,
      AgentEvent.tool(toolCallId: 'tool', title: 'Read'),
    );
    expect(_history(link), ['abc', AgentEventKind.tool]);
    _text(rig, link, 'd');
    _text(rig, link, 'e');
    rig.link.agentRequestSource.add(_request(link, 'r', 7));
    expect(_history(link), ['abc', AgentEventKind.tool, 'de', 'r']);
    _text(rig, link, 'f');
    _text(rig, link, 'g');
    rig.link.agentEvent(link.sessionId!, AgentEvent.turn('end_turn'));
    expect(_history(link), [
      'abc',
      AgentEventKind.tool,
      'de',
      'r',
      'fg',
      AgentEventKind.turn,
    ]);
    await _releaseBatch(tester, clock);
    // The permission request is a status change: A's status shows it once.
    expect(builds, {link.paneId: 1, 'ws-status-watch-A': 1});
  });

  uiTest('Live permission precedes data delivery without reordering history', (
    tester,
  ) async {
    final (rig, [link], clock) = await _open(tester, 1);
    rig.link.agentRequestSource.add(_request(link, 'r', 3));
    rig.link.agentRequestSource.add(_request(link, 'second', 3));
    await tester.pump();
    expect(_history(link), isEmpty);
    final answer = key('agent-option-${link.paneId}-r-yes');
    expect(tester.widget<OutlinedButton>(answer).onPressed, isNotNull);
    await tester.tap(answer);
    expect(rig.link.agentReplies.single.requestId, 'r');
    _resolve(rig, link, 'r');
    rig.link.agentTurnSource.add(
      AgentTurnEndedParams(sessionId: link.sessionId!),
    );
    _text(rig, link, 'before ');
    _text(rig, link, 'approval');
    _text(rig, link, 'after ');
    _text(rig, link, 'approval');
    rig.link.agentEvent(link.sessionId!, AgentEvent.turn('end_turn'));
    await _releaseBatch(tester, clock);
    expect(_history(link), [
      'before approval',
      'r',
      'second',
      'after approval',
      AgentEventKind.turn,
    ]);
    expect(link.permissions.map((p) => p.resolution?.requestId), ['r', null]);
    expect(answer, findsOneWidget);
  });

  uiTest(
    'Bad permission placement reports an error without disabling control',
    (tester) async {
      final (rig, [link], _) = await _open(tester, 1);
      rig.link.agentRequestSource.add(_request(link, 'ahead', 9));
      await tester.pump();
      await tester.tap(key('agent-option-${link.paneId}-ahead-yes'));
      _resolve(rig, link, 'ahead');
      for (final (id, position) in [
        ('behind', 1),
        ('bad', 'not-an-int'),
        ('absent', null),
      ]) {
        rig.link.agentRequestSource.add(_request(link, id, position));
        await tester.pump();
        final option = key('agent-option-${link.paneId}-$id-yes');
        expect(tester.widget<OutlinedButton>(option).onPressed, isNotNull);
        await tester.tap(option);
        _resolve(rig, link, id);
      }
      await tester.pump();
      expect(
        find.textContaining('Transcript order', findRichText: true),
        findsOneWidget,
      );
      _text(rig, link, 'while still live');
      rig.link.agentRequestSource.add(_request(link, 'valid', 2));
      await tester.pump();
      // The roomier transcript puts the last card below the fold, past the
      // rows the list has built.
      await tester.scrollUntilVisible(
        key('agent-option-${link.paneId}-valid-yes'),
        200,
        scrollable: find
            .descendant(of: _scrollOf(link), matching: find.byType(Scrollable))
            .first,
      );
      await tester.pump();
      await tester.tap(key('agent-option-${link.paneId}-valid-yes'));
      _resolve(rig, link, 'valid');
      expect(rig.link.agentReplies.map((r) => r.requestId), [
        'ahead',
        'behind',
        'bad',
        'absent',
        'valid',
      ]);
      expect(_history(link), [
        'ahead',
        'behind',
        'bad',
        'absent',
        'while still live',
        'valid',
      ]);
      expect(link.permissions.where((p) => p.resolution != null), hasLength(5));
    },
  );
  uiTest(
    'An impossible position reported by the exit settles after drained text',
    (tester) async {
      final (rig, [link], clock) = await _open(tester, 1);
      rig.link.agentRequestSource.add(_request(link, 'ahead', 9));
      expect(_history(link), isEmpty);
      rig.link.agentExitSource.add(
        AgentExitedParams(
          sessionId: link.sessionId!,
          reason: AgentExitReason.failed,
          eventCount: 2,
        ),
      );
      _text(rig, link, 'drained');
      await _releaseBatch(tester, clock);
      expect(rig.link.agentReleases, [link.sessionId]);
      expect(_history(link), ['drained', 'ahead']);
      expect(link.transcriptOrderError, isNotNull);
    },
  );
  uiTest(
    'Host loss retains answered approval and received text before rebind',
    (tester) async {
      final (rig, [link], clock) = await _open(tester, 1);
      final id = link.sessionId!;
      rig.link.agentRequestSource.add(_request(link, 'answered', 10));
      _resolve(rig, link, 'answered');
      _text(rig, link, 'received before loss');
      final oldChannel = rig.link.agentChannels[id]!;
      final controller = rig.controller.agents;
      controller.detach();
      oldChannel.add(
        AgentEvent.text(AgentEventKind.agentText, 'stale wire data'),
      );
      await _releaseBatch(tester, clock);
      expect(_history(link), ['received before loss', 'answered']);
      expect(link.permissions.single.resolution?.requestId, 'answered');

      rig.link.agentRecordMap[id] = const AgentRecord(
        known: true,
        workspaceAvailable: true,
        workspace: 'A',
      );
      controller.attach(rig.link);
      await controller.restore();
      await controller.continueSession(link.paneId);
      await flush(tester);
      rig.link.agentRequestSource.add(_request(link, 'new attachment', 1));
      expect(_history(link), ['new attachment']);
      expect(link.transcriptOrderError, isNull);
    },
  );
  for (final streamOrder in [true, false]) {
    uiTest(
      'Permission ends Markdown context on negotiated and older peers ($streamOrder)',
      (tester) async {
        final (rig, [link], clock) = await _open(
          tester,
          1,
          streamOrder: streamOrder,
        );
        if (streamOrder) {
          rig.link.agentRequestSource.add(_request(link, 'r', 3));
        }
        _text(rig, link, 'Before ');
        _text(rig, link, '[reference][docs]\n\n');
        if (!streamOrder) {
          rig.link.agentRequestSource.add(_request(link, 'r', null));
        }
        _text(
          rig,
          link,
          '[docs]: https://example.invalid/docs\n\nAfter **bold**',
        );
        rig.link.agentEvent(link.sessionId!, AgentEvent.turn('end_turn'));
        await _releaseBatch(tester, clock);
        await tester.pump();
        expect(
          find.text('Before [reference][docs]', findRichText: true),
          findsOneWidget,
        );
        expect(find.text('After bold', findRichText: true), findsOneWidget);
        expect(
          find.textContaining(
            'https://example.invalid/docs',
            findRichText: true,
          ),
          findsNothing,
        );
      },
    );
  }
}
