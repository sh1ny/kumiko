# Theme tokens design

## Triage

| Trigger | Applies? | Evidence |
|---|---|---|
| T1 Components | Yes | A new desktop theme module supplies the app, shared Material controls, custom widget chrome and the terminal adapter. The app enters Material at `packages/desktop/lib/main.dart:161-178`; the terminal has separate engine and view inputs at `packages/desktop/lib/src/terminal/alacritty_surface.dart:13-28,136-154`. |
| T2 State | No | The selected bundle is immutable and fixed for a launch. No settings, cache of mutable appearance, or new state machine. |
| T3 Concurrency | Yes | Dart waits for one native caption acknowledgement before drawing the Windows window; no concurrent setting changes, new pipeline, or effect on terminal traffic or streaming. |
| T4 Boundaries | Yes | The semantic roles are a shared interface for current and later views. The terminal projects the roles through the existing renderer/config interface. Windows startup projects caption brightness and colours through a local runner method channel. |
| T5 Volume | No | Fixed token and colour tables; no new work per record or terminal byte. |
| T6 Risk | No | No new trust, process, storage or data-loss surface. |

TIER: FULL

## Context

- The owner approved [the proposal](proposal.md) on Itsaplan item 255. D61 defines the look and contrast contract; the mockup CSS supplies the base colours, type families and spacing scale (`design/ux-pass-2026-11/final.html:14-44`) and examples for permission, chat and diff (`:132-159,174-175,192-194` in that file).
- The root `MaterialApp` has no explicit theme (`packages/desktop/lib/main.dart:161-178`); neither does the separate debug terminal spike (`packages/desktop/lib/src/spike/terminal_spike.dart:24-33`). Workspace selection mixes `ColorScheme.secondaryContainer` and transparent, and spacing is written in the row (`packages/desktop/lib/src/workbench_page.dart:392-406`). Chat headings use Material titles but code text names a system monospace (`packages/desktop/lib/src/agent/agent_markdown.dart:189-212,253-275`). Keep restyling in the widget layer, not the Markdown parser or retained reply model.
- The terminal adapter initializes `TerminalConfig.defaults()` with a scrollback override and mounts a `TerminalView` without passing theme or font (`packages/desktop/lib/src/terminal/alacritty_surface.dart:13-28,136-154`). The package exports separate view inputs including `theme`, `textStyle` and IME colours (`third_party/flutter_alacritty/lib/ui/terminal_view.dart:95-118,132-139`); `TerminalConfig` projects the same colours to its view theme and native engine (`third_party/flutter_alacritty/lib/config/terminal_config.dart:491-504,524-549`). The terminal search bar currently owns fixed colours and spacing (`third_party/flutter_alacritty/lib/ui/search_bar.dart:94-173`); preedit already accepts colours but owns padding, corner radius and vertical offset (`third_party/flutter_alacritty/lib/ui/preedit_overlay.dart:8-17,34-51`).
- Native ANSI 0–15 use the configured palette, extended indexed colours use the existing cube/ramp, and RGB is packed as given (`third_party/rust_lib_flutter_alacritty/rust/src/engine.rs:909-929,932-970`); a live OSC override precedes configured indexed defaults (`:909-927` in that file). Retain that precedence.
- The terminal factory is invoked by the controller without a `BuildContext` (`packages/desktop/lib/src/terminal/terminal_controller.dart:249`) and accepts only `scrollbackLimit` (`packages/desktop/lib/src/terminal/terminal_surface.dart:41-44`). Today the workbench and debug entry points pass `AlacrittySurface.new` (`packages/desktop/lib/main.dart:26-33`; `packages/desktop/lib/spike_main.dart:46-50`).
- The Windows runner currently reads `AppsUseLightTheme` when the window is created and after a colourization message (`packages/desktop/windows/runner/win32_window.cpp:137-149,216-218,275-287`). The runner initially keeps the HWND hidden (`packages/desktop/windows/runner/win32_window.h:31-39`) and exposes it on the next Flutter frame (`packages/desktop/windows/runner/flutter_window.cpp:30-43`).

