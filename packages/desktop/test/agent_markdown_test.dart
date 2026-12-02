import 'dart:async';

import 'package:desktop/src/theme/kumiko_theme.dart';
import 'package:desktop/src/agent/agent_controller.dart';
import 'package:desktop/src/agent/agent_markdown.dart';
import 'package:desktop/src/agent/agent_transcript_list.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:host_protocol/host_protocol.dart';
import 'package:material_ui/material_ui.dart';

import 'agent_test.dart' show agentHost;
import 'support/workbench_support.dart';

Future<AgentLink> _launch(Rig rig, WidgetTester tester) async {
  await rig.controller.launchAgent();
  await flush(tester);
  return rig.controller.agents.linkOf(rig.layout.focusedPane!)!;
}

void _text(Rig rig, AgentLink link, String value) => rig.link.agentEvent(
  link.sessionId!,
  AgentEvent.text(AgentEventKind.agentText, value),
);

Future<void> _display(WidgetTester tester) async {
  await tester.pump(const Duration(milliseconds: 16));
  await tester.pump();
}

bool _isBlock(Widget widget) => widget is AgentMarkdownBlock;
Finder _blocks(String pane) =>
    inside('agent-transcript-$pane', find.byWidgetPredicate(_isBlock));
String _label(SelectableText widget) =>
    widget.data ?? widget.textSpan!.toPlainText();

List<List<String>> _blocksIn(WidgetTester tester, String pane) => [
  for (final element in _blocks(pane).evaluate())
    tester
        .widgetList<SelectableText>(
          find.descendant(
            of: find.byElementPredicate(
              (candidate) => identical(candidate, element),
            ),
            matching: find.byType(SelectableText),
          ),
        )
        .map(_label)
        .toList(),
];

List<Widget> _observeBlockBuilds() {
  final builds = <Widget>[];
  final original = debugOnRebuildDirtyWidget;
  debugOnRebuildDirtyWidget = (element, builtOnce) {
    original?.call(element, builtOnce);
    if (_isBlock(element.widget)) builds.add(element.widget);
  };
  addTearDown(() => debugOnRebuildDirtyWidget = original);
  return builds;
}

class _ParseRequest {
  _ParseRequest(this.source);
  final String source;
  final result = Completer<List<AgentMarkdownNode>>();
  void finish() => result.complete(parseAgentMarkdown(source));
}

