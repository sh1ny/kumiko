part of 'kumiko_theme.dart';

const _clear = Color(0x00000000);

enum _Control { primary, tonal, quiet, outlined, floating }

/// Default styling for the Material controls used by the desktop.
ThemeData materialTheme(KumikoTheme theme) {
  final s = theme.surfaces;
  final text = theme.text;
  final e = theme.edges;
  final type = theme.typography.material.apply(
    bodyColor: text.primary,
    displayColor: text.primary,
  );
  final shape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(theme.radius.medium),
  );

  return ThemeData(
    extensions: [theme],
    brightness: theme.brightness,
    colorScheme: ColorScheme(
      brightness: theme.brightness,
      primary: theme.accent,
      onPrimary: text.onAccent,
      primaryContainer: theme.accentSoft,
      onPrimaryContainer: text.primary,
      secondary: text.secondary,
      onSecondary: text.onAccent,
      secondaryContainer: s.selected,
      onSecondaryContainer: text.primary,
      tertiary: theme.status.warning.foreground,
      onTertiary: text.onAccent,
      tertiaryContainer: theme.status.warning.background,
      onTertiaryContainer: text.primary,
      error: theme.status.error.foreground,
      onError: text.onAccent,
      errorContainer: theme.status.error.background,
      onErrorContainer: text.primary,
      surface: s.base,
      onSurface: text.primary,
      onSurfaceVariant: text.secondary,
      surfaceDim: s.sunken,
      surfaceBright: s.raised,
      surfaceContainerLowest: s.sunken,
      surfaceContainerLow: s.raised,
      surfaceContainer: s.raised,
      surfaceContainerHigh: s.selected,
      surfaceContainerHighest: s.selected,
      inverseSurface: text.primary,
      onInverseSurface: s.base,
      inversePrimary: text.onAccent,
      outline: e.strong,
      outlineVariant: e.subtle,
      shadow: theme.scrim,
      scrim: theme.scrim,
      surfaceTint: _clear,
    ),
    fontFamily: theme.typography.bodyFamily,
    textTheme: type,
    applyElevationOverlayColor: false,
    scaffoldBackgroundColor: s.base,
    canvasColor: s.raised,
    cardColor: s.raised,
    primaryColor: theme.accent,
    disabledColor: text.muted,
    dividerColor: e.subtle,
    hintColor: text.muted,
    focusColor: s.selected,
    hoverColor: s.selected,
    highlightColor: s.selected,
    splashFactory: NoSplash.splashFactory,
    iconTheme: IconThemeData(color: text.secondary),
    appBarTheme: AppBarThemeData(
      backgroundColor: s.raised,
      foregroundColor: text.primary,
      surfaceTintColor: _clear,
      titleTextStyle: type.titleLarge,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: s.raised,
      surfaceTintColor: _clear,
      titleTextStyle: type.headlineSmall,
      contentTextStyle: type.bodyMedium,
      barrierColor: theme.scrim,
      shape: shape,
    ),
    cardTheme: CardThemeData(
      color: s.raised,
      surfaceTintColor: _clear,
      shape: shape,
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: s.raised,
      shape: shape,
      surfaceTintColor: _clear,
      textStyle: type.bodyMedium,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.disabled)
            ? type.bodyMedium?.copyWith(color: text.muted)
            : type.bodyMedium,
      ),
    ),
    inputDecorationTheme: themedInput(theme),
    filledButtonTheme: FilledButtonThemeData(
      style: _button(theme, _Control.primary),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: _button(theme, _Control.outlined),
    ),
    textButtonTheme: TextButtonThemeData(style: _button(theme, _Control.quiet)),
    iconButtonTheme: IconButtonThemeData(style: _button(theme, _Control.quiet)),
    listTileTheme: ListTileThemeData(
      textColor: text.primary,
      iconColor: text.secondary,
      selectedColor: text.primary,
      selectedTileColor: s.selected,
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: theme.accent,
      selectionColor: theme.accentSoft,
      selectionHandleColor: theme.accent,
    ),
    dividerTheme: DividerThemeData(
      color: e.subtle,
      thickness: theme.spacing.hairline,
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: theme.accent,
      linearTrackColor: s.sunken,
    ),
    scrollbarTheme: ScrollbarThemeData(
      thumbColor: WidgetStatePropertyAll(e.strong),
      radius: Radius.circular(theme.radius.small),
    ),
    tooltipTheme: themedTooltip(theme),
  );
}

