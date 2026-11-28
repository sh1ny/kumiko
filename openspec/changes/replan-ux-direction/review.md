# Review

## Metadata

- Round: 84
- Prior round: Round 83, REVISE
- Reviewed: `replan-ux-direction` on `feat/replan-ux-direction`, revision `30fb501`. Static review. The reported 225 smoke checks and browser checks were not rerun.

## Findings

**Round 83 follow-up**

- **Resolved: first-launch rule in the roadmap and D4.** Change 8 and both copies of D4 now say that a named destination takes precedence over Scratch. D4's choice text also says that display options alone do not change the landing view. `openspec/roadmap.md:39`; `openspec/changes/replan-ux-direction/design.md:59,132`; `openspec/changes/document-kumiko-direction/specs/workbench-layout/spec.md:539–548`.
- **Resolved: Tasks applied the draft during a repaint.** The table reads the applied query, and only the input's Enter handler updates it. The smoke check repaints before invoking that handler and checks the rows on both sides of Enter. `design/ux-pass-2026-11/_src/kit.js:548,565,653–662`; `design/ux-pass-2026-11/_src/smoke.mjs:394–404`.
- **Resolved: placement and coverage of the main-checkout reuse scenario.** The Open folder scenario now sits under *Selecting a checkout shows its own surface*. The adjacent migration scenario covers panes in both the main checkout and the saved subfolder of its never-saved worktree. `openspec/changes/document-kumiko-direction/specs/workbench-layout/spec.md:481–509`.
- **Resolved for the reported right-panel case.** Final no longer treats `#rpHidden=true` as a destination. The smoke check covers it alone and with a checkout named. Other fragment cases are listed below. `design/ux-pass-2026-11/_src/kit.js:718`; `design/ux-pass-2026-11/_src/final.html:415–418`; `design/ux-pass-2026-11/_src/smoke.mjs:406–409`.
- **Deferred to change 9 by owner decision: launch bookkeeping, carried forward from round 83.** D58 and roadmap change 9 agree: without an explicit host outcome for the launch ID, the pane stays *Unknown*, the surface stays awake, and the pane does not offer another launch. Change 9 owns how the host keeps and reports that outcome. `openspec/changes/document-kumiko-direction/design.md:670,675`; `openspec/roadmap.md:40`.

### Critical (blocking)

None.

### Moderate

- **A Tasks scope option still bypasses Scratch.** `K.parse()` treats any populated `tasks` object as a destination. [INFERENCE] `final.html#all=1` opens the default sample checkout without opening Tasks, even though the fragment only changes Tasks scope. Keep Tasks options separate from destination detection. Check that `#all=1` alone opens empty Scratch and that `#view=tasks&all=1` opens Tasks widened to all projects. `openspec/changes/replan-ux-direction/design.md:59`; `design/ux-pass-2026-11/_src/kit.js:713–725`; `design/ux-pass-2026-11/_src/final.html:415–416`.
- **Final's published “Jump to latest” link opens Scratch.** The link supplies `#scroll=1` without a checkout, and the parser correctly treats scroll as an option. [INFERENCE] Final opens empty Scratch, so the scroll handler finds no streaming chat and the tour stops there. Name `co=kumiko-stream` in the published link and check that the link opens the chat scrolled away from the latest text. `design/ux-pass-2026-11/_src/index.html:104`; `design/ux-pass-2026-11/index.html:365`; `design/ux-pass-2026-11/_src/kit.js:717–725`; `design/ux-pass-2026-11/_src/final.html:415–416`.

### Suggestions

- **Check the Tasks rows through the actual wake repaint.** The wake check asserts that the draft and focus survive, while the Enter check asserts that a direct `K.paint()` leaves the rows unchanged. Extend the wake check to assert that the rows stay unchanged until Enter, then check the filtered rows. `design/ux-pass-2026-11/_src/smoke.mjs:379–404`.

## Verdict

Fix Final's first-launch handling for Tasks options and give the published streaming tour an explicit checkout destination.

VERDICT: REVISE  
CHANGES_APPLIED: n/a