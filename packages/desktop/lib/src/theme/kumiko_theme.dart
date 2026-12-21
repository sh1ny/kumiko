import 'package:material_ui/material_ui.dart';

part 'lattice.dart';
part 'material_theme.dart';
part 'theme_contrast.dart';

typedef ColorPair = ({Color foreground, Color background});

TextStyle settingsOverviewText(KumikoTheme theme) =>
    theme.typography.material.bodyMedium!.copyWith(
      fontSize: 12,
      height: 1.45,
      fontWeight: FontWeight.w400,
      letterSpacing: 0,
    );

TextStyle settingsOverviewValue(KumikoTheme theme) =>
    settingsOverviewText(theme)
        .copyWith(color: theme.text.secondary, fontWeight: FontWeight.w500);

TextStyle settingsOverviewTitle(KumikoTheme theme, {bool provider = false}) =>
    settingsOverviewText(theme)
        .copyWith(fontSize: provider ? 13 : 14, fontWeight: FontWeight.w600);

TextStyle settingsSelectorText(KumikoTheme theme) =>
    settingsOverviewText(theme)
        .copyWith(fontSize: 13, color: theme.text.secondary);

TextStyle settingsFieldLabel(KumikoTheme theme) => theme
    .typography
    .material
    .labelMedium!
    .copyWith(fontWeight: FontWeight.w400);

Color settingsRowHover(KumikoTheme theme) => Color.alphaBlend(
  theme.surfaces.selected.withValues(alpha: 0.6),
  theme.surfaces.base,
);

/// [style] with the weight Flutter's text widgets add when the platform asks
/// for bold text, for laying out text again exactly as such a widget shows
/// it.
TextStyle platformTextStyle(BuildContext context, TextStyle style) =>
    MediaQuery.boldTextOf(context)
    ? style.merge(const TextStyle(fontWeight: FontWeight.bold))
    : style;
typedef SurfaceTokens = ({
  Color base,
  Color sunken,
  Color raised,
  Color selected,
  Color attention,
  Color terminal,
});
typedef TextTokens = ({
  Color primary,
  Color secondary,
  Color muted,
  Color onAccent,
});
typedef StatusTokens = ({ColorPair ok, ColorPair warning, ColorPair error});
typedef EdgeTokens = ({Color subtle, Color strong, Color focus});
typedef OrnamentTokens = ({Color ink, double pitch, double stroke});
typedef SpacingTokens = ({
  double hairline,
  double tight,
  double xs,
  double rowInset,
  double sm,
  double inline,
  double md,
  double indent,
  double lg,
  double blockGap,
  double icon,
  double xl,
  double xxl,
  double xxxl,
  double turnGap,
});
typedef RadiusTokens = ({
  double small,
  double medium,
  double large,
  double pill,
});
typedef TypeTokens = ({
  String bodyFamily,
  String displayFamily,
  String monoFamily,
  TextTheme material,
  TextStyle mono,
  TextStyle strong,
  TextStyle emphasis,
  AgentTypeRoles agent,
  double terminalSize,
  double terminalLineHeight,
});

/// The text roles of an agent chat (design D12): each has its own size,
/// weight and family, so prose, tool lines, output and thinking read apart.
/// Colours come from the text and surface roles where each is used.
typedef AgentTypeRoles = ({
  TextStyle prose,
  TextStyle user,
  TextStyle name,
  TextStyle verb,
  TextStyle subject,
  TextStyle summary,
  TextStyle output,
  TextStyle inputName,
  TextStyle inputValue,
  TextStyle thinking,
  TextStyle title,
  TextStyle detail,
  TextStyle notice,
});
typedef DiffTokens = ({
  ColorPair context,
  ColorPair addition,
  ColorPair removal,
  ColorPair hunk,
});

typedef AnsiBank = (Color, Color, Color, Color, Color, Color, Color, Color);

final class AnsiPalette {
  const AnsiPalette({required this.normal, required this.bright});

  final AnsiBank normal;
  final AnsiBank bright;

  /// SGR order: black, red, green, yellow, blue, magenta, cyan, white.
  List<Color> get colors => [..._bank(normal), ..._bank(bright)];

  static List<Color> _bank(AnsiBank bank) => [
    bank.$1,
    bank.$2,
    bank.$3,
    bank.$4,
    bank.$5,
    bank.$6,
    bank.$7,
    bank.$8,
  ];
}

typedef TerminalTokens = ({
  ColorPair text,
  AnsiPalette ansi,
  Color selection,
  ColorPair searchMatch,
  ColorPair searchFocused,
  ColorPair hint,
  ColorPair preedit,
  Color bell,
});

/// The selected appearance. Material widgets and native adapters project this
/// value; none of them chooses an independent palette.
final class KumikoTheme extends ThemeExtension<KumikoTheme> {
  const KumikoTheme({
    required this.brightness,
    required this.surfaces,
    required this.text,
    required this.accent,
    required this.accentHover,
    required this.accentPressed,
    required this.accentSoft,
    required this.status,
    required this.edges,
    required this.ornament,
    required this.spacing,
    required this.radius,
    required this.typography,
    required this.terminal,
    required this.diff,
    required this.scrim,
  });

  final Brightness brightness;
  final SurfaceTokens surfaces;
  final TextTokens text;
  final Color accent;
  final Color accentHover;
  final Color accentPressed;
  final Color accentSoft;
  final StatusTokens status;
  final EdgeTokens edges;
  final OrnamentTokens ornament;
  final SpacingTokens spacing;
  final RadiusTokens radius;
  final TypeTokens typography;
  final TerminalTokens terminal;
  final DiffTokens diff;
  final Color scrim;

  ColorPair get caption =>
      (foreground: text.primary, background: surfaces.base);

  static KumikoTheme of(BuildContext context) =>
      Theme.of(context).extension<KumikoTheme>()!;

  @override
  KumikoTheme copyWith({
    Brightness? brightness,
    SurfaceTokens? surfaces,
    TextTokens? text,
    Color? accent,
    Color? accentHover,
    Color? accentPressed,
    Color? accentSoft,
    StatusTokens? status,
    EdgeTokens? edges,
    OrnamentTokens? ornament,
    SpacingTokens? spacing,
    RadiusTokens? radius,
    TypeTokens? typography,
    TerminalTokens? terminal,
    DiffTokens? diff,
    Color? scrim,
  }) => KumikoTheme(
    brightness: brightness ?? this.brightness,
    surfaces: surfaces ?? this.surfaces,
    text: text ?? this.text,
    accent: accent ?? this.accent,
    accentHover: accentHover ?? this.accentHover,
    accentPressed: accentPressed ?? this.accentPressed,
    accentSoft: accentSoft ?? this.accentSoft,
    status: status ?? this.status,
    edges: edges ?? this.edges,
    ornament: ornament ?? this.ornament,
    spacing: spacing ?? this.spacing,
    radius: radius ?? this.radius,
    typography: typography ?? this.typography,
    terminal: terminal ?? this.terminal,
    diff: diff ?? this.diff,
    scrim: scrim ?? this.scrim,
  );

  // Never synthesize an unchecked intermediate palette.
  @override
  KumikoTheme lerp(KumikoTheme? other, double t) =>
      other != null && t >= 1 ? other : this;
}
