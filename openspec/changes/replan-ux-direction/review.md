# Review

## Metadata

- Round: 62
- Prior round: Round 61, REVISE
- Reviewed: `replan-ux-direction` on `feat/replan-ux-direction`, revision `d220587`. Static review. The 201 passing smoke checks and Direction C browser check were reported, not rerun.

## Findings

**Round 61 follow-up**

- **Resolved. Held launches can fail after an idle settlement.** D58 now separates waking the view from starting a session. The M2 criterion and change 9 say that a held launch reports `cleanupUnresolved` and starts no session if shell cleanup remains unresolved. Change 9 names a test for that outcome. `openspec/changes/document-kumiko-direction/design.md:675,677`; `openspec/roadmap.md:22,40`.
- **Resolved. Direction C focuses the question it reveals.** Each question has a request-specific `K.openNeed` handler. The smoke check removes Mori's question, verifies the remaining handlers are distinct, then checks that the expander focuses the first newly revealed question. The built page contains the same handlers. `design/ux-pass-2026-11/_src/c.html:68–80`; `design/ux-pass-2026-11/c-pane-switch.html:1061–1073`; `design/ux-pass-2026-11/_src/smoke.mjs:1537–1547`.
- **Resolved. Direction C's Needs you heading is keyboard reachable.** It is a native button that opens the Agents board. `design/ux-pass-2026-11/_src/c.html:80`; `design/ux-pass-2026-11/c-pane-switch.html:1073`.
- **Still open, non-blocking. Final's narrow-width focus evidence.** The stub does not model CSS visibility or `offsetParent`, so it cannot distinguish the visible strip control from the hidden panel control. The recorded round 69 focus walk was at 2125 px. Verify the focus round trip from the strip to **Panel** and back below 1440 px in Scratch and a Git checkout. `design/ux-pass-2026-11/_src/final.html:75–88,379–390`; `design/ux-pass-2026-11/_src/kit.js:644–647`; `design/ux-pass-2026-11/_src/smoke.mjs:55–56,1526–1536`; `openspec/changes/replan-ux-direction/tasks.md:10`.

### Critical (blocking)

None.

### Moderate

- **D58 conflates a launch refused before spawn with a launch whose own cleanup is unresolved.** D58 says a failed launch adds nothing only after the host confirms its cleanup. But when an earlier shell has unresolved cleanup, `UnitManager.launch` rejects the new launch before inserting its pending ledger row. There is no unit under the new launch ID to reconcile. Apply the cleanup requirement only when the failed launch may have created a unit. In the held-terminal test, assert that only the original shell shows unresolved cleanup and that the refused launch leaves no new unresolved pane. `openspec/changes/document-kumiko-direction/design.md:675`; `packages/host/lib/src/unit_manager.dart:179–200`.
- **The M2 criterion says a held launch keeps the view loaded.** “So does any new chat or terminal” follows the sentence saying a pin keeps the view. D58 and change 9 say the launch waits behind the gate while an idle settlement can still unload the view. Rewrite the criterion to say the **launch waits**, and the wake finishes before the launch runs if the view unloaded. `openspec/roadmap.md:22,40`; `openspec/changes/document-kumiko-direction/design.md:674–675`.

### Suggestions

- Give keyboard focus a stable destination after an inline answer removes its button. Direction C's answer repaints the app, and `refocus` has no match for the retired control. Focus the Needs you heading while it remains, or the Agents quick link when the inbox empties. This preserves the existing rule against focusing a different request's answer. `design/ux-pass-2026-11/_src/c.html:69–81`; `design/ux-pass-2026-11/_src/kit.js:643–665,676–679`; `design/ux-pass-2026-11/_src/smoke.mjs:623–632`.

## Verdict

Distinguish pre-spawn refusal from unresolved cleanup of the attempted launch, and align the M2 criterion with D58's gate. The settled change 11 Git indicators and M3 folder Start decisions remain unchanged.

VERDICT: REVISE  
CHANGES_APPLIED: n/a