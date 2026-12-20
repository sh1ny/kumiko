import 'dart:math' show min;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:host_protocol/host_protocol.dart';
import 'package:material_ui/material_ui.dart';

import '../layout_geometry.dart';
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
    final roles = theme.typography.agent;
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

    // Whether the header gives the received-line count: diff counts or an
    // empty output take its place, and the folded body then says what it
    // hides.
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
      } else if (preview.lines > 0) {
        // No count for a tool with no output: "0 lines" says nothing.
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
    // A verb takes at most a share of the line: folded it ellipsizes, open
    // it wraps, so a long native or MCP name never hides the subject.
    Widget? verbText(double width, {required bool open}) => verb == null
        ? null
        : ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: width * LayoutGeometry.agentLabelShare,
            ),
            child: Text(
              verb,
              key: const Key('agent-tool-verb'),
              maxLines: open ? null : 1,
              overflow: open ? null : TextOverflow.ellipsis,
              style: roles.verb.copyWith(color: theme.text.primary),
            ),
          );
    final subjectStyle = roles.subject.copyWith(color: theme.text.secondary);
    final summaryText = summary.isEmpty
        ? null
        : Text.rich(
            TextSpan(
              style: roles.summary.copyWith(color: theme.text.muted),
              children: [
                const TextSpan(text: '  '),
                ...summary,
              ],
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          );
    final Widget header;
    if (open && subject.isNotEmpty) {
      // Open, the whole subject shows, wrapped and selectable: its input
      // entry may be left out below (design D13).
      header = LayoutBuilder(
        builder: (context, box) {
          final verbBox = verbText(box.maxWidth, open: true);
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (verbBox != null) ...[
                verbBox,
                SizedBox(width: theme.spacing.sm),
              ],
              Expanded(
                child: Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    // The subject takes its own clicks for selection, so a
                    // plain click folds the item here, as on the header;
                    // a drag still selects.
                    SelectableText(
                      subject,
                      key: const Key('agent-tool-subject'),
                      style: subjectStyle,
                      onTap: () => folds.toggle(entry),
                    ),
                    ?summaryText,
                  ],
                ),
              ),
            ],
          );
        },
      );
    } else {
      // The verb and subject ellipsize on their own, so a long command or
      // path never hides the summary: it keeps its width, up to the whole
      // line.
      header = LayoutBuilder(
        builder: (context, box) {
          // The name row gets what the summary leaves, so the verb's share
          // is of the line but never more than that room.
          final name = LayoutBuilder(
            builder: (context, room) => Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Open with no subject, the verb wraps so all of it shows.
                ?verbText(
                  min(
                    box.maxWidth,
                    room.maxWidth / LayoutGeometry.agentLabelShare,
                  ),
                  open: open,
                ),
                if (subject.isNotEmpty)
                  Flexible(
                    child: Text(
                      verb == null ? subject : ' $subject',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: subjectStyle,
                    ),
                  ),
              ],
            ),
          );
          if (summaryText == null) return name;
          return Row(
            children: [
              Flexible(child: name),
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: box.maxWidth),
                child: summaryText,
              ),
            ],
          );
        },
      );
    }
    final unified = fields['diffFormat'] == 'unified';
    final output = <Widget>[];
    final after = <Widget>[];
    final muted = roles.detail.copyWith(color: theme.text.muted);
    if (!declined) {
      if (open) {
        output.addAll(_open(theme, fields, title, subject, verb, unified));
      } else {
        final lines = agentPreviewLines(entry);
        for (final line in lines) {
          output.add(_line(theme, entry, line, unified));
        }
        final hidden = preview.lines - lines.length;
        if (hidden > 0 && (lines.isNotEmpty || !counted)) {
          after.add(
            Text(
              hidden == 1 ? '1 more line hidden' : '$hidden more lines hidden',
              key: const Key('agent-tool-hidden'),
              style: muted,
            ),
          );
        }
        // Notes are not output: they show whole, apart from the preview.
        for (final item in (fields['content'] as List? ?? const [])) {
          if (item case {'type': 'note', 'text': final String note}) {
            after.add(Text(note, style: muted));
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
        after.add(
          Text(
            switch (fields['omittedItems']) {
              final int omitted => 'Output was cut · $omitted items omitted',
              _ => 'Output was cut',
            },
            key: const Key('agent-tool-cut'),
            style: muted,
          ),
        );
      }
    }
    final body = <Widget>[
      if (open) ..._named(theme, fields, title, subject, verb),
      if (output.isNotEmpty)
        agentOutputBlock(theme, output, key: const Key('agent-tool-output')),
      ...after,
      // A declined call has no output to show, but opening it still shows
      // what was asked for: its input and locations.
      if (open) ..._input(theme, fields),
      if (open) ..._locations(theme, fields),
      if (fields['locationsTruncated'] == true && (open || !declined))
        Text(
          'Locations were cut',
          key: const Key('agent-tool-locations-cut'),
          style: muted,
        ),
    ];
    return Column(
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
            padding: agentItemBodyInsets(theme),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: theme.spacing.sm,
              children: body,
            ),
          ),
      ],
    );
  }

  /// The runtime's own tool name, whenever the line's verb is another one.
  /// A title that only repeats the verb or the whole line is left out. A
  /// title equal to the subject is still a name the verb differs from, such
  /// as OMP's `bash` running `bash`. When the line shows the title itself as
  /// its subject, the header ellipsizes it, so the full title is kept here
  /// to read and copy.
  List<Widget> _named(
    KumikoTheme theme,
    Json fields,
    String title,
    String subject,
    String? verb,
  ) {
    final name = title.toLowerCase();
    final shown =
        title.isNotEmpty &&
        ((fields['subject'] == null && subject.isNotEmpty) ||
            (name != verb?.toLowerCase() &&
                name != '$verb $subject'.toLowerCase()));
    return [
      if (shown)
        SelectableText(
          title,
          key: const Key('agent-tool-native-name'),
          style: theme.typography.agent.detail.copyWith(
            color: theme.text.muted,
          ),
        ),
    ];
  }

  List<Widget> _open(
    KumikoTheme theme,
    Json fields,
    String title,
    String subject,
    String? verb,
    bool unified,
  ) => [
    for (final item in (fields['content'] as List? ?? const []))
      if (item is Map)
        ..._item(
          theme,
          item.cast<String, Object?>(),
          unified,
          legacyCut: agentLegacyCut(fields),
        ),
  ];

  /// The open item's input, under a hairline: every entry but the one the
  /// subject came from (design D13), and the clipped note.
  List<Widget> _input(KumikoTheme theme, Json fields) {
    final input = [
      for (final value in (fields['input'] as List? ?? const []))
        if (value is Map) value,
    ];
    final rows = agentShownInput(
      input,
      subject: fields['subject'],
      subjectInput: fields['subjectInput'],
    );
    final clipped = fields['inputClipped'] == true;
    if (rows.isEmpty && !clipped) return const [];
    return [
      DecoratedBox(
        key: const Key('agent-tool-input'),
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(
              color: theme.edges.subtle,
              width: theme.spacing.hairline,
            ),
          ),
        ),
        child: Padding(
          padding: EdgeInsets.only(top: theme.spacing.sm),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: theme.spacing.xs,
            children: [
              for (final (name, value) in rows)
                AgentToolInputRow(name: name, value: value),
              if (clipped)
                Text(
                  'Input clipped',
                  key: const Key('agent-tool-input-clipped'),
                  style: theme.typography.agent.detail.copyWith(
                    color: theme.status.warning.foreground,
                  ),
                ),
            ],
          ),
        ),
      ),
    ];
  }

  List<Widget> _locations(KumikoTheme theme, Json fields) => [
    for (final location in (fields['locations'] as List? ?? const []))
      if (location is Map)
        SelectableText(
          '${location['path']}${location['line'] == null ? '' : ':${location['line']}'}',
          style: theme.typography.agent.inputValue.copyWith(
            color: theme.text.muted,
          ),
        ),
  ];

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
        yield SelectableText('Terminal · ${item['terminalId'] ?? ''}');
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

