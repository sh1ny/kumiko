Checking the amended artefacts against the round 3 findings. I've read everything and am now writing up the round 4 review.

# Review

## Metadata

- **Round:** 4. This is a new full review, allowed because round 3 returned REVISE with blocking C-1.
- **Prior round:** Round 3 returned `VERDICT: REVISE`. The open items were C-1 (critical) and M-A to M-E (moderate). The owner answered C-1 and M-A on item 588:
  - C-1: "A: yes, like any Windows app"
  - M-A: "A: own bar in system colours"
- **Reviewer:** a fresh-context reviewer (Claude Code, claude-opus-5-5), working read-only. I had no shell, so I could not run `git ls-files`. `docs/adr/0025-windows-settings-caption.md` is still untracked according to the git status.
- **Reviewed:**
  - The change's `proposal.md`, `design.md`, `tasks.md`, `review.md` (round 3), `specs/desktop-appearance/spec.md` and `specs/settings-window/spec.md`
  - `docs/adr/0025-windows-settings-caption.md` and `docs/adr/0020-desktop-semantic-theme.md`
  - `openspec/architecture.md:198,306,311`
  - The review rules in `openspec/schemas/specwright/schema.yaml:500-553`
  - Project skill `flutter-add-integration-test` (`.claude/skills/flutter-add-integration-test/SKILL.md`)
- **Scope:** I checked only the amended design and the evidence commitments for C-1, M-A and M-B to M-E. I did not review the implementation, which doesn't exist yet. Round 3 checked the runner and Dart citations, and those lines are unchanged, so I did not re-open them. D1, D3 to D5 and W1 to W5 were not reviewed again.

## Resolution of round 3 findings

| Finding | Where it is resolved | Result |
|---|---|---|
| **C-1** Modal priority | `design.md:66` says window buttons and drag stay active above Flutter dialogs, the dialog blocks the Settings menu and gear, and a second quit stays guarded. `design.md:212` agrees. ADR 0025 decision 1 matches. The spec adds the scenario "A dialog is open in Settings" (`desktop-appearance spec:25-28`). Test-map row 27 is a native integration test, and task 2.1 lists modal priority. | **Resolved.** The design, spec, ADR and test now agree, and this matches the owner's option (a). |
| **M-A** High Contrast | `design.md:66` keeps the drawn caption and uses Windows system colours for background, text, controls and interaction states, then returns to Lattice. The snapshot carries the contrast palette (`:67`, T4 `:175`). ADR 0025 decision 1 matches. The spec adds a scenario (`:30-33`), test-map row 28 covers it, and task 2.3 mentions it. | **Resolved.** This matches the owner's answer. The follow-ups below cover proof and the contrast gate. |
| **M-B** Bridge contract | `design.md:67` adds the `minimize`, `toggleMaximize` and `close` commands, with `SC_CLOSE` going into `WM_CLOSE`. It also adds stale-command rejection, maximized and minimized state in the snapshot, and runner-reported hover, press and leave on the Snap path. The runner owns the single pointer release, and keyboard and accessibility use the bridge. The child paints the whole band, and only the drag and Snap zones let input through to the parent. T4 is updated. | **Resolved.** One leftover wording issue is noted as follow-up F-4. |
| **M-C** Native test drivers | Task 2.1 now names how the tests drive the window: the parent and child are asked which part of the window is under each point, at points scaled for the current DPI. The tests send real system commands and read back placement and the maximized/minimized state (`IsZoomed`/`IsIconic`). They also cover keyboard and accessibility activation, an injected runner geometry failure, revision reordering and a controlled palette change. A real move to a display with a different scale is left to evidence in 6.3. | **Resolved in the tasks.** The test map doesn't fully match yet (F-2). |
| **M-D** Snap Layouts | The spec's metrics scenario no longer has the conditional "if the platform permits it" THEN. It now asserts that pointer, keyboard and accessibility activation each request the OS command only once (`spec:23`). The Snap result, the hover, pressed and focus captures, and the real DPI move go to `evidence/differences.md` (task 6.3). A missing Snap popup is recorded as a difference on item 588 (`design.md:65`). | **Resolved.** |
| **M-E** Leaving restores chrome | The spec adds "Start leaves maximized Settings", where placement and maximize state are unchanged (`spec:35-38`). Row 29 and task 2.1 cover it. | **Partly resolved.** This is non-blocking and listed as F-3. |

## Findings

### Critical (blocking)

None.

### Moderate (non-blocking, builder follow-ups)

- **F-1: Some modal cases are not stated or asserted.**
  - The design gives the outcome (window buttons stay usable over dialogs) but not how. The drawn Minimize and Close are Flutter widgets: the child paints them and they are not pass-through zones. So the caption's window controls must sit above, or be excluded from, the barrier that a dialog puts over the page. The design should say which. Otherwise the obvious `showDialog` setup blocks them, and only the native drag and Maximize-with-Snap would keep working. That is the same split C-1 was about.
  - Two cases are not defined:
    - The drawn Close is pressed while the *discard* dialog is open. Both dialogs would stack. What happens on Cancel and on approve?
    - Whether "available" includes keyboard. The dialog's focus trap stops Tab from reaching the drawn buttons, while Alt+Space and Alt+F4 still work.
  - Row 27 should name the dialogs it opens: at least the discard dialog and the exit dialog.
