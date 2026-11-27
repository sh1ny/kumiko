# Review

## Metadata

- **Round:** 3
- **Prior round:** Round 2, REVISE.
- **Reviewer:** Independent static review (OMP / Codex)
- **Reviewed:** Proposal, design, tasks, `.openspec.yaml`, prior review, roadmap, strategy, `AGENTS.md`, direction D56–D66 and the seven amended status lines, parked `workbench-layout` and `discussion-authority`, all nine mockup source files, relevant generated HTML, cited current-tree source ranges, built specs, and applicable ADRs. Historical `main:` references were not independently verified. No scripts were run.

## Findings

### Critical (blocking)

**C1. Sleep rechecks after saving, but the check still does not guard termination.** D58 and `openspec/roadmap.md:22,40,43` now require the post-save recheck, deterministic tests for invalidation during a save, and editor coverage in change 12. Those fix the original save-window gap. They still permit a separate check followed by unconditional `terminal/close`. `TerminalService.activity` takes a snapshot; `TerminalService.close` does not validate that snapshot before beginning termination (`packages/host/lib/src/terminal/terminal_service.dart:374–409,689–704`). A shell can leave its prompt after the final check but before the host handles close. ADR 0014 decision 7 accepts that race for user-requested close, not unattended sleep. Require the sleep design to define where eligibility becomes final, make host termination conditional on current evidence at that point, and keep the surface awake when that guarantee is unavailable. Add a deterministic test that invalidates prompt evidence **after** the last check but **before** close admission and proves nothing stopped or unloaded.

### Moderate

**M3. Inherited keys are rejected, but ignored-only fragments still change first launch.** The shared initializer now checks own keys for fields, plans, and checkouts, and the scroll callback checks that its pane exists. `smoke.mjs:284–294` covers those paths. However, `final.html:356–359` skips empty Scratch for any nonempty hash, even one containing only an unknown field. That contradicts the design’s promise that rejected fields behave as if absent. Also, `kit.js:652` treats any nonempty `scroll` value as a request. Base first-launch selection on accepted navigation fields, validate the scroll flag, and compare a rejected-only link with a bare launch.

**M6. The main handoff is aligned, but two stale claims remain.** D5, the strategy, D56, and the roadmap now include non-repository projects; D10 and task 3.2 agree on the parked-spec edits; the Context labels old claims as baseline observations. But direction D7 still tells implementers to qualify *Codex ACP* recovery (`document-kumiko-direction/design.md:108`), without the supersession note added to D6. The mockup index also says Scratch is undecided (`_src/index.html:243`), directly contradicting its decision at line 126. Mark the D7 clause superseded by ADR 0015 and correct the index introduction without rewriting its historical questions.

**M7. Sleep does not say what happens to an idle live chat.** D58 names shells as processes that end but promises chat history on wake. D60 promises hidden chats catch up; D65 rules out a Kumiko transcript journal; the built `agent-sessions` spec requires explicit Continue after shutdown and permits history or resume to be unavailable (lines 246, 266, 294). Specify whether sleep retains the live session and its bounded in-memory transcript while unloading views. If it retires the session instead, define when that is safe and what wake shows when history cannot be restored. Test an idle, non-resumable conversation.

**M8. Background wake can erase input in the current view.** The final mockup keeps waking behind Tasks, but completion calls `finishWake`, whose off-surface branch still calls `paint` (`_src/final.html:151–160`, `_src/kit.js:626`). `paint` replaces the app DOM and restores only tagged textareas; the Tasks query input is recreated from its defaults (`kit.js:526,607–612`). Typing a query while another checkout finishes waking loses the query and focus. The current smoke check verifies only that Tasks remains selected. Preserve the active input through completion and verify this path in a browser.

**M9. Returning to Agents discards its selection.** D59 and roadmap change 10 say each mode remembers its own selection. The final mockup resets `agent` on every switch into Agents (`_src/final.html:137–141`). Entering Needs you for the first visit or through the bell is distinct from returning to a previously selected agent chat. Preserve that chat on return and test both paths.

### Suggestions

- **Round 2 findings resolved:** M1 separates transcript enqueue from priority-control delivery and carries the zero-credit regression. M2 makes the final inbox and chat offer the same two OMP choices and carries exact request identity and withdrawal into change 10. M4 gives final Planning Tasks both exits, returning to the plan overview. M5 preserves unavailable checkout records, panes, and original targets, and calls for transactional conversion and an automated mixed-tab migration case.
- **Both prior suggestions addressed:** The test map identifies the stub DOM and its limits, and the plan-cycle check now uses rendered controls. The roadmap names automated evidence for checkout restoration, cross-project Needs you routing, and radius and spacing tokens. One remaining test issue: `smoke.mjs:160–170` requires distinct IDs from `Date.now()` in a synchronous flow. Use deterministic unique tab IDs so draft isolation does not depend on crossing a clock tick.

## Verdict

FULL triage and `skip_specs: true` are appropriate. The unattended termination boundary remains blocking. This is the second consecutive revision verdict; escalate the remaining design decision to the owner before another gate decision.

VERDICT: REVISE

## Required Changes

Not applicable for this verdict. See the findings above.

CHANGES_APPLIED: n/a

## Rebuttals

None.