/// The input entries an open item shows, as name and value: all of them but
/// the one named by [subjectInput], and that one only when exactly one
/// entry has the name and its value still equals [subject] (design D13).
List<(String, String)> agentShownInput(
  List<Map<Object?, Object?>> input, {
  required Object? subject,
  required Object? subjectInput,
}) {
  var skip = -1;
  if (subjectInput is String && subject is String) {
    final named = [
      for (var i = 0; i < input.length; i++)
        if (input[i]['name'] == subjectInput) i,
    ];
    if (named.length == 1 && input[named.single]['value'] == subject) {
      skip = named.single;
    }
  }
  return [
    for (var i = 0; i < input.length; i++)
      if (i != skip) ('${input[i]['name']}', '${input[i]['value']}'),
  ];
}

/// Where an item's body starts: under its verb, past the status mark.
EdgeInsets agentItemBodyInsets(KumikoTheme theme) => EdgeInsets.only(
  left: theme.spacing.md + theme.spacing.icon + theme.spacing.inline,
  right: theme.spacing.md,
  bottom: theme.spacing.md,
);

/// Tool output: the output role on the terminal surface.
Widget agentOutputBlock(KumikoTheme theme, List<Widget> children, {Key? key}) =>
    KeyedSubtree(
      key: key,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: theme.surfaces.terminal,
          border: Border.all(
            color: theme.edges.subtle,
            width: theme.spacing.hairline,
          ),
          borderRadius: BorderRadius.circular(theme.radius.small),
        ),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: theme.spacing.md,
            vertical: theme.spacing.sm,
          ),
          child: DefaultTextStyle.merge(
            style: theme.typography.agent.output.copyWith(
              color: theme.text.secondary,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: children,
            ),
          ),
        ),
      ),
    );

