import 'dart:convert';
import 'dart:typed_data';

import 'package:host_protocol/host_protocol.dart';

/// Shared transcript terms for tool events (agent-transcript-structure D1).
///
/// Each runtime has one pure mapping function from its native tool shape to
/// the normalized fields of [AgentEvent]: [acpToolFields], [codexItemFields]
/// and [ompToolFields]. A function emits a category, verb or subject only when
/// the native update states its source; the default category other applies
/// only to a call's first event. Adapters call them only when the desktop
/// negotiated [Capability.agentTranscriptV1], then pass the event through
/// [finishToolEvent], which redacts and bounds it.

/// OMP's marker for a value it elided to fit its RPC frame.
final ompElision = RegExp(r'…\[\d+ (?:chars|items) elided for RPC frame\]');

/// At most this many top-level input entries are inspected per event.
const maxInspectedInputEntries = 256;

/// Work bounds of the mapping, as a multiple of each display bound.
///
/// The mapping cuts a native value, subject or verb to these looser bounds
/// only to keep its work bounded. Display bounds apply to redacted text
/// (C6), so a run secret replaced by its short marker does not cost display
/// space.
const _workFactor = 4;
const _inputValueWorkBytes = maxAgentToolInputValueBytes * _workFactor;

String _unchanged(String text) => text;

/// The named entries of a tool's display input, before redaction and display
/// bounds.
class ToolInputConversion {
  const ToolInputConversion(this.entries, {required this.clipped});
  final List<AgentToolInput> entries;
  final bool clipped;

  /// The `input` and `inputClipped` fields this conversion sets.
  Map<String, Object?> get fields => {
    'input': [for (final e in entries) e.toJson()],
    'inputClipped': clipped ? true : null,
  };
}

/// Converts native tool input with bounded work. An object becomes one entry
/// per top-level key in native order, any other value one entry named
/// `input`. Strings are kept as text, other values as a bounded prefix of
/// their JSON text, which is not promised to be complete JSON. At most
/// [maxInspectedInputEntries] entries are inspected.
///
/// Each entry's name is [redact]ed first, and an entry whose redacted name is
/// over its bound is dropped before its value is built. An entry that does
/// not fit the input bound even with an empty value ends the input: its value
/// is not built and no later entry is read. Otherwise its value is built to
/// its work bound, redacted, then clamped to the value bound, and the entry
/// is charged against the input bound; if it does not fit, it ends the input
/// the same way. So the cut order is the protocol's (long values, long names,
/// then from the end) and applies to redacted text (C6). [elision] marks a
/// name or value the runtime itself already cut. Any loss sets `clipped`.
/// [redactMappedFields] still redacts the result with the secrets current at
/// send time.
ToolInputConversion convertToolInput(
  Object? native, {
  RegExp? elision,
  String Function(String) redact = _unchanged,
}) {
  final entries = <AgentToolInput>[];
  var clipped = false;
  var bytes = 2; // []
  int size(AgentToolInput entry) =>
      utf8.encode(jsonEncode(entry.toJson())).length +
      (entries.isEmpty ? 0 : 1);
  // Returns false once the input is full: the entry and every later one are
  // dropped from the end, and none of their values is built.
  bool add(String rawName, Object? value) {
    final name = redact(rawName);
    if (jsonStringContentBytes(name) > maxAgentToolInputNameBytes) {
      clipped = true;
      return true;
    }
    if (bytes + size(AgentToolInput(name, '')) > maxAgentToolInputBytes) {
      clipped = true;
      return false;
    }
    final (built, cut) = _displayValue(value, elision);
    final redacted = redact(built);
    final text = clampJsonString(redacted, maxAgentToolInputValueBytes);
    // The runtime may have cut a key as well as a value.
    clipped |=
        cut ||
        text.length != redacted.length ||
        (elision?.hasMatch(rawName) ?? false);
    final entry = AgentToolInput(name, text);
    final entrySize = size(entry);
    if (bytes + entrySize > maxAgentToolInputBytes) {
      clipped = true;
      return false;
    }
    bytes += entrySize;
    entries.add(entry);
    return true;
  }

  if (native is Map) {
    final iterator = native.entries.iterator;
    for (var inspected = 0; ; inspected++) {
      if (inspected == maxInspectedInputEntries) {
        // Entries past the limit are not inspected: they are lost.
        clipped |= native.length > inspected;
        break;
      }
      if (!iterator.moveNext()) break;
      final entry = iterator.current;
      final key = entry.key;
      if (key is! String) {
        clipped = true;
        continue;
      }
      if (!add(key, entry.value)) break;
    }
  } else {
    add('input', native);
  }
  return ToolInputConversion(entries, clipped: clipped);
}

