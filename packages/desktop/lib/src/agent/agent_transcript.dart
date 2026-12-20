import 'dart:collection';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:host_protocol/host_protocol.dart';

const maxTranscriptEntries = maxAgentTranscriptEntries;
const maxTranscriptBytes = 8 * 1024 * 1024;

int transcriptTextBytes(String text) {
  var bytes = 0;
  for (final rune in text.runes) {
    bytes += rune < 0x80
        ? 1
        : rune < 0x800
        ? 2
        : rune < 0x10000
        ? 3
        : 4;
  }
  return bytes;
}

class AgentPermission {
  AgentPermission(this.request);
  final AgentPermissionRequestedParams request;
  AgentPermissionResolvedParams? resolution;
  bool unavailable = false;
  String? unavailableReason;
  bool replying = false;
  bool awaitingPosition = false;
  late final int transcriptBytes = utf8
      .encode(jsonEncode(request.toJson()))
      .length;
  bool get pending => resolution == null && !unavailable;
  String get label {
    final answer = resolution;
    if (answer == null) {
      return unavailable
          ? (unavailableReason ?? 'Unanswerable: host or session ended')
          : 'Waiting for approval';
    }
    if (answer.outcome == AgentPermissionOutcome.cancelled) return 'Cancelled';
    final option = request.options
        .where((o) => o.optionId == answer.optionId)
        .firstOrNull;
    return 'Answered: ${option?.name ?? answer.optionId}';
  }
}

/// One line of a tool entry's retained content: the content item's index,
/// whether the line is in a diff item's old text rather than its text, whether
/// it is inside a counted hunk of a unified diff, and the code-unit range of
/// the line in that text, without its break.
typedef AgentToolLine = ({int item, bool old, bool hunk, int start, int end});

/// Follows a unified diff one line at a time, in order, and tells the lines
/// inside a hunk from file headers and other lines, by the line counts of each
/// hunk's `@@ -a,b +c,d @@` header. A changed line that starts with `+++` or
/// `---` is then still a hunk line. A hunk header without counts starts no
/// counted hunk.
final class UnifiedHunks {
  int _old = 0;
  int _new = 0;

  /// Most lines one hunk header can count: a larger count is no counted
  /// hunk, so its lines are coloured by their first character alone.
  static const maxCount = 1 << 30;

  /// Whether the line at [start]..[end] of [text] is inside a counted hunk.
  bool step(String text, int start, int end) {
    if (_old > 0 || _new > 0) {
      final unit = end > start ? text.codeUnitAt(start) : 32;
      switch (unit) {
        case 43: // +
          _new--;
        case 45: // -
          _old--;
        case 92: // \ No newline at end of file
          return false;
        default:
          _old--;
          _new--;
      }
      return true;
    }
    _header(text, start, end);
    return false;
  }

  /// Reads `@@ -a[,b] +c[,d] @@` at [start] in place; any other line, or a
  /// count over [maxCount], leaves no hunk open.
  void _header(String text, int start, int end) {
    var at = start;
    bool literal(String s) {
      if (end - at < s.length || !text.startsWith(s, at)) return false;
      at += s.length;
      return true;
    }

    // The digits at [at]: their value, or -1 when there are none or the
    // value is over [maxCount].
    int number() {
      final from = at;
      var value = 0;
      while (at < end) {
        final digit = text.codeUnitAt(at) - 48;
        if (digit < 0 || digit > 9) break;
        value = value * 10 + digit;
        at++;
        if (value > maxCount) return -1;
      }
      return at == from ? -1 : value;
    }

    // An omitted count is 1.
    int count() => literal(',') ? number() : 1;

    if (!literal('@@ -') || number() < 0) return;
    final old = count();
    if (old < 0 || !literal(' +') || number() < 0) return;
    final added = count();
    if (added < 0 || !literal(' @@')) return;
    _old = old;
    _new = added;
  }
}

