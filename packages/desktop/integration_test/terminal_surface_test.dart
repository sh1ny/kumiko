import 'dart:async';
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:desktop/src/terminal/alacritty_surface.dart';
import 'package:desktop/src/theme/kumiko_theme.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_alacritty/flutter_alacritty.dart'
    show RustLib, TerminalSearchBar, TerminalView, TerminalViewState;
import 'package:flutter_alacritty/render/cell_flags.dart';
import 'package:flutter_alacritty/render/terminal_painter.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

/// The adopted engine's view as the app shows it (ADR 0010), in a real
/// window with the platform's renderer: what the scripted bar items read
/// from the grid cannot show.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  // The engine applies output on post-frame callbacks.
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  setUpAll(RustLib.init);

  testWidgets('The engine grid and terminal chrome use the supplied bundle', (
    tester,
  ) async {
    final theme = _alternateTheme;
    final term = theme.terminal;
    final (surface, key) = await _showTheme(tester, theme);
    final sgr = [
      for (var c = 30; c <= 37; c++) c,
      for (var c = 90; c <= 97; c++) c,
    ];
    await _feed(
      tester,
      surface,
      '\x1b[2J\x1b[HD'
      '${sgr.map((code) => '\x1b[${code}mX').join()}'
      '\x1b[0;40mB\x1b[0m\r\nneedle  needle',
    );
    final grid = surface.engine.grid;
    expect(grid.fgAt(0, 0) & 0xFFFFFF, _rgb(term.text.foreground));
    expect(grid.bgAt(0, 0) & 0xFFFFFF, _rgb(term.text.background));
    expect([
      for (var c = 1; c <= sgr.length; c++) grid.fgAt(0, c) & 0xFFFFFF,
    ], term.ansi.colors.map(_rgb));
    expect(grid.bgAt(0, 17) & 0xFFFFFF, _rgb(term.ansi.normal.$1));
    final painter =
        tester
                .widget<CustomPaint>(
                  find.byWidgetPredicate(
                    (w) => w is CustomPaint && w.painter is TerminalPainter,
                  ),
                )
                .painter!
            as TerminalPainter;
    final font = TextPainter(
      text: TextSpan(
        text: 'W' * 20,
        style: TextStyle(
          fontFamily: theme.typography.monoFamily,
          fontSize: theme.typography.terminalSize,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    expect(painter.cellWidth, closeTo(font.width / 20, 0.001));
    font.dispose();
    expect(painter.selectionColor, term.selection.toARGB32());
    expect(
      await _pixel(tester, key, const Offset(95, 160)),
      term.text.background,
    );

    final terminal = tester.state<TerminalViewState>(find.byType(TerminalView));
    terminal.imeForTest.updateEditingValue(
      const TextEditingValue(
        text: '編集',
        composing: TextRange(start: 0, end: 2),
      ),
    );
    await tester.pump();
    final preedit = find.text('編集');
    expect(tester.widget<Text>(preedit).style?.color, term.preedit.foreground);
    expect(
      await _pixel(
        tester,
        key,
        tester.getTopLeft(preedit) -
            tester.getTopLeft(find.byKey(key)) +
            Offset(tester.getSize(preedit).width / 2, -1),
      ),
      term.preedit.background,
    );
    terminal.imeForTest.resetComposing();
    await tester.pump();
    expect(preedit, findsNothing);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
    final bar = find.byType(TerminalSearchBar).hitTestable();
    final barInset =
        tester.getTopLeft(bar) - tester.getTopLeft(find.byKey(key));
    expect(
      await _pixel(tester, key, barInset + const Offset(1, 1)),
      theme.surfaces.raised,
    );
    final field = find.byType(TextField).hitTestable();
    final decorator = tester.widget<InputDecorator>(
      find.descendant(of: field, matching: find.byType(InputDecorator)),
    );
    expect(decorator.isFocused, isTrue);
    expect(
      decorator.decoration.focusedBorder?.borderSide.color,
      theme.edges.focus,
    );
    await tester.enterText(field, '[');
    await tester.pump();
    expect(
      tester.widget<TextField>(field).decoration?.hintStyle?.color,
      theme.status.error.foreground,
    );
    await tester.enterText(field, 'needle');
    await tester.pump();
    expect(
      grid.flagsAt(1, 0),
      anyOf(predicate<int>(isMatch), predicate<int>(isCurrentMatch)),
    );
    expect(painter.searchColors.matchBg, _rgb(term.searchMatch.background));
    expect(painter.searchColors.focusedBg, _rgb(term.searchFocused.background));
  });

  testWidgets('Explicit indexed and RGB colours survive the theme', (
    tester,
  ) async {
    final (surface, _) = await _showTheme(tester, _alternateTheme);
    await _feed(
      tester,
      surface,
      '\x1b[H\x1b[38;5;196;48;5;21mC\x1b[38;2;1;2;3;48;2;4;5;6mR',
    );
    final grid = surface.engine.grid;
    expect(grid.fgAt(0, 0) & 0xFFFFFF, 0xFF0000);
    expect(grid.bgAt(0, 0) & 0xFFFFFF, 0x0000FF);
    expect(grid.fgAt(0, 1) & 0xFFFFFF, 0x010203);
    expect(grid.bgAt(0, 1) & 0xFFFFFF, 0x040506);
  });

  testWidgets('OSC colour overrides replace theme colours until reset', (
    tester,
  ) async {
    final (surface, _) = await _showTheme(tester, latticeTheme);
    final grid = surface.engine.grid;
    await _feed(
      tester,
      surface,
      '\x1b]4;1;#103152\x07\x1b]10;#aabbcc\x07\x1b]11;#08090a\x07'
      '\x1b[HD\x1b[31mR\x1b[0m',
    );
    expect(grid.fgAt(0, 0) & 0xFFFFFF, 0xAABBCC);
    expect(grid.bgAt(0, 0) & 0xFFFFFF, 0x08090A);
    expect(grid.fgAt(0, 1) & 0xFFFFFF, 0x103152);
    await _feed(
      tester,
      surface,
      '\x1b]104;1\x07\x1b]110\x07\x1b]111\x07'
      '\x1b[HD\x1b[31mR\x1b[0m',
    );
    expect(
      grid.fgAt(0, 0) & 0xFFFFFF,
      _rgb(latticeTheme.terminal.text.foreground),
    );
    expect(
      grid.bgAt(0, 0) & 0xFFFFFF,
      _rgb(latticeTheme.terminal.text.background),
    );
    expect(
      grid.fgAt(0, 1) & 0xFFFFFF,
      _rgb(latticeTheme.terminal.ansi.normal.$2),
    );
  });

  Future<(AlacrittySurface, GlobalKey)> show(WidgetTester tester) async {
    final surface = AlacrittySurface(theme: latticeTheme);
    addTearDown(surface.dispose);
    final key = GlobalKey();
    // A MaterialApp, as the app gives it: the search bar is a text field.
    await tester.pumpWidget(
      MaterialApp(
        theme: latticeMaterialTheme,
        home: Center(
          child: SizedBox(
            width: 800,
            height: 400,
            child: RepaintBoundary(key: key, child: surface.view),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
    return (surface, key);
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('pending rises on feed and returns to 0 once the grid holds '
      'every byte, before and after the engine binds', (tester) async {
    final surface = AlacrittySurface(theme: latticeTheme);
    addTearDown(surface.dispose);
    expect(surface.pending.value, 0);

    // Before the view gives the engine a size, the bytes are held.
    final early = utf8.encode('\x1b[2J\x1b[Hearly\r\n');
    surface.feed(Uint8List.fromList(early));
    expect(surface.pending.value, early.length);

    await tester.pumpWidget(
      MaterialApp(
        theme: latticeMaterialTheme,
        home: SizedBox(width: 800, height: 400, child: surface.view),
      ),
    );
    await settle(tester);
    expect(surface.pending.value, 0, reason: 'applied at the first size');
    expect(
      surface.engine.grid.codepointAt(0, 0),
      0x65,
      reason: 'the held bytes',
    );

    // Bound: queued bytes count at once, and drain to 0.
    final lines = utf8.encode('line\r\n' * 2000);
    surface.feed(Uint8List.fromList(lines));
    expect(surface.pending.value, lines.length);
    for (var i = 0; i < 50 && surface.pending.value != 0; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(surface.pending.value, 0);
  });

  testWidgets('output held by synchronized output that never ends is shown '
      'once its deadline has passed', (tester) async {
    final (surface, _) = await show(tester);
    String row0() => String.fromCharCodes([
      for (var c = 0; c < 6; c++) surface.engine.grid.codepointAt(0, c),
    ]);
    surface.feed(utf8.encode('\x1b[2J\x1b[H'));
    await settle(tester);
    // The program begins a synchronized update and dies before ending it.
    // The engine's own tests show the hold; here the view catches up once
    // the update's deadline has passed, with no further output.
    surface.feed(utf8.encode('\x1b[?2026hfrozen'));
    for (var i = 0; i < 30 && row0() != 'frozen'; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(row0(), 'frozen');
  });

  testWidgets('a query sent in a synchronized update that never ends is '
      'answered once its deadline has passed', (tester) async {
    final (surface, _) = await show(tester);
    final sent = <int>[];
    final sub = surface.input.listen(sent.addAll);
    addTearDown(sub.cancel);
    surface.feed(utf8.encode('\x1b[2J\x1b[H'));
    await settle(tester);
    // The program asks for the cursor position inside the update and waits
    // for the reply, with no further output.
    surface.feed(utf8.encode('\x1b[?2026h\x1b[6n'));
    for (var i = 0; i < 30 && sent.isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(latin1.decode(sent), '\x1b[1;1R');
  });

  testWidgets('a mouse drag selects text', (tester) async {
    final (surface, key) = await show(tester);
    surface.feed(utf8.encode('\x1b[2J\x1b[H${'hello\r\n' * 3}'));
    await settle(tester);

    final box = key.currentContext!.findRenderObject()! as RenderBox;
    final origin = box.localToGlobal(Offset.zero);
    final drag = await tester.startGesture(
      origin + const Offset(1, 12),
      kind: PointerDeviceKind.mouse,
      buttons: kPrimaryButton,
    );
    for (var x = 20.0; x <= 300; x += 20) {
      await drag.moveTo(origin + Offset(x, 12));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await drag.up();
    await settle(tester);

    expect(surface.engine.selectionText(), 'hello');
  });

  testWidgets('a right click goes to a program that asked for mouse reports', (
    tester,
  ) async {
    final (surface, key) = await show(tester);
    final sent = <int>[];
    final sub = surface.input.listen(sent.addAll);
    addTearDown(sub.cancel);
    // Click reporting in SGR encoding, as a TUI turns it on.
    surface.feed(utf8.encode('\x1b[2J\x1b[H\x1b[?1000h\x1b[?1006h'));
    await settle(tester);

    final box = key.currentContext!.findRenderObject()! as RenderBox;
    final click = await tester.startGesture(
      box.localToGlobal(const Offset(40, 40)),
      kind: PointerDeviceKind.mouse,
      buttons: kSecondaryButton,
    );
    await tester.pump(const Duration(milliseconds: 16));
    await click.up();
    await settle(tester);

    // Button 2 pressed, then released, at the same cell.
    expect(
      latin1.decode(sent),
      matches(RegExp(r'^\x1b\[<2;(\d+;\d+)M\x1b\[<2;\1m$')),
    );
  });

  testWidgets('moving with no button held is reported under all-motion mode', (
    tester,
  ) async {
    final (surface, key) = await show(tester);
    final sent = <int>[];
    final sub = surface.input.listen(sent.addAll);
    addTearDown(sub.cancel);
    // All-motion reporting (DEC 1003) in SGR encoding.
    surface.feed(utf8.encode('\x1b[2J\x1b[H\x1b[?1003h\x1b[?1006h'));
    await settle(tester);

    final box = key.currentContext!.findRenderObject()! as RenderBox;
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: box.localToGlobal(const Offset(40, 40)));
    await mouse.moveTo(box.localToGlobal(const Offset(120, 80)));
    await settle(tester);

    // Motion with no button: 32 + 3.
    expect(latin1.decode(sent), matches(RegExp(r'\x1b\[<35;\d+;\d+M')));
  });

  testWidgets('Ctrl+Shift+F opens a search that marks the matches', (
    tester,
  ) async {
    final (surface, key) = await show(tester);
    surface.feed(utf8.encode('\x1b[2J\x1b[Halpha\r\nneedle here\r\nomega\r\n'));
    await settle(tester);

    // A click focuses the view.
    final box = key.currentContext!.findRenderObject()! as RenderBox;
    final click = await tester.startGesture(
      box.localToGlobal(const Offset(400, 300)),
      kind: PointerDeviceKind.mouse,
      buttons: kPrimaryButton,
    );
    await click.up();
    await settle(tester);

    expect(find.byType(TextField).hitTestable(), findsNothing);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await settle(tester);

    final field = find.byType(TextField).hitTestable();
    expect(field, findsOneWidget);
    await tester.enterText(field, 'needle');
    await settle(tester);

    final grid = surface.engine.grid;
    final marked = [
      for (var c = 0; c < 11; c++)
        isMatch(grid.flagsAt(1, c)) || isCurrentMatch(grid.flagsAt(1, c)),
    ];
    expect(marked, [...List.filled(6, true), ...List.filled(5, false)]);
  });

  testWidgets('adjacent rows of one background colour leave no seam', (
    tester,
  ) async {
    final (surface, key) = await show(tester);
    // Every cell gets the same non-default background.
    surface.feed(utf8.encode('\x1b[48;2;0;0;200m\x1b[2J\x1b[H'));
    await settle(tester);

    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    // Fractional and whole pixel ratios put row edges between pixels.
    for (final ratio in [1.0, 1.25, 1.5]) {
      final image = await boundary.toImage(pixelRatio: ratio);
      final rgba = (await image.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      ))!;
      final seams = <String>[];
      for (final x in [image.width ~/ 4, image.width * 3 ~/ 4]) {
        // Outside the grid (the view's leftover padding) is not painted; the
        // grid's first and last pixel rows are its outer edge, not a seam
        // between rows.
        bool opaque(int y) =>
            rgba.getUint8((y * image.width + x) * 4 + 3) == 255;
        final top = List.generate(image.height, (y) => y).firstWhere(opaque);
        final bottom = List.generate(image.height, (y) => y).lastWhere(opaque);
        for (var y = top + 1; y < bottom; y++) {
          final o = (y * image.width + x) * 4;
          final rgb = (
            rgba.getUint8(o),
            rgba.getUint8(o + 1),
            rgba.getUint8(o + 2),
          );
          if (rgb != (0, 0, 200)) seams.add('($x,$y) $rgb');
        }
      }
      image.dispose();
      expect(seams, isEmpty, reason: 'pixel ratio $ratio');
    }
  });

  testWidgets('underlined spaces draw their underline', (tester) async {
    final (surface, key) = await show(tester);
    // Red underlined spaces, nothing else on the screen.
    surface.feed(
      utf8.encode('\x1b[2J\x1b[H\x1b[38;2;255;0;0m\x1b[4m          \x1b[0m'),
    );
    await settle(tester);

    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage();
    final rgba = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
    var red = 0;
    for (var i = 0; i < rgba.lengthInBytes; i += 4) {
      if (rgba.getUint8(i) > 200 &&
          rgba.getUint8(i + 1) < 60 &&
          rgba.getUint8(i + 2) < 60) {
        red++;
      }
    }
    image.dispose();
    expect(red, greaterThan(0));
  });
}

final _alternateTheme = latticeTheme.copyWith(
  terminal: (
    text: (
      foreground: const Color(0xFFE0F3FF),
      background: const Color(0xFF101A26),
    ),
    ansi: AnsiPalette(
      normal: (
        const Color(0xFF050C19),
        const Color(0xFFFF9099),
        const Color(0xFF89DC99),
        const Color(0xFFF4BB71),
        const Color(0xFF88A5FA),
        const Color(0xFFFFADE8),
        const Color(0xFF6ACBCC),
        const Color(0xFFC9CFD9),
      ),
      bright: latticeTheme.terminal.ansi.bright,
    ),
    selection: const Color(0x30114488),
    searchMatch: (
      foreground: const Color(0xFFE0F3FF),
      background: const Color(0xFF335675),
    ),
    searchFocused: (
      foreground: const Color(0xFF0A1426),
      background: const Color(0xFF81A7F2),
    ),
    hint: latticeTheme.terminal.hint,
    preedit: (
      foreground: const Color(0xFFEDF5FF),
      background: const Color(0xFF243850),
    ),
    bell: latticeTheme.terminal.bell,
  ),
  surfaces: (
    base: latticeTheme.surfaces.base,
    sunken: latticeTheme.surfaces.sunken,
    raised: const Color(0xFF23314D),
    selected: latticeTheme.surfaces.selected,
    attention: latticeTheme.surfaces.attention,
    terminal: const Color(0xFF101A26),
  ),
  edges: (
    subtle: latticeTheme.edges.subtle,
    strong: latticeTheme.edges.strong,
    focus: const Color(0xFFAAC6F8),
  ),
);

int _rgb(Color color) => color.toARGB32() & 0xFFFFFF;

Future<(AlacrittySurface, GlobalKey)> _showTheme(
  WidgetTester tester,
  KumikoTheme theme,
) async {
  final surface = AlacrittySurface(theme: theme);
  addTearDown(surface.dispose);
  final ready = surface.size.first;
  final key = GlobalKey();
  await tester.pumpWidget(
    MaterialApp(
      theme: latticeMaterialTheme,
      home: Center(
        child: SizedBox(
          width: 800,
          height: 400,
          child: RepaintBoundary(key: key, child: surface.view),
        ),
      ),
    ),
  );
  await ready;
  await tester.pump();
  return (surface, key);
}

Future<void> _feed(
  WidgetTester tester,
  AlacrittySurface surface,
  String text,
) async {
  final drained = Completer<void>();
  var fed = false;
  final pending = surface.pending;
  void update() {
    if (pending.value > 0) {
      fed = true;
    } else if (fed && !drained.isCompleted) {
      drained.complete();
    }
  }

  pending.addListener(update);
  try {
    surface.feed(utf8.encode(text));
    await drained.future;
  } finally {
    pending.removeListener(update);
  }
  await tester.pump();
}

Future<Color> _pixel(WidgetTester tester, GlobalKey key, Offset pixel) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(key));
  final image = await boundary.toImage();
  try {
    final bytes = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
    final at = (pixel.dy.floor() * image.width + pixel.dx.floor()) * 4;
    return Color.fromARGB(
      bytes.getUint8(at + 3),
      bytes.getUint8(at),
      bytes.getUint8(at + 1),
      bytes.getUint8(at + 2),
    );
  } finally {
    image.dispose();
  }
}