## Decisions

### D1: One immutable semantic bundle, with Material and terminal projections

- **Choice:** A desktop-only theme module owns one typed, complete bundle: brightness, surfaces, text, accent and on-accent, status, decoration and focus, typography, radius, spacing, terminal and diff pairs. Cache the Lattice Material projection once for the two composition roots. Expose non-Material roles through the same Material theme's typed extension; require it in app widgets and supply it when mounting those widgets on their own in tests. `main.dart` and the debug spike entry each close the same immutable bundle they use for Material into a surface factory that still takes only `scrollbackLimit`. Require the bundle at `AlacrittySurface` construction: derive `EngineConfig` before the first resize or input, and derive `TerminalView.theme`, font, IME and search bar styles from that same value. The adapter never reads those styles from `Theme.of` or from a Lattice constant. `TerminalSurfaceFactory`, `TerminalSurface` and ADR 0010's interface do not change.
- **Rejected:** A generated Material seed plus local per-feature overrides, which would produce unrelated colours and leave non-Material roles without one owner. Also no second provider, runtime registry, JSON format or live switching in this change.
- **Reversal cost:** Low for the carrier; there is no persisted or external format.
- **Important:** No for this internal carrier; the owner chose the shared boundary and single bundled theme in S1/S2.
- **Chosen by:** agent.

### D2: Apply Lattice to the existing surfaces

- **Choice:** Use the mockup's charcoal and hinoki palette, Inter body, Shippori Mincho display and JetBrains Mono code/terminal families, the 4–32 spacing scale and 6/10/14 radii. Bundle the fonts with upstream provenance and OFL notices; do not download on launch or depend on them already being installed. Keep platform glyph fallback for uncovered scripts and terminal symbols. Use the lattice ornament on the current empty launcher and pending interaction cards, not behind dense transcript or terminal text. Diff roles follow the mockup's status-tinted added/removed and neutral context/hunk rows. Keep existing structural sizes, placement, hit areas and controls; tokenise visual padding and gaps, not split ratios, drag coordinates or viewport constraints. Adjust colour values only where the contrast contract requires it.
- **Spacing migration:** Use the mockup scale for recurring gaps and add named inset/gap roles for existing off-scale uses, including 2 px separators and 6 px row padding. Keep the existing logical width/height of hit areas: zero reduction from spacing migration. If typography makes a control grow to fit, keep the existing minimum hit bounds; do not shrink those bounds to match mockup samples.
- **Rejected:** Use a browser-rendered mockup as the new frame or rely on runtime font loading; the former changes workbench behavior and the latter changes rendering offline.
- **Reversal cost:** Medium for the visual language; low for font packaging and role values.
- **Important:** Yes; changes what users see. Families, ornament use, spacing direction and frame scope come from the approved mockup and S1; offline packaging implements that direction.
- **Chosen by:** user (D61, final mockup and item 255 proposal approval).

### D3: Dark ANSI Black; readable Bright Black and remaining swatches

- **Choice:** Keep slot 0 genuinely dark for background use. Give slot 8 a distinct, readable warm grey. Tune the other fourteen swatches to the Lattice palette. Enforce the spec contrast contract on slots 1–15 as foreground over the default terminal background; explicitly requested ANSI Black text and program-selected colour pairs are outside that guarantee. Treat indexed slots 0–15 like their normal/bright SGR counterparts; preserve extended slots 16–255, RGB, OSC overrides and cursor inversion behavior.
- **Rejected:** Raise ANSI Black to the text threshold. The same index as a background would then make TUIs that deliberately use black backgrounds lighter. Also rejected post-processing program-selected colour pairs; it would break the renderer's colour semantics.
- **Reversal cost:** Low for the table; medium for terminal users depending on black backgrounds.
- **Important:** Yes; visible on terminal output and binds the terminal contrast contract.
- **Chosen by:** user (item 255, coordinator message `msg_239b43f25b10`).

