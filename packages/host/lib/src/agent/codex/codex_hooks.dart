import 'dart:convert';

import 'package:host_protocol/host_protocol.dart';

const _hookEvents = {
  'preModelRequest',
  'postModelRequest',
  'preToolUse',
  'permissionRequest',
  'postToolUse',
  'preCompact',
  'postCompact',
  'sessionStart',
  'sessionEnd',
  'userPromptSubmit',
  'subagentStart',
  'subagentStop',
  'stop',
  'interrupt',
};

final class CodexHookNotice {
  const CodexHookNotice._(this.threadId, this.turnId, this.line);

  final String threadId;
  final String? turnId;
  final CodexHookLine line;

  int get reservedBytes =>
      256 +
      jsonStringContentBytes(threadId) +
      (turnId == null ? 0 : jsonStringContentBytes(turnId!)) +
      jsonStringContentBytes(line.runId) +
      (line.message == null ? 0 : jsonStringContentBytes(line.message!));

  static CodexHookNotice? parse(String method, Object? raw) {
    if (raw is! Json || raw['run'] is! Json) return null;
    final run = raw['run']! as Json;
    final id = run['id'];
    final event = run['eventName'];
    final thread = _correlationId(raw['threadId']);
    final turn = _correlationId(raw['turnId']);
    if (id is! String ||
        id.isEmpty ||
        id.length > 256 ||
        utf8.encode(id).length > 256 ||
        event is! String ||
        event.isEmpty ||
        thread == null ||
        (raw['turnId'] != null && turn == null) ||
        (turn == null && (event == 'userPromptSubmit' || event == 'stop'))) {
      return null;
    }
    final status = switch ((method, run['status'])) {
      ('hook/started', 'running') => CodexHookStatus.running,
      ('hook/completed', 'completed') => CodexHookStatus.completed,
      ('hook/completed', 'failed') => CodexHookStatus.failed,
      ('hook/completed', 'blocked') => CodexHookStatus.blocked,
      ('hook/completed', 'stopped') => CodexHookStatus.stopped,
      _ => null,
    };
    final start = run['startedAt'];
    final duration = run['durationMs'];
    final message = run['statusMessage'];
    if (status == null ||
        !_validTime(start) ||
        !_validTime(duration) ||
        (message != null && message is! String)) {
      return null;
    }
    return CodexHookNotice._(
      thread,
      event == 'sessionStart' ? null : turn,
      CodexHookLine(
        runId: id,
        event: _hookEvents.contains(event) ? event : 'other',
        status: status,
        startedAt: start as int?,
        durationMs: duration as int?,
        message: message is String ? clampJsonString(message, 1024) : null,
      ),
    );
  }

  static String? _correlationId(Object? value) =>
      value is String &&
          value.isNotEmpty &&
          value.length <= 4096 &&
          jsonStringContentBytes(value) <= 4096
      ? value
      : null;

  static bool _validTime(Object? value) =>
      value == null || (value is int && value >= 0);
}

final class CodexHookSnapshot {
  const CodexHookSnapshot(
    this.group,
    this.turnId,
    this.runs,
    this.omitted,
    this.saturated,
  );

  final CodexHookGroup group;
  final String? turnId;
  final List<CodexHookLine> runs;
  final int omitted;
  final bool saturated;
}

/// The driver admits only root hooks, waiting for root verification and then
/// for a matching turn answer. Each group stores 32 runs and counts 256 IDs;
/// ordering and terminal-state monotonicity apply while a run is stored. The
/// turn survives completion until another turn is sent; omitted is identities
/// seen minus shown runs. Dirty groups coalesce to their latest snapshots.
final class CodexHookLines {
  final _session = _HookGroup(CodexHookGroup.session);
  final _turn = _HookGroup(CodexHookGroup.turn);

  void accept(CodexHookNotice notice) {
    final turn = notice.turnId;
    if (turn == null) {
      _session.accept(notice.line);
    } else {
      _turn.turnId = turn;
      _turn.accept(notice.line);
    }
  }

  void nextTurn() => _turn.reset();
  CodexHookSnapshot? take() => _turn.take() ?? _session.take();
}

final class _HookGroup {
  _HookGroup(this.group);

  final CodexHookGroup group;
  String? turnId;
  final _seen = <String>{};
  final _runs = <String, CodexHookLine>{};
  bool _dirty = false;
  bool _saturated = false;

  void accept(CodexHookLine line) {
    final id = line.runId;
    if (_seen.length < 256) {
      if (_seen.add(id)) _dirty = true;
    } else if (!_seen.contains(id) && !_saturated) {
      _saturated = true;
      _dirty = true;
    }
    final previous = _runs[id];
    if (previous != null) {
      if (previous.status != CodexHookStatus.running ||
          line.status == CodexHookStatus.running) {
        return;
      }
      _runs.remove(id); // Terminal entries are ordered by completion.
    } else if (_runs.length == 32) {
      final oldest = _runs.values
          .where((run) => run.status != CodexHookStatus.running)
          .firstOrNull;
      if (oldest == null) return;
      _runs.remove(oldest.runId);
    }
    _runs[id] = line;
    _dirty = true;
  }

  void reset() {
    if (_runs.isEmpty && _seen.isEmpty) return;
    _runs.clear();
    _seen.clear();
    _saturated = false;
    _dirty = true;
  }

  CodexHookSnapshot? take() {
    if (!_dirty) return null;
    _dirty = false;
    final running = _runs.values.where(
      (run) => run.status == CodexHookStatus.running,
    );
    final shown = running.take(16).toList();
    if (shown.length < 16) {
      final completed = _runs.values
          .where((run) => run.status != CodexHookStatus.running)
          .toList();
      shown.addAll(completed.reversed.take(16 - shown.length));
    }
    return CodexHookSnapshot(
      group,
      turnId,
      shown,
      _seen.length - shown.length,
      _saturated,
    );
  }
}
