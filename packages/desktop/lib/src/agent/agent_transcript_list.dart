import 'dart:async';
import 'dart:collection';
import 'dart:math' show max;

import 'package:flutter/rendering.dart'
    show RenderAbstractViewport, ScrollDirection;
import 'package:flutter/services.dart'
    show KeyDownEvent, KeyRepeatEvent, LogicalKeyboardKey;
import 'package:host_protocol/host_protocol.dart';
import 'package:material_ui/material_ui.dart';

import '../layout_geometry.dart';
import '../theme/focus_outline.dart';
import '../theme/kumiko_theme.dart';
import 'agent_fold_state.dart';
import 'agent_markdown.dart';
import 'agent_transcript_blocks.dart' show AgentStackSegment;
import 'agent_transcript.dart';

/// Maps retained transcript slices to a single lazy list of display rows.
/// A reply can occupy many storage slices without changing its Markdown scope.
///
/// The list's top padding sits outside the scrolled area: a fixed gap and a
/// one-pixel rule above the viewport, which clips rows at its own top edge so
/// a half-scrolled row is cut at the rule and never drawn against the header
/// lines above it. Inside, the list keeps horizontal and bottom padding only.
///
/// With [folds], opening or folding one item keeps its header at the same
/// screen position, and toggling every item keeps the topmost item whose top
/// is visible in place (or the item under the top edge at its offset), as far
/// as the scroll range allows; a list following the latest output keeps
/// following it.
class AgentTranscriptList extends StatefulWidget {
  const AgentTranscriptList({
    super.key,
    required this.rows,
    required this.literal,
    required this.visible,
    required this.logicalLines,
    this.listKey,
    this.markdownScheduler,
    this.folds,
  });

  /// Entries interleaved with already-built, non-Markdown rows (e.g. headers).
  final List<Object> rows;
  final Widget Function(AgentTranscriptEntry) literal;
  final bool visible;
  final int logicalLines;
  final Key? listKey;
  final AgentMarkdownScheduler? markdownScheduler;

  /// The chat's fold state, whose changes the list anchors.
  final AgentFoldState? folds;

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
  final _scroll = ScrollController();
  late final _focus = FocusNode(
    debugLabel: widget.listKey is ValueKey<String>
        ? (widget.listKey! as ValueKey<String>).value
        : 'Child transcript',
  );
  final _activeRows = <Key, BuildContext>{};
  Map<AgentTranscriptEntry, int> _positions = {};

  /// List indexes of the keyed widget rows in the last build.
  Map<Key, int> _widgetRows = {};
  (Key, double)? _anchor;
  bool _pinned = true, _reading = false, _capture = false, _afterLayout = false;
  int _seen = 0;
  static const _bottomTolerance = 1.0;

  AgentMarkdownScheduler get _scheduler =>
      widget.markdownScheduler ?? AgentMarkdownScheduler.shared;

  @override
  void initState() {
    super.initState();
    widget.folds?.addListener(_foldChanged);
  }

