import 'package:flutter/foundation.dart' show listEquals;
import 'package:host_protocol/host_protocol.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/kumiko_theme.dart';
import 'agent_fold_state.dart';
import 'agent_transcript.dart';

/// The header of a foldable item; tests and anchoring find it by its entry.
final class AgentFoldHeaderKey extends ValueKey<AgentTranscriptEntry> {
  const AgentFoldHeaderKey(super.value);
}

/// The status mark of a tool line, keyed by its normalized state, or
/// `neutral` for an event without one.
Key agentToolMarkKey(String state) => Key('agent-tool-mark-$state');

const _categoryVerbs = {
  'read': 'Read',
  'edit': 'Edit',
  'write': 'Write',
  'run': 'Run',
  'search': 'Search',
  'fetch': 'Fetch',
  'agent': 'Agent',
};

/// The verb of a tool line: the shared verb of its category, else the host's
/// own verb (an MCP `server.tool` or a tool's own name), else none.
///
/// The host sends its own verb only with category mcp or other. A call that
/// starts as other and is later recognized keeps that first verb in its
/// merged fields, so the shared verb takes precedence.
String? agentToolVerb(Json fields) =>
    _categoryVerbs[fields['category']] ?? fields['verb'] as String?;

/// A tool call from any runtime: one header line, then its preview when
/// folded or all its received output and input when open.
class AgentToolBlock extends StatelessWidget {
  const AgentToolBlock({super.key, required this.entry, required this.folds});

  final AgentTranscriptEntry entry;
  final AgentFoldState folds;

