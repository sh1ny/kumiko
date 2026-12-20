import 'dart:convert';

import 'package:host/src/agent/normalizer.dart';
import 'package:host/src/agent/tool_secret_redaction.dart';
import 'package:host/src/agent/transcript_fields.dart';
import 'package:host_protocol/host_protocol.dart';
import 'package:test/test.dart';

List<AgentEvent> events(Json update) => [
  for (final bytes in normalizeAcpUpdate(update))
    AgentEvent.fromJson(jsonDecode(utf8.decode(bytes.encode())) as Json),
];

/// Maps [update] on [route], or on a new route, where every call is unseen.
List<AgentEvent> mapped(
  Json update, {
  void Function()? omitted,
  TranscriptFieldsRoute? route,
}) => [
  for (final bytes in normalizeAcpUpdate(
    update,
    fields:
        route ??
        TranscriptFieldsRoute(
          redact: (text) => text,
          firstOmission: () {
            omitted?.call();
            return true;
          },
        ),
  ))
    AgentEvent.fromJson(jsonDecode(utf8.decode(bytes.encode())) as Json),
];
void main() {
  group('Claude informational messages', () {
    Json informational(String text, String level) => {
      'sessionUpdate': 'agent_message_chunk',
      'content': {'type': 'text', 'text': text},
      '_meta': {
        'claudeCode': {'kind': 'informational', 'level': level},
      },
    };

    test('become a notice without the bold label', () {
      final notice = events(
        informational('**Notice:** UserPromptSubmit says: hi\nmore', 'notice'),
      ).single;
      expect(notice.kind, AgentEventKind.notice);
      expect(notice.text, 'UserPromptSubmit says: hi\nmore');
      final info = events(informational('plain info', 'info')).single;
      expect(info.kind, AgentEventKind.notice);
      expect(info.text, 'plain info');
    });

    test('a warning keeps its level as plain text', () {
      final warning = events(
        informational('**Warning:** hook failed', 'warning'),
      ).single;
      expect(warning.kind, AgentEventKind.notice);
      expect(warning.text, 'Warning: hook failed');
    });

    test('other message chunks stay reply text', () {
      expect(
        events({
          'sessionUpdate': 'agent_message_chunk',
          'content': {'type': 'text', 'text': '**Notice:** a reply'},
          '_meta': {
            'claudeCode': {'kind': 'other'},
          },
        }).single.kind,
        AgentEventKind.agentText,
      );
    });
  });

  test('a title-only update of an other call replaces its verb', () {
    final route = TranscriptFieldsRoute(
      redact: (text) => text,
      firstOmission: () => true,
    );
    AgentEvent run(Json update) => AgentEvent.fromJson(
      jsonDecode(
        utf8.decode(normalizeAcpUpdate(update, fields: route).single.encode()),
      ) as Json,
    );
    final start = run({
      'sessionUpdate': 'tool_call',
      'toolCallId': 'o',
      'title': 'Preparing',
      'status': 'pending',
    });
    expect(start.category, AgentToolCategory.other);
    expect(start.verb, 'Preparing');
    final refined = run({
      'sessionUpdate': 'tool_call_update',
      'toolCallId': 'o',
      'title': 'Lookup',
    });
    expect(refined.category, isNull);
    expect(refined.verb, 'Lookup');
    // A recognized category keeps its own verb: a title-only update of a
    // read call sends none.
    run({
      'sessionUpdate': 'tool_call',
      'toolCallId': 'r',
      'title': 'Read a',
      'kind': 'read',
    });
    final read = run({
      'sessionUpdate': 'tool_call_update',
      'toolCallId': 'r',
      'title': 'Read b',
    });
    expect(read.verb, isNull);
  });

  test('an omitted other call leaves no identity in the route', () {
    final route = TranscriptFieldsRoute(
      redact: (text) => text,
      firstOmission: () => true,
    );
    final id = 'o' * (64 * 1024);
    final out = normalizeAcpUpdate({
      'sessionUpdate': 'tool_call',
      'toolCallId': id,
      'title': 'Preparing',
      'status': 'pending',
    }, fields: route).single;
    expect(utf8.decode(out.encode()), contains('notice'));
    expect(route.isSeen(id), false);
  });

  test('a call the desktop shows again keeps its category', () {
    final route = TranscriptFieldsRoute(
      redact: (text) => text,
      firstOmission: () => true,
    );
    void others(String prefix, int count) {
      for (var i = 0; i < count; i++) {
        mapped({
          'sessionUpdate': 'tool_call',
          'toolCallId': '$prefix$i',
          'title': 'Other $i',
        }, route: route);
      }
    }

    Json read(String kind) => {
      'sessionUpdate': kind,
      'toolCallId': 'read',
      'title': 'Read a',
      'kind': 'read',
    };
    mapped(read('tool_call'), route: route);
    // The desktop drops the read call's entry, then makes a new one for its
    // next event, and keeps it through maxAgentTranscriptEntries - 1 more.
    others('a', maxAgentTranscriptEntries);
    mapped(read('tool_call_update'), route: route);
    others('b', maxAgentTranscriptEntries - 1);
    final late = mapped({
      'sessionUpdate': 'tool_call_update',
      'toolCallId': 'read',
      'status': 'completed',
    }, route: route).single;
    expect(late.category, isNull);
    expect(late.verb, isNull);
    expect(late.state, AgentToolState.succeeded);
  });

  test('the route forgets a call only after twice the entry limit', () {
    final route = TranscriptFieldsRoute(
      redact: (text) => text,
      firstOmission: () => true,
    );
    mapped({
      'sessionUpdate': 'tool_call',
      'toolCallId': 'read',
      'title': 'Read a',
      'kind': 'read',
    }, route: route);
    for (var i = 1; i < 2 * maxAgentTranscriptEntries; i++) {
      mapped({
        'sessionUpdate': 'tool_call',
        'toolCallId': 'o$i',
        'title': 'Other $i',
      }, route: route);
    }
    expect(route.isSeen('read'), true);
    mapped({
      'sessionUpdate': 'tool_call',
      'toolCallId': 'last',
      'title': 'Last',
    }, route: route);
    expect(route.isSeen('read'), false);
  });

  test('a late tool_call of a known call keeps its category', () {
    final route = TranscriptFieldsRoute(
      redact: (text) => text,
      firstOmission: () => true,
    );
    final first = mapped({
      'sessionUpdate': 'tool_call_update',
      'toolCallId': 'r',
      'title': 'Read a',
      'kind': 'read',
    }, route: route).single;
    expect(first.category, AgentToolCategory.read);
    final late = mapped({
      'sessionUpdate': 'tool_call',
      'toolCallId': 'r',
      'title': 'Read b',
    }, route: route).single;
    expect(late.category, isNull);
    expect(late.verb, isNull);
  });

  test('a first-seen update without a kind gets the defaults', () {
    final route = TranscriptFieldsRoute(
      redact: (text) => text,
      firstOmission: () => true,
    );
    AgentEvent run(Json update) => AgentEvent.fromJson(
      jsonDecode(
        utf8.decode(normalizeAcpUpdate(update, fields: route).single.encode()),
      ) as Json,
    );
    final first = run({
      'sessionUpdate': 'tool_call_update',
      'toolCallId': 'u',
      'title': 'Preparing',
      'status': 'in_progress',
    });
    expect(first.category, AgentToolCategory.other);
    expect(first.verb, 'Preparing');
    // Seen now: a later sparse update sends no category, and its title is
    // the verb of an other call.
    final later = run({
      'sessionUpdate': 'tool_call_update',
      'toolCallId': 'u',
      'title': 'Lookup',
    });
    expect(later.category, isNull);
    expect(later.verb, 'Lookup');
  });

  test('a cut diff item is marked only for an agent-transcript-v1 desktop', () {
    final update = {
      'sessionUpdate': 'tool_call',
      'toolCallId': 't',
      'title': 'Edit',
      'kind': 'edit',
      'status': 'completed',
      'content': [
        {'type': 'diff', 'path': 'a', 'oldText': 'one\n', 'newText': 'two\n'},
        {
          'type': 'diff',
          'path': 'b',
          'oldText': 'x' * (64 * 1024),
          'newText': 'y',
        },
      ],
    };
    final newer = mapped(update).single;
    expect(newer.content.first['truncated'], isNull);
    expect(newer.content.last['truncated'], isTrue);
    final older = events(update).single;
    expect(older.toJson()['contentTruncated'], isTrue);
    expect(
      older.content.map((item) => item['truncated']),
      everyElement(isNull),
    );
  });

  for (final entry in {
    'user_message_chunk': AgentEventKind.user,
    'agent_message_chunk': AgentEventKind.agentText,
    'agent_thought_chunk': AgentEventKind.thought,
  }.entries) {
    test('${entry.key} maps text including load replay', () {
      final result = events({
        'sessionUpdate': entry.key,
        'content': {'type': 'text', 'text': '猫'},
        'future': true,
      });
      expect(result.single.kind, entry.value);
      expect(result.single.text, '猫');
    });
  }
  test(
    'tool_call then updates map to tool/toolUpdate with status and diff',
    () {
      final tool = events({
        'sessionUpdate': 'tool_call',
        'toolCallId': 'opaque',
        'title': 'Edit lib/a.dart',
        'kind': 'edit',
        'status': 'pending',
        'rawInput': {'ignored': 'not reviewed'},
        'locations': [
          {'path': 'lib/a.dart', 'line': 1},
        ],
      }).single;
      final update = events({
        'sessionUpdate': 'tool_call_update',
        'toolCallId': 'opaque',
        'status': 'completed',
        'content': [
          {
            'type': 'content',
            'content': {'type': 'text', 'text': 'done'},
          },
          {
            'type': 'diff',
            'path': 'lib/a.dart',
            'oldText': 'old',
            'newText': 'new',
          },
          {'type': 'terminal', 'terminalId': 'opaque-terminal'},
        ],
      }).single;
      expect(tool.kind, AgentEventKind.tool);
      expect(tool.title, 'Edit lib/a.dart');
      expect(tool.locations.single['path'], 'lib/a.dart');
      expect(update.kind, AgentEventKind.toolUpdate);
      expect(update.toolCallId, tool.toolCallId);
      expect(update.status, 'completed');
      expect(update.content.map((e) => e['type']), [
        'content',
        'diff',
        'terminal',
      ]);
      expect(update.content[1]['newText'], 'new');
      expect(update.toJson().containsKey('title'), isFalse);
      expect(update.toJson().containsKey('locations'), isFalse);
      expect(tool.toJson().containsKey('rawInput'), isFalse);
    },
  );
  test('plan entries retain content priority status', () {
    final entry = {'content': 'Check', 'priority': 'high', 'status': 'pending'};
    expect(
      events({
        'sessionUpdate': 'plan',
        'entries': [entry],
      }).single.entries,
      [entry],
    );
  });
  test(
    'an unknown sessionUpdate kind yields no event; later chunks still arrive',
    () {
      expect(events({'sessionUpdate': 'future', 'blob': 'ignored'}), isEmpty);
      expect(
        events({
          'sessionUpdate': 'agent_message_chunk',
          'content': {'type': 'text', 'text': 'later'},
        }).single.text,
        'later',
      );
    },
  );
  test('escaped text preserves the raw cap encoded event limits and truncation marker', () {
    final content = <String, Object?>{
      'type': 'text',
      'text': '\u0001' * (maxAgentTextChunkBytes + 1),
    };
    final normalized = normalizeAcpUpdate({
      'sessionUpdate': 'agent_message_chunk',
      'content': content,
    });
    final decoder = AgentEventDecoder();
    var textBytes = 0;
    AgentEvent? last;
    for (final line in normalized) {
      expect(line.bytes, lessThanOrEqualTo(maxAgentTextEventBytes + 1));
      for (final event in decoder.add(line.encode())) {
        expect(event.text!.runes.every((r) => r == 1), isTrue);
        textBytes += event.text!.length;
        last = event;
      }
    }
    decoder.close();
    expect(textBytes, maxAgentTextChunkBytes);
    expect(last!.truncated, isTrue);
  });
  test('codec bounds split text truncate tool content and plans', () {
    final text = events({
      'sessionUpdate': 'agent_message_chunk',
      'content': {'type': 'text', 'text': 'x' * (maxAgentTextChunkBytes + 1)},
    });
    expect(text.map((e) => e.text!).join().length, maxAgentTextChunkBytes);
    expect(text.last.truncated, isTrue);
    final tool = events({
      'sessionUpdate': 'tool_call',
      'toolCallId': 't',
      'content': [
        {
          'type': 'content',
          'content': {'type': 'text', 'text': '\u0000' * 100000},
        },
      ],
    }).single;
    expect(tool.truncated, isTrue);
    expect(
      utf8.encode(jsonEncode(tool.content.single)).length,
      lessThanOrEqualTo(maxAgentToolItemBytes),
    );
    final plan = events({
      'sessionUpdate': 'plan',
      'entries': List.generate(
        257,
        (_) => {'content': 'x', 'priority': 'high', 'status': 'pending'},
      ),
    }).single;
    expect(plan.entries, hasLength(256));
    expect(plan.omittedItems, 1);
  });

  group('normalized fields under agent-transcript-v1', () {
    test('ACP edit with one location maps to edit, its path and running', () {
      final event = mapped({
        'sessionUpdate': 'tool_call',
        'toolCallId': 'call-1',
        'title': 'Edit lib/a.dart',
        'kind': 'edit',
        'status': 'pending',
        'locations': [
          {'path': 'lib/a.dart'},
        ],
      }).single;
      expect(event.category, AgentToolCategory.edit);
      expect(event.subject, 'lib/a.dart');
      expect(event.state, AgentToolState.running);
      expect(event.status, 'pending');
      expect(event.verb, isNull);
    });

    test(
      'ACP read with three locations takes the first as subject and keeps all',
      () {
        final event = mapped({
          'sessionUpdate': 'tool_call',
          'toolCallId': 'call-2',
          'title': 'Read files',
          'kind': 'read',
          'status': 'in_progress',
          'rawInput': {'file_path': 'lib/a.dart', 'limit': 20},
          'locations': [
            {'path': 'lib/a.dart'},
            {'path': 'lib/b.dart'},
            {'path': 'lib/c.dart'},
          ],
        }).single;
        expect(event.category, AgentToolCategory.read);
        expect(event.subject, 'lib/a.dart');
        expect(event.locations.map((l) => l['path']), [
          'lib/a.dart',
          'lib/b.dart',
          'lib/c.dart',
        ]);
        expect(
          [for (final e in event.input!) (e.name, e.value)],
          [('file_path', 'lib/a.dart'), ('limit', '20')],
        );
      },
    );

    test(
      'ACP first event without kind maps to other with the title as verb',
      () {
        final route = TranscriptFieldsRoute(
          redact: (text) => text,
          firstOmission: () => true,
        );
        final event = mapped({
          'sessionUpdate': 'tool_call',
          'toolCallId': 'call-3',
          'title': 'Thinking tool',
          'status': 'pending',
        }, route: route).single;
        expect(event.category, AgentToolCategory.other);
        expect(event.verb, 'Thinking tool');
        expect(event.subject, isNull);
        expect(event.input, isNull);
        final later = mapped({
          'sessionUpdate': 'tool_call_update',
          'toolCallId': 'call-3',
          'status': 'completed',
        }, route: route).single;
        expect(later.category, isNull);
        expect(later.verb, isNull);
        expect(later.state, AgentToolState.succeeded);
      },
    );

    test('ACP first event with status queued carries no state', () {
      final event = mapped({
        'sessionUpdate': 'tool_call',
        'toolCallId': 'call-4',
        'title': 'Run',
        'kind': 'execute',
        'status': 'queued',
      }).single;
      expect(event.state, isNull);
      expect(event.status, 'queued');
      expect(event.category, AgentToolCategory.run);
    });

    test(
      'ACP call first seen through a statusless update carries no state',
      () {
        final event = mapped({
          'sessionUpdate': 'tool_call_update',
          'toolCallId': 'call-5',
          'title': 'Read lib/a.dart',
          'kind': 'read',
        }).single;
        expect(event.kind, AgentEventKind.toolUpdate);
        expect(event.state, isNull);
        expect(event.category, AgentToolCategory.read);
      },
    );

    test('70 KiB ACP status clamps to 64 B with no state', () {
      final event = mapped({
        'sessionUpdate': 'tool_call',
        'toolCallId': 'call-6',
        'title': 'Odd',
        'kind': 'read',
        'status': 's' * (70 * 1024),
      }).single;
      expect(event.kind, AgentEventKind.tool);
      expect(event.status, 's' * 64);
      expect(event.state, isNull);
    });

    test('ACP diff content carries counts in the texts format', () {
      final event = mapped({
        'sessionUpdate': 'tool_call_update',
        'toolCallId': 'call-7',
        'status': 'completed',
        'content': [
          {
            'type': 'diff',
            'path': 'lib/a.dart',
            'oldText': 'a\nb',
            'newText': 'a\nc\nd',
          },
        ],
      }).single;
      expect(event.linesAdded, 2);
      expect(event.linesRemoved, 1);
      expect(event.diffFormat, AgentDiffFormat.texts);
    });

    test('ACP input is redacted before its bounds', () {
      final secret = 'kumiko-run-secret-${'s' * 300}';
      final event = AgentEvent.fromJson(
        jsonDecode(
          utf8.decode(
            normalizeAcpUpdate(
              {
                'sessionUpdate': 'tool_call',
                'toolCallId': 'call-secret',
                'title': 'Run',
                'kind': 'execute',
                'rawInput': {'p$secret': 'echo $secret'},
              },
              fields: TranscriptFieldsRoute(
                redact: (text) => redactToolSecrets(text, [secret]),
                firstOmission: () => true,
              ),
            ).single.encode(),
          ),
        ) as Json,
      );
      expect(event.input!.single.name, 'p<redacted>');
      expect(event.input!.single.value, 'echo <redacted>');
      expect(event.inputClipped, isFalse);
    });

    test('cut ACP diff keeps counts of the whole native diff', () {
      final old = [for (var i = 0; i < 900; i++) 'old $i'].join('\n');
      final next = [for (var i = 0; i < 900; i++) 'new $i ${'w' * 80}']
          .join('\n');
      final native = {
        'type': 'diff',
        'path': 'lib/a.dart',
        'oldText': old,
        'newText': next,
      };
      final event = mapped({
        'sessionUpdate': 'tool_call_update',
        'toolCallId': 'call-cut',
        'status': 'completed',
        'content': [native],
      }).single;
      expect(
        utf8.encode(jsonEncode(event.content)).length,
        lessThan(utf8.encode(jsonEncode([native])).length),
      );
      expect(event.toJson()['contentTruncated'], isTrue);
      expect(event.linesAdded, 900);
      expect(event.linesRemoved, 900);
      expect(event.diffFormat, AgentDiffFormat.texts);
    });

    test('an oversized ACP identity is omitted with a notice', () {
      var notes = 0;
      final result = mapped({
        'sessionUpdate': 'tool_call',
        'toolCallId': 'i' * 5000,
        'title': 'Read',
      }, omitted: () => notes++);
      expect(result.single.kind, AgentEventKind.notice);
      expect(notes, 1);
    });

    test('without the capability ACP tool events are as before', () {
      final update = {
        'sessionUpdate': 'tool_call',
        'toolCallId': 'call-8',
        'title': 'Edit lib/a.dart',
        'kind': 'edit',
        'status': 'pending',
        'rawInput': {'path': 'lib/a.dart'},
      };
      final event = events(update).single;
      for (final key in ['category', 'state', 'subject', 'input', 'verb']) {
        expect(event.toJson().containsKey(key), isFalse, reason: key);
      }
    });
  });
}
