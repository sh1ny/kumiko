# ADR 0021: One surface per workspace

- **Status:** accepted
- **Date:** 2026-12-18
- **Source:** change `project-surfaces` design D1 to D6 (owner decision D57; build approved on Itsaplan item 507); supersedes ADR 0011 decision 3; amends ADR 0009 decisions 1 and 6

## Context

Until this change the workbench kept one layout for every workspace: one strip of tabs, stored in the `personal` row of `working_set` as one format 2 document. Selecting a workspace focused its most recent pane and left the tabs of other workspaces on screen. The owner decided (D57) that each workspace shows only its own tabs, and that views bound to no workspace live in Scratch.

A pane already stores the workspace it is bound to, and terminals and chats are keyed by pane id. The work is to store and load one layout per workspace without moving a pane or losing a conversation.

## Decision

1. **One surface per workspace, plus Scratch.** A surface is one workspace's tabs, splits, active tab and focus history. Scratch is the surface for panes bound to no workspace. Every stored layout belongs to exactly one surface, and a pane lives in the surface of the workspace it is bound to. Grouping workspaces into projects never moves a pane.
2. **Storage.** Store version 8 adds two tables:
   - `surface(id, layout, unreadable, updated_at)`: one row per surface that has a tab. `id` is the workspace id, or `scratch`. `unreadable` holds why a layout was rejected, or null.
   - `workbench_state`: a single row with the sidebar selection, the sidebar state, the upgrade notice and one revision for the whole workbench.
3. **Layout format 3.** Each `surface.layout` is `{format: 3, tabs, activeTab, recent}`. Tabs, splits and panes keep the format 2 shapes and rules. The sidebar moves to `workbench_state`. Tab, split and pane ids are unique across all surfaces.
4. **One revision, complete snapshots.** `workbench/save` carries the window state and every readable surface that has a tab, under one revision, and the host stores it in one transaction. A save of only some surfaces would delete the rest, so every save is complete.
5. **Limits over the whole workbench.** The 128-pane limit and the 16-panes-per-tab limit apply to all surfaces together. The encoded snapshot may take 384 KiB. The host refuses a save whose pane sits in another workspace's surface, whose workspace is unknown, or whose id appears twice.
6. **Unreadable layouts are kept.** Loading reads Scratch first, then the workspaces in list order. A layout that does not decode, holds a pane of another workspace, repeats an id already read or passes a limit with those already read is marked unreadable in its row. A marked row is never read again. A save that omits a surface deletes its row unless the row is marked. A save that holds a tab of that surface replaces it, and removing the workspace deletes it.
7. **A load answer never passes the control message.** When the workspace list and the stored surfaces together would pass the 1 MiB control message, the host holds back stored surfaces, last in load order first, until the answer fits. A held-back surface is marked unreadable with the reason that it is too large to load. No path is shortened and no workspace or session record is removed.
8. **The upgrade converts from the store only.** The version 8 step reads the format 2 layout and the saved workspace ids, never a folder or Git, and moves each pane to its workspace's surface, splitting tabs that mix workspaces. It checks before commit that every pane it kept is in exactly one surface. It leaves the `working_set` row unchanged, and later builds neither read nor write it.
9. **Amendments.**
   - ADR 0011 decision 3 (layout format 2) is superseded by decisions 2 and 3 here. ADR 0011's other decisions stay in force within each surface.
   - ADR 0009 decision 1: "one document per working set" becomes one document per surface, with the window state beside them under one revision. The rest of the decision stands: a desktop-authored snapshot that the host validates and stores.
   - ADR 0009 decision 6: an invalid stored layout is no longer replaced by an unrelated save. It is kept, as decision 6 here says, and reported on every start until its surface is saved or its workspace removed.

## Rejected alternatives

- **One format 3 document that holds every surface.** One damaged part would make every folder's tabs unreadable.
- **A revision per surface.** The pane limit across surfaces and a workspace removal would need several revisions to agree.
- **Saving only the surfaces that changed.** The desktop would have to track what each unanswered or failed save held.
- **Replacing an invalid layout on the next save,** as ADR 0009 decision 6 had it. Any click in another folder would erase it.
- **Limits per surface.** 65 surfaces could pass the 1 MiB control message and mount thousands of views.
- **Refusing a folder at open, or the upgrade, by encoded list size.** Neither covers a workspace list inherited from version 7, and refusing the upgrade would leave the user needing the previous build to get back in.
- **Converting at desktop load, or checking folders during the upgrade.** An interrupted conversion would leave a store that is neither old nor new, and a missing drive would change where tabs go.

## Consequences

- Switching folders shows each folder's tabs as they were left. Terminals and chats of hidden surfaces keep running, because the desktop keeps every surface's panes mounted.
- The store holds up to 65 layouts instead of one, bounded by the workspace cap and the shared pane and size limits.
- The pre-upgrade layout stays in `working_set` as the only way back if a conversion fault shows up later. It costs at most 256 KiB.
- The protocol moves to version 2: `workbench/load` and `workbench/save` change shape.
- An unreadable surface is reported on every start until it is replaced or its workspace is removed.

## Reversal cost

High: the tables, format 3 and the conversion are stored data on every user's profile. Reversing needs another store version that merges the surfaces back into one document.
