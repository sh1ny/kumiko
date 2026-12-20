import 'dart:convert';
import 'dart:typed_data';

import 'messages.dart';

const int maxAgentEventBytes = 256 * 1024;
const int maxAgentTextEventBytes = 64 * 1024;
const int maxAgentTextChunkBytes = 1024 * 1024;
const int maxAgentToolItemBytes = 64 * 1024;
const int maxAgentLocations = 64;
const int maxAgentPlanEntries = 256;
const int maxAgentPlanEntryBytes = 1024;
const int maxAgentEventFrameBytes = 64 * 1024;

/// The most transcript entries a desktop keeps for one session. The host
/// remembers at least as many of a session's tool calls, so a sparse update
/// of a call the desktop still shows is never taken for its first event.
const int maxAgentTranscriptEntries = 2000;
const int maxAgentEventReassemblyBytes =
    maxAgentEventBytes + maxAgentEventFrameBytes;

/// Bounds of the normalized tool fields and of a tool event's fixed part,
/// on encoded JSON: a string by its contents without quotes, a list or the
/// whole part by its full JSON (agent-transcript-structure D3).
const int maxAgentToolSubjectBytes = 1024;
const int maxAgentToolVerbBytes = 128;
const int maxAgentToolInputBytes = 4096;
const int maxAgentToolInputNameBytes = 64;
const int maxAgentToolInputValueBytes = 1024;
const int maxAgentToolIdentityBytes = 4096;
const int maxAgentToolTitleBytes = 4096;
const int maxAgentToolStatusBytes = 64;
const int maxAgentLocationPathBytes = 4096;
const int maxAgentLocationsBytes = 32 * 1024;
const int maxAgentToolFixedBytes = 64 * 1024;

/// The input names a subject may come from, and so the only values of a
/// tool event's `subjectInput`: the OMP table's arguments and Codex's
/// `command` (agent-transcript-structure D13). A receiver ignores any other.
const Set<String> agentSubjectInputNames = {
  'path',
  'command',
  'pattern',
  'query',
  'task',
};

/// Shared tool category of the transcript's tool line.
enum AgentToolCategory {
  read,
  edit,
  write,
  run,
  search,
  fetch,
  agent,
  mcp,
  other,
}

/// Normalized tool state. The native `status` keeps its own meaning.
enum AgentToolState { running, succeeded, failed, declined, incomplete }

/// How a tool's diff content is written: a unified patch, or old and new
/// texts. Only unified diffs are coloured as a patch.
enum AgentDiffFormat { unified, texts }

/// One named entry of a tool's display input. Both are display strings.
class AgentToolInput {
  const AgentToolInput(this.name, this.value);
  final String name;
  final String value;
  Json toJson() => {'name': name, 'value': value};
}

const _normalizedToolKeys = [
  'category',
  'verb',
  'subject',
  'state',
  'exitCode',
  'linesAdded',
  'linesRemoved',
  'diffFormat',
  'input',
  'inputClipped',
  'subjectInput',
];

enum AgentEventKind {
  user,
  agentText,
  thought,
  tool,
  toolUpdate,
  plan,
  notice,
  replay,
  turn,
  child,
  settings,
  hookLines,
  preparation,
}

enum AgentReplayPhase { start, end }

/// Normalized transcript event, independent of ACP. No session id is needed:
/// the channel identifies its session. Optional tool fields retain partial
/// updates; content and locations are JSON objects (text/diff/resource data).
/// Tool `contentTruncated` and `locationsTruncated` identify independent loss;
/// `truncated` is their aggregate indicator. Sparse replacement clears only
/// the loss metadata belonging to the field it replaces.
/// Use [encodeAgentEvent], not [toJson], when writing to a channel: it applies
/// the host's size policy. [fromJson] validates a received wire event.
///
/// Tool events may carry normalized fields ([category], [verb], [subject],
/// [state], [exitCode], [linesAdded], [linesRemoved], [diffFormat], [input],
/// [inputClipped], [subjectInput]). They are optional: a receiver renders an
/// event with any subset of them, and the host sends them only when both
/// peers negotiated [Capability.agentTranscriptV1]. [fromJson] drops a
/// normalized field with a wrong type or an unknown value and keeps the rest
/// of the event.
class AgentEvent {
  const AgentEvent._(this.kind, this._fields, [this.settings]);