/// The changed region of [old] and [next]: in each, the code unit where its
/// first changed line starts and how many lines change, without the lines
/// the two share at their start and at their end. Lines are counted as
/// [AgentToolPreview.scan] counts them, so an empty line is a line.
({int oldStart, int oldLines, int newStart, int newLines}) changedTextRegion(
  String old,
  String next,
) {
  bool same(String a, int i, String b, int j, int length) {
    for (var k = 0; k < length; k++) {
      if (a.codeUnitAt(i + k) != b.codeUnitAt(j + k)) return false;
    }
    return true;
  }

  // Whether the lines [i]..[a] of [old] and [j]..[b] of [next] hold the same
  // text. A line's CR before its LF is its break, not its text, as the host
  // counts lines, so CRLF and LF lines with the same text are the same.
  bool sameLine(int i, int a, int j, int b) {
    // A final line without a newline keeps its CR: it ends no line.
    if (a > i && a < old.length && old.codeUnitAt(a - 1) == 13) a--;
    if (b > j && b < next.length && next.codeUnitAt(b - 1) == 13) b--;
    return a - i == b - j && same(old, i, next, j, a - i);
  }

  int lineEnd(String text, int from) {
    final at = text.indexOf('\n', from);
    return at < 0 ? text.length : at;
  }

  // A final newline ends the last line; it starts no line of its own.
  int lineCount(String text) {
    var count = 0;
    for (var at = 0; at < text.length; at++) {
      if (text.codeUnitAt(at) == 10) count++;
    }
    return text.isEmpty || text.endsWith('\n') ? count : count + 1;
  }

  final oldTotal = lineCount(old);
  final newTotal = lineCount(next);
  var i = 0;
  var j = 0;
  var shared = 0;
  while (shared < oldTotal && shared < newTotal) {
    final a = lineEnd(old, i);
    final b = lineEnd(next, j);
    if (!sameLine(i, a, j, b)) break;
    i = a + 1;
    j = b + 1;
    shared++;
  }
  // Each end is where its last unshared line's text ends.
  var p = old.endsWith('\n') ? old.length - 1 : old.length;
  var q = next.endsWith('\n') ? next.length - 1 : next.length;
  var suffix = 0;
  while (shared + suffix < oldTotal && shared + suffix < newTotal) {
    final a = p == 0 ? 0 : old.lastIndexOf('\n', p - 1) + 1;
    final b = q == 0 ? 0 : next.lastIndexOf('\n', q - 1) + 1;
    if (!sameLine(a, p, b, q)) break;
    p = a - 1;
    q = b - 1;
    suffix++;
  }
  return (
    oldStart: i,
    oldLines: oldTotal - shared - suffix,
    newStart: j,
    newLines: newTotal - shared - suffix,
  );
}

/// Most diff lines a folded edit or write shows.
const maxPreviewHeadLines = 12;

/// Most received lines a folded running, failed or other call shows.
const maxPreviewTailLines = 4;

/// What one scan of a tool entry's content keeps (D6): the line count over
/// every text and diff item, the first [maxPreviewHeadLines] diff lines and
/// the last [maxPreviewTailLines] received lines, as offsets into the retained
/// content. No text is copied, so a newline-heavy item costs a count and at
/// most 16 offsets.
final class AgentToolPreview {
  AgentToolPreview._(this.lines, this.head, this.tail);

  static final empty = AgentToolPreview._(0, const [], const []);

