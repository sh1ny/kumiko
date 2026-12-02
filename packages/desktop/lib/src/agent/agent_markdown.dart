import 'dart:async';
import 'dart:isolate';

import 'package:markdown/markdown.dart' as md;
import 'package:material_ui/material_ui.dart';

/// The projected document contains display data only. URL targets, HTML
/// semantics and extension-specific attributes never reach a widget.
List<AgentMarkdownNode> parseAgentMarkdown(String source) => md.Document(
  extensionSet: md.ExtensionSet.commonMark,
  encodeHtml: false,
).parse(source).map(_project).toList(growable: false);

final class AgentMarkdownNode {
  AgentMarkdownNode(
    this.tag, {
    this.text = '',
    this.start = 1,
    this.children = const [],
  }) : cost =
           64 +
           2 * text.length +
           children.fold<int>(0, (n, child) => n + child.cost);

  final String tag, text;
  final int start, cost;
  final List<AgentMarkdownNode> children;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! AgentMarkdownNode ||
        tag != other.tag ||
        text != other.text ||
        start != other.start ||
        children.length != other.children.length) {
      return false;
    }
    for (var i = 0; i < children.length; i++) {
      if (children[i] != other.children[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(tag, text, start, Object.hashAll(children));
}

AgentMarkdownNode _project(md.Node node) {
  if (node is! md.Element) return AgentMarkdownNode('', text: node.textContent);
  return switch (node.tag) {
    'img' => AgentMarkdownNode('', text: node.attributes['alt'] ?? ''),
    'pre' || 'code' => AgentMarkdownNode(node.tag, text: node.textContent),
    'hr' || 'br' => AgentMarkdownNode(node.tag),
    'a' ||
    'strong' ||
    'em' ||
    'p' ||
    'blockquote' ||
    'ul' ||
    'ol' ||
    'li' ||
    'h1' ||
    'h2' ||
    'h3' ||
    'h4' ||
    'h5' ||
    'h6' => AgentMarkdownNode(
      node.tag,
      start: node.tag == 'ol'
          ? int.tryParse(node.attributes['start'] ?? '') ?? 1
          : 1,
      children:
          node.children?.map(_project).toList(growable: false) ?? const [],
    ),
    _ => AgentMarkdownNode('', text: node.textContent),
  };
}

typedef AgentMarkdownParser = Future<List<AgentMarkdownNode>> Function(String);

/// A process-wide queue of visible panes, not of document snapshots. A pane
/// resolves its current dirty reply only when it gets its turn at the worker.
final class AgentMarkdownScheduler {
  AgentMarkdownScheduler(this.parse);
  static final shared = AgentMarkdownScheduler(_MarkdownWorker().parse);

  final AgentMarkdownParser parse;
  final _pending = <Object, Future<void> Function()>{};
  bool _running = false;

  void request(Object pane, Future<void> Function() takeLatest) {
    _pending[pane] = takeLatest;
    if (!_running) unawaited(_drain());
  }

  void remove(Object pane) => _pending.remove(pane);

  Future<void> _drain() async {
    _running = true;
    try {
      while (_pending.isNotEmpty) {
        final pane = _pending.keys.first;
        await _pending.remove(pane)!();
      }
    } finally {
      _running = false;
    }
  }
}

final class _MarkdownWorker {
  Future<SendPort>? _worker;
  Completer<List<AgentMarkdownNode>>? _answer;

  Future<List<AgentMarkdownNode>> parse(String source) async {
    final worker = await (_worker ??= _start());
    final answer = _answer = Completer<List<AgentMarkdownNode>>();
    worker.send(source);
    try {
      return await answer.future;
    } finally {
      _answer = null;
    }
  }

  Future<SendPort> _start() async {
    final messages = ReceivePort();
    final ready = Completer<SendPort>();
    const failure = FormatException('Could not parse Markdown');
    messages.listen((response) {
      if (response is SendPort) {
        ready.complete(response);
      } else if (response is List<AgentMarkdownNode>) {
        _answer!.complete(response);
      } else if (response == false) {
        _answer!.completeError(failure);
      } else if (response == null) {
        _worker = null;
        if (!ready.isCompleted) ready.completeError(failure);
        final answer = _answer;
        if (answer != null && !answer.isCompleted) {
          answer.completeError(failure);
        }
        messages.close();
      }
    });
    try {
      await Isolate.spawn(
        _serve,
        messages.sendPort,
        onExit: messages.sendPort,
        debugName: 'kumiko-markdown',
      );
    } on Object {
      _worker = null;
      messages.close();
      rethrow;
    }
    return ready.future;
  }

  static void _serve(SendPort ready) {
    final requests = ReceivePort();
    ready.send(requests.sendPort);
    requests.listen((message) {
      try {
        ready.send(parseAgentMarkdown(message as String));
      } on Object {
        ready.send(false);
      }
    });
  }
}

/// Memoized by the reply view. Identical projected blocks return the identical
/// widget object, so neither the block nor its descendants rebuild on append.
class AgentMarkdownBlock extends StatelessWidget {
  const AgentMarkdownBlock(this.node, {super.key});
  final AgentMarkdownNode node;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: _block(context, node),
  );
}

Widget _block(BuildContext context, AgentMarkdownNode node) {
  final theme = Theme.of(context);
  final style = switch (node.tag) {
    'h1' => theme.textTheme.titleLarge,
    'h2' || 'h3' => theme.textTheme.titleMedium,
    'h4' || 'h5' || 'h6' => theme.textTheme.titleSmall,
    _ => null,
  };
  if (style != null) {
    return Semantics(
      header: true,
      child: _inline(context, node.children, style: style),
    );
  }
  return switch (node.tag) {
    'p' => _inline(context, node.children),
    'pre' => SelectableText(
      node.text,
      style: const TextStyle(fontFamily: 'monospace'),
    ),
    'hr' => const Divider(),
    'blockquote' => Padding(
      padding: const EdgeInsets.only(left: 14),
      child: _flow(context, node.children),
    ),
    'ul' || 'ol' => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < node.children.length; i++)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(node.tag == 'ol' ? '${node.start + i}. ' : '• '),
              Expanded(child: _flow(context, node.children[i].children)),
            ],
          ),
      ],
    ),
    _ => SelectableText(node.text),
  };
}

