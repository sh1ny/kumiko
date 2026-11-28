# Review

## Metadata

- Round: 88
- Prior round: Round 87, REVISE
- Reviewed: `replan-ux-direction` on `feat/replan-ux-direction`, revision `c6646c0`. Static review. The reported 231 smoke checks and browser checks were not rerun.

## Findings

**Round 87 follow-up**

- **Resolved. Projects links no longer change the first Agents landing.** Agents and Planning fields apply only in their own mode. The Projects link leaves the first Agents landing on Needs you; the explicit Agents Permissions link still opens the matrix. `design/ux-pass-2026-11/_src/kit.js:720-723`; `design/ux-pass-2026-11/_src/final.html:145-156`; `design/ux-pass-2026-11/_src/smoke.mjs:409-422`.
- **Resolved. The scroll option stays with the linked transcript and leaves a covered transcript alone.** The code checks for the transcript, an open drawer and inert ancestors both before scheduling and before scrolling. It also rechecks the mode, checkout and active tab before scrolling. The smoke checks cover the switch from Kumiko main, the drawer open at launch and the published Jump to latest link. `design/ux-pass-2026-11/_src/kit.js:724`; `design/ux-pass-2026-11/_src/final.html:403-409`; `design/ux-pass-2026-11/_src/smoke.mjs:418-422,444-451`.
- **Resolved. The fragment diagram distinguishes options from destinations.** It sends options-only links to empty Scratch and marks Agents and Planning fields without their mode as ignored. `openspec/changes/replan-ux-direction/design.md:198-208`; `design/ux-pass-2026-11/_src/smoke.mjs:409-416`.
- **Resolved. Layout privacy covers the current views.** Checkout, folder-row and Scratch restoration state stay on the user's PC and are not exposed through the team server. `openspec/changes/document-kumiko-direction/specs/workbench-layout/spec.md:566-575`.
- **Still resolved. Tasks drafts survive a background wake, and the first-launch and checkout-reuse rules agree.** The smoke check requires the draft and focus to survive without applying the search before Enter. The roadmap and parked spec still agree on empty Scratch at first launch and reuse of an already-open main checkout. `design/ux-pass-2026-11/_src/smoke.mjs:379-389`; `openspec/roadmap.md:39`; `openspec/changes/document-kumiko-direction/specs/workbench-layout/spec.md:503-509,539-548`.
- **Resolved. Search titles matches colons literally.** `keys:` is matched against the title like any other word. The closed-issues check requires `Composer keys: Enter sends` to be the only result. `design/ux-pass-2026-11/_src/kit.js:128,548,565`; `design/ux-pass-2026-11/_src/smoke.mjs:435-439`.
- **Resolved in the D56 migration summary.** The corrected sentence says each workspace becomes a checkout or, when its saved subfolder resolves to a containing checkout, a folder row. Other migration wording still needs the same distinction, as noted below. `openspec/changes/document-kumiko-direction/design.md:649-650`; `openspec/changes/document-kumiko-direction/specs/workbench-layout/spec.md:488-491`.
- **Deferred to change 9 by owner decision.** D58 and the roadmap agree that without an explicit host outcome for its launch ID, the pane stays *Unknown*, the surface stays awake and no second launch is offered. Change 9 owns how the host keeps and reports those outcomes. No contradiction found in the launch rule. `openspec/changes/document-kumiko-direction/design.md:670,675`; `openspec/roadmap.md:22,40`.

### Critical (blocking)

None.

### Moderate

- **The remaining migration wording calls a folder row a checkout record.** D56's *Saved subfolders* paragraph says migration keeps the root and subfolder as their own checkout records. The M2 exit criterion and change 8 also say every saved workspace migrates to a checkout. That conflicts with the corrected summary and the parked scenario, which give the subfolder its own surface and bindings without making it a second checkout. Use “checkout or folder row” in all three places and keep storage details with change 8. `openspec/changes/document-kumiko-direction/design.md:649-651`; `openspec/roadmap.md:21,39`; `openspec/changes/document-kumiko-direction/specs/workbench-layout/spec.md:488-491`.
- **Final shows an unrelated checkout path in Agents and Planning.** [INFERENCE] Open `final.html#mode=agents&agent=mori` or `final.html#mode=planning&plan=blackgrid`. The title bar identifies Mori or Blackgrid, but the footer always reads the Projects checkout, which defaults to Kumiko's streaming worktree. In Agents this implies a checkout for a chat that has none; in Planning it puts a different project's path under the selected plan. Show the checkout path only in Projects. `design/ux-pass-2026-11/_src/kit.js:649`; `design/ux-pass-2026-11/_src/final.html:400-410`; `openspec/changes/document-kumiko-direction/specs/execution-workspaces/spec.md:20-22`.

### Suggestions

- **Return focus from Direction A's Tasks close button as well as Escape.** [INFERENCE] The close button only repaints the surface. Its focused control disappears, so keyboard focus does not return to the Tasks link as it does on Escape. Use the same focus-return path for both. `design/ux-pass-2026-11/_src/a.html:72,133`; `design/ux-pass-2026-11/_src/kit.js:655-666,731`.
- **Cover a drawer opened after the scroll is scheduled.** The new smoke check covers a drawer already open at launch. Open the drawer before flushing the scheduled callback to cover the second guard independently. `design/ux-pass-2026-11/_src/kit.js:724`; `design/ux-pass-2026-11/_src/smoke.mjs:444-451`.

## Verdict

Align the migration wording and remove the unrelated checkout path from Final's Agents and Planning views. Neither fix reopens the change 11 Git indicators, M3 folder Start, or change 9 launch bookkeeping.

VERDICT: REVISE  
CHANGES_APPLIED: n/a