  /// Scans [content] once. A diff item with old text, which only texts diffs
  /// carry, counts and previews its changed region: the lines it removes,
  /// then the lines it adds, without the lines both texts share at their start
  /// and end. A pair the host cut, or one without new text, no longer tells
  /// what changed ([agentTextsPair]), so it counts and previews its new text
  /// as received lines instead. CRLF counts as one break and a final line
  /// without a newline counts once; an empty text has no lines.
  /// [legacyCut] says the content came cut from a host that marks no cut
  /// item ([agentLegacyCut]), so no pair in it is whole.
  factory AgentToolPreview.scan(
    List<Object?> content, {
    bool unified = false,
    bool legacyCut = false,
  }) {
    var lines = 0;
    final head = <AgentToolLine>[];
    final tail = <AgentToolLine>[];
    var next = 0;
    void keep(AgentToolLine line) {
      if (tail.length < maxPreviewTailLines) {
        tail.add(line);
      } else {
        tail[next] = line;
      }
      next = (next + 1) % maxPreviewTailLines;
    }

    void scanText(
      int i,
      String text, {
      required bool diff,
      bool old = false,
      bool unified = false,
      int from = 0,
      int? count,
    }) {
      if (count == 0) return;
      var left = count ?? -1;
      final stopAt = text.length;
      final hunks = unified ? UnifiedHunks() : null;
      var start = from;
      for (var at = from; at <= stopAt && left != 0; at++) {
        final end = at == stopAt;
        final unit = end ? 0 : text.codeUnitAt(at);
        if (!end && unit != 10) continue;
        if (end && start == stopAt) break;
        left--;
        // A CR is part of the break only before an LF.
        final stop = !end && at > start && text.codeUnitAt(at - 1) == 13
            ? at - 1
            : at;
        final line = (
          item: i,
          old: old,
          hunk: hunks?.step(text, start, stop) ?? false,
          start: start,
          end: stop,
        );
        lines++;
        keep(line);
        if (diff && head.length < maxPreviewHeadLines) head.add(line);
        start = at + 1;
      }
    }

    for (var i = 0; i < content.length; i++) {
      final item = content[i];
      final diff = item is Map && item['type'] == 'diff';
      final text = agentToolItemText(item);
      final old = diff ? item['oldText'] : null;
      if (old is String &&
          text != null &&
          agentTextsPair(item, legacyCut: legacyCut)) {
        final region = changedTextRegion(old, text);
        scanText(
          i,
          old,
          diff: true,
          old: true,
          from: region.oldStart,
          count: region.oldLines,
        );
        scanText(
          i,
          text,
          diff: true,
          from: region.newStart,
          count: region.newLines,
        );
      } else if (old is String) {
        // A cut pair: its new text is still the diff the preview shows first,
        // uncoloured, with no deletions inferred from the old text.
        if (text != null) scanText(i, text, diff: true);
      } else if (text != null) {
        // Hunk headers are read only in a unified diff, which has no old
        // text; any other text is file text.
        scanText(i, text, diff: diff, unified: unified && diff);
      }
    }
    final ordered = tail.length < maxPreviewTailLines
        ? tail
        : [...tail.sublist(next), ...tail.sublist(0, next)];
    return AgentToolPreview._(lines, head, ordered);
  }

  /// Received lines over every text and diff item.
  final int lines;

  /// The first diff lines, in order.
  final List<AgentToolLine> head;

  /// The last received lines, in order.
  final List<AgentToolLine> tail;

  int get offsets => head.length + tail.length;
}

/// The lines a folded tool item shows, in this order (D6): a failed or
/// running call shows its last received lines; a declined call none; Read
/// and Search none; Edit and Write their first diff lines, or their last text
/// lines without a diff; any other call its last lines.
List<AgentToolLine> agentPreviewLines(AgentTranscriptEntry entry) {
  final preview = entry.preview;
  return switch ((entry.fields['state'], entry.fields['category'])) {
    ('failed' || 'running', _) => preview.tail,
    ('declined', _) => const [],
    (_, 'read' || 'search') => const [],
    (_, 'edit' || 'write') when preview.head.isNotEmpty => preview.head,
    _ => preview.tail,
  };
}

/// Whether a diff [item] is a whole old and new text pair, whose changed
/// region can be read from its texts: both texts are present and the host did
/// not cut the item. Absent new text is not an empty file. With [legacyCut]
/// no pair is whole.
bool agentTextsPair(Object? item, {bool legacyCut = false}) =>
    !legacyCut &&
    item is Map &&
    item['type'] == 'diff' &&
    item['oldText'] is String &&
    item['newText'] is String &&
    item['truncated'] != true;

