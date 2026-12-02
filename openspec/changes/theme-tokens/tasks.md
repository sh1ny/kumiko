# Tasks

## Test map

| Requirement | Scenario | Test file | Test name | State |
|---|---|---|---|---|
| The desktop uses a complete built-in theme | Open and use the desktop with Lattice | `packages/desktop/test/theme/workbench_appearance_test.dart` | Workbench, chat, terminal pane and dialog share the Lattice appearance | green |
| The desktop uses a complete built-in theme | Host is not connected under a light OS preference | `packages/desktop/test/widget_test.dart` | A light OS preference does not restyle Kumiko startup or recovery | green |
| The desktop uses a complete built-in theme | The native Windows caption follows the selected theme | `packages/desktop/integration_test/windows_caption_test.dart` | The Windows runner applies the selected dark and light caption projections | green |
| The desktop uses a complete built-in theme | Windows rejects native caption styling | `packages/desktop/test/theme/windows_caption_test.dart` | Caption rejection and a missing handler report a diagnostic and finish startup | green |
| Theme-owned text, edges and focus stay legible | Contrast across the workbench and overlays | `packages/desktop/test/theme/contrast_test.dart` | Text and strong edges meet their thresholds after compositing | green |
| Theme-owned text, edges and focus stay legible | A theme change drops a pair below the threshold | `packages/desktop/test/theme/contrast_test.dart` | A low contrast theme reports the failing role, background and state | green |
| Theme-owned text, edges and focus stay legible | ANSI Black stays usable as a background | `packages/desktop/test/theme/contrast_test.dart` | ANSI Black stays dark and the other fifteen slots are readable on the terminal background | green |
| Terminal and diff roles come from the theme | Terminal uses theme colours | `packages/desktop/integration_test/terminal_surface_test.dart` | The engine grid and terminal chrome use the supplied bundle | green |
| Terminal and diff roles come from the theme | Program specifies colours outside the theme palette | `packages/desktop/integration_test/terminal_surface_test.dart` | Explicit indexed and RGB colours survive the theme | green |
| Terminal and diff roles come from the theme | Program overrides and resets theme palette entries | `packages/desktop/integration_test/terminal_surface_test.dart` | OSC colour overrides replace theme colours until reset | green |
| Terminal and diff roles come from the theme | A diff view uses changed lines next to context | `packages/desktop/test/theme/contrast_test.dart` | Diff context, additions, removals and hunk labels each have legible theme pairs | green |

The owner approved this build on Itsaplan item 255 (`msg_043b08ec2bb4`). The Windows walk and screenshot posting still require separate evidence.

## 1. Record the appearance contract

- [x] 1.1 Write ADR 0020 and update the desktop contract and ADR index in `openspec/architecture.md`. Record C1, C2, C5, C6, C7 and C9. Verify both documents name the same owner, scopes and platform limits.
- [x] 1.2 Verify C3, C4 and C8 at their named destinations in `specs/desktop-appearance/spec.md`. Run `openspec validate theme-tokens --strict`.

## 2. Add Lattice, font assets and the contrast gate

- [x] 2.1 Write the failing contrast, contrast rejection, ANSI Black and diff-pair tests. Add a packaged-font probe that checks each required family and weight against its font bytes and a fallback-only sample. Confirm the tests detect missing Lattice or missing assets.
- [x] 2.2 Implement the immutable theme bundle, Lattice values and shared Material projection. Include all roles, DWM caption text and surface, ornament and the composed state pairs. Verify the four contrast tests, including their failure diagnostics and effective alpha blends. Mark the corresponding test-map rows green.
- [x] 2.3 Package the approved Inter, JetBrains Mono and Shippori Mincho faces and their OFL notices. Record the pinned upstream sources and checksums, and verify the 20 MiB font budget, manifest and native font probe. No font downloads at runtime.

## 3. Theme app startup, the workbench and dialogs

