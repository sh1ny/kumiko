import 'dart:async';
import 'dart:collection';

import 'package:host_protocol/host_protocol.dart';
import 'package:material_ui/material_ui.dart';

import 'agent_markdown.dart';
import 'agent_transcript.dart';

/// Maps retained transcript slices to a single lazy list of display rows.
/// A reply can occupy many storage slices without changing its Markdown scope.
class AgentTranscriptList extends StatefulWidget {
  const AgentTranscriptList({
    super.key,
    required this.rows,
    required this.literal,
    required this.visible,
    this.controller,
    this.listKey,
    this.markdownScheduler,
  });

  /// Entries interleaved with already-built, non-Markdown rows (e.g. headers).
  final List<Object> rows;
  final Widget Function(AgentTranscriptEntry) literal;
  final bool visible;
  final ScrollController? controller;
  final Key? listKey;
  final AgentMarkdownScheduler? markdownScheduler;

  @override
  State<AgentTranscriptList> createState() => _AgentTranscriptListState();
}

class _AgentTranscriptListState extends State<AgentTranscriptList> {
  static const _workerThreshold = 64 * 1024;
  static const _memoBudget = 8 * 1024 * 1024;
  Map<AgentTranscriptEntry, _Reply> _replies = {};
  bool _scheduled = false;
  int _visibility = 0;
  int _dispatch = 0;

  AgentMarkdownScheduler get _scheduler =>
      widget.markdownScheduler ?? AgentMarkdownScheduler.shared;

  @override
  void didUpdateWidget(AgentTranscriptList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.visible != oldWidget.visible) {
      _visibility++;
      if (!widget.visible) _scheduler.remove(this);
    }
  }

  @override
  void dispose() {
    _scheduler.remove(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final rows = widget.rows;
    final groups = <(int, Object)>[];
    final positions = <AgentTranscriptEntry, int>{};
    final replies = <AgentTranscriptEntry, _Reply>{};
    var count = 0;
    for (var index = 0; index < rows.length;) {
      final row = rows[index];
      if (row is AgentTranscriptEntry && row.kind == AgentEventKind.agentText) {
        final first = index++;
        while (index < rows.length &&
            _sameReply(rows[index - 1], rows[index])) {
          index++;
        }
        final reply = replies[row] = _replies[row] ?? _Reply(row);
        reply.update(rows, first, index);
        positions[row] = count;
        final atVisibleTail =
            index == rows.length &&
            (widget.controller?.hasClients != true ||
                widget.controller!.position.extentAfter <=
                    widget.controller!.position.viewportDimension);
        if (widget.visible &&
            (reply.mountedRows > 0 || atVisibleTail) &&
            reply.needsRender &&
            reply.bytes <= _workerThreshold) {
          _renderSmall(reply);
        }
        groups.add((count, reply));
        count += reply.rowCount;
      } else {
        if (row is AgentTranscriptEntry) positions[row] = count;
        groups.add((count++, row));
        index++;
      }
    }
    _replies = replies;
    if (widget.visible) _schedule();
    return ListView.builder(
      key: widget.listKey,
      controller: widget.controller,
      padding: const EdgeInsets.all(12),
      itemCount: count,
      findChildIndexCallback: (key) => switch (key) {
        _BlockKey(:final value) =>
          _replies[value.reply.first] == value.reply && value.index != null
              ? positions[value.reply.first]! + value.index!
              : null,
        _SourceKey(:final value) =>
          _replies[value.$1.first] == value.$1 &&
                  value.$1.blocks == null &&
                  value.$2 < value.$1.length
              ? positions[value.$1.first]! + value.$2
              : null,
        _EntryKey(:final value) => positions[value],
        _ => null,
      },
      itemBuilder: (_, index) {
        var lo = 0;
        var hi = groups.length;
        while (lo + 1 < hi) {
          final mid = (lo + hi) ~/ 2;
          if (groups[mid].$1 <= index) {
            lo = mid;
          } else {
            hi = mid;
          }
        }
        final (start, row) = groups[lo];
        if (row is _Reply) {
          final offset = index - start;
          final blocks = row.blocks;
          if (blocks != null && offset < blocks.length) {
            final block = blocks[offset];
            return _ActiveReplyRow(
              key: _BlockKey(block),
              reply: row,
              request: _schedule,
              child: block.widget,
            );
          }
          if (blocks == null && offset < row.length) {
            return _ActiveReplyRow(
              key: _SourceKey((row, offset)),
              reply: row,
              request: _schedule,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: SelectableText(row.sourceAt(offset)),
              ),
            );
          }
          return row.truncated
              ? const Text('truncated')
              : const SizedBox.shrink();
        }
        if (row is AgentTranscriptEntry) {
          return KeyedSubtree(key: _EntryKey(row), child: widget.literal(row));
        }
        return row as Widget;
      },
    );
  }

  void _schedule() {
    if (_scheduled || !mounted || !widget.visible) return;
    _scheduled = true;
    scheduleMicrotask(() {
      _scheduled = false;
      if (!mounted || !widget.visible) return;
      var rendered = false;
      var hasLarge = false;
      var cost = 0;
      for (final reply in _replies.values) {
        if (reply.mountedRows > 0 && reply.needsRender) {
          if (reply.bytes <= _workerThreshold) {
            _renderSmall(reply);
            rendered = true;
          } else {
            hasLarge = true;
          }
        }
        cost += reply.memoCost;
      }
      if (cost > _memoBudget) {
        for (final reply in _replies.values) {
          if (reply.mountedRows != 0 || reply.blocks == null) continue;
          cost -= reply.memoCost;
          reply.forget();
          rendered = true;
          if (cost <= _memoBudget) break;
        }
      }
      if (rendered) setState(() {});
      if (hasLarge) _scheduler.request(this, _renderNextLarge);
    });
  }

  void _renderSmall(_Reply reply) {
    try {
      reply.paint(reply.revision, parseAgentMarkdown(reply.text));
    } on Object {
      reply.failed(reply.revision);
    }
  }

  Future<void> _renderNextLarge() async {
    if (!mounted || !widget.visible) return;
    _Reply? chosen;
    for (final reply in _replies.values) {
      if (reply.mountedRows == 0 ||
          !reply.needsRender ||
          reply.bytes <= _workerThreshold) {
        continue;
      }
      if (chosen == null || reply.dispatched < chosen.dispatched) {
        chosen = reply;
      }
    }
    if (chosen == null) return;
    final reply = chosen;
    reply.dispatched = ++_dispatch;
    final revision = reply.revision;
    final epoch = _visibility;
    List<AgentMarkdownNode>? parsed;
    try {
      parsed = await _scheduler.parse(reply.text);
    } on Object {
      // Retain readable, selectable source on parser failure.
    }
    if (!mounted) return;
    if (widget.visible &&
        epoch == _visibility &&
        identical(_replies[reply.first], reply) &&
        reply.mountedRows > 0 &&
        revision > reply.painted) {
      setState(() {
        if (parsed == null) {
          reply.failed(revision);
        } else {
          reply.paint(revision, parsed);
        }
      });
    }
    _schedule();
  }
}

