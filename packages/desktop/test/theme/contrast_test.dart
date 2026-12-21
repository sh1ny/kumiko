import 'package:desktop/src/theme/kumiko_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('Text and strong edges meet their thresholds after compositing', () {
    final pairs = contrastPairs(latticeTheme);
    expect(_failures(pairs), isEmpty);
    expect(
      pairs.map((pair) => pair.label),
      containsAll(<String>[
        'text.muted / attention / ornament intersection',
        'text.muted / attention selected / ornament intersection',
        'button.label / accent / focused',
        'button.label / accent / hovered',
        'button.label / accent / pressed',
        'focus.inner / accent / focused and hovered',
        'focus.inner / accent / focused and pressed',
        'focus.outer / button inner edge / focused',
        'border.strong / selected / normal',
        'focus.inner / accent / focused',
        'caption.text / caption / normal',
        'status.warning / raised / normal',
        'status.warning / settings row hover / normal',
        'text.accent / accent soft / normal',
      ]),
    );
  });

  test(
    'A low contrast theme reports the failing role, background and state',
    () {
      final theme = latticeTheme.copyWith(
        text: (
          primary: latticeTheme.text.primary,
          secondary: latticeTheme.text.secondary,
          muted: latticeTheme.surfaces.attention,
          onAccent: latticeTheme.text.onAccent,
        ),
      );
      final failures = _failures(contrastPairs(theme));
      expect(
        failures,
        contains('text.muted / attention / ornament intersection'),
      );
      expect(failures, isNot(contains('text.primary / base / normal')));
    },
  );

  test('ANSI Black stays dark and the other fifteen slots are readable on the '
      'terminal background', () {
    final terminal = latticeTheme.terminal;
    final swatches = terminal.ansi.colors;
    expect(swatches, hasLength(16));
    expect(swatches.toSet(), hasLength(16));
    expect(
      _ratio(terminal.text.foreground, swatches.first),
      greaterThanOrEqualTo(4.5),
    );
    expect(_ratio(swatches.first, terminal.text.background), lessThan(4.5));
    for (var index = 1; index < swatches.length; index++) {
      expect(
        _ratio(swatches[index], terminal.text.background),
        greaterThanOrEqualTo(4.5),
        reason: 'ANSI slot $index as terminal text',
      );
    }
  });

  test('Diff context, additions, removals and hunk labels each have legible '
      'theme pairs', () {
    final diff = latticeTheme.diff;
    expect(diff.addition.background, isNot(diff.removal.background));
    expect(diff.hunk.background, isNot(diff.context.background));
    for (final (label, pair) in [
      ('context', diff.context),
      ('addition', diff.addition),
      ('removal', diff.removal),
      ('hunk', diff.hunk),
    ]) {
      expect(
        _ratio(pair.foreground, pair.background),
        greaterThanOrEqualTo(4.5),
        reason: label,
      );
    }
  });
}

List<String> _failures(Iterable<ThemeContrastPair> pairs) => [
  for (final pair in pairs)
    if (_ratio(pair.foreground, pair.background) < pair.minimum) pair.label,
];

double _ratio(Color foreground, Color background) {
  final a = Color.alphaBlend(foreground, background).computeLuminance();
  final b = background.computeLuminance();
  return a > b ? (a + 0.05) / (b + 0.05) : (b + 0.05) / (a + 0.05);
}