/// Whether a tool entry's [fields] hold content cut by a host that marks no
/// cut item. A host that negotiated agent-transcript-v1 sends `diffFormat`
/// with every diff and marks each item it cuts; an older host sends neither,
/// so its event-wide `contentTruncated` may have cut any pair.
bool agentLegacyCut(Map<String, Object?> fields) =>
    fields['diffFormat'] == null && fields['contentTruncated'] == true;

/// The text a tool content item contributes to the line count: a text item's
/// text and a diff item's new text. Terminal and note items have none.
String? agentToolItemText(Object? item) {
  if (item is! Map) return null;
  final text = switch (item['type']) {
    'note' => null,
    'diff' => item['newText'],
    'content' => (item['content'] as Map?)?['text'],
    _ => item['text'],
  };
  return text is String ? text : null;
}

/// Mutable display entry. Text is accumulated without copying the preceding
/// stream on every chunk; materialization happens only when the UI reads it.
/// A text entry is capped at 64 KiB so continuous output can evict old text too.
class AgentTranscriptEntry {
  AgentTranscriptEntry(this.kind, this.fields, {this.permission});
  final AgentEventKind kind;
  final Json fields;
  final AgentPermission? permission;
  final List<String> statuses = [];
  AgentToolPreview? _preview;

  /// How many times this entry's content was scanned for its preview.
  @visibleForTesting
  int previewScans = 0;

  /// The tool content's line count and preview offsets, scanned when the
  /// content changes and kept across status-only updates.
  AgentToolPreview get preview => _preview ??= () {
    previewScans++;
    return AgentToolPreview.scan(
      fields['content'] as List? ?? const [],
      unified: fields['diffFormat'] == 'unified',
      legacyCut: agentLegacyCut(fields),
    );
  }();

  /// The text of one preview line.
  String lineText(AgentToolLine line) {
    final item = (fields['content'] as List? ?? const [])[line.item];
    final text = line.old
        ? (item as Map)['oldText'] as String?
        : agentToolItemText(item);
    return text == null ? '' : text.substring(line.start, line.end);
  }

  /// How many files the call touched: the distinct paths of its retained
  /// diff items and locations, a path in both counted once. A diff item
  /// without a path counts as a file of its own.
  int get files {
    final paths = <String>{};
    var unnamed = 0;
    for (final item in (fields['content'] as List? ?? const [])) {
      if (item is Map && item['type'] == 'diff') {
        if (item['path'] case final String path) {
          paths.add(path);
        } else {
          unnamed++;
        }
      }
    }
    for (final location in (fields['locations'] as List? ?? const [])) {
      if (location case {'path': final String path}) paths.add(path);
    }
    return paths.length + unnamed;
  }

  bool get foldable =>
      kind == AgentEventKind.tool ||
      kind == AgentEventKind.toolUpdate ||
      kind == AgentEventKind.thought ||
      (kind == AgentEventKind.notice && permission == null);

  final StringBuffer _text = StringBuffer();
  int bytes = 0;
  int textBytes = 0;
  String? _rendered;
  String get text => _rendered ??= _text.toString();
  void append(String text, int bytes) {
    _text.write(text);
    _rendered = null;
    textBytes += bytes;
    this.bytes += bytes;
  }

  String get plainText {
    if (permission case final p?) return '${p.request.title}\n${p.label}';
    if (kind == AgentEventKind.replay) return 'Replay ${fields['phase']}';
    if (kind == AgentEventKind.settings) return '$text\n';
    if (textBytes > 0 || fields.containsKey('text')) return text;
    if (kind == AgentEventKind.turn) {
      final reason = fields['stopReason'];
      return reason == 'end_turn' ? '' : 'Turn ended: $reason';
    }
    return jsonEncode(fields);
  }
}

/// Memory-only display copy, never serialized into the layout or a log.
class AgentTranscript {
  final Queue<AgentTranscriptEntry> _entries = Queue();
  final Map<String, AgentTranscriptEntry> _tools = {};
  Iterable<AgentTranscriptEntry> get entries => _entries;

