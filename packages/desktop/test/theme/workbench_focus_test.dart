import 'package:desktop/src/theme/kumiko_theme.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/workbench_support.dart';

void main() {
  testWidgets(
    'Keyboard focus draws a visible edge on existing workbench controls',
    (tester) async {
      await pumpTerminals(tester);
      final launcher = find.byKey(const Key('new-terminal'));
      await _tabTo(tester, launcher);
      expect(
        _focusInks(tester, launcher),
        containsAll([latticeTheme.edges.focus, latticeTheme.text.onAccent]),
      );

      final sidebar = find.byKey(const Key('personal'));
      await _tabTo(tester, sidebar);
      expect(_focusInks(tester, sidebar), contains(latticeTheme.edges.focus));
    },
  );

  testWidgets('Primary buttons distinguish hover and press', (tester) async {
    await pumpTerminals(tester);
    final launcher = find.byKey(const Key('new-terminal'));
    final center = tester.getCenter(launcher);
    final material = find
        .descendant(of: launcher, matching: find.byType(Material))
        .first;
    Color? fill() => tester.widget<Material>(material).color;
    final resting = fill();
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(center);
    await tester.pumpAndSettle();
    final hovered = fill();
    expect(hovered, isNot(resting));
    await mouse.down(center);
    await tester.pumpAndSettle();
    expect(fill(), isNot(anyOf(resting, hovered)));
    await mouse.cancel();
  });

  testWidgets('A restored tab and launcher menu have visible keyboard focus', (
    tester,
  ) async {
    // A live terminal takes Tab as shell input. A restored pane has no shell.
    await pumpTerminals(
      tester,
      layout: docOf([tabOf('restored', restoredTerminal('ended'))]),
    );
    final tab = find.byKey(const Key('select-tab-restored'));
    await _tabTo(tester, tab);
    expect(_focusInks(tester, tab), contains(latticeTheme.edges.focus));

    await tester.tap(find.byKey(const Key('add-tab')));
    await tester.pumpAndSettle();
    final menuItem = find.byKey(const Key('shell-profiles'));
    await _tabTo(tester, menuItem);
    expect(_focusInks(tester, menuItem), contains(latticeTheme.edges.focus));
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('profiles-dialog')), findsOneWidget);
  });

  testWidgets('A shell-profile field shows the keyboard focus colour', (
    tester,
  ) async {
    await pumpTerminals(tester);
    await tester.tap(find.byKey(const Key('add-tab')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('shell-profiles')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('add-profile')));
    await tester.pumpAndSettle();

    final field = find.byKey(const Key('profile-name'));
    await _tabTo(tester, field);
    final decorator = tester.widget<InputDecorator>(
      find.descendant(of: field, matching: find.byType(InputDecorator)),
    );
    expect(decorator.isFocused, isTrue);
    expect(
      decorator.decoration.focusedBorder?.borderSide.color,
      latticeTheme.edges.focus,
    );
    await tester.tap(find.byKey(const Key('profile-save')));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<Text>(find.text('The executable is required.'))
          .style
          ?.color,
      latticeTheme.status.error.foreground,
    );
  });
}

Future<void> _tabTo(WidgetTester tester, Finder target) async {
  final element = tester.element(target);
  final path = <String>{};
  for (var i = 0; i < 32; i++) {
    final focused = FocusManager.instance.primaryFocus?.context;
    var inside = identical(focused, element);
    focused?.visitAncestorElements((ancestor) {
      final key = ancestor.widget.key;
      if (key is ValueKey<String>) path.add(key.value);
      if (identical(element, ancestor)) inside = true;
      return !inside;
    });
    if (inside) return;
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
  }
  fail('Keyboard traversal never reached $target; visited $path');
}

Iterable<Color> _focusInks(WidgetTester tester, Finder control) sync* {
  for (final material in tester.widgetList<Material>(
    find.descendant(of: control, matching: find.byType(Material)),
  )) {
    if (material.shape case final OutlinedBorder shape
        when shape.side.width > 1) {
      yield shape.side.color;
    }
  }
  for (final boxes in [
    find.ancestor(of: control, matching: find.byType(DecoratedBox)),
    find.descendant(of: control, matching: find.byType(DecoratedBox)),
  ]) {
    for (final box in tester.widgetList<DecoratedBox>(boxes)) {
      if (box.decoration case BoxDecoration(border: final Border border)
          when border.top.width > 1) {
        yield border.top.color;
      }
      if (box.decoration case ShapeDecoration(shape: final OutlinedBorder shape)
          when shape.side.width > 1) {
        yield shape.side.color;
      }
    }
  }
}