  factory AgentEvent.text(AgentEventKind kind, String text) {
    if (!_textKind(kind)) throw ArgumentError.value(kind, 'kind');
    return AgentEvent._(kind, {'text': text});
  }
  factory AgentEvent.tool({
    required String toolCallId,
    bool update = false,
    String? title,
    String? status,
    String? toolKind,
    List<Json>? content,
    List<Json>? locations,
    AgentToolCategory? category,
    String? verb,
    String? subject,
    AgentToolState? state,
    int? exitCode,
    int? linesAdded,
    int? linesRemoved,
    AgentDiffFormat? diffFormat,
    List<AgentToolInput>? input,
    bool? inputClipped,
    String? subjectInput,
  }) => AgentEvent._(update ? AgentEventKind.toolUpdate : AgentEventKind.tool, {
    'toolCallId': toolCallId,
    'title': ?title,
    'status': ?status,
    'toolKind': ?toolKind,
    'content': ?content,
    'locations': ?locations,
    'category': ?category?.name,
    'verb': ?verb,
    'subject': ?subject,
    'state': ?state?.name,
    'exitCode': ?exitCode,
    'linesAdded': ?linesAdded,
    'linesRemoved': ?linesRemoved,
    'diffFormat': ?diffFormat?.name,
    if (input != null) 'input': [for (final e in input) e.toJson()],
    if (inputClipped == true) 'inputClipped': true,
    if (input != null && subjectInput != null) 'subjectInput': subjectInput,
  });
  factory AgentEvent.plan(List<Json> entries) =>
      AgentEvent._(AgentEventKind.plan, {'entries': entries});
  factory AgentEvent.notice(String text) =>
      AgentEvent._(AgentEventKind.notice, {'text': text});
  factory AgentEvent.replay(AgentReplayPhase phase) =>
      AgentEvent._(AgentEventKind.replay, {'phase': phase.name});
  factory AgentEvent.turn(String stopReason) =>
      AgentEvent._(AgentEventKind.turn, {'stopReason': stopReason});
  factory AgentEvent.runSettings(AgentRunSettings settings) =>
      AgentEvent._(AgentEventKind.settings, settings.toJson(), settings);

  factory AgentEvent.codexPreparation(
    CodexPreparationState state, {
    String? reason,
  }) {
    final bounded = reason == null
        ? null
        : clampUtf8(reason, 512) == reason
        ? reason
        : '${clampUtf8(reason, 509)}…';
    return AgentEvent._(AgentEventKind.preparation, {
      'state': state.name,
      'reason': ?bounded,
    });
  }

  factory AgentEvent.codexHookLines({
    required CodexHookGroup group,
    required List<CodexHookLine> runs,
    required int omitted,
    String? turnId,
    bool saturated = false,
  }) {
    if (runs.length > 16 ||
        omitted < 0 ||
        omitted > 256 ||
        (group == CodexHookGroup.session && turnId != null) ||
        (turnId != null &&
            (turnId.isEmpty || clampJsonString(turnId, 4096) != turnId))) {
      throw const FormatException('invalid Codex hook snapshot');
    }
    return AgentEvent._(AgentEventKind.hookLines, {
      'group': group.name,
      'runs': [for (final run in runs) run.toJson()],
      'omitted': saturated ? '256+' : omitted,
      'turnId': ?turnId,
    });
  }