- **F-2: The test map and task 2.1 disagree about native coverage.**
  - Rows 28, 30 and 31 (High Contrast, late transition, failed entry) all point to `test/theme/windows_caption_test.dart`. That is a Dart unit file. Task 2.1, however, puts the palette change, the injected runner failure and revision reordering in the native A1 rows.
  - Name the native tests, or add rows in `integration_test/windows_close_test.dart`. Otherwise these can turn green on Dart-only proof.
  - Row 26's scenario includes moving to a display with a different scale. The row should say that this part is proven by evidence in 6.3.
  - Name the accessibility driver. Calling the semantics action through `WidgetTester` does not go through Windows UI Automation (UIA).
- **F-3: Restoring chrome is still only asserted for some exits.**
  - The requirement says leaving Settings SHALL restore chrome. Scenarios only cover the gear (restored window) and Start (maximized window).
  - Add a THEN to "Open and return on Windows" that the outer rectangle and placement are unchanged.
  - Cover Esc, Back to workbench, in-page Close and picker completion in one parameterised row.
- **F-4: High Contrast proof and the contrast gate.**
  - Task 6.3 lists no High Contrast capture, and there's no seam for reading the native system palette. Changing High Contrast for real alters the whole system, so it must not run in CI or on the owner's machine without consent.
  - System-colour pairs are chosen by the user, so they can't meet ADR 0020's 4.5:1 and 3:1 gate. State that these pairs are exempt from `theme_contrast`. Otherwise task 5.3 can fail, or someone may "fix" them with Lattice values.
  - ADR 0020 decision 2 ("no OS appearance sync or live switching") is a narrow scope. ADR 0025 should say it intentionally overrides that decision for this caption.
- **F-5: Carried constraints (historical M-3, still open).** Live window buttons over dialogs and High Contrast system colours are now invariants. ADR 0025 covers them through C1, which is fine. But the three constraints from M-3 still have no entries.

### Suggestions

- **S-a (still open):** `design.md` still has leftover names from the shared-button design:
  - "shared" at `:8` and the "Shared" states at `:143-147`
  - `DWM[Native frame]` at `:133`
  - "One child region" at `:206`, which now contradicts `:67` ("the child paints the entire band")
  - "ADR 0020 decisions 1-5 govern … native buttons" at `:234`
- **S-b (partly addressed):** ADR 0025 is already marked `accepted` and is in the architecture index. Task 1.1 re-confirms it, which is acceptable. Its Source line cites only the first answer on item 588. Add the C-1 and M-A answers there and to D2.
- **S-c (still open):** State the tab order of the menu, gear and window buttons. Add Alt+Space opening the system menu. Give the caption controls stable `ValueKey`s, as the integration-test skill recommends.
- **S-d (partly addressed):** Task 2.1 covers approved exit, but row 25's name only mentions Cancel. Rename the row or add one, using the existing `waitForProcessExit` seam.
- **S-e (still open):** When maximized, the work-area handling must still let an auto-hide taskbar appear.

### Builder follow-ups carried from the historical review

- **M-1:** Opening Settings and taking over the caption area resizes the workbench in three ways: the footer swap, the footer hidden in short editors, and the `WM_NCCALCSIZE` caption takeover. Keep the workbench constraints fixed and test that no terminal resize is sent. Still open.
- **M-2:** Headings need serif weight 400, but only 600 and 700 are bundled. Get the owner's acceptance on item 588 or bundle Regular. Still open.
- **M-3:** Add three carried constraints, each with one destination:
  1. The Settings menu is not the future workbench mode switch.
  2. The picker's return does not become a general list selection.
  3. Row summaries come from the live snapshot and are never stored.

  Still open (see F-5).
- **S-1:** Put the 500 px short-editor threshold into W1's requirement text. Still open; D3 has it, but the spec does not.
- **S-2:** Below 720 px, choose either the hamburger or the section menu, not both. Still open.
- **S-3:** Detect a new Flutter session. Now addressed by `design.md:67` ("start each Flutter session with a normal-mode reset"). Check this during implementation.

## Verdict

The owner's answers on item 588 resolve C-1 and M-A, and the design, ADR 0025, the spec scenarios, the test map and the tasks are consistent with them. M-B to M-D are resolved and M-E is mostly resolved. Every resolved item has an assertable THEN, a named test or a named evidence destination. Nothing left is blocking. F-1 to F-5, the suggestions and the six historical follow-ups go to the builder as follow-ups.

VERDICT: APPROVE

## Required Changes

None.

CHANGES_APPLIED: n/a

## Rebuttals

---

**Where I stopped:** I did not write `review.md` or any other file; this was a read-only review. To record it, save it to a scratch file and run `sw review record --kind design --change settings-match-drawing --result <scratch> --out openspec/changes/settings-match-drawing/review.md --route subagent --selection <select output>`. The modal-barrier mechanism in F-1 and the native tests in F-2 are the follow-ups I'd do first, before writing the red A1 rows in task 2.1.