# Tasks

## Test map

Paths in the table are relative to `packages/desktop/`. W is `settings-window`, A is `desktop-appearance`. The two green scenarios retain their existing tests. The other rows name new assertions or cases. Mark rows green only after the named tests pass.

| Requirement | Scenario | Test file | Test name | State |
|---|---|---|---|---|
| W1 Settings covers the workbench without stopping it | Terminal output while Settings is open | test/settings_test.dart | a terminal keeps receiving output under Settings without changing its layout | green |
| W1 Settings covers the workbench without stopping it | Host lost while Settings is open | test/settings_test.dart | settings suppress New terminal and preserve an edited form through host loss | green |
| W1 Settings covers the workbench without stopping it | Recovery without the usual footer | test/settings_test.dart | short editor keeps restart and cleanup reachable | green |
| W2 Settings follows the approved window and navigation drawing | Agents overview at 1100 by 660 | test/settings_test.dart | overview has one heading row and a left host footer | green |
| W2 Settings follows the approved window and navigation drawing | Compact editor navigation | test/settings_test.dart | compact editor keeps its breadcrumb and menu | green |
| W2 Settings follows the approved window and navigation drawing | Keep editing after a navigation attempt | test/settings_test.dart | every Settings exit respects Keep editing | green |
| W2 Settings follows the approved window and navigation drawing | Resize during editing | test/settings_test.dart | dirty editor survives narrowing and text scaling | green |
| W3 The permissions card explains each agent's result | All three agents accept edits | test/settings_test.dart | card separates the stored level from overrides | green |
| W3 The permissions card explains each agent's result | The host cannot apply the selected level to every agent | test/settings_test.dart | card reports substitution and own config | green |
| W4 Runtime profiles show command and settings beside their actions | Drawn overview with negotiated Codex | test/settings_test.dart | four reference rows show short programs and effective settings | green |
| W4 Runtime profiles show command and settings beside their actions | Unsupported or missing profiles | test/settings_test.dart | only empty groups offer Add and retained edits only Reset | green |
| W4 Runtime profiles show command and settings beside their actions | Long or blocked row | test/settings_test.dart | long names and managed flags keep actions reachable and safe | green |
| W5 Profile controls line up beside their labels | Negotiated Codex at the drawing size | test/settings_test.dart | six aligned Codex fields fit before scrolling | green |
| W5 Profile controls line up beside their labels | The host lacks Codex settings | test/settings_test.dart | inactive Codex selectors explain who decides | green |
| W5 Profile controls line up beside their labels | Reported models and a refused save | test/settings_test.dart | Other survives an environment refusal in the grid | green |
| A1 Settings draws one Windows caption and its window controls | Open and return on Windows | integration_test/windows_close_test.dart | Settings draws three accessible controls and restores the normal Windows frame | green |
| A1 Settings draws one Windows caption and its window controls | Close with work in progress | integration_test/windows_close_test.dart | Settings draws three accessible controls and restores the normal Windows frame | green |
| A1 Settings draws one Windows caption and its window controls | Window metrics change | integration_test/windows_close_test.dart | Settings draws three accessible controls and restores the normal Windows frame | green |
| A1 Settings draws one Windows caption and its window controls | A dialog is open in Settings | integration_test/windows_close_test.dart | Settings draws three accessible controls and restores the normal Windows frame | green |
| A1 Settings draws one Windows caption and its window controls | Windows High Contrast changes | test/settings_test.dart | caption projects system colors during contrast mode and restores Lattice | green |
| A1 Settings draws one Windows caption and its window controls | Start leaves maximized Settings | integration_test/windows_close_test.dart | Settings draws three accessible controls and restores the normal Windows frame | green |
| A1 Settings draws one Windows caption and its window controls | A late transition completes | test/settings_test.dart | late mode and metrics replies cannot revive the old band | green |
| A1 Settings draws one Windows caption and its window controls | Windows cannot enable the Settings caption | test/settings_test.dart | failed entry restores native controls and usable in-page navigation | green |
| A1 Settings draws one Windows caption and its window controls | Other desktop platforms | test/settings_test.dart | Linux and macOS keep Settings tools in the client | green |