  factory AgentEvent.fromJson(Json json, {bool allowOmpChildEvents = false}) {
    final name = json['kind'];
    final kind = AgentEventKind.values.where((k) => k.name == name).firstOrNull;
    if (kind == null) throw const FormatException('unknown agent event kind');
    final identities = ['rootThreadId', 'threadId', 'parentThreadId'];
    final ompChild =
        allowOmpChildEvents &&
        json['threadId'] != json['rootThreadId'] &&
        json['rootThreadId'] is String &&
        json['threadId'] is String;
    if (kind == AgentEventKind.child || identities.any(json.containsKey)) {
      for (final key in identities) {
        if (ompChild && key == 'parentThreadId' && !json.containsKey(key)) {
          continue;
        }
        final value = json[key];
        if (value is! String ||
            value.isEmpty ||
            clampJsonString(value, 4096) != value) {
          throw FormatException('invalid agent event $key');
        }
      }
    }
    if (json.containsKey('viewToken')) {
      final token = json['viewToken'];
      if (!ompChild ||
          token is! String ||
          token.isEmpty ||
          token.length > maxAgentChildKeyBytes ||
          jsonStringContentBytes(token) > maxAgentChildKeyBytes) {
        throw const FormatException('invalid OMP child view token');
      }
    }
    if (ompChild &&
        kind == AgentEventKind.child &&
        (json['ordinal'] is! int || (json['ordinal']! as int) <= 0)) {
      throw const FormatException('invalid OMP child ordinal');
    }
    void string(String key, {bool mandatory = true}) {
      if ((!mandatory && !json.containsKey(key)) || json[key] is String) return;
      throw FormatException('invalid agent event $key');
    }

    void objects(String key, {bool mandatory = true}) {
      if (!mandatory && !json.containsKey(key)) return;
      final value = json[key];
      if (value is! List<Object?> || value.any((e) => e is! Json)) {
        throw FormatException('invalid agent event $key');
      }
    }

    if (_textKind(kind) || kind == AgentEventKind.notice) string('text');
    if (kind == AgentEventKind.tool || kind == AgentEventKind.toolUpdate) {
      string('toolCallId');
      for (final key in ['title', 'status', 'toolKind']) {
        string(key, mandatory: false);
      }
      objects('content', mandatory: false);
      objects('locations', mandatory: false);
    }
    if (kind == AgentEventKind.plan) objects('entries');
    if (kind == AgentEventKind.turn) string('stopReason');
    if (kind == AgentEventKind.child) {
      string('threadId');
      string('status');
      string('text');
    }
    if (kind == AgentEventKind.replay &&
        json['phase'] != 'start' &&
        json['phase'] != 'end') {
      throw const FormatException('invalid replay phase');
    }
    for (final key in const [
      'truncated',
      'contentTruncated',
      'locationsTruncated',
    ]) {
      if (json.containsKey(key) && json[key] is! bool) {
        throw FormatException('invalid $key marker');
      }
    }
    if (json.containsKey('omittedItems') &&
        (json['omittedItems'] is! int || (json['omittedItems']! as int) < 0)) {
      throw const FormatException('invalid omittedItems');
    }
    if (kind == AgentEventKind.settings) {
      if (identities.any(json.containsKey)) {
        throw const FormatException('settings event cannot identify a child');
      }
      try {
        return AgentEvent.runSettings(AgentRunSettings.fromJson(json));
      } on RpcException catch (error) {
        throw FormatException(error.message);
      }
    }
    if (kind == AgentEventKind.hookLines ||
        kind == AgentEventKind.preparation) {
      if (identities.any(json.containsKey)) {
        throw const FormatException(
          'Codex session event cannot identify a child',
        );
      }
      if (kind == AgentEventKind.preparation) {
        final state = CodexPreparationState.values
            .where((state) => state.name == json['state'])
            .firstOrNull;
        string('reason', mandatory: false);
        if (state == null) {
          throw const FormatException('invalid Codex preparation state');
        }
        return AgentEvent.codexPreparation(
          state,
          reason: json['reason'] as String?,
        );
      }
      final group = CodexHookGroup.values
          .where((group) => group.name == json['group'])
          .firstOrNull;
      final omitted = json['omitted'];
      final runs = json['runs'];
      string('turnId', mandatory: false);
      if (group == null ||
          (omitted is! int && omitted != '256+') ||
          runs is! List<Object?> ||
          runs.length > 16 ||
          runs.any((run) => run is! Json)) {
        throw const FormatException('invalid Codex hook snapshot');
      }
      try {
        return AgentEvent.codexHookLines(
          group: group,
          runs: [for (final run in runs) CodexHookLine.fromJson(run as Json)],
          omitted: omitted is int ? omitted : 0,
          saturated: omitted == '256+',
          turnId: json['turnId'] as String?,
        );
      } on RpcException catch (error) {
        throw FormatException(error.message);
      }
    }
    final fields = Map<String, Object?>.of(json)..remove('kind');
    if (kind == AgentEventKind.tool || kind == AgentEventKind.toolUpdate) {
      _dropMalformedNormalized(fields);
    } else {
      // Only tool events carry normalized fields.
      _normalizedToolKeys.forEach(fields.remove);
    }
    return AgentEvent._(kind, fields);
  }

