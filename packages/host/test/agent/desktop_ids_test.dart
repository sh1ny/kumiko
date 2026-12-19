import 'dart:convert';

import 'package:host/src/agent/desktop_ids.dart';
import 'package:host/src/agent/transcript_record.dart';
import 'package:host_protocol/host_protocol.dart';
import 'package:test/test.dart';

void main() {
  const secret = 'KUMIKO-ID-SECRET-0123456789';
  late DesktopIds ids;
  setUp(() => ids = DesktopIds(() => const [secret]));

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

  /// One transcript event of every kind, each with a run secret in every
  /// identity it has.
  List<AgentEvent> events() {
    final thread = {
      'rootThreadId': id('root'),
      'threadId': id('thread'),
      'parentThreadId': id('parent'),
    };
    return [
      for (final kind in AgentEventKind.values)
        AgentEvent.fromJson({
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
          final line = utf8.decode(ids.record(record).encode());
          expect(line, isNot(contains(secret)), reason: event.kind.name);
          // The line still decodes as the event it was.
          final decoded = AgentEventDecoder().add(utf8.encode(line)).single;
          expect(decoded.kind, event.kind);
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
      final standIn = ids.toDesktop(id('a'));
      // A runtime that names its own item after another's stand-in.
      final forged = ids.toDesktop(standIn);
      expect(forged, startsWith(DesktopIds.prefix));
      expect(forged, isNot(standIn));
      expect(ids.toDesktop('redacted-plain'), isNot('redacted-plain'));
      // Each maps back to its own native id.
      expect(ids.fromDesktopId(standIn), id('a'));
      expect(ids.fromDesktopId(forged), standIn);
    });

    test('a desktop request reaches the runtime with native ids', () {
      final question = ids.toDesktop(id('question'));
      final request = ids.toDesktop(id('request'));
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

    test('remembers at most maxRemembered stand-ins, oldest out first', () {
      final first = ids.toDesktop(id('0'));
      for (var i = 1; i <= DesktopIds.maxRemembered; i++) {
        ids.toDesktop(id('$i'));
      }
      expect(ids.fromDesktopId(first), first);
      final last = ids.toDesktop(id('${DesktopIds.maxRemembered}'));
      expect(ids.fromDesktopId(last), id('${DesktopIds.maxRemembered}'));
    });
  });
}
