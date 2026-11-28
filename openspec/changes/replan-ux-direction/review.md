# Review

## Metadata

- Round: 82
- Prior round: Round 81, REVISE
- Reviewed: `replan-ux-direction` on `feat/replan-ux-direction`, revision `fb6f119`. Static review. The reported 221 smoke checks and browser checks were not rerun.

## Findings

**Round 81 follow-up**

- **Resolved: linked-worktree classification.** When the repository has not been opened, migration and Open folder add the main checkout and linked worktree as separate rows with empty surfaces. The subfolder keeps its own surface and session targets under the worktree. Opening the worktree root later selects the existing row. The case where the main checkout is already open is a separate finding below. `openspec/changes/document-kumiko-direction/design.md:651`; `openspec/changes/document-kumiko-direction/specs/workbench-layout/spec.md:498–501`; `openspec/roadmap.md:39`.
- **Resolved: Direction A's project menu keyboard access.** The triggers are named and visible on keyboard focus. Opening the menu focuses its first enabled item, leaving it by Tab or clicking elsewhere closes it, and Escape returns focus to the trigger. The smoke suite now includes Direction A. `design/ux-pass-2026-11/_src/a.html:42,82–84,93–104`; `design/ux-pass-2026-11/_src/kit.js:728–730`; `design/ux-pass-2026-11/_src/smoke.mjs:899–908`.
- **Resolved: folder-row Git scope and terminal profiles.** D56 and the direction specs limit the containing-checkout rule to Kumiko's Changes panel and Git tools. A terminal profile can change where a shell starts without changing where a coding chat starts. `openspec/changes/document-kumiko-direction/design.md:654`; `openspec/changes/document-kumiko-direction/specs/execution-workspaces/spec.md:16–18`; `openspec/changes/document-kumiko-direction/specs/workbench-layout/spec.md:455–464`.
- **Deferred to change 9 by owner decision: launch bookkeeping.** D58 and the roadmap agree on the launch rule: without an explicit host outcome for the launch ID, the pane stays *Unknown*, the surface stays awake, and no second launch is offered. Change 9 owns how the host retains and reports that outcome. `openspec/changes/document-kumiko-direction/design.md:667,675`; `openspec/roadmap.md:40`.

### Critical (blocking)

None.

### Moderate

- **The linked-worktree rule does not say to reuse an already-open main checkout.** D56 says the main checkout "comes in too" when the containing worktree has never been opened. The scenario only covers a repository that has never been opened. If the main checkout already has tabs and the user first opens a subfolder of an unopened worktree, the plan needs to say that Kumiko reuses the main row and leaves its surface untouched. Add that case for migration and Open folder. Only newly added parent rows should start empty. `openspec/changes/document-kumiko-direction/design.md:650–651`; `openspec/changes/document-kumiko-direction/specs/workbench-layout/spec.md:498–501`; `openspec/roadmap.md:39`.
- **Project menus can extend below the window in Direction A and Final.** Both pages place the menu's top at the trigger's top, with no check for the menu's height or the space below it. A trigger near the bottom of the scrollable project list can put actions such as **Open plan** past the edge of the window, where the page provides no scrollbar. Keep the popup inside the viewport and check the lowest visible trigger in a short browser window. `design/ux-pass-2026-11/_src/a.html:25,93–98`; `design/ux-pass-2026-11/_src/final.html:25,283–289`; `design/ux-pass-2026-11/_src/kit.css:44,253–256`.

### Suggestions

- **Name the folder-row target for Open in.** Change 13 specifies the saved subfolder for file search, but leaves directory-level **Open in** to the older "active workspace" wording. Say whether it hands the external application the saved subfolder or the containing checkout root. The selected-file case already has an explicit target. `openspec/roadmap.md:26,44`; `openspec/changes/document-kumiko-direction/design.md:232,654`; `openspec/changes/document-kumiko-direction/specs/workspace-editing/spec.md:53–58`.

## Verdict

Specify reuse of an existing main checkout when opening a linked worktree's subfolder first, and keep both mockup project menus inside the window.

VERDICT: REVISE  
CHANGES_APPLIED: n/a