/// One input entry of an open item: its name and value on one row, or, for
/// a value with a line break, its name above the value in its own block.
class AgentToolInputRow extends StatelessWidget {
  const AgentToolInputRow({super.key, required this.name, required this.value});

  final String name;
  final String value;

  /// Whether the value shows in its own block.
  bool get block => value.contains('\n');

  @override
  Widget build(BuildContext context) {
    final theme = KumikoTheme.of(context);
    final roles = theme.typography.agent;
    final label = Text(
      name,
      style: roles.inputName.copyWith(color: theme.text.muted),
    );
    if (block) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: theme.spacing.xs,
        children: [
          label,
          agentOutputBlock(theme, [SelectableText(value)]),
        ],
      );
    }
    // The name takes at most a share of the row and wraps there, so a long
    // one never leaves the value without room.
    return LayoutBuilder(
      builder: (context, box) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: theme.spacing.indent,
        children: [
          ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: box.maxWidth * LayoutGeometry.agentLabelShare,
            ),
            child: label,
          ),
          Expanded(
            child: SelectableText(
              value,
              style: roles.inputValue.copyWith(color: theme.text.secondary),
            ),
          ),
        ],
      ),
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
    final newline = text.indexOf('\n');
    final first = (newline < 0 ? text : text.substring(0, newline)).trimRight();
    // A final newline ends the last line; it starts no hidden one. Every
    // other line after the first is hidden, a blank one too.
    final lines = text.isEmpty
        ? 0
        : '\n'.allMatches(text).length + (text.endsWith('\n') ? 0 : 1);
    final hidden = lines > 1 ? lines - 1 : 0;
    final roles = theme.typography.agent;
    final muted = roles.detail.copyWith(color: theme.text.muted);
    return Column(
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
                  style: roles.verb.copyWith(color: theme.text.secondary),
                ),
                if (!open && first.isNotEmpty)
                  TextSpan(
                    text: '  $first',
                    style: roles.thinking.copyWith(color: theme.text.muted),
                  ),
              ],
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        if (open)
          Padding(
            padding: agentItemBodyInsets(theme),
            child: SelectableText(
              text,
              style: roles.thinking.copyWith(color: theme.text.muted),
            ),
          )
        else if (hidden > 0)
          Padding(
            padding: agentItemBodyInsets(theme),
            child: Text(
              hidden == 1 ? '1 more line hidden' : '$hidden more lines hidden',
              key: const Key('agent-thinking-hidden'),
              style: muted,
            ),
          ),
        if (entry.fields['truncated'] == true)
          Padding(
            padding: agentItemBodyInsets(theme),
            child: Text('truncated', style: muted),
          ),
      ],
    );
  }
}

