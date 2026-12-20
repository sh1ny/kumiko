import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:host_protocol/host_protocol.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:test/test.dart';

import 'harness.dart';

const permissionAction = <String, Object?>{
  'permission': {
    'toolCall': {'toolCallId': 'tool-1', 'title': 'Change file'},
    'options': [
      {'optionId': 'yes', 'name': 'Allow once', 'kind': 'allow_once'},
      {'optionId': 'no', 'name': 'Reject', 'kind': 'reject_once'},
    ],
  },
};
Json textUpdate(String text) => {
  'sessionUpdate': 'agent_message_chunk',
  'content': {'type': 'text', 'text': text},
};

List<Json> agentRows(Directory profile) {
  final db = sqlite3.open(
    joinPath(profile.path, 'kumiko.db'),
    mode: OpenMode.readOnly,
  );
  try {
    return [
      for (final row in db.select('SELECT * FROM agent_session ORDER BY rowid'))
        Map<String, Object?>.of(row),
    ];
  } finally {
    db.close();
  }
}

/// One real contained adapter, not an in-memory transport or launch substitute.
class AgentPeer {
  AgentPeer(this.desktop) {
    subscription = desktop.session.notifications.listen((n) {
      if (n.method.startsWith('agent/')) notifications.add(n);
    });
    addTearDown(() async {
      await data?.cancel();
      await subscription.cancel();
    });
  }
  final Desktop desktop;
  final notifications = <HostNotification>[];
  final events = <Json>[];
  late final StreamSubscription<HostNotification> subscription;
  StreamSubscription<String>? data;
  late AgentStartResult started;
  String get id => started.sessionId;
  Future<Json> call(String method, [Json? params]) async =>
      (await desktop.connection.request(method, params ?? {'sessionId': id}))
          as Json;
  Future<AgentStartResult> start(
    String workspace, {
    String? runtime,
    bool startAnyway = false,
  }) async {
    started = AgentStartResult.fromJson(
      await call(
        Method.agentStart,
        AgentStartParams(
          workspaceId: workspace,
          runtimeProfileId: runtime,
          startAnyway: startAnyway,
        ).toJson(),
      ),
    );
    return started;
  }

  Future<void> attach({
    bool credit = true,
    void Function(Json)? onEvent,
    void Function(int)? onBytes,
    bool waitReady = false,
  }) async {
    final stream = desktop.connection.attachInbound(
      started.eventChannel,
      grantInitial: false,
    );
    final bytes = onBytes == null
        ? stream.cast<List<int>>()
        : stream.map<List<int>>((chunk) {
            onBytes(chunk.length);
            return chunk;
          });
    data = bytes.transform(utf8.decoder).transform(const LineSplitter()).listen(
      (line) {
        final event = jsonDecode(line) as Json;
        events.add(event);
        onEvent?.call(event);
      },
    );
    await call(Method.agentAttach);
    if (credit) desktop.connection.grantInitial(started.eventChannel);
    if (waitReady) await ready();
  }

  Future<void> ready() async {
    await wait(
      Method.agentState,
      where: (params) => params['state'] == 'idle',
      within: const Duration(minutes: 2),
    );
  }

  List<Json> of(String method) => [
    for (final n in notifications)
      if (n.method == method && n.params['sessionId'] == id) n.params,
  ];
  Future<Json> wait(
    String method, {
    bool Function(Json)? where,
    Duration within = const Duration(seconds: 20),
  }) async {
    bool matches(Json p) => where?.call(p) ?? true;
    await eventually(
      () => of(method).any(matches),
      within: within,
      reason: 'no $method for $id',
    );
    return of(method).lastWhere(matches);
  }

  Future<void> prompt([String text = 'hello']) async {
    await call(Method.agentPrompt, {'sessionId': id, 'text': text});
  }

  /// Closes the session and waits for its `closed` exit. Closing can take
  /// the host's own stop and kill budgets, so the wait is a hang guard, not a
  /// bound (AGENTS.md, rule 4).
  ///
  /// The host answers a close with either an exit or `agent/closeFailed`.
  /// Whichever arrives first after the close decides, and any answer other
  /// than a `closed` exit fails at once with its parameters (rule 6), so a
  /// failed close is reported as itself rather than as an expired guard.
  Future<void> close() async {
    final exitsBefore = of(Method.agentExited).length;
    final failuresBefore = of(Method.agentCloseFailed).length;
    await call(Method.agentClose);
    await eventually(
      () =>
          of(Method.agentExited).length > exitsBefore ||
          of(Method.agentCloseFailed).length > failuresBefore,
      within: const Duration(minutes: 2),
      reason: 'no agent/exited or agent/closeFailed for $id after close',
    );
    final failures = of(Method.agentCloseFailed).skip(failuresBefore);
    if (failures.isNotEmpty) fail('close of $id failed: ${failures.first}');
    final exit = of(Method.agentExited)[exitsBefore];
    if (exit['reason'] != 'closed') fail('close of $id exited with $exit');
  }
}

