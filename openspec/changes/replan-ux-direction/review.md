# Review

## Metadata

- Round: 55
- Prior round: Round 54, REVISE
- Reviewed: `replan-ux-direction` on `feat/replan-ux-direction`, revision `8111320`. Static review. The 193 passing smoke checks and browser wake check were reported, not rerun.

## Findings

**Round 54 follow-up**

- **Partly resolved: Resume focus.** `K.go` cancels pending focus when the user leaves the target checkout or view, and `K.tab` cancels it when the user selects another tab. The smoke check now covers switching away and back. Creating a tab still bypasses cancellation. `design/ux-pass-2026-11/_src/kit.js:652,667,675`; `design/ux-pass-2026-11/_src/smoke.mjs:1472–1481`.
- **Resolved: Direction C's split-chat routing.** The rows now have distinct labels and pass their own session IDs to `K.openSess`. The smoke check clicks the waiting chat's row with its sibling pane selected and checks that focus moves to the waiting chat's composer. `design/ux-pass-2026-11/_src/c.html:105–111`; `design/ux-pass-2026-11/_src/smoke.mjs:1483–1492`.
- **Partly resolved: host loss releases the gate without starting a session.** D58 and change 9 now require the normal disconnected result, with no new session reported or started on reconnect. The M2 exit criterion still promises that the launch opens after host loss. The gate outcomes and test ownership otherwise agree: change 9 owns tab-strip launches, and change 14 owns Tasks Start. `openspec/changes/document-kumiko-direction/design.md:675–678`; `openspec/roadmap.md:22,40,45`.
- **Resolved: Needs you counts and Direction C expansion.** The smoke check reads each direction's badge before adding ten requests to one checkout, after adding them, and after answering one. It also checks that C's expanded list contains every remaining injected request. A still counts recorded requests, and B retains its single-dot priority. `design/ux-pass-2026-11/_src/a.html:65–70`; `design/ux-pass-2026-11/_src/b.html:75–85`; `design/ux-pass-2026-11/_src/c.html:69–80`; `design/ux-pass-2026-11/_src/smoke.mjs:1493–1501`.
- **Resolved: draft identity.** The state table and mechanism ledger both key chat drafts by checkout and session. The moved-chat smoke check verifies that the draft follows the session. `openspec/changes/replan-ux-direction/design.md:220,255`; `design/ux-pass-2026-11/_src/kit.js:384–390`; `design/ux-pass-2026-11/_src/smoke.mjs:1444–1452`.
- **Resolved in the test plan: no-answer gate release.** D58 and change 9 now require a fake-clock case where the host stays connected, does not answer, and the deadline releases a held new chat. This is planned product coverage, not one of the mockup checks. `openspec/changes/document-kumiko-direction/design.md:677–678`; `openspec/roadmap.md:40`.

### Critical (blocking)

None.

### Moderate

- **New tab during wake can still revive stale Resume focus.** The final mockup leaves the tab strip active during wake. `K.newTab` selects the new terminal tab without clearing `K.pend`. [INFERENCE] Resume into a sleeping checkout, click **New tab**, then return to the original tab before wake completes. `K.tab` sees the original target and leaves the pending focus intact, so wake completion takes focus from the tab button and puts it in the composer. Apply the same cancellation rule to every active-tab change and cover the rendered **New tab** path. `design/ux-pass-2026-11/_src/final.html:378`; `design/ux-pass-2026-11/_src/kit.js:440–445,667–675,688–690`; `design/ux-pass-2026-11/_src/smoke.mjs:898–907,1472–1481`.
- **The M2 exit criterion still promises launch success after disconnect.** It says a held chat or terminal “opens in the loaded view” and includes host loss in that rule. D58 and change 9 say the saved layout opens, but the launch returns disconnected and is not replayed. Make the exit criterion distinguish opening the layout from starting a session. `openspec/roadmap.md:22,40`; `openspec/changes/document-kumiko-direction/design.md:675–676`.
- **The sleep gate does not specify how to handle a launch already past its entry point.** The existing terminal launch awaits `profileList()` before it adds a pane or starts a shell. [INFERENCE] If change 9 checks the gate only when the action enters, that continuation can add a shell after sleep has taken its snapshot, leaving the shell outside the host request. Specify that launch and sleep must arbitrate at the point that commits the pane and starts the session, or that an outstanding launch blocks sleep admission. Test a launch held before pane creation, then try to admit sleep. `packages/desktop/lib/src/workbench_controller.dart:1052,1102–1123`; `openspec/changes/document-kumiko-direction/design.md:673–675`; `openspec/roadmap.md:40`.

### Suggestions

- Render Direction C's chat rows as buttons. A clickable `div` fixes the mouse destination but leaves the row out of the keyboard tab order. Check that both split-chat rows can be activated from the keyboard. `design/ux-pass-2026-11/_src/c.html:105–111`.
- Distinguish checkout-name collisions in the mockup from real Git and filesystem collisions. The chooser and its test only inspect registered checkouts. When change 14 implements worktree creation, check a branch with no worktree and a destination directory Kumiko has never opened. `design/ux-pass-2026-11/_src/final.html:185,200–207`; `design/ux-pass-2026-11/_src/smoke.mjs:1365–1373`; `openspec/roadmap.md:45`.

## Verdict

Cancel Resume focus when creating a tab during wake, align the M2 exit criterion with the disconnected launch result, and define how sleep admission handles launches already in progress. The change 11 Git indicators and M3 folder Start decisions remain unchanged.

VERDICT: REVISE  
CHANGES_APPLIED: n/a