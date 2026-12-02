import 'dart:async';

import 'package:host_protocol/host_protocol.dart';

import 'agent_transcript.dart';

typedef AgentBatchTimerFactory = Timer Function(Duration, void Function());

/// One ingress batch per data channel. It has no dependency on a widget,
/// frame scheduling or credit, and reaches the transcript only at admission.
final class AgentTextIngress {
  AgentTextIngress(this._emit, {required this.startTimer});

  static const _limit = 64 * 1024;
  final void Function(AgentEvent, int?) _emit;
  final AgentBatchTimerFactory startTimer;
  AgentEvent? _first;
  StringBuffer? _continued;
  int _bytes = 0;
  Timer? _timer;

  void add(AgentEvent event) {
    if ((event.kind != AgentEventKind.agentText &&
            event.kind != AgentEventKind.thought) ||
        event.truncated) {
      flush();
      _emit(event, null);
      return;
    }
    final text = event.text!;
    final size = transcriptTextBytes(text);
    if (size >= _limit) {
      flush();
      _emit(event, size);
      return;
    }
    final first = _first;
    if (first != null &&
        first.kind == event.kind &&
        first.rootThreadId == event.rootThreadId &&
        first.threadId == event.threadId &&
        first.parentThreadId == event.parentThreadId &&
        first.viewToken == event.viewToken &&
        _bytes + size <= _limit) {
      (_continued ??= StringBuffer(first.text!)).write(text);
      _bytes += size;
      if (_bytes == _limit) flush();
      return;
    }
    flush();
    _first = event;
    _bytes = size;
    _timer = startTimer(const Duration(milliseconds: 16), flush);
  }

  void flush() {
    final first = _first;
    if (first == null) return;
    final continued = _continued;
    final bytes = _bytes;
    discard();
    final event = continued == null
        ? first
        : AgentEvent.fromJson({
            ...first.toJson(),
            'text': continued.toString(),
          }, allowOmpChildEvents: true);
    _emit(event, bytes);
  }

  void discard() {
    _timer?.cancel();
    _timer = null;
    _first = null;
    _continued = null;
    _bytes = 0;
  }
}