  @override
  Widget build(BuildContext context) {
    final theme = KumikoTheme.of(context);
    final fields = entry.fields;
    final state = fields['state'] as String?;
    final open = folds.isOpen(entry);
    final declined = state == 'declined';
    final title = fields['title'] as String? ?? '';
    final verb = agentToolVerb(fields);
    // Without a subject the title stands in, unless it only repeats the verb.
    final subject =
        fields['subject'] as String? ??
        (title.toLowerCase() == verb?.toLowerCase() ? '' : title);
    final preview = entry.preview;
    final mono = theme.typography.mono;
    final failure = theme.status.error.foreground;
    final summary = <InlineSpan>[];
    void part(String text, {Color? color}) {
      if (summary.isNotEmpty) summary.add(const TextSpan(text: ' · '));
      summary.add(
        TextSpan(
          text: text,
          style: TextStyle(color: color),
        ),
      );
    }

    // Whether the header gives the received-line count: diff counts take
    // its place, and the folded body then says what it hides.
    var counted = false;
    if (declined) {
      part('Declined');
    } else {
      final added = fields['linesAdded'] as int?;
      final removed = fields['linesRemoved'] as int?;
      if (added != null || removed != null) {
        // Only the counts the agent reported: a missing one is not a zero.
        part(
          [
            if (added != null) '+$added',
            if (removed != null) '−$removed',
          ].join(' '),
        );
      } else if (state != 'running' || preview.lines > 0) {
        counted = true;
        part(preview.lines == 1 ? '1 line' : '${preview.lines} lines');
      }
      final files = entry.files;
      if (files > 1) {
        part(files == 2 ? '1 more file' : '${files - 1} more files');
      }
      if (fields['exitCode'] case final int code) {
        part('exit $code', color: code == 0 ? null : failure);
      }
    }
    // The verb and subject ellipsize on their own, so a long command or path
    // never hides the summary: it keeps its width, up to the whole line.
    final name = Text.rich(
      TextSpan(
        children: [
          if (verb != null)
            TextSpan(text: verb, style: theme.typography.strong),
          if (subject.isNotEmpty)
            TextSpan(text: verb == null ? subject : ' $subject'),
        ],
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
    final header = summary.isEmpty
        ? name
        : LayoutBuilder(
            builder: (context, box) => Row(
              children: [
                Flexible(child: name),
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: box.maxWidth),
                  child: Text.rich(
                    TextSpan(
                      style: TextStyle(color: theme.text.muted),
                      children: [
                        const TextSpan(text: '  '),
                        ...summary,
                      ],
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          );
    final unified = fields['diffFormat'] == 'unified';
    final body = <Widget>[];
    // A declined call has no output to show, but opening it still shows
    // what was asked for: its input and locations.
    if (open) {
      body.addAll(
        _open(theme, fields, title, subject, verb, unified, output: !declined),
      );
    }
    if (!declined) {
      if (!open) {
        final lines = agentPreviewLines(entry);
        for (final line in lines) {
          body.add(_line(theme, entry, line, unified));
        }
        final hidden = preview.lines - lines.length;
        if (hidden > 0 && (lines.isNotEmpty || !counted)) {
          body.add(
            Text(
              hidden == 1 ? '1 more line hidden' : '$hidden more lines hidden',
              key: const Key('agent-tool-hidden'),
              style: TextStyle(color: theme.text.muted),
            ),
          );
        }
        // Notes are not output: they show whole, apart from the preview.
        for (final item in (fields['content'] as List? ?? const [])) {
          if (item case {'type': 'note', 'text': final String note}) {
            body.add(Text(note, style: TextStyle(color: theme.text.muted)));
          }
        }
      }
      // Content and locations are cut independently. An aggregate mark with
      // neither reason is content loss.
      final locationsCut = fields['locationsTruncated'] == true;
      final contentCut =
          fields['contentTruncated'] == true ||
          (fields['truncated'] == true && !locationsCut);
      if (contentCut) {
        body.add(
          Text(
            switch (fields['omittedItems']) {
              final int omitted => 'Output was cut · $omitted items omitted',
              _ => 'Output was cut',
            },
            key: const Key('agent-tool-cut'),
            style: TextStyle(color: theme.text.muted),
          ),
        );
      }
    }
    if (fields['locationsTruncated'] == true && (open || !declined)) {
      body.add(
        Text(
          'Locations were cut',
          key: const Key('agent-tool-locations-cut'),
          style: TextStyle(color: theme.text.muted),
        ),
      );
    }
    return Padding(
      padding: EdgeInsets.only(bottom: theme.spacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AgentFoldHeader(
            entry: entry,
            folds: folds,
            mark: _mark(theme, state),
            child: header,
          ),
          if (body.isNotEmpty)
            Padding(
              padding: EdgeInsets.only(left: theme.spacing.indent),
              child: DefaultTextStyle.merge(
                style: mono,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: body,
                ),
              ),
            ),
        ],
      ),
    );
  }

  List<Widget> _open(
    KumikoTheme theme,
    Json fields,
    String title,
    String subject,
    String? verb,
    bool unified, {
    required bool output,
  }) {
    final muted = TextStyle(color: theme.text.muted);
    // The runtime's own tool name, when the line shows another one. A title
    // that only repeats the verb, the subject or the whole line is left out,
    // unless the line shows the title itself as its subject: the header
    // ellipsizes it, so the full title is kept here to read and copy.
    final name = title.toLowerCase();
    final shown =
        title.isNotEmpty &&
        ((fields['subject'] == null && subject.isNotEmpty) ||
            (name != subject.toLowerCase() &&
                name != verb?.toLowerCase() &&
                name != '$verb $subject'.toLowerCase()));
    return [
      if (shown)
        SelectableText(
          title,
          key: const Key('agent-tool-native-name'),
          style: muted,
        ),
      if (output)
        for (final item in (fields['content'] as List? ?? const []))
          if (item is Map)
            ..._item(
              theme,
              item.cast<String, Object?>(),
              unified,
              legacyCut: agentLegacyCut(fields),
            ),
      if (fields['input'] case final List<Object?> input) ...[
        Text('Input', style: muted),
        for (final value in input)
          if (value is Map)
            SelectableText('${value['name']}: ${value['value']}'),
        if (fields['inputClipped'] == true) Text('Input clipped', style: muted),
      ],
      for (final location in (fields['locations'] as List? ?? const []))
        if (location is Map)
          SelectableText(
            '${location['path']}${location['line'] == null ? '' : ':${location['line']}'}',
            style: muted,
          ),
    ];
  }

  Iterable<Widget> _item(
    KumikoTheme theme,
    Json item,
    bool unified, {
    required bool legacyCut,
  }) sync* {
    switch (item['type']) {
      case 'diff':
        yield Text('${item['path'] ?? ''}', style: theme.typography.strong);
        final text = agentToolItemText(item) ?? '';
        if (item['oldText'] case final String old) {
          // The changed region in the diff colours, the shared lines plain;
          // a cut pair, or one without new text, no longer tells what
          // changed, so it stays plain.
          final region = agentTextsPair(item, legacyCut: legacyCut)
              ? changedTextRegion(old, text)
              : null;
          if (old.isNotEmpty) {
            yield Text('Before', style: TextStyle(color: theme.text.muted));
            yield _paired(
              theme,
              old,
              region?.oldStart,
              region?.oldLines,
              theme.diff.removal,
            );
          }
          // Absent new text is not an empty file: no After at all.
          if (item['newText'] is! String) return;
          if (old.isNotEmpty) {
            yield Text('After', style: TextStyle(color: theme.text.muted));
          }
          yield _paired(
            theme,
            text,
            region?.newStart,
            region?.newLines,
            theme.diff.addition,
          );
          return;
        }
        final hunks = UnifiedHunks();
        yield unified
            ? SelectableText.rich(
                TextSpan(
                  children: [
                    for (final (i, line) in text.split('\n').indexed) ...[
                      if (i > 0) const TextSpan(text: '\n'),
                      _diffSpan(
                        theme,
                        line,
                        hunk: hunks.step(line, 0, line.length),
                      ),
                    ],
                  ],
                ),
              )
            : SelectableText(text);
      case 'terminal':
        yield Text('Terminal · ${item['terminalId'] ?? ''}');
      case 'note':
        if (item['text'] case final String note) {
          yield Text(note, style: TextStyle(color: theme.text.muted));
        }
      default:
        final text = agentToolItemText(item);
        if (text != null && text.isNotEmpty) yield SelectableText(text);
    }
  }

  /// [text] with its [count] lines from [start] in the [pair] colours. The
  /// selectable text is exactly [text], so copying it gives what was
  /// received; an empty changed line has no glyph to colour, so a mark the
  /// width of a space is painted behind its start, where it is seen.
  static Widget _paired(
    KumikoTheme theme,
    String text,
    int? start,
    int? count,
    ColorPair pair,
  ) {
    if (start == null || count == null || count == 0) {
      return SelectableText(text);
    }
    final style = TextStyle(
      color: pair.foreground,
      backgroundColor: pair.background,
    );
    final spans = <TextSpan>[TextSpan(text: text.substring(0, start))];
    final blanks = <int>[];
    var at = start;
    for (var n = 0; n < count && at <= text.length; n++) {
      final newline = text.indexOf('\n', at);
      final end = newline < 0 ? text.length : newline;
      final line = text.substring(at, end);
      if (line.isEmpty || line == '\r') blanks.add(at);
      spans.add(TextSpan(text: line, style: style));
      if (newline < 0) {
        at = text.length;
        break;
      }
      spans.add(const TextSpan(text: '\n'));
      at = newline + 1;
    }
    spans.add(TextSpan(text: text.substring(at)));
    final span = TextSpan(children: spans);
    if (blanks.isEmpty) return SelectableText.rich(span);
    return _BlankLineMarks(span: span, blanks: blanks, color: pair.background);
  }

  static Widget _line(
    KumikoTheme theme,
    AgentTranscriptEntry entry,
    AgentToolLine line,
    bool unified,
  ) {
    final text = entry.lineText(line);
    final item = (entry.fields['content'] as List)[line.item];
    final diff = item is Map && item['type'] == 'diff';
    // A texts diff's changed region shows its removed lines, then its added
    // lines, in the diff colours: folded, no Before heading sets them apart.
    // A new file (no old text), a cut pair and a pair without new text stay
    // plain.
    final paired = agentTextsPair(
      item,
      legacyCut: agentLegacyCut(entry.fields),
    );
    final pair = paired
        ? (line.old ? theme.diff.removal : theme.diff.addition)
        : null;
    return Text.rich(
      pair != null
          ? TextSpan(
              // An empty changed line shows its mark, so it is seen.
              text: text.isEmpty ? (line.old ? '-' : '+') : text,
              style: TextStyle(
                color: pair.foreground,
                backgroundColor: pair.background,
              ),
            )
          : unified && diff
          ? _diffSpan(theme, text, hunk: line.hunk)
          : TextSpan(text: text),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }

  /// [line] of a unified diff in the diff colours. Only a line inside a
  /// counted hunk ([hunk]) is coloured, by its first character, so
  /// `+++counter;` is an addition; file headers and the lines after a header
  /// that cannot be read stay uncoloured.
  static TextSpan _diffSpan(
    KumikoTheme theme,
    String line, {
    required bool hunk,
  }) {
    final pair = !hunk
        ? null
        : line.startsWith('+')
        ? theme.diff.addition
        : line.startsWith('-')
        ? theme.diff.removal
        : null;
    return TextSpan(
      text: line,
      style: pair == null
          ? null
          : TextStyle(color: pair.foreground, backgroundColor: pair.background),
    );
  }

  static Widget _mark(KumikoTheme theme, String? state) {
    final (icon, color, label) = switch (state) {
      'running' => (Icons.more_horiz, theme.accent, 'Running'),
      'succeeded' => (Icons.check, theme.status.ok.foreground, 'Succeeded'),
      'failed' => (Icons.close, theme.status.error.foreground, 'Failed'),
      'declined' => (Icons.block, theme.text.muted, 'Declined'),
      'incomplete' => (Icons.remove, theme.text.muted, 'Incomplete'),
      _ => (Icons.circle_outlined, theme.text.muted, 'Tool call'),
    };
    return Icon(
      icon,
      key: agentToolMarkKey(state ?? 'neutral'),
      size: theme.spacing.icon,
      color: color,
      semanticLabel: label,
    );
  }
}

/// Thinking from any runtime: its first line and how many lines are hidden
/// when folded, all of it when open.
class AgentThinkingBlock extends StatelessWidget {
  const AgentThinkingBlock({
    super.key,
    required this.entry,
    required this.folds,
  });

  final AgentTranscriptEntry entry;
  final AgentFoldState folds;

  @override
  Widget build(BuildContext context) {
    final theme = KumikoTheme.of(context);
    final text = entry.text;
    final open = folds.isOpen(entry);
    final muted = TextStyle(color: theme.text.muted);
    final newline = text.indexOf('\n');
    final first = (newline < 0 ? text : text.substring(0, newline)).trimRight();
    // A final newline ends the last line; it starts no hidden one. Every
    // other line after the first is hidden, a blank one too.
    final lines = text.isEmpty
        ? 0
        : '\n'.allMatches(text).length + (text.endsWith('\n') ? 0 : 1);
    final hidden = lines > 1 ? lines - 1 : 0;
    return Padding(
      padding: EdgeInsets.only(bottom: theme.spacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AgentFoldHeader(
            entry: entry,
            folds: folds,
            mark: Icon(
              Icons.psychology_outlined,
              size: theme.spacing.icon,
              color: theme.text.muted,
            ),
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: 'Thinking',
                    style: theme.typography.emphasis.copyWith(
                      color: theme.text.muted,
                    ),
                  ),
                  if (!open && first.isNotEmpty)
                    TextSpan(text: '  $first', style: muted),
                ],
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (open)
            Padding(
              padding: EdgeInsets.only(left: theme.spacing.indent),
              child: SelectableText(text, style: muted),
            )
          else if (hidden > 0)
            Padding(
              padding: EdgeInsets.only(left: theme.spacing.indent),
              child: Text(
                hidden == 1
                    ? '1 more line hidden'
                    : '$hidden more lines hidden',
                key: const Key('agent-thinking-hidden'),
                style: muted,
              ),
            ),
          if (entry.fields['truncated'] == true)
            Text('truncated', style: muted),
        ],
      ),
    );
  }
}

/// The line a turn event leaves: none for a normal end (`end_turn`), and one
/// line naming any other stop reason.
class AgentTurnEndLine extends StatelessWidget {
  const AgentTurnEndLine({super.key, required this.stopReason});

  final String? stopReason;

  @override
  Widget build(BuildContext context) {
    if (stopReason == 'end_turn') return const SizedBox.shrink();
    final theme = KumikoTheme.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: theme.spacing.sm),
      child: Text(
        'Turn ended: $stopReason',
        key: const Key('agent-turn-end'),
        style: TextStyle(color: theme.text.muted),
      ),
    );
  }
}