  /// A copy with the normalized fields replaced by [fields] (null removes).
  AgentEvent withFields(Map<String, Object?> fields) {
    final next = Map<String, Object?>.of(_fields);
    fields.forEach((key, value) {
      if (value == null) {
        next.remove(key);
      } else {
        next[key] = value;
      }
    });
    return AgentEvent._(kind, next);
  }

  /// Adds attribution for a verified OMP child on a negotiated stream.
  AgentEvent forOmpChild({
    required String rootId,
    required String childKey,
    String? viewToken,
  }) => AgentEvent._(kind, {
    ..._fields,
    'rootThreadId': rootId,
    'threadId': childKey,
    'viewToken': ?viewToken,
  });

  factory AgentEvent.ompChildLifecycle({
    required String rootId,
    required String childKey,
    required int ordinal,
    required String status,
  }) => AgentEvent._(AgentEventKind.child, {
    'rootThreadId': rootId,
    'threadId': childKey,
    'ordinal': ordinal,
    'status': status,
    'text': 'Subagent $ordinal',
  });

  final AgentEventKind kind;
  final Json _fields;
  final AgentRunSettings? settings;
  String? get text => _fields['text'] as String?;
  String? get rootThreadId => _fields['rootThreadId'] as String?;
  String? get threadId => _fields['threadId'] as String?;
  String? get parentThreadId => _fields['parentThreadId'] as String?;
  String? get viewToken => _fields['viewToken'] as String?;
  int? get childOrdinal => _fields['ordinal'] as int?;
  bool get isChild => threadId != null && rootThreadId != threadId;
  String? get toolCallId => _fields['toolCallId'] as String?;
  String? get title => _fields['title'] as String?;
  String? get status => _fields['status'] as String?;
  String? get toolKind => _fields['toolKind'] as String?;
  String? get stopReason => _fields['stopReason'] as String?;
  AgentReplayPhase? get phase => kind == AgentEventKind.replay
      ? AgentReplayPhase.values.byName(_fields['phase']! as String)
      : null;
  List<Json> get content =>
      (_fields['content'] as List<Object?>? ?? const []).cast<Json>();
  List<Json> get locations =>
      (_fields['locations'] as List<Object?>? ?? const []).cast<Json>();
  List<Json> get entries =>
      (_fields['entries'] as List<Object?>? ?? const []).cast<Json>();
  bool get truncated => _fields['truncated'] == true;
  AgentToolCategory? get category =>
      _enumValue(AgentToolCategory.values, _fields['category']);
  String? get verb => _fields['verb'] as String?;
  String? get subject => _fields['subject'] as String?;
  AgentToolState? get state =>
      _enumValue(AgentToolState.values, _fields['state']);
  int? get exitCode => _fields['exitCode'] as int?;
  int? get linesAdded => _fields['linesAdded'] as int?;
  int? get linesRemoved => _fields['linesRemoved'] as int?;
  AgentDiffFormat? get diffFormat =>
      _enumValue(AgentDiffFormat.values, _fields['diffFormat']);
  List<AgentToolInput>? get input => switch (_fields['input']) {
    final List<Object?> list => [
      for (final e in list.cast<Json>())
        AgentToolInput(e['name']! as String, e['value']! as String),
    ],
    _ => null,
  };
  bool get inputClipped => _fields['inputClipped'] == true;

  /// The name of the input entry the subject came from (design D13). It comes
  /// only with [input], and an update with input replaces it.
  String? get subjectInput => _fields['subjectInput'] as String?;
  int get omittedItems => _fields['omittedItems'] as int? ?? 0;
  Json toJson() => {'kind': kind.name, ..._fields};
}

T? _enumValue<T extends Enum>(List<T> values, Object? name) =>
    values.where((v) => v.name == name).firstOrNull;

