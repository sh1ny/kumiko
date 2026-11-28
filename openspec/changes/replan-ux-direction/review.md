# Review

## Metadata

- Round: 66
- Prior round: Round 65, REVISE
- Reviewed: `replan-ux-direction` on `feat/replan-ux-direction`, revision `0867562`. Static review. The 205 smoke checks and browser results were reported, not rerun.

## Findings

**Round 65 follow-up**

- **Resolved. A desktop-side launch failure no longer settles a sent launch.** D58, the M2 exit criterion and change 9 all require an explicit host outcome for the launch ID. A lost reply or closed connection does not settle it. An action still behind the gate at host loss returns disconnected without starting a session. `openspec/changes/document-kumiko-direction/design.md:675`; `openspec/roadmap.md:22,40`.
- **Deferred to change 9. Outcome retention, lost pre-spawn refusals and launches unanswered on a live connection.** D58 distinguishes *not created* from *confirmed gone* and keeps a sent launch without an explicit outcome *Unknown*, with the surface awake and no second launch offered. An explicit *not created* reply still settles the launch. Change 9 owns retention and reporting after reply loss, user confirmation or host restart, and handling a launch that never gets an answer. `openspec/changes/document-kumiko-direction/design.md:671,675–677`; `openspec/roadmap.md:40`.
- **Resolved. A held launch does not keep an otherwise idle view loaded.** An idle settlement still unloads the view. The held action runs after wake, or reports the applicable failure without starting a session. `openspec/changes/document-kumiko-direction/design.md:674–675,678`; `openspec/roadmap.md:22,40`.
- **Resolved. Needs you focus.** Final focuses its heading after an answer, including the last answer, and restores it when Mythspine finishes waking in the background. Direction C returns focus to its heading while requests remain and to the Agents link when the list empties. `design/ux-pass-2026-11/_src/final.html:358–362`; `design/ux-pass-2026-11/_src/kit.js:644–666,688`; `design/ux-pass-2026-11/_src/smoke.mjs:1548–1574`.
- **Resolved. Final's right-panel focus at both widths.** The smoke check asserts that reopening selects the panel's own Hide button ahead of the strip icon in Kumiko and Scratch. The recorded 1200 px browser walk covers both and confirms that reopening focuses the visible strip control. `design/ux-pass-2026-11/_src/final.html:74–88,379–390`; `design/ux-pass-2026-11/_src/smoke.mjs:1527–1536`; `openspec/changes/replan-ux-direction/tasks.md:10`.
- **Resolved. Final's crew cards are keyboard-operable.** They are native buttons, and the smoke check opens Mori's chat through his card. The browser walk records focus and activation. `design/ux-pass-2026-11/_src/final.html:361`; `design/ux-pass-2026-11/_src/smoke.mjs:1575–1580`; `openspec/changes/replan-ux-direction/tasks.md:10`.

### Critical (blocking)

None.

### Moderate

- **Change 9. The M2 exit criterion omits two explicit launch outcomes.** Its list names IDs, *not created* and *confirmed gone*. D58 also allows an explicit *ended* or *cleanup unresolved* result to settle the launch. In the latter case, cleanup still keeps the surface awake, but the launch no longer waits for an outcome. Refer the exit criterion to D58's outcome rule rather than restating a narrower list. `openspec/roadmap.md:22,40`; `openspec/changes/document-kumiko-direction/design.md:675`.
- **Final loses keyboard focus after Start shell.** [INFERENCE] On a woken Mythspine terminal, activating **Start shell** replaces the focused button with a prompt. `K.paint` tries to restore the old handler, which is gone, and `restartTerm` sets no replacement focus. Move focus to the restarted terminal or its selected tab and extend the existing restart check to cover focus. `design/ux-pass-2026-11/_src/kit.js:424–429,644–666,674`; `design/ux-pass-2026-11/_src/smoke.mjs:410–418`.

### Suggestions

- Qualify “Start in the current checkout” in the parked proposal as work requested in an existing chat. The execution spec already distinguishes that default from **Start** on a Tasks item. No change to the Git chooser or the M3 folder decision. `openspec/changes/document-kumiko-direction/proposal.md:36`; `openspec/changes/document-kumiko-direction/specs/execution-workspaces/spec.md:9–19`.

## Verdict

Align the M2 exit criterion with D58's explicit-outcome rule and preserve focus after Start shell. Leave host bookkeeping to change 9. The change 11 Git indicators and M3 folder Start decisions remain settled.

VERDICT: REVISE  
CHANGES_APPLIED: n/a