import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_alacritty/flutter_alacritty.dart';

import '../theme/kumiko_theme.dart';
import 'terminal_surface.dart';

/// The `flutter_alacritty` adapter (ADR 0010): the engine is fed the host's
/// bytes and never starts a pseudo-terminal of its own. `RustLib.init()` must
/// have completed before the first [feed] or layout.
final class AlacrittySurface implements TerminalSurface {
  AlacrittySurface({
    required KumikoTheme theme,
    int scrollbackLimit = defaultScrollbackLimit,
  }) : this._(scrollbackLimit, _TerminalAppearance(theme));

  static TerminalSurfaceFactory forTheme(KumikoTheme theme) {
    final appearance = _TerminalAppearance(theme);
    return ({int scrollbackLimit = defaultScrollbackLimit}) =>
        AlacrittySurface._(scrollbackLimit, appearance);
  }

  AlacrittySurface._(this.scrollbackLimit, _TerminalAppearance appearance) {
    final config = appearance.config;
    _engine = TerminalEngine(
      config: config.copyWith(
        scrolling: config.scrolling.copyWith(history: scrollbackLimit),
      ),
    );
    // The view attaches only a controller it creates itself; selection and
    // search go through this one.
    _controller.attach(_engine);
    _view = _AlacrittyView(
      key: _viewKey,
      engine: _engine,
      controller: _controller,
      appearance: appearance,
      onPtyResize: (cols, rows) => _size.add(_lastSize = (cols, rows)),
    );
  }

  /// Loads the native engine; once, before the first surface is made.
  static Future<void> init() => RustLib.init();

  late final TerminalEngine _engine;

  /// The engine itself, for the engine bar test's grid checks.
  @visibleForTesting
  TerminalEngine get engine => _engine;
  late final Widget _view;
  final GlobalKey<_AlacrittyViewState> _viewKey = GlobalKey();
  final TerminalController _controller = TerminalController();
  final StreamController<(int, int)> _size =
      StreamController<(int, int)>.broadcast();
  (int, int)? _lastSize;

  @override
  final int scrollbackLimit;

  @override
  void feed(Uint8List bytes) => _engine.feed(bytes);

  @override
  ValueListenable<int> get pending => _engine.pending;

  @override
  Stream<Uint8List> get input => _engine.output;

  @override
  Stream<(int cols, int rows)> get size async* {
    if (_lastSize case final last?) yield last;
    yield* _size.stream;
  }

  @override
  Widget get view => _view;

  @override
  void requestFocus() => _viewKey.currentState?.focus();

  bool _disposed = false;

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    unawaited(_size.close());
    _controller.dispose();
    _engine.dispose();
  }
}

class _TerminalAppearance {
  _TerminalAppearance(KumikoTheme theme)
    : config = _terminalConfig(theme),
      preedit = TerminalPreeditStyle(
        background: theme.terminal.preedit.background,
        foreground: theme.terminal.preedit.foreground,
        underline: true,
        padding: EdgeInsets.symmetric(
          horizontal: theme.spacing.xs,
          vertical: theme.spacing.tight,
        ),
        radius: BorderRadius.circular(theme.radius.small),
        gap: theme.spacing.tight,
      ),
      search = _searchStyle(theme);

  final TerminalConfig config;
  late final TerminalTheme palette = config.theme;
  late final TerminalStyle textStyle = config.style;
  final TerminalPreeditStyle preedit;
  final TerminalSearchBarStyle search;
}

TerminalConfig _terminalConfig(KumikoTheme theme) {
  final defaults = TerminalConfig.defaults();
  final terminal = theme.terminal;
  return defaults.copyWith(
    colors: defaults.colors.copyWith(
      background: _rgb(terminal.text.background),
      foreground: _rgb(terminal.text.foreground),
      selection: _rgb(terminal.selection),
      selectionAlpha: terminal.selection.toARGB32() >> 24,
      ansi: terminal.ansi.colors.map(_rgb).toList(growable: false),
      searchMatchBg: _rgb(terminal.searchMatch.background),
      searchMatchFg: _rgb(terminal.searchMatch.foreground),
      searchFocusedBg: _rgb(terminal.searchFocused.background),
      searchFocusedFg: _rgb(terminal.searchFocused.foreground),
      hintStartBg: _rgb(terminal.hint.background),
      hintStartFg: _rgb(terminal.hint.foreground),
    ),
    font: defaults.font.copyWith(
      family: theme.typography.monoFamily,
      size: theme.typography.terminalSize,
      lineHeight: theme.typography.terminalLineHeight,
    ),
    bell: defaults.bell.copyWith(color: _rgb(terminal.bell)),
  );
}

int _rgb(Color color) => color.toARGB32() & 0xFFFFFF;