### D4: Test contrast on effective authored combinations

- **Choice:** Use WCAG relative luminance on the final sRGB values. Check role/background combinations from the same projection used by widgets: ordinary and muted text on all authored surfaces; semantic foregrounds on their status or accent fills; disabled, hovered, selected and focused controls; visible strong borders and keyboard focus rings against adjacent colours; text under decoration, selection and other overlays; terminal default, search, IME, hints and diff pairs. Compose alpha in paint order, covering the lightest/darkest ornament pixels and intersections, not just the unpainted panel. A decorative divider or low-contrast ornament is not the sole boundary for a control. Use a border rather than a low-alpha tint for keyboard focus; use inner/outer contrasting edges where a filled control matches the ring. The contract test names a failing token, background and state without rounding the ratio up. Exercise a deliberately failing palette and verify effective widget styles through keyboard and state transitions, not only the unattached token table. Cursor colours remain owned by the terminal cells and program, not a Lattice cursor token; program-controlled colour and block-cursor inversion are not separately remapped or contrast-gated.
- **Windows caption:** Include the projected caption foreground and background in the same 4.5:1 text gate.
- **Rejected:** Check only the raw palette or lighten all content at paint time. The former misses overlays and widget defaults; the latter obscures ownership and changes program content.
- **Reversal cost:** Low for implementation; the approved thresholds and their scope are durable.
- **Important:** Yes for the specified user-facing guarantee; its method follows D61 and the approved proposal.
- **Chosen by:** user (D61 and item 255 proposal approval).

### D5: The native Windows caption follows the app theme

