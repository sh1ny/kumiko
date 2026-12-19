import 'dart:convert';

import 'package:desktop/src/agent/agent_controller.dart';
import 'package:domain/domain.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:host_protocol/host_protocol.dart';

import 'agent_test.dart' show agentHost, agents, controllerRig;
import 'support/workbench_support.dart';

AgentEvent tool(String id) =>
    AgentEvent.tool(toolCallId: id, title: id, category: AgentToolCategory.run);

AgentTranscript transcriptOf(int tools, AgentFoldState folds) {
  final model = AgentTranscript();
  folds.watch(model);
  for (var i = 0; i < tools; i++) {
    model.add(tool('t$i'));
  }
  return model;
}

void main() {
  test("eviction drops an open item's state only", () {
    final folds = AgentFoldState();
    final model = transcriptOf(3, folds);
    final [first, second, third] = model.entries.toList();
    folds
      ..toggle(first)
      ..toggle(third);
    model.dropOldest();
    expect(folds.toggled, 1);
    expect(folds.isOpen(second), isFalse);
    expect(folds.isOpen(third), isTrue);
    expect(folds.isOpen(first), isFalse, reason: 'its state was dropped');
    expect(model.entries, [second, third]);
  });

  test('toggle-all counts offscreen folded items', () {
    final folds = AgentFoldState();
    final model = transcriptOf(4, folds);
    final entries = model.entries.toList();
    // Every visible item is open; the first, scrolled out of view, is not.
    for (final entry in entries.skip(1)) {
      folds.toggle(entry);
    }
    folds.toggleAll(model.entries);
    expect(entries.map(folds.isOpen), everyElement(isTrue));
    folds.toggleAll(model.entries);
    expect(entries.map(folds.isOpen), everyElement(isFalse));
  });

  test('new items take the last toggle-all state', () {
    final folds = AgentFoldState();
    final model = transcriptOf(2, folds)
      ..add(AgentEvent.text(AgentEventKind.thought, 'thinking'));
    folds.toggleAll(model.entries);
    expect(model.entries.map(folds.isOpen), everyElement(isTrue));
    model.add(tool('later'));
    expect(folds.isOpen(model.entries.last), isTrue);
  });

  test('history load resets toggle-all to folded', () {
    final folds = AgentFoldState();
    final model = transcriptOf(2, folds);
    folds.toggleAll(model.entries);
    expect(folds.allOpen, isTrue);
    model.clear();
    expect(folds.allOpen, isFalse);
    model
      ..add(AgentEvent.replay(AgentReplayPhase.start))
      ..add(tool('loaded'))
      ..add(AgentEvent.replay(AgentReplayPhase.end));
    expect(folds.isOpen(model.entries.firstWhere((e) => e.foldable)), isFalse);

    folds.toggleAll(model.entries);
    model.add(AgentEvent.replay(AgentReplayPhase.start));
    expect(folds.allOpen, isFalse);
    expect(folds.toggled, 0);
  });

  testWidgets(
    'saved layout holds no fold state and reloaded items start folded',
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
      ], selected: 'A');
      Future<(AgentLink, Rig)> reload(LayoutDocument layout) async {
        final host = agentHost(layout: layout);
        host.agentRecordMap['saved'] = const AgentRecord(
          known: true,
          workspaceAvailable: true,
          workspace: 'A',
        );
        final rig = await controllerRig(tester, host);
        await agents(rig).continueSession('p1');
        for (final event in [
          AgentEvent.replay(AgentReplayPhase.start),
          tool('loaded'),
          AgentEvent.text(AgentEventKind.thought, 'thinking'),
          AgentEvent.replay(AgentReplayPhase.end),
        ]) {
          host.agentEvent('saved', event);
        }
        await tester.pump();
        return (agents(rig).linkOf('p1')!, rig);
      }

      final (first, rig) = await reload(layout);
      final foldable = first.transcript.entries.where((e) => e.foldable);
      expect(foldable, hasLength(2));
      first.folds.toggleAll(first.transcript.entries);
      expect(foldable.map(first.folds.isOpen), everyElement(isTrue));
      final saved = rig.layout;
      expect(saved.pane('p1')!.state.keys.toSet(), {
        'sessionId',
        'runtimeName',
      });
      final json = jsonEncode(layoutToJson(saved));
      expect(json, isNot(contains('fold')));
      expect(json, isNot(contains('allOpen')));

      final (again, _) = await reload(saved);
      expect(again.transcript.entries.where((e) => e.foldable), hasLength(2));
      expect(
        again.transcript.entries
            .where((e) => e.foldable)
            .map(again.folds.isOpen),
        everyElement(isFalse),
      );
    },
  );
}