TerminalSearchBarStyle _searchStyle(KumikoTheme theme) {
  final spacing = theme.spacing;
  return TerminalSearchBarStyle(
    background: theme.surfaces.raised,
    icon: theme.text.secondary,
    invalid: theme.status.error.foreground,
    text: theme.typography.material.bodyLarge!.copyWith(
      color: theme.text.primary,
    ),
    hint: theme.typography.material.bodySmall!.copyWith(
      color: theme.text.muted,
    ),
    cursor: theme.accent,
    field: InputDecoration(
      isDense: true,
      contentPadding: EdgeInsets.symmetric(
        horizontal: spacing.sm,
        vertical: spacing.xs,
      ),
    ).applyDefaults(themedInput(theme)),
    buttons: quietControl(theme),
    tooltip: themedTooltip(theme),
    padding: EdgeInsets.symmetric(horizontal: spacing.sm, vertical: spacing.xs),
    leadingSize: spacing.lg,
    iconSize: spacing.icon,
    toggleExtent: spacing.xxxl,
    gap: spacing.sm,
  );
}

/// The engine's view with its scrollback search bar. The view leaves the
/// search bar to the host: its Ctrl+Shift+F only invokes
/// [ToggleSearchIntent].
class _AlacrittyView extends StatefulWidget {
  const _AlacrittyView({
    super.key,
    required this.engine,
    required this.controller,
    required this.appearance,
    required this.onPtyResize,
  });

  final TerminalEngine engine;
  final TerminalController controller;
  final _TerminalAppearance appearance;
  final void Function(int cols, int rows) onPtyResize;

  @override
  State<_AlacrittyView> createState() => _AlacrittyViewState();
}

class _AlacrittyViewState extends State<_AlacrittyView> {
  final GlobalKey<TerminalViewState> _viewKey = GlobalKey();
  bool _searchOpen = false;
  String _pattern = '';
  TerminalSearchOptions _options = const TerminalSearchOptions();

  void focus() => _viewKey.currentState?.requestTerminalFocus();

  void _search(String pattern) {
    _pattern = pattern;
    widget.controller.searchSet(pattern, options: _options);
  }

  void _setOptions(TerminalSearchOptions options) {
    setState(() => _options = options);
    _search(_pattern);
  }

  void _toggleSearch() {
    if (_searchOpen) {
      _closeSearch();
    } else {
      setState(() => _searchOpen = true);
    }
  }

  void _closeSearch() {
    setState(() {
      _searchOpen = false;
      _pattern = '';
    });
    widget.controller.searchClear();
    _viewKey.currentState?.requestTerminalFocus();
  }

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      // The view owns the engine's resize hook (it replaces
      // TerminalEngine.onPtyResize), so the size comes from the view.
      TerminalView(
        widget.engine,
        key: _viewKey,
        controller: widget.controller,
        theme: widget.appearance.palette,
        textStyle: widget.appearance.textStyle,
        preedit: widget.appearance.preedit,
        onPtyResize: widget.onPtyResize,
        actions: {
          ToggleSearchIntent: CallbackAction<ToggleSearchIntent>(
            onInvoke: (_) {
              _toggleSearch();
              return null;
            },
          ),
        },
      ),
      Positioned(
        left: 0,
        right: 0,
        bottom: 0,
        // Kept mounted so opening it costs nothing (the bar's own advice).
        child: Offstage(
          offstage: !_searchOpen,
          child: Material(
            type: MaterialType.transparency,
            child: ListenableBuilder(
              listenable: widget.controller,
              builder: (context, _) => TerminalSearchBar(
                chrome: widget.appearance.search,
                visible: _searchOpen,
                invalidPattern: !widget.controller.searchValid,
                caseSensitive: _options.caseSensitive,
                wholeWord: _options.wholeWord,
                regex: _options.regex,
                wrap: _options.wrap,
                onChanged: _search,
                onNext: widget.controller.searchNext,
                onPrev: widget.controller.searchPrev,
                onClose: _closeSearch,
                onCaseSensitiveChanged: (v) => _setOptions(
                  TerminalSearchOptions(
                    caseSensitive: v,
                    wholeWord: _options.wholeWord,
                    regex: _options.regex,
                    wrap: _options.wrap,
                  ),
                ),
                onWholeWordChanged: (v) => _setOptions(
                  TerminalSearchOptions(
                    caseSensitive: _options.caseSensitive,
                    wholeWord: v,
                    regex: _options.regex,
                    wrap: _options.wrap,
                  ),
                ),
                onRegexChanged: (v) => _setOptions(
                  TerminalSearchOptions(
                    caseSensitive: _options.caseSensitive,
                    wholeWord: _options.wholeWord,
                    regex: v,
                    wrap: _options.wrap,
                  ),
                ),
                onWrapChanged: (v) => _setOptions(
                  TerminalSearchOptions(
                    caseSensitive: _options.caseSensitive,
                    wholeWord: _options.wholeWord,
                    regex: _options.regex,
                    wrap: v,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ],
  );
}