  @override
  void didUpdateWidget(AgentTranscriptList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(widget.folds, oldWidget.folds)) {
      oldWidget.folds?.removeListener(_foldChanged);
      widget.folds?.addListener(_foldChanged);
    }
    if (widget.visible != oldWidget.visible) {
      _visibility++;
      if (!widget.visible) {
        _reading = false;
        _scheduler.remove(this);
      }
    }
  }

  @override
  void dispose() {
    widget.folds?.removeListener(_foldChanged);
    _scheduler.remove(this);
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = KumikoTheme.of(context);
    final rows = widget.rows;
    final groups = <(int, Object)>[];
    final positions = <AgentTranscriptEntry, int>{};
    final replies = <AgentTranscriptEntry, _Reply>{};
    final widgetRows = <Key, int>{};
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
        final atVisibleTail = index == rows.length && _pinned;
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
        if (row is Widget && row.key != null) widgetRows[row.key!] = count;
        groups.add((count++, row));
        index++;
      }
    }
    _replies = replies;
    _positions = positions;
    _widgetRows = widgetRows;
    if (widget.visible) {
      _schedule();
      _afterTranscriptLayout();
    }
    return Focus(
      focusNode: _focus,
      onKeyEvent: _keyboardScroll,
      child: FocusEdge(
        node: _focus,
        child: NotificationListener<ScrollMetricsNotification>(
          onNotification: (event) {
            if (event.depth == 0) _afterTranscriptLayout();
            return false;
          },
          child: NotificationListener<ScrollNotification>(
            onNotification: _observeScroll,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(height: theme.spacing.sm),
                    Container(
                      key: const Key('agent-transcript-edge'),
                      height: theme.spacing.hairline,
                      color: theme.edges.subtle,
                    ),
                    Expanded(child: _list(groups, positions, count, theme)),
                  ],
                ),
                if (!_pinned)
                  Align(
                    alignment: Alignment.bottomCenter,
                    child: Padding(
                      padding: EdgeInsets.only(bottom: theme.spacing.md),
                      child: _jumpButton(theme),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// The transcript is one column at most [LayoutGeometry.agentColumn]
  /// wide, centred: a wider pane adds margin, not line length (design D12).
  Widget _list(
    List<(int, Object)> groups,
    Map<AgentTranscriptEntry, int> positions,
    int count,
    KumikoTheme theme,
  ) => LayoutBuilder(
    builder: (context, box) {
      final space = theme.spacing;
      final side = max(
        space.xl,
        (box.maxWidth - LayoutGeometry.agentColumn) / 2,
      );
      return ListView.builder(
        key: widget.listKey,
        controller: _scroll,
        padding: EdgeInsets.fromLTRB(side, space.xl, side, space.xl),
        clipBehavior: Clip.hardEdge,
        itemCount: count,
        findChildIndexCallback: _indexOf,
        itemBuilder: (_, index) => _row(groups, index, theme),
      );
    },
  );

  Widget _row(List<(int, Object)> groups, int index, KumikoTheme theme) {
    final space = theme.spacing;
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
    // Agent prose: its own role, at most [LayoutGeometry.agentProse] wide.
    Widget prose(Widget child) => Padding(
      padding: EdgeInsets.only(bottom: space.blockGap),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: LayoutGeometry.agentProse,
          ),
          child: DefaultTextStyle.merge(
            style: theme.typography.agent.prose.copyWith(
              color: theme.text.primary,
            ),
            child: child,
          ),
        ),
      ),
    );
    if (row is _Reply) {
      final offset = index - start;
      final blocks = row.blocks;
      if (blocks != null && offset < blocks.length) {
        final block = blocks[offset];
        return _ActiveReplyRow(
          key: _BlockKey(block),
          reply: row,
          owner: this,
          child: prose(block.widget),
        );
      }
      if (blocks == null && offset < row.length) {
        return _ActiveReplyRow(
          key: _SourceKey((row, offset)),
          reply: row,
          owner: this,
          child: prose(SelectableText(row.sourceAt(offset))),
        );
      }
      return _ActiveReplyRow(
        key: _ReplyStatusKey(row),
        reply: row,
        owner: this,
        child: row.renderFailed
            ? prose(
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Markdown could not be rendered. Showing plain text.',
                    ),
                    if (row.truncated) const Text('truncated'),
                  ],
                ),
              )
            : row.truncated
            ? prose(const Text('truncated'))
            : const SizedBox.shrink(),
      );
    }
    if (row is AgentTranscriptEntry && _placeholder(row)) {
      return _ActiveReplyRow(
        key: _EntryKey(row),
        owner: this,
        child: widget.literal(row),
      );
    }
    if (row is AgentTranscriptEntry) {
      var child = widget.literal(row);
      var bottom = space.blockGap;
      // Consecutive tool and thinking items share one surface.
      if (_stacked(row)) {
        final last = !_stacked(_neighbour(groups, lo, 1));
        child = AgentStackSegment(
          first: !_stacked(_neighbour(groups, lo, -1)),
          last: last,
          child: child,
        );
        if (!last) bottom = 0;
      }
      // A user message starts a turn: turns sit further apart than blocks.
      final top =
          row.kind == AgentEventKind.user && _neighbour(groups, lo, -1) != null
          ? space.turnGap - space.blockGap
          : 0.0;
      return _ActiveReplyRow(
        key: _EntryKey(row),
        owner: this,
        child: Padding(
          padding: EdgeInsets.only(top: top, bottom: bottom),
          child: child,
        ),
      );
    }
    final built = row as Widget;
    if (_placeholder(built)) return built;
    final spaced = Padding(
      padding: EdgeInsets.only(bottom: space.blockGap),
      child: built,
    );
    // A keyed row is one the reading anchor can hold, like an entry.
    if (built.key case final key?) {
      return _ActiveReplyRow(
        key: _WidgetRowKey(key),
        owner: this,
        child: spaced,
      );
    }
    return spaced;
  }

  /// A row that draws nothing: a stand-in for an entry the view leaves out,
  /// or a normal turn end. It takes no gap and is no one's neighbour.
  static bool _placeholder(Object row) =>
      (row is SizedBox && row.key == null) ||
      (row is AgentTranscriptEntry &&
          row.kind == AgentEventKind.turn &&
          row.fields['stopReason'] == 'end_turn');

  /// The nearest row before ([step] -1) or after ([step] 1) the row group at
  /// [at], placeholders skipped; null at either end.
  static Object? _neighbour(List<(int, Object)> groups, int at, int step) {
    for (var i = at + step; i >= 0 && i < groups.length; i += step) {
      final row = groups[i].$2;
      if (!_placeholder(row)) return row;
    }
    return null;
  }

  static bool _stacked(Object? row) =>
      row is AgentTranscriptEntry &&
      row.permission == null &&
      row.fields['parentThreadId'] == null &&
      const {
        AgentEventKind.tool,
        AgentEventKind.toolUpdate,
        AgentEventKind.thought,
        AgentEventKind.notice,
      }.contains(row.kind);

  Widget _jumpButton(KumikoTheme theme) {
    final unread = widget.logicalLines - _seen;
    return OutlinedButton(
      style: floatingControl(theme),
      onPressed: () {
        _resume();
        _focus.requestFocus();
      },
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.keyboard_arrow_down, size: theme.spacing.lg),
          SizedBox(width: theme.spacing.xs),
          // A split pane in a 600 px centre is under 300 px wide: the
          // label shortens rather than overflowing the button.
          const Flexible(
            child: Text(
              'Jump to latest',
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (unread > 0) ...[
            SizedBox(width: theme.spacing.sm),
            Text('$unread new', style: TextStyle(color: theme.accent)),
          ],
        ],
      ),
    );
  }

  void _foldChanged() {
    if (!mounted) return;
    if (!_pinned && _scroll.hasClients) {
      final position = _scroll.position;
      final toggled = widget.folds?.lastToggled;
      final key = toggled == null ? null : _EntryKey(toggled);
      final top = key == null ? null : _topOf(_activeRows[key]);
      if (key != null && top != null) {
        _anchor = (key, top - position.pixels);
      } else {
        _captureReadingAnchor(position);
      }
      _capture = false;
    }
    setState(() {});
    _afterTranscriptLayout();
  }

  /// The topmost row whose top is visible, of any kind; when no row top is
  /// visible, the row under the top edge with its negative offset.
  void _captureReadingAnchor(ScrollPosition position) {
    (Key, double)? topmost, under;
    for (final entry in _activeRows.entries) {
      final top = _topOf(entry.value);
      final box = entry.value.findRenderObject();
      if (top == null || box is! RenderBox) continue;
      final offset = top - position.pixels;
      if (offset >= 0 && offset < position.viewportDimension) {
        if (topmost == null || offset < topmost.$2) {
          topmost = (entry.key, offset);
        }
      } else if (offset < 0 && offset + box.size.height > 0) {
        under = (entry.key, offset);
      }
    }
    _anchor = topmost ?? under ?? _anchor;
  }

  void _resume() {
    setState(() {
      _pinned = true;
      _anchor = null;
      _capture = false;
    });
    _afterTranscriptLayout();
  }

  void _userMoved(ScrollMetrics metrics) {
    if (metrics.extentAfter <= _bottomTolerance) {
      if (!_pinned) _resume();
    } else {
      if (_pinned) {
        setState(() {
          _pinned = false;
          _seen = widget.logicalLines;
        });
      }
      _capture = true;
      _afterTranscriptLayout();
    }
  }

  bool _observeScroll(ScrollNotification event) {
    if (event.depth != 0 || !widget.visible) return false;
    if (event is UserScrollNotification) {
      _reading = event.direction != ScrollDirection.idle;
    } else if (event is ScrollUpdateNotification &&
        (_reading || event.dragDetails != null)) {
      _userMoved(event.metrics);
    }
    return false;
  }

  KeyEventResult _keyboardScroll(FocusNode node, KeyEvent event) {
    if (!node.hasPrimaryFocus ||
        !_scroll.hasClients ||
        (event is! KeyDownEvent && event is! KeyRepeatEvent)) {
      return KeyEventResult.ignored;
    }
    final position = _scroll.position;
    final target = switch (event.logicalKey) {
      LogicalKeyboardKey.arrowUp => position.pixels - 40,
      LogicalKeyboardKey.arrowDown => position.pixels + 40,
      LogicalKeyboardKey.pageUp => position.pixels - position.viewportDimension,
      LogicalKeyboardKey.pageDown =>
        position.pixels + position.viewportDimension,
      LogicalKeyboardKey.home => position.minScrollExtent,
      LogicalKeyboardKey.end => position.maxScrollExtent,
      _ => null,
    };
    if (target == null) return KeyEventResult.ignored;
    position.jumpTo(
      target.clamp(position.minScrollExtent, position.maxScrollExtent),
    );
    _userMoved(position);
    return KeyEventResult.handled;
  }

  void _afterTranscriptLayout() {
    if (_afterLayout || !mounted || !widget.visible) return;
    _afterLayout = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _afterLayout = false;
      if (!mounted || !widget.visible || !_scroll.hasClients) return;
      final position = _scroll.position;
      if (!position.hasContentDimensions) return;
      if (_pinned) {
        if (position.extentAfter > _bottomTolerance) {
          position.jumpTo(position.maxScrollExtent);
        }
      } else if (_capture) {
        _capture = false;
        _captureAnchor(position);
      } else if (_anchor case (final key, final offset)) {
        final row = _activeRows[key];
        final top = _topOf(row);
        if (top != null) {
          final target = (top - offset).clamp(
            position.minScrollExtent,
            position.maxScrollExtent,
          );
          if ((target - position.pixels).abs() > _bottomTolerance) {
            position.jumpTo(target);
          }
          // An anchor out of view once its offset applies (a tall item
          // folded far below its header) is retired: kept, it would leave
          // the lazy list's cache and be sought back. The rows now in view
          // anchor instead.
          final box = row?.findRenderObject();
          final height = box is RenderBox ? box.size.height : 0.0;
          if (top + height <= position.pixels ||
              top >= position.pixels + position.viewportDimension) {
            _capture = true;
            _afterTranscriptLayout();
          }
        } else if (_indexOf(key) case final index?) {
          _seekAnchor(position, index);
        } else if (!_anchorRetained(key)) {
          position.jumpTo(position.minScrollExtent);
          _captureAnchor(position);
        }
      }
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  static double? _topOf(BuildContext? context) {
    final box = context?.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return null;
    return RenderAbstractViewport.maybeOf(box)
        ?.getOffsetToReveal(box, 0)
        .offset;
  }

  void _captureAnchor(ScrollPosition position) {
    (Key, double)? first;
    for (final entry in _activeRows.entries) {
      final top = _topOf(entry.value);
      final box = entry.value.findRenderObject();
      if (top == null ||
          box is! RenderBox ||
          top + box.size.height <= position.pixels ||
          top >= position.pixels + position.viewportDimension) {
        continue;
      }
      final offset = top - position.pixels;
      if (first == null || offset < first.$2) first = (entry.key, offset);
    }
    _anchor = first;
  }

  bool _anchorRetained(Key key) => switch (key) {
    _EntryKey(:final value) => _positions.containsKey(value),
    _BlockKey(:final value) => _replies.containsKey(value.reply.first),
    _SourceKey(:final value) => _replies.containsKey(value.$1.first),
    _ReplyStatusKey(:final value) => _replies.containsKey(value.first),
    _WidgetRowKey(:final value) => _widgetRows.containsKey(value),
    _ => false,
  };

  /// The list index of a row [key] in the last build, or null when the row
  /// is no longer in the transcript.
  int? _indexOf(Key key) => switch (key) {
    _BlockKey(:final value) =>
      _replies[value.reply.first] == value.reply && value.index != null
          ? _positions[value.reply.first]! + value.index!
          : null,
    _SourceKey(:final value) =>
      _replies[value.$1.first] == value.$1 &&
              value.$1.blocks == null &&
              value.$2 < value.$1.length
          ? _positions[value.$1.first]! + value.$2
          : null,
    _ReplyStatusKey(:final value) =>
      _replies[value.first] == value && value.hasStatusRow
          ? _positions[value.first]! + value.rowCount - 1
          : null,
    _EntryKey(:final value) => _positions[value],
    _WidgetRowKey(:final value) => _widgetRows[value],
    _ => null,
  };

  /// Moves the view toward the anchor row at [index], whose row a layout
  /// change disposed: past every mounted row on the anchor's side, so the
  /// next layout mounts rows nearer to it. Each step runs after a layout
  /// until the anchor is mounted and the offset correction applies.
  void _seekAnchor(ScrollPosition position, int index) {
    double? below, above;
    for (final entry in _activeRows.entries) {
      final at = _indexOf(entry.key);
      final top = _topOf(entry.value);
      final box = entry.value.findRenderObject();
      if (at == null || top == null || box is! RenderBox) continue;
      if (at < index) {
        final bottom = top + box.size.height;
        if (below == null || bottom > below) below = bottom;
      } else if (above == null || top < above) {
        above = top;
      }
    }
    final target =
        (below ?? (above ?? position.pixels) - position.viewportDimension)
            .clamp(position.minScrollExtent, position.maxScrollExtent);
    // At an end of the range the anchor is as near as the view can get.
    if ((target - position.pixels).abs() <= _bottomTolerance) return;
    position.jumpTo(target);
    _afterTranscriptLayout();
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
  bool truncated = false, renderFailed = false;
  (AgentTranscriptEntry, int, int, bool)? _identity;
  List<_Block>? blocks;

  bool get needsRender => revision > painted;
  bool get hasStatusRow => truncated || renderFailed || blocks?.isEmpty == true;
  int get rowCount => (blocks?.length ?? length) + (hasStatusRow ? 1 : 0);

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
    renderFailed = false;
    memoCost = bytes + cost;
    blocks = next;
  }

  void failed(int revision) {
    forget();
    painted = revision;
    renderFailed = true;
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

final class _ReplyStatusKey extends ValueKey<_Reply> {
  const _ReplyStatusKey(super.value);
}

/// A row supplied as a widget with its own key.
final class _WidgetRowKey extends ValueKey<Key> {
  const _WidgetRowKey(super.value);
}

final class _EntryKey extends ValueKey<AgentTranscriptEntry> {
  const _EntryKey(super.value);
}

/// Mounted rows keep their reply eligible for parse work. Offscreen replies
/// retain no work request, even if a visible reply in their pane keeps growing.
class _ActiveReplyRow extends StatefulWidget {
  const _ActiveReplyRow({
    required super.key,
    this.reply,
    required this.owner,
    required this.child,
  });
  final _Reply? reply;
  final _AgentTranscriptListState owner;
  final Widget child;

  @override
  State<_ActiveReplyRow> createState() => _ActiveReplyRowState();
}

class _ActiveReplyRowState extends State<_ActiveReplyRow> {
  @override
  void initState() {
    super.initState();
    widget.owner._activeRows[widget.key!] = context;
    if (widget.reply case final reply?) {
      reply.mountedRows++;
      widget.owner._schedule();
    }
  }

  @override
  void dispose() {
    widget.owner._activeRows.remove(widget.key!);
    if (widget.reply case final reply?) {
      reply.mountedRows--;
      widget.owner._schedule();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
