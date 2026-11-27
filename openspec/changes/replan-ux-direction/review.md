# Review

## Metadata

- **Round:** 7
- **Prior round:** Round 6, REVISE.
- **Reviewer:** Independent static review (OMP / Codex).
- **Reviewed:** Proposal, design, tasks, `.openspec.yaml`, round 6 review, roadmap, strategy, `AGENTS.md`, direction decisions, cited ADRs, built terminal, workspace, agent and cleanup contracts, relevant host and desktop source, all nine mockup sources, and relevant generated HTML. No scripts or browser checks were run. This session had no file-write tool; the review is returned here for `openspec/changes/replan-ux-direction/review.md`.

## Findings

### Critical (blocking)

None. **Round 6 C4 is resolved at disconnect.** D58 lets the user open the saved layout rather than wait for an answer that cannot arrive. It preserves confirmed exits, marks unconfirmed shells unknown, and does not count an unanswered withdrawal as successful. The plan covers both disconnect orderings. M19 below concerns what happens when the next host reconciles those shells.

### Moderate

- **M16 is fixed in the title and status bars, but first-launch Planning still names the sample plan.** Planning shows “No plans yet” in the centre and “Kumiko plan · 0” in the Tasks quick link. `quickLinks()` gates the count, but still reads `PLANS[S.plan]` for the label (`design/ux-pass-2026-11/_src/final.html:216-230`; generated `final.html:1160-1174`). The whole-page smoke check excludes Blackgrid and Cycle 14, not the default plan label (`_src/smoke.mjs:407-417`).
- **M18. Sleep admission must account for delegated work, even when the root is Idle.** D58 and roadmap change 9 say a surface never sleeps while an agent works, but their admission check and race tests name only a running turn and pending permission. The built `agent-sessions` contract has separate cases for an idle root with a running child and an OMP root whose delegated work is uncertain (`openspec/specs/agent-sessions/spec.md:235-244`). The OMP driver tracks native work, active children and incomplete child evidence separately from its root turn (`packages/host/lib/src/agent/omp/omp_driver.dart:109-145`). A check of root status and pending permissions alone could admit sleep and close the shells while delegated work continues.
- **M19. The existing cleanup API cannot match a reconciliation result to a terminal pane.** D58 promises per-shell truth after reconnect. `TerminalService.open()` returns a terminal ID and channel IDs, while `CleanupUnit` identifies unresolved units by containment ID (`packages/host/lib/src/terminal/terminal_service.dart:247-309`; `packages/host_protocol/lib/src/messages.dart:566-619,1313-1338`). If two unconfirmed shells share one checkout and only one reconciles, a workspace-level result cannot say which pane may show *ended*. The proposed disconnect tests stop before that distinction matters. D58 also requires the disconnect reason in the row; neither roadmap occurrence says so explicitly (`openspec/roadmap.md:22,40`).
- **M20. The tab-switch test preserves a pixel offset, not always the reader's place.** Tool cards hold their expanded state only in the DOM. `K.paint()` replaces that DOM, renders every card collapsed again, and restores the old `scrollTop`. If a reader expands a tool card above the line they are reading, switching tabs and back can move that line even though the offset is unchanged (`design/ux-pass-2026-11/_src/kit.js:282,615-623`; `_src/kit.css:142-143`). The smoke test assigns `120` to a stub with no layout and checks that number after the switch (`_src/smoke.mjs:443-451`).

### Suggestions

- **Round 6 M13 and M17 are resolved.** The thin wake bar names **Start shell** at the terminal step, and the smoke check observes it before wake completes. D58 and the roadmap distinguish evidence-based refusals from a withdrawal that won. Selection waits for the host, and an admitted close waits for per-shell settlement before wake. The overview now says all-or-none admission, not guaranteed settlement.
- **Pre-ship 9 F3 and F5 are fixed in the final mockup.** Existing and newly opened worktree terminals agree with the final status bar. Escape dismisses the Start dialog before it can close Tasks. Direction A remains a historical comparison, but its status bar still reports the main folder next to worktree prompts. If F3 is meant to cover that comparison page too, `_src/a.html:143` can use `coPath(S.co)` as the final page does.

## Verdict

FULL and `skip_specs: true` remain appropriate. The owner's sleep decisions stand. The plan needs two clarifications to preserve them through admission and reconnect, and two mockup fixes before the first-launch and reading-place findings can close.

VERDICT: APPROVE_WITH_CHANGES

## Required Changes

1. In `_src/final.html`, give the first-launch Planning Tasks link a neutral label that does not name a sample plan. Add a smoke assertion for the rendered quick link before opting into sample data, then rebuild `final.html`.
2. In D58 and roadmap change 9, specify that the host's admission check includes known delegated work and treats OMP activity that the built contract cannot establish as quiescent as a reason to keep the surface awake. Add deterministic cases for an idle root with an active child and for uncertain OMP work. In each, the host refuses the entire request and no shell closes.
3. In D58 and roadmap change 9, require a reconnect-stable way to match each pending terminal pane to its containment outcome. Do not infer a shell's outcome from a checkout-wide status or from a missing terminal ID. Require a test in which two unconfirmed shells in one checkout reconcile differently and only the confirmed shell shows *ended*. Keep the disconnect reason explicit in change 9 and the M2 exit criterion.
4. In the streaming mockup, retain the reader's transcript position across a tab switch even with an expanded tool card above it. Verify the same visible transcript content before and after the switch in a browser, rather than relying only on the stub's numeric offset. Rebuild the pages that inline the changed kit.

CHANGES_APPLIED: no

## Rebuttals

None.