  /// Told about every entry evicted from the front, so per-chat view state
  /// held elsewhere (fold state) can drop it.
  void Function(AgentTranscriptEntry entry)? onDrop;

  /// Told when the transcript is cleared or a history replay starts.
  VoidCallback? onReset;
  int get length => _entries.length;
  int bytes = 0;
  int hiddenEntries = 0;

  /// An arrival cursor, not a count of retained or visually wrapped lines.
  int logicalLines = 0;
  int get retainedTools => _tools.length;
  String get plainText => _entries.map((e) => e.plainText).join();

  void add(AgentEvent event, {int? textBytes}) {
    final fields = event.toJson()..remove('kind');
    final text = event.text;
    final isText =
        event.kind == AgentEventKind.user ||
        event.kind == AgentEventKind.agentText ||
        event.kind == AgentEventKind.thought;
    if (text != null && isText) {
      for (var i = 0; i < text.length; i++) {
        if (text.codeUnitAt(i) == 10) logicalLines++;
      }
      final size = textBytes ??= transcriptTextBytes(text);
      final tail = _entries.lastOrNull;
      if (tail != null &&
          tail.permission == null &&
          tail.kind == event.kind &&
          tail.fields['rootThreadId'] == fields['rootThreadId'] &&
          tail.fields['threadId'] == fields['threadId'] &&
          tail.fields['parentThreadId'] == fields['parentThreadId'] &&
          tail.fields['viewToken'] == fields['viewToken'] &&
          tail.textBytes + size <= maxAgentTextEventBytes &&
          tail.fields['truncated'] != true) {
        tail.append(text, size);
        if (event.truncated) tail.fields['truncated'] = true;
        bytes += size;
        _evict();
        return;
      }
    }
    final toolId = event.toolCallId;
    final prior = toolId == null ? null : _tools[toolId];
    if (prior != null) {
      bytes -= prior.bytes;
      // Sparse tool updates replace only supplied fields, not absent content.
      if (fields.containsKey('content')) {
        // New content replaces its diff counts together; absent ones clear.
        prior.fields
          ..remove('contentTruncated')
          ..remove('omittedItems')
          ..remove('linesAdded')
          ..remove('linesRemoved')
          ..remove('diffFormat');
        prior._preview = null;
      }
      // New input replaces its clipped mark and its subject entry too:
      // absent means complete, and no entry named (D13). A mark or name
      // without input says nothing about the input already shown.
      if (fields.containsKey('input')) {
        prior.fields
          ..remove('inputClipped')
          ..remove('subjectInput');
      } else {
        fields
          ..remove('inputClipped')
          ..remove('subjectInput');
      }
      if (fields.containsKey('locations')) {
        prior.fields.remove('locationsTruncated');
      }
      final format = prior.fields['diffFormat'];
      prior.fields.addAll(fields);
      // The preview reads the format; a sparse update may change it alone.
      if (prior.fields['diffFormat'] != format) prior._preview = null;
      if (prior.fields['contentTruncated'] == true ||
          prior.fields['locationsTruncated'] == true) {
        prior.fields['truncated'] = true;
      } else {
        prior.fields.remove('truncated');
      }
      if (event.status case final status?
          when prior.statuses.lastOrNull != status) {
        prior.statuses.add(status);
        // Runtime status history is display metadata and is bounded too.
        if (prior.statuses.length > 32) prior.statuses.removeAt(0);
      }
      prior.bytes =
          utf8.encode(jsonEncode(prior.fields)).length +
          prior.statuses.fold<int>(0, (n, s) => n + utf8.encode(s).length);
      bytes += prior.bytes;
      _evict();
      return;
    }
    if (event.kind == AgentEventKind.replay &&
        event.phase == AgentReplayPhase.start) {
      onReset?.call();
    }
    final entry = AgentTranscriptEntry(event.kind, fields);
    if (text != null) {
      entry.append(text, textBytes ?? transcriptTextBytes(text));
      // Text lives in the accumulator, not a second retained JSON copy.
      entry.fields['text'] = '';
      // Other retained fields (thread identities, status) are charged once.
      final metadata = Map.of(entry.fields)..remove('text');
      if (metadata.isNotEmpty) {
        entry.bytes += utf8.encode(jsonEncode(metadata)).length;
      }
    } else {
      entry.bytes = utf8.encode(jsonEncode(fields)).length;
    }
    if (event.status case final status?) entry.statuses.add(status);
    _entries.add(entry);
    if (toolId != null) _tools[toolId] = entry;
    bytes += entry.bytes;
    _evict();
  }

