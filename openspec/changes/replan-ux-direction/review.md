# Review

## Metadata

- Round: 17
- Prior round: Round 16, REVISE
- Reviewed: `replan-ux-direction` on `feat/replan-ux-direction`, revision `9c4340a`. Static review. The 96 stub-DOM checks and Orca browser walks are recorded in `openspec/changes/replan-ux-direction/tasks.md:10`; neither was rerun.

## Findings

**Round 16 follow-up**

- **Project menu focus and Escape: resolved.** Opening the menu focuses its first enabled action. Escape closes it before Tasks and restores focus to the opener. **Open plan** focuses the selected plan row. The Orca record covers that sequence. Leaving the menu by Tab is a separate finding below. (`design/ux-pass-2026-11/_src/final.html:283–294,304–313`; `design/ux-pass-2026-11/_src/kit.js:727–732`; `openspec/changes/replan-ux-direction/tasks.md:10`)
- **D41 first-launch instruction and qualification row: resolved.** D41 marks the Personal-first instruction historical. The qualification row now calls for Scratch first and a structured agent launch after folder selection, consistent with the collaboration spec. (`openspec/changes/document-kumiko-direction/design.md:487–488,799`; `openspec/changes/document-kumiko-direction/specs/collaboration-deployment/spec.md:20–29`)
- **Browser coverage of the last-tab fallback: resolved.** The Orca record confirms that Enter on the last tab's close button focused **New tab**, and Enter there opened a terminal. The stub separately checks the focus fallback. (`openspec/changes/replan-ux-direction/tasks.md:10`; `design/ux-pass-2026-11/_src/kit.js:668–674`; `design/ux-pass-2026-11/_src/smoke.mjs:779–790`)

### Critical (blocking)

None.

### Moderate

- **Start can attach Resume to an item in another repository.** The new key distinguishes kind and number, but GitHub numbers are repository-local. `startIn` searches all rows without checking the project when a key is present. [INFERENCE] If two projects have issue `#55`, starting the second can open a chat in the correct checkout but put **Resume** on the first project's row. Match the project as well as kind and number, and test the collision from **All projects**. The current same-title check uses different numbers in one project. (`design/ux-pass-2026-11/_src/kit.js:539–544,566–569`; `design/ux-pass-2026-11/_src/final.html:200–212`; `design/ux-pass-2026-11/_src/smoke.mjs:819–824`)
- **New worktree can silently select the main checkout.** The branch slug can be empty for a title with no ASCII letters or digits. The dialog still offers **New worktree** and displays `feat/`, but `startIn` treats the empty slug as the main-checkout choice. Keep the choice separate from the generated name and supply a valid name even when the title yields no slug. (`design/ux-pass-2026-11/_src/final.html:183–191,200–210`; `openspec/changes/document-kumiko-direction/design.md:725`)
- **The project menu stays open after keyboard focus leaves it.** The menu is appended at the end of `body` and has no focus-exit dismissal. [INFERENCE] Shift+Tab from its first action can return focus to the page while the menu remains open. The next Escape then closes the menu and pulls focus back to the opener. Dismiss on focus exit without stealing focus from its new destination. Extend the browser walk past both ends of the menu. (`design/ux-pass-2026-11/_src/final.html:283–294`; `design/ux-pass-2026-11/_src/kit.js:727–732`; `openspec/changes/replan-ux-direction/tasks.md:10`)
- **The waking Changes panel remains editable.** Final makes the centre pane inert but renders the Changes panel normally throughout wake. Mythspine has a changed file, so that panel exposes its commit-message field before the wake bar reaches Git status. Keep the tab strip usable and defer or disable the Changes controls until Git status is ready. The current wake check covers only the centre pane and tab strip. (`design/ux-pass-2026-11/_src/final.html:333–335,375–390`; `design/ux-pass-2026-11/_src/kit.js:477–481,519–527`; `design/ux-pass-2026-11/_src/smoke.mjs:827–830`; `openspec/changes/document-kumiko-direction/design.md:679`)

### Suggestions

- **Make the strategy's first-launch wording explicit.** Say that Scratch opens empty and the user can choose **New terminal** before opening a folder. The current phrasing, “A terminal opens in Scratch,” can read as an automatic shell launch. (`openspec/strategy.md:11`; `openspec/changes/document-kumiko-direction/specs/collaboration-deployment/spec.md:20–25`)

## Verdict

FULL and `skip_specs: true` remain appropriate. All three round 16 findings are resolved. Before approval, fix the two Start cases that can associate work with the wrong item or checkout, and finish the menu and wake interaction fixes. None requires a new scope decision.

VERDICT: REVISE  
CHANGES_APPLIED: n/a