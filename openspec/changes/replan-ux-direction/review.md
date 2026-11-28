# Review

## Metadata

- Round: 64
- Prior round: Round 63, REVISE
- Reviewed: `replan-ux-direction` on `feat/replan-ux-direction`, revision `2d7e486`. Static review. The 203 smoke checks and browser walk were reported, not rerun.

## Findings

**Round 63 follow-up**

- **Resolved for the reported case. Lost pre-spawn refusal.** D58 now has the desktop send outstanding launch IDs to the replacement host. It reports the lost `cleanupUnresolved` refusal as *not created*, and the planned test leaves only the original shell's pane unresolved. The broader missing-row rule still has a gap, listed below. `openspec/changes/document-kumiko-direction/design.md:675–677`; `openspec/roadmap.md:40`; `packages/host/lib/src/unit_manager.dart:179–199`.
- **Resolved. Final focuses Needs you after an answer.** Both project permission and personal-agent answer handlers focus the heading. The heading stays mounted in the empty state, and the new smoke check answers through the last item. `design/ux-pass-2026-11/_src/final.html:358–363`; `design/ux-pass-2026-11/final.html:1351–1356`; `design/ux-pass-2026-11/_src/smoke.mjs:1558–1566`.
- **Remains resolved. A received pre-spawn refusal does not leave an unresolved pane.** The refusal precedes the pending ledger write, and D58 distinguishes it from failure after a unit may have been created. `packages/host/lib/src/unit_manager.dart:179–199`; `openspec/changes/document-kumiko-direction/design.md:675,677`.
- **Remains resolved. A held launch does not keep the view loaded.** An idle settlement can unload the view; the held launch waits for wake before it runs. `openspec/roadmap.md:22,40`; `openspec/changes/document-kumiko-direction/design.md:674–675`.
- **Remains resolved. Direction C restores focus after an inline answer.** Focus goes to the Needs you button while requests remain, then to the Agents link when the list empties. The expander still focuses the first newly revealed question, and the Needs you heading remains a native button. `design/ux-pass-2026-11/_src/c.html:68–81`; `design/ux-pass-2026-11/c-pane-switch.html:1061–1074`; `design/ux-pass-2026-11/_src/smoke.mjs:1537–1557`.
- **Still open, non-blocking. Final's narrow-width focus evidence.** The recorded Final focus walk for Scratch and a Git checkout was at 2125 px. The stub cannot distinguish the CSS-hidden panel button from the visible strip icon. The strip → **Panel** → strip keyboard round trip below 1440 px still needs browser evidence for both. `openspec/changes/replan-ux-direction/tasks.md:10`; `design/ux-pass-2026-11/_src/final.html:75–88,379–390`; `design/ux-pass-2026-11/_src/smoke.mjs:51–56,1527–1536`.

### Critical (blocking)

None.

### Moderate

- **D58 can report an explicitly cleared launch as one that never spawned.** ADR 0001 lets the user confirm that an unresolved unit is gone. `CleanupService.confirm` deletes the unit's row and returns counts, not a per-launch outcome. If the desktop never got the open reply and the connection drops after that deletion, the next host sees no row and D58 reports *not created*, even though the unit spawned. Retain a per-launch *user confirmed gone* outcome until the desktop settles that launch. Test a disconnect after confirmation is recorded and before the desktop receives it. `docs/adr/0001-desktop-and-child-execution-host.md:24–38`; `packages/host/lib/src/cleanup_service.dart:226–244`; `openspec/changes/document-kumiko-direction/design.md:675–676`; `openspec/roadmap.md:40`.
- **An unanswered launch can prevent sleep indefinitely on a connection that stays open.** An outstanding launch blocks the sleep request before D58's no-answer deadline can start. The existing launch RPC waits for a reply or connection closure, and the new launch-ID reconciliation runs only on the next host. Specify how change 9 handles an unanswered open on a still-connected host without treating the unit as absent or issuing a sleep request that omits it. Test that path separately from a lost refusal followed by reconnect. `openspec/changes/document-kumiko-direction/design.md:675–677`; `packages/desktop/lib/src/launcher_link.dart:37–49,292–298`; `packages/host_protocol/lib/src/connection.dart:232–255,458–469,613–625`.

### Suggestions

- **Preserve Final's Needs you heading focus through a background repaint.** If a checkout finishes waking after an answer focuses the heading, `finishWake` repaints the inbox. `K.paint` replaces the heading, and its focus lookup only restores drafts or controls with an `onclick`. Give the heading a stable focus key that the lookup can restore, and test an answer followed by wake completion. `design/ux-pass-2026-11/_src/final.html:169–175,358–363`; `design/ux-pass-2026-11/_src/kit.js:643–666,688`; `openspec/changes/replan-ux-direction/design.md:244`.

## Verdict

Keep the lost-refusal test. Distinguish a launch that never spawned from one cleared by the user, and define what happens when an open reply never arrives on a live connection. The settled change 11 Git indicators and M3 folder Start decisions remain unchanged.

VERDICT: REVISE  
CHANGES_APPLIED: n/a