/// A runtime notice, such as hook output: one folded line, like a tool, so
/// it never reads as part of the reply. Its first line is the summary; the
/// item opens to the whole text.
class AgentNoticeBlock extends StatelessWidget {
  const AgentNoticeBlock({super.key, required this.entry, required this.folds});

  final AgentTranscriptEntry entry;
  final AgentFoldState folds;

  @override
  Widget build(BuildContext context) {
    final theme = KumikoTheme.of(context);
    final text = entry.text;
    final open = folds.isOpen(entry);
    final newline = text.indexOf('\n');
    final first = (newline < 0 ? text : text.substring(0, newline)).trimRight();
    final roles = theme.typography.agent;
    final muted = roles.detail.copyWith(color: theme.text.muted);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AgentFoldHeader(
          entry: entry,
          folds: folds,
          mark: Icon(
            Icons.info_outline,
            size: theme.spacing.icon,
            color: theme.text.muted,
          ),
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: 'Notice',
                  style: roles.verb.copyWith(color: theme.text.secondary),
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
            padding: agentItemBodyInsets(theme),
            child: SelectableText(text, style: muted),
          ),
        if (entry.fields['truncated'] == true)
          Padding(
            padding: agentItemBodyInsets(theme),
            child: Text('truncated', style: muted),
          ),
      ],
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
    return Text(
      'Turn ended: $stopReason',
      key: const Key('agent-turn-end'),
      style: theme.typography.agent.detail.copyWith(color: theme.text.muted),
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
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: LayoutGeometry.agentToolLine,
          ),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: theme.spacing.md,
              vertical: theme.spacing.rowInset,
            ),
            child: Row(
              crossAxisAlignment: open
                  ? CrossAxisAlignment.start
                  : CrossAxisAlignment.center,
              children: [
                mark,
                SizedBox(width: theme.spacing.inline),
                Expanded(child: child),
                SizedBox(width: theme.spacing.inline),
                Icon(
                  open ? Icons.expand_more : Icons.chevron_right,
                  size: theme.spacing.icon,
                  color: theme.text.muted,
                ),
              ],
            ),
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
    final style = platformTextStyle(
      context,
      DefaultTextStyle.of(context).style,
    );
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

/// One item's part of a run of tool and thinking items that share a raised
/// surface: a one-pixel border, rounded at the run's ends, and a hairline
/// between items.
class AgentStackSegment extends StatelessWidget {
  const AgentStackSegment({
    super.key,
    required this.first,
    required this.last,
    required this.child,
  });

  final bool first;
  final bool last;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = KumikoTheme.of(context);
    return CustomPaint(
      painter: _SegmentPainter(
        first: first,
        last: last,
        fill: theme.surfaces.raised,
        edge: theme.edges.subtle,
        width: theme.spacing.hairline,
        radius: theme.radius.medium,
      ),
      child: child,
    );
  }
}

class _SegmentPainter extends CustomPainter {
  _SegmentPainter({
    required this.first,
    required this.last,
    required this.fill,
    required this.edge,
    required this.width,
    required this.radius,
  });

  final bool first, last;
  final Color fill, edge;
  final double width, radius;

  @override
  void paint(Canvas canvas, Size size) {
    final half = width / 2;
    // The run's outline, extended past the ends this segment continues
    // through, then cut at the segment's own bounds.
    final shape = RRect.fromRectAndRadius(
      Rect.fromLTRB(
        half,
        first ? half : -radius - width,
        size.width - half,
        last ? size.height - half : size.height + radius + width,
      ),
      Radius.circular(radius),
    );
    canvas
      ..save()
      ..clipRect(Offset.zero & size)
      ..drawRRect(shape, Paint()..color = fill)
      ..drawRRect(
        shape,
        Paint()
          ..color = edge
          ..style = PaintingStyle.stroke
          ..strokeWidth = width,
      );
    if (!first) {
      canvas.drawLine(
        Offset(0, half),
        Offset(size.width, half),
        Paint()
          ..color = edge
          ..strokeWidth = width,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SegmentPainter old) =>
      old.first != first ||
      old.last != last ||
      old.fill != fill ||
      old.edge != edge ||
      old.width != width ||
      old.radius != radius;
}
