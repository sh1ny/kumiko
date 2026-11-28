# Review

## Metadata

- Round: 58
- Prior round: Round 57, REVISE
- Reviewed: `replan-ux-direction` on `feat/replan-ux-direction`, revision `f920241`. Static review. The 197 passing smoke checks were reported, not rerun.

## Findings

**Round 57 follow-up**

- **Resolved in the plan.** The launch gate waits for terminal and containment IDs or the agent session ID. The planned tests hold each reply, including for **Start shell** in an existing pane. `openspec/changes/document-kumiko-direction/design.md:675,678`; `openspec/roadmap.md:40`.
- **Resolved in the plan.** D58 checks for outstanding launches and closes the gate without an intervening await. The gate stays closed through the sleep-record write and request send. The held-write test checks that a new chat waits and is not included in the request. `openspec/changes/document-kumiko-direction/design.md:675,678`; `openspec/roadmap.md:40`.
- **Resolved for Direction C's conversation rows.** Each row supplies its own `achat`. The smoke check clicks **Weekly plan** and then **Home** in the built page and checks the displayed title and composer identity for both. `design/ux-pass-2026-11/_src/c.html:93,133–137`; `design/ux-pass-2026-11/_src/smoke.mjs:1515–1524`.
- **Resolved in the plan.** A failed or timed-out sleep-record write sends nothing, keeps the surface loaded and releases the waiting launch. D58 calls for a test of each failure with a chat already waiting. `openspec/changes/document-kumiko-direction/design.md:675,678`; `openspec/roadmap.md:40`.
- **Resolved in the plan.** A failed launch adds nothing only after confirmed cleanup. Unresolved cleanup keeps the surface awake and shows *Could not confirm this shell stopped*. The immediate failure case has a planned test; recovery of that pane is a separate finding below. `openspec/changes/document-kumiko-direction/design.md:675,678`; `openspec/roadmap.md:40`.
- **Resolved in the plan for shells with a recorded containment ID.** The host retains confirmed per-unit cleanup results until the desktop receives them. The next host reports retained results, and the planned disconnect test checks that the matching pane becomes ended and offers **Start shell**. `openspec/changes/document-kumiko-direction/design.md:676,678`; `openspec/roadmap.md:40`.
- **Resolved in Direction C's markup and focus handlers.** **Panel** is positioned relative to the workbench centre. The two toggles focus each other's replacement, and the stub smoke check covers both transfers. It does not measure browser layout. `design/ux-pass-2026-11/_src/c.html:131`; `design/ux-pass-2026-11/_src/kit.js:535,645–647`; `design/ux-pass-2026-11/_src/smoke.mjs:1508–1514`.

### Critical (blocking)

None.

### Moderate

- **D58 does not say how a failed launch's pane receives its cleanup result.** A launch can spawn a shell and fail before the host returns a successful open reply. The current host rethrows the open failure after attempting cleanup, and the desktop can also lose the connection before receiving any reply. D58 correctly keeps the pane unresolved, but its recovery path matches only containment IDs obtained from successful opens. [INFERENCE] Even if the next host reports that unit gone, the desktop may have no way to match the result to the failed pane. Define how the launch attempt is correlated with its cleanup result when the open reply is lost. Test two launches in the same checkout with different cleanup outcomes. `openspec/changes/document-kumiko-direction/design.md:674–676,678`; `packages/host/lib/src/terminal/terminal_service.dart:265–330`; `packages/desktop/lib/src/terminal/terminal_controller.dart:277–297`.
- **D58 protects reopened layouts from late settlement, but not hidden surfaces that changed after the deadline.** The deadline releases queued launches while the host may still be settling the old request. The no-answer rule bars a late unload only if the user reopened the saved layout. [INFERENCE] A late idle answer can still drive an unload after the surface was pinned or gained a session that the old request never named. Make the deadline final for the unload decision. Late replies can still settle the named shells. Test a surface that stays hidden, is pinned after the deadline, then receives an idle settlement. `openspec/changes/document-kumiko-direction/design.md:672,674–677`; `openspec/roadmap.md:40`.
- **Direction C's personal-agent Needs you rows still inherit the previous conversation index.** The row changes `agent` but leaves `achat` unchanged. [INFERENCE] With Mori's **Weekly plan** open, clicking the text of Mori's pending question leaves **Weekly plan** in the panel. The question card is rendered only in **Home**. Route the row to the conversation that contains the question and test the click with a different conversation already open. `design/ux-pass-2026-11/_src/c.html:69–79,133–137`; `design/ux-pass-2026-11/_src/kit.js:589–596,652`; `design/ux-pass-2026-11/_src/smoke.mjs:1515–1524`.

### Suggestions

- Reference D58 and change 9 from the M2 sleep exit criterion rather than restating only part of admission. The criterion checks activity at admission but omits the case change 9 now requires: a turn starts and finishes after the desktop's last check, and the host still refuses the close. `openspec/roadmap.md:22,40`; `openspec/changes/document-kumiko-direction/design.md:674,678`.
- Render Direction C's conversation rows as buttons. The click routing is fixed, but the rows are still `div` elements with `onclick`, so Tab cannot reach them. Check that Enter opens the named conversation. `design/ux-pass-2026-11/_src/c.html:93`; `design/ux-pass-2026-11/_src/smoke.mjs:1515–1520`.

## Verdict

Revise D58 so a failed open can recover its own cleanup result and a settlement arriving after the deadline cannot unload the view. Fix Direction C's remaining request-to-conversation route. The settled change 11 Git indicators and M3 folder Start decisions remain unchanged.

VERDICT: REVISE  
CHANGES_APPLIED: n/a