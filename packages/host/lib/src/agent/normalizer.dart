import 'package:host_protocol/host_protocol.dart';

import 'transcript_fields.dart';
import 'transcript_record.dart';

/// Reviewed ACP v1 updates only. The shared event codec is the single source
/// of truncation/encoded-byte policy. Text is snapshotted and raw-bounded
/// synchronously, before ACP releases its large-line permit. Its wire encoding
/// is lazy: escaping must not retain a multi-MiB list behind stalled credit.
/// Tool/plan normalization eagerly finishes their single bounded event.
/// [fields] is the route's finishing when the desktop negotiated
/// agent-transcript-v1; without it tool events carry no normalized fields.
/// [native] is the update before run-secret redaction, when [update] is
/// redacted: diff counts come from its whole native texts, since redaction
/// can make two different sides equal.
Iterable<TranscriptRecord> normalizeAcpUpdate(
  Json update, {
  bool live = true,
  TranscriptFieldsRoute? fields,
  Json? native,
}) {
  AgentEvent? event;
  final kind = update['sessionUpdate'];
  if (claudeInformationalText(update) case final source?) {
    // A Claude SDK message such as hook output, sent as a message chunk to a
    // client without ACP notices: its own notice, never part of the reply.
    return TranscriptRecord.project(
      AgentEvent.notice(clampUtf8(source, maxAgentTextChunkBytes)),
      live: live,
    );
  }
  if (kind == 'user_message_chunk' ||
      kind == 'agent_message_chunk' ||
      kind == 'agent_thought_chunk') {
    final content = update['content'];
    if (content is Json &&
        content['type'] == 'text' &&
        content['text'] is String) {
      final source = content['text']! as String;
      final text = clampUtf8(source, maxAgentTextChunkBytes);
      final eventKind = kind == 'user_message_chunk'
          ? AgentEventKind.user
          : kind == 'agent_message_chunk'
          ? AgentEventKind.agentText
          : AgentEventKind.thought;
      return TranscriptRecord.project(
        AgentEvent.fromJson({
          'kind': eventKind.name,
          'text': text,
          if (text.length != source.length) 'truncated': true,
        }),
        live: live,
      );
    }
  } else if (kind == 'tool_call' || kind == 'tool_call_update') {
    final id = update['toolCallId'];
    if (id is! String) return const [];
    final content = update['content'];
    final locations = update['locations'];
    event = AgentEvent.tool(
      toolCallId: id,
      update: kind == 'tool_call_update',
      title: update['title'] as String?,
      status: update['status'] as String?,
      toolKind: update['kind'] as String?,
      content: content is List
          ? [
              for (final item in content)
                if (item is Json) ..._toolContent(item),
            ]
          : null,
      locations: locations is List
          ? [
              for (final location in locations)
                if (location is Json)
                  {'path': ?location['path'], 'line': ?location['line']},
            ]
          : null,
    );
    if (fields != null) {
      final normalized = acpToolFields(
        update,
        first: !fields.isSeen(id),
        other: fields.isOther(id),
        native: native,
        redact: fields.redact,
      );
      event = fields.finish(event.withFields(normalized));
      // An omitted call keeps no identity: only a sent call is noted.
      if (event != null && event.kind != AgentEventKind.notice) {
        fields.noteSent(id, normalized['category']);
      }
    }
  } else if (kind == 'plan') {
    final entries = update['entries'];
    if (entries is List) {
      event = AgentEvent.plan([
        for (final entry in entries)
          if (entry is Json)
            {
              'content': ?entry['content'],
              'priority': ?entry['priority'],
              'status': ?entry['status'],
            },
      ]);
    }
  }
  return event == null
      ? const []
      : TranscriptRecord.project(event, markCutItems: fields != null).toList();
}

Iterable<Json> _toolContent(Json item) sync* {
  switch (item['type']) {
    case 'content':
      final content = item['content'];
      if (content is Json &&
          content['type'] == 'text' &&
          content['text'] is String) {
        yield {
          'type': 'content',
          'content': {'type': 'text', 'text': content['text']},
        };
      }
    case 'diff':
      yield {
        'type': 'diff',
        'path': ?item['path'],
        'oldText': ?item['oldText'],
        'newText': ?item['newText'],
      };
    case 'terminal':
      yield {'type': 'terminal', 'terminalId': ?item['terminalId']};
  }
}

/// The text of a Claude adapter informational message, or null for any other
/// update. claude-agent-acp sends one as an `agent_message_chunk` marked
/// `_meta.claudeCode.kind: informational` to a client without ACP notices,
/// with its level as a leading bold label. The label goes, except for a
/// warning, which keeps its level as plain text.
String? claudeInformationalText(Json update) {
  if (update['sessionUpdate'] != 'agent_message_chunk') return null;
  final meta = update['_meta'];
  if (meta is! Json) return null;
  final claude = meta['claudeCode'];
  if (claude is! Json || claude['kind'] != 'informational') return null;
  final content = update['content'];
  if (content is! Json || content['type'] != 'text') return null;
  final text = content['text'];
  if (text is! String) return null;
  final label = _boldLabel.firstMatch(text);
  if (label == null) return text;
  final rest = text.substring(label.end);
  return label.group(1) == 'Warning' ? 'Warning: $rest' : rest;
}

final _boldLabel = RegExp(r'^\*\*([A-Z][a-z]+):\*\* ');