Widget _flow(BuildContext context, List<AgentMarkdownNode> nodes) {
  final children = <Widget>[];
  var first = 0;
  for (var i = 0; i < nodes.length; i++) {
    final node = nodes[i];
    if (const {'', 'a', 'em', 'strong', 'code', 'br'}.contains(node.tag)) {
      continue;
    }
    if (i > first) children.add(_inline(context, nodes.getRange(first, i)));
    children.add(_block(context, node));
    first = i + 1;
  }
  if (first < nodes.length) {
    children.add(_inline(context, nodes.getRange(first, nodes.length)));
  }
  if (children.length == 1) return children.single;
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: children,
  );
}

Widget _inline(
  BuildContext context,
  Iterable<AgentMarkdownNode> nodes, {
  TextStyle? style,
}) {
  final linkColor = Theme.of(context).colorScheme.primary;
  TextSpan span(AgentMarkdownNode node) => switch (node.tag) {
    '' => TextSpan(text: node.text),
    'br' => const TextSpan(text: '\n'),
    'code' => TextSpan(
      text: node.text,
      style: const TextStyle(fontFamily: 'monospace'),
    ),
    _ => TextSpan(
      style: switch (node.tag) {
        'em' => const TextStyle(fontStyle: FontStyle.italic),
        'strong' => const TextStyle(fontWeight: FontWeight.bold),
        'a' => TextStyle(
          color: linkColor,
          decoration: TextDecoration.underline,
        ),
        _ => null,
      },
      children: node.children.map(span).toList(growable: false),
    ),
  };
  return SelectableText.rich(
    TextSpan(style: style, children: nodes.map(span).toList(growable: false)),
  );
}
