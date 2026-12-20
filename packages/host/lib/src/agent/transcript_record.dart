import 'dart:convert';
import 'dart:typed_data';

import 'package:host_protocol/host_protocol.dart';

/// The host relay can join small live text before serializing it. Other
/// records retain their existing bounded wire representation.
sealed class TranscriptRecord {
  const TranscriptRecord();
  int get bytes;
  Uint8List encode();

  /// [markCutItems] marks each cut tool content item, for a desktop that
  /// negotiated agent-transcript-v1 (see [encodeAgentEvent]).
  static Iterable<TranscriptRecord> project(
    AgentEvent event, {
    bool live = true,
    bool markCutItems = false,
  }) {
    if (live &&
        !event.truncated &&
        (event.kind == AgentEventKind.agentText ||
            event.kind == AgentEventKind.thought) &&
        event.text!.length < TranscriptText.limit) {
      final record = TranscriptText(event);
      if (record.bytes <= TranscriptText.limit) return [record];
    }
    return encodeAgentEvent(
      event,
      markCutItems: markCutItems,
    ).map(TranscriptLine.new);
  }
}

final class TranscriptLine extends TranscriptRecord {
  const TranscriptLine(this.line);
  final Uint8List line;

  @override
  int get bytes => line.length;

  @override
  Uint8List encode() => line;
}

final class TranscriptText extends TranscriptRecord {
  TranscriptText(this.event) : textBytes = jsonStringContentBytes(event.text!) {
    // The string delimiters are part of the overhead, as is the terminal LF.
    overhead =
        utf8.encode(jsonEncode(event.toJson()..['text'] = '')).length + 1;
  }

  static const limit = 16 * 1024;
  final AgentEvent event;
  final int textBytes;
  late final int overhead;

  @override
  int get bytes => overhead + textBytes;

  (AgentEventKind, String?, String?, String?, String?) get identity => (
    event.kind,
    event.rootThreadId,
    event.threadId,
    event.parentThreadId,
    event.viewToken,
  );

  @override
  Uint8List encode() => encodeText(event.text!);

  Uint8List encodeText(String text) =>
      utf8.encode('${jsonEncode(event.toJson()..['text'] = text)}\n');
}
