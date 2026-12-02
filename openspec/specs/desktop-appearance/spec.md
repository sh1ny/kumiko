# desktop-appearance Specification

## Purpose

Give the Kumiko desktop a coherent built-in appearance and a contrast contract that applies wherever Kumiko chooses what the user sees.

## Requirements

### Requirement: The desktop uses a complete built-in theme

The desktop SHALL use Lattice as its built-in theme, independent of OS light or dark preference. Every application widget SHALL take its colours, typography, corner radii and spacing from semantic theme tokens. A theme SHALL declare whether it is dark or light. Lattice SHALL use warm charcoal surfaces, a hinoki accent, serif titles and a faint lattice ornament. Source: D61 and M2 change 8.

#### Scenario: Open and use the desktop with Lattice

- **WHEN** the user opens a workbench, a chat and a terminal, and opens an application dialog
- **THEN** the workbench, panes and dialog use the same Lattice theme, with distinct surfaces, serif titles, and accent and status treatments that retain their meanings

#### Scenario: Host is not connected under a light OS preference

- **WHEN** the desktop opens while the OS prefers light appearance and the host is starting or cannot connect
- **THEN** the status and recovery screen and its controls use dark Lattice rather than a light or unthemed screen

#### Scenario: The native Windows caption follows the selected theme

- **WHEN** the desktop starts on Windows with native caption colour support under a standard light or dark OS theme
- **THEN** the standard Windows caption is dark with Lattice, including when the OS prefers light appearance, and its standard window buttons remain native

#### Scenario: Windows rejects native caption styling

- **WHEN** the Windows runner cannot apply the caption appearance
- **THEN** the desktop reports the failure to its startup log and still opens the Lattice client area

### Requirement: Theme-owned text, edges and focus stay legible

A theme SHALL NOT ship unless its text colours have at least 4.5:1 contrast against the backgrounds on which Kumiko uses them, and its strong borders and visible keyboard focus rings have at least 3:1 contrast against their adjoining surfaces. Contrast SHALL use the rendered colours after compositing overlays. Source: D61 and M2 exit criteria.

#### Scenario: Contrast across the workbench and overlays

- **WHEN** the theme displays text on base, raised, sunken, selected, attention or terminal surfaces, including labels on accent fills and text under state overlays or ornament
- **THEN** each theme-owned text and background pairing reaches at least 4.5:1 and each strong edge or keyboard focus indicator reaches at least 3:1 against its adjoining surfaces

#### Scenario: A theme change drops a pair below the threshold

- **WHEN** a palette change makes a muted label, a focus ring or a strong border on a supported surface fail its applicable threshold, including after compositing
- **THEN** the automated contrast gate rejects that theme for shipping and identifies the failing role and surface

#### Scenario: ANSI Black stays usable as a background

- **WHEN** a program selects ANSI Black or Bright Black
- **THEN** ANSI Black remains dark enough for the theme's default foreground to reach 4.5:1 on it, and Bright Black is a distinct warm grey
- **AND** Bright Black and the other 14 non-Black swatches reach 4.5:1 as text on the default terminal background; explicitly requested ANSI Black text and program-selected colour pairs are outside that guarantee

### Requirement: Terminal and diff roles come from the theme

The theme SHALL supply the terminal's default foreground and background, normal and bright ANSI colours and renderer chrome colours. It SHALL also supply foreground and background roles for diff context, additions, removals and hunk labels. A program's explicit terminal colour choices SHALL retain their protocol meaning. Source: D61 and M2 exit criteria.

#### Scenario: Terminal uses theme colours

- **WHEN** a terminal shows default text, prints the normal and bright ANSI indices, and highlights a search result without the program having overridden the slots or default colours using OSC 4/10/11
- **THEN** default text and all 16 ANSI slots resolve to the active theme's palette, and search highlighting uses its theme colours

#### Scenario: Program specifies colours outside the theme palette

- **WHEN** a terminal program specifies an extended indexed colour or an explicit RGB colour
- **THEN** the terminal renders the specified colour rather than replacing or clamping it to a theme colour

#### Scenario: Program overrides and resets theme palette entries

- **WHEN** a terminal program uses OSC 4, 10 or 11 to override an ANSI slot, the default foreground or the default background, then resets the affected colour
- **THEN** cells using the overridden colour display the program's value until reset, and then use the active theme's value again

#### Scenario: A diff view uses changed lines next to context

- **WHEN** a diff consumer requests the theme roles for context, added and removed lines and hunk labels
- **THEN** it receives a legible foreground and background pair for each role without falling back to colours defined by the consumer
