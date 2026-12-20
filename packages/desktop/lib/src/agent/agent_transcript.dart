import 'dart:collection';
import 'dart:convert';

import 'package:host_protocol/host_protocol.dart';

const maxTranscriptEntries = 2000;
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

/// Mutable display entry. Text is accumulated without copying the preceding
/// stream on every chunk; materialization happens only when the UI reads it.
/// A text entry is capped at 64 KiB so continuous output can evict old text too.
class AgentTranscriptEntry {
  AgentTranscriptEntry(this.kind, this.fields, {this.permission});
  final AgentEventKind kind;
  final Json fields;
  final AgentPermission? permission;
  final List<String> statuses = [];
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
        prior.fields
          ..remove('contentTruncated')
          ..remove('omittedItems');
      }
      if (fields.containsKey('locations')) {
        prior.fields.remove('locationsTruncated');
      }
      prior.fields.addAll(fields);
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
  }

  void clear() {
    _entries.clear();
    _tools.clear();
    bytes = 0;
    hiddenEntries = 0;
  }
}