/// Drops normalized fields of a wrong type or an unknown value. With
/// [bounded], a string over its byte bound counts as malformed too: the
/// desktop decoder passes it, while host-built events are bounded later by
/// [boundAgentToolEvent].
void _dropMalformedNormalized(
  Map<String, Object?> fields, {
  bool bounded = false,
}) {
  bool string(Object? v, int bound) =>
      v is String && (!bounded || jsonStringContentBytes(v) <= bound);
  final valid = <String, bool Function(Object?)>{
    'category': (v) => _enumValue(AgentToolCategory.values, v) != null,
    'state': (v) => _enumValue(AgentToolState.values, v) != null,
    'diffFormat': (v) => _enumValue(AgentDiffFormat.values, v) != null,
    'verb': (v) => string(v, maxAgentToolVerbBytes),
    'subject': (v) => string(v, maxAgentToolSubjectBytes),
    'exitCode': (v) => v is int,
    'linesAdded': (v) => v is int && v >= 0,
    'linesRemoved': (v) => v is int && v >= 0,
    'inputClipped': (v) => v is bool,
    'subjectInput': (v) => v is String && agentSubjectInputNames.contains(v),
    'input': (v) =>
        v is List<Object?> &&
        v.every(
          (e) =>
              e is Json &&
              string(e['name'], maxAgentToolInputNameBytes) &&
              string(e['value'], maxAgentToolInputValueBytes),
        ) &&
        (!bounded || _inputListBytes(v) <= maxAgentToolInputBytes),
  };
  valid.forEach((key, ok) {
    if (fields.containsKey(key) && !ok(fields[key])) fields.remove(key);
  });
  // The clipped mark describes the input it comes with: without valid input
  // it says nothing, and must not change the mark of input already shown.
  if (!fields.containsKey('input')) {
    fields
      ..remove('inputClipped')
      ..remove('subjectInput');
  }
}

/// The encoded size of an input list as [boundAgentToolEvent] measures it:
/// each entry's name and value, with brackets and commas.
int _inputListBytes(List<Object?> input) {
  var bytes = 2; // []
  for (final (i, e) in input.indexed) {
    final entry = e! as Json;
    bytes +=
        utf8
            .encode(
              jsonEncode({'name': entry['name'], 'value': entry['value']}),
            )
            .length +
        (i == 0 ? 0 : 1);
  }
  return bytes;
}

/// Applies the bounds of a tool event's fixed part (D3) to an event whose
/// presentation strings are already redacted: title, `status` and `toolKind`,
/// each location path and all locations together, `subject`, `verb` and
/// `input`. Input is cut by clamping long values, then dropping entries with
/// long names, then dropping entries from the end; any cut sets
/// `inputClipped`. Returns null when the identity is over its bound: an
/// identity is never cut. Thread attributions are already bounded by
/// [AgentEvent.fromJson]. With these bounds the non-content part stays within
/// [maxAgentToolFixedBytes], so content always has room in the event.
AgentEvent? boundAgentToolEvent(AgentEvent event) {
  final json = event.toJson();
  final id = json['toolCallId'];
  if (id is! String || jsonStringContentBytes(id) > maxAgentToolIdentityBytes) {
    return null;
  }
  void clamp(String key, int bound) {
    if (json[key] case final String value) {
      json[key] = clampJsonString(value, bound);
    }
  }

  clamp('title', maxAgentToolTitleBytes);
  clamp('status', maxAgentToolStatusBytes);
  clamp('toolKind', maxAgentToolStatusBytes);
  clamp('subject', maxAgentToolSubjectBytes);
  clamp('verb', maxAgentToolVerbBytes);
  if (json['locations'] case final List<Object?> locations) {
    final kept = <Json>[];
    var bytes = 2; // []
    var truncated = locations.length > maxAgentLocations;
    for (final location in locations.take(maxAgentLocations)) {
      final item = Map<String, Object?>.of(location! as Json);
      if (item['path'] case final String path) {
        final clamped = clampJsonString(path, maxAgentLocationPathBytes);
        // A shortened path is a lost location too, not a complete one.
        truncated |= clamped.length != path.length;
        item['path'] = clamped;
      }
      final size =
          utf8.encode(jsonEncode(item)).length + (kept.isEmpty ? 0 : 1);
      if (bytes + size > maxAgentLocationsBytes) {
        truncated = true;
        break;
      }
      bytes += size;
      kept.add(item);
    }
    json['locations'] = kept;
    if (truncated) {
      json['locationsTruncated'] = true;
      json['truncated'] = true;
    }
  }
  if (json['input'] case final List<Object?> input) {
    var clipped = json['inputClipped'] == true;
    final entries = <Json>[];
    for (final raw in input.cast<Json>()) {
      final name = raw['name']! as String;
      var value = raw['value']! as String;
      final clamped = clampJsonString(value, maxAgentToolInputValueBytes);
      if (clamped.length != value.length) {
        clipped = true;
        value = clamped;
      }
      entries.add({'name': name, 'value': value});
    }
    final named = <Json>[];
    for (final entry in entries) {
      if (jsonStringContentBytes(entry['name']! as String) >
          maxAgentToolInputNameBytes) {
        clipped = true;
      } else {
        named.add(entry);
      }
    }
    final kept = <Json>[];
    var bytes = 2; // []
    for (final entry in named) {
      final size =
          utf8.encode(jsonEncode(entry)).length + (kept.isEmpty ? 0 : 1);
      if (bytes + size > maxAgentToolInputBytes) {
        clipped = true;
        break;
      }
      bytes += size;
      kept.add(entry);
    }
    json['input'] = kept;
    if (clipped) {
      json['inputClipped'] = true;
    } else {
      json.remove('inputClipped');
    }
  }
  return AgentEvent.fromJson(json, allowOmpChildEvents: true);
}

