# Review

## Metadata

- Round: 67
- Prior round: Round 66, REVISE
- Reviewed: `replan-ux-direction` on `feat/replan-ux-direction`, revision `59c7839`. Static review. The 205 passing smoke checks and browser results were reported, not rerun.

## Findings

**Round 66 follow-up**

- **Resolved. The M2 exit criterion now follows D58’s launch rule.** A launch settles on an explicit host outcome for its launch ID: its unit’s result, *not created*, or *confirmed gone*. A unit result of *cleanup unresolved* settles the launch but keeps the surface awake. `openspec/roadmap.md:22,40`; `openspec/changes/document-kumiko-direction/design.md:675`.
- **Resolved. Start shell preserves keyboard focus.** `restartTerm` focuses the restarted terminal’s tab after repaint. The smoke check asserts this for both Mythspine terminals, and the recorded browser walk confirms the focus move. `design/ux-pass-2026-11/_src/kit.js:674`; `design/ux-pass-2026-11/_src/smoke.mjs:410–418`; `openspec/changes/replan-ux-direction/tasks.md:10`.
- **Resolved. The parked proposal distinguishes the two ways to start work.** Work requested in an existing chat defaults to that chat’s checkout. **Start** on a Tasks item follows the execution-workspaces spec’s checkout rule. `openspec/changes/document-kumiko-direction/proposal.md:36`; `openspec/changes/document-kumiko-direction/specs/execution-workspaces/spec.md:9–19`.
- **Still deferred to change 9 by owner decision.** Retaining and reporting launch outcomes after reply loss or host restart, including pre-spawn refusals, and handling launches that never receive an answer remain with `surface-sleep`. A desktop-side failure still does not settle a sent launch. `openspec/changes/document-kumiko-direction/design.md:671,675`; `openspec/roadmap.md:40`.

### Critical (blocking)

None.

### Moderate

- **Change 9. D58’s host-loss paragraph promises Ended for a result that may be unresolved.** It first says a pane becomes ended only once the host reports its own unit gone. It then says that when the host reports a previously missing result, the pane shows as ended and offers **Start shell**. D58 also allows the host to report *cleanup unresolved*, which must not make the pane look ended. Qualify the second sentence so that only a result confirming stop or removal exposes **Start shell**. No change to reconciliation mechanics is needed in this review. `openspec/changes/document-kumiko-direction/design.md:674–678`; `openspec/roadmap.md:22`.
- **Jump to latest drops keyboard focus.** [INFERENCE] `streamJump()` starts the scroll and immediately hides the button through `display:none`, without moving focus to the transcript or another visible control. The existing checks cover the scroll and follow state, not focus. Move focus to the transcript without interrupting the scroll, and check the keyboard path. `design/ux-pass-2026-11/_src/kit.js:380,388–389`; `design/ux-pass-2026-11/_src/kit.css:153–154`; `design/ux-pass-2026-11/_src/smoke.mjs:491–499`.

### Suggestions

- Use native buttons for the Planning roadmap’s milestone cards. The sidebar already offers keyboard access to the same milestone details, but the cards themselves are click-only. `design/ux-pass-2026-11/_src/kit.js:608`; `design/ux-pass-2026-11/_src/final.html:314–319`.

## Verdict

Clarify which late host result permits **Start shell**, and preserve keyboard focus after **Jump to latest**. Leave host bookkeeping to change 9. The change 11 Git indicators and M3 folder Start decisions remain settled.

VERDICT: REVISE  
CHANGES_APPLIED: n/a