Use the pinned toolchain through mise. Before builds or full checks on the owner's machine run `powershell -File F:/Dev/Orca/Workspace/Mastermind/tools/gaming-check.ps1`. On exit 1 hold heavy work and tell the coordinator. Run individual Flutter test files via `mise exec -- flutter test <paths>` in `packages/desktop`. For the real Windows fixture run `mise run build:host-test` then `mise run test:desktop-windows-close` from the root.

Tests use self-contained test fixtures or shipped, executed code only. Never read or match the drawing HTML, screenshots, Markdown, documentation or plan in a test. Use controlled host completions, acknowledged window messages, frame events and process exits. No real-time success bounds, sleeps, silent poll exhaustion or retries. Use one injected clock across any timed behavior, one generous outer hang guard for native runs, isolated absolute scratch paths and no shared process state. Wait for handles and processes before cleanup. Keep native coverage. For every red step observe the intended failure before implementing. Run each group's mapped tests and affected callers before committing that group.

## 1. Record the Windows caption decision

- [x] 1.1 Record the previous probe outcome and the owner’s revised Windows caption decision on item 588. Confirm ADR 0025 and the desktop appearance index agree with D2, and that accepted ADRs are unchanged and quit still belongs to ADR 0014.

## 2. Integrate the drawn Windows caption

- [x] 2.1 Write the red Windows A1 rows. Extend the existing close fixture without removing pending-permission or picker cases. Use acknowledged parent/child WM_NCHITTEST messages at DPI-derived points, real system commands, placement and IsZoomed/IsIconic readback, and keyboard and accessibility activation. Cover busy-terminal Cancel and approved exit, modal priority, maximized Start, injected runner geometry failure and revision reordering, and a controlled palette change; reserve actual cross-display DPI for 6.3. Confirm the pre-build failure is the missing Settings frame.
- [x] 2.2 Implement D2's runner side and window-lifetime bridge using `windows/runner` and `lib/src/theme/windows_caption.dart`. Reconcile revisions, metric serials and failures; restore the ordinary frame and release hit handling. Verify stale and failure cases in `test/theme/windows_caption_test.dart`, including startup styling and bounded outstanding calls.
- [x] 2.3 Add the caption controls and test the Windows A1 rows, including native hit targets, double-click, hover feedback, keyboard focus, modal priority and failure diagnostics. Keep OS commands live above modals and use system colors during High Contrast. Verify native rollback and restore. Actual pointer drag, native system-menu appearance and Snap Layouts remain checks in the 6.3 running-app evidence.

## 3. Rebuild the Settings shell

- [x] 3.1 Write the red W1 recovery, W2 and A1 other-platform cases. Assert sidebar, title, breadcrumb, Close, active marker, footer and recovery geometry at the reference sizes. Exercise every navigation path with edits, a dialog above Settings, 719/720 widths, a 640-wide window, increased text scale and return focus. Observe the old header, missing recovery layout and navigation differences.
- [x] 3.2 Implement D1 and D3 in the overlay, workbench, layout geometry and theme. Keep one mounted draft, section registry and launch result. Reuse restart and cleanup even without a footer. Verify W1, W2 and the remaining A1 row, including both existing green tests, host restart, links and picker cancellation in `test/settings_test.dart` and `test/agent_profiles_test.dart`. Flip the red rows green. Carry C3 at `specs/settings-window/spec.md` under `Settings follows the approved window and navigation drawing`, checking that the resize scenario still states the invariant.

## 4. Rebuild the Agents overview

- [x] 4.1 Write red W3 tests with negotiated and unnegotiated Codex, an explicit override, OMP substitution and a refused global change. Assert card and menu outcomes, selection rollback and warning colour. Add checks in `test/theme/contrast_test.dart` for any new rendered pairs. Confirm missing card outcomes fail.
- [x] 4.2 Build the D1 permissions card and picker from D4's current snapshot. Check all four choices, explanation, provider order and immediate commit or refusal. Run W3 and `test/theme/contrast_test.dart`, then mark W3 green.
- [x] 4.3 Write red W4 cases with s2 data, a copied Claude profile launched via Node, explicit built-in and custom Claude program paths, absent overrides, long values, unsupported kinds, retained edits, missing defaults, blocked Start, empty groups and More. Assert control order, bounds, hover, badges and actual action outcomes. Confirm the old path row fails.
- [x] 4.4 Build the divided groups and compact rows. Preserve action eligibility and full launch data. Update affected `test/settings_test.dart` and `test/agent_profiles_test.dart` assertions for badges, Copy and Add without weakening launch, default or reset checks. Run both files, mark W4 green and carry C2 at `specs/settings-window/spec.md` under `Runtime profiles show command and settings beside their actions`. Verify the displayed short name never replaces the saved or launched value.