/// A display string for one value: a string as text, anything else as a
/// prefix of its JSON text, both within the value work bound.
(String, bool) _displayValue(Object? value, RegExp? elision) {
  const bound = _inputValueWorkBytes;
  if (value is String) {
    final text = clampJsonString(value, bound);
    return (
      text,
      text.length != value.length || (elision?.hasMatch(value) ?? false),
    );
  }
  final sink = _JsonPrefix(bound);
  var cut = false;
  try {
    _encoder.startChunkedConversion(sink)
      ..add(value)
      ..close();
  } on _PrefixFull {
    cut = true;
  } on StackOverflowError {
    // Too deeply nested for the stringifier: keep what was written.
    cut = true;
  } on JsonUnsupportedObjectError {
    cut = true;
  }
  var text = utf8.decode(sink.bytes.takeBytes(), allowMalformed: true);
  if (cut && text.endsWith('\uFFFD')) {
    text = text.substring(0, text.length - 1);
  }
  final clamped = clampJsonString(text, bound);
  return (
    clamped,
    cut ||
        clamped.length != text.length ||
        (elision?.hasMatch(clamped) ?? false),
  );
}

final _encoder = JsonUtf8Encoder(null, null, 512);

final class _PrefixFull implements Exception {
  const _PrefixFull();
}

/// Throws from the chunked stringifier at the first byte past the bound, so
/// a large value is never serialized whole.
final class _JsonPrefix implements Sink<List<int>> {
  _JsonPrefix(this.limit);
  final int limit;
  final bytes = BytesBuilder();

  @override
  void add(List<int> data) {
    final remaining = limit - bytes.length;
    if (data.length <= remaining) {
      bytes.add(data);
    } else {
      if (remaining > 0) bytes.add(data.sublist(0, remaining));
      throw const _PrefixFull();
    }
  }

  @override
  void close() {}
}

String? _subjectText(Object? value, {RegExp? elision}) {
  if (value is! String || value.isEmpty) return null;
  if (elision != null && elision.hasMatch(value)) return null;
  return clampJsonString(value, maxAgentToolSubjectBytes * _workFactor);
}

String _verbText(String value) =>
    clampJsonString(value, maxAgentToolVerbBytes * _workFactor);

const _acpCategories = {
  'read': AgentToolCategory.read,
  'edit': AgentToolCategory.edit,
  'delete': AgentToolCategory.edit,
  'move': AgentToolCategory.edit,
  'search': AgentToolCategory.search,
  'execute': AgentToolCategory.run,
  'fetch': AgentToolCategory.fetch,
};

const _acpStates = {
  'pending': AgentToolState.running,
  'in_progress': AgentToolState.running,
  'completed': AgentToolState.succeeded,
  'failed': AgentToolState.failed,
};

/// Normalized fields of an ACP `tool_call` or `tool_call_update`. [first] is
/// whether this is the call's first event (whichever update kind, the first
/// one sent for its id), where category other is the default. [other] is
/// whether an earlier event of the call set category other: its title is
/// then the verb's source, so an update with a title and no kind sends the
/// verb again. The subject is the first location's path; input comes from
/// `rawInput` when the update carries one. [redact] is the route's run-secret
/// redaction, which the input conversion applies before its bounds. [native]
/// is the update before redaction, whose diff texts the counts read.
Map<String, Object?> acpToolFields(
  Json update, {
  required bool first,
  bool other = false,
  String Function(String) redact = _unchanged,
  Json? native,
}) {
  final kind = update['kind'];
  // Counts read the native diff texts: the content sent may be redacted.
  final counted = native?['content'] is List
      ? native!['content'] as List
      : update['content'];
  final title = update['title'];
  final category = kind is String
      ? _acpCategories[kind] ?? AgentToolCategory.other
      : first
      ? AgentToolCategory.other
      : null;
  final locations = update['locations'];
  final firstPath = locations is List && locations.isNotEmpty
      ? switch (locations.first) {
          {'path': final Object? path} => path,
          _ => null,
        }
      : null;
  final content = update['content'];
  return {
    'category': ?category?.name,
    if ((category ?? (other ? AgentToolCategory.other : null)) ==
            AgentToolCategory.other &&
        title is String)
      'verb': _verbText(title),
    'subject': ?_subjectText(firstPath),
    'state': ?_acpStates[update['status']]?.name,
    if (update.containsKey('rawInput'))
      ...convertToolInput(update['rawInput'], redact: redact).fields,
    if (content is List && counted is List)
      ...diffFields(counted.whereType<Json>()),
  };
}

