import 'dart:async';
import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:host_protocol/host_protocol.dart';

import 'fixture_kumiko_tool.dart';

/// Actual stdio ACP fixture. The JSON environment script is test data, never
/// provider qualification. Only explicitly named environment values are
/// reported; neither inherited credentials nor full environment are dumped.
/// `closeStdinAfterSettings` selects an adversarial fixture that stops all
/// synchronous input reads before closing stdin, while keeping stdout alive.
Future<int> runAcpAgentFixture(List<String> args) async {
  final scriptIndex = args.indexOf('--script');
  final script = jsonDecode(
    scriptIndex >= 0
        ? File(args[scriptIndex + 1]).readAsStringSync()
        : Platform.environment['KUMIKO_TEST_ACP_SCRIPT'] ?? '{}',
  ) as Json;
  void report(Json value) {
    final path = script['reportFile'];
    if (path is String) {
      File(path).writeAsStringSync(
        '${jsonEncode({'executable': Platform.resolvedExecutable, ...value})}\n',
        mode: FileMode.append,
        flush: true,
      );
    }
  }

  if (script['closeStdinAfterSettings'] == true) {
    return _closedInputAgent(report);
  }
  final sink = stdout.nonBlocking;
  return runAcpAgentScript(
    script: script,
    args: ['--test-fixture', 'acp-agent', ...args],
    input: stdin,
    write: (bytes) async {
      sink.add(bytes);
      await sink.flush();
    },
    closeOutput: sink.close,
    writeError: stderr.writeln,
    environment: Platform.environment,
    cwd: Directory.current.path,
    report: report,
    spawnTree: () async {
      final child = await Process.start(Platform.resolvedExecutable, [
        '--test-fixture',
        'tree',
      ]);
      child.stdout.drain<void>().ignore();
      child.stderr.drain<void>().ignore();
      child.exitCode.ignore();
    },
    spawnPipeHolder: () async {
      final child = await Process.start(Platform.resolvedExecutable, [
        '--test-fixture',
        'sleeper',
      ], mode: ProcessStartMode.inheritStdio);
      child.exitCode.ignore();
    },
  );
}

/// No asynchronous stdin reader owns a pending native call when this
/// adversarial adapter closes its own read handle.
Future<int> _closedInputAgent(void Function(Json) report) async {
  while (true) {
    final line = stdin.readLineSync(encoding: utf8);
    if (line == null) return 0;
    final request = jsonDecode(line) as Json;
    final method = request['method'];
    final Json result;
    if (method == 'initialize') {
      result = {
        'protocolVersion': 1,
        'agentInfo': {'name': 'scripted-acp', 'version': 'test-only'},
        'agentCapabilities': {'loadSession': true},
      };
    } else if (method == 'session/new') {
      result = {
        'sessionId': 'native-stdin-closed',
        'configOptions': [_fixtureMode],
      };
    } else if (method == 'session/set_config_option') {
      final params = request['params'] as Json;
      result = {
        'configOptions': [
          {..._fixtureMode, 'currentValue': params['value']},
        ],
      };
    } else {
      throw StateError('unexpected request before stdin close: $method');
    }
    stdout.writeln(
      jsonEncode({'jsonrpc': '2.0', 'id': request['id'], 'result': result}),
    );
    await stdout.flush();
    if (method != 'session/set_config_option') continue;
    if (Platform.isWindows) {
      final kernel = DynamicLibrary.open('kernel32.dll');
      final getStd = kernel
          .lookupFunction<IntPtr Function(Uint32), int Function(int)>(
            'GetStdHandle',
          );
      final close = kernel
          .lookupFunction<Int32 Function(IntPtr), int Function(int)>(
            'CloseHandle',
          );
      if (close(getStd(0xfffffff6)) == 0) {
        throw StateError('could not close native stdin');
      }
    } else {
      final close = DynamicLibrary.process()
          .lookupFunction<Int32 Function(Int32), int Function(int)>('close');
      if (close(0) != 0) throw StateError('could not close native stdin');
    }
    report({'stdinClosed': true});
    ReceivePort();
    await Completer<void>().future;
  }
}

const acpFixtureName = 'scripted-acp';
const acpFixtureVersion = 'test-only';
const _fixtureMode = {
  'id': 'mode',
  'type': 'select',
  'currentValue': 'default',
  'options': [
    {'value': 'default'},
    {'value': 'acceptEdits'},
    {'value': 'auto'},
    {'value': 'bypassPermissions'},
  ],
};

