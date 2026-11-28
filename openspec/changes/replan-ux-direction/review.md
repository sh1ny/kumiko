# Review

## Metadata

- Round: 63
- Prior round: Round 62, REVISE
- Reviewed: `replan-ux-direction` on `feat/replan-ux-direction`, revision `1e4a23d`. Static review. The 202 passing smoke checks and Direction C browser walk were reported, not rerun.

## Findings

**Round 62 follow-up**

- **Resolved. Pre-spawn refusal is distinct from unresolved cleanup.** D58 says a refusal before the pending ledger write creates no unit and leaves no pane waiting on cleanup. The planned held-launch test checks that only the original shell’s pane stays unresolved. This matches the order in `UnitManager.launch`. `openspec/changes/document-kumiko-direction/design.md:675,677`; `openspec/roadmap.md:40`; `packages/host/lib/src/unit_manager.dart:179–199`.
- **Resolved. A held launch no longer keeps the view loaded in the M2 criterion.** The launch waits for the request’s outcome, and the wake finishes before the launch runs if settlement unloaded the view. `openspec/roadmap.md:22,40`; `openspec/changes/document-kumiko-direction/design.md:674–675`.
- **Resolved. Direction C returns focus after an inline answer.** The answer handlers focus the Needs you heading while requests remain and the Agents link when the list empties. The built page includes the fix, and the smoke check answers through the whole list. `design/ux-pass-2026-11/_src/c.html:68–81`; `design/ux-pass-2026-11/c-pane-switch.html:1061–1074`; `design/ux-pass-2026-11/_src/smoke.mjs:1548–1557`.
- **Remains resolved. Direction C’s expander focuses the first newly revealed question.** The check verifies distinct request handlers and asserts that focus lands on the newly revealed control. `design/ux-pass-2026-11/_src/c.html:69–80`; `design/ux-pass-2026-11/_src/smoke.mjs:1537–1547`.
- **Remains resolved. Direction C’s Needs you heading is keyboard reachable.** It is a native button that opens the Agents board in source and in the built page. `design/ux-pass-2026-11/_src/c.html:80`; `design/ux-pass-2026-11/c-pane-switch.html:1073`.
- **Still open, non-blocking. Final’s narrow-width focus evidence.** The recorded Final browser walk was at 2125 px. The stub cannot distinguish a CSS-hidden panel button from the visible strip icon. Check the strip → **Panel** → strip focus round trip below 1440 px in Scratch and a Git checkout. `openspec/changes/replan-ux-direction/tasks.md:10`; `design/ux-pass-2026-11/_src/final.html:75–88,379–390`; `design/ux-pass-2026-11/_src/smoke.mjs:51–56,1526–1536`.

### Critical (blocking)

None.

### Moderate

- **D58 does not settle a launch whose pre-spawn refusal reply is lost.** The desktop cannot distinguish a lost refusal from a lost open reply after spawn. D58 reconciles the latter by launch ID, but a refusal before the pending write leaves no unit for reconciliation to report. An attempted launch can therefore remain unresolved after reconnect even though it never spawned. Specify how the replacement host confirms *no unit was created* for that launch ID once the previous host can no longer spawn it. Test a lost pre-spawn refusal and distinguish it from the existing crash-after-spawn case; only the original shell may remain unresolved. `openspec/changes/document-kumiko-direction/design.md:675–677`; `packages/host/lib/src/unit_manager.dart:179–199`; `docs/adr/0001-desktop-and-child-execution-host.md:23–36`.

### Suggestions

- **Give Final’s Needs you list a focus destination after an answer.** Its answer handlers repaint and remove the focused button without moving focus. Give the list heading a programmatic focus target, including in the empty state, rather than moving focus to another request’s answer. `design/ux-pass-2026-11/_src/final.html:358–363`; `design/ux-pass-2026-11/_src/kit.js:643–665,676–679`.

## Verdict

Specify and test how a lost pre-spawn refusal settles after reconnect. The settled change 11 Git indicators and M3 folder Start decisions remain unchanged.

VERDICT: REVISE  
CHANGES_APPLIED: n/a