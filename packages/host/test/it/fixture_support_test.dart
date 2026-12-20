import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:host/src/test_hooks/acp_agent_fixture.dart';
import 'package:host_protocol/host_protocol.dart';
import 'package:test/test.dart';

import 'support/agent_support.dart';
import 'support/draft_support.dart';
import 'support/harness.dart';
import 'support/terminal_support.dart';

/// The test fixtures and helpers the draft rows stand on: the terminal
/// fixture's gated `flood`, the marker latch, the ACP fixture's
/// `promptReceived` report and `promptTexts`.
void main() {
  group('MarkerLatch', () {
    List<int> b(String s) => utf8.encode(s);

    test('the marker split across three chunks sets the latch', () {
      final latch = MarkerLatch('GATED;');
      latch.add(b('xxGA'));
      expect(latch.seen, isFalse);
      latch.add(b('T'));
      expect(latch.seen, isFalse);
      latch.add(b('ED;yy'));
      expect(latch.seen, isTrue);
    });

    test('the marker split across two chunks sets the latch', () {
      final latch = MarkerLatch('GATED;');
      latch.add(b('...GAT'));
      expect(latch.seen, isFalse);
      latch.add(b('ED;'));
      expect(latch.seen, isTrue);
    });

    test('the marker within one chunk sets the latch', () {
      final latch = MarkerLatch('GATED;');
      latch.add(b('a GATED; b'));
      expect(latch.seen, isTrue);
    });

    test('a near miss does not set it, and it stays set', () {
      final latch = MarkerLatch('GATED;');
      latch.add(b('GATE'));
      latch.add(b('X;GATED'));
      expect(latch.seen, isFalse);
      latch.add(b(';'));
      expect(latch.seen, isTrue);
      latch.add(b('nothing more'));
      expect(latch.seen, isTrue);
    });

    test('one byte per chunk finds it', () {
      final latch = MarkerLatch('GATED;');
      for (final byte in b('..GATED;')) {
        latch.add([byte]);
      }
      expect(latch.seen, isTrue);
    });
  });

  group('promptTexts', () {
    late Directory dir;
    setUp(() => dir = tempDir('prompt_texts_'));
    tearDown(() => deleteTree(dir));

    File reportOf(List<Object?> lines) {
      final file = File(joinPath(dir.path, 'r.jsonl'));
      file.writeAsStringSync(
        [for (final l in lines) '${jsonEncode(l)}\n'].join(),
      );
      return file;
    }

    test('reads the one text block of each promptReceived, in order', () {
      final report = reportOf([
        {'newCwd': '/x'},
        {
          'promptReceived': [
            {'type': 'text', 'text': 'first'},
          ],
        },
        {
          'prompt': [
            {'type': 'text', 'text': 'first'},
          ],
        },
        {
          'promptReceived': [
            {'type': 'text', 'text': 'second'},
          ],
        },
      ]);
      expect(promptTexts(report), ['first', 'second']);
    });

    test('no report file reads as no prompts', () {
      expect(promptTexts(File(joinPath(dir.path, 'none.jsonl'))), isEmpty);
    });

    final malformed = <String, Object?>{
      'two blocks': [
        {'type': 'text', 'text': 'a'},
        {'type': 'text', 'text': 'b'},
      ],
      'no blocks': <Object?>[],
      'a non-text block': [
        {'type': 'image', 'data': 'x'},
      ],
      'a text block without text': [
        {'type': 'text'},
      ],
      'not a list': 'plain',
    };
    for (final entry in malformed.entries) {
      test('a malformed payload (${entry.key}) fails the test', () {
        final report = reportOf([
          {'promptReceived': entry.value},
        ]);
        expect(() => promptTexts(report), throwsA(isA<TestFailure>()));
      });
    }
  });

  group('acp fixture promptReceived', () {
    setUpAll(buildTestHost);
    late Directory work;
    setUp(() => work = tempDir('acp_fixture_'));
    tearDown(() => deleteTree(work));

    /// Runs the fixture adapter directly, feeds it [requests] and returns the
    /// report once [until] holds.
    Future<File> run(
      Json script,
      List<Json> requests,
      bool Function(File report) until,
    ) async {
      final report = File(joinPath(work.path, 'r.jsonl'));
      final scriptFile = File(joinPath(work.path, 's.json'))
        ..writeAsStringSync(jsonEncode({'reportFile': report.path, ...script}));
      final process = await Process.start(testHostExecutable(), [
        '--test-fixture',
        'acp-agent',
        '--script',
        scriptFile.path,
      ], workingDirectory: work.path);
      process.stdout.drain<void>().ignore();
      process.stderr.drain<void>().ignore();
      try {
        for (final r in requests) {
          process.stdin.writeln(jsonEncode({'jsonrpc': '2.0', ...r}));
        }
        await process.stdin.flush();
        await eventually(
          () => until(report),
          within: const Duration(minutes: 2),
          reason: 'the fixture never reported the prompts',
        );
      } finally {
        process.kill();
        await process.exitCode;
      }
      return report;
    }

    Json prompt(int id, String text) => {
      'id': id,
      'method': 'session/prompt',
      'params': {
        'sessionId': 'native-1',
        'prompt': [
          {'type': 'text', 'text': text},
        ],
      },
    };

    test('a prompt refused as busy is still reported', () async {
      final report = await run(
        {'holdPrompt': true},
        [prompt(1, 'running'), prompt(2, 'while busy')],
        (f) => promptTexts(f).length >= 2,
      );
      expect(promptTexts(report), ['running', 'while busy']);
    });

    test('a prompt answered with a scripted error is still reported', () async {
      final report = await run(
        {
          'errors': {
            'session/prompt': {'code': -32000, 'message': 'scripted'},
          },
        },
        [prompt(1, 'refused')],
        (f) => promptTexts(f).isNotEmpty,
      );
      expect(promptTexts(report), ['refused']);
    });
  });

  test('ACP fixture advertises and acknowledges settings before its reply', () async {
    const mode = {'id': 'mode', 'currentValue': 'default'};
    const model = {'id': 'model', 'currentValue': 'sonnet'};
    const effort = {'id': 'effort', 'currentValue': 'medium'};
    final requestOrder = <String>[];
    final input = StreamController<List<int>>();
    final output = StreamController<Json>();
    final responses = StreamIterator(output.stream);
    final run = runAcpAgentScript(
      script: {
        'newConfigOptions': [mode, model, effort],
        'loadConfigOptions': [mode, model],
        'settingsConfigOptions': [mode, model, effort],
        'settingsSteps': {
          'mode': {
            'beforeReply': [
              {'update': textUpdate('while applying')},
            ],
          },
          'model': {
            'values': {'mode': 'default'},
            'omit': ['effort'],
          },
          'effort': {
            'error': {'code': -32602, 'message': 'unsupported'},
          },
        },
      },
      args: const [],
      input: input.stream,
      write: (bytes) async =>
          output.add(jsonDecode(utf8.decode(bytes)) as Json),
      writeError: fail,
      report: (record) {
        if (record['settingRequested'] case final Json request) {
          requestOrder.add(request['configId']! as String);
        }
      },
    );
    addTearDown(() async {
      await input.close();
      await run;
      await responses.cancel();
      await output.close();
    });
    var nextId = 0;
    void send(
      String method, [
      Json params = const {'sessionId': 'native'},
    ]) => input.add(
      utf8.encode(
        '${jsonEncode({'jsonrpc': '2.0', 'id': ++nextId, 'method': method, 'params': params})}\n',
      ),
    );
    Future<Json> receive() async {
      if (!await responses.moveNext()) fail('fixture ended before its answer');
      return responses.current;
    }

    send('session/new');
    expect(
      (await receive())['result'],
      containsPair('configOptions', [mode, model, effort]),
    );
    send('session/load');
    expect(
      (await receive())['result'],
      containsPair('configOptions', [mode, model]),
    );
    send('session/resume');
    expect((await receive())['result'], isEmpty);

    void choose(String field, String value) => send(
      'session/set_config_option',
      {'sessionId': 'native', 'configId': field, 'value': value},
    );

    choose('mode', 'acceptEdits');
    expect((await receive())['method'], 'session/update');
    expect(requestOrder, ['mode']);
    expect((await receive())['result'], {
      'configOptions': [
        {...mode, 'currentValue': 'acceptEdits'},
        model,
        effort,
      ],
    });
    choose('model', 'opus');
    expect((await receive())['result'], {
      'configOptions': [
        mode,
        {...model, 'currentValue': 'opus'},
      ],
    });
    choose('effort', 'high');
    expect((await receive())['error'], containsPair('message', 'unsupported'));
    expect(requestOrder, ['mode', 'model', 'effort']);
  });

  group('term_fixture flood gate', () {
    setUpAll(buildTestHost);
    late Directory profile;
    late Directory work;
    setUp(() {
      profile = tempDir('flood_profile_');
      work = tempDir('flood_work_');
    });
    tearDown(() async {
      killReported(work);
      await deleteTree(work);
      await deleteTree(profile);
    });

    // Far past the channel window and the pipes, so the fixture is still
    // flooding, stalled on credit, when the test decides about the gate.
    const total = 16 * 1024 * 1024;

    Future<(OpenTerminal, File)> flooding({
      required void Function(Uint8List data) onData,
    }) async {
      final d = await Desktop.start(
        profile,
        helloTimeout: const Duration(minutes: 2),
        environment: {
          'TERM_FIXTURE_HOST': testHostExecutable(),
          'KUMIKO_TEST_RESOLVE_TIMEOUT_MS': '120000',
          'KUMIKO_TEST_ATTACH_TIMEOUT_MS': '120000',
        },
      );
      addTearDown(d.dispose);
      await d.waitState(within: const Duration(minutes: 2));
      await d.saveFixtureProfile(cwd: work.path);
      final ready = MarkerLatch('READY;');
      final t = await d.openTerminal(
        'fixture',
        onData: (data) {
          ready.add(data);
          onData(data);
        },
      );
      addTearDown(() async {
        try {
          await d.closeTerminal(t.id).timeout(const Duration(seconds: 30));
        } on Object {
          // not under test
        }
        await t.subscription.cancel();
      });
      await eventually(
        () => ready.seen,
        within: const Duration(minutes: 2),
        reason: 'the fixture never printed READY;',
      );
      return (t, File(joinPath(work.path, 'gate')));
    }

    /// Floods [total] bytes with a gate and returns how many `GATED;`
    /// markers came before `FLOODED:` ended it. Reading pauses after 1 MiB, so
    /// the fixture stalls on credit long before the end while [atPause]
    /// runs; the count then covers the whole flood.
    Future<int> gatedFlood(void Function(File gate) atPause) async {
      const window = 1024 * 1024;
      OpenTerminal? term;
      var counting = false;
      var received = 0;
      var count = 0;
      var flooded = false;
      var gatedCarry = '';
      var endCarry = '';
      final paused = Completer<void>();
      final (t, gate) = await flooding(
        onData: (data) {
          if (!counting) return;
          received += data.length;
          final text = latin1.decode(data);
          final gated = gatedCarry + text;
          count += 'GATED;'.allMatches(gated).length;
          gatedCarry = gated.length < 5
              ? gated
              : gated.substring(gated.length - 5);
          final ended = endCarry + text;
          if (ended.contains('FLOODED:')) flooded = true;
          endCarry = ended.length < 7
              ? ended
              : ended.substring(ended.length - 7);
          if (received >= window && !paused.isCompleted) {
            term!.pause();
            paused.complete();
          }
        },
      );
      term = t;
      counting = true;
      await t.send('flood $total gate');
      await paused.future.timeout(
        const Duration(minutes: 2),
        onTimeout: () => fail('the flood never reached 1 MiB'),
      );
      expect(flooded, isFalse, reason: 'the flood ended before the pause');
      expect(count, 0, reason: 'GATED; came before the gate decision');
      atPause(gate);
      t.resume();
      await eventually(
        () => flooded,
        within: const Duration(minutes: 2),
        reason: 'the flood never wrote FLOODED:',
      );
      return count;
    }

    test(
      'a gate created mid-flood makes it write GATED; exactly once',
      () async {
        expect(await gatedFlood((gate) => gate.writeAsStringSync('go')), 1);
      },
    );

    test('without the gate file it never writes GATED;', () async {
      expect(await gatedFlood((_) {}), 0);
    });
  });
}
