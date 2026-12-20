part of 'kumiko_theme.dart';

const _base = Color(0xFF16130F);
const _sunken = Color(0xFF13100C);
const _raised = Color(0xFF1D1914);
const _selected = Color(0xFF2A231B);
const _attention = Color(0xFF221B12);
const _terminal = Color(0xFF0F0D0A);
const _primary = Color(0xFFEDE6DA);
const _secondary = Color(0xFFCFC6B8);
const _muted = Color(0xFFA89F90);
const _accent = Color(0xFFE2B26C);
const _onAccent = Color(0xFF1A140C);
const _green = Color(0xFF7FCB8A);
const _red = Color(0xFFE8907A);
const _body = 'Inter';
const _display = 'Shippori Mincho';
const _mono = 'JetBrains Mono';

/// Lattice follows the November workbench mockup. Its strong border is a
/// little lighter so it also clears the gate over a lattice intersection.
const latticeTheme = KumikoTheme(
  brightness: Brightness.dark,
  surfaces: (
    base: _base,
    sunken: _sunken,
    raised: _raised,
    selected: _selected,
    attention: _attention,
    terminal: _terminal,
  ),
  text: (
    primary: _primary,
    secondary: _secondary,
    muted: _muted,
    onAccent: _onAccent,
  ),
  accent: _accent,
  accentHover: Color(0xFFF2BE74),
  accentPressed: Color(0xFFCBA061),
  accentSoft: Color(0xFF34291C),
  status: (
    ok: (foreground: _green, background: Color(0xFF1F2820)),
    warning: (foreground: _accent, background: _attention),
    error: (foreground: _red, background: Color(0xFF33211A)),
  ),
  edges: (subtle: Color(0xFF2E2820), strong: Color(0xFF8F806E), focus: _accent),
  ornament: (ink: Color(0x10E2B26C), pitch: 11, stroke: 1),
  spacing: (
    hairline: 1,
    tight: 2,
    xs: 4,
    rowInset: 6,
    sm: 8,
    inline: 10,
    md: 12,
    indent: 14,
    lg: 16,
    blockGap: 14,
    icon: 18,
    xl: 20,
    xxl: 24,
    xxxl: 32,
    turnGap: 32,
  ),
  radius: (small: 6, medium: 10, large: 14, pill: 999),
  typography: (
    bodyFamily: _body,
    displayFamily: _display,
    monoFamily: _mono,
    material: TextTheme(
      displayLarge: TextStyle(
        fontFamily: _display,
        fontSize: 32,
        fontWeight: FontWeight.w700,
      ),
      displayMedium: TextStyle(
        fontFamily: _display,
        fontSize: 28,
        fontWeight: FontWeight.w700,
      ),
      displaySmall: TextStyle(
        fontFamily: _display,
        fontSize: 24,
        fontWeight: FontWeight.w700,
      ),
      headlineLarge: TextStyle(
        fontFamily: _display,
        fontSize: 22,
        fontWeight: FontWeight.w700,
      ),
      headlineMedium: TextStyle(
        fontFamily: _display,
        fontSize: 20,
        fontWeight: FontWeight.w700,
      ),
      headlineSmall: TextStyle(
        fontFamily: _display,
        fontSize: 18,
        fontWeight: FontWeight.w700,
      ),
      titleLarge: TextStyle(
        fontFamily: _display,
        fontSize: 18,
        fontWeight: FontWeight.w700,
      ),
      titleMedium: TextStyle(
        fontFamily: _display,
        fontSize: 16,
        fontWeight: FontWeight.w600,
      ),
      titleSmall: TextStyle(
        fontFamily: _body,
        fontSize: 13,
        fontWeight: FontWeight.w600,
      ),
      bodyLarge: TextStyle(fontFamily: _body, fontSize: 14, height: 1.45),
      bodyMedium: TextStyle(fontFamily: _body, fontSize: 13, height: 1.45),
      bodySmall: TextStyle(fontFamily: _body, fontSize: 12, height: 1.45),
      labelLarge: TextStyle(
        fontFamily: _body,
        fontSize: 13,
        fontWeight: FontWeight.w500,
      ),
      labelMedium: TextStyle(
        fontFamily: _body,
        fontSize: 12,
        fontWeight: FontWeight.w500,
      ),
      labelSmall: TextStyle(
        fontFamily: _body,
        fontSize: 11,
        fontWeight: FontWeight.w500,
      ),
    ),
    mono: TextStyle(fontFamily: _mono, fontSize: 12, height: 1.55),
    strong: TextStyle(fontWeight: FontWeight.w600),
    emphasis: TextStyle(fontStyle: FontStyle.italic),
    agent: (
      prose: TextStyle(fontFamily: _body, fontSize: 14, height: 1.65),
      user: TextStyle(fontFamily: _body, fontSize: 14, height: 1.55),
      name: TextStyle(
        fontFamily: _body,
        fontSize: 12.5,
        fontWeight: FontWeight.w600,
      ),
      verb: TextStyle(
        fontFamily: _body,
        fontSize: 13,
        fontWeight: FontWeight.w600,
      ),
      subject: TextStyle(fontFamily: _mono, fontSize: 12.5),
      summary: TextStyle(
        fontFamily: _body,
        fontSize: 12,
        fontFeatures: [FontFeature.tabularFigures()],
      ),
      output: TextStyle(fontFamily: _mono, fontSize: 12, height: 1.6),
      inputName: TextStyle(fontFamily: _body, fontSize: 12),
      inputValue: TextStyle(fontFamily: _mono, fontSize: 12, height: 1.55),
      thinking: TextStyle(
        fontFamily: _body,
        fontSize: 13,
        height: 1.65,
        fontStyle: FontStyle.italic,
      ),
      title: TextStyle(
        fontFamily: _body,
        fontSize: 13,
        fontWeight: FontWeight.w600,
      ),
      detail: TextStyle(fontFamily: _body, fontSize: 12),
      notice: TextStyle(fontFamily: _body, fontSize: 12.5, height: 1.5),
    ),
    terminalSize: 14,
    terminalLineHeight: 1.2,
  ),
  terminal: (
    text: (foreground: _secondary, background: _terminal),
    ansi: AnsiPalette(
      normal: (
        Color(0xFF17120C),
        _red,
        _green,
        _accent,
        Color(0xFF83A9D8),
        Color(0xFFCDA1CE),
        Color(0xFF79BDB5),
        _secondary,
      ),
      bright: (
        Color(0xFF968A78),
        Color(0xFFFFC0A9),
        Color(0xFFA5E3A7),
        Color(0xFFF6D38F),
        Color(0xFFB3CFF2),
        Color(0xFFE3B9E0),
        Color(0xFFA3DFD3),
        _primary,
      ),
    ),
    selection: Color(0x55534127),
    searchMatch: (foreground: _primary, background: Color(0xFF665036)),
    searchFocused: (foreground: _onAccent, background: _accent),
    hint: (foreground: _onAccent, background: _accent),
    preedit: (foreground: _primary, background: _raised),
    bell: _accent,
  ),
  diff: (
    context: (foreground: _secondary, background: _terminal),
    addition: (foreground: _green, background: Color(0xFF1F2820)),
    removal: (foreground: _red, background: Color(0xFF33211A)),
    hunk: (foreground: _muted, background: _raised),
  ),
  scrim: Color(0x99100D0A),
);

final latticeMaterialTheme = materialTheme(latticeTheme);