- [x] 3.1 Add failing root tests for light OS preference, startup/recovery and the debug spike. Add widget tests for visible focus on the launcher, sidebar, tab strip, built-in controls and a dialog menu or field. Assert the visible state and keyboard behavior, not a widget class name.
- [x] 3.2 Install the selected theme in both app roots and migrate host, cleanup, exit, launcher, workspace, status, tab, pane and profile widgets. Keep frame geometry and hit areas. Verify the root and workbench tests, affected host, cleanup, exit and profile tests, and the focus and disabled/error-state assertions. Mark the light OS preference row green.

## 4. Theme chat and interaction cards

- [x] 4.1 Add failing widget coverage for the existing workbench opening a chat, a terminal pane and a dialog under Lattice. Cover Markdown headings, code, muted text, permission or question cards, and focused input and Jump to latest styling.
- [x] 4.2 Move chat chrome, composer, transcript, permission and question widgets to the theme. Keep Markdown text and links inert and preserve settled-block identity and local streaming rebuilds. Run the new workbench appearance test and the affected agent, markdown, composer and streaming tests. Mark the complete appearance row green.

## 5. Theme the terminal adapter and renderer chrome

- [x] 5.1 Add native tests for the supplied palette, default and ANSI cells, extended indexed/RGB cells, OSC override/reset, and the background, search and IME chrome from an alternate bundle. Wait for readiness and the positive-to-zero pending event, then for a frame before reading pixels. Confirm these tests detect the current defaults without reusing elapsed-time helpers.
- [x] 5.2 Close the selected bundle into each existing terminal factory. Apply one native config and view projection in `AlacrittySurface`. Pass the required search and preedit appearance to the vendored widgets and document the patch in `third_party/flutter_alacritty/KUMIKO.md`.
- [x] 5.3 Run the modified native terminal integration tests and focused controller, pane and engine regression tests. Verify the live cell advance against JetBrains Mono and the existing input, resize and scrollback behavior. Mark the three terminal rows green.

## 6. Apply the Windows native caption

- [x] 6.1 Add failing channel tests for success, a native attribute/`HRESULT` failure and a missing runner handler. Add the Windows-only integration test using the real runner and the process's own HWND for immersive mode readback.
- [x] 6.2 Apply the caption before `runApp` through the shared startup helper. Set DWM attributes from the selected bundle and remove the OS preference override. Review the partial-colour rollback branch in source. Verify the channel tests and real runner readback, retaining the native close route. Mark both Windows caption rows green.

## 7. Enforce token use in the desktop suite

- [x] 7.1 Add failing source-check fixtures for raw colour, type, radius and spacing, including qualified constructors and nested spacers. Include accepted fixtures for named structural bounds, non-style numbers and no-space operations.
- [x] 7.2 Add the Dart AST check to the existing desktop test gate. Run it against all app Dart outside the theme, including the debug spike. Allow the named structural geometry file only at genuine layout sites. Verify the violation diagnostics and fix any missed widget without weakening the guard.

## 8. Verify and capture the Windows window

- [x] 8.1 Run the applicable changed desktop tests, `mise run check`, `mise run audit` and `openspec validate theme-tokens --strict`. Record the results against the build's revision. Use the existing native CI checks for every supported runner, and do not rerun red tests unchanged.
- [x] 8.2 [evidence] Capture the running Windows window, including the native caption, for the current workbench and terminal plus chat and an attention or dialog state. Record build revision, Windows preference, visible focus and screenshot paths. Give the images to the coordinator for Itsaplan item 255 and record when they are posted → evidence/windows-lattice.md
- [x] 8.3 [user] Walk the Windows build with Windows apps set to light. Check the dark native caption and its buttons, current layout, type and legible text, keyboard focus, chat and terminal ANSI/search. Record the owner's result on item 255. This is separate from the automated tests.

## Workflow follow-up

- Run Claude pre-ship review. Open and watch the PR with run login `KintsugiBot`; request GitHub review as `sh1ny` per the dispatch. Address the first failed check when it appears.
- Archive on the PR branch after the owner walk and review gates pass. Strictly validate the archive-only commit; do not merge. Report the PR and evidence paths to the coordinator.