bool _sameReply(Object current, Object next) {
  if (current is! AgentTranscriptEntry ||
      next is! AgentTranscriptEntry ||
      next.kind != AgentEventKind.agentText ||
      current.fields['truncated'] == true) {
    return false;
  }
  final a = current.fields;
  final b = next.fields;
  return a['rootThreadId'] == b['rootThreadId'] &&
      a['threadId'] == b['threadId'] &&
      a['parentThreadId'] == b['parentThreadId'] &&
      a['viewToken'] == b['viewToken'];
}

final class _Reply {
  _Reply(this.first);
  final AgentTranscriptEntry first;
  List<Object> _rows = const [];
  int _start = 0, length = 0;
  int revision = 0, painted = -1, mountedRows = 0, dispatched = 0;
  int bytes = 0, memoCost = 0;
  bool truncated = false;
  (AgentTranscriptEntry, int, int, bool)? _identity;
  List<_Block>? blocks;

  bool get needsRender => revision > painted;
  int get rowCount =>
      (blocks?.length ?? length) +
      (truncated || blocks?.isEmpty == true ? 1 : 0);

  void update(List<Object> rows, int start, int end) {
    _rows = rows;
    _start = start;
    length = end - start;
    final tail = rows[end - 1] as AgentTranscriptEntry;
    truncated = tail.fields['truncated'] == true;
    final identity = (tail, tail.textBytes, length, truncated);
    if (_identity == identity) return;
    _identity = identity;
    revision++;
    bytes = 0;
    for (var i = start; i < end; i++) {
      bytes += (rows[i] as AgentTranscriptEntry).textBytes;
    }
  }

  String sourceAt(int offset) =>
      (_rows[_start + offset] as AgentTranscriptEntry).text;
  String get text {
    if (length == 1) return sourceAt(0);
    final source = StringBuffer();
    for (var i = 0; i < length; i++) {
      source.write(sourceAt(i));
    }
    return source.toString();
  }

  void paint(int revision, List<AgentMarkdownNode> document) {
    final old = blocks ?? const <_Block>[];
    final next = <_Block>[];
    final reusable = <AgentMarkdownNode, Queue<_Block>>{};
    var prefix = 0;
    while (prefix < old.length &&
        prefix < document.length &&
        old[prefix].node == document[prefix]) {
      next.add(old[prefix++]);
    }
    for (var i = prefix; i < old.length; i++) {
      final block = old[i];
      block.index = null;
      (reusable[block.node] ??= Queue()).add(block);
    }
    var cost = 0;
    for (var i = 0; i < document.length; i++) {
      final node = document[i];
      cost += node.cost;
      if (i < prefix) continue;
      final available = reusable[node];
      next.add(
        (available != null && available.isNotEmpty
              ? available.removeFirst()
              : _Block(this, node))
          ..index = i,
      );
    }
    painted = revision;
    memoCost = bytes + cost;
    blocks = next;
  }

  void failed(int revision) {
    forget();
    painted = revision;
  }

  void forget() {
    for (final block in blocks ?? const <_Block>[]) {
      block.index = null;
    }
    blocks = null;
    memoCost = 0;
    painted = -1;
  }
}

final class _Block {
  _Block(this.reply, this.node);
  final _Reply reply;
  final AgentMarkdownNode node;
  int? index;
  late final widget = AgentMarkdownBlock(node);
}

final class _BlockKey extends ValueKey<_Block> {
  const _BlockKey(super.value);
}

final class _SourceKey extends ValueKey<(_Reply, int)> {
  const _SourceKey(super.value);
}

final class _EntryKey extends ValueKey<AgentTranscriptEntry> {
  const _EntryKey(super.value);
}

/// Mounted rows keep their reply eligible for parse work. Offscreen replies
/// retain no work request, even if a visible reply in their pane keeps growing.
class _ActiveReplyRow extends StatefulWidget {
  const _ActiveReplyRow({
    required super.key,
    required this.reply,
    required this.request,
    required this.child,
  });
  final _Reply reply;
  final VoidCallback request;
  final Widget child;

  @override
  State<_ActiveReplyRow> createState() => _ActiveReplyRowState();
}

class _ActiveReplyRowState extends State<_ActiveReplyRow> {
  @override
  void initState() {
    super.initState();
    widget.reply.mountedRows++;
    widget.request();
  }

  @override
  void dispose() {
    widget.reply.mountedRows--;
    widget.request();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