/// Script format (all optional): agentInfo, agentCapabilities, protocolVersion,
/// nativeSessionId; errors maps ACP method -> {code,message,data?};
/// newSessionUpdates is emitted atomically with the session/new result to
/// exercise native messages coalesced into one read, before afterNew actions.
/// afterNew actions run after the session/new result has been written.
/// newConfigOptions, loadConfigOptions and resumeConfigOptions are optional
/// advertised options; settingsConfigOptions supplies values when a restore
/// did not advertise them yet. settingsSteps maps each configId to optional
/// beforeReply actions, error, noReply, values to overwrite, omit ids or a raw
/// result. Every setting request is reported before running beforeReply.
/// prompt/load/resume are ordered action arrays; cancel is honour|ignore|race;
/// holdPrompt waits for cancel; reportLaunch + reportEnv:[names] report only
/// requested metadata; reportFile receives test reports, never host logs.
/// beforeInitializeExit:{status,stderr}, exitStatus ends after a prompt.
/// Actions: update:{sessionUpdate,...}, permission:{toolCall,options} with
/// optional rpcId (the exact native JSON-RPC request identifier),
/// stderr:string, report:true, oversizedBytes:int, exit:int, spawnTree:true,
/// spawnPipeHolder:true (a sleeper inheriting the actual ACP output handles),
/// stallStdin:true, flood:{count,update,indexPrefix?}, waitCancel:true,
/// stopReason:string, gatedUpdate:{update,prefixBytes,releaseFile},
/// waitFile:path, closeStdout:true (close output while remaining alive).
/// An indexed flood prepends `<indexPrefix><index>:` to each text update.
/// A gated update flushes its prefix, reports prefixWritten, then waits for the
/// owned release file before writing the rest of the same actual ACP line.
/// Permission actions wait for their actual JSON-RPC outcomes before advancing;
/// waitPermission:false permits a batch of outstanding requests (cap tests).
/// Permission outcomes are reported when their responses are read, in wire
/// order with cancellation, not when an action's asynchronous wait resumes.
/// blockedWriteAfterMs arms an external report during an unaccepted write;
/// its matching writeCompleted report distinguishes a completed write.
/// Injected bytes are for cheap fixture-contract tests; production smoke uses
/// the same runner with real stdio inside a real containment unit.
Future<int> runAcpAgentScript({
  required Json script,
  required List<String> args,
  required Stream<List<int>> input,
  required Future<void> Function(List<int>) write,
  required void Function(String) writeError,
  required void Function(Json) report,
  Map<String, String> environment = const {},
  String cwd = '',
  Future<void> Function()? spawnTree,
  Future<void> Function()? spawnPipeHolder,
  Future<void> Function()? closeOutput,
}) async {
  final reader = StreamIterator<String>(
    input.transform(utf8.decoder).transform(const LineSplitter()),
  );
  final pending = <Object, Completer<Json>>{};
  final tasks = <Future<void>>{};
  final closed = Completer<void>();
  var ended = false;
  var stalled = false;
  var status = 0;
  var nextId = 1;
  Object? promptId;
  final kumikoTool = script['kumikoTool'] is Json
      ? KumikoToolDriver(script['kumikoTool'] as Json, report)
      : null;
  Object? mcpServers;
  var native = script['nativeSessionId'] as String? ?? 'fixture-native';
  List<Json> nativeOptions = const [];
  Json sessionConfig(String key) {
    final defaults =
        script[key] ?? script['settingsConfigOptions'] ?? const [_fixtureMode];
    nativeOptions = defaults is List
        ? defaults.whereType<Json>().toList()
        : const [];
    return {
      if (key == 'newConfigOptions' || script.containsKey(key))
        'configOptions': defaults,
    };
  }

  Completer<void>? cancelled;
  var cancelledTurn = false;
  void stop(int code) {
    if (ended) return;
    status = code;
    ended = true;
    if (!closed.isCompleted) closed.complete();
    reader.cancel().ignore();
  }

  Future<void> bytes(List<int> data) async {
    if (ended) return;
    Timer? timer;
    final millis = script['blockedWriteAfterMs'];
    if (millis is int) {
      timer = Timer(
        Duration(milliseconds: millis),
        () => report({'blockedWrite': true, 'bytes': data.length}),
      );
    }
    try {
      await write(data);
    } finally {
      timer?.cancel();
    }
    if (!ended && millis is int) {
      report({'writeCompleted': true, 'bytes': data.length});
    }
  }

  // Request handlers run concurrently so they can still receive cancellation
  // and permission replies. Give each complete line exclusive ownership until
  // every write/flush finishes, including intentionally fragmented lines.
  // Keep failures on the chain: later lines must not bypass a failed write.
  var writeTail = Future<void>.value();
  Future<void> writeLine(Future<void> Function() action) {
    return writeTail = writeTail.then((_) => action());
  }

  Future<void> send(Json value) {
    final data = utf8.encode('${jsonEncode(value)}\n');
    return writeLine(() => bytes(data));
  }

  Future<void> result(Object id, Json value) =>
      send({'jsonrpc': '2.0', 'id': id, 'result': value});
  Json updateMessage(Json value) => {
    'jsonrpc': '2.0',
    'method': 'session/update',
    'params': {'sessionId': native, 'update': value},
  };
  Future<void> update(Json value) => send(updateMessage(value));

  Future<void> waitForRelease(File file) async {
    if (file.existsSync()) {
      return;
    }
    final released = Completer<void>();
    // Poll a real file predicate, not elapsed time: EOF also releases the
    // action so a gated child cannot keep its fixture runner alive.
    final poll = Timer.periodic(const Duration(milliseconds: 10), (_) {
      if (!released.isCompleted && file.existsSync()) {
        released.complete();
      }
    });
    try {
      await Future.any([released.future, closed.future]);
    } finally {
      poll.cancel();
    }
  }

  Future<void> gatedUpdate(Json gate) {
    final data = utf8.encode(
      '${jsonEncode(updateMessage(gate['update'] as Json))}\n',
    );
    final prefix = gate['prefixBytes'] as int;
    return writeLine(() async {
      await bytes(Uint8List.sublistView(data, 0, prefix));
      if (ended) {
        return;
      }
      report({'prefixWritten': true, 'bytes': prefix});
      await waitForRelease(File(gate['releaseFile'] as String));
      if (!ended) {
        await bytes(Uint8List.sublistView(data, prefix));
      }
    });
  }

  // Scripted adapter output may echo the Kumiko secret, as a careless
  // adapter might: <kumiko-secret> in any string of an error, update or
  // permission request becomes the mcpServers entry's secret.
  // <kumiko-secret-head> and <kumiko-secret-tail> are its first 20
  // characters and the rest, to split it across streamed chunks.
  Object? secretIn(Object? value) => switch (value) {
    final String s when s.contains('<kumiko-secret') =>
      s
          .replaceAll(
            '<kumiko-secret-head>',
            kumikoSecret(mcpServers).substring(0, 20),
          )
          .replaceAll(
            '<kumiko-secret-tail>',
            kumikoSecret(mcpServers).substring(20),
          )
          .replaceAll('<kumiko-secret>', kumikoSecret(mcpServers)),
    final Map<Object?, Object?> m => <String, Object?>{
      for (final e in m.entries) e.key! as String: secretIn(e.value),
    },
    final List<Object?> l => [for (final v in l) secretIn(v)],
    _ => value,
  };
  Json withSecret(Json error) => secretIn(error)! as Json;
  Json launchReport() => {
    'argv': args,
    'cwd': cwd,
    'env': {
      for (final name in script['reportEnv'] as List? ?? const [])
        if (name is String && environment.containsKey(name))
          name: environment[name],
    },
  };
  Future<String?> actions(Object? source) async {
    if (source is! List) return null;
    for (final value in source) {
      if (ended) return null;
      final action = value as Json;
      if (action['update'] case final Json value) {
        await update(withSecret(value));
      }
      if (action['gatedUpdate'] case final Json gate) {
        await gatedUpdate(gate);
      }
      if (action['stderr'] case final String value) writeError(value);
      if (action['stderrSecret'] == true) {
        // The Kumiko secret of the mcpServers entry, as a careless adapter
        // might print it. The host must redact it from any stderr tail.
        writeError('adapter saw secret=${kumikoSecret(mcpServers)}');
      }
      if (action['writeFile'] case final Json value) {
        File(value['path'] as String)
            .writeAsStringSync(value['text'] as String);
      }
      if (action['report'] == true) report(launchReport());
      if (action['waitFile'] case final String path) {
        await waitForRelease(File(path));
      }
      if (action['closeStdout'] == true) {
        if (closeOutput == null) {
          throw StateError('closeStdout requires an output-close callback');
        }
        await closeOutput();
        // EOF must not be confused with leader exit. Keep reading native
        // stdin until containment or the test closes the fixture's input.
        await closed.future;
        return null;
      }
      if (action['spawnTree'] == true) {
        if (spawnTree == null) {
          throw StateError('spawnTree requires a process fixture');
        }
        await spawnTree();
        report({'spawnedTree': true});
      }
      if (action['spawnPipeHolder'] == true) {
        if (spawnPipeHolder == null) {
          throw StateError('spawnPipeHolder requires a process fixture');
        }
        await spawnPipeHolder();
        report({'spawnedPipeHolder': true});
      }
      if (action['permission'] case final Json permission) {
        final id = action['rpcId'] ?? 'fixture-permission-${nextId++}';
        final response = Completer<Json>();
        pending[id] = response;
        await send({
          'jsonrpc': '2.0',
          'id': id,
          'method': 'session/request_permission',
          'params': {'sessionId': native, ...withSecret(permission)},
        });
        if (action['waitPermission'] != false) {
          await response.future;
        }
      }
      if (action['oversizedBytes'] case final int count) {
        await writeLine(() async {
          // Deliberately invalid oversized line without allocating it all.
          var left = count;
          final chunk = Uint8List(65536)..fillRange(0, 65536, 120);
          while (left > 0 && !ended) {
            final n = left < chunk.length ? left : chunk.length;
            await bytes(Uint8List.sublistView(chunk, 0, n));
            left -= n;
          }
          await bytes([10]);
        });
      }
      if (action['flood'] case final Json flood) {
        final count = flood['count'] as int;
        final value = flood['update'] as Json;
        final prefix = flood['indexPrefix'] as String?;
        for (var i = 0; i < count && !ended; i++) {
          if (prefix == null) {
            await update(value);
          } else {
            final content = value['content'] as Json;
            await update({
              ...value,
              'content': {...content, 'text': '$prefix$i:${content['text']}'},
            });
          }
          report({'writtenUpdates': i + 1});
        }
      }
      if (action['waitCancel'] == true) await cancelled!.future;
      if (action['stallStdin'] == true) {
        stalled = true;
        report({'stdinStalled': true});
        await closed.future;
      }
      if (action['exit'] case final int code) {
        stop(code);
        return null;
      }
      if (action['stopReason'] case final String reason) return reason;
    }
    return null;
  }

  Future<void> handle(Json message) async {
    final id = message['id'];
    final method = message['method'];
    final params = message['params'] as Json? ?? {};
    if (method == null && id != null) {
      final response = pending.remove(id);
      if (response != null) {
        final answer = message['result'] as Json? ?? {};
        // The next line may already be buffered. Observe receipt before
        // completing the future: its action can still be awaiting send/flush.
        report({'permissionOutcome': answer['outcome']});
        response.complete(answer);
      }
      return;
    }
    if (method == 'session/cancel') {
      report({'cancelReceived': true});
      final mode = script['cancel'] as String? ?? 'honour';
      if (mode != 'ignore') {
        cancelledTurn = true;
        if (cancelled != null && !cancelled!.isCompleted) cancelled!.complete();
      }
      return;
    }
    if (id == null) return;
    // Every prompt is reported, before the scripted error and the busy check
    // can refuse it, so a test can tell a refused prompt from one never sent.
    if (method == 'session/prompt') {
      report({'promptReceived': params['prompt']});
    }
    final errors = script['errors'];
    final error = errors is Json ? errors[method] : null;
    if (error is Json) {
      await send({'jsonrpc': '2.0', 'id': id, 'error': withSecret(error)});
      return;
    }
    switch (method) {
      case 'initialize':
        if (script['reportLaunch'] == true) report(launchReport());
        await actions(script['initialize']);
        await result(id, {
          'protocolVersion': script['protocolVersion'] ?? 1,
          'agentInfo':
              script['agentInfo'] ??
              {'name': acpFixtureName, 'version': acpFixtureVersion},
          'agentCapabilities': script['agentCapabilities'] ?? {},
        });
      case 'session/new':
        report({'newCwd': params['cwd'], 'mcpServers': params['mcpServers']});
        mcpServers = params['mcpServers'];
        if (kumikoTool?.when == 'session/new') {
          // Like an adapter: the call runs alongside session/new.
          unawaited(kumikoTool!.run(mcpServers));
        }
        await actions(script['new']);
        if (script['newErrorAfterActions'] case final Json error) {
          await send({'jsonrpc': '2.0', 'id': id, 'error': withSecret(error)});
          return;
        }
        final session = <String, Object?>{
          'sessionId': native,
          ...sessionConfig('newConfigOptions'),
        };
        final initial = script['newSessionUpdates'];
        if (initial is List) {
          final burst = StringBuffer()
            ..writeln(
              jsonEncode({'jsonrpc': '2.0', 'id': id, 'result': session}),
            );
          for (final update in initial) {
            burst.writeln(jsonEncode(updateMessage(update as Json)));
          }
          final data = utf8.encode(burst.toString());
          await writeLine(() => bytes(data));
        } else {
          await result(id, session);
        }
        await actions(script['afterNew']);
      case 'session/load' || 'session/resume':
        native = params['sessionId'] as String;
        report({'method': method, ...params});
        mcpServers = params['mcpServers'];
        final kind = method == 'session/load' ? 'load' : 'resume';
        await actions(script[kind]);
        await result(id, sessionConfig('${kind}ConfigOptions'));
      case 'session/set_config_option':
        final key = params['configId'] as String;
        report({'settingRequested': params});
        final steps = script['settingsSteps'] as Json?;
        final step = steps?[key] as Json?;
        await actions(step?['beforeReply']);
        if (ended || step?['noReply'] == true) return;
        if (step?['error'] case final Json error) {
          await send({'jsonrpc': '2.0', 'id': id, 'error': withSecret(error)});
          return;
        }
        if (step?['result'] case final Json value) {
          await result(id, value);
          return;
        }
        final values = <String, Object?>{
          key: params['value'],
          ...?step?['values'] as Json?,
        };
        final omitted = step?['omit'] as List<Object?>? ?? const [];
        nativeOptions = [
          for (final option in nativeOptions)
            if (!omitted.contains(option['id']))
              if (values.containsKey(option['id']))
                {...option, 'currentValue': values[option['id']]}
              else
                option,
        ];
        await result(id, {'configOptions': nativeOptions});
      case 'session/prompt':
        if (promptId != null) {
          await send({
            'jsonrpc': '2.0',
            'id': id,
            'error': {'code': -32000, 'message': 'turn already running'},
          });
          return;
        }
        promptId = id;
        native = params['sessionId'] as String;
        cancelled = Completer<void>();
        cancelledTurn = false;
        report({'prompt': params['prompt'], 'sessionId': native});
        if (kumikoTool?.when == 'prompt') await kumikoTool!.run(mcpServers);
        final reason = await actions(script['prompt']);
        if (script['promptErrorAfterActions'] case final Json error) {
          await send({'jsonrpc': '2.0', 'id': id, 'error': withSecret(error)});
          promptId = null;
          return;
        }
        if (script['holdPrompt'] == true && !cancelledTurn) {
          await cancelled!.future;
        }
        if (!ended) {
          await result(id, {
            'stopReason': cancelledTurn
                ? (script['cancel'] == 'race' ? 'end_turn' : 'cancelled')
                : reason ?? script['stopReason'] ?? 'end_turn',
          });
        }
        promptId = null;
        if (script['exitStatus'] case final int code) stop(code);
      default:
        await send({
          'jsonrpc': '2.0',
          'id': id,
          'error': {'code': -32601, 'message': 'method not found'},
        });
    }
  }

  try {
    final early = script['beforeInitializeExit'];
    if (early is Json) {
      if (early['stderr'] is String) writeError(early['stderr']! as String);
      stop(early['status'] as int? ?? 1);
    }
    while (!ended && await reader.moveNext()) {
      if (stalled) {
        await closed.future;
        break;
      }
      final message = jsonDecode(reader.current) as Json;
      // Do not await a prompt here: permission responses and cancellation must
      // still be read while scripted turn work is pending.
      late final Future<void> task;
      task = handle(message)
          .catchError((Object error) {
            writeError('$error');
            stop(1);
          })
          .whenComplete(() => tasks.remove(task));
      tasks.add(task);
      if (stalled) await closed.future;
    }
  } finally {
    ended = true;
    if (!closed.isCompleted) closed.complete();
    if (cancelled != null && !cancelled!.isCompleted) cancelled!.complete();
    for (final response in pending.values) {
      if (!response.isCompleted) {
        response.complete({
          'outcome': {'outcome': 'cancelled'},
        });
      }
    }
    pending.clear();
    await reader.cancel();
    await Future.wait(tasks.toList());
  }
  return status;
}
