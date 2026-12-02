# ADR 0020: Desktop semantic theme and contrast

- **Status:** accepted
- **Date:** 2026-12-02
- **Source:** D61 and M2 change 8, `theme-tokens` (Itsaplan item 255)

## Context

The existing workbench needs one visual language before the checkout surfaces and new frame are built. The desktop styles standard controls and paints some of its own. The terminal engine and terminal view take separate appearance inputs. Both must start from the same theme.

## Decision

1. The desktop owns one immutable bundle for surfaces, text, accent, status, ornament, typography, radius, spacing, terminal and diff colours. It declares its brightness. Widgets read semantic roles from the bundle or its Material projection. They do not choose a fallback palette or repeat raw style values. The host, protocol and saved layout do not carry appearance.
2. Lattice is the only theme shipped in this change. It uses warm charcoal, a hinoki accent, faint lattice ornament, Inter, Shippori Mincho and JetBrains Mono. Ship the fonts as offline assets with their licences and provenance. Platform fallback covers missing glyphs, not missing packaged faces. This change adds no selector, saved theme format, OS appearance sync or live switching.
3. Theme-owned text must reach 4.5:1 on the backgrounds where Kumiko uses it. Strong borders and visible keyboard focus rings must reach 3:1 against their adjacent colours. Check effective colours after overlays and decoration, not only raw swatches. CI rejects raw desktop style literals outside the theme and rejects a theme that fails contrast.
4. Supply the terminal engine and renderer chrome from the same bundle through the existing terminal adapter. Preserve input, scrolling, selection and program colour semantics. ANSI Black stays dark for use as a background. Bright Black and the other fourteen swatches must reach 4.5:1 as text on the default terminal background. An explicitly requested ANSI Black foreground and program-selected colour pairs are outside the contrast guarantee. The theme supplies diff role pairs; a later change builds the diff view.
5. On Windows, use the theme's flag and caption colours on the existing native window at startup. Do not copy theme values into the runner, follow the OS light/dark preference, or replace native window buttons. Explicit DWM caption colours require Windows 11 build 22000 or newer. If DWM rejects the request, report it in developer startup output and continue with the themed client area. The platform may draw its own non-client colours for a high-contrast system theme.
6. Keep the existing workbench frame in this change. The project surfaces, mode switch and right panel are separate roadmap changes.

## Rejected alternatives

- Seed Material colours and add per-widget overrides. The terminal, custom widgets and standard controls would resolve appearance from different places.
- Restyle only the new frame. Existing screens would keep their old styling, and new features would have no common roles to use.
- Replace the native Windows caption. The existing buttons and close path need no change to apply Lattice.

## Consequences

A new surface uses the same roles as an existing one. Adding a theme requires a complete bundle and passing contrast tests. The desktop assets include the font files and their licences. Changing token values is local to the theme; changing the semantic roles requires checking the widgets and renderers that use them.