const qualifiedClaudeInfo = {
  'name': '@agentclientprotocol/claude-agent-acp',
  'version': '0.99.1',
};

const claudeFixtureModes = [
  'default',
  'acceptEdits',
  'auto',
  'bypassPermissions',
];

Json fixtureConfigOption(String id, List<String> values, {String? current}) => {
  'id': id,
  'name': id,
  'category': id == 'effort' ? 'thought_level' : id,
  'type': 'select',
  'currentValue': current ?? values.first,
  'options': [
    for (final value in values) {'value': value, 'name': value},
  ],
};

final claudeFixtureSettings = [
  fixtureConfigOption('mode', claudeFixtureModes),
  fixtureConfigOption('model', ['sonnet', 'opus']),
  fixtureConfigOption('effort', ['low', 'medium', 'high', 'xhigh']),
];

List<(String, String)> fixtureSettingsRequests(File report) => [
  for (final row in fixtureReports(report))
    if (row['settingRequested'] case final Json request)
      (request['configId']! as String, request['value']! as String),
];

Future<AgentRunSettings> settingsEvent(AgentPeer peer) async {
  bool isSettings(Json event) => event['kind'] == 'settings';
  await eventually(
    () => peer.events.any(isSettings),
    within: const Duration(minutes: 2),
    reason: 'run did not deliver a settings event',
  );
  return AgentEvent.fromJson(peer.events.singleWhere(isSettings)).settings!;
}

/// Scripts and fixture reports live in the workspace, outside Kumiko's private
/// profile. In particular conversation canaries never enter runtime/env_json.
Future<File> saveAgentFixture(
  Desktop d,
  Directory work, {
  String id = 'acp',
  Json script = const {},
  List<String> args = const [],
  Map<String, String> env = const {},
  String? executable,
  String? model,
  ReasoningEffort? effort,
  PermissionLevel? permissions,
}) async {
  final file = File(joinPath(work.path, '$id.script.json'));
  final report = File(joinPath(work.path, '$id.report.jsonl'));
  file.writeAsStringSync(jsonEncode({'reportFile': report.path, ...script}));
  await d.connection.request(
    Method.runtimeSave,
    RuntimeSaveParams(
      RuntimeProfile(
        id: id,
        name: 'Scripted $id',
        runtimeKind: 'claude-code',
        executable: executable ?? testHostExecutable(),
        args: ['--test-fixture', 'acp-agent', '--script', file.path, ...args],
        env: env,
        model: model,
        reasoningEffort: effort,
        permissions: permissions,
      ),
    ),
  );
  return report;
}

/// Complete report lines only: the fixture may be appending the last one.
List<Json> fixtureReports(File file) {
  if (!file.existsSync()) return [];
  final lines = file.readAsStringSync().split('\n')..removeLast();
  return [
    for (final line in lines)
      if (line.trim().isNotEmpty) jsonDecode(line) as Json,
  ];
}

Future<Json> waitFixture(File report, bool Function(Json) test) async {
  await eventually(
    () => fixtureReports(report).any(test),
    within: const Duration(minutes: 2),
    reason: 'fixture report missing: ${report.path}',
  );
  return fixtureReports(report).lastWhere(test);
}

Matcher rpcCode(String reason) =>
    throwsA(isA<RpcException>().having((e) => e.reason, 'reason', reason));

/// The text of every prompt the fixture adapter of [report] received, in
/// order, from its `promptReceived` reports (written for every
/// `session/prompt`, even one the fixture then refuses). The payload of each
/// must be exactly one `{type: text, text: ...}` block; anything else fails
/// the test.
List<String> promptTexts(File report) {
  final texts = <String>[];
  for (final entry in fixtureReports(report)) {
    if (!entry.containsKey('promptReceived')) continue;
    final payload = entry['promptReceived'];
    if (payload is! List || payload.length != 1) {
      fail('a prompt is not exactly one block: ${jsonEncode(payload)}');
    }
    final block = payload.single;
    if (block is! Map || block['type'] != 'text' || block['text'] is! String) {
      fail(
        'a prompt block is not {type: text, text: ...}: ${jsonEncode(block)}',
      );
    }
    texts.add(block['text'] as String);
  }
  return texts;
}