## 5. Align profile editors

- [x] 5.1 Write red W5 cases. Check separate labels beside controls, initial viewport bounds, order, disabled reasons, model choice and Other..., keyboard traversal and scrolling to errors. Cover all three runtimes, locked versus changeable kind, copy and new drafts. Confirm the stacked form fails the first-viewport checks.
- [x] 5.2 Implement D5 on the existing draft. Keep full commands, read-only detected prefix, editable extra arguments, managed conflict fixes, Environment, default lock and actions. Verify W5, loss during Save, explicit retry, validation, picker completion and copy through `test/settings_test.dart` and `test/agent_profiles_test.dart`. Update tests of locked kind to assert the displayed kind and inability to change it. Mark W5 green.
- [x] 5.3 Run the theme source, contrast, workbench appearance and focus tests in `test/theme/` plus both profile test files together. Confirm the compact styles stay in Settings, new composites pass, keyboard focus is visible and the complete test map is green before visual sign-off.

## 6. Compare the running build and obtain the Windows walk

- [x] 6.1 [evidence] Capture the real Windows overview at 1100 × 660 and 100% scale, connected with all three defaults, global Accept edits, hovered `claude-opus-long` with opus/high/Ask and edited OMP with medium/Full access. Use an isolated profile, selected project and negotiated Codex. Put the `c1a7ab1` s2 window left and build right, unscaled, no debug ribbon. Check the pair is 2200 × 660 → evidence/s2-side-by-side.png
- [x] 6.2 [evidence] Capture the initial Codex default editor at 820 × 430 with medium effort, inherited Accept edits and no reported models. Place the matching s5 window left of the build at the same scale. Check the pair is 1640 × 430 with all six fields visible → evidence/s5-side-by-side.png
- [x] 6.3 [evidence] Compare every D1 checklist row. Record build, fixture, crop, scale, scroll state, observed differences including approved exceptions, and the individual owner dispositions. Include links to supplementary scrolled, unavailable and recovery captures on item 588. Fix and recapture drift or obtain individual acceptance. Post the final pairs and list on 588 before asking for the walk or opening a PR. Verify both pairs and links are viewable → evidence/differences.md Record the real DPI move, pointer drag and system-menu behavior, Snap Layouts result, hover/pressed/focus captures and any difference from ordinary Windows chrome in the same evidence file. See recorded 96-DPI limit and remaining imagery in the evidence.
- [x] 6.4 Run `mise run check`, the Windows close regression and `mise exec -- openspec validate settings-match-drawing --strict`. Record results. Require the code reviewer to inspect the two images against the list before shipping. Missing evidence or a silent difference blocks the PR. Local checks are recorded in the evidence. Pre-ship reviewer: use Read on `evidence/s2-side-by-side.png`, `evidence/s5-side-by-side.png`, and `evidence/differences.md` before returning findings. Report any mismatch or inaccessible image as a blocking finding, and identify the visible differences observed in both pairs.
- [x] 6.5 [user] On Windows compare Settings to the posted pairs and judge the Lattice match, legibility, density and navigation in use. Confirm each remaining visible difference individually on item 588. Only the owner can pass the walk. Owner on 588: “Passed”; all four differences individually “Accept”.

## Workflow follow-up

- Builder follow-ups are the six non-blocking findings in `review.md`, not extra scope for this week's plan. A changed reference, scope or specification requires the owner's decision.
- Estimated diff: 120 KB handwritten desktop and runner code, 80 KB tests and fixtures, 0 KB generated, 70 KB planning and ADR files, 350 KB image evidence. Total about 620 KB. Estimated pre-ship prompt 105,000 tokens including the plan. At half again the estimate stop and report for the owner's split decision.
