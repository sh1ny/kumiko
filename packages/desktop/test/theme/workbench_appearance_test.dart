import 'package:desktop/src/terminal/terminal_pane_view.dart';
import 'package:desktop/src/theme/kumiko_theme.dart';
import 'package:desktop/src/theme/theme_ornament.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:host_protocol/host_protocol.dart';
import 'package:material_ui/material_ui.dart';

import '../agent_test.dart' show agentHost, chat, session;
import '../support/workbench_support.dart';

void main() {
  uiTest(
    'Workbench, chat, terminal pane and dialog share the Lattice appearance',
    (tester) async {
      final host = agentHost();
      final rig = await pumpRig(tester, host);
      await launch(tester, entry: 'launch-agent-chat');
      final pane = chat(rig).id;
      final id = session(rig);
      final heading = _selectable('Review notes');
      final code = _selectable('print(result);\n');
      host.agentEvent(
        id,
        AgentEvent.text(
          AgentEventKind.agentText,
          '${List.generate(55, (i) => 'Earlier paragraph $i.').join('\n\n')}\n\n'
          '# Review notes\n\n```dart\nprint(result);\n```',
        ),
      );
      host.agentEvent(id, AgentEvent.turn('end_turn'));
      await flush(tester);
      await tester.pumpAndSettle();
      expect(
        tester.widget<SelectableText>(heading).textSpan!.style!.fontFamily,
        latticeTheme.typography.displayFamily,
      );
      expect(
        tester.widget<SelectableText>(code).style?.fontFamily,
        latticeTheme.typography.monoFamily,
      );
      expect(
        tester.widget<Text>(find.text('scripted-acp test-only')).style?.color,
        latticeTheme.text.muted,
      );

      final prompt = key('agent-prompt-$pane');
      await tester.tap(prompt);
      await tester.pumpAndSettle();
      final field = tester.widget<InputDecorator>(
        inside('agent-prompt-$pane', find.byType(InputDecorator)),
      );
      expect(field.isFocused, isTrue);
      expect(
        field.decoration.focusedBorder?.borderSide.color,
        latticeTheme.edges.focus,
      );

      final transcript = key('agent-transcript-$pane');
      await tester.drag(transcript, const Offset(0, 330));
      await tester.pumpAndSettle();
      final jump = find.ancestor(
        of: find.text('Jump to latest'),
        matching: find.byType(OutlinedButton),
      );
      final jumpPaint = tester.widget<Material>(
        find.descendant(of: jump, matching: find.byType(Material)).first,
      );
      expect(jumpPaint.color, latticeTheme.surfaces.selected);
      expect(
        (jumpPaint.shape! as OutlinedBorder).side.color,
        latticeTheme.edges.strong,
      );
      await tester.tap(jump);
      await tester.pumpAndSettle();
      expect(find.text('Jump to latest'), findsNothing);
      expect(heading.hitTestable(), findsOneWidget);

      host.agentState(id, AgentState.waitingApproval);
      host.agentRequestSource.add(
        AgentPermissionRequestedParams(
          sessionId: id,
          requestId: 'review',
          title: 'Run checks',
          options: const [
            AgentPermissionOption(
              optionId: 'once',
              name: 'Allow once',
              kind: 'allow_once',
            ),
          ],
        ),
      );
      await flush(tester);
      await tester.pumpAndSettle();
      final approval = key('agent-option-$pane-review-once');
      expect(
        find.ancestor(of: approval, matching: find.byType(ThemeOrnament)),
        findsOneWidget,
      );
      final card = tester.widget<Card>(
        find.ancestor(of: approval, matching: find.byType(Card)),
      );
      expect(card.color, latticeTheme.surfaces.attention);

      await launch(tester);
      final terminal = find.byType(TerminalPaneView);
      final surfaces = tester.widgetList<ColoredBox>(
        find.descendant(of: terminal, matching: find.byType(ColoredBox)),
      );
      expect(
        surfaces.map((box) => box.color),
        contains(latticeTheme.surfaces.terminal),
      );
      await launch(tester, entry: 'shell-profiles');
      expect(
        tester
            .widgetList<Material>(
              inside('profiles-dialog', find.byType(Material)),
            )
            .map((material) => material.color),
        contains(latticeTheme.surfaces.raised),
      );
    },
  );
}

Finder _selectable(String text) => find.byWidgetPredicate(
  (widget) =>
      widget is SelectableText &&
      (widget.data ?? widget.textSpan?.toPlainText()) == text,
  description: 'selectable text "$text"',
);
