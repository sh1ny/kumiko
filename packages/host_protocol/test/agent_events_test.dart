import 'dart:convert';

import 'package:host_protocol/host_protocol.dart';
import 'package:test/test.dart';

List<AgentEvent> _round(AgentEvent event) {
  final decoder = AgentEventDecoder();
  final result = [
    for (final bytes in encodeAgentEvent(event)) ...decoder.add(bytes),
  ];
  decoder.close();
  return result;
}

void main() {
  test(
    'newline-delimited JSON round-trip of each kind without loss below bounds',
    () {
      final events = [
        AgentEvent.text(AgentEventKind.user, 'prompt\n😀'),
        AgentEvent.text(AgentEventKind.agentText, 'hello'),
        AgentEvent.text(AgentEventKind.thought, 'thinking'),
        AgentEvent.tool(
          toolCallId: 't',
          title: 'read',
          status: 'pending',
          content: [
            {'type': 'text', 'text': 'value'},
          ],
          locations: [
            {'path': '/a', 'line': 2},
          ],
        ),
        AgentEvent.tool(
          toolCallId: 't',
          update: true,
          status: 'completed',
          content: [
            {'type': 'diff', 'path': '/a', 'oldText': 'a', 'newText': 'b'},
          ],
        ),
        AgentEvent.plan([
          {'content': 'one', 'priority': 'high', 'status': 'pending'},
        ]),
        AgentEvent.notice('warning'),
        AgentEvent.replay(AgentReplayPhase.start),
        AgentEvent.replay(AgentReplayPhase.end),
        AgentEvent.turn('end_turn'),
      ];
      for (final event in events) {
        final encoded = encodeAgentEvent(event).toList();
        expect(encoded.single.last, 10);
        expect(_round(event).single.toJson(), event.toJson());
      }
    },
  );

  test(
    'text over64KiB encoded splits on code points with escaping counted',
    () {
      for (final unit in ['😀值', '"\n\t\u0000\\']) {
        final text = unit * 20000;
        final event = AgentEvent.text(AgentEventKind.agentText, text);
        final frames = encodeAgentEvent(event).toList();
        expect(frames.length, greaterThan(1));
        for (final line in frames) {
          expect(line.length - 1, lessThanOrEqualTo(64 * 1024));
          expect(utf8.decode(line), isNot(contains('�')));
        }
        expect(_round(event).map((e) => e.text).join(), text);
      }
    },
  );

  test('all text kinds preserve empty and exact boundary chunks', () {
    for (final kind in [
      AgentEventKind.user,
      AgentEventKind.agentText,
      AgentEventKind.thought,
    ]) {
      for (final text in ['', 'a' * 65536, '值' * 20000]) {
        final events = _round(AgentEvent.text(kind, text));
        expect(events.map((e) => e.text).join(), text);
        expect(events.any((e) => e.truncated), isFalse);
      }
    }
  });

  test('one adapter text chunk capped at1MiB with truncated marker', () {
    final result = _round(
      AgentEvent.text(AgentEventKind.thought, '😀' * (300 * 1024)),
    );
    expect(utf8.encode(result.map((e) => e.text).join()).length, 1024 * 1024);
    expect(result.last.truncated, isTrue);
    expect(result.every((e) => e.kind == AgentEventKind.thought), isTrue);
  });

  test('tool content over the bound is truncated with truncated true within256KiB encoded', () {
    final event = AgentEvent.tool(
      toolCallId: 't',
      title: 'output',
      content: [
        for (var i = 0; i < 10; i++)
          {'type': 'text', 'text': '$i${'"\n😀' * 40000}'},
      ],
      locations: [
        for (var i = 0; i < 70; i++) {'path': '/$i'},
      ],
    );
    final lines = encodeAgentEvent(event).toList();
    expect(lines.single.length - 1, lessThanOrEqualTo(256 * 1024));
    final back = _round(event).single;
    expect(back.truncated, isTrue);
    expect(back.toJson()['contentTruncated'], isTrue);
    expect(back.toJson()['locationsTruncated'], isTrue);
    expect(back.omittedItems, greaterThan(0));
    expect(back.content.length + back.omittedItems, 10);
    for (var i = 0; i < back.content.length; i++) {
      expect(
        utf8.encode(jsonEncode(back.content[i])).length,
        lessThanOrEqualTo(64 * 1024),
      );
      expect(back.content[i]['text'] as String, startsWith('$i'));
    }
    expect(back.locations, hasLength(64));
    expect(_round(AgentEvent.notice('later')).single.text, 'later');
  });

  test(
    'without the item mark a cut item is encoded as older desktops know it',
    () {
      final event = AgentEvent.tool(
        toolCallId: 't',
        title: 'Edit',
        content: [
          {
            'type': 'diff',
            'path': 'b',
            'oldText': 'x' * (64 * 1024),
            'newText': 'y',
          },
        ],
      );
      final legacy = encodeAgentEvent(event).single;
      final cut =
          ((jsonDecode(utf8.decode(legacy)) as Json)['content']! as List)[0]
              as Json;
      // The old text fills the whole item bound, in order, and no byte is
      // reserved for a mark.
      final skeleton = jsonEncode({
        'type': 'diff',
        'path': 'b',
        'oldText': '',
        'newText': '',
      });
      expect(cut, {
        'type': 'diff',
        'path': 'b',
        'oldText': 'x' * (64 * 1024 - skeleton.length),
        'newText': '',
      });
      expect(jsonEncode(cut).length, 64 * 1024);
      final marked = encodeAgentEvent(event, markCutItems: true).single;
      final markedItem =
          ((jsonDecode(utf8.decode(marked)) as Json)['content']! as List)[0]
              as Json;
      expect(markedItem['truncated'], isTrue);
      expect(
        (markedItem['oldText'] as String).length,
        lessThan((cut['oldText'] as String).length),
      );
      expect(utf8.decode(legacy), contains('"contentTruncated":true'));
    },
  );

  test('only the cut item of a tool event is marked truncated', () {
    final event = AgentEvent.tool(
      toolCallId: 't',
      title: 'Edit',
      content: [
        {'type': 'diff', 'path': 'a', 'oldText': 'one\n', 'newText': 'two\n'},
        {
          'type': 'diff',
          'path': 'b',
          'oldText': 'x' * (64 * 1024),
          'newText': 'y',
        },
      ],
    );
    final back = AgentEventDecoder()
        .add(encodeAgentEvent(event, markCutItems: true).single)
        .single;
    expect(back.toJson()['contentTruncated'], isTrue);
    expect(back.content.first, {
      'type': 'diff',
      'path': 'a',
      'oldText': 'one\n',
      'newText': 'two\n',
    });
    final cut = back.content.last;
    expect(cut['truncated'], isTrue);
    expect(cut['path'], 'b');
    expect(utf8.encode(jsonEncode(cut)).length, lessThanOrEqualTo(64 * 1024));
    // Encoding the received event again keeps both items as they are.
    expect(_round(back).single.content, back.content);
  });

  test('a terminal id is never cut: its item is kept whole or omitted', () {
    final long = 't' * (64 * 1024);
    final event = AgentEvent.tool(
      toolCallId: 't',
      title: 'Run',
      content: [
        {'type': 'terminal', 'terminalId': 'short'},
        {'type': 'terminal', 'terminalId': long},
      ],
    );
    final back = AgentEventDecoder().add(encodeAgentEvent(event).single).single;
    expect(back.content, [
      {'type': 'terminal', 'terminalId': 'short'},
    ]);
    expect(back.toJson()['omittedItems'], 1);
  });

  test('locations-only truncation stays distinct from complete content through re-encoding', () {
    final back = _round(
      AgentEvent.tool(
        toolCallId: 'located',
        content: [
          {'type': 'text', 'text': 'complete content'},
        ],
        locations: [
          for (var i = 0; i < 65; i++) {'path': 'file-$i.dart'},
        ],
      ),
    ).single;
    expect(back.locations, hasLength(64));
    expect(back.content.single['text'], 'complete content');
    expect(back.truncated, isTrue);
    expect(back.toJson()['locationsTruncated'], isTrue);
    expect(back.toJson()['contentTruncated'], isNot(true));
    expect(back.omittedItems, 0);
    expect(_round(back).single.toJson(), back.toJson());
  });

  test(
    'exactly fitting tool event does not reserve unnecessary loss markers',
    () {
      final empty = AgentEvent.tool(
        toolCallId: 't',
        title: '',
        content: [
          {'type': 'text', 'text': 'keep'},
        ],
      );
      final padding =
          maxAgentEventBytes - utf8.encode(jsonEncode(empty.toJson())).length;
      final event = AgentEvent.tool(
        toolCallId: 't',
        title: 'a' * padding,
        content: [
          {'type': 'text', 'text': 'keep'},
        ],
      );
      final encoded = encodeAgentEvent(event).single;
      expect(encoded.length - 1, maxAgentEventBytes);
      final back = _round(event).single;
      expect(back.kind, AgentEventKind.tool);
      expect(back.content.single['text'], 'keep');
      expect(back.truncated, isFalse);
      expect(back.omittedItems, 0);
    },
  );

  test('plan clamps256 entries of1KiB and cuts under total cap in order', () {
    final back = _round(
      AgentEvent.plan([
        for (var i = 0; i < 300; i++)
          {'content': '$i${'"\n' * 1024}', 'status': 'pending'},
      ]),
    ).single;
    expect(back.entries.length, lessThanOrEqualTo(256));
    expect(back.entries.length + back.omittedItems, 300);
    expect(back.truncated, isTrue);
    for (var i = 0; i < back.entries.length; i++) {
      expect(
        utf8.encode(jsonEncode(back.entries[i])).length,
        lessThanOrEqualTo(1024),
      );
      expect(back.entries[i]['content'] as String, startsWith('$i'));
      expect(back.entries[i]['status'], 'pending');
    }
    expect(
      encodeAgentEvent(back).single.length - 1,
      lessThanOrEqualTo(256 * 1024),
    );
  });

  test('oversized metadata becomes bounded notice never session failure', () {
    for (final event in [
      AgentEvent.tool(toolCallId: 'x' * (300 * 1024), content: const []),
      AgentEvent.tool(
        toolCallId: 't',
        locations: [
          {'path': 'x' * (300 * 1024)},
        ],
      ),
      AgentEvent.turn('x' * (300 * 1024)),
    ]) {
      final back = _round(event).single;
      expect(back.kind, AgentEventKind.notice);
      expect(back.text, contains('too large'));
      expect(back.truncated, isTrue);
    }
  });

  test('decoder handles partial lines UTF8 and multiple events per frame', () {
    final bytes = [
      ...encodeAgentEvent(AgentEvent.text(AgentEventKind.user, '😀\n值')).single,
      ...encodeAgentEvent(AgentEvent.turn('cancelled')).single,
    ];
    final decoder = AgentEventDecoder();
    final events = <AgentEvent>[];
    for (final byte in bytes) {
      events.addAll(decoder.add([byte]));
    }
    decoder.close();
    expect(events.map((e) => e.kind), [
      AgentEventKind.user,
      AgentEventKind.turn,
    ]);
    expect(events.first.text, '😀\n值');
  });

  test('desktop decoder rejects malformed unknown and incomplete events', () {
    for (final line in [
      '[]\n',
      '{}\n',
      '{"kind":"alien"}\n',
      '{"kind":"agentText","text":3}\n',
      '{"kind":"tool","toolCallId":"t","contentTruncated":"yes"}\n',
      '{"kind":"toolUpdate","toolCallId":"t","locationsTruncated":1}\n',
      'not json\n',
    ]) {
      expect(
        () => AgentEventDecoder().add(utf8.encode(line)),
        throwsFormatException,
      );
    }
    expect(() => AgentEventDecoder().add([0xff, 10]), throwsFormatException);
    final partial = AgentEventDecoder()..add(utf8.encode('{"kind":'));
    expect(partial.close, throwsFormatException);
  });

  test(
    'desktop decoder rejects host violations of per-kind normalized bounds',
    () {
      for (final json in <Json>[
        {'kind': 'agentText', 'text': 'a' * 65536},
        {
          'kind': 'tool',
          'toolCallId': 't',
          'content': [
            {'text': 'a' * 65536},
          ],
        },
        {
          'kind': 'toolUpdate',
          'toolCallId': 't',
          'locations': List.filled(65, {'path': '/a'}),
        },
        {
          'kind': 'plan',
          'entries': List.filled(257, {'content': 'a'}),
        },
        {
          'kind': 'plan',
          'entries': [
            {'content': 'a' * 1024},
          ],
        },
        {'kind': 'notice', 'text': 'x', 'truncated': 'yes'},
        {
          'kind': 'tool',
          'toolCallId': 't',
          'content': [3],
        },
      ]) {
        expect(
          () => AgentEventDecoder().add(utf8.encode('${jsonEncode(json)}\n')),
          throwsFormatException,
        );
      }
    },
  );

  test('desktop decoder refuses oversized line with bounded reassembly', () {
    final decoder = AgentEventDecoder();
    decoder.add(utf8.encode(' ' * (256 * 1024)));
    expect(
      () => decoder.add(List.filled(64 * 1024, 32)),
      throwsFormatException,
    );
    expect(decoder.bufferedBytes, lessThanOrEqualTo(256 * 1024 + 64 * 1024));
    final oversized = utf8.encode(
      '${jsonEncode({'kind': 'notice', 'text': 'a' * (256 * 1024)})}\n',
    );
    expect(() => AgentEventDecoder().add(oversized), throwsFormatException);
  });

  group('normalized transcript fields', () {
    Json? decodeLine(List<int> bytes) => jsonDecode(utf8.decode(bytes)) as Json;

    test('tool event keeps native status beside state', () {
      final event = AgentEvent.tool(
        toolCallId: 'omp-tool-1',
        update: true,
        status: 'completed',
        state: AgentToolState.succeeded,
      );
      final decoded = _round(event).single;
      expect(decoded.status, 'completed');
      expect(decoded.state, AgentToolState.succeeded);
      expect(decoded.toJson()['state'], 'succeeded');
    });

    test('absent exit code sends no exitCode key', () {
      final event = AgentEvent.tool(
        toolCallId: 'cmd',
        update: true,
        status: 'completed',
        category: AgentToolCategory.run,
        state: AgentToolState.succeeded,
      );
      final wire = decodeLine(encodeAgentEvent(event).single)!;
      expect(wire.containsKey('exitCode'), isFalse);
      expect(_round(event).single.exitCode, isNull);
    });

    test('unknown state value is treated as absent', () {
      final decoder = AgentEventDecoder();
      final events = decoder.add(
        utf8.encode(
          '${jsonEncode({'kind': 'tool', 'toolCallId': 't', 'title': 'Read lib/a.dart', 'state': 'paused', 'category': 'read'})}\n'
          '${jsonEncode({'kind': 'agentText', 'text': 'after'})}\n',
        ),
      );
      expect(events, hasLength(2));
      expect(events.first.state, isNull);
      expect(events.first.toJson().containsKey('state'), isFalse);
      expect(events.first.title, 'Read lib/a.dart');
      expect(events.first.category, AgentToolCategory.read);
      expect(events.last.text, 'after');
    });

    test('string input is ignored and the event is kept', () {
      final decoder = AgentEventDecoder();
      final events = decoder.add(
        utf8.encode(
          '${jsonEncode({'kind': 'toolUpdate', 'toolCallId': 't', 'input': 'path=lib/a.dart', 'inputClipped': 'yes', 'subject': 'lib/a.dart', 'exitCode': '0', 'linesAdded': -1, 'diffFormat': 'patch'})}\n'
          '${jsonEncode({
            'kind': 'tool',
            'toolCallId': 'u',
            'input': [
              {'name': 'path'},
            ],
          })}\n'
          '${jsonEncode({'kind': 'notice', 'text': 'later'})}\n',
        ),
      );
      expect(events, hasLength(3));
      final first = events.first;
      expect(first.input, isNull);
      expect(first.inputClipped, isFalse);
      expect(first.subject, 'lib/a.dart');
      expect(first.exitCode, isNull);
      expect(first.linesAdded, isNull);
      expect(first.diffFormat, isNull);
      for (final key in [
        'input',
        'inputClipped',
        'exitCode',
        'linesAdded',
        'diffFormat',
      ]) {
        expect(first.toJson().containsKey(key), isFalse, reason: key);
      }
      expect(events[1].input, isNull);
      expect(events[1].toolCallId, 'u');
      expect(events.last.text, 'later');
    });

    test('input over 4 KiB in total is ignored and the event is kept', () {
      final decoder = AgentEventDecoder();
      final events = decoder.add(
        utf8.encode(
          '${jsonEncode({
            'kind': 'toolUpdate',
            'toolCallId': 't',
            'subject': 'lib/a.dart',
            'input': [
              for (var i = 0; i < 5; i++) {'name': 'arg$i', 'value': 'v' * 1024},
            ],
          })}\n',
        ),
      );
      final event = events.single;
      expect(event.input, isNull);
      expect(event.toJson().containsKey('input'), isFalse);
      expect(event.subject, 'lib/a.dart');
    });

    test('subjectInput round-trips with its input', () {
      final event = AgentEvent.tool(
        toolCallId: 't',
        subject: 'omp-readme.txt',
        input: const [AgentToolInput('path', 'omp-readme.txt')],
        subjectInput: 'path',
      );
      final decoded = AgentEventDecoder()
          .add(utf8.encode('${jsonEncode(event.toJson())}\n'))
          .single;
      expect(decoded.subjectInput, 'path');
      expect(decoded.input!.single.name, 'path');
    });

    test('a malformed subjectInput is ignored and the event is kept', () {
      // 'cwd' is a well-formed name, but no mapping takes a subject from it.
      for (final bad in [7, 'n' * 65, true, 'cwd', 'a']) {
        final event = AgentEventDecoder()
            .add(
              utf8.encode(
                '${jsonEncode({
                  'kind': 'toolUpdate',
                  'toolCallId': 't',
                  'subject': 'a',
                  'input': [
                    {'name': 'path', 'value': 'a'},
                  ],
                  'subjectInput': bad,
                })}\n',
              ),
            )
            .single;
        expect(event.subjectInput, isNull, reason: '$bad');
        expect(event.toJson().containsKey('subjectInput'), isFalse);
        expect(event.input, isNotNull);
      }
    });

    test('subjectInput without valid input is ignored', () {
      final event = AgentEventDecoder()
          .add(
            utf8.encode(
              '${jsonEncode({'kind': 'toolUpdate', 'toolCallId': 't', 'subject': 'a', 'subjectInput': 'path'})}\n',
            ),
          )
          .single;
      expect(event.toJson().containsKey('subjectInput'), isFalse);
      expect(event.subject, 'a');
    });

    test('a non-tool event drops subjectInput', () {
      final event = AgentEventDecoder()
          .add(
            utf8.encode(
              '${jsonEncode({'kind': 'notice', 'text': 'x', 'subjectInput': 'path'})}\n',
            ),
          )
          .single;
      expect(event.toJson().containsKey('subjectInput'), isFalse);
    });

    test('a clipped mark without valid input is ignored', () {
      for (final clipped in [true, false]) {
        final event = AgentEventDecoder()
            .add(
              utf8.encode(
                '${jsonEncode({'kind': 'toolUpdate', 'toolCallId': 't', 'input': 'invalid', 'inputClipped': clipped})}\n',
              ),
            )
            .single;
        expect(event.toJson().containsKey('input'), isFalse);
        expect(event.toJson().containsKey('inputClipped'), isFalse);
      }
    });

    test('input bound counts escapes and round-trips', () {
      final escaped = '"\\\u0001' * 400; // 2 + 2 + 6 encoded bytes per triple
      final bounded = boundAgentToolEvent(
        AgentEvent.tool(
          toolCallId: 't',
          input: [
            for (var i = 0; i < 8; i++) AgentToolInput('arg$i', '$i$escaped'),
          ],
        ),
      )!;
      final input = bounded.input!;
      expect(bounded.inputClipped, isTrue);
      expect(
        utf8.encode(jsonEncode(bounded.toJson()['input'])).length,
        lessThanOrEqualTo(maxAgentToolInputBytes),
      );
      for (final entry in input) {
        expect(
          jsonStringContentBytes(entry.value),
          lessThanOrEqualTo(maxAgentToolInputValueBytes),
        );
      }
      final decoded = _round(bounded).single;
      expect(
        [for (final e in decoded.input!) (e.name, e.value)],
        [for (final e in input) (e.name, e.value)],
      );
      expect(input.first.value, startsWith('0"\\\u0001'));
    });

    test('full content yields to normalized fields within 256 KiB', () {
      final text = 'x' * (60 * 1024);
      final event = boundAgentToolEvent(
        AgentEvent.tool(
          toolCallId: 'full',
          title: 'bash',
          status: 'completed',
          category: AgentToolCategory.run,
          verb: 'bash',
          subject: 'dart test',
          state: AgentToolState.succeeded,
          exitCode: 0,
          input: [for (var i = 0; i < 4; i++) AgentToolInput('a$i', 'v' * 900)],
          content: [
            for (var i = 0; i < 5; i++) {'type': 'text', 'text': text},
          ],
        ),
      )!;
      final lines = encodeAgentEvent(event).toList();
      expect(lines.single.length - 1, lessThanOrEqualTo(maxAgentEventBytes));
      final decoded = _round(event).single;
      expect(decoded.toolCallId, 'full');
      expect(decoded.subject, 'dart test');
      expect(decoded.state, AgentToolState.succeeded);
      expect(decoded.category, AgentToolCategory.run);
      expect(decoded.exitCode, 0);
      expect(decoded.input, hasLength(4));
      expect(decoded.toJson()['contentTruncated'], isTrue);
      expect(decoded.content.length, lessThan(5));
    });

    test('every fixed field at its bound stays within 64 KiB and 256 KiB', () {
      // Each character of these strings encodes as a six-byte JSON escape.
      String escapes(int count) => '\u0001' * count;
      final attribution = escapes(4096 ~/ 6);
      final raw = AgentEvent.tool(
        toolCallId: escapes(4096 ~/ 6),
        title: escapes(20 * 1024),
        status: escapes(70 * 1024),
        toolKind: escapes(1024),
        category: AgentToolCategory.other,
        verb: escapes(1024),
        subject: escapes(8 * 1024),
        state: AgentToolState.running,
        exitCode: -2147483648,
        linesAdded: 9007199254740991,
        linesRemoved: 9007199254740991,
        diffFormat: AgentDiffFormat.unified,
        inputClipped: false,
        input: [
          for (var i = 0; i < 64; i++)
            AgentToolInput(escapes(10), escapes(400)),
        ],
        locations: [
          for (var i = 0; i < 64; i++)
            {'path': escapes(1024), 'line': 9007199254740991},
        ],
        content: [
          for (var i = 0; i < 6; i++) {'type': 'text', 'text': 'y' * 65000},
        ],
      );
      final bounded = boundAgentToolEvent(
        AgentEvent.fromJson({
          ...raw.toJson(),
          'rootThreadId': attribution,
          'threadId': '${attribution}c',
          'parentThreadId': attribution,
        }),
      )!;
      expect(bounded.toJson()['locationsTruncated'], isTrue);
      expect(bounded.inputClipped, isTrue);
      final fixed = bounded.toJson()..remove('content');
      expect(
        utf8.encode(jsonEncode(fixed)).length,
        lessThanOrEqualTo(maxAgentToolFixedBytes),
      );
      final line = encodeAgentEvent(bounded).single;
      expect(line.length - 1, lessThanOrEqualTo(maxAgentEventBytes));
      final wire = decodeLine(line)!;
      expect(wire['kind'], 'tool');
      expect(wire.containsKey('content'), isTrue);
      expect(wire['toolCallId'], raw.toolCallId);
    });

    test('one shortened location path marks the locations cut', () {
      final bounded = boundAgentToolEvent(
        AgentEvent.tool(
          toolCallId: 't',
          locations: [
            {'path': 'p' * (5 * 1024)},
          ],
        ),
      )!;
      final json = bounded.toJson();
      final path =
          ((json['locations'] as List).single as Map)['path'] as String;
      expect(path.length, maxAgentLocationPathBytes);
      expect(json['locationsTruncated'], isTrue);
      expect(json['truncated'], isTrue);
    });

    test('a location path at its bound is not marked cut', () {
      final bounded = boundAgentToolEvent(
        AgentEvent.tool(
          toolCallId: 't',
          locations: [
            {'path': 'p' * maxAgentLocationPathBytes},
          ],
        ),
      )!;
      expect(bounded.toJson().containsKey('locationsTruncated'), isFalse);
    });

    test('identity over its bound is not bounded into a shorter one', () {
      final event = AgentEvent.tool(toolCallId: 'i' * 5000, title: 'Run');
      expect(boundAgentToolEvent(event), isNull);
    });
  });
}
