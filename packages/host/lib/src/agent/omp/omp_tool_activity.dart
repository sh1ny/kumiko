import 'dart:convert';
import 'dart:typed_data';

import 'package:host_protocol/host_protocol.dart';

import '../transcript_fields.dart';

/// Normalizes root tool snapshots without retaining native argument or result
/// objects. Reset at each terminal result or refused admission; card IDs never
/// repeat during the run.
final class OmpToolActivity {
  OmpToolActivity({
    this.cardPrefix = 'omp',
    this.transcriptFields = false,
    this.redact = _unchanged,
  });

  static String _unchanged(String text) => text;

  final String cardPrefix;

  /// Whether the desktop negotiated agent-transcript-v1: cards then carry
  /// the normalized fields of the OMP tool table, with the arguments as
  /// structured input instead of an "Input:" text block.
  final bool transcriptFields;

  /// The route's run-secret redaction, applied to mapped input before its
  /// bounds (D10).
  final String Function(String) redact;
  static const _maxOpen = 16;
  static const _maxClosed = 256;
  static const _identityBytes = 256;
  static const _argumentBytes = 4096;
  static final _encoder = JsonUtf8Encoder(null, null, 512);
  static final _elision = RegExp(
    r'…\[\d+ (?:chars|items) elided for RPC frame\]',
  );

  final _open = <String, _Tool>{};
  final _closed = <String>{};
  final _notedScopes = <String>{};
  int _nextCard = 0;
  bool _noted = false;
  bool _notedIdle = false;

  AgentEvent? omitted({required bool active, String? scope}) {
    if (scope != null) {
      return _notedScopes.add(scope)
          ? AgentEvent.notice('Some subagent tool activity was omitted.')
          : null;
    }
    if (!active) {
      if (_notedIdle) return null;
      _notedIdle = true;
      return AgentEvent.notice(
        'OMP tool activity outside a prompt was omitted.',
      );
    }
    if (_noted) return null;
    _noted = true;
    return AgentEvent.notice(
      'Some OMP tool activity is incomplete or was omitted.',
    );
  }

  AgentEvent? frame(
    String type,
    Json frame, {
    required bool active,
    String? scope,
  }) {
    if (frame.containsKey('childSessionId') ||
        frame.containsKey('subagentId') ||
        frame.containsKey('parentToolCallId')) {
      return null;
    }
    if (!active) return omitted(active: false);
    final id = frame['toolCallId'];
    final name = frame['toolName'];
    if (!_validIdentity(id) || !_validIdentity(name)) {
      return omitted(active: true, scope: scope);
    }
    final key = scope == null ? id! as String : '$scope\u0000$id';
    final toolName = name! as String;
    final existing = _open[key];
    if (type == 'tool_execution_start') {
      if (existing != null ||
          _closed.contains(key) ||
          _open.length >= _maxOpen) {
        return omitted(active: true, scope: scope);
      }
      Map<String, Object?>? fields;
      var (arguments, clipped) = (null as Json?, false);
      if (transcriptFields) {
        fields = ompToolFields(toolName, frame['args'], redact: redact);
        if (!frame.containsKey('args')) {
          fields
            ..remove('input')
            ..remove('inputClipped')
            ..remove('subjectInput');
        }
      } else if (frame.containsKey('args')) {
        (arguments, clipped) = _arguments(frame['args']);
      }
      final tool = _Tool(
        '$cardPrefix-tool-${++_nextCard}',
        toolName,
        arguments,
        clipped,
        scope,
        fields,
      );
      _open[key] = tool;
      return _snapshot(tool);
    }
    if (existing == null || existing.name != toolName) {
      return omitted(active: true, scope: scope);
    }
    if (type == 'tool_execution_update') {
      return _snapshot(existing, update: true, result: frame['partialResult']);
    }
    final error = frame['isError'];
    if (!frame.containsKey('result') ||
        (frame.containsKey('isError') && error is! bool)) {
      return omitted(active: true, scope: scope);
    }
    _open.remove(key);
    _closed.add(key);
    if (_closed.length > _maxClosed) _closed.remove(_closed.first);
    return _snapshot(
      existing,
      update: true,
      status: error == true ? 'failed' : 'completed',
      result: frame['result'],
    );
  }

  static bool _validIdentity(Object? value) =>
      value is String &&
      value.isNotEmpty &&
      value.length <= _identityBytes &&
      jsonStringContentBytes(value) <= _identityBytes &&
      !_elision.hasMatch(value);

