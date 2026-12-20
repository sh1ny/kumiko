import 'package:desktop/src/agent/agent_controller.dart';
import 'package:desktop/src/agent/agent_transcript_blocks.dart';
import 'package:desktop/src/agent/agent_transcript_list.dart';
import 'package:desktop/src/agent/agent_markdown.dart';
import 'package:desktop/src/agent/agent_pane_view.dart';
import 'package:desktop/src/layout_geometry.dart';
import 'package:desktop/src/theme/kumiko_theme.dart';
import 'package:domain/domain.dart' show SplitDirection;
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:host_protocol/host_protocol.dart';
import 'package:material_ui/material_ui.dart';

import 'agent_test.dart'
    show agentCapabilities, agentHost, agents, chat, session, start;
import 'codex_agent_test.dart' show nativeChat, nativeHost;
import 'support/fake_host.dart';
import 'support/workbench_support.dart';

/// One chat inside the real workbench shell.
final class Chat {
  Chat(this.rig, this.tester) : id = session(rig), pane = chat(rig).id;
  final Rig rig;
  final WidgetTester tester;
  final String id;
  final String pane;

  AgentLink get link => agents(rig).linkOf(pane)!;
  FakeHostLink get host => rig.link;

  Future<void> emit(Iterable<AgentEvent> events) async {
    for (final event in events) {
      host.agentEvent(id, event);
    }
    await flush(tester);
  }

  AgentTranscriptEntry tool(String toolCallId) => link.transcript.entries
      .singleWhere((e) => e.fields['toolCallId'] == toolCallId);

  Finder block(String toolCallId) => find.byWidgetPredicate(
    (w) => w is AgentToolBlock && w.entry.fields['toolCallId'] == toolCallId,
  );

  Finder header(AgentTranscriptEntry entry) =>
      find.byKey(AgentFoldHeaderKey(entry));

  /// The header line's text: verb, subject and summary.
  String headerText(String toolCallId) => [
    for (final text in tester.widgetList<Text>(
      find.descendant(
        of: header(tool(toolCallId)),
        matching: find.byType(Text),
      ),
    ))
      text.data ?? text.textSpan!.toPlainText(),
  ].join();

  Finder inBlock(String toolCallId, String text) => find.descendant(
    of: block(toolCallId),
    matching: find.text(text, findRichText: true),
  );

  Finder openText(String toolCallId, String text) => find.descendant(
    of: block(toolCallId),
    matching: find.textContaining(text, findRichText: true),
  );

  /// The input rows an open item shows, as name and value.
  List<(String, String)> inputRows(String toolCallId) => [
    for (final row in tester.widgetList<AgentToolInputRow>(
      find.descendant(
        of: block(toolCallId),
        matching: find.byType(AgentToolInputRow),
      ),
    ))
      (row.name, row.value),
  ];

  /// The surface segment an item sits on.
  Finder segment(String toolCallId) => find.ancestor(
    of: block(toolCallId),
    matching: find.byType(AgentStackSegment),
  );

  /// The header's details line, as text and whether it warns.
  List<(String, bool)> details() => [
    for (final item in tester.widgetList<AgentDetailItem>(
      find.descendant(
        of: find.byKey(Key('agent-details-$pane')),
        matching: find.byType(AgentDetailItem),
      ),
    ))
      (item.text, item.warning),
  ];

  Finder mark(String toolCallId, String state) => find.descendant(
    of: block(toolCallId),
    matching: find.byKey(agentToolMarkKey(state)),
  );

  ScrollPosition get position => tester
      .state<ScrollableState>(
        find
            .descendant(
              of: find.byKey(Key('agent-transcript-$pane')),
              matching: find.byType(Scrollable),
            )
            .first,
      )
      .position;

  double get viewportTop => tester
      .getTopLeft(
        find
            .descendant(
              of: find.byKey(Key('agent-transcript-$pane')),
              matching: find.byType(Scrollable),
            )
            .first,
      )
      .dy;

  Future<void> ctrlO() async {
    final modifier = defaultTargetPlatform == TargetPlatform.macOS
        ? LogicalKeyboardKey.metaLeft
        : LogicalKeyboardKey.controlLeft;
    await tester.sendKeyDownEvent(modifier);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyO);
    await tester.sendKeyUpEvent(modifier);
    await tester.pump();
    await tester.pump();
  }

  /// Scrolls up by a user drag, so the list stops following the tail.
  Future<void> scrollUp(double by) async {
    await tester.drag(find.byKey(Key('agent-transcript-$pane')), Offset(0, by));
    await tester.pump();
    await tester.pump();
  }
}

Future<Chat> openChat(
  WidgetTester tester, {
  Size size = const Size(1400, 900),
}) async {
  final rig = await pumpRig(tester, agentHost(), size: size);
  await start(rig, tester);
  return Chat(rig, tester);
}

/// A chat in a pane of [runtimeKind] (`claude-code`, `codex` or `omp`),
/// launched the way the workbench launches that runtime.
Future<Chat> runtimeChat(WidgetTester tester, String runtimeKind) async {
  final Rig rig;
  switch (runtimeKind) {
    case 'claude-code':
      return openChat(tester);
    case 'codex':
      rig = await nativeChat(tester, nativeHost());
    case 'omp':
      rig = await pumpRig(tester, _ompHost());
      await tester.tap(find.byKey(const Key('add-tab')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('launch-omp')));
      await flush(tester);
    default:
      throw ArgumentError.value(runtimeKind, 'runtimeKind');
  }
  return Chat(rig, tester);
}

String lines(int count, [String prefix = 'line']) =>
    [for (var i = 0; i < count; i++) '$prefix $i'].join('\n');

List<Json> text(String text) => [
  {'type': 'text', 'text': text},
];

AgentEvent run(
  String id, {
  String subject = 'mise run test:fast',
  String title = 'Bash',
  AgentToolState? state = AgentToolState.succeeded,
  String? output,
  int? exitCode,
  bool update = false,
  String? status,
  AgentToolCategory category = AgentToolCategory.run,
}) => AgentEvent.tool(
  toolCallId: id,
  title: update ? null : title,
  update: update,
  status: status,
  category: update ? null : category,
  subject: update ? null : subject,
  state: state,
  exitCode: exitCode,
  content: output == null ? null : text(output),
);

/// The style the first text under [within] is laid out with, defaults
/// included.
TextStyle resolvedStyle(WidgetTester tester, Finder within) {
  final editable = find.descendant(
    of: within,
    matching: find.byType(EditableText),
  );
  if (editable.evaluate().isNotEmpty) {
    return tester.widget<EditableText>(editable.first).style;
  }
  return tester
      .widget<RichText>(
        find.descendant(of: within, matching: find.byType(RichText)).first,
      )
      .text
      .style!;
}

/// The background every character of [text] shows in the one widget
/// [finder] finds, or null when it shows none. A span's background holds for
/// its children unless they set their own, so the colour is read per
/// character whatever the span boundaries. [text] must occur once in the
/// widget's text, and its characters must share one background; without
/// [text] the whole text is read.
Color? background(WidgetTester tester, Finder finder, [String? text]) {
  final widget = tester.widget(finder);
  final InlineSpan root = widget is RichText
      ? widget.text
      : tester
            .widget<SelectableText>(
              find.ancestor(of: finder, matching: find.byType(SelectableText)),
            )
            .textSpan!;
  final plain = StringBuffer();
  final colours = <Color?>[];
  void walk(InlineSpan span, Color? inherited) {
    if (span is TextSpan) {
      final colour = span.style?.backgroundColor ?? inherited;
      final own = span.text ?? '';
      plain.write(own);
      colours.addAll(List.filled(own.length, colour));
      for (final child in span.children ?? const <InlineSpan>[]) {
        walk(child, colour);
      }
    } else {
      // A placeholder is one character of the plain text.
      plain.write('\uFFFC');
      colours.add(null);
    }
  }

  walk(root, null);
  final whole = plain.toString();
  final wanted = text ?? whole;
  final at = whole.indexOf(wanted);
  expect(at, isNot(-1), reason: '"$wanted" is not in "$whole"');
  expect(
    whole.indexOf(wanted, at + 1),
    -1,
    reason: '"$wanted" occurs more than once in "$whole"',
  );
  final shown = colours.sublist(at, at + wanted.length).toSet();
  expect(
    shown,
    hasLength(lessThanOrEqualTo(1)),
    reason: '"$wanted" has more than one background: $shown',
  );
  return shown.isEmpty ? null : shown.single;
}