/// The output note of a Codex dynamic tool call that returned an image.
const codexImageOutputNote = 'Image output is not shown.';

const _codexStates = {
  'inProgress': AgentToolState.running,
  'completed': AgentToolState.succeeded,
  'failed': AgentToolState.failed,
  'declined': AgentToolState.declined,
};

/// The normalized state of a Codex native status, or null for a status the
/// host does not map.
AgentToolState? codexState(Object? status) => _codexStates[status];

/// Normalized fields of a Codex item that is a tool call.
///
/// A Codex item type becomes a tool line only when the app-server schema
/// says it is a call: `commandExecution`, `fileChange`, `mcpToolCall` and
/// `dynamicToolCall`. An unknown type is never treated as a call because it
/// is unknown (C5); it stays hidden until it is added here. Returns null for
/// any other type. A command's input is its `command` and `cwd`; an MCP or
/// dynamic call's is its `arguments`. [redact] is the route's run-secret
/// redaction, which the input conversion applies before its bounds.
Map<String, Object?>? codexItemFields(
  String type,
  Json item, {
  String Function(String) redact = _unchanged,
}) {
  var state = codexState(item['status']);
  switch (type) {
    case 'commandExecution':
      final exitCode = item['exitCode'];
      if (exitCode is int && exitCode != 0) state = AgentToolState.failed;
      final subject = _subjectText(item['command']);
      return {
        'category': AgentToolCategory.run.name,
        'subject': ?subject,
        // The subject is the command entry, so the open card can leave it
        // out (D13).
        if (subject != null) 'subjectInput': 'command',
        'state': ?state?.name,
        'exitCode': ?(exitCode is int ? exitCode : null),
        // The header cuts a long command to one line; the open card shows
        // it whole from the input, with the folder it runs in.
        ...convertToolInput({
          if (item['command'] case final String command) 'command': command,
          if (item['cwd'] case final String cwd) 'cwd': cwd,
        }, redact: redact).fields,
      };
    case 'fileChange':
      final changes = item['changes'];
      final list = changes is List
          ? changes.whereType<Json>().toList()
          : <Json>[];
      final adds = list.every((c) => _changeKind(c) == 'add');
      return {
        'category':
            (list.isNotEmpty && adds
                    ? AgentToolCategory.write
                    : AgentToolCategory.edit)
                .name,
        'subject': ?_subjectText(list.firstOrNull?['path']),
        'state': ?state?.name,
        ..._codexDiffFields(list),
      };
    case 'mcpToolCall':
      final server = item['server'], tool = item['tool'];
      return {
        'category': AgentToolCategory.mcp.name,
        if (server is String && tool is String)
          'verb': _verbText('$server.$tool'),
        'state': ?state?.name,
        if (item.containsKey('arguments'))
          ...convertToolInput(item['arguments'], redact: redact).fields,
      };
    case 'dynamicToolCall':
      final tool = item['tool'];
      return {
        'category': AgentToolCategory.other.name,
        if (tool is String && tool.isNotEmpty) 'verb': _verbText(tool),
        'state': ?state?.name,
        if (item.containsKey('arguments'))
          ...convertToolInput(item['arguments'], redact: redact).fields,
      };
  }
  return null;
}

Object? _changeKind(Json change) => switch (change['kind']) {
  {'type': final Object? type} => type,
  _ => null,
};

/// Codex file changes (A7): `update` diffs are unified, `add` text is a new
/// file, `delete` gets no counts. The format is unified only when every
/// change with diff text is an update, so a new or deleted file's own text
/// is never read as a patch.
Map<String, Object?> _codexDiffFields(List<Json> changes) {
  var added = 0, removed = 0;
  var counted = false, unified = true;
  for (final change in changes) {
    final diff = change['diff'];
    if (diff is! String) continue;
    switch (_changeKind(change)) {
      case 'update':
        final counts = unifiedDiffCounts(diff);
        added += counts.added;
        removed += counts.removed;
        counted = true;
      case 'add':
        added += lineCount(diff);
        counted = true;
        unified = false;
      default:
        unified = false;
    }
  }
  // Deletions alone get no counts, yet are still texts.
  if (!counted) {
    return unified ? const {} : {'diffFormat': AgentDiffFormat.texts.name};
  }
  return {
    'linesAdded': added,
    'linesRemoved': removed,
    'diffFormat':
        (unified ? AgentDiffFormat.unified : AgentDiffFormat.texts).name,
  };
}