bool _textKind(AgentEventKind kind) =>
    kind == AgentEventKind.user ||
    kind == AgentEventKind.agentText ||
    kind == AgentEventKind.thought;

int _rawRuneBytes(int rune) => rune < 0x80
    ? 1
    : rune < 0x800
    ? 2
    : rune < 0x10000
    ? 3
    : 4;
int _jsonRuneBytes(int rune) {
  if (rune == 34 ||
      rune == 92 ||
      rune == 8 ||
      rune == 9 ||
      rune == 10 ||
      rune == 12 ||
      rune == 13) {
    return 2;
  }
  if (rune < 32 || (rune >= 0xd800 && rune <= 0xdfff)) return 6;
  return _rawRuneBytes(rune);
}

Uint8List _line(Json json) => utf8.encoder.convert('${jsonEncode(json)}\n');
final Json _tooLarge = {
  'kind': 'notice',
  'text': 'An event was too large to show.',
  'truncated': true,
};

/// Host normalization and NDJSON encoding. Bounds exclude the LF delimiter.
/// Text splits without loss below the 1 MiB source cap. Tool/plan items retain
/// their order; shortened items and omissions are visible. Oversized metadata
/// becomes a notice, never a session failure. Work is linear in source size:
/// items are bounded/encoded once and totals are accumulated before one final
/// event serialization.
///
/// With [markCutItems], each tool content item the bound cuts also carries
/// `truncated: true`. Only a desktop that negotiated
/// [Capability.agentTranscriptV1] reads it; without it the encoding is the
/// one older desktops know, byte for byte.
Iterable<Uint8List> encodeAgentEvent(
  AgentEvent event, {
  bool markCutItems = false,
}) sync* {
  if (_textKind(event.kind)) {
    final metadata = event.toJson()..remove('text');
    final source = event.text!;
    final text = clampUtf8(source, maxAgentTextChunkBytes);
    final truncated = event.truncated || text.length != source.length;
    final overhead = utf8
        .encode(jsonEncode({...metadata, 'text': '', 'truncated': true}))
        .length;
    final budget = maxAgentTextEventBytes - overhead;
    var start = 0;
    var end = 0;
    var size = 0;
    for (final rune in text.runes) {
      final cost = _jsonRuneBytes(rune);
      if (size + cost > budget) {
        yield _line({...metadata, 'text': text.substring(start, end)});
        start = end;
        size = 0;
      }
      size += cost;
      end += rune > 0xffff ? 2 : 1;
    }
    yield _line({
      ...metadata,
      'text': text.substring(start, end),
      if (truncated) 'truncated': true,
    });
    return;
  }
  var json = event.toJson();
  if (event.kind == AgentEventKind.tool ||
      event.kind == AgentEventKind.toolUpdate ||
      event.kind == AgentEventKind.plan) {
    final plan = event.kind == AgentEventKind.plan;
    final key = plan ? 'entries' : 'content';
    final input = plan ? event.entries : event.content;
    var truncated = plan ? event.truncated : json['contentTruncated'] == true;
    var locationsTruncated = !plan && json['locationsTruncated'] == true;
    if (!plan && json.containsKey('locations')) {
      if (event.locations.length > maxAgentLocations) {
        json['locations'] = event.locations.take(maxAgentLocations).toList();
        locationsTruncated = true;
      }
    }
    final hasItems = plan || json.containsKey(key);
    final base = {...json, if (hasItems) key: <Json>[]}
      ..remove('truncated')
      ..remove('contentTruncated')
      ..remove('locationsTruncated')
      ..remove('omittedItems');
    final baseBytes = utf8.encode(jsonEncode(base)).length;
    final candidates = <Json>[];
    final prefixBytes = <int>[0];
    final prefixTruncated = <bool>[truncated];
    final count = plan && input.length > maxAgentPlanEntries
        ? maxAgentPlanEntries
        : input.length;
    for (var i = 0; i < count; i++) {
      final bounded = _boundItem(
        input[i],
        plan ? maxAgentPlanEntryBytes : maxAgentToolItemBytes,
        mark: markCutItems && !plan,
      );
      if (bounded == null) break;
      final itemBytes = utf8.encode(jsonEncode(bounded)).length;
      candidates.add(bounded);
      prefixBytes.add(prefixBytes.last + itemBytes + (i == 0 ? 0 : 1));
      prefixTruncated.add(
        prefixTruncated.last || !identical(bounded, input[i]),
      );
      // Once even the marker-free prefix exceeds the cap, later items cannot
      // make it fit. Keep this one candidate for exact prefix selection below.
      if (baseBytes + prefixBytes.last > maxAgentEventBytes) break;
    }
    int omittedAt(int n) => input.length - n + event.omittedItems;
    int sizeAt(int n) {
      final omitted = omittedAt(n);
      final contentTruncated = prefixTruncated[n] || omitted > 0;
      return baseBytes +
          prefixBytes[n] +
          (contentTruncated || locationsTruncated
              ? ',"truncated":true'.length
              : 0) +
          (!plan && contentTruncated ? ',"contentTruncated":true'.length : 0) +
          (locationsTruncated ? ',"locationsTruncated":true'.length : 0) +
          (omitted > 0 ? ',"omittedItems":$omitted'.length : 0);
    }

    var selected = 0;
    // In particular, don't reserve loss markers when the complete event fits
    // exactly: doing so would introduce loss below the stated bound.
    if (candidates.length == input.length &&
        sizeAt(candidates.length) <= maxAgentEventBytes) {
      selected = candidates.length;
    } else {
      for (var n = 1; n <= candidates.length; n++) {
        if (sizeAt(n) > maxAgentEventBytes) break;
        selected = n;
      }
    }
    final omitted = omittedAt(selected);
    truncated = prefixTruncated[selected] || omitted > 0;
    json = {
      ...base,
      if (hasItems)
        key: selected == candidates.length
            ? candidates
            : candidates.sublist(0, selected),
      if (truncated || locationsTruncated) 'truncated': true,
      if (!plan && truncated) 'contentTruncated': true,
      if (locationsTruncated) 'locationsTruncated': true,
      if (omitted > 0) 'omittedItems': omitted,
    };
  }
  final line = _line(json);
  yield line.length - 1 <= maxAgentEventBytes ? line : _line(_tooLarge);
}

