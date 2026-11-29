# Proposal

## Why

The owner chose a new UX direction for Kumiko on 26 and 27 November 2026: each project and git worktree gets its own surface, workspaces become projects, the window has a Projects / Agents / Planning switch, the look is the themable Lattice design, streaming gets fixed before more UI is built, and the read-only chat agent becomes personal agents that can act. The roadmap and the direction record still describe the old model. Changes 6 to 9 of M2 have no change folders yet, so this is the last point at which the plan can change before UI work is built the old way.

This change serves M2 (Daily-driver workbench, Windows) and the M3 plan after it. It rewrites the M2 change list and exit criteria and the Next and Later sections. It verifies no exit criterion itself: each one is checked by the change that builds it, and at the M2 close.

The Orca and Kumiko comparison of 27 November also found text that contradicts itself or the code: the strategy and D6 still say Codex uses ACP, D5 and the roadmap disagree on which workspace the right panel follows, D28 and D30 describe switching differently from the built `workbench-layout` spec, and D54 still describes a read-only role. This change fixes that text.

## What Changes

- Bring the owner's design pass into the repo (`design/ux-pass-2026-11/`, cherry-picked from branch `kumiko-ux-design-pass`, commits `33e6355` and `9367850`) so that the plan can link the mockups.
- Rewrite `openspec/roadmap.md`:
  - M2 keeps changes 1 to 5. After change 5 (`omp-rpc-qualification`, finishing separately and untouched here) come, in order: the streaming fix, the theme foundation, per-project surfaces, surface sleep, the mode switch with Agents mode's Needs you list, the Git panel and Sessions, Files and editor, quick-open with Open in and review to chat, and the Tasks view.
  - Personal agents (formerly change 9, `personal-read-only-agent`) move to M3, which becomes "Personal agents and planning" and adds Planning mode.
  - jj workspaces and a local transcript journal (only if adopted) go to Later.
  - Every UI change posts screenshots or a short clip to its Itsaplan issue before it is called ready.
  - The exit criteria are rewritten so that each one names how it is checked.
- Fix `openspec/strategy.md`: Codex runs through the native App Server (ADR 0015), the read-only chat role becomes personal agents, and "project" gets the new meaning.
- Amend the parked direction change `document-kumiko-direction`: add decisions D56 to D66 for the new direction, mark which parts of D5, D6, D8, D28, D30, D41 and D54 they supersede, and reword the direction `workbench-layout` requirements that contradict per-project surfaces.
- No Dart code, built spec (`openspec/specs/`) or ADR changes. The ADRs this direction needs (layout per surface, theme tokens) are written by the changes that build them.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

None. No built behaviour changes, so the change sets `skip_specs: true`. The amended requirements live in the parked change's product-intent specs, which are never synced into `openspec/specs/`.

## Impact

- Planning documents and runnable mockups, no product code: `openspec/roadmap.md`, `openspec/strategy.md`, `openspec/changes/document-kumiko-direction/design.md`, its proposal and ten of its spec files (`workbench-layout`, `discussion-authority`, `agent-tool-access`, `collaboration-deployment`, `source-control`, `execution-workspaces`, `global-navigation`, `agent-sessions`; `terminal-sessions`, where a shell at its prompt closes without a warning; and `work-planning`, where a task names the project it runs in), the UI evidence rule in `AGENTS.md`, and the new `design/ux-pass-2026-11/` folder, which holds the mockup pages, their sources and the smoke checks.
- Later changes: changes 6 to 14 of M2 are planned from the new roadmap entries. The `project-surfaces` change records the ADR that supersedes ADR 0011 decision 3 (one global tab list), and `theme-tokens` records the theming ADR.

## Decision Making

DECISION_MAKING: autonomous
Source: setting

### S1: A planning-only OpenSpec change on the `feat/` branch

- **Choice:** Record the replan as OpenSpec change `replan-ux-direction` with `skip_specs: true`, on the Orca-created branch `feat/replan-ux-direction`. The `specwright-branch` gate could not create the branch because it already existed, so the gate was checked by hand on 2026-11-27: the branch was at `origin/main` (`312f55a`) after a fenced `fetch-main`, the tree was clean, and no archived change had this name.
- **Rejected:** A `docs/` roadmap commit with no change folder, as for earlier small roadmap edits, because this replan also amends the direction record and needs a pre-ship review and an Itsaplan item for the owner's review.
- **Reversal cost:** low
- **Important:** no
- **Chosen by:** agent

### S2: Fix the stale text by amending the parked change, not by a new ADR

- **Choice:** Add new decisions D56 to D66 to the parked `document-kumiko-direction/design.md`, and add a superseded note to the status lines of D5, D6, D8, D28, D30, D41 and D54, as D54 did for D8. Fix the strategy text in place.
- **Rejected:** A new ADR now, because the facts in question are product decisions, not accepted ADRs, and the schema writes ADR files during the apply of the change that builds them. An ADR written now would fix a layout storage format before `project-surfaces` has designed it.
- **Reversal cost:** low
- **Important:** yes (binds future changes)
- **Chosen by:** agent

### S3: Personal agents move from M2 to M3

- **Choice:** M3 becomes "Personal agents and planning". The read-only agent exit criterion leaves M2.
- **Rejected:** Keeping personal agents as the last M2 change, because they are now several changes (agent records, the permissions matrix, triggers, the drawer) and M2 already grows to 14 changes.
- **Reversal cost:** low
- **Important:** yes (changes what users see)
- **Chosen by:** user (owner decision on Itsaplan item 106: "Yes, M3")