  void addSettings(String kind, AgentRunSettings settings) {
    final runtime = switch (kind) {
      'codex' => 'Codex',
      'omp' => 'OMP',
      _ => 'Claude Code',
    };
    final label = switch (settings.settings) {
      RuntimeSettingsApplied(
        :final level,
        appliedBy: RuntimeSettingsApplication.codexThread,
      )
          when settings.codex != null =>
        _codexSettingsLabel(level, settings),
      RuntimeSettingsApplied(
        :final level,
        :final inPlaceOf,
        :final appliedBy,
      ) =>
        'Started with ${level.label}${inPlaceOf == null ? '' : ' in place of ${inPlaceOf.label}'}'
            ' · ${settings.model == null ? '$runtime’s own model' : 'model ${settings.model}'}'
            ' · ${settings.effort == null ? '$runtime’s own effort' : 'effort ${settings.effort!.name}'}'
            ', ${appliedBy == RuntimeSettingsApplication.confirmed ? 'confirmed by $runtime' : 'on $runtime’s command line'}',
      RuntimeSettingsNotApplied(:final adapterVersion)
          when adapterVersion != null =>
        'Started with the adapter’s own permissions, model and effort. '
            'Kumiko’s settings were not applied (adapter $adapterVersion).',
      RuntimeSettingsNotApplied() =>
        'Started with $runtime’s own config for permissions, model and effort.',
    };
    final entry = AgentTranscriptEntry(AgentEventKind.settings, {});
    entry.append(label, transcriptTextBytes(label));
    _entries.add(entry);
    bytes += entry.bytes;
    _evict();
  }

  static String _codexSettingsLabel(
    PermissionLevel level,
    AgentRunSettings settings,
  ) {
    final details = settings.codex!;
    final sandbox = switch (level) {
      PermissionLevel.ask => 'read-only',
      PermissionLevel.acceptEdits ||
      PermissionLevel.approveForMe => 'workspace-write, network off',
      PermissionLevel.fullAccess => 'danger-full-access',
    };
    return [
      'Started with ${level.label} ($sandbox)',
      'verified folder: ${details.cwd}',
      'model ${details.model} (reported by Codex)',
      if (settings.effort case final effort?)
        'effort ${effort.name} (requested)'
      else if (details.defaultEffort case final effort?)
        'effort $effort (Codex default)',
    ].join(' · ');
  }

  void addPermission(AgentPermission permission) {
    final entry = AgentTranscriptEntry(
      AgentEventKind.notice,
      {},
      permission: permission,
    );
    entry.bytes = permission.transcriptBytes;
    _entries.add(entry);
    bytes += entry.bytes;
    _evict();
  }

  void _evict() {
    while (_entries.length > maxTranscriptEntries ||
        bytes > maxTranscriptBytes) {
      dropOldest();
    }
  }

  void dropOldest() {
    final entry = _entries.removeFirst();
    bytes -= entry.bytes;
    final id = entry.fields['toolCallId'];
    if (id is String && identical(_tools[id], entry)) _tools.remove(id);
    hiddenEntries++;
    onDrop?.call(entry);
  }

  void clear() {
    onReset?.call();
    _entries.clear();
    _tools.clear();
    bytes = 0;
    hiddenEntries = 0;
  }
}