/// Diff counts of ACP content items, which hold old and new texts: lines
/// outside the common leading and trailing lines count; new text without old
/// text counts as a new file; a diff without new text gets no counts. Counts
/// describe the whole native diff, before any content is cut. Empty when no
/// item has counts.
Map<String, Object?> diffFields(Iterable<Json> content) {
  var added = 0, removed = 0;
  var counted = false;
  for (final item in content) {
    if (item['type'] != 'diff') continue;
    final counts = textDiffCounts(item['oldText'], item['newText']);
    if (counts == null) continue;
    added += counts.added;
    removed += counts.removed;
    counted = true;
  }
  if (!counted) return const {};
  return {
    'linesAdded': added,
    'linesRemoved': removed,
    'diffFormat': AgentDiffFormat.texts.name,
  };
}

/// Lines of [text], as the desktop splits them for previews and colouring:
/// only LF breaks a line, a CR right before an LF is part of the break
/// (CRLF counts as one break), any other CR is text, and a final line
/// without a newline counts once.
///
/// Lines are spans of [text], read forwards or backwards, so counting a
/// native diff builds no line strings or lists whatever its size.
final class _Lines {
  _Lines(this.text) : _end = text.length;

  final String text;
  int _next = 0, _end;

  /// The start and end of the next line from the front, or null.
  (int, int)? forward() {
    if (_next >= _end) return null;
    final start = _next;
    final nl = text.indexOf('\n', start);
    if (nl < 0 || nl >= _end) {
      _next = _end;
      return (start, _end);
    }
    _next = nl + 1;
    return (start, _stripCr(start, nl));
  }

  /// The start and end of the next line from the back, or null.
  (int, int)? backward() {
    if (_end <= _next) return null;
    final last = _end - 1;
    if (text.codeUnitAt(last) == 0x0A) {
      // A terminated line: it starts after the LF before its own.
      final start = last == _next ? _next : _after(last - 1);
      _end = start;
      return (start, _stripCr(start, last));
    }
    // The unterminated final line keeps a CR it ends with.
    final start = _after(last);
    final end = _end;
    _end = start;
    return (start, end);
  }

  int _after(int from) {
    final nl = text.lastIndexOf('\n', from);
    return nl < _next ? _next : nl + 1;
  }

  int _stripCr(int start, int lf) =>
      lf > start && text.codeUnitAt(lf - 1) == 0x0D ? lf - 1 : lf;

  /// Whether the line at [start] begins with [prefix].
  bool startsWith(int start, int end, String prefix) =>
      end - start >= prefix.length && text.startsWith(prefix, start);
}

/// Whether two spans hold the same text.
bool _sameLine(String a, (int, int) x, String b, (int, int) y) {
  final (aStart, aEnd) = x;
  final (bStart, bEnd) = y;
  if (aEnd - aStart != bEnd - bStart) return false;
  for (var i = 0; i < aEnd - aStart; i++) {
    if (a.codeUnitAt(aStart + i) != b.codeUnitAt(bStart + i)) return false;
  }
  return true;
}

/// The text of a call's reported text items, in order. An item that ends
/// its last line is followed directly; one that does not is ended with an
/// LF, so each item starts a line and no blank line is invented between
/// items.
String joinTextItems(Iterable<String> items) {
  final out = StringBuffer();
  var ended = true;
  for (final item in items) {
    if (item.isEmpty) continue;
    if (!ended) out.write('\n');
    out.write(item);
    ended = item.endsWith('\n');
  }
  return out.toString();
}

/// The number of lines in [text], as [_Lines] reads them.
int lineCount(String text) {
  final lines = _Lines(text);
  var n = 0;
  while (lines.forward() != null) {
    n++;
  }
  return n;
}

