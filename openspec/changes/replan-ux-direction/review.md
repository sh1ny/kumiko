# Review

## Metadata

- Round: 70
- Prior round: Round 69, REVISE
- Reviewed: `replan-ux-direction` on `feat/replan-ux-direction`, revision `3b28fed`. Static review. The 208 passing smoke checks and round 79 browser walk were reported, not rerun.

## Findings

**Round 69 follow-up**

- **Resolved. A missing settlement no longer erases a known shell result.** D58 preserves *Could not confirm this shell stopped* and the host's reason on both host loss and no answer. Only a shell without its own result becomes *Unknown*. The fake-clock case covers one unresolved shell while the other shell's result and the settlement are withheld. The M2 criterion and change 9 preserve the same distinction. `openspec/changes/document-kumiko-direction/design.md:676–677`; `openspec/roadmap.md:22,40`.
- **Resolved. The Roadmap button reveals the card it focuses.** The return handler now scrolls the matching card into view. The smoke check covers focus and the scroll request, and the reported 1200 px browser walk covers the offscreen M6 case. `design/ux-pass-2026-11/_src/kit.js:623,647`; `design/ux-pass-2026-11/_src/smoke.mjs:1347–1353`; `openspec/changes/replan-ux-direction/tasks.md:10`.
- **Resolved. Final's crew cards and personal-agent Open chat buttons focus the destination tab.** Both handlers focus the conversation tab they select. The smoke check covers both entry points. `design/ux-pass-2026-11/_src/final.html:359–361,372`; `design/ux-pass-2026-11/_src/smoke.mjs:1596–1605`.
- **Deferred to change 9 by owner decision.** D58 and the roadmap agree that a sent launch stays outstanding until the host reports an explicit outcome for its launch ID. How the host retains and reports that outcome across reply loss, no answer or restart remains with `surface-sleep`. `openspec/changes/document-kumiko-direction/design.md:671,675`; `openspec/roadmap.md:22,40`.

### Critical (blocking)

None.

### Moderate

- **Answering inside a personal-agent chat drops keyboard focus.** [INFERENCE] In Final, open Mori's question with **Open chat**, then activate **Keep here** by keyboard. `K.answer` removes the question and repaints. The shared `needBlock` handler has no focus destination, and repaint cannot restore the removed button. The same handler is used in the agent drawer and profile. Keep focus in the chat or panel where the user answered, without moving it to another request. The current smoke check accepts missing focus because it only rules out focus on another answer button. `design/ux-pass-2026-11/_src/kit.js:574,583,589–595,644–647,654–665,677–679`; `design/ux-pass-2026-11/_src/smoke.mjs:624–632`.

### Suggestions

- **Change 9. Keep the unresolved-launch message specific to what launched.** D58 applies the launch rule to agent starts as well as terminals, but prescribes *Could not confirm this shell stopped* for any launch with unresolved cleanup. Keep that copy for shells and describe the agent session when an agent launch is unresolved. The roadmap already states the shared behavior without calling every launch a shell. `openspec/changes/document-kumiko-direction/design.md:675`; `openspec/roadmap.md:22,40`.
- **Use the same milestone for detail and sidebar selection.** [INFERENCE] `final.html#mode=planning&plan=mythspine&psec=milestone` shows M6 in the detail but highlights no milestone row. The detail falls back to the current milestone while the sidebar compares against the unchanged `pms` value. Use the resolved milestone for both. `design/ux-pass-2026-11/_src/kit.js:169–173,621–623,649,710`; `design/ux-pass-2026-11/_src/final.html:314–319`.

## Verdict

Fix keyboard focus after answering in a personal-agent chat. The round 69 findings are resolved, and host bookkeeping remains deferred to change 9.

VERDICT: REVISE  
CHANGES_APPLIED: n/a