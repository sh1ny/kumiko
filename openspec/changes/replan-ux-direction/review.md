# Review

## Metadata

- Round: 68
- Prior round: Round 67, REVISE
- Reviewed: `replan-ux-direction` on `feat/replan-ux-direction`, revision `b4561bf`. Static review. The 207 passing smoke checks and round 77 browser results were reported, not rerun.

## Findings

**Round 67 follow-up**

- **Resolved. D58 no longer offers Start shell for an unresolved late result.** Its *Host loss* paragraph now distinguishes a confirmed stop from *Could not confirm this shell stopped*, which offers no restart. The roadmap still disagrees, as noted below. `openspec/changes/document-kumiko-direction/design.md:676`.
- **Resolved. Jump to latest moves focus to the chat stream.** The handler focuses the stream without interrupting the smooth scroll. The smoke check covers focus and scroll, and the browser walk records the focus move. `design/ux-pass-2026-11/_src/kit.js:380–389`; `design/ux-pass-2026-11/_src/smoke.mjs:491–501`; `openspec/changes/replan-ux-direction/tasks.md:10`.
- **Resolved. The roadmap milestone cards are native buttons.** The browser walk records that all six can take focus and open their milestones. `design/ux-pass-2026-11/_src/kit.js:608`; `openspec/changes/replan-ux-direction/tasks.md:10`.
- **Deferred to change 9 by owner decision.** How the host retains and reports per-launch outcomes after a lost reply, an unanswered request, or a restart remains with `surface-sleep`. The visible rule stays in D58: a sent launch settles only on an explicit host outcome for its launch ID. `openspec/changes/document-kumiko-direction/design.md:671,675`; `openspec/roadmap.md:40`.

### Critical (blocking)

None.

### Moderate

- **Change 9. The roadmap still conflates an unreported shell with one whose cleanup was reported unresolved.** The change 9 entry says a unit not reported gone by its ID leaves its pane *Unknown*. D58 now says an explicit unresolved result instead shows *Could not confirm this shell stopped*. Keep *Unknown* for missing or aggregate-only reports, use the unresolved status for an explicit per-shell result, and offer **Start shell** only after a confirmed stop. `openspec/roadmap.md:22,40`; `openspec/changes/document-kumiko-direction/design.md:676`.
- **Change 9. The M2 exit criterion promises a session when it only releases a held action.** The criterion says the released action starts its session unless shell cleanup stayed unresolved. D58 explicitly separates running the action from starting a session, and the launch rule permits a host outcome of *not created*. Say that the action runs through the normal launch path once the gate opens, after waking if needed, without promising that a session starts. `openspec/roadmap.md:22`; `openspec/changes/document-kumiko-direction/design.md:675`.
- **Milestone navigation loses keyboard focus after activation.** [INFERENCE] Opening a milestone replaces the focused card, and the detail view has no matching focus target. The detail view's **Roadmap** button has the same problem on return. The smoke checks cover button markup and scroll restoration, not focus after either transition. Focus the milestone heading on open and the corresponding card on return, and check both in the browser. `design/ux-pass-2026-11/_src/kit.js:608,620–623,644–646,657–665`; `design/ux-pass-2026-11/_src/smoke.mjs:1343–1357`.

### Suggestions

None.

## Verdict

Fix the milestone keyboard hand-off. Align the roadmap's two outcome descriptions with D58 for change 9. Host bookkeeping remains deferred.

VERDICT: REVISE  
CHANGES_APPLIED: n/a