/// Truncate string values without changing keys, arrays or scalar metadata.
/// With [mark], the cut item also says `truncated: true`, so a reader can tell
/// it from the event's intact items. Structural metadata that alone exceeds the budget
/// cannot be represented; the caller omits this item and everything after it.
/// A full event's metadata is handled separately by the notice fallback.
Json? _boundItem(Json whole, int limit, {bool mark = false}) {
  final original = utf8.encode(jsonEncode(whole));
  if (original.length <= limit) return whole;
  final item = mark ? {...whole, 'truncated': true} : whole;
  // Retain discriminators and statuses even when earlier text is enormous;
  // otherwise a plan/tool item's meaning would depend on JSON key order. A
  // terminal id is an identity the host maps whole (D10): an item it does
  // not fit in is omitted, never cut.
  bool metadata(String? key) =>
      key == 'type' ||
      key == 'terminalId' ||
      key == 'status' ||
      key == 'priority' ||
      key == 'mimeType';
  Object? skeleton(Object? value, [String? key]) {
    if (value is String) return metadata(key) ? value : '';
    if (value is Json) {
      return {for (final e in value.entries) e.key: skeleton(e.value, e.key)};
    }
    if (value is List<Object?>) return [for (final e in value) skeleton(e)];
    return value;
  }

  final empty = skeleton(item) as Json;
  var remaining = limit - utf8.encode(jsonEncode(empty)).length;
  if (remaining < 0) return null;
  Object? fill(Object? value, [String? key]) {
    if (value is String) {
      if (metadata(key)) return value;
      final text = clampJsonString(value, remaining);
      // Only the bounded prefix is serialized, never the entire source again.
      remaining -= utf8.encode(jsonEncode(text)).length - 2;
      return text;
    }
    if (value is Json) {
      return {for (final e in value.entries) e.key: fill(e.value, e.key)};
    }
    if (value is List<Object?>) return [for (final e in value) fill(e)];
    return value;
  }

  return fill(item) as Json;
}

