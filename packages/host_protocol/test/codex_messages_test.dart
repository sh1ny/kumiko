import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:host_protocol/host_protocol.dart';
import 'package:test/test.dart';

const _caps = {
  Capability.agent,
  Capability.codex,
  Capability.agentExtensionsV1,
};

class _Pipe implements ByteSink {
  final input = StreamController<List<int>>();
  @override
  void add(List<int> bytes) => input.add(Uint8List.fromList(bytes));
  @override
  Future<void> flush() async {}
}

void main() {
  test('verified Codex settings preserve native default effort as text', () {
    final event = <String, Object?>{
      'kind': 'settings',
      'applied': true,
      'appliedBy': 'codexThread',
      'level': 'acceptEdits',
      'fingerprint': 'a' * 64,
      'codex': {
        'cwd': r'C:\work',
        'model': 'm' * 140,
        'defaultEffort': 'minimal',
      },
    };
    final decoded = AgentEvent.fromJson(event);
    expect(decoded.toJson(), {
      ...event,
      'codex': {
        'cwd': r'C:\work',
        'model': '${'m' * 127}…',
        'defaultEffort': 'minimal',
      },
    });
  });

  test('Codex preparation bounds the JSON message and keeps its state', () {
    final decoded = AgentEvent.fromJson({
      'kind': 'preparation',
      'state': 'failed',
      'reason': '😀' * 200,
    }).toJson();
    expect(decoded['state'], 'failed');
    final reason = decoded['reason']! as String;
    expect(utf8.encode(reason).length, lessThanOrEqualTo(512));
    expect(reason, endsWith('…'));
  });

  test('Codex hook snapshots reject more than sixteen displayed runs', () {
    const run = {
      'runId': 'hook',
      'event': 'sessionStart',
      'status': 'completed',
      'durationMs': 42,
    };
    final event = {
      'kind': 'hookLines',
      'group': 'session',
      'runs': [run],
      'omitted': 0,
    };
    expect(AgentEvent.fromJson(event).toJson(), event);
    expect(
      () => AgentEvent.fromJson({
        ...event,
        'runs': [
          for (var i = 0; i < 17; i++) {...run, 'runId': '$i'},
        ],
      }),
      throwsFormatException,
    );
  });

  for (final name in [
    'Child starts',
    'Child starts with no transcript credit',
  ]) {
    test('Codex: $name', () {
      final json = <String, Object?>{
        'sessionId': 's',
        'seq': 8,
        'state': 'idle',
        'runId': 'run',
        'delegated': {
          'activeChildren': 2,
          'waitingRequests': 1,
          'incomplete': false,
        },
      };
      expect(AgentStateParams.fromJson(json).toJson(), json);
    });
  }
  test('Codex: Attribution capacity is exceeded', () {
    expect(
      () => AgentStateParams.fromJson({
        'sessionId': 's',
        'seq': 1,
        'state': 'idle',
        'delegated': {
          'activeChildren': 65,
          'waitingRequests': 0,
          'incomplete': true,
        },
      }),
      throwsA(isA<RpcException>()),
    );
  });
  test('Codex: Two children use the same tool identifier', () {
    for (final child in ['a', 'b']) {
      final json = <String, Object?>{
        'kind': 'agentText',
        'text': 'child output',
        'rootThreadId': 'root',
        'threadId': child,
        'parentThreadId': 'root',
      };
      final encoded = encodeAgentEvent(AgentEvent.fromJson(json));
      expect(jsonDecode(utf8.decode(encoded.single)), json);
    }
    expect(
      () => AgentEvent.fromJson({
        'kind': 'tool',
        'toolCallId': 'x',
        'threadId': 'child',
      }),
      throwsFormatException,
    );
    for (final child in ['a:', ':b']) {
      final value = <String, Object?>{
        'kind': 'tool',
        'toolCallId': '${child.length}:$child\u0031:x',
        'rootThreadId': 'root',
        'threadId': child,
        'parentThreadId': 'root',
      };
      expect(
        jsonDecode(
          utf8.decode(encodeAgentEvent(AgentEvent.fromJson(value)).single),
        ),
        value,
      );
      final text = AgentEvent.fromJson(
        {...value, 'kind': 'agentText', 'text': 'x' * 150000}
          ..remove('toolCallId'),
      );
      final chunks = encodeAgentEvent(text)
          .map((e) => jsonDecode(utf8.decode(e)) as Json)
          .toList();
      expect(chunks.length, greaterThan(1));
      expect(
        chunks.every(
          (e) => e['threadId'] == child && e['parentThreadId'] == 'root',
        ),
        true,
      );
    }
    expect(
      () => AgentEvent.fromJson({
        'kind': 'child',
        'status': 'running',
        'text': '',
      }),
      throwsFormatException,
    );
  });
  test('Continue profile selection preserves the legacy payload', () {
    expect(const AgentContinueParams('saved').toJson(), {'sessionId': 'saved'});
    final selected = AgentContinueParams.fromJson({
      'sessionId': 'saved',
      'runtimeProfileId': 'native',
    });
    expect(selected.runtimeProfileId, 'native');
    expect(selected.toJson(), {
      'sessionId': 'saved',
      'runtimeProfileId': 'native',
    });
    expect(
      () => AgentContinueParams.fromJson({
        'sessionId': 'saved',
        'runtimeProfileId': 1,
      }),
      throwsA(isA<RpcException>()),
    );
  });
  test('Codex: Compatible peers', () {
    expect(() => requireCodexCapabilities(_caps), returnsNormally);
    for (final missing in _caps) {
      expect(
        () => requireCodexCapabilities(_caps.difference({missing})),
        throwsA(
          isA<RpcException>()
              .having((e) => e.reason, 'reason', ErrorCode.methodNotAvailable)
              .having((e) => e.message, 'missing', contains(missing)),
        ),
      );
    }
  });
  test('Codex: Running turn identity published', () {
    const value = <String, Object?>{
      'sessionId': 's',
      'seq': 4,
      'state': 'running',
      'runId': 'run',
      'turnId': 'turn',
    };
    expect(AgentStateParams.fromJson(value).toJson(), value);
    expect(
      AgentStateParams.fromJson({'sessionId': 's', 'seq': 1, 'state': 'idle'})
          .toJson(),
      {'sessionId': 's', 'seq': 1, 'state': 'idle'},
    );
  });
  test('steer carries the exact run turn and draft revision', () {
    const value = <String, Object?>{
      'sessionId': 's',
      'runId': 'r',
      'expectedTurnId': 't',
      'text': 'next',
      'draftRevision': 8,
      'draftSynced': true,
    };
    expect(AgentSteerParams.fromJson(value).toJson(), value);
  });
  const question = <String, Object?>{
    'sessionId': 's',
    'seq': 5,
    'runId': 'r',
    'turnId': 't',
    'requestId': 'q',
    'rootThreadId': 'root',
    'threadId': 'child',
    'parentThreadId': 'root',
    'questions': [
      {
        'id': 'choice',
        'header': 'Choose',
        'text': 'Which?',
        'options': [
          {'id': 'yes', 'label': 'Yes'},
        ],
        'allowOther': true,
        'secret': false,
      },
    ],
  };
  test('Codex: Answer the current question', () {
    expect(AgentQuestionRequestedParams.fromJson(question).toJson(), question);
    const answer = <String, Object?>{
      'sessionId': 's',
      'runId': 'r',
      'turnId': 't',
      'requestId': 'q',
      'answers': [
        {
          'questionId': 'choice',
          'values': ['yes'],
        },
        {'questionId': 'free', 'values': <Object?>[], 'other': 'option-0'},
      ],
    };
    expect(AgentQuestionAnswerParams.fromJson(answer).toJson(), answer);
    final free = AgentQuestionAnswerParams.fromJson(answer).answers.last;
    expect(free.values, isEmpty);
    expect(free.other, 'option-0');
    const resolved = <String, Object?>{
      'sessionId': 's',
      'seq': 6,
      'runId': 'r',
      'turnId': 't',
      'requestId': 'q',
      'outcome': 'answered',
      'rootThreadId': 'root',
      'threadId': 'child',
      'parentThreadId': 'root',
    };
    expect(AgentQuestionResolvedParams.fromJson(resolved).toJson(), resolved);
  });
  test('extended controls require all negotiated capabilities', () {
    expect(methodCapability[Method.agentSteer], Capability.agentExtensionsV1);
    expect(
      methodCapability[Method.agentQuestionAnswer],
      Capability.agentExtensionsV1,
    );
  });
  test('identity and answer payloads are bounded without truncating IDs', () {
    final badId = 'x' * 4097;
    expect(
      () => AgentSteerParams.fromJson({
        'sessionId': 's',
        'runId': badId,
        'expectedTurnId': 't',
        'text': 'next',
      }),
      throwsA(isA<RpcException>()),
    );
    expect(
      () => AgentStateParams.fromJson({
        'sessionId': 's',
        'seq': 1,
        'state': 'running',
        'turnId': 't',
      }),
      throwsA(isA<RpcException>()),
    );
    expect(
      () => AgentQuestionRequestedParams.fromJson({
        ...question,
        'questions': [
          {
            'id': 'q',
            'text': 'x' * 65536,
            'header': '',
            'options': <Json>[],
            'allowOther': false,
            'secret': false,
          },
        ],
      }),
      throwsA(isA<RpcException>()),
    );
    expect(
      () => AgentQuestionAnswerParams.fromJson({
        'sessionId': 's',
        'runId': 'r',
        'turnId': 't',
        'requestId': 'q',
        'answers': [
          {
            'questionId': 'q',
            'values': ['x' * 65536],
          },
        ],
      }),
      throwsA(isA<RpcException>()),
    );
    expect(utf8.encode(jsonEncode(question)).length, lessThan(65536));
  });
  test('outbound constructors enforce the same encoded bounds', () {
    expect(
      () => const AgentStateParams(
        sessionId: 's',
        seq: 1,
        state: AgentState.running,
        turnId: 't',
      ).toJson(),
      throwsA(isA<RpcException>()),
    );
    expect(
      () => AgentSteerParams(
        sessionId: 's',
        runId: 'x' * 4097,
        expectedTurnId: 't',
        text: 'next',
      ).toJson(),
      throwsA(isA<RpcException>()),
    );
    expect(
      () => AgentQuestionRequestedParams(
        sessionId: 's',
        seq: 1,
        runId: 'r',
        requestId: 'q',
        questions: [AgentQuestion(id: 'q', header: '', text: 'x' * 65536)],
      ).toJson(),
      throwsA(isA<RpcException>()),
    );
    expect(
      () => AgentQuestionAnswerParams(
        sessionId: 's',
        runId: 'r',
        requestId: 'q',
        answers: [
          AgentQuestionAnswer(questionId: 'q', values: ['x' * 65536]),
        ],
      ).toJson(),
      throwsA(isA<RpcException>()),
    );
  });
  test(
    'question codecs traverse priority control while data has no credit',
    () async {
      final toHost = _Pipe();
      final toDesktop = _Pipe();
      final seen = Completer<AgentQuestionRequestedParams>();
      AgentQuestionAnswerParams? answer;
      final desktop = Connection(
        input: toDesktop.input.stream,
        output: toHost,
        capabilities: _caps,
        onNotification: (method, params) {
          if (method == Method.agentQuestionRequested) {
            seen.complete(AgentQuestionRequestedParams.fromJson(params));
          }
        },
      );
      final host = Connection(
        input: toHost.input.stream,
        output: toDesktop,
        capabilities: _caps,
        onHello: (_, _) => HelloInfo.ready('host'),
        onRequest: (method, params) {
          requireCodexCapabilities(_caps);
          if (method != Method.agentQuestionAnswer) {
            throw RpcException(ErrorCode.methodNotAvailable, method);
          }
          answer = AgentQuestionAnswerParams.fromJson(params);
          return const EmptyResult().toJson();
        },
      );
      addTearDown(() async {
        await host.close();
        await desktop.close();
        await toHost.input.close();
        await toDesktop.input.close();
      });
      await desktop.hello();
      final channel = host.openOutbound();
      var drained = false;
      channel
          .write(Uint8List(512))
          .then<void>((_) => drained = true, onError: (Object _) {});
      host.notify(
        Method.agentQuestionRequested,
        AgentQuestionRequestedParams.fromJson(question).toJson(),
      );
      expect((await seen.future).runId, 'r');
      await desktop.request(
        Method.agentQuestionAnswer,
        AgentQuestionAnswerParams(
          sessionId: 's',
          runId: 'r',
          turnId: 't',
          requestId: 'q',
          answers: const [
            AgentQuestionAnswer(questionId: 'choice', values: ['yes']),
          ],
        ).toJson(),
      );
      expect(answer!.requestId, 'q');
      expect(answer!.answers.single.values, ['yes']);
      expect(drained, isFalse);
    },
  );
}
