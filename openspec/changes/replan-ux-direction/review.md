# Review

## Metadata

- Round: 87
- Prior round: Round 86, REVISE
- Reviewed: `replan-ux-direction` on `feat/replan-ux-direction`, revision `71cd2bf`. Static review. The reported 229 smoke checks and browser checks were not rerun.

## Findings

**Round 86 follow-up**

- **Resolved. Projects links no longer change the first Agents landing.** `K.init()` applies Agents and Planning fields only in the matching mode. The title-bar switch from `#co=kumiko&agentTab=perms` therefore opens Needs you, while the explicit Agents Permissions link still opens the matrix. `design/ux-pass-2026-11/_src/kit.js:720-723`; `design/ux-pass-2026-11/_src/final.html:145-156,397-400`; `design/ux-pass-2026-11/_src/smoke.mjs:409-422`.
- **Resolved for the reported transcript switch.** A link to Kumiko main cannot queue a scroll for the streaming worktree. The callback requires a transcript at launch and checks the mode, checkout and active tab again before scrolling. The published Jump to latest link still has a check that requires the actual scroll and paused following. A separate drawer case remains below. `design/ux-pass-2026-11/_src/kit.js:724`; `design/ux-pass-2026-11/_src/smoke.mjs:418-434`.
- **Resolved. The fragment diagram now distinguishes options from destinations.** It sends links without a destination to empty Scratch and marks Agents and Planning fields without their mode as ignored. The smoke check still distinguishes options-only links from a link that opens Tasks with filters. `openspec/changes/replan-ux-direction/design.md:198-208`; `design/ux-pass-2026-11/_src/smoke.mjs:409-416`.
- **Resolved. The parked layout privacy requirement names the current views.** It covers checkout, folder-row and Scratch restoration state without weakening the local-only rule. `openspec/changes/document-kumiko-direction/specs/workbench-layout/spec.md:566-575`.
- **Still resolved.** The Tasks wake check preserves the query draft and focus without applying the filter before Enter. The roadmap and parked spec still agree on first launch and reuse of an already-open main checkout. `design/ux-pass-2026-11/_src/smoke.mjs:379-389`; `openspec/roadmap.md:39`; `openspec/changes/document-kumiko-direction/specs/workbench-layout/spec.md:501-507,539-548`.
- **Deferred to change 9 by owner decision.** D58 and the roadmap agree that a launch without an explicit host outcome for its ID leaves the pane *Unknown*, keeps the view awake and offers no second launch. Change 9 owns how the host keeps and reports those outcomes. No contradiction found. `openspec/changes/document-kumiko-direction/design.md:670,675`; `openspec/roadmap.md:22,40`.

### Critical (blocking)

None.

### Moderate

- **The scroll option can still change a chat behind the agent drawer.** [INFERENCE] Open `final.html#co=kumiko-stream&peek=mori&scroll=1`. Mori's drawer covers the checkout and makes it inert, but the streaming transcript remains in the DOM. `K.init()` finds it and pauses following behind the drawer. The same thing happens if the drawer opens before the callback runs: the mode, checkout and tab have not changed. Require the linked transcript to be visible and interactive both when scheduling and when applying the scroll. `design/ux-pass-2026-11/_src/kit.js:724`; `design/ux-pass-2026-11/_src/final.html:339-345,403-410`.
- **Search titles silently drops words containing a colon.** [INFERENCE] In Kumiko's closed Issues, search for `keys:` and press Enter. The search ignores the only word, so unrelated rows stay visible alongside `Composer keys: Enter sends`. Now that qualifiers are read-only and separate, match typed words against titles literally. `design/ux-pass-2026-11/_src/kit.js:128,548,565`.

### Suggestions

- **Make the folder-row exception explicit in the migration summary.** D56 says every existing workspace becomes a checkout, then explains that a saved subfolder of the same checkout becomes a folder row. Say that migration preserves each workspace as a checkout or folder row, with its own pane bindings. The parked scenarios already distinguish the two. `openspec/changes/document-kumiko-direction/design.md:649-651`; `openspec/changes/document-kumiko-direction/specs/workbench-layout/spec.md:489-492`.

## Verdict

Fix the drawer scroll and literal title search in the mockups. Neither fix needs a product decision or a change to D58.

VERDICT: REVISE  
CHANGES_APPLIED: n/a