/// A focusable header that opens or folds its item on a click, Enter or
/// Space.
class AgentFoldHeader extends StatelessWidget {
  const AgentFoldHeader({
    super.key,
    required this.entry,
    required this.folds,
    required this.mark,
    required this.child,
  });

  final AgentTranscriptEntry entry;
  final AgentFoldState folds;
  final Widget mark;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = KumikoTheme.of(context);
    final open = folds.isOpen(entry);
    return Semantics(
      expanded: open,
      child: InkWell(
        key: AgentFoldHeaderKey(entry),
        onTap: () => folds.toggle(entry),
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: theme.spacing.tight),
          child: Row(
            children: [
              Icon(
                open ? Icons.expand_more : Icons.chevron_right,
                size: theme.spacing.icon,
                color: theme.text.muted,
              ),
              SizedBox(width: theme.spacing.xs),
              mark,
              SizedBox(width: theme.spacing.xs),
              Expanded(child: child),
            ],
          ),
        ),
      ),
    );
  }
}

/// Selectable [span] with a mark painted behind the start of each blank
/// changed line ([blanks], offsets into the span's text). The text is laid
/// out again with the style, width and scaling [SelectableText] uses, so
/// each mark sits on its line.
class _BlankLineMarks extends StatelessWidget {
  const _BlankLineMarks({
    required this.span,
    required this.blanks,
    required this.color,
  });

