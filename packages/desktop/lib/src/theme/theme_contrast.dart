part of 'kumiko_theme.dart';

typedef ThemeContrastPair = ({
  String label,
  Color foreground,
  Color background,
  double minimum,
});

/// Authored foregrounds and the backgrounds the app draws beneath them.
/// The test gate consumes this projection; the runtime need not evaluate it.
Iterable<ThemeContrastPair> contrastPairs(KumikoTheme theme) sync* {
  final s = theme.surfaces;
  final t = theme.text;
  final e = theme.edges;
  final ornament = theme.ornament.ink;
  const normal = 'normal';
  const focused = 'focused';
  ThemeContrastPair pair(
    String role,
    String surface,
    Color foreground,
    Color background, {
    String state = normal,
    double minimum = 4.5,
  }) => (
    label: '$role / $surface / $state',
    foreground: foreground,
    background: background,
    minimum: minimum,
  );

  final surfaces = {
    'base': s.base,
    'sunken': s.sunken,
    'raised': s.raised,
    'selected': s.selected,
    'settings row hover': settingsRowHover(theme),
    'attention': s.attention,
    'terminal': s.terminal,
    'accent soft': theme.accentSoft,
    'warning': theme.status.warning.background,
    'error': theme.status.error.background,
    'success': theme.status.ok.background,
  };
  for (final entry in surfaces.entries) {
    final name = entry.key;
    final bg = entry.value;
    yield pair('text.primary', name, t.primary, bg);
    yield pair('text.secondary', name, t.secondary, bg);
    yield pair('text.muted', name, t.muted, bg);
    yield pair('text.accent', name, theme.accent, bg);
    yield pair('status.error', name, theme.status.error.foreground, bg);
    yield pair('status.warning', name, theme.status.warning.foreground, bg);
    yield pair('status.ok', name, theme.status.ok.foreground, bg);
    yield pair('border.strong', name, e.strong, bg, minimum: 3);
    yield pair('focus.outer', name, e.focus, bg, state: focused, minimum: 3);
  }
  for (final (name, base) in [
    ('base', s.base),
    ('attention', s.attention),
    ('attention selected', s.selected),
  ]) {
    final stroke = Color.alphaBlend(ornament, base);
    for (final (state, bg) in [
      ('ornament stroke', stroke),
      ('ornament intersection', Color.alphaBlend(ornament, stroke)),
    ]) {
      yield pair('text.primary', name, t.primary, bg, state: state);
      yield pair('text.secondary', name, t.secondary, bg, state: state);
      yield pair('text.muted', name, t.muted, bg, state: state);
      yield pair('text.accent', name, theme.accent, bg, state: state);
      yield pair('border.strong', name, e.strong, bg, state: state, minimum: 3);
      yield pair('focus.outer', name, e.focus, bg, state: state, minimum: 3);
    }
  }
  for (final control in _Control.values) {
    for (final (state, states) in const <(String, Set<WidgetState>)>[
      (normal, {}),
      ('disabled', {WidgetState.disabled}),
      ('hovered', {WidgetState.hovered}),
      ('pressed', {WidgetState.pressed}),
      ('selected', {WidgetState.selected}),
      ('selected and focused', {WidgetState.selected, WidgetState.focused}),
      (focused, {WidgetState.focused}),
      ('focused and hovered', {WidgetState.focused, WidgetState.hovered}),
      ('focused and pressed', {WidgetState.focused, WidgetState.pressed}),
    ]) {
      final paint = _buttonPaint(theme, control, states);
      final background = Color.alphaBlend(paint.background, s.raised);
      final surface =
          control == _Control.primary && !states.contains(WidgetState.disabled)
          ? 'accent'
          : control.name;
      yield pair(
        'button.label',
        surface,
        paint.foreground,
        background,
        state: state,
      );
      if (paint.innerEdge case final inner?) {
        yield pair(
          'focus.inner',
          surface,
          inner,
          background,
          state: state,
          minimum: 3,
        );
        // The outer ink is also checked against every surrounding surface above.
        yield pair(
          'focus.outer',
          'button inner edge',
          paint.edge!,
          inner,
          state: state,
          minimum: 3,
        );
      } else if (paint.edge case final edge?) {
        yield pair(
          'button.edge',
          surface,
          edge,
          background,
          state: state,
          minimum: 3,
        );
      }
    }
  }
  final term = theme.terminal;
  final selectedTerminal = Color.alphaBlend(
    term.selection,
    term.text.background,
  );
  yield pair(
    'terminal.text',
    'terminal',
    term.text.foreground,
    selectedTerminal,
    state: 'selection',
  );
  for (final (label, colors) in [
    ('caption', theme.caption),
    ('terminal', term.text),
    ('search match', term.searchMatch),
    ('focused search', term.searchFocused),
    ('terminal hint', term.hint),
    ('IME preedit', term.preedit),
    ('diff context', theme.diff.context),
    ('diff addition', theme.diff.addition),
    ('diff removal', theme.diff.removal),
    ('diff hunk', theme.diff.hunk),
  ]) {
    yield pair('$label.text', label, colors.foreground, colors.background);
  }
}
