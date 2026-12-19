import 'package:desktop/src/layout_geometry.dart';
import 'package:desktop/src/panel_edge.dart';
import 'package:desktop/src/theme/kumiko_theme.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/workbench_support.dart';

Widget _panel(PanelSide side, {double width = 288}) => MaterialApp(
  theme: latticeMaterialTheme,
  home: Align(
    alignment: Alignment.topLeft,
    child: SizedBox(
      width: width,
      height: 400,
      child: Stack(
        children: [
          const Positioned.fill(child: ColoredBox(color: Color(0xFF000000))),
          Positioned(
            top: 0,
            bottom: 0,
            right: side == PanelSide.sidebar ? 0 : null,
            left: side == PanelSide.sessions ? 0 : null,
            child: PanelEdge(
              side: side,
              width: width,
              max: PanelLimits.max(side),
              pastCollapse: false,
              releaseLabel: 'Release to collapse',
              onDragStart: () => 1,
              onDragUpdate: (_, _) {},
              onDragEnd: (_, _) {},
              onDragCancel: (_) {},
              onWidth: (_) {},
              onReset: () => width,
            ),
          ),
        ],
      ),
    ),
  ),
);

void main() {
  for (final side in PanelSide.values) {
    uiTest('R2 pointer over an edge (${side.name})', (tester) async {
      await tester.pumpWidget(_panel(side));
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      final edge = tester.getRect(find.byKey(Key('${side.name}-edge')));
      expect(edge.width, 6);
      // Inside the panel, on the side next to the centre.
      expect(edge.right, side == PanelSide.sidebar ? 288 : 6);

      await mouse.addPointer(location: edge.center);
      await tester.pump();
      expect(
        RendererBinding.instance.mouseTracker.debugDeviceActiveCursor(1),
        SystemMouseCursors.resizeColumn,
      );
      expect(find.byKey(Key('${side.name}-edge-line')), findsOneWidget);

      await mouse.moveTo(const Offset(140, 200));
      await tester.pump();
      expect(
        RendererBinding.instance.mouseTracker.debugDeviceActiveCursor(1),
        isNot(SystemMouseCursors.resizeColumn),
      );
      expect(find.byKey(Key('${side.name}-edge-line')), findsNothing);
    });
  }

  uiTest('K6 screen reader value', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(_panel(PanelSide.sidebar));
    expect(
      tester.getSemantics(find.byKey(const Key('sidebar-edge'))),
      matchesSemantics(
        isSlider: true,
        label: 'Resize Projects',
        value: '288 px',
        increasedValue: '304 px',
        decreasedValue: '272 px',
        hasIncreaseAction: true,
        hasDecreaseAction: true,
        isFocusable: true,
        hasFocusAction: true,
      ),
    );
    semantics.dispose();
  });
}