  final TextSpan span;
  final List<int> blanks;
  final Color color;

  @override
  Widget build(BuildContext context) {
    var style = DefaultTextStyle.of(context).style;
    if (MediaQuery.boldTextOf(context)) {
      style = style.merge(const TextStyle(fontWeight: FontWeight.bold));
    }
    return CustomPaint(
      key: const Key('agent-blank-line-marks'),
      painter: _BlankLineMarksPainter(
        text: TextSpan(style: style, children: [span]),
        blanks: blanks,
        color: color,
        direction: Directionality.of(context),
        scaler: MediaQuery.textScalerOf(context),
      ),
      child: SelectableText.rich(span),
    );
  }
}

class _BlankLineMarksPainter extends CustomPainter {
  _BlankLineMarksPainter({
    required this.text,
    required this.blanks,
    required this.color,
    required this.direction,
    required this.scaler,
  });

  final TextSpan text;
  final List<int> blanks;
  final Color color;
  final TextDirection direction;
  final TextScaler scaler;

  @override
  void paint(Canvas canvas, Size size) {
    final painter = TextPainter(
      text: text,
      textDirection: direction,
      textScaler: scaler,
    )..layout(maxWidth: size.width);
    final space = TextPainter(
      text: TextSpan(text: ' ', style: text.style),
      textDirection: direction,
      textScaler: scaler,
    )..layout();
    final paint = Paint()..color = color;
    for (final offset in blanks) {
      final position = TextPosition(offset: offset);
      final top = painter.getOffsetForCaret(position, Rect.zero);
      final height = painter.getFullHeightForCaret(position, Rect.zero);
      canvas.drawRect(
        Rect.fromLTWH(top.dx, top.dy, space.width, height),
        paint,
      );
    }
    painter.dispose();
    space.dispose();
  }

  @override
  bool shouldRepaint(_BlankLineMarksPainter old) =>
      old.text != text ||
      old.color != color ||
      old.direction != direction ||
      old.scaler != scaler ||
      !listEquals(old.blanks, blanks);
}