InputDecorationThemeData themedInput(KumikoTheme theme) {
  final type = theme.typography.material.bodySmall!;
  final error = theme.status.error.foreground;
  final edge = theme.edges;
  OutlineInputBorder border(Color color, {bool focused = false}) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(theme.radius.small),
        borderSide: BorderSide(
          color: color,
          width: focused ? theme.spacing.tight : theme.spacing.hairline,
        ),
      );
  final resting = border(edge.strong);
  return InputDecorationThemeData(
    filled: true,
    fillColor: theme.surfaces.sunken,
    labelStyle: type.copyWith(color: theme.text.secondary),
    hintStyle: type.copyWith(color: theme.text.muted),
    helperStyle: type.copyWith(color: theme.text.muted),
    errorStyle: type.copyWith(color: error),
    border: resting,
    enabledBorder: resting,
    disabledBorder: resting,
    focusedBorder: border(edge.focus, focused: true),
    errorBorder: border(error),
    focusedErrorBorder: border(error, focused: true),
  );
}

TooltipThemeData themedTooltip(KumikoTheme theme) => TooltipThemeData(
  decoration: BoxDecoration(
    color: theme.surfaces.raised,
    border: Border.all(color: theme.edges.strong),
    borderRadius: BorderRadius.circular(theme.radius.small),
  ),
  textStyle: theme.typography.material.bodySmall!.copyWith(
    color: theme.text.primary,
  ),
);

ButtonStyle quietControl(KumikoTheme theme) => _button(theme, _Control.quiet);

ButtonStyle tonalControl(KumikoTheme theme) => _button(theme, _Control.tonal);

ButtonStyle floatingControl(KumikoTheme theme) =>
    _button(theme, _Control.floating);

ButtonStyle _button(KumikoTheme theme, _Control control) {
  final shape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(
      control == _Control.floating ? theme.radius.pill : theme.radius.small,
    ),
  );
  return ButtonStyle(
    shape: WidgetStatePropertyAll(shape),
    backgroundColor: WidgetStateProperty.resolveWith(
      (states) => _buttonPaint(theme, control, states).background,
    ),
    foregroundColor: WidgetStateProperty.resolveWith(
      (states) => _buttonPaint(theme, control, states).foreground,
    ),
    iconColor: WidgetStateProperty.resolveWith(
      (states) => _buttonPaint(theme, control, states).foreground,
    ),
    overlayColor: const WidgetStatePropertyAll(_clear),
    backgroundBuilder: control == _Control.primary
        ? (_, states, child) {
            final paint = _buttonPaint(theme, control, states);
            final inner = paint.innerEdge;
            if (inner == null) return child!;
            // Material paints the outer stroke on top of this wider one.
            return DecoratedBox(
              decoration: ShapeDecoration(
                shape: shape.copyWith(
                  side: BorderSide(
                    color: inner,
                    width: theme.spacing.tight * 2,
                  ),
                ),
              ),
              child: child,
            );
          }
        : null,
    side: WidgetStateProperty.resolveWith((states) {
      final paint = _buttonPaint(theme, control, states);
      if (paint.edge == null) return BorderSide.none;
      return BorderSide(
        color: paint.edge!,
        width: states.contains(WidgetState.focused)
            ? theme.spacing.tight
            : theme.spacing.hairline,
      );
    }),
  );
}

({Color foreground, Color background, Color? edge, Color? innerEdge})
_buttonPaint(KumikoTheme t, _Control control, Set<WidgetState> states) {
  final disabled = states.contains(WidgetState.disabled);
  final focused = !disabled && states.contains(WidgetState.focused);
  final active =
      !disabled &&
      (states.contains(WidgetState.hovered) ||
          states.contains(WidgetState.pressed));
  return (
    foreground: switch (control) {
      _ when disabled => t.text.muted,
      _Control.primary => t.text.onAccent,
      _Control.quiet when states.contains(WidgetState.selected) => t.accent,
      _Control.quiet => t.text.secondary,
      _ => t.text.primary,
    },
    background: switch (control) {
      _Control.primary when disabled => t.surfaces.selected,
      _Control.primary when states.contains(WidgetState.pressed) =>
        t.accentPressed,
      _Control.primary when states.contains(WidgetState.hovered) =>
        t.accentHover,
      _Control.primary => t.accent,
      _Control.tonal => active ? t.accentSoft : t.surfaces.selected,
      _Control.outlined => active ? t.surfaces.selected : t.surfaces.raised,
      _Control.floating => active ? t.accentSoft : t.surfaces.selected,
      _Control.quiet => active ? t.surfaces.selected : _clear,
    },
    edge: switch (control) {
      _ when focused => t.edges.focus,
      _Control.outlined || _Control.floating => t.edges.strong,
      _ => null,
    },
    innerEdge: control == _Control.primary && focused ? t.text.onAccent : null,
  );
}
