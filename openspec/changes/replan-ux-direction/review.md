# Review

## Metadata

- Round: 52
- Prior round: Round 51, REVISE
- Reviewed: `replan-ux-direction` on `feat/replan-ux-direction`, revision `d7fd972`. Static review. The 188 passing smoke checks were reported, not rerun.

## Findings

**Round 51 follow-up**

- **Resolved: D58 could miss delegated work before settlement.** The host now counts OMP delegated work at any point between admission and settlement, even if it finishes before settlement. D58 and the roadmap require a test that withholds both updates from the desktop and checks that the shells settle without unloading the view. This is a planned product test, not a mockup smoke check. `openspec/changes/document-kumiko-direction/design.md:674,678`; `openspec/roadmap.md:22,40`.
- **Partly resolved: Tasks Resume followed the old tab.** GitHub and local rows now retain the session ID and find its current tab. The GitHub check covers the move with the old tab still open and after it closes. Resume still selects only the tab, not the session's pane in a split. See Moderate. `design/ux-pass-2026-11/_src/kit.js:566–569,690`; `design/ux-pass-2026-11/_src/final.html:128,210–212`; `design/ux-pass-2026-11/_src/smoke.mjs:1443–1449`.
- **Resolved: streaming wrote status to the tab.** Completion and replay now update the streamed session through `setSess`. The smoke check verifies that the working-session count drops and rises while the sibling keeps the tab in its waiting state. `design/ux-pass-2026-11/_src/kit.js:355–357,381–382`; `design/ux-pass-2026-11/_src/smoke.mjs:1451–1457`.
- **Resolved on the named request counts; partial across the alternatives.** A's overview and bell, B's rail and inbox badges, and C's Needs you count now include every open coding request. A's Agents segment and quick link still count only personal-agent questions. A's row, B's header and C's footer now use `working(co)`, but B's row and C's project card can still hide a running sibling. `design/ux-pass-2026-11/_src/a.html:59–70,120,135–143`; `design/ux-pass-2026-11/_src/b.html:75–85,107–108,121–128`; `design/ux-pass-2026-11/_src/c.html:69–80,105–111,145–148`.
- **Still resolved from Round 50: Open chat routes to the asking session, and the split check verifies pane ownership.** The check verifies that each pane contains only its own request and that Open chat focuses the asking pane and its composer. `design/ux-pass-2026-11/_src/kit.js:690`; `design/ux-pass-2026-11/_src/smoke.mjs:1421–1442`.

### Critical (blocking)

None.

### Moderate

- **D58 does not say how Tasks Start joins an in-flight sleep.** The host settles only the sessions named in the request. D58 gates row selection and protects a layout reopened after a deadline, but D63 also lets Start create a chat in the main checkout from elsewhere. [INFERENCE] If Start creates that chat before settlement, the old request can report idle without ever seeing the new session. Define Start in an already-admitted checkout to wait for settlement before creating the chat. Add a deterministic case that holds settlement, chooses Main checkout from Tasks, then releases the idle answer and checks that the new chat opens in a loaded view. `openspec/changes/document-kumiko-direction/design.md:674–677,725`; `openspec/roadmap.md:40,45`; `design/ux-pass-2026-11/_src/final.html:199–213`.
- **Resume can leave the wrong pane focused.** Both row renderers resolve `sess` to a tab and call `K.openChat`, which focuses the tab button and leaves `t.fp` unchanged. [INFERENCE] If the task's chat has moved into the second pane of a split, Resume can leave the first pane selected. Use the session-targeted navigation that Open chat already uses. Extend the move check to land in a split with the other pane focused, and assert focus on the task chat's composer. `design/ux-pass-2026-11/_src/kit.js:452–458,566–569,690`; `design/ux-pass-2026-11/_src/final.html:128`; `design/ux-pass-2026-11/_src/smoke.mjs:1443–1449`.

### Suggestions

- Use the existing split fixture to check the alternatives' visible counts and status. B's row returns at `Needs you` before checking for working sessions, C's project card reads aggregate tab status, and A and B still print `3 agents working` in their footers. The new check does not leave a waiting sibling in the same checkout and skips the request-count assertion for C. `design/ux-pass-2026-11/_src/a.html:143`; `design/ux-pass-2026-11/_src/b.html:75–81,165`; `design/ux-pass-2026-11/_src/c.html:105–111`; `design/ux-pass-2026-11/_src/smoke.mjs:1459–1466`.
- Key mockup composer drafts by session rather than by tab and pane index. [INFERENCE] In the moved-chat fixture, a typed draft would stay in the old slot instead of following the chat. Type a draft before the move and verify that it follows the session. Update the design's stale claim that Resume expires when the original tab closes. `design/ux-pass-2026-11/_src/kit.js:447–458,653–662`; `design/ux-pass-2026-11/_src/smoke.mjs:1431–1435`; `openspec/changes/replan-ux-direction/design.md:220,246`.

## Verdict

Define how Start waits for in-flight sleep settlement, and make Resume focus the task's chat in a split. The change 11 Git indicators and M3 folder Start decisions remain unchanged.

VERDICT: REVISE  
CHANGES_APPLIED: n/a