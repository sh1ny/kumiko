# Review

## Metadata

- **Round:** 9
- **Prior round:** Round 8, APPROVE_WITH_CHANGES
- **Reviewed:** `replan-ux-direction` at `884fc6e`. Static review of the proposal, design, tasks, roadmap, parked direction and specs, host cleanup contracts, and mockups. `openspec/changes/replan-ux-direction/tasks.md:10` records 62 smoke checks and an Orca browser walk. Neither was rerun.

## Findings

### Critical (blocking)

None.

### Moderate

- **F5 is resolved on initial render, but the plan still shows answered requests as pending.** Blackgrid now shows #212 and Mythspine shows its labeling question. Answer #212 in Agents, then open Blackgrid's overview: it still asks whether to close #212. `K.answer()` removes the live request, but `planNeeds()` reads static text. Derive the overview from the pending requests for the plan's repositories. Extend the smoke check to answer #212 and verify that Blackgrid clears it while Mythspine keeps its question. (`design/ux-pass-2026-11/_src/kit.js:89–92,124–125,146–156,598–599,655`; `design/ux-pass-2026-11/_src/smoke.mjs:504–509`)
- **Closing a newly started chat still leaves its worktree marked as working.** Start a Tasks item in a new worktree and close its only chat. `startIn()` sets `st.run` to `1` and marks the tab `Starting`; `closeTab()` clears the flag only for `Running` or `Streaming`. The row still shows *Agent working* and the header says *Awake: agent working*. Use the same definition of active work when starting and closing the chat. The new check covers only the existing `Running` sample. (`design/ux-pass-2026-11/_src/final.html:182–195,206–216`; `design/ux-pass-2026-11/_src/kit.js:646–651`; `design/ux-pass-2026-11/_src/smoke.mjs:543–547`)
- **The parked direction still gives conflicting implementation guidance.** Its proposal and Deferred Scope still prescribe a read-only personal agent, and its qualification table and component diagram still put Codex on ACP. D62 and the strategy state the current decisions. Mark the affected summaries as superseded or point them to D62 and ADR 0015; no scope decision is needed. (`openspec/changes/document-kumiko-direction/proposal.md:29,69`; `openspec/changes/document-kumiko-direction/design.md:718–725,762–785,822`; `openspec/strategy.md:44`)

### Suggestions

- **M19 resolved in the design.** The desktop gets the containment ID at terminal open and records the pane pairing before sending the sleep request. The new two-shell case drops the admission answer and requires an explicit result for each pane. For `surface-sleep`, exercise the real restart path: current startup cleanup deletes settled ledger rows and publishes aggregate state. A test that injects a per-unit result at the desktop would miss the host work required to deliver it. (`openspec/changes/document-kumiko-direction/design.md:674–677`; `openspec/roadmap.md:22,40`; `packages/host/lib/src/cleanup_service.dart:56–86`; `packages/host/lib/src/settler.dart:270–283`)
- **F2 and F4 resolved.** The project menu and wake bar read the project pin. The smoke check pins from a worktree and unpins from the menu. The right strip now restores focus by `data-fk`, and the check changes the focused icon's action before asserting focus. (`design/ux-pass-2026-11/_src/final.html:260–264,304–306,358`; `design/ux-pass-2026-11/_src/kit.js:628–643`; `design/ux-pass-2026-11/_src/smoke.mjs:530–542`)
- **M16, M18, M20 and parked-layout F1 remain resolved.** M16 now requires the Tasks container and its empty-state text. M18 retains both delegated-work refusal cases. M20 retains the tool-card state and restores the scroll offset after rendering. The migrated subfolder still keeps its own panes and targets while sharing Git state with its containing checkout. The navigation scenario also now says *built quick links*. (`design/ux-pass-2026-11/_src/smoke.mjs:479–486,514–520`; `design/ux-pass-2026-11/_src/kit.js:281–291,635–639`; `openspec/changes/document-kumiko-direction/design.md:674–677`; `openspec/changes/document-kumiko-direction/specs/workbench-layout/spec.md:12–14,442–452`)
- **Direction A suggestion not applied; non-blocking.** Its status bar still shows the main project path. The index labels A as a historical comparison; the final mockup uses the selected checkout's path. (`design/ux-pass-2026-11/_src/a.html:143`; `design/ux-pass-2026-11/_src/index.html:132`; `design/ux-pass-2026-11/_src/final.html:373`)
- **Scratch Tasks remains an owner decision if it is to ship.** The mockup opens All projects from Scratch without a scope toggle. D57 says Scratch has no Tasks; the parked spec says it has no *project* task list. Do not make global Tasks access from Scratch an M2 requirement without the owner's decision. (`openspec/changes/document-kumiko-direction/design.md:665,687`; `openspec/changes/document-kumiko-direction/specs/workbench-layout/spec.md:476–478`; `design/ux-pass-2026-11/_src/smoke.mjs:510–513`)

## Verdict

FULL and `skip_specs: true` remain appropriate. Fix the stale request and worktree indicators in the final mockup, and mark the superseded direction summaries. Keep the owner-approved scope.

VERDICT: APPROVE_WITH_CHANGES  
CHANGES_APPLIED: no