/// Desktop incremental NDJSON decoder. Input may contain partial UTF-8 or
/// multiple lines. No unbounded append: one fixed 256 KiB event buffer is
/// retained, with the caller's current 64 KiB channel frame as the only extra
/// live input. Oversize/malformed input and EOF mid-line throw FormatException;
/// the controller must fail/close the affected session, not the connection.
class AgentEventDecoder {
  AgentEventDecoder({this.allowOmpChildEvents = false});

  final bool allowOmpChildEvents;
  final Uint8List _buffer = Uint8List(maxAgentEventBytes);
  int _length = 0;
  bool _closed = false;
  int get bufferedBytes => _length;

  List<AgentEvent> add(List<int> bytes) {
    if (_closed) throw StateError('agent event decoder is closed');
    final result = <AgentEvent>[];
    for (final byte in bytes) {
      if (byte == 10) {
        final decoded = jsonDecode(
          utf8.decode(Uint8List.sublistView(_buffer, 0, _length)),
        );
        if (decoded is! Json) {
          throw const FormatException('agent event must be an object');
        }
        final event = AgentEvent.fromJson(
          decoded,
          allowOmpChildEvents: allowOmpChildEvents,
        );
        _validateBounds(event, _length);
        result.add(_boundedNormalized(event));
        _length = 0;
      } else {
        if (_length == maxAgentEventBytes) {
          throw const FormatException('agent event too large');
        }
        if (byte < 0 || byte > 255) {
          throw const FormatException('invalid event byte');
        }
        _buffer[_length++] = byte;
      }
    }
    return result;
  }

  void close() {
    _closed = true;
    if (_length != 0) throw const FormatException('incomplete agent event');
  }
}

AgentEvent _boundedNormalized(AgentEvent event) {
  if (event.kind != AgentEventKind.tool &&
      event.kind != AgentEventKind.toolUpdate) {
    return event;
  }
  final fields = event.toJson();
  _dropMalformedNormalized(fields, bounded: true);
  return AgentEvent._(event.kind, fields..remove('kind'));
}

void _validateBounds(AgentEvent event, int bytes) {
  void require(bool valid) {
    if (!valid) {
      throw const FormatException('agent event exceeds normalized bounds');
    }
  }

  if (_textKind(event.kind)) require(bytes <= maxAgentTextEventBytes);
  if (event.kind == AgentEventKind.tool ||
      event.kind == AgentEventKind.toolUpdate) {
    require(event.locations.length <= maxAgentLocations);
    for (final item in event.content) {
      require(utf8.encode(jsonEncode(item)).length <= maxAgentToolItemBytes);
    }
  }
  if (event.kind == AgentEventKind.plan) {
    require(event.entries.length <= maxAgentPlanEntries);
    for (final item in event.entries) {
      require(utf8.encode(jsonEncode(item)).length <= maxAgentPlanEntryBytes);
    }
  }
}
