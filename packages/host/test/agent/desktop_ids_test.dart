import 'dart:convert';

import 'package:host/src/agent/desktop_ids.dart';
import 'package:host/src/agent/transcript_record.dart';
import 'package:host_protocol/host_protocol.dart';
import 'package:test/test.dart';

void main() {
  const secret = 'KUMIKO-ID-SECRET-0123456789';
  late DesktopIds ids;
  setUp(() => ids = DesktopIds(() => const [secret], remember: true));

  String id(String name) => '$name-$secret';

  /// Every agent message the host sends the desktop, each with a run secret
  /// in every runtime-supplied id field it has.
  Map<String, Object?> messages() => {
    Method.agentState: AgentStateParams(
      sessionId: 'session',
      seq: 1,
      state: AgentState.running,
      runId: 'run',
      turnId: id('turn'),
    ).toJson(),
    Method.agentQuestionRequested: AgentQuestionRequestedParams(
      sessionId: 'session',
      seq: 1,
      runId: 'run',
      requestId: id('request'),
      turnId: id('turn'),
      rootThreadId: id('root'),
      threadId: id('thread'),
      parentThreadId: id('parent'),
      questions: [
        AgentQuestion(
          id: id('question'),
          header: 'Header',
          text: 'Text',
          options: [AgentQuestionOption(id: id('option'), label: 'Label')],
        ),
      ],
    ).toJson(),
    Method.agentQuestionResolved: AgentQuestionResolvedParams(
      sessionId: 'session',
      seq: 2,
      runId: 'run',
      requestId: id('request'),
      outcome: AgentQuestionOutcome.answered,
      turnId: id('turn'),
      rootThreadId: id('root'),
      threadId: id('thread'),
      parentThreadId: id('parent'),
    ).toJson(),
    Method.agentPermissionRequested: AgentPermissionRequestedParams(
      sessionId: 'session',
      requestId: id('request'),
      title: 'Title',
      options: [
        AgentPermissionOption(
          optionId: id('option'),
          name: 'Allow',
          kind: 'allow_once',
        ),
      ],
    ).toJson(),
    Method.agentPermissionResolved: AgentPermissionResolvedParams(
      sessionId: 'session',
      requestId: id('request'),
      outcome: AgentPermissionOutcome.selected,
      optionId: id('option'),
    ).toJson(),
    Method.agentStopResult: const AgentStopResultParams(
      sessionId: 'session',
      outcome: AgentStopOutcome.stopped,
    ).toJson(),
    Method.agentTurnEnded: const AgentTurnEndedParams(sessionId: 'session')
        .toJson(),
    Method.agentExited: const AgentExitedParams(
      sessionId: 'session',
      reason: AgentExitReason.ended,
      eventCount: 0,
    ).toJson(),
    Method.agentCloseFailed: const AgentCloseFailedParams(
      sessionId: 'session',
      reason: 'reason',
    ).toJson(),
  };

  /// An event of each kind except settings, with a run secret in its IDs.
  /// The root-only Codex events cannot carry thread IDs.
  List<AgentEvent> events() {
    final thread = {
      'rootThreadId': id('root'),
      'threadId': id('thread'),
      'parentThreadId': id('parent'),
    };
    return [
      for (final kind in AgentEventKind.values)
        if (kind != AgentEventKind.settings)
          switch (kind) {
            AgentEventKind.preparation => AgentEvent.codexPreparation(
              CodexPreparationState.done,
            ),
            AgentEventKind.hookLines => AgentEvent.codexHookLines(
              group: CodexHookGroup.turn,
              runs: [
                CodexHookLine(
                  runId: id('hook'),
                  event: 'userPromptSubmit',
                  status: CodexHookStatus.completed,
                ),
              ],
              omitted: 0,
              turnId: id('turn'),
            ),
            _ => AgentEvent.fromJson({
              'kind': kind.name,
              ...thread,
              ...switch (kind) {
                AgentEventKind.tool || AgentEventKind.toolUpdate => {
                  'toolCallId': id('call'),
                  'title': 'Run',
                },
                AgentEventKind.replay => {'phase': 'start'},
                AgentEventKind.plan => {'entries': <Object?>[]},
                AgentEventKind.turn => {'stopReason': 'end_turn'},
                AgentEventKind.child => {'status': 'running', 'text': 'child'},
                _ => {'text': 'text'},
              },
            }),
          },
    ];
  }

  group('every agent message to the desktop', () {
    test('carries no run secret in any id', () {
      for (final MapEntry(key: method, value: params) in messages().entries) {
        expect(
          jsonEncode(ids.json(params)),
          isNot(contains(secret)),
          reason: method,
        );
      }
    });

    test('every event kind carries no run secret on either record form', () {
      for (final event in events()) {
        for (final record in [
          ...TranscriptRecord.project(event),
          ...TranscriptRecord.project(event, live: false),
        ]) {
          for (final mapped in ids.record(record)) {
            final line = utf8.decode(mapped.encode());
            expect(line, isNot(contains(secret)), reason: event.kind.name);
            // The line still decodes as the event it was.
            final decoded = AgentEventDecoder().add(utf8.encode(line)).single;
            expect(decoded.kind, event.kind);
          }
        }
      }
    });

    test('an RPC result is mapped the same way', () {
      final result = {
        'records': {
          'record': {'nativeSessionId': id('native')},
        },
      };
      expect(jsonEncode(ids.json(result)), isNot(contains(secret)));
    });
  });

  group('stand-ins', () {
    test('the same native id always gives the same stand-in', () {
      final a = ids.toDesktop(id('a'));
      expect(a, startsWith(DesktopIds.prefix));
      expect(ids.toDesktop(id('a')), a);
      expect(ids.toDesktop(id('b')), isNot(a));
    });

    test('an id without a run secret is sent as it is', () {
      expect(ids.toDesktop('call-1'), 'call-1');
      final params = {'toolCallId': 'call-1', 'text': 'Run $secret'};
      expect(identical(ids.json(params), params), isTrue);
    });

    test('only id fields are mapped', () {
      final mapped = ids.json({'text': secret, 'id': secret})! as Json;
      expect(mapped['text'], secret);
      expect(mapped['id'], startsWith(DesktopIds.prefix));
    });

    test('a native id that looks like a stand-in is never sent as it is', () {
      final standIn = ids.toDesktop(id('a'), keep: true);
      // A runtime that names its own item after another's stand-in.
      final forged = ids.toDesktop(standIn, keep: true);
      expect(forged, startsWith(DesktopIds.prefix));
      expect(forged, isNot(standIn));
      expect(
        ids.toDesktop('redacted-plain', keep: true),
        isNot('redacted-plain'),
      );
      // Each maps back to its own native id.
      expect(ids.fromDesktopId(standIn), id('a'));
      expect(ids.fromDesktopId(forged), standIn);
    });

    test('a desktop request reaches the runtime with native ids', () {
      final question = ids.toDesktop(id('question'), keep: true);
      final request = ids.toDesktop(id('request'), keep: true);
      final answer = ids.fromDesktop({
        'sessionId': 'session',
        'requestId': request,
        'answers': [
          {'questionId': question, 'text': 'yes'},
        ],
      });
      expect(answer['requestId'], id('request'));
      expect((answer['answers']! as List).single, {
        'questionId': id('question'),
        'text': 'yes',
      });
    });

    test('an id the host never sent passes back unchanged', () {
      expect(ids.fromDesktopId('redacted-unknown'), 'redacted-unknown');
      expect(ids.fromDesktopId('session'), 'session');
    });

    test('a pending answer still maps back after 5000 other stand-ins', () {
      final asked = ids.json({'turnId': id('turn')})! as Json;
      for (var i = 0; i < 5000; i++) {
        ids.json({'requestId': id('other-$i')});
      }
      final answer = ids.fromDesktop({'turnId': asked['turnId']});
      expect(answer['turnId'] == id('turn'), isTrue);
    });

    test('transcript stand-ins are never kept for requests', () {
      final event = AgentEvent.fromJson({
        'kind': 'tool',
        'toolCallId': id('call'),
        'title': 'Run',
      });
      final line = ids.record(TranscriptRecord.project(event).single).single;
      final sent =
          (jsonDecode(utf8.decode(line.encode())) as Json)['toolCallId']!
              as String;
      expect(sent, startsWith(DesktopIds.prefix));
      expect(ids.fromDesktopId(sent), sent);
    });

    test('a call keeps its stand-in after another grant leaves the set', () {
      // The call id holds another run's grant secret, which is revoked and
      // leaves the run's secret set between the call's start and its end.
      const other = 'KUMIKO-OTHER-GRANT-SECRET-42';
      var secrets = const [secret, other];
      final run = DesktopIds(() => secrets, keepMatched: true);
      String sent(AgentEvent event) {
        final line = run.record(TranscriptRecord.project(event).single).single;
        return (jsonDecode(utf8.decode(line.encode())) as Json)['toolCallId']!
            as String;
      }

      final start = sent(
        AgentEvent.fromJson({
          'kind': 'tool',
          'toolCallId': 'call-$other',
          'title': 'Run',
          'status': 'in_progress',
        }),
      );
      secrets = const [secret];
      final end = sent(
        AgentEvent.fromJson({
          'kind': 'toolUpdate',
          'toolCallId': 'call-$other',
          'status': 'completed',
        }),
      );
      expect(start, startsWith(DesktopIds.prefix));
      expect(end, start);
      expect(run.toDesktop('call-$other'), start);
    });

    test('a secret that matched no id is not kept once it leaves', () {
      const other = 'KUMIKO-OTHER-GRANT-SECRET-42';
      var secrets = const [secret, other];
      final run = DesktopIds(() => secrets, keepMatched: true);
      // Seen in the set, never in an id, while the grant lived.
      expect(run.toDesktop('call-1'), 'call-1');
      secrets = const [secret];
      expect(run.toDesktop('call-$other'), 'call-$other');
    });

    test('the service mapper keeps no secret past its set', () {
      const other = 'KUMIKO-OTHER-GRANT-SECRET-42';
      var secrets = const [other];
      final service = DesktopIds(() => secrets);
      expect(service.toDesktop('call-$other'), startsWith(DesktopIds.prefix));
      secrets = const [];
      expect(service.toDesktop('call-$other'), 'call-$other');
    });

    test('kept secrets are bounded, least recently matched dropped', () {
      String grant(int i) => 'KUMIKO-GRANT-$i-SECRET';
      var secrets = [
        for (var i = 0; i <= DesktopIds.maxKeptSecrets; i++) grant(i),
      ];
      final run = DesktopIds(() => secrets, keepMatched: true);
      for (var i = 0; i <= DesktopIds.maxKeptSecrets; i++) {
        expect(
          run.toDesktop('call-${grant(i)}'),
          startsWith(DesktopIds.prefix),
        );
      }
      secrets = const [];
      // The first match was dropped for the newest one; the rest are kept.
      expect(run.toDesktop('call-${grant(0)}'), 'call-${grant(0)}');
      for (var i = 1; i <= DesktopIds.maxKeptSecrets; i++) {
        expect(
          run.toDesktop('call-${grant(i)}'),
          startsWith(DesktopIds.prefix),
        );
      }
    });

    test('without remember, no stand-in is kept', () {
      final shared = DesktopIds(() => const [secret]);
      final sent = (shared.json({'turnId': id('turn')})! as Json)['turnId']!;
      expect(shared.fromDesktopId(sent as String), sent);
    });
  });

  group('OMP child events', () {
    // A child's history as OMP sends it: a view token and no parent.
    Json child(String threadId, String text) => {
      'kind': 'agentText',
      'rootThreadId': 'root',
      'threadId': threadId,
      'viewToken': 'view-1',
      'text': text,
    };
    TranscriptLine line(Json json) => TranscriptLine(
      encodeAgentEvent(AgentEvent.fromJson(json, allowOmpChildEvents: true))
          .single,
    );

    test('a child history record with a stand-in look-alike in its text '
        'passes unchanged', () {
      final record = line(child('child-1', 'see redacted-example here'));
      expect(ids.record(record).single, same(record));
    });

    test('a child event whose id holds a run secret is mapped', () {
      final mapped = ids.record(line(child(id('child'), 'text'))).single;
      final wire = jsonDecode(utf8.decode(mapped.encode())) as Json;
      expect(jsonEncode(wire), isNot(contains(secret)));
      expect(wire['threadId'], startsWith(DesktopIds.prefix));
      expect(wire['rootThreadId'], 'root');
      expect(wire['viewToken'], 'view-1');
      expect(wire, isNot(contains('parentThreadId')));
    });
  });

  group('event bounds after mapping', () {
    // An event whose content fills the 256 KiB bound with a short native
    // id; its stand-in is 31 bytes longer.
    AgentEvent full(String callId) {
      final item = {
        'type': 'content',
        'content': {'type': 'text', 'text': ''},
      };
      AgentEvent event(int n) => AgentEvent.fromJson({
        'kind': 'tool',
        'toolCallId': callId,
        'title': 'Run',
        'content': [
          for (var i = 0; i < n; i++)
            {
              ...item,
              'content': {'type': 'text', 'text': 'x' * (8 * 1024)},
            },
        ],
      });
      // The most whole items that still fit before mapping.
      var n = 1;
      while (encodeAgentEvent(event(n + 1)).single.length - 1 <=
          maxAgentEventBytes) {
        final next = jsonDecode(
          utf8.decode(encodeAgentEvent(event(n + 1)).single),
        ) as Json;
        if (next['contentTruncated'] == true) break;
        n++;
      }
      // Pad the title so the event sits within 31 bytes of the bound.
      final base = event(n);
      final spare =
          maxAgentEventBytes - (encodeAgentEvent(base).single.length - 1);
      return AgentEvent.fromJson({
        ...base.toJson(),
        'title': 'Run${'t' * (spare > 3 ? spare - 3 : 0)}',
      });
    }

    test('a short redacted- id at the bound stays within it', () {
      final event = full('redacted-x');
      final before = encodeAgentEvent(event).single;
      expect(before.length - 1, greaterThan(maxAgentEventBytes - 31));
      expect(before.length - 1, lessThanOrEqualTo(maxAgentEventBytes));
      final items = (event.toJson()['content']! as List).length;
      expect(jsonDecode(utf8.decode(before)), isNot(contains('truncated')));
      final mapped = ids.record(TranscriptLine(before)).toList();
      expect(mapped, hasLength(1));
      final line = mapped.single.encode();
      expect(line.length - 1, lessThanOrEqualTo(maxAgentEventBytes));
      final decoded = AgentEventDecoder().add(line).single;
      expect(decoded.toolCallId, startsWith(DesktopIds.prefix));
      expect(decoded.toolCallId, isNot('redacted-x'));
      // The stand-in's extra bytes cost the last whole item, and the event
      // says so.
      final wire = jsonDecode(utf8.decode(line)) as Json;
      expect((wire['content']! as List).length, items - 1);
      expect(wire['truncated'], true);
      expect(wire['contentTruncated'], true);
      expect(wire['omittedItems'], 1);
    });
  });
}