void main() {
  group('shared structure', () {
    uiTest(
      'Edit call progresses from running to success with its diff preview',
      (tester) async {
        final c = await openChat(tester);
        await c.emit([
          AgentEvent.tool(
            toolCallId: 'edit',
            title: 'Edit lib/a.dart',
            status: 'pending',
            category: AgentToolCategory.edit,
            subject: 'lib/a.dart',
            state: AgentToolState.running,
          ),
          AgentEvent.tool(
            toolCallId: 'edit',
            update: true,
            status: 'in_progress',
          ),
        ]);
        expect(c.mark('edit', 'running'), findsOneWidget);
        expect(c.headerText('edit'), startsWith('Edit lib/a.dart'));
        await c.emit([
          AgentEvent.tool(
            toolCallId: 'edit',
            update: true,
            status: 'completed',
            state: AgentToolState.succeeded,
            content: [
              {
                'type': 'diff',
                'path': 'lib/a.dart',
                'oldText': 'old line',
                'newText': 'new line',
              },
            ],
            linesAdded: 1,
            linesRemoved: 1,
            diffFormat: AgentDiffFormat.texts,
          ),
        ]);
        expect(c.block('edit'), findsOneWidget);
        expect(c.mark('edit', 'succeeded'), findsOneWidget);
        expect(c.mark('edit', 'running'), findsNothing);
        expect(c.headerText('edit'), 'Edit lib/a.dart  +1 −1');
        expect(c.inBlock('edit', 'new line'), findsOneWidget);
      },
    );

    uiTest('a folded pure deletion shows its removed lines', (tester) async {
      final c = await openChat(tester);
      await c.emit([
        AgentEvent.tool(
          toolCallId: 'edit',
          title: 'Edit',
          category: AgentToolCategory.edit,
          subject: 'lib/a.dart',
          state: AgentToolState.succeeded,
          content: [
            {
              'type': 'diff',
              'path': 'lib/a.dart',
              'oldText': 'gone one\ngone two',
              'newText': '',
            },
          ],
          linesRemoved: 2,
          diffFormat: AgentDiffFormat.texts,
        ),
      ]);
      expect(c.headerText('edit'), 'Edit lib/a.dart  −2');
      for (final line in ['gone one', 'gone two']) {
        final shown = c.inBlock('edit', line);
        expect(shown, findsOneWidget);
        Color? background;
        tester.widget<RichText>(shown).text.visitChildren((span) {
          background ??= span.style?.backgroundColor;
          return true;
        });
        expect(
          background,
          KumikoTheme.of(tester.element(shown)).diff.removal.background,
        );
      }
    });

    uiTest('an open texts diff keeps its changed lines coloured', (
      tester,
    ) async {
      final c = await openChat(tester);
      await c.emit([
        AgentEvent.tool(
          toolCallId: 'edit',
          title: 'Edit',
          category: AgentToolCategory.edit,
          subject: 'lib/a.dart',
          state: AgentToolState.succeeded,
          content: [
            {
              'type': 'diff',
              'path': 'lib/a.dart',
              'oldText': 'keep one\ngone\nkeep two\n',
              'newText': 'keep one\ncame\nkeep two\n',
            },
          ],
          linesAdded: 1,
          linesRemoved: 1,
          diffFormat: AgentDiffFormat.texts,
        ),
      ]);
      final diff = KumikoTheme.of(tester.element(c.block('edit'))).diff;
      expect(
        background(tester, c.inBlock('edit', 'gone')),
        diff.removal.background,
      );
      await tester.tap(c.header(c.tool('edit')));
      await tester.pump();
      Color? open(String text) =>
          background(tester, c.openText('edit', text).first, text);
      expect(open('gone'), diff.removal.background);
      expect(open('came'), diff.addition.background);
      expect(open('keep one\n'), isNull);
    });

    uiTest('an open diff without new text shows its old text plain', (
      tester,
    ) async {
      final c = await openChat(tester);
      await c.emit([
        AgentEvent.tool(
          toolCallId: 'edit',
          title: 'Edit',
          category: AgentToolCategory.edit,
          subject: 'lib/a.dart',
          state: AgentToolState.succeeded,
          content: [
            {'type': 'diff', 'path': 'lib/a.dart', 'oldText': 'kept line\n'},
          ],
          diffFormat: AgentDiffFormat.texts,
        ),
      ]);
      expect(c.inBlock('edit', 'kept line'), findsNothing);
      await tester.tap(c.header(c.tool('edit')));
      await tester.pump();
      // Plain text: a SelectableText with no coloured spans.
      final shown = tester.widget<SelectableText>(
        find.ancestor(
          of: c.openText('edit', 'kept line').first,
          matching: find.byType(SelectableText),
        ),
      );
      expect(shown.textSpan, isNull);
      expect(shown.data, 'kept line\n');
      expect(c.openText('edit', 'After'), findsNothing);
    });

    uiTest('an empty changed line is marked, folded and open', (tester) async {
      final c = await openChat(tester);
      await c.emit([
        AgentEvent.tool(
          toolCallId: 'edit',
          title: 'Edit',
          category: AgentToolCategory.edit,
          subject: 'lib/a.dart',
          state: AgentToolState.succeeded,
          content: [
            {
              'type': 'diff',
              'path': 'lib/a.dart',
              'oldText': 'keep\n\nend\n',
              'newText': 'keep\nend\n',
            },
          ],
          linesRemoved: 1,
          diffFormat: AgentDiffFormat.texts,
        ),
      ]);
      final diff = KumikoTheme.of(tester.element(c.block('edit'))).diff;
      expect(
        background(tester, c.inBlock('edit', '-'), '-'),
        diff.removal.background,
      );
      await tester.tap(c.header(c.tool('edit')));
      await tester.pump();
      // The selectable text is exactly what was received, so copying it
      // keeps the blank line; the mark is painted behind it.
      final marks = find.descendant(
        of: c.block('edit'),
        matching: find.byKey(const Key('agent-blank-line-marks')),
      );
      final selectable = tester.widget<SelectableText>(
        find.descendant(of: marks, matching: find.byType(SelectableText)),
      );
      expect(selectable.textSpan!.toPlainText(), 'keep\n\nend\n');
      expect(
        tester.renderObject(marks),
        paints..rect(color: diff.removal.background),
      );
    });

    uiTest('a folded replacement shows removed then added lines only', (
      tester,
    ) async {
      final c = await openChat(tester);
      await c.emit([
        AgentEvent.tool(
          toolCallId: 'edit',
          title: 'Edit',
          category: AgentToolCategory.edit,
          subject: 'lib/a.dart',
          state: AgentToolState.succeeded,
          content: [
            {
              'type': 'diff',
              'path': 'lib/a.dart',
              'oldText': 'keep one\nkeep two\ngone\n',
              'newText': 'keep one\nkeep two\ncame\n',
            },
          ],
          linesAdded: 1,
          linesRemoved: 1,
          diffFormat: AgentDiffFormat.texts,
        ),
      ]);
      final diff = KumikoTheme.of(tester.element(c.block('edit'))).diff;
      expect(c.inBlock('edit', 'keep one'), findsNothing);
      expect(
        background(tester, c.inBlock('edit', 'gone')),
        diff.removal.background,
      );
      expect(
        background(tester, c.inBlock('edit', 'came')),
        diff.addition.background,
      );
      expect(
        tester.getTopLeft(c.inBlock('edit', 'gone')).dy,
        lessThan(tester.getTopLeft(c.inBlock('edit', 'came')).dy),
      );
    });

    uiTest('unified hunk lines starting with +++ or --- are coloured', (
      tester,
    ) async {
      final c = await openChat(tester);
      await c.emit([
        AgentEvent.tool(
          toolCallId: 'edit',
          title: 'Edit',
          category: AgentToolCategory.edit,
          subject: 'a.c',
          state: AgentToolState.succeeded,
          content: [
            {
              'type': 'diff',
              'path': 'a.c',
              'newText':
                  '--- a/a.c\n+++ b/a.c\n@@ -1,2 +1,2 @@\n---counter;\n'
                  '+++counter;\n same',
            },
          ],
          linesAdded: 1,
          linesRemoved: 1,
          diffFormat: AgentDiffFormat.unified,
        ),
      ]);
      final diff = KumikoTheme.of(tester.element(c.block('edit'))).diff;
      void check(Finder Function(String) find) {
        Color? of(String text) => background(tester, find(text), text);
        expect(of('---counter;'), diff.removal.background);
        expect(of('+++counter;'), diff.addition.background);
        expect(of('--- a/a.c'), isNull);
        expect(of('+++ b/a.c'), isNull);
      }

      check((text) => c.inBlock('edit', text));
      await tester.tap(c.header(c.tool('edit')));
      await tester.pump();
      check((text) => c.openText('edit', text));
    });

    uiTest('unified lines outside a counted hunk stay uncoloured', (
      tester,
    ) async {
      final c = await openChat(tester);
      await c.emit([
        AgentEvent.tool(
          toolCallId: 'edit',
          title: 'Edit',
          category: AgentToolCategory.edit,
          subject: 'a.c',
          state: AgentToolState.succeeded,
          content: [
            {
              'type': 'diff',
              'path': 'a.c',
              'newText': '@@ not a header @@\n-gone\n+came\n',
            },
          ],
          linesAdded: 0,
          linesRemoved: 0,
          diffFormat: AgentDiffFormat.unified,
        ),
      ]);
      void check(Finder Function(String) find) {
        for (final text in ['-gone', '+came']) {
          expect(background(tester, find(text), text), isNull, reason: text);
        }
      }

      check((text) => c.inBlock('edit', text));
      await tester.tap(c.header(c.tool('edit')));
      await tester.pump();
      check((text) => c.openText('edit', text));
    });

    uiTest(
      'truncated tool content shows a cut mark when open and later events arrive',
      (tester) async {
        final c = await openChat(tester);
        await c.emit([
          AgentEvent.fromJson({
            'kind': 'tool',
            'toolCallId': 'big',
            'title': 'Read',
            'category': 'read',
            'subject': 'big.log',
            'state': 'succeeded',
            'content': text('kept part'),
            'truncated': true,
            'contentTruncated': true,
          }),
        ]);
        await tester.tap(c.header(c.tool('big')));
        await tester.pump();
        expect(c.openText('big', 'kept part'), findsOneWidget);
        expect(c.inBlock('big', 'Output was cut'), findsOneWidget);
        await c.emit([
          AgentEvent.text(AgentEventKind.agentText, 'later reply'),
          run('after', output: 'next'),
        ]);
        expect(find.text('later reply', findRichText: true), findsOneWidget);
        expect(c.block('after'), findsOneWidget);
      },
    );

    uiTest('Claude and OMP turns render the same item kinds in order', (
      tester,
    ) async {
      final shapes = <List<Object>>[];
      for (final (runtime, title) in [
        ('claude-code', 'Read lib/a.dart'),
        ('omp', 'read'),
      ]) {
        final c = await runtimeChat(tester, runtime);
        expect(c.link.runtimeKind, runtime);
        await c.emit([
          AgentEvent.text(AgentEventKind.thought, 'consider the file'),
          AgentEvent.tool(
            toolCallId: 'read',
            title: title,
            category: AgentToolCategory.read,
            subject: 'lib/a.dart',
            state: AgentToolState.succeeded,
            content: text('file text'),
          ),
          AgentEvent.text(AgentEventKind.agentText, 'the reply'),
        ]);
        final thinking = find.byType(AgentThinkingBlock);
        final reply = find.text('the reply', findRichText: true);
        expect(thinking, findsOneWidget);
        expect(c.block('read'), findsOneWidget);
        expect(reply, findsOneWidget);
        final tops = [
          for (final f in [thinking, c.block('read'), reply])
            tester.getTopLeft(f).dy,
        ];
        expect(tops, orderedEquals([...tops]..sort()));
        expect(c.link.folds.isOpen(c.tool('read')), isFalse);
        shapes.add([
          for (final e in c.link.transcript.entries)
            if (e.kind != AgentEventKind.notice) e.kind,
          c.headerText('read'),
        ]);
      }
      expect(shapes.first, shapes.last);
      expect(shapes.first.last, 'Read lib/a.dart  1 line');
    });

    uiTest('tool event without normalized fields renders the fallback line', (
      tester,
    ) async {
      final c = await openChat(tester);
      await c.emit([
        AgentEvent.tool(
          toolCallId: 'plain',
          title: 'Custom tool',
          status: 'completed',
          content: text('custom output'),
        ),
        AgentEvent.text(AgentEventKind.agentText, 'still rendering'),
      ]);
      expect(c.headerText('plain'), 'Custom tool  1 line');
      expect(c.mark('plain', 'neutral'), findsOneWidget);
      expect(c.link.folds.isOpen(c.tool('plain')), isFalse);
      expect(find.text('still rendering', findRichText: true), findsOneWidget);
    });

    uiTest('a finished tool with no output shows no line count', (
      tester,
    ) async {
      final c = await openChat(tester);
      await c.emit([
        AgentEvent.tool(
          toolCallId: 'skill',
          title: 'Skill',
          category: AgentToolCategory.other,
          verb: 'Load skill',
          subject: 'unslop',
          state: AgentToolState.succeeded,
        ),
        AgentEvent.tool(
          toolCallId: 'run',
          title: 'Run',
          category: AgentToolCategory.other,
          verb: 'Run',
          subject: 'true',
          state: AgentToolState.succeeded,
          content: text('done'),
        ),
      ]);
      expect(c.headerText('skill'), 'Load skill unslop');
      expect(c.headerText('run'), 'Run true  1 line');
    });

    uiTest('a notice is its own folded item, apart from the reply', (
      tester,
    ) async {
      final c = await openChat(tester);
      await c.emit([
        AgentEvent.notice('UserPromptSubmit says: recall\nthe recalled pages'),
        AgentEvent.text(AgentEventKind.agentText, 'Hey.'),
      ]);
      final notice = find.byType(AgentNoticeBlock);
      expect(notice, findsOneWidget);
      final entry = c.link.transcript.entries.firstWhere(
        (e) => e.kind == AgentEventKind.notice,
      );
      expect(c.link.folds.isOpen(entry), isFalse);
      expect(
        find.descendant(
          of: notice,
          matching: find.text(
            'Notice  UserPromptSubmit says: recall',
            findRichText: true,
          ),
        ),
        findsOneWidget,
      );
      expect(
        find.textContaining('the recalled pages', findRichText: true),
        findsNothing,
      );
      expect(
        find.descendant(
          of: find.byType(AgentPlainText),
          matching: find.textContaining('UserPromptSubmit', findRichText: true),
        ),
        findsNothing,
      );
      final reply = find.text('Hey.', findRichText: true);
      expect(reply, findsOneWidget);
      final name = tester.getRect(find.byType(AgentNameRow));
      expect(name.bottom, lessThanOrEqualTo(tester.getRect(notice).top));
      expect(
        tester.getRect(notice).bottom,
        lessThanOrEqualTo(tester.getTopLeft(reply).dy),
      );
      await tester.tap(find.byType(AgentFoldHeader).first);
      await tester.pump();
      expect(c.link.folds.isOpen(entry), isTrue);
      expect(
        find.textContaining('the recalled pages', findRichText: true),
        findsOneWidget,
      );
    });

    uiTest(
      'events from a host without the capability render with the fallback line',
      (tester) async {
        final c = await openChat(tester);
        expect(
          c.host.hello.capabilities,
          isNot(contains(Capability.agentTranscriptV1)),
        );
        await c.emit([
          AgentEvent.tool(
            toolCallId: 'old',
            title: 'Run tests',
            status: 'in_progress',
            content: text('Input: {"command":"dart test"}'),
          ),
          AgentEvent.tool(toolCallId: 'old', update: true, status: 'completed'),
          AgentEvent.turn('end_turn'),
        ]);
        expect(c.headerText('old'), 'Run tests  1 line');
        expect(c.mark('old', 'neutral'), findsOneWidget);
        expect(c.link.error, isNull);
        expect(c.link.transcriptOrderError, isNull);
      },
    );

    uiTest('an event with any one field alone renders, folded and open', (
      tester,
    ) async {
      final c = await openChat(tester);
      final events = <String, AgentEvent>{
        'category': AgentEvent.tool(
          toolCallId: 'category',
          category: AgentToolCategory.search,
        ),
        'verb': AgentEvent.tool(toolCallId: 'verb', verb: 'Lookup'),
        'subject': AgentEvent.tool(toolCallId: 'subject', subject: 'a.dart'),
        'state': AgentEvent.tool(
          toolCallId: 'state',
          state: AgentToolState.failed,
        ),
        'exit': AgentEvent.tool(toolCallId: 'exit', exitCode: 3),
        'added': AgentEvent.tool(toolCallId: 'added', linesAdded: 2),
        'removed': AgentEvent.tool(toolCallId: 'removed', linesRemoved: 1),
        'format': AgentEvent.tool(
          toolCallId: 'format',
          diffFormat: AgentDiffFormat.unified,
        ),
        'input': AgentEvent.tool(
          toolCallId: 'input',
          input: const [AgentToolInput('path', 'a.dart')],
        ),
        'clipped': AgentEvent.tool(toolCallId: 'clipped', inputClipped: true),
      };
      await c.emit([
        ...events.values,
        AgentEvent.text(AgentEventKind.agentText, 'still rendering'),
      ]);
      for (final id in events.keys) {
        expect(c.header(c.tool(id)), findsOneWidget, reason: id);
      }
      expect(c.headerText('subject'), contains('a.dart'));
      expect(c.headerText('exit'), contains('exit 3'));
      // Only the counts the agent reported: a missing one is not a zero.
      expect(c.headerText('added'), endsWith('+2'));
      expect(c.headerText('removed'), endsWith('−1'));
      expect(c.headerText('added'), isNot(contains('−')));
      expect(c.headerText('removed'), isNot(contains('+')));
      await c.ctrlO();
      expect(c.inputRows('input'), [('path', 'a.dart')]);
      expect(find.text('still rendering', findRichText: true), findsOneWidget);
      expect(c.link.error, isNull);
      expect(c.link.transcriptOrderError, isNull);
    });

    uiTest('run without subject shows its title as subject', (tester) async {
      final c = await openChat(tester);
      await c.emit([
        AgentEvent.tool(
          toolCallId: 'r',
          title: 'Bash',
          category: AgentToolCategory.run,
          state: AgentToolState.running,
        ),
      ]);
      expect(c.headerText('r'), 'Run Bash');
      expect(c.mark('r', 'running'), findsOneWidget);
    });

    uiTest('open OMP Run card shows the native name bash', (tester) async {
      final c = await openChat(tester);
      await c.emit([
        AgentEvent.tool(
          toolCallId: 'bash',
          title: 'bash',
          category: AgentToolCategory.run,
          subject: 'ls -la',
          state: AgentToolState.succeeded,
          input: const [AgentToolInput('command', 'ls -la')],
          content: text('total 0'),
        ),
      ]);
      expect(c.headerText('bash'), startsWith('Run ls -la'));
      expect(
        find.descendant(
          of: c.block('bash'),
          matching: find.byKey(const Key('agent-tool-native-name')),
        ),
        findsNothing,
      );
      await tester.tap(c.header(c.tool('bash')));
      await tester.pump();
      expect(
        tester
            .widget<SelectableText>(
              find.descendant(
                of: c.block('bash'),
                matching: find.byKey(const Key('agent-tool-native-name')),
              ),
            )
            .data,
        'bash',
      );
      expect(c.inputRows('bash'), [('command', 'ls -la')]);
    });

    uiTest('open card shows the full title its header shows as subject', (
      tester,
    ) async {
      final c = await openChat(tester);
      // An older host's command: its title is all the card has, and the
      // header ellipsizes it in a narrow pane.
      final command = 'run ${'--flag ' * 200}end';
      await c.emit([
        AgentEvent.tool(toolCallId: 'old', title: command, status: 'completed'),
      ]);
      await tester.tap(c.header(c.tool('old')));
      await tester.pump();
      expect(
        tester
            .widget<SelectableText>(
              find.descendant(
                of: c.block('old'),
                matching: find.byKey(const Key('agent-tool-native-name')),
              ),
            )
            .data,
        command,
      );
    });

    uiTest('open OMP card shows a native name equal to its subject', (
      tester,
    ) async {
      final c = await openChat(tester);
      await c.emit([
        // OMP's bash running the command `bash`: the line reads Run bash.
        AgentEvent.tool(
          toolCallId: 'bash',
          title: 'bash',
          category: AgentToolCategory.run,
          subject: 'bash',
          state: AgentToolState.succeeded,
          input: const [AgentToolInput('command', 'bash')],
          content: text('done'),
        ),
      ]);
      expect(c.headerText('bash'), startsWith('Run bash'));
      await tester.tap(c.header(c.tool('bash')));
      await tester.pump();
      expect(
        tester
            .widget<SelectableText>(
              find.descendant(
                of: c.block('bash'),
                matching: find.byKey(const Key('agent-tool-native-name')),
              ),
            )
            .data,
        'bash',
      );
    });

    uiTest('open card hides a native name that repeats its line', (
      tester,
    ) async {
      final c = await openChat(tester);
      Finder nativeName(String id) => find.descendant(
        of: c.block(id),
        matching: find.byKey(const Key('agent-tool-native-name')),
      );
      await c.emit([
        // OMP names its edit tool `edit`: the verb in another case.
        AgentEvent.tool(
          toolCallId: 'omp-edit',
          title: 'edit',
          category: AgentToolCategory.edit,
          subject: 'lib/a.dart',
          state: AgentToolState.succeeded,
          content: text('Edited lib/a.dart'),
        ),
        // Claude Code titles an edit with the whole line.
        AgentEvent.tool(
          toolCallId: 'acp-edit',
          title: 'Edit lib/b.dart',
          category: AgentToolCategory.edit,
          subject: 'lib/b.dart',
          state: AgentToolState.succeeded,
          content: text('Edited lib/b.dart'),
        ),
      ]);
      await c.ctrlO();
      expect(c.openText('omp-edit', 'Edited lib/a.dart'), findsOneWidget);
      expect(nativeName('omp-edit'), findsNothing);
      expect(c.openText('acp-edit', 'Edited lib/b.dart'), findsOneWidget);
      expect(nativeName('acp-edit'), findsNothing);
    });
  });

  group('header and fold details', () {
    uiTest('a later recognized category replaces a provisional ACP verb', (
      tester,
    ) async {
      final c = await openChat(tester);
      await c.emit([
        // An ACP call that starts without a kind: category other, title verb.
        AgentEvent.tool(
          toolCallId: 'late',
          title: 'Reading file',
          category: AgentToolCategory.other,
          verb: 'Reading file',
          state: AgentToolState.running,
        ),
        AgentEvent.tool(
          toolCallId: 'late',
          update: true,
          category: AgentToolCategory.read,
          subject: 'lib/a.dart',
          state: AgentToolState.succeeded,
        ),
      ]);
      expect(c.headerText('late'), startsWith('Read lib/a.dart'));
    });

    uiTest('a long subject leaves the summary whole', (tester) async {
      final c = await openChat(tester, size: const Size(900, 700));
      await c.emit([
        run(
          'long',
          subject: 'dart test ${'--name some-long-test-name ' * 20}',
          state: AgentToolState.failed,
          exitCode: 1,
          output: 'failed',
        ),
      ]);
      final summary = tester.renderObject<RenderParagraph>(
        find.descendant(
          of: c.header(c.tool('long')),
          matching: find.textContaining('exit 1', findRichText: true),
        ),
      );
      expect(summary.didExceedMaxLines, isFalse);
      expect(c.headerText('long'), endsWith('1 line · exit 1'));
    });

    uiTest('a tool without a subject does not repeat its name', (tester) async {
      final c = await openChat(tester);
      await c.emit([
        AgentEvent.tool(
          toolCallId: 'mcp',
          title: 'server.tool',
          category: AgentToolCategory.mcp,
          verb: 'server.tool',
          state: AgentToolState.succeeded,
          content: text('done'),
        ),
        AgentEvent.tool(
          toolCallId: 'dyn',
          title: 'lookup',
          category: AgentToolCategory.other,
          verb: 'lookup',
          state: AgentToolState.succeeded,
          content: text('found'),
        ),
      ]);
      expect(c.headerText('mcp'), 'server.tool  1 line');
      expect(c.headerText('dyn'), 'lookup  1 line');
    });

    uiTest('folded thinking says how many lines are hidden', (tester) async {
      final c = await openChat(tester);
      await c.emit([
        AgentEvent.text(AgentEventKind.thought, 'first idea\nsecond'),
        AgentEvent.text(AgentEventKind.thought, '\nthird\nfourth\n'),
      ]);
      final thinking = find.byType(AgentThinkingBlock);
      expect(
        find.descendant(
          of: thinking,
          matching: find.text('3 more lines hidden'),
        ),
        findsOneWidget,
      );
      await c.ctrlO();
      expect(
        find.descendant(
          of: thinking,
          matching: find.textContaining('more lines hidden'),
        ),
        findsNothing,
      );
    });

    uiTest('folded thinking counts trailing blank lines as hidden', (
      tester,
    ) async {
      final c = await openChat(tester);
      await c.emit([
        AgentEvent.text(AgentEventKind.thought, 'first\nsecond\n\n'),
      ]);
      expect(
        find.descendant(
          of: find.byType(AgentThinkingBlock),
          matching: find.text('2 more lines hidden'),
        ),
        findsOneWidget,
      );
    });

    uiTest('dropped locations alone do not say output was cut', (tester) async {
      final c = await openChat(tester);
      await c.emit([
        AgentEvent.fromJson({
          'kind': 'tool',
          'toolCallId': 'loc',
          'title': 'Grep',
          'category': 'search',
          'subject': 'TODO',
          'state': 'succeeded',
          'content': text('complete'),
          'locations': [
            {'path': 'a.dart'},
          ],
          'truncated': true,
          'locationsTruncated': true,
        }),
      ]);
      expect(c.inBlock('loc', 'Output was cut'), findsNothing);
      expect(c.inBlock('loc', 'Locations were cut'), findsOneWidget);
    });
  });

  group('turn ends', () {
    for (final runtime in ['claude-code', 'codex', 'omp']) {
      uiTest('end_turn from $runtime shows no end line', (tester) async {
        final c = await runtimeChat(tester, runtime);
        expect(c.link.runtimeKind, runtime);
        await c.emit([
          AgentEvent.text(AgentEventKind.agentText, '$runtime reply'),
          AgentEvent.turn('end_turn'),
        ]);
        expect(find.text('$runtime reply', findRichText: true), findsOneWidget);
        expect(find.byKey(const Key('agent-turn-end')), findsNothing);
        expect(find.textContaining('Turn ended'), findsNothing);
      });
    }

    uiTest('cancelled turn shows one stop line after its last item', (
      tester,
    ) async {
      final c = await openChat(tester);
      await c.emit([
        run('last', state: AgentToolState.running, output: 'partial'),
        AgentEvent.turn('cancelled'),
      ]);
      final line = find.byKey(const Key('agent-turn-end'));
      expect(line, findsOneWidget);
      expect(tester.widget<Text>(line).data, 'Turn ended: cancelled');
      expect(
        tester.getTopLeft(line).dy,
        greaterThan(tester.getBottomLeft(c.block('last')).dy - 1),
      );
      expect(c.mark('last', 'running'), findsOneWidget);
    });

    uiTest('a completed stop reason shows the ordinary end line', (
      tester,
    ) async {
      final c = await openChat(tester);
      await c.emit([AgentEvent.turn('completed')]);
      final line = find.byKey(const Key('agent-turn-end'));
      expect(line, findsOneWidget);
      expect(tester.widget<Text>(line).data, 'Turn ended: completed');
    });
  });

  group('tool line', () {
    uiTest(
      'completed run header shows mark, verb, subject, line count and exit 0',
      (tester) async {
        final c = await openChat(tester);
        await c.emit([
          run('r', state: AgentToolState.running, status: 'in_progress'),
          run(
            'r',
            update: true,
            status: 'completed',
            output: lines(46),
            exitCode: 0,
          ),
        ]);
        expect(c.headerText('r'), 'Run mise run test:fast  46 lines · exit 0');
        expect(c.mark('r', 'succeeded'), findsOneWidget);
        expect(find.textContaining('→'), findsNothing);
        expect(find.textContaining('in_progress'), findsNothing);
      },
    );

    uiTest('failed run header shows exit 1 in the failure role', (
      tester,
    ) async {
      final c = await openChat(tester);
      await c.emit([
        run('r', state: AgentToolState.failed, output: 'boom', exitCode: 1),
      ]);
      expect(c.mark('r', 'failed'), findsOneWidget);
      TextSpan? exit;
      for (final text in tester.widgetList<Text>(
        find.descendant(of: c.header(c.tool('r')), matching: find.byType(Text)),
      )) {
        text.textSpan?.visitChildren((span) {
          if (span is TextSpan && span.text == 'exit 1') exit = span;
          return true;
        });
      }
      final theme = KumikoTheme.of(tester.element(c.block('r')));
      expect(exit?.style?.color, theme.status.error.foreground);
    });

    uiTest('declined call shows Declined and no output', (tester) async {
      final c = await openChat(tester);
      await c.emit([
        run('r', state: AgentToolState.declined, output: 'never shown'),
      ]);
      expect(c.headerText('r'), 'Run mise run test:fast  Declined');
      expect(c.mark('r', 'declined'), findsOneWidget);
      expect(c.inBlock('r', 'never shown'), findsNothing);
      await tester.tap(c.header(c.tool('r')));
      await tester.pump();
      expect(c.inBlock('r', 'never shown'), findsNothing);
    });
  });

  group('notes', () {
    uiTest('a note item shows apart from the output and is not a line', (
      tester,
    ) async {
      final c = await openChat(tester);
      await c.emit([
        AgentEvent.tool(
          toolCallId: 'img',
          title: 'lookup',
          category: AgentToolCategory.other,
          verb: 'lookup',
          state: AgentToolState.succeeded,
          content: const [
            {'type': 'note', 'text': 'Image output is not shown.'},
          ],
        ),
        AgentEvent.tool(
          toolCallId: 'mixed',
          title: 'lookup',
          category: AgentToolCategory.other,
          verb: 'lookup',
          state: AgentToolState.succeeded,
          content: [
            ...text(lines(6)),
            const {'type': 'note', 'text': 'Image output is not shown.'},
          ],
        ),
      ]);
      expect(c.headerText('img'), 'lookup');
      expect(c.inBlock('img', 'Image output is not shown.'), findsOneWidget);
      expect(c.headerText('mixed'), 'lookup  6 lines');
      expect(c.inBlock('mixed', 'line 5'), findsOneWidget);
      expect(c.inBlock('mixed', '2 more lines hidden'), findsOneWidget);
      expect(c.inBlock('mixed', 'Image output is not shown.'), findsOneWidget);
      await c.ctrlO();
      expect(c.inBlock('img', 'Image output is not shown.'), findsOneWidget);
      expect(c.inBlock('mixed', 'Image output is not shown.'), findsOneWidget);
    });
  });

  group('wide commands', () {
    uiTest('an open Codex command wider than the pane shows it whole', (
      tester,
    ) async {
      final c = await openChat(tester);
      // Wider than the header, but within the 1 KiB input value bound.
      final long = 'dart test ${'test/agent/codex_driver_test.dart ' * 29}';
      expect(
        jsonStringContentBytes(long),
        lessThanOrEqualTo(maxAgentToolInputValueBytes),
      );
      await c.emit([
        AgentEvent.tool(
          toolCallId: 'cmd',
          title: long,
          toolKind: 'commandExecution',
          category: AgentToolCategory.run,
          subject: long,
          state: AgentToolState.succeeded,
          input: [
            AgentToolInput('command', long),
            const AgentToolInput('cwd', '/repo'),
          ],
          content: text('ok'),
        ),
      ]);
      final paragraph = tester.renderObject<RenderParagraph>(
        find.descendant(
          of: c.header(c.tool('cmd')),
          matching: find.textContaining('dart test', findRichText: true),
        ),
      );
      expect(paragraph.didExceedMaxLines, isTrue);
      await tester.tap(c.header(c.tool('cmd')));
      await tester.pump();
      expect(c.inputRows('cmd'), [('command', long), ('cwd', '/repo')]);
    });
  });

  group('declined input', () {
    uiTest('an open declined call shows its input and no output', (
      tester,
    ) async {
      final c = await openChat(tester);
      await c.emit([
        AgentEvent.tool(
          toolCallId: 'd',
          title: 'Bash',
          category: AgentToolCategory.run,
          subject: 'rm -rf build',
          state: AgentToolState.declined,
          input: const [AgentToolInput('command', 'rm -rf build')],
          content: text('never shown'),
        ),
      ]);
      expect(c.inputRows('d'), isEmpty);
      await tester.tap(c.header(c.tool('d')));
      await tester.pump();
      expect(c.inputRows('d'), [('command', 'rm -rf build')]);
      expect(c.inBlock('d', 'never shown'), findsNothing);
    });
  });

  group('previews', () {
    uiTest('folded read shows only its header with 212 lines', (tester) async {
      final c = await openChat(tester);
      await c.emit([
        run(
          'r',
          category: AgentToolCategory.read,
          subject: 'lib/a.dart',
          output: lines(212),
        ),
      ]);
      expect(c.headerText('r'), 'Read lib/a.dart  212 lines');
      expect(c.openText('r', 'line 0'), findsNothing);
      expect(c.inBlock('r', 'line 211'), findsNothing);
      expect(
        find.descendant(
          of: c.block('r'),
          matching: find.byKey(const Key('agent-tool-hidden')),
        ),
        findsNothing,
      );
    });

    uiTest('folded read with diff counts says how many lines it hides', (
      tester,
    ) async {
      final c = await openChat(tester);
      await c.emit([
        AgentEvent.tool(
          toolCallId: 'r',
          title: 'Read',
          category: AgentToolCategory.read,
          subject: 'lib/a.dart',
          state: AgentToolState.succeeded,
          content: [
            ...text(lines(5)),
            {
              'type': 'diff',
              'path': 'lib/a.dart',
              'oldText': 'a\n',
              'newText': 'b\n',
            },
          ],
          linesAdded: 1,
          linesRemoved: 1,
          diffFormat: AgentDiffFormat.texts,
        ),
      ]);
      // The header gives the diff counts, not the 7 received lines: 5 of
      // text and the changed region's removed and added line.
      expect(c.headerText('r'), 'Read lib/a.dart  +1 −1');
      expect(c.inBlock('r', 'line 0'), findsNothing);
      expect(
        tester
            .widget<Text>(
              find.descendant(
                of: c.block('r'),
                matching: find.byKey(const Key('agent-tool-hidden')),
              ),
            )
            .data,
        '7 more lines hidden',
      );
    });

    uiTest('folded run shows last 4 lines and 42 hidden', (tester) async {
      final c = await openChat(tester);
      await c.emit([run('r', output: lines(46), exitCode: 0)]);
      for (var i = 42; i < 46; i++) {
        expect(c.inBlock('r', 'line $i'), findsOneWidget);
      }
      expect(c.inBlock('r', 'line 41'), findsNothing);
      expect(c.inBlock('r', '42 more lines hidden'), findsOneWidget);
    });

    uiTest('failed read shows its error lines', (tester) async {
      final c = await openChat(tester);
      await c.emit([
        run(
          'r',
          category: AgentToolCategory.read,
          subject: 'missing.dart',
          state: AgentToolState.failed,
          output: 'error one\nerror two\nerror three',
        ),
      ]);
      expect(c.mark('r', 'failed'), findsOneWidget);
      for (final line in ['error one', 'error two', 'error three']) {
        expect(c.inBlock('r', line), findsOneWidget);
      }
    });

    uiTest('running run preview follows its last received lines', (
      tester,
    ) async {
      final c = await openChat(tester);
      await c.emit([
        run('r', state: AgentToolState.running, output: lines(30)),
      ]);
      expect(c.mark('r', 'running'), findsOneWidget);
      for (var i = 26; i < 30; i++) {
        expect(c.inBlock('r', 'line $i'), findsOneWidget);
      }
      await c.emit([run('r', update: true, state: null, output: lines(31))]);
      expect(c.inBlock('r', 'line 26'), findsNothing);
      for (var i = 27; i < 31; i++) {
        expect(c.inBlock('r', 'line $i'), findsOneWidget);
      }
    });

    uiTest('cut output counts received lines and shows a cut mark', (
      tester,
    ) async {
      final c = await openChat(tester);
      await c.emit([
        AgentEvent.fromJson({
          'kind': 'tool',
          'toolCallId': 'r',
          'title': 'Bash',
          'category': 'run',
          'subject': 'build',
          'state': 'running',
          'content': text(lines(10)),
          'truncated': true,
          'contentTruncated': true,
        }),
      ]);
      expect(c.headerText('r'), 'Run build  10 lines');
      expect(c.inBlock('r', 'Output was cut'), findsOneWidget);
      expect(c.inBlock('r', 'line 9'), findsOneWidget);
    });

    uiTest('output past the bound counts received lines with a cut mark', (
      tester,
    ) async {
      final c = await openChat(tester);
      final decoder = AgentEventDecoder();
      final bounded = [
        for (final line in encodeAgentEvent(
          run('r', output: lines(20000), exitCode: 0),
        ))
          ...decoder.add(line),
      ];
      decoder.close();
      await c.emit(bounded);
      final received = agentToolItemText(
        (c.tool('r').fields['content'] as List).single,
      )!;
      final count = '\n'.allMatches(received).length + 1;
      expect(count, lessThan(20000));
      expect(
        c.headerText('r'),
        'Run mise run test:fast  $count lines · exit 0',
      );
      expect(c.inBlock('r', 'Output was cut'), findsOneWidget);
    });

    uiTest('edit with text only shows its text lines and no counts', (
      tester,
    ) async {
      final c = await openChat(tester);
      await c.emit([
        run(
          'e',
          category: AgentToolCategory.edit,
          subject: 'lib/a.dart',
          output: 'replaced one\nreplaced two',
        ),
      ]);
      expect(c.inBlock('e', 'replaced one'), findsOneWidget);
      expect(c.inBlock('e', 'replaced two'), findsOneWidget);
      expect(c.headerText('e'), isNot(contains('+')));
      expect(c.headerText('e'), isNot(contains('−')));
    });

    uiTest('a read of three locations shows two more files', (tester) async {
      final c = await openChat(tester);
      await c.emit([
        AgentEvent.tool(
          toolCallId: 'read',
          title: 'Read',
          category: AgentToolCategory.read,
          subject: 'lib/a.dart',
          state: AgentToolState.succeeded,
          locations: const [
            {'path': 'lib/a.dart'},
            {'path': 'lib/b.dart'},
            {'path': 'lib/c.dart'},
          ],
          content: text(lines(3)),
        ),
      ]);
      expect(c.headerText('read'), 'Read lib/a.dart  3 lines · 2 more files');
    });

    uiTest('a path in both a diff and a location counts once', (tester) async {
      final c = await openChat(tester);
      await c.emit([
        AgentEvent.tool(
          toolCallId: 'change',
          title: 'Edit',
          category: AgentToolCategory.edit,
          subject: 'lib/a.dart',
          state: AgentToolState.succeeded,
          locations: const [
            {'path': 'lib/a.dart', 'line': 3},
            {'path': 'lib/b.dart'},
          ],
          content: const [
            {'type': 'diff', 'path': 'lib/a.dart', 'newText': '+a'},
            {'type': 'diff', 'path': 'lib/b.dart', 'newText': '+b'},
          ],
          linesAdded: 2,
          linesRemoved: 0,
          diffFormat: AgentDiffFormat.texts,
        ),
      ]);
      expect(c.headerText('change'), 'Edit lib/a.dart  +2 −0 · 1 more file');
    });

    uiTest('two-file diff shows summed counts and one more file', (
      tester,
    ) async {
      final c = await openChat(tester);
      await c.emit([
        AgentEvent.tool(
          toolCallId: 'change',
          title: 'File changes',
          category: AgentToolCategory.edit,
          subject: 'lib/a.dart',
          state: AgentToolState.succeeded,
          content: [
            {
              'type': 'diff',
              'path': 'lib/a.dart',
              'newText': '@@\n+a\n+b\n+c\n-d',
            },
            {'type': 'diff', 'path': 'lib/b.dart', 'newText': '+x\n+y'},
          ],
          linesAdded: 5,
          linesRemoved: 1,
          diffFormat: AgentDiffFormat.unified,
        ),
      ]);
      expect(c.headerText('change'), 'Edit lib/a.dart  +5 −1 · 1 more file');
      final shown = ['@@', '+a', '+b', '+c', '-d', '+x', '+y'];
      final tops = [
        for (final line in shown)
          tester.getTopLeft(c.inBlock('change', line)).dy,
      ];
      expect(tops, orderedEquals([...tops]..sort()));
    });
  });

  group('opening and folding', () {
    Future<Chat> manyRuns(WidgetTester tester, {int count = 30}) async {
      final c = await openChat(tester);
      await c.emit([
        for (var i = 0; i < count; i++) ...[
          AgentEvent.text(AgentEventKind.agentText, 'reply $i'),
          run('r$i', subject: 'step $i', output: lines(6, 'out $i')),
        ],
      ]);
      return c;
    }

    uiTest('clicking a header opens the item and keeps the header in place', (
      tester,
    ) async {
      final c = await manyRuns(tester);
      await c.scrollUp(1500);
      expect(c.position.extentAfter, greaterThan(0));
      final visible = [
        for (var i = 0; i < 30; i++)
          if (c.header(c.tool('r$i')).evaluate().isNotEmpty &&
              tester.getTopLeft(c.header(c.tool('r$i'))).dy >
                  c.viewportTop + 100)
            'r$i',
      ];
      final target = visible.first;
      final entry = c.tool(target);
      final before = tester.getTopLeft(c.header(entry)).dy;
      await tester.tap(c.header(entry));
      await tester.pump();
      await tester.pump();
      expect(c.link.folds.isOpen(entry), isTrue);
      final n = target.substring(1);
      expect(c.openText(target, 'out $n 0'), findsOneWidget);
      expect(tester.getTopLeft(c.header(entry)).dy, moreOrLessEquals(before));
      expect(
        c.link.transcript.entries
            .where((e) => e.foldable && !identical(e, entry))
            .map(c.link.folds.isOpen),
        everyElement(isFalse),
      );
    });

    uiTest('Enter opens and Space folds a focused header', (tester) async {
      final c = await openChat(tester);
      await c.emit([run('r', output: lines(6))]);
      final entry = c.tool('r');
      Focus.of(
        tester.element(
          find
              .descendant(of: c.header(entry), matching: find.byType(Row))
              .first,
        ),
      ).requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(c.link.folds.isOpen(entry), isTrue);
      expect(c.openText('r', 'line 0'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(c.link.folds.isOpen(entry), isFalse);
      expect(c.openText('r', 'line 0'), findsNothing);
    });

    uiTest('folding the last tall item keeps the view at the end', (
      tester,
    ) async {
      final c = await manyRuns(tester, count: 10);
      await c.emit([run('tall', output: lines(200))]);
      final tall = c.tool('tall');
      c.link.folds.toggle(tall);
      await tester.pump();
      await tester.pump();
      expect(c.position.extentAfter, moreOrLessEquals(0));
      final openExtent = c.position.maxScrollExtent;
      c.link.folds.toggle(tall);
      await tester.pump();
      await tester.pump();
      expect(c.position.maxScrollExtent, lessThan(openExtent));
      expect(c.position.extentAfter, moreOrLessEquals(0));
    });

    uiTest('Ctrl+O in the composer opens every item and inserts no text', (
      tester,
    ) async {
      final c = await openChat(tester);
      await c.rig.controller.launchAgent();
      await flush(tester);
      c.rig.controller.activateTab(c.rig.layout.tabOf(c.pane)!.id);
      await flush(tester);
      final other = agents(c.rig).linkOf(
        c.rig.layout.panes
            .lastWhere((p) => p.kind == 'agent-chat' && p.id != c.pane)
            .id,
      )!;
      c.host.agentEvent(other.sessionId!, run('elsewhere', output: 'x'));
      await c.emit([
        run('a', output: 'a'),
        run('b', output: 'b'),
        run('c', output: 'c'),
        AgentEvent.text(AgentEventKind.thought, 'thinking'),
      ]);
      await tester.enterText(
        find.byKey(Key('agent-prompt-${c.pane}')),
        'draft',
      );
      await tester.pump();
      await c.ctrlO();
      final foldable = c.link.transcript.entries.where((e) => e.foldable);
      expect(foldable, hasLength(4));
      expect(foldable.map(c.link.folds.isOpen), everyElement(isTrue));
      expect(c.link.prompt.text, 'draft');
      expect(
        other.transcript.entries
            .where((e) => e.foldable)
            .map(other.folds.isOpen),
        everyElement(isFalse),
      );
    });

    uiTest(
      'Ctrl+O folds a root chat whose items are all open beside a hidden Codex child item',
      (tester) async {
        final c = await openChat(tester);
        AgentEvent child(AgentEvent event) => AgentEvent.fromJson({
          ...event.toJson(),
          'rootThreadId': 'root',
          'threadId': 'child-a',
          'parentThreadId': 'root',
        });
        await c.emit([
          AgentEvent.tool(
            toolCallId: 'root-run',
            title: 'Run',
            category: AgentToolCategory.run,
            subject: 'dart test',
            state: AgentToolState.succeeded,
            content: text(lines(6)),
          ),
          child(
            AgentEvent.tool(
              toolCallId: 'child-run',
              title: 'Run',
              category: AgentToolCategory.run,
              subject: 'ls',
              state: AgentToolState.succeeded,
              content: text(lines(6)),
            ),
          ),
        ]);
        final root = c.tool('root-run');
        final hidden = c.tool('child-run');
        expect(c.header(hidden), findsNothing);
        await tester.tap(c.header(root));
        await tester.pump();
        expect(c.link.folds.isOpen(root), isTrue);
        expect(c.link.folds.isOpen(hidden), isFalse);
        await c.ctrlO();
        expect(c.link.folds.isOpen(root), isFalse);
      },
    );

    uiTest('Ctrl+O at the tail stays at the new end', (tester) async {
      final c = await manyRuns(tester);
      expect(c.position.extentAfter, moreOrLessEquals(0));
      final folded = c.position.maxScrollExtent;
      await tester.enterText(find.byKey(Key('agent-prompt-${c.pane}')), '');
      await c.ctrlO();
      expect(c.position.maxScrollExtent, greaterThan(folded));
      expect(c.position.extentAfter, moreOrLessEquals(0));
    });

    uiTest('Ctrl+O keeps the topmost visible item in place', (tester) async {
      final c = await manyRuns(tester);
      await c.scrollUp(1500);
      final top = c.viewportTop;
      (Finder, double)? topmost;
      for (var i = 0; i < 30; i++) {
        for (final f in [
          find.text('reply $i', findRichText: true),
          c.block('r$i'),
        ]) {
          if (f.evaluate().isEmpty) continue;
          final y = tester.getTopLeft(f).dy;
          if (y >= top && (topmost == null || y < topmost.$2)) {
            topmost = (f, y);
          }
        }
      }
      final (anchor, before) = topmost!;
      await tester.enterText(find.byKey(Key('agent-prompt-${c.pane}')), '');
      await c.ctrlO();
      expect(
        c.link.transcript.entries
            .where((e) => e.foldable)
            .map(c.link.folds.isOpen),
        everyElement(isTrue),
      );
      expect(tester.getTopLeft(anchor).dy, moreOrLessEquals(before));
    });

    uiTest('Ctrl+O keeps the topmost item in place below a very long item', (
      tester,
    ) async {
      final c = await openChat(tester);
      await c.emit([
        for (var i = 0; i < 10; i++) run('before$i', output: lines(6)),
        run('big', output: lines(3000)),
        for (var i = 0; i < 30; i++) run('after$i', output: lines(6)),
      ]);
      // Scroll up until the item right after the long one is in view.
      final after = c.block('after0');
      for (var drags = 0; after.evaluate().isEmpty; drags++) {
        if (drags == 100) fail('after0 never came into view');
        await c.scrollUp(300);
      }
      final top = c.viewportTop;
      // Bring its top just inside the view's top edge, so it is the topmost
      // visible item and the long item sits right above it.
      await c.scrollUp(top + 2 - tester.getTopLeft(after).dy);
      final before = tester.getTopLeft(after).dy;
      expect(before - top, inInclusiveRange(0, 8));
      await tester.enterText(find.byKey(Key('agent-prompt-${c.pane}')), '');
      await c.ctrlO();
      await tester.pumpAndSettle();
      expect(c.link.folds.isOpen(c.tool('big')), isTrue);
      expect(after, findsOneWidget);
      expect(tester.getTopLeft(after).dy, moreOrLessEquals(before));
    });

    uiTest('Ctrl+O inside one tall item keeps its header offset clamped', (
      tester,
    ) async {
      final c = await openChat(tester);
      await c.emit([
        run('tall', output: lines(300)),
        for (var i = 0; i < 60; i++) run('after$i', output: lines(6)),
      ]);
      c.link.folds.toggleAll(c.link.transcript.entries);
      await tester.pump();
      await tester.pump();
      final tall = c.tool('tall');
      // Scroll to the start, then 150 pixels into the tall item, so the
      // view shows only its middle and its header sits above the edge.
      for (
        var drags = 0;
        c.position.pixels > c.position.minScrollExtent;
        drags++
      ) {
        if (drags == 100) fail('the view never reached the start');
        await c.scrollUp(3000);
      }
      await c.scrollUp(-150);
      final top = c.viewportTop;
      final offset = tester.getTopLeft(c.header(tall)).dy - top;
      expect(offset, lessThan(0));
      expect(
        tester.getBottomLeft(c.block('tall')).dy,
        greaterThan(top + c.position.viewportDimension),
      );
      final otherTops = [
        for (var i = 0; i < 60; i++)
          if (c.block('after$i').evaluate().isNotEmpty)
            tester.getTopLeft(c.block('after$i')).dy,
      ].where((y) => y >= top && y < top + c.position.viewportDimension);
      expect(otherTops, isEmpty, reason: 'only the tall item is in view');
      await tester.enterText(find.byKey(Key('agent-prompt-${c.pane}')), '');
      await c.ctrlO();
      expect(c.link.folds.isOpen(tall), isFalse);
      // The range allows the old offset here, so it is kept exactly.
      expect(
        tester.getTopLeft(c.header(tall)).dy - top,
        moreOrLessEquals(offset),
      );
      expect(c.position.pixels, greaterThan(c.position.minScrollExtent));
    });

    uiTest('Ctrl+O far inside one tall item settles without seeking', (
      tester,
    ) async {
      final c = await openChat(tester);
      await c.emit([
        run('tall', output: lines(3000)),
        for (var i = 0; i < 60; i++) run('after$i', output: lines(6)),
      ]);
      c.link.folds.toggleAll(c.link.transcript.entries);
      await tester.pump();
      await tester.pump();
      final tall = c.tool('tall');
      for (
        var drags = 0;
        c.position.pixels > c.position.minScrollExtent;
        drags++
      ) {
        if (drags == 100) fail('the view never reached the start');
        await c.scrollUp(3000);
      }
      // Several viewports into the tall item: its header is far beyond the
      // lazy list's cache.
      final depth = c.position.viewportDimension * 6;
      await c.scrollUp(-depth);
      final before = c.position.pixels;
      expect(
        tester.getTopLeft(c.header(tall)).dy - c.viewportTop,
        lessThan(-c.position.viewportDimension * 3),
      );
      await tester.enterText(find.byKey(Key('agent-prompt-${c.pane}')), '');
      await c.ctrlO();
      // A seek loop would keep scheduling frames and never settle.
      await tester.pumpAndSettle();
      expect(c.link.folds.isOpen(tall), isFalse);
      // The rows after the tall item reach past the old position, so a jump
      // to either end would fail the check below.
      expect(before, lessThan(c.position.maxScrollExtent - 100));
      // The tall item is first, so nothing above its header moved: keeping
      // the header's offset keeps the scroll position, clamped to the range.
      expect(
        c.position.pixels,
        moreOrLessEquals(
          before.clamp(c.position.minScrollExtent, c.position.maxScrollExtent),
        ),
      );
      final settled = c.position.pixels;
      await tester.pump();
      await tester.pump();
      expect(c.position.pixels, settled);
    });

    uiTest('Ctrl+O keeps a keyed widget row at the top in place', (
      tester,
    ) async {
      // A heading supplied as a widget, such as a subagent's Live activity
      // heading, is the topmost visible row; the tool above it crosses the
      // top edge and opens.
      final transcript = AgentTranscript()
        ..add(
          AgentEvent.tool(
            toolCallId: 'above',
            title: 'Run',
            category: AgentToolCategory.run,
            subject: 'ls',
            state: AgentToolState.succeeded,
            content: text(lines(100)),
          ),
        );
      final folds = AgentFoldState();
      addTearDown(folds.dispose);
      const heading = Key('heading');
      await tester.pumpWidget(
        MaterialApp(
          theme: latticeMaterialTheme,
          home: Scaffold(
            body: AgentTranscriptList(
              listKey: const Key('agent-transcript-demo'),
              folds: folds,
              logicalLines: transcript.logicalLines,
              visible: true,
              rows: [
                ...transcript.entries,
                const SizedBox(
                  key: heading,
                  height: 40,
                  child: Text('Live activity'),
                ),
                for (var i = 0; i < 10; i++) const SizedBox(height: 200),
              ],
              literal: (entry) => AgentToolBlock(
                key: ValueKey(entry),
                entry: entry,
                folds: folds,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final list = find.byKey(const Key('agent-transcript-demo'));
      final position = tester
          .state<ScrollableState>(
            find.descendant(of: list, matching: find.byType(Scrollable)),
          )
          .position;
      Future<void> drag(double by) async {
        await tester.drag(list, Offset(0, by));
        await tester.pump();
        await tester.pump();
      }

      // A user's drag to the start, so the list stops following the end.
      for (var drags = 0; position.pixels > position.minScrollExtent; drags++) {
        if (drags == 100) fail('the view never reached the start');
        await drag(3000);
      }
      final top = tester.getTopLeft(list).dy;
      // The heading's top just inside the top edge, the tool above it cut.
      await drag(top + 4 - tester.getTopLeft(find.byKey(heading)).dy);
      final before = tester.getTopLeft(find.byKey(heading)).dy;
      expect(before - top, moreOrLessEquals(4));
      expect(tester.getTopLeft(find.byType(AgentToolBlock)).dy, lessThan(top));
      folds.toggleAll(transcript.entries);
      await tester.pumpAndSettle();
      expect(folds.isOpen(transcript.entries.single), isTrue);
      // Within the list's own correction tolerance.
      expect(
        tester.getTopLeft(find.byKey(heading)).dy,
        moreOrLessEquals(before, epsilon: 1),
      );
    });

    uiTest('moving the pane keeps opened items open', (tester) async {
      final c = await openChat(tester);
      await c.emit([run('r', output: lines(6))]);
      await tester.enterText(find.byKey(Key('agent-prompt-${c.pane}')), '');
      await c.ctrlO();
      expect(c.openText('r', 'line 0'), findsOneWidget);
      c.rig.controller.movePaneToNewTab(c.pane);
      await flush(tester);
      expect(c.link.folds.isOpen(c.tool('r')), isTrue);
      expect(c.openText('r', 'line 0'), findsOneWidget);
    });

    uiTest('Ctrl+O in the root chat leaves the child view unchanged', (
      tester,
    ) async {
      final omp = _ompHost();
      final rig = await pumpRig(tester, omp);
      await tester.tap(find.byKey(const Key('add-tab')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('launch-omp')));
      await flush(tester);
      final root = Chat(rig, tester);
      const run = 'omp-run';
      const childKey = '$run:child:1';
      omp.agentStateSource.add(
        AgentStateParams(
          sessionId: root.id,
          seq: 10,
          state: AgentState.idle,
          runId: run,
          delegated: const AgentDelegated(activeChildren: 1),
        ),
      );
      omp.agentEvent(
        root.id,
        AgentEvent.ompChildLifecycle(
          rootId: run,
          childKey: childKey,
          ordinal: 1,
          status: 'running',
        ),
      );
      await flush(tester);
      await tester.ensureVisible(
        find.byKey(const Key('omp-open-child-$childKey')),
      );
      await tester.tap(find.byKey(const Key('omp-open-child-$childKey')));
      await flush(tester);
      final pane = rig.layout.panes.singleWhere(
        (p) => p.state['childKey'] == childKey,
      );
      final view = agents(rig).childViewOf(pane.id)!;
      for (final id in ['c1', 'c2']) {
        omp.agentEvent(
          root.id,
          AgentEvent.tool(
            toolCallId: id,
            title: 'bash',
            category: AgentToolCategory.run,
            subject: id,
            state: AgentToolState.succeeded,
            content: text('child $id'),
          ).forOmpChild(rootId: run, childKey: childKey),
        );
      }
      await root.emit([
        AgentEvent.tool(
          toolCallId: 'root-tool',
          title: 'bash',
          category: AgentToolCategory.run,
          subject: 'root',
          state: AgentToolState.succeeded,
          content: text('root output'),
        ),
      ]);
      final children = view.entries.where((e) => e.foldable).toList();
      expect(children, hasLength(2));
      view.folds.toggle(children.first);
      await tester.pump();
      await tester.enterText(find.byKey(Key('agent-prompt-${root.pane}')), '');
      await root.ctrlO();
      expect(root.link.folds.isOpen(root.tool('root-tool')), isTrue);
      expect(view.folds.isOpen(children.first), isTrue);
      expect(view.folds.isOpen(children.last), isFalse);
      expect(view.folds.allOpen, isFalse);
    });
  });

  group('top edge', () {
    uiTest(
      'at 1266x713 a half-scrolled row paints nothing above the transcript edge',
      (tester) async {
        final c = await openChat(tester, size: const Size(1266, 713));
        await c.emit([
          for (var i = 0; i < 40; i++)
            AgentEvent.text(AgentEventKind.agentText, 'reply line $i\n\n'),
        ]);
        await c.scrollUp(437);
        final edge = tester.getRect(
          find.byKey(const Key('agent-transcript-edge')),
        );
        final top = c.viewportTop;
        expect(edge.height, 1);
        expect(top, greaterThanOrEqualTo(edge.bottom));
        final status = tester.getRect(
          find.byKey(Key('agent-status-${c.pane}')),
        );
        final space = KumikoTheme.of(
          tester.element(find.byKey(const Key('agent-transcript-edge'))),
        ).spacing;
        expect(edge.top - status.bottom, greaterThanOrEqualTo(space.sm));
        final cut = [
          for (var i = 0; i < 40; i++)
            if (find.text('reply line $i', findRichText: true).evaluate()
                case final found when found.isNotEmpty)
              tester.getRect(find.text('reply line $i', findRichText: true)),
        ].where((r) => r.top < top && r.bottom > top);
        expect(cut, isNotEmpty, reason: 'a row is half out of view');
        final viewport = tester.widget<Viewport>(
          find
              .descendant(
                of: find.byKey(Key('agent-transcript-${c.pane}')),
                matching: find.byType(Viewport),
              )
              .first,
        );
        expect(viewport.clipBehavior, isNot(Clip.none));
      },
    );

    uiTest(
      'the transcript edge follows the tools notice as it appears and goes',
      (tester) async {
        final c = await openChat(tester, size: const Size(1266, 713));
        await c.emit([
          for (var i = 0; i < 40; i++)
            AgentEvent.text(AgentEventKind.agentText, 'reply $i\n\n'),
        ]);
        await c.scrollUp(300);
        // Start with the tools connected, as they end: their status sits in
        // the header, which may wrap in a narrow pane.
        c.host.agentState(
          c.id,
          AgentState.idle,
          9,
          const AgentTools(AgentToolsStatus.connected),
        );
        await flush(tester);
        Rect edge() =>
            tester.getRect(find.byKey(const Key('agent-transcript-edge')));
        final before = edge();
        c.host.agentState(
          c.id,
          AgentState.idle,
          10,
          const AgentTools(
            AgentToolsStatus.unavailable,
            reason: 'endpoint-unavailable: path too long',
          ),
        );
        await flush(tester);
        final notice = tester.getRect(
          find.byKey(Key('agent-tools-notice-${c.pane}')),
        );
        final shown = edge();
        expect(shown.top, greaterThan(before.top));
        expect(shown.top, greaterThanOrEqualTo(notice.bottom));
        expect(c.viewportTop, greaterThanOrEqualTo(shown.bottom));
        c.host.agentState(
          c.id,
          AgentState.idle,
          11,
          const AgentTools(AgentToolsStatus.connected),
        );
        await flush(tester);
        expect(find.byKey(Key('agent-tools-notice-${c.pane}')), findsNothing);
        expect(edge().top, before.top);
        expect(c.viewportTop, greaterThanOrEqualTo(edge().bottom));
      },
    );
  });

  group('open input', () {
    Future<Chat> openTool(
      WidgetTester tester, {
      required String subject,
      String? subjectInput,
      required List<AgentToolInput> input,
      bool clipped = false,
      AgentToolCategory category = AgentToolCategory.write,
      String title = 'write',
    }) async {
      final c = await openChat(tester);
      await c.emit([
        AgentEvent.tool(
          toolCallId: 't',
          title: title,
          category: category,
          subject: subject,
          state: AgentToolState.succeeded,
          input: input,
          inputClipped: clipped ? true : null,
          subjectInput: subjectInput,
          content: text('done'),
        ),
      ]);
      await tester.tap(c.header(c.tool('t')));
      await tester.pump();
      return c;
    }

    uiTest('an open OMP Write shows its content once and no path row', (
      tester,
    ) async {
      final content = lines(6);
      final c = await openTool(
        tester,
        subject: 'omp-readme.txt',
        subjectInput: 'path',
        input: [
          const AgentToolInput('path', 'omp-readme.txt'),
          AgentToolInput('content', content),
        ],
      );
      expect(c.inputRows('t'), [('content', content)]);
      final row = tester.widget<AgentToolInputRow>(
        find.descendant(
          of: c.block('t'),
          matching: find.byType(AgentToolInputRow),
        ),
      );
      expect(row.block, isTrue, reason: 'six lines show in their own block');
      expect(c.inBlock('t', 'done'), findsOneWidget);
    });

    uiTest('a Read with only its subject entry has no input part', (
      tester,
    ) async {
      final c = await openTool(
        tester,
        title: 'read',
        category: AgentToolCategory.read,
        subject: 'lib/a.dart',
        subjectInput: 'path',
        input: const [AgentToolInput('path', 'lib/a.dart')],
      );
      expect(c.inputRows('t'), isEmpty);
      expect(
        find.descendant(
          of: c.block('t'),
          matching: find.byKey(const Key('agent-tool-input')),
        ),
        findsNothing,
      );
    });

    uiTest('a Run keeps a working folder equal to its command', (tester) async {
      final c = await openTool(
        tester,
        title: 'pwd',
        category: AgentToolCategory.run,
        subject: 'pwd',
        subjectInput: 'command',
        input: const [
          AgentToolInput('command', 'pwd'),
          AgentToolInput('cwd', 'pwd'),
        ],
      );
      expect(c.inputRows('t'), [('cwd', 'pwd')]);
    });

    uiTest('a Write that empties a file keeps its empty content', (
      tester,
    ) async {
      final c = await openTool(
        tester,
        subject: 'a.txt',
        subjectInput: 'path',
        input: const [
          AgentToolInput('path', 'a.txt'),
          AgentToolInput('content', ''),
        ],
      );
      expect(c.inputRows('t'), [('content', '')]);
    });

    uiTest('a subject entry changed by redaction is shown', (tester) async {
      final c = await openTool(
        tester,
        subject: 'secret.txt',
        subjectInput: 'path',
        input: const [AgentToolInput('path', '<redacted>.txt')],
      );
      expect(c.inputRows('t'), [('path', '<redacted>.txt')]);
    });

    uiTest('without a subject entry every entry is shown', (tester) async {
      final c = await openTool(
        tester,
        title: 'Write',
        subject: 'a.txt',
        input: const [
          AgentToolInput('file_path', 'a.txt'),
          AgentToolInput('content', 'x'),
        ],
      );
      expect(c.inputRows('t'), [('file_path', 'a.txt'), ('content', 'x')]);
    });

    uiTest('two entries with the subject entry name are both shown', (
      tester,
    ) async {
      final c = await openTool(
        tester,
        subject: 'a.txt',
        subjectInput: 'path',
        input: const [
          AgentToolInput('path', 'a.txt'),
          AgentToolInput('path', 'a.txt'),
        ],
      );
      expect(c.inputRows('t'), [('path', 'a.txt'), ('path', 'a.txt')]);
    });

    uiTest('clipped input with nothing else left shows only the note', (
      tester,
    ) async {
      final c = await openTool(
        tester,
        subject: 'a.txt',
        subjectInput: 'path',
        input: const [AgentToolInput('path', 'a.txt')],
        clipped: true,
      );
      expect(c.inputRows('t'), isEmpty);
      expect(
        find.descendant(
          of: c.block('t'),
          matching: find.byKey(const Key('agent-tool-input-clipped')),
        ),
        findsOneWidget,
      );
    });

    uiTest('an open Run header shows its whole three-line command', (
      tester,
    ) async {
      final command = [
        'dart test ${'test/agent/codex_driver_test.dart ' * 8}',
        '  --reporter expanded',
        '  --concurrency 1',
      ].join('\n');
      final c = await openTool(
        tester,
        title: 'bash',
        category: AgentToolCategory.run,
        subject: command,
        subjectInput: 'command',
        input: [AgentToolInput('command', command)],
      );
      final subject = find.descendant(
        of: c.header(c.tool('t')),
        matching: find.byKey(const Key('agent-tool-subject')),
      );
      expect(tester.widget<SelectableText>(subject).data, command);
      final headerHeight = tester.getSize(c.header(c.tool('t'))).height;
      final lineHeight = KumikoTheme.of(tester.element(subject))
          .typography
          .agent
          .subject
          .fontSize!;
      expect(
        headerHeight,
        greaterThan(lineHeight * 3),
        reason: 'three lines and the wrapped first line show in full',
      );
      expect(c.inputRows('t'), isEmpty);
    });

    uiTest('a click on an open subject folds the item', (tester) async {
      final command = 'mise run test:fast ${'--verbose ' * 20}';
      final c = await openTool(
        tester,
        title: 'bash',
        category: AgentToolCategory.run,
        subject: command,
        subjectInput: 'command',
        input: [AgentToolInput('command', command)],
      );
      final subject = find.descendant(
        of: c.header(c.tool('t')),
        matching: find.byKey(const Key('agent-tool-subject')),
      );
      await tester.tapAt(
        tester.getRect(subject).topLeft + const Offset(20, 4),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pumpAndSettle();
      expect(c.link.folds.isOpen(c.tool('t')), isFalse);
    });

    uiTest('dragging across an open subject selects it and keeps it open', (
      tester,
    ) async {
      final command = 'mise run test:fast\n  --verbose\n  --no-cache';
      final c = await openTool(
        tester,
        title: 'bash',
        category: AgentToolCategory.run,
        subject: command,
        subjectInput: 'command',
        input: [AgentToolInput('command', command)],
      );
      final subject = find.descendant(
        of: c.header(c.tool('t')),
        matching: find.byKey(const Key('agent-tool-subject')),
      );
      final box = tester.getRect(subject);
      final gesture = await tester.startGesture(
        box.topLeft + const Offset(2, 4),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pump();
      await gesture.moveTo(box.topLeft + const Offset(80, 4));
      await tester.pump();
      await gesture.up();
      await tester.pump();
      final selection = tester
          .widget<EditableText>(
            find.descendant(of: subject, matching: find.byType(EditableText)),
          )
          .controller
          .selection;
      expect(selection.isCollapsed, isFalse);
      expect(c.link.folds.isOpen(c.tool('t')), isTrue);
      String? copied;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copied = (call.arguments as Map)['text'] as String?;
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      final modifier = defaultTargetPlatform == TargetPlatform.macOS
          ? LogicalKeyboardKey.metaLeft
          : LogicalKeyboardKey.controlLeft;
      await tester.sendKeyDownEvent(modifier);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
      await tester.sendKeyUpEvent(modifier);
      await tester.pump();
      expect(copied, command.substring(selection.start, selection.end));
    });
  });

  group('reading column', () {
    uiTest('a wide pane keeps the column at 760 and prose at 640', (
      tester,
    ) async {
      final c = await openChat(tester, size: const Size(3440, 1369));
      await c.emit([
        AgentEvent.text(AgentEventKind.agentText, '${'word ' * 400}\n\n'),
        run('r', output: 'ok', exitCode: 0),
      ]);
      final pane = tester.getRect(
        find.byKey(Key('agent-transcript-${c.pane}')),
      );
      expect(pane.width, greaterThan(LayoutGeometry.agentColumn + 400));
      final stack = tester.getRect(c.segment('r'));
      expect(stack.width, LayoutGeometry.agentColumn);
      expect(stack.center.dx, moreOrLessEquals(pane.center.dx, epsilon: 1));
      final prose = tester.getRect(find.byType(AgentMarkdownBlock).first);
      expect(prose.width, lessThanOrEqualTo(LayoutGeometry.agentProse));
      expect(prose.left, stack.left);
      final composer = tester.getRect(
        find.byKey(Key('agent-composer-${c.pane}')),
      );
      expect(composer.width, LayoutGeometry.agentColumn);
      expect(composer.center.dx, moreOrLessEquals(pane.center.dx, epsilon: 1));
    });

    uiTest('prose and output use their own theme styles', (tester) async {
      final c = await openChat(tester);
      await c.emit([
        AgentEvent.text(AgentEventKind.agentText, 'The tests pass.\n\n'),
        run('r', output: 'all green', exitCode: 0),
      ]);
      await tester.tap(c.header(c.tool('r')));
      await tester.pump();
      final theme = KumikoTheme.of(tester.element(c.block('r')));
      final roles = theme.typography.agent;
      final prose = resolvedStyle(
        tester,
        find.byType(AgentMarkdownBlock).first,
      );
      expect(prose.fontFamily, roles.prose.fontFamily);
      expect(prose.fontSize, roles.prose.fontSize);
      expect(prose.height, roles.prose.height);
      expect(prose.color, theme.text.primary);
      final output = find.descendant(
        of: c.block('r'),
        matching: find.byKey(const Key('agent-tool-output')),
      );
      final outputStyle = resolvedStyle(tester, output);
      expect(outputStyle.fontFamily, roles.output.fontFamily);
      expect(outputStyle.fontSize, roles.output.fontSize);
      expect(
        (tester
                    .widget<DecoratedBox>(
                      find
                          .descendant(
                            of: output,
                            matching: find.byType(DecoratedBox),
                          )
                          .first,
                    )
                    .decoration
                as BoxDecoration)
            .color,
        theme.surfaces.terminal,
      );
      final verb = resolvedStyle(
        tester,
        find.descendant(
          of: c.header(c.tool('r')),
          matching: find.byKey(const Key('agent-tool-verb')),
        ),
      );
      expect(verb.fontFamily, roles.verb.fontFamily);
      expect(verb.fontWeight, roles.verb.fontWeight);
    });

    uiTest('verbs and input names at their bounds fit a narrow pane', (
      tester,
    ) async {
      final c = await openChat(tester, size: const Size(900, 700));
      final verb = 'v' * maxAgentToolVerbBytes;
      final name = 'n' * maxAgentToolInputNameBytes;
      await c.emit([
        AgentEvent.tool(
          toolCallId: 'long',
          title: 'mcp tool',
          category: AgentToolCategory.mcp,
          verb: verb,
          subject: 'a subject',
          state: AgentToolState.succeeded,
          exitCode: 2,
          content: text(lines(30)),
          input: [AgentToolInput(name, 'a value')],
        ),
      ]);
      // Layout overflow fails the test through the framework's error hook.
      expect(tester.takeException(), isNull);
      await tester.tap(c.header(c.tool('long')));
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(c.inputRows('long'), [(name, 'a value')]);
      final block = tester.getRect(c.block('long'));
      final value = tester.getRect(
        find.descendant(
          of: c.block('long'),
          matching: find.text('a value', findRichText: true),
        ),
      );
      expect(value.width, greaterThan(0));
      expect(value.right, lessThanOrEqualTo(block.right));
    });

    uiTest('a long verb beside a long summary fits a narrow pane', (
      tester,
    ) async {
      final c = await openChat(tester, size: const Size(420, 700));
      c.rig.controller.setSidebarCollapsed(true);
      await flush(tester);
      await c.emit([
        AgentEvent.tool(
          toolCallId: 'wide',
          title: 'mcp tool',
          category: AgentToolCategory.mcp,
          verb: 'v' * maxAgentToolVerbBytes,
          subject: 'a subject',
          state: AgentToolState.failed,
          exitCode: 127,
          linesAdded: 123456789,
          linesRemoved: 987654321,
          content: [
            for (var i = 0; i < 12; i++)
              {
                'type': 'diff',
                'path': 'f$i.dart',
                'oldText': 'a',
                'newText': 'b',
              },
          ],
        ),
      ]);
      // Layout overflow fails the test through the framework's error hook.
      expect(tester.takeException(), isNull);
      final summary = tester.getRect(
        find.descendant(
          of: c.header(c.tool('wide')),
          matching: find.textContaining('exit 127', findRichText: true),
        ),
      );
      final verbBox = tester.getRect(
        find.descendant(
          of: c.block('wide'),
          matching: find.byKey(const Key('agent-tool-verb')),
        ),
      );
      // The verb takes only the room the summary leaves.
      expect(
        verbBox.right,
        lessThanOrEqualTo(summary.left),
        reason: '$verbBox $summary',
      );
    });

    uiTest('an open tool with no subject shows its whole verb', (tester) async {
      final c = await openChat(tester, size: const Size(900, 700));
      final verb = 'v' * maxAgentToolVerbBytes;
      await c.emit([
        AgentEvent.tool(
          toolCallId: 'bare',
          title: verb,
          category: AgentToolCategory.mcp,
          verb: verb,
          state: AgentToolState.succeeded,
          content: text(lines(30)),
        ),
      ]);
      RenderParagraph paragraph() => tester.renderObject(
        find.descendant(
          of: c.block('bare'),
          matching: find.byKey(const Key('agent-tool-verb')),
        ),
      );
      expect(paragraph().didExceedMaxLines, isTrue);
      await tester.tap(c.header(c.tool('bare')));
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(paragraph().didExceedMaxLines, isFalse);
      expect(
        paragraph().size.height,
        greaterThan(paragraph().preferredLineHeight),
      );
    });

    uiTest('turns are 32 apart, blocks 14, and tool lines at least 36', (
      tester,
    ) async {
      final c = await openChat(tester, size: const Size(3440, 1369));
      for (final turn in ['one', 'two']) {
        await c.emit([
          AgentEvent.text(AgentEventKind.user, 'question $turn'),
          AgentEvent.text(AgentEventKind.agentText, 'answer $turn\n\n'),
          run('r-$turn', output: 'ok', exitCode: 0),
          // A normal turn end draws nothing and takes no space.
          AgentEvent.turn('end_turn'),
        ]);
      }
      final users = find.byType(AgentUserMessage);
      final names = find.byType(AgentNameRow);
      final prose = find.byType(AgentMarkdownBlock);
      expect(users, findsNWidgets(2));
      expect(names, findsNWidgets(2));
      final user1 = tester.getRect(users.at(0));
      final name1 = tester.getRect(names.at(0));
      final prose1 = tester.getRect(prose.at(0));
      final tool1 = tester.getRect(c.segment('r-one'));
      final user2 = tester.getRect(users.at(1));
      expect(name1.top - user1.bottom, 14);
      expect(prose1.top - name1.bottom, 14);
      expect(tool1.top - prose1.bottom, 14);
      expect(user2.top - tool1.bottom, 32);
      expect(
        tester.getSize(c.header(c.tool('r-one'))).height,
        greaterThanOrEqualTo(LayoutGeometry.agentToolLine),
      );
      expect(user1.right, tool1.right);
      expect(
        user1.width,
        lessThanOrEqualTo(
          LayoutGeometry.agentColumn * LayoutGeometry.agentUserShare,
        ),
      );
    });

    uiTest('consecutive tool items share one surface', (tester) async {
      final c = await openChat(tester);
      await c.emit([
        run('a', output: 'ok', exitCode: 0),
        run('b', output: 'ok', exitCode: 0),
      ]);
      final a = tester.widget<AgentStackSegment>(c.segment('a'));
      final b = tester.widget<AgentStackSegment>(c.segment('b'));
      expect((a.first, a.last), (true, false));
      expect((b.first, b.last), (false, true));
      expect(
        tester.getRect(c.segment('b')).top,
        tester.getRect(c.segment('a')).bottom,
      );
    });
  });

  group('header row', () {
    Future<Chat> ompChat(
      WidgetTester tester, {
      List<String> capabilities = const [],
      Size size = const Size(1400, 900),
    }) async {
      final omp = _ompHost()
        ..startAgentAdapter = const AgentAdapter(
          name: 'omp-rpc',
          version: '19.8.6',
        )
        ..startAgentCapabilities = capabilities;
      final rig = await pumpRig(tester, omp, size: size);
      await tester.tap(find.byKey(const Key('add-tab')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('launch-omp')));
      await flush(tester);
      return Chat(rig, tester);
    }

    uiTest('a quiet OMP session shows one header row and no other lines', (
      tester,
    ) async {
      final c = await ompChat(tester);
      c.host.agentStateSource.add(
        AgentStateParams(
          sessionId: c.id,
          seq: 10,
          state: AgentState.idle,
          tools: const AgentTools(AgentToolsStatus.notYetUsed),
          delegated: const AgentDelegated(),
        ),
      );
      await flush(tester);
      expect(
        tester.widget<Text>(find.byKey(Key('agent-title-${c.pane}'))).data,
        'OMP · A',
      );
      expect(find.byKey(Key('agent-status-${c.pane}')), findsOneWidget);
      expect(c.details(), [
        ('omp-rpc 19.8.6', false),
        ('Tools not yet used', false),
        ('No subagents', false),
        ('No load or resume in 19.8.6', false),
      ]);
      expect(find.textContaining('Kumiko tools:'), findsNothing);
      expect(find.textContaining('Delegated activity'), findsNothing);
      expect(find.textContaining('decides when OMP asks'), findsNothing);
      expect(find.textContaining('Load:'), findsNothing);
      expect(find.byKey(Key('agent-tools-notice-${c.pane}')), findsNothing);
    });

    uiTest('the details button ends the header row at any width', (
      tester,
    ) async {
      for (final size in const [Size(1266, 713), Size(3440, 1369)]) {
        final c = await ompChat(tester, size: size);
        final header = tester.getRect(
          find.byKey(Key('agent-header-${c.pane}')),
        );
        final button = tester.getRect(
          find.byKey(Key('agent-details-button-${c.pane}')),
        );
        final space = KumikoTheme.of(
          tester.element(find.byKey(Key('agent-header-${c.pane}'))),
        ).spacing;
        expect(header.right - button.right, space.indent, reason: '$size');
      }
    });

    uiTest('active subagents show their counts', (tester) async {
      final c = await ompChat(tester);
      c.host.agentStateSource.add(
        AgentStateParams(
          sessionId: c.id,
          seq: 10,
          state: AgentState.idle,
          delegated: const AgentDelegated(
            activeChildren: 2,
            waitingRequests: 1,
          ),
        ),
      );
      await flush(tester);
      expect(c.details(), contains(('2 subagents working · 1 waiting', false)));
    });

    uiTest('counts and uncertainty show together, flags in warning', (
      tester,
    ) async {
      final c = await ompChat(tester);
      c.host.agentStateSource.add(
        AgentStateParams(
          sessionId: c.id,
          seq: 10,
          state: AgentState.idle,
          delegated: const AgentDelegated(
            nativeWork: true,
            childVisibilityUnavailable: true,
          ),
        ),
      );
      await flush(tester);
      final details = c.details();
      final at = details.indexOf(('0 subagents working · 0 waiting', false));
      expect(at, isNot(-1), reason: '$details');
      expect(details.sublist(at + 1, at + 3), [
        ('OMP may still be working', true),
        ('subagent activity unavailable', true),
      ]);
      final warning = tester
          .widget<Text>(
            find.descendant(
              of: find.byWidgetPredicate(
                (w) =>
                    w is AgentDetailItem &&
                    w.text == 'OMP may still be working',
              ),
              matching: find.byType(Text),
            ),
          )
          .style!
          .color;
      expect(
        warning,
        KumikoTheme.of(
          tester.element(find.byKey(Key('agent-details-${c.pane}'))),
        ).status.warning.foreground,
      );
    });

    uiTest('incomplete activity with a child warns before any notice', (
      tester,
    ) async {
      final c = await openChat(tester);
      c.host.agentStateSource.add(
        AgentStateParams(
          sessionId: c.id,
          seq: 10,
          state: AgentState.idle,
          delegated: const AgentDelegated(activeChildren: 1, incomplete: true),
        ),
      );
      await flush(tester);
      final details = c.details();
      final at = details.indexOf(('1 subagent working · 0 waiting', false));
      expect(at, isNot(-1), reason: '$details');
      expect(details[at + 1], ('incomplete', true));
      expect(
        c.link.transcript.entries.where((e) => e.kind == AgentEventKind.notice),
        isEmpty,
      );
    });

    uiTest('only the unavailable capability is named', (tester) async {
      final host = agentHost()
        ..startAgentAdapter = const AgentAdapter(name: 'acp', version: '1.2.0')
        ..startAgentCapabilities = const ['load'];
      final rig = await pumpRig(tester, host);
      await start(rig, tester);
      final c = Chat(rig, tester);
      final details = c.details().map((d) => d.$1);
      expect(details, contains('No resume in 1.2.0'));
      expect(details.where((d) => d.contains('load')), isEmpty);
    });

    uiTest('the details button opens by keyboard and Escape closes it', (
      tester,
    ) async {
      final c = await ompChat(tester);
      c.host.agentStateSource.add(
        AgentStateParams(
          sessionId: c.id,
          seq: 10,
          state: AgentState.idle,
          tools: const AgentTools(AgentToolsStatus.notYetUsed),
          delegated: const AgentDelegated(),
        ),
      );
      await flush(tester);
      final button = find.byKey(Key('agent-details-button-${c.pane}'));
      final panel = find.byKey(Key('agent-details-panel-${c.pane}'));
      bool focused() => Focus.of(
        tester.element(
          find.descendant(of: button, matching: find.byType(Icon)),
        ),
      ).hasPrimaryFocus;
      // Tab moves focus through the pane until it reaches the button.
      for (var i = 0; !focused(); i++) {
        if (i == 40) fail('Tab never reached the details button');
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
      }
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(panel, findsOneWidget);
      for (final line in [
        'omp-rpc 19.8.6',
        'Kumiko tools: not yet used',
        'Delegated activity: 0 active children, 0 waiting requests',
        'Load: unavailable for 19.8.6 · Resume: unavailable for 19.8.6',
      ]) {
        expect(
          find.descendant(of: panel, matching: find.text(line)),
          findsOneWidget,
          reason: line,
        );
      }
      expect(
        find.descendant(
          of: panel,
          matching: find.textContaining('decides when OMP asks'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: panel,
          matching: find.textContaining('does not sandbox OMP'),
        ),
        findsOneWidget,
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(panel, findsNothing);
      expect(focused(), isTrue);
      // A pointer passing over the still-focused button does not reopen it.
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: Offset.zero);
      await mouse.moveTo(tester.getCenter(button));
      await tester.pump();
      await mouse.moveTo(Offset.zero);
      await tester.pump();
      expect(panel, findsNothing);
      expect(focused(), isTrue);
    });

    uiTest('Escape closes a hover panel while the composer has focus', (
      tester,
    ) async {
      final c = await ompChat(tester);
      final button = find.byKey(Key('agent-details-button-${c.pane}'));
      final panel = find.byKey(Key('agent-details-panel-${c.pane}'));
      final field = find.descendant(
        of: find.byKey(Key('agent-composer-${c.pane}')),
        matching: find.byType(EditableText),
      );
      await tester.tap(field);
      await tester.pump();
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: Offset.zero);
      await mouse.moveTo(tester.getCenter(button));
      await tester.pump();
      expect(panel, findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(panel, findsNothing);
      expect(
        tester.widget<EditableText>(field).focusNode.hasPrimaryFocus,
        isTrue,
      );
      // Leaving and coming back shows it again.
      await mouse.moveTo(Offset.zero);
      await tester.pump();
      await mouse.moveTo(tester.getCenter(button));
      await tester.pump();
      expect(panel, findsOneWidget);
    });

    Future<Rect> openPanel(WidgetTester tester, Chat c) async {
      c.host.agentStateSource.add(
        AgentStateParams(
          sessionId: c.id,
          seq: 10,
          state: AgentState.idle,
          tools: const AgentTools(AgentToolsStatus.notYetUsed),
          delegated: const AgentDelegated(),
        ),
      );
      await flush(tester);
      await tester.tap(find.byKey(Key('agent-details-button-${c.pane}')));
      await tester.pump();
      final panel = find.byKey(Key('agent-details-panel-${c.pane}'));
      expect(panel, findsOneWidget);
      expect(tester.takeException(), isNull);
      return tester.getRect(panel);
    }

    uiTest('the details panel opens above the button in a bottom pane', (
      tester,
    ) async {
      final c = await ompChat(tester, size: const Size(1000, 560));
      // A terminal tab takes the OMP tab into a vertical split, which
      // stacks the panes with the moved tab below.
      final ompTab = c.rig.layout.tabs.single.id;
      await c.rig.controller.launchTerminal();
      await flush(tester);
      c.rig.controller.moveTabIntoSplit(ompTab, SplitDirection.vertical);
      await flush(tester);
      final button = tester.getRect(
        find.byKey(Key('agent-details-button-${c.pane}')),
      );
      expect(button.top, greaterThan(560 / 2), reason: 'a bottom pane');
      final panel = await openPanel(tester, c);
      final window = Offset.zero & const Size(1000, 560);
      expect(window.contains(panel.topLeft), isTrue, reason: '$panel');
      expect(window.contains(panel.bottomRight), isTrue, reason: '$panel');
      expect(panel.bottom, lessThanOrEqualTo(button.top));
    });

    uiTest('the details panel stays inside the window in a narrow left pane', (
      tester,
    ) async {
      final c = await ompChat(tester, size: const Size(440, 700));
      c.rig.controller.setSidebarCollapsed(true);
      // A horizontal split puts a terminal to the right of the OMP pane.
      await c.rig.controller.splitWithTerminal(
        c.pane,
        SplitDirection.horizontal,
      );
      await flush(tester);
      final pane = tester.getRect(find.byKey(Key('agent-header-${c.pane}')));
      expect(pane.left, lessThan(LayoutGeometry.agentDetailsWidth / 4));
      expect(pane.width, lessThan(LayoutGeometry.agentDetailsWidth));
      final panel = await openPanel(tester, c);
      expect(panel.left, greaterThanOrEqualTo(0));
      expect(panel.right, lessThanOrEqualTo(440));
      expect(panel.bottom, lessThanOrEqualTo(700));
    });

    uiTest('a click outside closes a panel opened by keyboard focus', (
      tester,
    ) async {
      final c = await ompChat(tester);
      final button = find.byKey(Key('agent-details-button-${c.pane}'));
      final panel = find.byKey(Key('agent-details-panel-${c.pane}'));
      bool focused() => Focus.of(
        tester.element(
          find.descendant(of: button, matching: find.byType(Icon)),
        ),
      ).hasPrimaryFocus;
      for (var i = 0; !focused(); i++) {
        if (i == 40) fail('Tab never reached the details button');
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
      }
      expect(panel, findsOneWidget);
      // The title is not focusable: the click leaves focus where it was.
      await tester.tap(find.byKey(Key('agent-title-${c.pane}')));
      await tester.pump();
      expect(panel, findsNothing);
    });

    uiTest('a narrow pane cuts the title and wraps the details whole', (
      tester,
    ) async {
      final host = linkWith(
        docOf([], selected: 'A'),
        records: [workspaceRecord('A', label: 'a-very-long-folder-name ' * 6)],
        hello: helloResult(capabilities: agentCapabilities),
      );
      final rig = await pumpRig(tester, host, size: const Size(1000, 713));
      await start(rig, tester);
      final c = Chat(rig, tester);
      host.agentState(
        c.id,
        AgentState.idle,
        10,
        const AgentTools(
          AgentToolsStatus.unavailable,
          reason: 'endpoint-unavailable: path too long',
        ),
      );
      await flush(tester);
      final header = tester.getRect(find.byKey(Key('agent-header-${c.pane}')));
      final title = find.byKey(Key('agent-title-${c.pane}'));
      expect(
        tester
            .renderObject<RenderParagraph>(
              find.descendant(of: title, matching: find.byType(RichText)),
            )
            .didExceedMaxLines,
        isTrue,
      );
      for (final key in [
        'agent-status-${c.pane}',
        'agent-details-button-${c.pane}',
      ]) {
        final rect = tester.getRect(find.byKey(Key(key)));
        expect(rect.left, greaterThanOrEqualTo(header.left), reason: key);
        expect(rect.right, lessThanOrEqualTo(header.right), reason: key);
      }
      final details = tester.getRect(
        find.byKey(Key('agent-details-${c.pane}')),
      );
      expect(details.top, greaterThanOrEqualTo(tester.getRect(title).bottom));
      final warning = find.byWidgetPredicate(
        (w) => w is AgentDetailItem && w.text == 'Tools unavailable',
      );
      expect(
        tester
            .renderObject<RenderParagraph>(
              find.descendant(of: warning, matching: find.byType(RichText)),
            )
            .didExceedMaxLines,
        isFalse,
      );
    });

    uiTest('tools unavailable warns and adds a notice with its reason', (
      tester,
    ) async {
      final c = await openChat(tester);
      c.host.agentState(
        c.id,
        AgentState.idle,
        10,
        const AgentTools(
          AgentToolsStatus.unavailable,
          reason: 'endpoint-unavailable: path too long',
        ),
      );
      await flush(tester);
      expect(c.details(), contains(('Tools unavailable', true)));
      expect(
        tester
            .widget<Text>(find.byKey(Key('agent-tools-notice-${c.pane}')))
            .data,
        'Kumiko tools unavailable: endpoint-unavailable: path too long',
      );
    });

    uiTest('a failed Continue still shows its own error', (tester) async {
      final c = await openChat(tester);
      c.host.agentExit(c.id, reason: AgentExitReason.ended);
      await flush(tester);
      c.host.agentContinueAnswers.add(
        resumeUnavailable('history-unavailable', detail: 'saved history gone'),
      );
      await tester.tap(find.byKey(Key('agent-continue-${c.pane}')));
      await flush(tester);
      expect(
        find.textContaining('history-unavailable', findRichText: true),
        findsWidgets,
      );
    });
  });
}

FakeHostLink _ompHost() {
  final host = FakeHostLink(
    hello: helloResult(
      capabilities: {
        Capability.workbench,
        Capability.projectFrame,
        Capability.terminal,
        Capability.agent,
        Capability.omp,
        Capability.ompHistory,
      },
    ),
  );
  host.records.add(workspaceRecord('A'));
  host.storedLayout = jsonOf(docOf([], selected: 'A'));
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
        profileName: 'Native OMP',
      ),
    ],
  );
  return host;
}
