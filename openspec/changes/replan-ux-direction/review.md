# Review

## Metadata

- Round: 69
- Prior round: Round 68, REVISE
- Reviewed: `replan-ux-direction` on `feat/replan-ux-direction`, revision `4ef6e72`. Static review. The 208 passing smoke checks and round 78 browser walk were reported, not rerun.

## Findings

**Round 68 follow-up**

- **Resolved. The roadmap distinguishes missing reports from unresolved cleanup.** Both the M2 criterion and change 9 keep the pane *Unknown* when its own report is missing or only an aggregate report exists. An explicit unresolved result shows *Could not confirm this shell stopped*. Only a confirmed stop offers **Start shell**. `openspec/roadmap.md:22,40`; `openspec/changes/document-kumiko-direction/design.md:676`.
- **Resolved. Releasing the sleep gate no longer promises a session.** The M2 criterion sends the held action through the normal launch path, which can report *not created* or refuse with `cleanupUnresolved`. `openspec/roadmap.md:22`; `openspec/changes/document-kumiko-direction/design.md:675`.
- **Resolved. Roadmap cards and milestone detail hand off focus.** Opening a card focuses its detail, and the detail's **Roadmap** button focuses the matching card. The smoke check covers both moves, and the browser walk records them. The offscreen case below is separate. `design/ux-pass-2026-11/_src/kit.js:608,623`; `design/ux-pass-2026-11/_src/smoke.mjs:1347–1353`; `openspec/changes/replan-ux-direction/tasks.md:10`.
- **Deferred to change 9 by owner decision.** How the host retains and reports per-launch outcomes, including reply loss, unanswered launches and restart, stays with `surface-sleep`. D58 retains the visible rule: a sent launch settles only on an explicit host outcome for its launch ID. `openspec/changes/document-kumiko-direction/design.md:671,675`; `openspec/roadmap.md:40`.

### Critical (blocking)

None.

### Moderate

- **Change 9. D58's no-answer path can erase a known shell outcome.** If a shell reports unresolved cleanup and the final settlement never arrives, *No answer* says every shell not confirmed stopped becomes *Unknown: no answer from the host*. That contradicts D58's rule that an explicit unresolved result belongs to the shell and remains distinct from a missing result. Keep *Could not confirm this shell stopped* and its reason for any pane that already received that result. Apply *Unknown* only to panes still missing their own result. `openspec/changes/document-kumiko-direction/design.md:677–678`; `openspec/roadmap.md:40`.
- **Roadmap can return focus to an offscreen card.** [INFERENCE] In a narrow window, leave Kumiko's Roadmap scrolled to M1, open M6 from the Planning sidebar, then activate **Roadmap** in the detail. The repaint restores the old scroll offset, and the return handler focuses M6 with scrolling suppressed. Reveal the target when it is outside the viewport, and cover the sidebar route in the browser. `design/ux-pass-2026-11/_src/final.html:314–319`; `design/ux-pass-2026-11/_src/kit.js:608,623,642,647,663`; `design/ux-pass-2026-11/_src/kit.css:205–209`.
- **Final's personal-agent entry points lose keyboard focus on open.** [INFERENCE] Activating a crew card or a personal-agent question's **Open chat** replaces the Needs you list. Neither handler focuses the destination, and repaint can only restore the old control if it still exists. Focus the selected conversation tab, as **Open in Agents** already does. `design/ux-pass-2026-11/_src/final.html:344–346,359–361,373`; `design/ux-pass-2026-11/_src/kit.js:644–647,659–665`.

### Suggestions

None.

## Verdict

Preserve explicit shell results on the no-answer path for change 9. Fix the mockup's offscreen Roadmap return and personal-agent focus hand-off. Host bookkeeping remains deferred.

VERDICT: REVISE  
CHANGES_APPLIED: n/a