/// Added and removed lines between two texts, or null without new text.
({int added, int removed})? textDiffCounts(Object? oldText, Object? newText) {
  if (newText is! String) return null;
  final nextCount = lineCount(newText);
  if (oldText is! String) return (added: nextCount, removed: 0);
  final oldCount = lineCount(oldText);
  final shorter = oldCount < nextCount ? oldCount : nextCount;
  var head = 0;
  final oldFront = _Lines(oldText), nextFront = _Lines(newText);
  while (head < shorter &&
      _sameLine(oldText, oldFront.forward()!, newText, nextFront.forward()!)) {
    head++;
  }
  var tail = 0;
  final oldBack = _Lines(oldText), nextBack = _Lines(newText);
  while (tail < shorter - head &&
      _sameLine(oldText, oldBack.backward()!, newText, nextBack.backward()!)) {
    tail++;
  }
  return (added: nextCount - head - tail, removed: oldCount - head - tail);
}

/// Added and removed lines of a unified diff. With hunk headers, only the
/// lines each `@@ -a,b +c,d @@` header counts are hunk lines, so a changed
/// line starting with `+++` or `---` counts and the next file's headers do
/// not; a header it cannot read, or with a count over 2^30, starts no hunk.
/// Without any hunk header, `+++ ` and `--- ` lines are taken as headers.
/// The diff is read line by line in place, twice at most.
({int added, int removed}) unifiedDiffCounts(String diff) {
  var added = 0, removed = 0;
  var hunks = false;
  for (final lines = _Lines(diff); !hunks;) {
    final line = lines.forward();
    if (line == null) break;
    hunks = lines.startsWith(line.$1, line.$2, '@@');
  }
  final lines = _Lines(diff);
  if (!hunks) {
    for (var line = lines.forward(); line != null; line = lines.forward()) {
      final (start, end) = line;
      if (lines.startsWith(start, end, '+++ ') ||
          lines.startsWith(start, end, '--- ')) {
        continue;
      }
      if (lines.startsWith(start, end, '+')) added++;
      if (lines.startsWith(start, end, '-')) removed++;
    }
    return (added: added, removed: removed);
  }
  var old = 0, next = 0;
  for (var line = lines.forward(); line != null; line = lines.forward()) {
    final (start, end) = line;
    if (old > 0 || next > 0) {
      if (lines.startsWith(start, end, '+')) {
        added++;
        next--;
      } else if (lines.startsWith(start, end, '-')) {
        removed++;
        old--;
      } else if (!lines.startsWith(start, end, r'\')) {
        old--;
        next--;
      }
      continue;
    }
    // The header pattern matches no line break, so it stays in this line.
    if (_hunkHeader.matchAsPrefix(diff, start) case final m?
        when m.end <= end) {
      final counts = [m[2], m[4]].map((c) => c == null ? 1 : int.tryParse(c));
      if (counts.every((c) => c != null && c <= _maxHunkLines)) {
        (old, next) = (counts.first!, counts.last!);
      }
    }
  }
  return (added: added, removed: removed);
}

final _hunkHeader = RegExp(r'@@ -(\d+)(?:,(\d+))? \+(\d+)(?:,(\d+))? @@');
const _maxHunkLines = 1 << 30;

/// OMP built-in tools by native name: the shared category and the one
/// argument a subject may come from (D8, verified against OMP 18.13.3).
const _ompTools = {
  'read': (AgentToolCategory.read, 'path'),
  'edit': (AgentToolCategory.edit, 'path'),
  'write': (AgentToolCategory.write, 'path'),
  'bash': (AgentToolCategory.run, 'command'),
  'grep': (AgentToolCategory.search, 'pattern'),
  'glob': (AgentToolCategory.search, 'path'),
  'web_search': (AgentToolCategory.fetch, 'query'),
  'task': (AgentToolCategory.agent, 'task'),
};

const _ompStates = {
  'in_progress': AgentToolState.running,
  'completed': AgentToolState.succeeded,
  'failed': AgentToolState.failed,
  'incomplete': AgentToolState.incomplete,
};

/// The normalized state of an OMP tool status.
AgentToolState? ompState(String status) => _ompStates[status];

/// Normalized fields of an OMP tool start.
///
/// A tool in the verified table gets its category, and a subject only from
/// the one argument the table names for it, when that argument is a
/// non-empty string without OMP's elision marker. The subject never comes
/// from another argument, even one that looks like a path (C2). Any other
/// tool gets category other with its native name as the verb. Input is the
/// bounded conversion of [args] under the route's [redact]; the subject is
/// read from the native argument, not from the bounded input, and
/// `subjectInput` names that argument.
Map<String, Object?> ompToolFields(
  String name,
  Object? args, {
  String Function(String) redact = _unchanged,
}) {
  final known = _ompTools[name];
  final subject = known != null && args is Map
      ? _subjectText(args[known.$2], elision: ompElision)
      : null;
  return {
    'category': (known?.$1 ?? AgentToolCategory.other).name,
    if (known == null) 'verb': _verbText(name),
    'subject': ?subject,
    // Names the argument the subject came from, so the open card can leave
    // it out (D13). It is one of the table's fixed names.
    if (subject != null) 'subjectInput': known!.$2,
    ...convertToolInput(args, elision: ompElision, redact: redact).fields,
  };
}

/// Redacts every mapped presentation string of a tool event: input names,
/// input values (with any object keys serialized inside them), `subject` and
/// `verb`.
///
/// Every presentation string on a tool event passes the run-secret redaction
/// before its byte bound is applied (C6): call this after the mapping builds
/// the fields and before [boundAgentToolEvent]. Redaction of the native JSON
/// before mapping does not count, since it keeps object keys. A value the
/// conversion clipped keeps no protected fragment of a secret, because
/// [redact] removes boundary fragments. Host-generated identities are not
/// redacted.
AgentEvent redactMappedFields(
  AgentEvent event,
  String Function(String) redact,
) {
  final input = event.input;
  return event.withFields({
    'subject': ?_redacted(event.subject, redact),
    'verb': ?_redacted(event.verb, redact),
    if (input != null)
      'input': [
        for (final e in input)
          AgentToolInput(redact(e.name), redact(e.value)).toJson(),
      ],
  });
}

String? _redacted(String? value, String Function(String) redact) =>
    value == null ? null : redact(value);

/// Redacts the mapped strings, then bounds the event's fixed part. Null when
/// the identity is over its bound: the caller omits the call visibly.
AgentEvent? finishToolEvent(
  AgentEvent event, {
  required String Function(String) redact,
}) => boundAgentToolEvent(redactMappedFields(event, redact));

/// The notice that stands for tool calls omitted for an oversized identity.
const omittedToolNotice =
    'A tool call was not shown: its identity is too long.';

/// How one projection route finishes tool events under agent-transcript-v1.
class TranscriptFieldsRoute {
  TranscriptFieldsRoute({required this.redact, required this.firstOmission});

  /// The session's sent ACP calls, least recently sent first, each with
  /// whether its category is other. A call not here is unseen: its first
  /// event, whichever update kind, gets the default category, and a
  /// title-only update of an other call sends the verb its title gives.
  ///
  /// The desktop keeps at most [maxAgentTranscriptEntries] entries, evicting
  /// the oldest first (sooner by its byte limit), and an event for a call it
  /// no longer holds makes a new entry. Every call sent after the latest
  /// event of a call the desktop still shows had an entry live then or made
  /// since: at most twice the entry limit. So keeping that many calls by
  /// their latest event keeps every call the desktop shows, whatever it
  /// evicted and made again.
  final _calls = <String, bool>{};
  static const _callsKept = 2 * maxAgentTranscriptEntries;

  /// Whether an earlier event of call [id] was sent.
  bool isSeen(String id) => _calls.containsKey(id);

  /// Whether an earlier event of call [id] set category other.
  bool isOther(String id) => _calls[id] ?? false;

  /// Notes that an event of call [id] was sent with [category], if any.
  void noteSent(String id, Object? category) {
    final other = category == null
        ? _calls[id] ?? false
        : category == AgentToolCategory.other.name;
    _calls.remove(id);
    _calls[id] = other;
    if (_calls.length > _callsKept) _calls.remove(_calls.keys.first);
  }

  /// The run-secret redaction of this route.
  final String Function(String) redact;

  /// True for the first omitted call of the current host turn or history
  /// load, which is the one that sends [omittedToolNotice].
  final bool Function() firstOmission;

  /// The redacted, bounded event; the omission notice for the first call of
  /// a turn or history load whose identity is over its bound; else null.
  AgentEvent? finish(AgentEvent event) {
    final done = finishToolEvent(event, redact: redact);
    if (done != null) return done;
    return firstOmission() ? AgentEvent.notice(omittedToolNotice) : null;
  }
}
