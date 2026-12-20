import 'package:flutter/widget_previews.dart';
import 'package:material_ui/material_ui.dart';

import '../layout_geometry.dart';

class CodexSessionLines extends StatelessWidget {
  const CodexSessionLines({
    super.key,
    this.preparation,
    this.sessionHooks,
    this.turnHooks,
    this.style,
  });

  final String? preparation;
  final String? sessionHooks;
  final String? turnHooks;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(
      maxHeight: LayoutGeometry.agentChildrenHeight,
    ),
    child: SingleChildScrollView(
      primary: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (preparation case final text?) Text(text, style: style),
          if (sessionHooks case final text?)
            Text('Session hooks · $text', style: style),
          if (turnHooks case final text?)
            Text('Turn hooks · $text', style: style),
        ],
      ),
    ),
  );
}

@Preview(name: 'Codex session lines')
Widget codexSessionLinesPreview() => const MaterialApp(
  home: Scaffold(
    body: CodexSessionLines(
      preparation: 'Preparing Codex sandbox',
      sessionHooks: 'sessionStart: completed · 5.6 s',
      turnHooks: 'userPromptSubmit: failed · 15.9 s · exited with status 1   |   2 more omitted',
    ),
  ),
);
