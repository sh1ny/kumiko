# Review

## Metadata

- **Round:** 6
- **Prior round:** Round 5, REVISE.
- **Reviewer:** Independent static review (OMP / Codex).
- **Reviewed:** Proposal, design, tasks, `.openspec.yaml`, round 5 review, roadmap, strategy, `AGENTS.md`, direction decisions and revised parked specs, six cited ADRs, built terminal, workspace and agent contracts, terminal host and desktop source, all nine mockup sources, and relevant generated HTML. No scripts or browser checks were run. The PR #51 diff check is recorded in task 1.1 and was not independently repeated.

## Findings

### Critical (blocking)

**C4. Losing the host can leave sleep waiting for a result that will never arrive.** Round 5 C3 is resolved for a connected host: D58 and roadmap change 9 now distinguish all-or-none admission from per-shell settlement, keep the row at *Going to sleep* during close, and show unresolved cleanup without calling the shell ended. But D58 opens a selected surface only after the host answers, and gives no transition when the connection drops before the admission answer or during settlement. `TerminalService._runClose` sends no further outcome after disposal, and the desktop's existing `_dropLinks` path marks unconfirmed links `ended` on connection loss (`packages/host/lib/src/terminal/terminal_service.dart:756-794,852-863`; `packages/desktop/lib/src/terminal/terminal_controller.dart:192-218`). Waiting for the old host can leave the checkout inaccessible; taking the existing `ended` state as confirmation would repeat C3.

Define host loss as a separate outcome in D58 and change 9. Clear the indefinite wait and let the user inspect the saved layout with a visible host-loss reason. Keep confirmed shell outcomes, leave unconfirmed ones unknown pending the existing cleanup reconciliation, and do not infer that an unanswered withdrawal succeeded. Add deterministic cases for loss before the admission answer and loss after one of two shells settles. This does not change the owner's admission or withdrawal decisions.

### Moderate

- **M13 remains open in the final wake bar.** The ended panes, wake toast and overview now name **Start shell**, as do D58 and roadmap change 9. The thin bar still says “terminals (they start fresh shells)” while waking (`design/ux-pass-2026-11/_src/final.html:300`, generated `final.html:1243`). The test at `_src/smoke.mjs:379-387` checks the action after wake, and its wording regex misses the bar. At the terminal step, show that the shells are ended and require **Start shell**. Check that step before advancing to the completed wake.
- **M16's cycle board path is fixed, but F5's first-launch gate still misses the frame.** The sidebars and centre hide sample records. The title bar still names the default sample plan in Planning, and the status bar still shows “3 agents working” and “mythspine asleep” before the user opts in (`design/ux-pass-2026-11/_src/final.html:361-367`). The test at `_src/smoke.mjs:404-412` excludes Blackgrid and Cycle 14, so it misses the default Kumiko plan and the status claims. Apply the same gate to the frame and check it in every mode.
- **M17. The refusal tooltip does not distinguish a withdrawal from a terminal veto.** D58 says a withdrawal received before admission makes the host refuse the request, then says a refused request names the terminal that kept the surface awake. Roadmap change 9 and its exit criterion repeat the blanket tooltip rule (`openspec/changes/document-kumiko-direction/design.md:674-676`; `openspec/roadmap.md:22,40`). A successful withdrawal has no such terminal. Limit the terminal tooltip to refusals based on terminal evidence. State in change 9 that selection waits for the host: a successful withdrawal opens the original surface; admission waits for every shell outcome before wake. The overview's Decisions list should also say all-or-none **admission**, not promise that every admitted close is confirmed (`design/ux-pass-2026-11/_src/index.html:118`).

### Suggestions

- **M14 and M15 are resolved.** A Projects Tasks link to a sleeping checkout retains Tasks through wake completion. The sample names M3 “Personal agents and planning” and no longer lists personal agents among M2's changes or exit criteria. Both paths have smoke coverage.
- **F4 and F6 address the reported regressions.** The Files assertions no longer read the centre or tab strip, and the scroll test replaces the scroll element and checks that an unpinned offset is restored on repaint. The `panel()` helper still returns the document suffix starting at `.rp`, including any later drawer and status bar. Bound it to the panel if future assertions can match text on those surfaces.
- D56 retains saved subfolders as their own folder rows and preserves immutable targets. D60 retains ADR 0012's control/data split and ADR 0018's limit on unread OMP approvals. D65 still rules out a Kumiko transcript store, and D7's recovery note identifies the native Codex App Server rather than ACP.

## Verdict

FULL and `skip_specs: true` remain appropriate. Keep the owner's sleep decisions. Define how the desktop leaves *Going to sleep* when the host cannot answer, without treating disconnection as proof that a shell stopped.

VERDICT: REVISE

## Required Changes

Not applicable for this verdict. See the findings above.

CHANGES_APPLIED: n/a

## Rebuttals

None.