# Review

## Metadata

- Round: 65
- Prior round: Round 64, REVISE
- Reviewed: `replan-ux-direction` on `feat/replan-ux-direction`, revision `1aab123`. Static review. The 204 smoke checks and browser walk were reported, not rerun.

## Findings

**Round 64 follow-up**

- **Deferred to change 9. Distinguishing confirmed gone from never created.** D58 now requires an explicit host outcome for the launch ID and lists *not created* and *confirmed gone* separately. The roadmap assigns retention and reporting of those outcomes, including after user confirmation and restart, to `surface-sleep`. The rule no longer equates a missing record with *not created*. `openspec/changes/document-kumiko-direction/design.md:670,675`; `openspec/roadmap.md:40`.
- **Deferred to change 9. A launch that goes unanswered on a live connection.** D58 says the pane stays *Unknown*, the surface stays awake, and the pane offers no second launch. The roadmap explicitly assigns the still-connected, unanswered launch to change 9 for design and testing. `openspec/changes/document-kumiko-direction/design.md:675,677`; `openspec/roadmap.md:40`.
- **Resolved. Final retains Needs you heading focus through a background wake.** The heading now has a stable `data-fk` and can receive programmatic focus. `K.paint` restores that key after replacing the inbox. The regression check answers a request before completing Mythspine’s wake, and the browser result is recorded. `design/ux-pass-2026-11/_src/final.html:358–362`; `design/ux-pass-2026-11/_src/kit.js:643–666,688`; `design/ux-pass-2026-11/_src/smoke.mjs:1567–1574`; `openspec/changes/replan-ux-direction/tasks.md:10`.
- **Round 64 carryovers.** Lost pre-spawn refusal reconciliation is now **deferred to change 9**; a refusal that reaches the desktop and explicitly reports *not created* **remains resolved**. A held launch still does not keep an otherwise idle view loaded. Final still focuses its heading after the last answer, and Direction C still returns focus to its heading while requests remain and to the Agents link when the list empties. `openspec/changes/document-kumiko-direction/design.md:674–675`; `openspec/roadmap.md:40`; `design/ux-pass-2026-11/_src/smoke.mjs:1548–1566`.
- **Still open, non-blocking. Final’s narrow-width focus evidence.** The 1200 px walk records focus moving to **Panel** when hiding from the strip, but does not establish focus returning to the visible strip in both Scratch and a Git checkout. The 2125 px walk covers both surfaces with the strip hidden by CSS. The stub cannot distinguish those layouts. `openspec/changes/replan-ux-direction/tasks.md:10`; `design/ux-pass-2026-11/_src/final.html:74–88,379–390`; `design/ux-pass-2026-11/_src/smoke.mjs:51–56,1527–1536`.

### Critical (blocking)

None.

### Moderate

- **Change 9: the old “or the launch failed” wording still gives a second settlement rule.** D58 first says a launch stops being outstanding once the host returns IDs “or the launch has failed,” then says it settles *only* on an explicit host outcome for its launch ID. The M2 exit criterion repeats the unqualified failure rule, and change 9’s entry contains both versions. A reader can treat a desktop-side RPC failure after dispatch as enough to clear the launch, even though the pane must stay *Unknown* and block sleep. Replace the earlier completion clauses with a reference to the explicit-outcome rule. Keep the disconnected result for a held action that never reached the host separate. `openspec/changes/document-kumiko-direction/design.md:675`; `openspec/roadmap.md:22,40`.

### Suggestions

- **Make Final’s crew cards keyboard-operable.** The cards under **What the crew is doing** open agent chats through `onclick` on plain `<div>` elements, so Tab cannot reach them and Enter cannot activate them. Use native buttons, as the Agents sidebar does for the same destination. `design/ux-pass-2026-11/_src/final.html:307–309,361`.

## Verdict

Make the explicit host outcome the only rule for settling a dispatched launch in D58 and the roadmap. Leave outcome retention, reconciliation, and unanswered-launch handling to change 9. The change 11 Git indicators and M3 folder Start decisions remain settled.

VERDICT: REVISE  
CHANGES_APPLIED: n/a