# Windows screenshots: agent transcript structure

Captured on Windows 11 at revision `2347b59`, from the Windows debug app run through `flutter test -d windows` against the bundled test host. Each chat runs one scripted turn through the host's own runtime fixture: the ACP fixture under a Claude Code profile, the Codex app-server fixture under a Codex profile, and the OMP RPC fixture under an OMP profile. The host maps each runtime's tool events with this change's mapping, so the lines come from the real host path. The tool calls and their output are scripted, not a live model. The window is 1266 × 713. The DEBUG ribbon in the top right comes from the debug build. The images were copied from the app's render layer.

Each turn reads `lib/src/a.dart` (212 lines), runs `mise run test:fast` (45 lines of output) and edits `lib/src/a.dart`. The Codex turn runs `dart analyze` too, which exits 1, and its edit changes two files.

| Image | What it shows |
| --- | --- |
| `01-claude-code-folded.png` | Claude Code, every item folded. Read shows only its header with 212 lines. Run shows its last 4 lines and "41 more lines hidden". Edit shows +1 −2 and the new text. |
| `02-claude-code-one-item-open.png` | The Edit item opened by a click: path, Before and After. The other items stay folded. |
| `03-claude-code-ctrl-o-all-open.png` | After Ctrl+O every item is open. The view stays at the end. |
| `04-claude-code-top-edge-scrolled.png` | Scrolled up from the end. The top row is cut at the rule under the header lines, and nothing is drawn above it. |
| `05-codex-folded.png` | Codex, folded. Run shows "45 lines · exit 0". The failed `dart analyze` shows a cross and "exit 1" in the failure colour. Edit shows "+3 −3 · 1 more file". |
| `06-codex-one-item-open.png` | The failed Run item opened by a click. |
| `07-codex-ctrl-o-all-open.png` | After Ctrl+O: the command output and both unified diffs. |
| `08-codex-top-edge-scrolled.png` | Scrolled up below two header lines. Rows are cut at the rule. The open Edit card shows Codex's own name for the item, "File changes". |
| `09-omp-folded.png` | OMP, folded. The tool lines match the Claude Code chat. The turn ends with no "Turn ended: completed" line. |
| `10-omp-one-item-open.png` | The Run item opened by a click: its output and the structured input `command: mise run test:fast` in place of the old "Input:" text block. |
| `11-omp-ctrl-o-all-open.png` | After Ctrl+O, including the Edit item's input `path`, `oldText` and `newText`. |
| `12-omp-top-edge-scrolled.png` | Scrolled up below three header lines. Rows are cut at the rule. |

The first captures showed the open OMP Edit card repeating its native name `edit` under the **Edit** line. The open Claude Code Edit card also repeated its title "Edit lib/src/a.dart". `2347b59` hides a native name that only repeats the line. OMP's `bash` still shows on a Run card, as the display tests check.

Pre-ship review round 1 (`ea8bd4e`) changed folded thinking, headers with no subject, and the cut mark for dropped locations. The scripted turns contain none of these, so the images still match the code.

Round 2 (`6f2222c`) split the header so a long subject cannot hide the summary, showed the input of an open declined call, and moved the Codex image notice into its own note. With the short subjects in these turns the header looks the same, and the turns have no declined call or image, so the images still match.

Round 3 (`5a726d7`) counts a call's files from its diff paths and its locations together, keeps a failed edit's preview on its last lines, and marks a single shortened location path as cut. Every call in these turns has one path or a two-file diff, so each header shows the same count as before and the images still match.

The images went to the coordinator for Itsaplan item 538 in a task note and again in the final report. The coordinator posts them on the item.

## Checks at this point

| Check | Revision | Result |
| --- | --- | --- |
| `mise run test:host` | `3aea080` plus the group 4 changes | Passed: 1484 tests, 32 skipped |
| `mise run test:desktop` | `423e624` plus the group 6 changes | Passed: 672 tests |
| `mise run check` (pre-commit hook) | `2347b59` | Passed |
| `mise run test:host` | `ea8bd4e` | Passed: 1487 tests, 32 skipped |
| `mise run check` (pre-commit hook, includes every desktop test) | `ea8bd4e` | Passed |
| `mise run test:host` | `6f2222c` | Passed: 1492 tests, 32 skipped |
| `mise run check` (pre-commit hook, includes every desktop test) | `6f2222c` | Passed |
| `mise run test:host` | `5a726d7` | Passed: 1492 tests, 32 skipped |
| `mise run check` (pre-commit hook, includes every desktop test) | `5a726d7` | Passed |
| `integration_test/agent_test.dart`, `agent_reopen_test.dart`, `exit_reopen_test.dart`, `project_frame_test.dart` on Windows with the test host | `3d6213d` | All passed (1, 2, 3 and 5 tests) |

The Windows integration files ran from a temporary checkout at a short path. In this worktree's folder, a Rust build path in the terminal plugin is 265 characters, over the 260 that `link.exe` accepts, so the app does not build there. CI's checkout path is short.