- **Choice:** In the workbench and debug-spike entry points, await the shared `configureWindowsCaption` function before `runApp` on Windows. The function takes the selected theme bundle, local runner channel and startup log sink. It projects the dark/light flag, caption surface and contrasting text from the same semantic bundle. The Win32 runner registers the handler before its first-frame show callback and sets DWM attributes on its existing top-level HWND: immersive mode for the dark/light hint and explicit caption/text colours so a light OS preference cannot dictate the caption. Microsoft documents [immersive mode](https://learn.microsoft.com/en-us/windows/win32/api/dwmapi/ne-dwmapi-dwmwindowattribute) as honoring system dark mode, not forcing it; explicit colours are supported from Windows 11 build 22000. Convert RGB to `COLORREF` in the runner, not with a second native palette. Remove the registry-based initial/reapply path; the app does not change Windows settings. Keep the existing native frame, caption buttons and close routing. Windows may substitute accessibility colours under a high-contrast system theme.
- **Startup failure:** Builds below 22000, including Windows 10 21H2/22H2, take the unsupported DWM path on every launch; this does not change the app's OS minimum. On native failure, return the rejected attribute and `HRESULT`; on absent runner handler, report a missing plugin with no invented native status. The production sink is `debugPrint`, as in `packages/desktop/lib/main.dart:31-33`. It writes developer startup output, not a notification or durable user log. The helper reports the error and returns so the caller still runs the themed app.
- **Rejected:** Follow `AppsUseLightTheme` for the non-client area, or draw a custom caption to force matching pixels. The former leaves a light title over dark Lattice; the latter changes native window behavior and the frame scope.
- **Reversal cost:** Low; involves only the desktop composition roots and the runner's appearance handler.
- **Important:** Yes; changes what Windows users see when OS and app preferences disagree.
- **Chosen by:** user (item 255, coordinator message `msg_df722f56d89d`).

### Decision summary

| # | Decision | Choice | Rejected | Reversal cost | Important | Chosen by |
|---|---|---|---|---|---|---|
| S1 | Theme before the new frame | Migrate the current desktop; diff roles only | New frame or partial restyle | Medium | Yes | User |
| S2 | Built-in only | One Lattice bundle; no settings | Switching, OS matching or custom formats | Low | Yes | User |
| D1 | Internal projection | One typed bundle, Material and terminal projections | Seeded styles and local overrides | Low | No | Agent |
| D2 | Visual direction | Apply the mockup language to current surfaces | Frame replacement or runtime font fetch | Medium | Yes | User |
| D3 | ANSI contrast | Dark Black, accessible Bright Black and slots 1–7/9–15 | Lighten Black or clamp application colours | Low/medium | Yes | User |
| D4 | Contrast | Enforce actual role/background combinations | Raw swatch check or paint-time correction | Low | Yes | User |
| D5 | Native Windows caption | Project theme brightness and caption colours at startup | Follow OS appearance or draw custom chrome | Low | Yes | User |

## Assumptions

None.

## Carried constraints

- **C1:** One desktop-owned semantic bundle supplies all app widgets and both terminal projections. Neither the host nor the layout document knows a theme. Do not add a per-view, per-library or stock fallback theme to hide a missing scope. Kind: invariant. Destination: ADR 0020.
- **C2:** The app uses Lattice under either OS preference. A saved theme format, picker and live switching are not part of this change. Kind: deliberate gap. Destination: ADR 0020.
- **C3:** The contrast gate covers rendered colours and distinguishes strong boundaries/focus from ornament and subtle dividers. Kind: invariant. Destination: spec: specs/desktop-appearance/spec.md → Requirement: Theme-owned text, edges and focus stay legible.
- **C4:** ANSI Black text and program-selected colour pairs are outside the contrast guarantee. Kind: invariant. Destination: spec: specs/desktop-appearance/spec.md → Requirement: Theme-owned text, edges and focus stay legible.
- **C5:** Shipped fonts are offline assets with provenance; font fallback is for uncovered glyphs, not an excuse to omit the named fonts. Kind: invariant. Destination: ADR 0020.
- **C6:** Diff roles land here; no diff view or new frame structure lands here. Kind: deliberate gap. Destination: ADR 0020.
- **C7:** Terminal chrome styling must pass through the existing adapter and preserve input, scrollback and rendering semantics. Kind: invariant. Destination: ADR 0020.
- **C8:** Program-selected terminal colours retain their ANSI index, extended index, RGB and OSC override/reset semantics; never clamp them to the theme. Kind: invariant. Destination: spec: specs/desktop-appearance/spec.md → Requirement: Terminal and diff roles come from the theme.
- **C9:** The native Windows caption is a startup projection from the selected theme, not a separately chosen palette or an OS preference watcher. Do not replace native caption controls. Kind: invariant. Destination: ADR 0020.

## Diagrams

T1 — Desktop ownership and consumers:

```mermaid
flowchart LR
  B[Built-in Lattice bundle] --> M[Material theme and token extension]
  M --> W[Workbench, status and launchers]
  M --> R[Dialogs, controls and overlays]
  M --> A[Chat and Markdown]
  B --> T[Terminal surface adapter]
  B --> D[Diff role pairs]
  B --> C[Native Windows caption]
```

T4 — Terminal projection crosses the existing rendering seam, not the host protocol:

```mermaid
flowchart LR
  B[Terminal roles] --> C[Alacritty adapter config]
  C --> E[Native engine default and ANSI palette]
  C --> V[Terminal view theme, font and chrome]
  P[Existing PTY byte stream] --> E
  E --> V
```

T3 — Caption projection precedes the first app frame on Windows:

```mermaid
sequenceDiagram
  participant R as Windows runner
  participant D as Dart startup
  R->>R: Register handler on hidden main window
  D->>R: Apply theme brightness and caption colours
  R-->>D: Applied or native error
  D->>D: Report failures via debugPrint, then runApp
  D->>R: First Flutter frame
  R->>R: Show native window
```

## State & Ownership

| State | Owner | Lifetime | Invalidation / rebuild | Authoritative copy |
|---|---|---|---|---|
| Selected bundle | Desktop composition root; no mutation | One app launch | No user or OS appearance-triggered change | Immutable Lattice values |
| Material projection | Theme module | One instance per compiled bundle used by the app | Build once for Lattice; ordinary widget style resolution is local | Derived from bundle |
| Native palette and terminal view/chrome projection | `AlacrittySurface` | One surface, including pane moves and offstage use | The entry-point factory passes the bundle before the adapter creates the native engine or builds its `TerminalView`; never replace the engine to restyle | One constructor-supplied bundle for config, view and chrome; program overrides stay with the native engine |
| Native caption attributes | Existing Win32 main HWND, set by the appearance handler | One window, with a single startup request | No theme watcher or OS preference reapply; HWND destruction drops attributes | Derived from the selected bundle; DWM owns the pixels |
| Ornament paint inputs | Theme module | One builder per decorated surface | Paint on its own bounds or input change; no changes from streaming data | Roles in the same bundle |

## Failure & Visibility

| Component | Failure | Recovery | Retry safe? | Who finds out |
|---|---|---|---|---|
| Theme/Material projection | Required roles missing, invalid pair, raw literal bypass, or wrong style at a state boundary | Fail build/tests as applicable and correct the role or its consumer; no default Lattice injection inside child views | Rerun after correction | Developer/CI, with role/state or file location |
| Font packaging | A declared family can silently resolve to a system fallback if a manifest, path or font is wrong | Native desktop integration test verifies each manifest family/weight with a packaged face loaded under a unique test alias, and checks the live terminal cell advance against JetBrains Mono; repair the package before shipping | Yes, after fixing packaging | Developer/CI sees the family and weight; user walk catches unfamiliar glyph or visual-fit issues |
| Terminal | Engine load failure follows existing startup path (`packages/desktop/lib/main.dart:24-33,52-62`); a theme mapping fault would be visible in text or highlights | No new recovery path; test the actual native grid and painted view before shipping | No runtime retry added | User sees existing unavailable-terminal state; CI names mismatched grid or pixels |
| Windows runner | DWM rejects the native caption attributes, or the startup channel is absent | `configureWindowsCaption` writes the failure to `debugPrint`, including the attribute and `HRESULT` when supplied, then returns so the app opens its Lattice client area. If exactly one explicit caption colour applied, restore the pair to DWM defaults before showing | No automatic retry | Developer when startup output is attached; a release launched from Explorer has no console (`packages/desktop/windows/runner/main.cpp:12-14`). Windows 10 below build 22000 takes this path. |

## Resource Bounds

| Resource | Bound | At the bound | Timeout | At 10x / 100x |
|---|---|---|---|---|
| Token bundle and Material projection | One fixed shape and one Lattice projection per process; 16 ANSI entries, four diff pairs | Not expandable through external input | None | Process counts do not multiply style tables within a launch |
| Terminal config | One fixed palette per open engine per existing pane/terminal limits; adapter retains one view-side projection | Existing terminal limits, unchanged | None added | O(1) theme cost per surface, not per cell, byte or scrollback line |
| Ornament | Two clipped diagonal families on the existing launcher/card paint bounds; number of strokes proportional to their width + height | Clip to visible bounds, no full-window image or cache; isolated from hot streaming work | None | No work proportional to transcript history or output bytes |
| Font transfer | Up to 20 MiB total packaged font bytes; static Inter 400/500/600/700, JetBrains Mono 400/600 and Shippori Mincho 600/700. The two unmodified [Shippori Mincho faces](https://github.com/google/fonts/tree/main/ofl/shipporimincho) together occupy 17,213,820 bytes. Retain their glyph coverage. | Reject a release build exceeding the font budget in the asset check; no runtime fetch, generation, retries or new queue | None | Independent of projects, chats and terminals |
| Windows caption startup | One fixed local request per launch with a brightness flag and two colours; one native result | No queuing; the existing first-frame callback still shows the window | No new timing gate | Independent of host, panes, output and active projects |

## Flow & State Gaps

- Styling is resolved before the first app screen or native terminal render; there is no partially applied theme, host handshake dependency, theme file load, restart migration or observer for OS brightness. The debug spike uses the same bundle without entering the release import graph.
- Apply semantic Material defaults to the controls the desktop currently mounts (dialogs, menus, fields, buttons, list items, selection, progress, tooltip, divider and scrollbar). Style custom pane focus, tabs, permission cards, status and transcript chrome explicitly with tokens. Where Material does not give a keyboard focus edge, use a paint-only focused treatment on the existing control, no new focus target, layout shift or shortcut handler. The native Windows caption has the separate startup projection in D5; OS-owned surfaces such as the file chooser and other platforms' window frames stay untouched.
- Theme `TerminalView` defaults, selection, search highlighting, hints, IME, bell and search-bar controls. Keep the existing renderer and search events. Require one adapter chrome projection supplying all search and preedit styles, with no nullable field or stock fallback on the app path; the vendored standalone example explicitly chooses its own defaults. The small style inputs cover the search background, icon/field text, hint/invalid/focus states, chrome sizes and insets, and the IME background, foreground, radius, inset and offset. Exercise the real themed search and preedit widgets, including an alternate bundle. Record the patch in `third_party/flutter_alacritty/KUMIKO.md`; do not rewrite the search widget or fork native SGR logic. Match the painter's selection compositing order (`third_party/flutter_alacritty/lib/ui/terminal_view.dart:696-715`). In the supported painter, cursor ink comes from OSC 12 or the effective cell colour, and a block cursor inverts the cell (`third_party/flutter_alacritty/lib/render/terminal_painter.dart:15-22,822-836`). Leave the explicitly enabled library raster experiment unchanged (`third_party/flutter_alacritty/lib/ui/terminal_view.dart:408-418,679-694`); its ASCII bitmap path does not draw the styled overlays (`third_party/rust_lib_flutter_alacritty/rust/src/terminal_raster_present.rs:147-180`) and is not the app painter being qualified.
- Typography changes may affect clipping and terminal cell metrics; test the real renderer and exercise reflow, resize, CJK, and keyboard focus with the existing input path. No new wrapping or alternate widgets. Existing keyboard traversal and action routes stay unchanged.
- A text delta continues to follow the D60 path. Keep parsed nodes and settled block widget identities independent of colours; a widget reads tokens at build, without a new listener on the controller, parse invalidation or a frame-wide theme update.

## Mechanism Ledger

| Mechanism | Built? | Why | Evidence that would change the call |
|---|---|---|---|
| Typed roles plus Material projection | Yes | Future surfaces need the design interface; relying on defaults reintroduces competing palette, type and state values | A future renderer still consumes the same contract through a new adapter, not per-view hardcoding |
| AST style-literal gate in the desktop suite | Yes | Reject raw colour, typography, radius and spacing outside the theme. `EdgeInsets` and padding, margin and gap arguments are always styling. Reject raw fixed dimensions in `SizedBox`/constraint sites; one named structural geometry file supplies genuine pane, viewport and dialog bounds only for child-bearing boxes/constraints, not for spacers. | Extend style argument coverage when adding a widget family; keep protocol numbers and actual layout algorithms out of the guard |
| Required vendor chrome style inputs | Yes | Existing search and IME styles cannot all be controlled through the current Material or terminal inputs; required inputs plus real-widget assertions prevent stock style leakage | Drop the patch when upstream provides equivalent hooks |
| Runtime theme validation, switcher or persisted selector | No | With one built-in bundle a pre-ship gate is sufficient; no user-supplied values | An approved additional theme source with a user-facing selection or import contract |

## Risks / Trade-offs

- Material defaults can replace text colour with translucent disabled values or show only a hover tint for focus. Verify text legibility including disabled labels, keyboard traversal, visible focus on filled and quiet controls, menu items, and error fields; tap/hover styling must not make keyboard focus disappear.
- Distinct Lattice roles can share values without becoming one role. Keep text on accent, status and diff pair decisions separately testable even where a colour currently matches another role. Current warning and error presentations must retain a text label or icon; hue alone must not encode status.
- The guard parses application Dart under `packages/desktop/lib`, except the owned theme module. Check colour constructors and stock swatches, literal typography assignments and raw radius/padding/margin/gap values in style-related AST sites, including import-qualified constructors. Test raw `EdgeInsets`, nested literal spacers and width/height/`dimension` literals on `SizedBox`, including a raw structural size that must instead be named. Test that the single named structural geometry file supplies child-bearing size/constraint expressions without turning those names into spacer tokens. Document pure logic, structural geometry and no-space operations; do not add per-widget exemptions or style constants outside the theme.
- At package verification, check that each required family/weight maps to the correct included asset and fits the font budget. In a native Windows font probe, register the packaged font bytes under distinct test aliases, measure representative glyph advances using normal family resolution, and require those advances to match the corresponding aliases and differ from the fallback-only probe. Verify that the running terminal's cell advance matches JetBrains Mono at its configured size. Font-name-only assertions are not sufficient.
- Native regression evidence: exercise default and ANSI glyphs, explicit dark background, extended indexed and RGB cells and OSC override/reset through the adapter. Build one adapter with a non-Lattice bundle and prove that its grid palette and actual rendered background/search/IME chrome all use that bundle. For ordinary test output, subscribe before feed and wait for `surface.pending` to transition from positive to zero; applied grid damage precedes that publication (`third_party/flutter_alacritty/lib/engine/terminal_engine_client.dart:216-236`; `third_party/flutter_alacritty/lib/engine/terminal_engine.dart:199-202`). Wait for a frame after the grid update and any search/IME action before reading rendered pixels. Use one generous hang guard, not sleeps or the elapsed-time `show`/`settle` helpers (`packages/desktop/integration_test/terminal_surface_test.dart:24-48`). Keep existing streaming, workbench, profile, dialog and terminal regressions except where a style outcome is intentionally changed.
- Root tests mount `KumikoApp` (simulate OS light preference while status is visible) and `TerminalSpikeApp` without supplying a `Theme` wrapper, so a missing composition projection cannot pass because other widget test fixtures supply one.
- Test `configureWindowsCaption` with a mocked method channel and a recording log sink. A success completes with no failure log; `PlatformException` reports the rejected attribute and `HRESULT`; `MissingPluginException` reports the missing handler. Both failures complete so startup continues. Drive the native handler in a Windows desktop integration test with real DWM. Reuse the process-local `ownedTopLevelWindows(pid)` helper (`packages/desktop/integration_test/support/windows_test_window.dart:80-97`) for immersive boolean readback; keep this out of the production channel. On Windows 11 build 26300 an isolated HWND probe accepted attributes 35/36, but `DwmGetWindowAttribute` did not read them back (`E_INVALIDARG`), so the bool and call success are not rendered-colour proof. Verify caption and native buttons in the actual-window screenshots and owner walk with Windows apps set to light. Keep automated tests independent of the OS-wide preference. Verify the rare single-attribute rollback branch by source review: do not add a shipped fault seam for it.
- Windows evidence: capture the real window including its native caption with the current workbench and an actual terminal, plus chat with Markdown and current attention/dialog controls. Include revision, Windows appearance preference, and observed caption, focus, readability and keyboard behavior. Have the owner walk the window separately; provide files to the coordinator for Itsaplan item 255 and require posting confirmation before ready.

## ADRs

- **In force, constraining this change:** 0010 (terminal adapter and engine), 0011 (no new layout contract), 0017 (deterministic Windows CI).
- **To record during apply:** 0020, Desktop semantic theme and contrast. Update the in-force index and the desktop boundary paragraph in `openspec/architecture.md` in the same task.