  static (Json?, bool) _arguments(Object? value) {
    final sink = _ArgumentPrefix(_argumentBytes);
    var clipped = false;
    try {
      _encoder.startChunkedConversion(sink).add(value);
    } on _PreviewFull {
      clipped = true;
    } on StackOverflowError {
      // A recursively nested argument can exceed the stringifier's stack.
      return (null, true);
    }
    final text = utf8.decode(sink.bytes.takeBytes(), allowMalformed: true);
    return (_text('Input: $text'), clipped || _elision.hasMatch(text));
  }

  static Json _text(String value) => {'type': 'text', 'text': value};

  static AgentEvent _snapshot(
    _Tool tool, {
    bool update = false,
    String status = 'in_progress',
    Object? result,
  }) {
    final args = tool.arguments;
    final content = <Json>[?args];
    var clipped = tool.clipped;
    var omitted = 0;
    if (update) {
      final blocks = result is Json ? result['content'] : null;
      if (blocks is! List<Object?>) {
        clipped = true;
      } else {
        var remaining = maxAgentEventBytes - _argumentBytes * 2 - 1024;
        const overhead = 32; // text block keys, discriminator and separator
        for (var i = 0; i < blocks.length; i++) {
          final block = blocks[i];
          if (block is! Json ||
              block['type'] != 'text' ||
              block['text'] is! String) {
            omitted++;
            continue;
          }
          if (remaining <= overhead) {
            omitted += blocks.length - i;
            break;
          }
          final text = block['text']! as String;
          final bounded = clampJsonString(
            text,
            (remaining - overhead).clamp(0, maxAgentToolItemBytes - overhead),
          );
          clipped |= bounded.length < text.length || _elision.hasMatch(bounded);
          content.add(_text(bounded));
          remaining -= jsonStringContentBytes(bounded) + overhead;
        }
      }
    }
    var event = AgentEvent.tool(
      toolCallId: tool.card,
      update: update,
      // A negotiated snapshot stands on its own: a child pane opened during
      // the call keeps no start event, so each update repeats the native
      // name and the normalized fields.
      title: update && tool.fields == null ? null : tool.name,
      status: status,
      content: content,
    );
    if (tool.fields case final fields?) {
      event = event.withFields({...fields, 'state': ompState(status)?.name});
    }
    if (!clipped && omitted == 0) return event;
    return AgentEvent.fromJson({
      ...event.toJson(),
      'contentTruncated': true,
      'truncated': true,
      if (omitted != 0) 'omittedItems': omitted,
    });
  }

  Iterable<AgentEvent> finish({String? scope}) sync* {
    for (final tool in _open.values) {
      if (scope != null && tool.scope != scope) continue;
      // Keep the last snapshot and do not assert a native outcome. A
      // negotiated update names the tool as every snapshot does, for a
      // child pane opened during the call; it carries no content, so the
      // output received before stays.
      final fields = tool.fields;
      final event = AgentEvent.tool(
        toolCallId: tool.card,
        update: true,
        title: fields == null ? null : tool.name,
        status: 'incomplete',
      );
      yield fields == null
          ? event
          : event.withFields({
              ...fields,
              'state': AgentToolState.incomplete.name,
            });
    }
  }

  void retireScope(String scope) {
    _open.removeWhere((_, tool) => tool.scope == scope);
    final prefix = '$scope\u0000';
    _closed.removeWhere((key) => key.startsWith(prefix));
    _notedScopes.remove(scope);
  }

  void reset() {
    _open.clear();
    _closed.clear();
    _notedScopes.clear();
    _noted = false;
    _notedIdle = false;
  }
}

final class _Tool {
  const _Tool(
    this.card,
    this.name,
    this.arguments,
    this.clipped,
    this.scope,
    this.fields,
  );
  final String card, name;
  final Json? arguments;
  final bool clipped;
  final String? scope;

  /// The normalized start fields, when negotiated.
  final Map<String, Object?>? fields;
}

final class _PreviewFull implements Exception {
  const _PreviewFull();
}

/// Throw from the chunked stringifier at the first byte past the bound.
final class _ArgumentPrefix implements Sink<List<int>> {
  _ArgumentPrefix(this.limit);
  final int limit;
  final bytes = BytesBuilder();

  @override
  void add(List<int> data) {
    final remaining = limit - bytes.length;
    if (data.length <= remaining) {
      bytes.add(data);
    } else {
      if (remaining != 0) bytes.add(data.sublist(0, remaining));
      throw const _PreviewFull();
    }
  }

  @override
  void close() {}
}