void main() {
  uiTest(
    'Large retained replies paint in revision order across slices and visibility',
    (tester) async {
      final requests = <_ParseRequest>[];
      final scheduler = AgentMarkdownScheduler((source) {
        final request = _ParseRequest(source);
        requests.add(request);
        return request.result.future;
      });
      final transcript = AgentTranscript();
      void append(String text) =>
          transcript.add(AgentEvent.text(AgentEventKind.agentText, text));
      Future<void> display({bool visible = true}) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: latticeMaterialTheme,
            home: Scaffold(
              body: AgentTranscriptList(
                listKey: const Key('agent-transcript-demo'),
                rows: transcript.entries.toList(),
                literal: (_) => const SizedBox(),
                visible: visible,
                logicalLines: transcript.logicalLines,
                markdownScheduler: scheduler,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      // The unused URL makes the reply cross the worker threshold but is not
      // projected. The second accounting slice is still inside this fence.
      const prefix = '# Stable\n\n[unused]: https://example.invalid/';
      const suffix = '\n\n```dart\nfirst';
      append(
        '$prefix${'a' * (maxAgentTextEventBytes - prefix.length - suffix.length)}$suffix',
      );
      append('\nsecond');
      expect(transcript.entries.length, 2);
      await display();
      expect(requests, hasLength(1));
      expect(_blocks('demo'), findsNothing);
      final sourceRows = tester.widgetList<SelectableText>(
        find.byType(SelectableText),
      );
      expect(
        sourceRows.map((row) {
          final text = _label(row);
          return text.length > 32 ? text.substring(text.length - 32) : text;
        }),
        anyElement(anyOf(endsWith('first'), endsWith('second'))),
      );

      append('\nthird');
      await display();
      append(
        '\nfourth\n```\n\n> Nested **strong** and *emphasis* with `code`.\n',
      );
      await display();
      const nested = '> **Outer *inner* strong**\n>\n> - Nested list\n';
      final delimiters = '${'[(' * 300}literal${')]' * 300}';
      expect(
        parseAgentMarkdown('$nested\n$delimiters').last.children
            .map((node) => node.text)
            .join(),
        delimiters,
      );
      expect(requests, hasLength(1));
      requests.first.finish();
      await tester.pumpAndSettle();
      expect(_blocksIn(tester, 'demo'), [
        ['Stable'],
        ['first\nsecond\n'],
      ]);
      expect(requests, hasLength(2));
      expect(
        requests.last.source,
        endsWith('Nested **strong** and *emphasis* with `code`.\n'),
      );

      await display(visible: false);
      requests.last.finish();
      append('\nLatest while hidden');
      await display(visible: false);
      expect(requests, hasLength(2));
      expect(_blocksIn(tester, 'demo'), [
        ['Stable'],
        ['first\nsecond\n'],
      ]);

      await display();
      expect(requests, hasLength(3));
      expect(requests.last.source, endsWith('Latest while hidden'));
      requests.last.finish();
      await tester.pumpAndSettle();
      expect(_blocksIn(tester, 'demo'), [
        ['Stable'],
        ['first\nsecond\nthird\nfourth\n'],
        ['Nested strong and emphasis with code.'],
        ['Latest while hidden'],
      ]);

      append('\n\nFailure keeps the full retained source');
      await display();
      expect(requests, hasLength(4));
      requests.last.result.completeError(
        const FormatException('injected parser failure'),
      );
      await tester.pumpAndSettle();
      expect(_blocks('demo'), findsNothing);
      final position = tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position;
      position.jumpTo(position.maxScrollExtent);
      await tester.pumpAndSettle();
      expect(
        find.text('Markdown could not be rendered. Showing plain text.'),
        findsOneWidget,
      );
      expect(
        find.textContaining('Failure keeps the full retained source'),
        findsOneWidget,
      );

      append('\n\nRecovered');
      await display();
      requests.last.finish();
      await tester.pumpAndSettle();
      expect(
        find.text('Markdown could not be rendered. Showing plain text.'),
        findsNothing,
      );
    },
  );

  for (final initial in ['  ', '[ref]: https://example.invalid/']) {
    uiTest('An empty Markdown projection can grow past the worker threshold', (
      tester,
    ) async {
      final requests = <_ParseRequest>[];
      final scheduler = AgentMarkdownScheduler((source) {
        final request = _ParseRequest(source);
        requests.add(request);
        return request.result.future;
      });
      final transcript = AgentTranscript();
      void append(String text) =>
          transcript.add(AgentEvent.text(AgentEventKind.agentText, text));
      Future<void> display() async {
        await tester.pumpWidget(
          MaterialApp(
            theme: latticeMaterialTheme,
            home: Scaffold(
              body: AgentTranscriptList(
                listKey: const Key('agent-transcript-demo'),
                rows: transcript.entries.toList(),
                literal: (_) => const SizedBox(),
                visible: true,
                logicalLines: transcript.logicalLines,
                markdownScheduler: scheduler,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      append(initial);
      await display();
      expect(_blocks('demo'), findsNothing);
      append('\n\n[big]: https://example.invalid/${'a' * (60 * 1024)}\n\n');
      append('[larger]: https://example.invalid/${'b' * (6 * 1024)}\n\n');
      append('Now visible');
      await display();
      expect(requests, hasLength(1));
      requests.single.finish();
      await tester.pumpAndSettle();
      expect(_blocksIn(tester, 'demo'), [
        ['Now visible'],
      ]);
    });
  }

  uiTest('Completed streamed CommonMark matches one-pass rendering', (
    tester,
  ) async {
    final rig = await pumpRig(
      tester,
      agentHost(),
      size: const Size(1400, 1700),
    );
    final live = await _launch(rig, tester);
    const parts = [
      '# ATX heading\n\nSetext heading',
      '\n===\n\n> Quoted *emphasis* and **strong**\n\n3. Number three\n4. Number four\n',
      '\n- Tight first\n- Tight second\n\n* Loose first\n\n* Loose second\n\n```dart\nvoid ',
      'main() {}\n```\n\n    indented code\n\n---\n\nInline `code` and [link][ref].  \nA hard break.\nA soft break.\n\n',
      '<https://example.invalid/automatic>\n\n[ref]: https://example.invalid/definition\n',
    ];
    for (final part in parts) {
      _text(rig, live, part);
      await _display(tester);
    }
    rig.link.agentEvent(live.sessionId!, AgentEvent.turn('end_turn'));
    await _display(tester);
    final actual = _blocksIn(tester, live.paneId);
    expect(actual.first, ['ATX heading']);
    expect(actual[1], ['Setext heading']);
    final text = actual.expand((block) => block).join('\n');
    expect(text, contains('Quoted emphasis and strong'));
    expect(text, contains('Tight first'));
    expect(text, contains('Loose second'));
    expect(text, contains('void main() {}'));
    expect(text, contains('indented code'));
    expect(text, contains('Inline code and link.\nA hard break.'));
    expect(text, contains('https://example.invalid/automatic'));
    expect(text, isNot(contains('[ref]')));

    final full = await _launch(rig, tester);
    _text(rig, full, parts.join());
    rig.link.agentEvent(full.sessionId!, AgentEvent.turn('end_turn'));
    await _display(tester);
    expect(actual, _blocksIn(tester, full.paneId));
  });

  uiTest('A late link definition changes only the affected live block', (
    tester,
  ) async {
    final rig = await pumpRig(tester, agentHost());
    final link = await _launch(rig, tester);
    rig.link.agentState(link.sessionId!, AgentState.running, 4);
    _text(rig, link, '# Stable heading\n\n[Read documentation][docs]\n\n');
    await _display(tester);
    expect(_blocksIn(tester, link.paneId), [
      ['Stable heading'],
      ['[Read documentation][docs]'],
    ]);
    final stable = _blocks(link.paneId).evaluate().first.widget;
    final builds = _observeBlockBuilds();
    _text(rig, link, '[docs]: https://example.invalid/docs\n');
    await _display(tester);
    expect(_blocksIn(tester, link.paneId), [
      ['Stable heading'],
      ['Read documentation'],
    ]);
    expect(_blocks(link.paneId).evaluate().first.widget, same(stable));
    expect(builds, hasLength(1));
    expect(link.state, AgentState.running);
  });

  uiTest(
    'Later text revises a provisional block without rebuilding settled blocks',
    (tester) async {
      final rig = await pumpRig(tester, agentHost());
      final link = await _launch(rig, tester);
      _text(rig, link, '> Settled quote\n\nProvisional title');
      await _display(tester);
      expect(_blocksIn(tester, link.paneId), [
        ['Settled quote'],
        ['Provisional title'],
      ]);
      final before = _blocks(link.paneId)
          .evaluate()
          .map((entry) => entry.widget)
          .toList();
      final builds = _observeBlockBuilds();
      _text(rig, link, '\n===========\n\n- first\n- second');
      await _display(tester);
      final after = _blocks(link.paneId)
          .evaluate()
          .map((entry) => entry.widget)
          .toList();
      expect(after[0], same(before[0]));
      expect(after[1], isNot(same(before[1])));
      expect(builds, hasLength(2));
      builds.clear();
      final previousList = after.last;
      _text(rig, link, '\n\n- third'); // The former tight list is now loose.
      await _display(tester);
      expect(
        _blocks(link.paneId).evaluate().last.widget,
        isNot(same(previousList)),
      );
      expect(builds, hasLength(1));
    },
  );

  uiTest('Agent Markdown renders HTML, images and links inertly', (
    tester,
  ) async {
    final rig = await pumpRig(tester, agentHost());
    final link = await _launch(rig, tester);
    _text(
      rig,
      link,
      '<script>alert(1)</script>\n\n'
      'Literal <img src="file:///private.txt">\n\n'
      '![Alt text](https://example.invalid/image.png)\n\n'
      '[Danger](javascript:alert%281%29) and [File](file:///private.txt)\n\n'
      'https://example.invalid/bare and ~~not strike~~',
    );
    await _display(tester);
    final transcript = 'agent-transcript-${link.paneId}';
    final widgets = tester.widgetList<SelectableText>(
      inside(transcript, find.byType(SelectableText)),
    );
    final labels = widgets.map(_label).join('\n');
    expect(labels, contains('<script>alert(1)</script>'));
    expect(labels, contains('<img src="file:///private.txt">'));
    expect(labels, contains('Alt text'));
    expect(labels, contains('Danger and File'));
    expect(labels, contains('~~not strike~~'));
    expect(labels, isNot(contains('example.invalid/image.png')));
    expect(inside(transcript, find.byType(Image)), findsNothing);
    expect(inside(transcript, find.byType(InkWell)), findsNothing);
    for (final item in widgets) {
      item.textSpan?.visitChildren((span) {
        expect((span as TextSpan).recognizer, isNull);
        return true;
      });
    }
  });
}
