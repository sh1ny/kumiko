# Design

## Triage

| Trigger | Applies? | Evidence |
|---|---|---|
| T1 Components (new component, or 3+ with directed relationships) | Yes | Domain layout model, host workbench service, protocol messages, desktop controller, saver, page and exit coordinator all change |
| T2 State (persistent state, caches, 3+ state machine) | Yes | New `surface` and `workbench_state` tables replace the use of `working_set` |
| T3 Concurrency (background work, workers/isolates, async, retries) | Yes | Launches wait for the host while the user can select another folder |
| T4 Boundaries (data format, migration, shared interface, IPC, external) | Yes | Layout format 3, store version 8, protocol version 2 |
| T5 Volume (grows without a fixed bound) | Yes | Up to 65 stored layouts instead of one; D4 bounds them |
| T6 Risk (security, money, data loss, unrecoverable user data) | Yes | Saved tabs hold the ids of conversations and cannot be recreated |

TIER: FULL

## Context

**Storage.** The host keeps one layout, in the `personal` row of `working_set` (`packages/host/lib/src/workbench_service.dart:37-44`). A workspace is a row with an id and a path (`packages/host/lib/src/store/store.dart:44-51`). The schema is at version 7 (`packages/host/lib/src/store/store.dart:12-13`). Each upgrade step runs in its own transaction with the version bump, and a failure rolls it back (`packages/host/lib/src/store/store.dart:207-230`). A store from a newer build is refused before anything is written (`packages/host/lib/src/store/store.dart:164-170`).

**Layout.** Format 2 holds the tabs, the active tab, the focus history and the sidebar state (`packages/domain/lib/src/layout/codec.dart:21-27`). Each pane carries its own workspace id (`packages/domain/lib/src/layout/model.dart:22-48`). The limits are in `packages/domain/lib/src/layout/bounds.dart:5-23`.

**Saving.** The desktop owns the live layout. Every save carries the whole snapshot with a rising revision, and one save is awaited at a time (`packages/desktop/lib/src/layout_saver.dart:21-23`). The host accepts a save only above the stored revision, in a transaction (`packages/host/lib/src/workbench_service.dart:112-127`). A layout that does not decode is reported at load (`packages/host/lib/src/workbench_service.dart:48-55`, `packages/host/lib/src/workbench_service.dart:80-83`). The next save replaces it, because a save compares revisions only (`packages/host/lib/src/workbench_service.dart:112-127`).

**Where a folder switch can go wrong today.**

- A terminal launch reads the selected workspace after it has waited for the profile list (`packages/desktop/lib/src/workbench_controller.dart:1055`, `packages/desktop/lib/src/workbench_controller.dart:1100`). Once each folder shows its own tabs, that could open a shell in the wrong folder. The terminal flow also stops without a word when the widget that started it is gone (`packages/desktop/lib/src/workbench_page.dart:615`). An agent launch takes its target before waiting (`packages/desktop/lib/src/workbench_controller.dart:867`).
- Every layout change drops terminals whose pane is not in that layout (`packages/desktop/lib/src/workbench_controller.dart:556-559`, `packages/desktop/lib/src/terminal/terminal_controller.dart:705-709`). Passing only the visible folder's panes would close every other folder's shells.
- The exit dialog walks the one layout (`packages/desktop/lib/src/exit_coordinator.dart:107-110`), and so do its terminal read (`packages/desktop/lib/src/exit_coordinator.dart:345-348`) and its Stop handling (`packages/desktop/lib/src/exit_coordinator.dart:373-398`).

**Scratch.** A terminal with no workspace uses the home directory as its target, and the target is the working directory unless the profile sets one (`packages/host/lib/src/terminal/terminal_service.dart:228`, `packages/host/lib/src/terminal/terminal_service.dart:249`, `packages/host/lib/src/terminal/terminal_service.dart:333-343`).

**Agent status.** A tab shows its chats' most urgent status label (`packages/desktop/lib/src/workbench_page.dart:897-923`). Delegated work under an idle chat is known separately and already named by the exit dialog (`packages/desktop/lib/src/agent/agent_controller.dart:256`, `packages/desktop/lib/src/agent/agent_controller.dart:2128-2138`). The folder status uses both.

**Saved chats.** A session's record holds its own workspace, which may be null, and a required target path (`packages/host/lib/src/store/store.dart:105-127`). The desktop takes a pane's workspace and session id from separate fields (`packages/desktop/lib/src/agent/agent_controller.dart:981-989`). It restores the session and binds its draft by session id alone (`packages/desktop/lib/src/agent/agent_controller.dart:1026-1090`). The first pane that names a session owns its composer, before the records are read (`packages/desktop/lib/src/agent/agent_controller.dart:709-727`, `packages/desktop/lib/src/agent/agent_controller.dart:1023`). Removing a chat pane ends every delegated-work view of that session id, whichever pane runs the session (`packages/desktop/lib/src/agent/agent_controller.dart:1004-1012`, `packages/desktop/lib/src/agent/agent_controller.dart:1613-1621`). Records are asked for in batches of up to 128 ids (`packages/desktop/lib/src/agent/agent_controller.dart:1044-1055`, `packages/host_protocol/lib/src/messages.dart:1799`), and each record carries its whole target path (`packages/host_protocol/lib/src/messages.dart:2281-2328`). After a host restart the desktop keeps the live layout and restores the chats again (`packages/desktop/lib/src/workbench_controller.dart:397-408`).

**Closing.** A close asks each view's owner for warnings, waits, then looks the panes up again by id and closes what holds them by then (`packages/desktop/lib/src/workbench_controller.dart:702-740`). An ended terminal's pane can get a new shell under the same pane id (`packages/desktop/lib/src/terminal/terminal_controller.dart:237-255`), and the close then reaches the new shell (`packages/desktop/lib/src/terminal/terminal_controller.dart:620-643`). The warning is shown from the tab chip that asked for it, and is dropped when that chip is gone (`packages/desktop/lib/src/workbench_page.dart:644-651`).

**View.** Every tab stays mounted and only the active one is shown, so a terminal keeps its scroll and selection (`packages/desktop/lib/src/workbench_page.dart:671-691`).

A *surface* here is one workspace's tabs, or Scratch's. The [approved drawings](../../../design/ux-pass-2026-11/project-surfaces.html) show both roadmap entries. This change takes three things from them: the behaviour of switching, the Scratch first launch, and the two upgrade messages. Where a message says "projects", this change says "folders", because projects arrive with `project-frame`.

## Decisions

### D1: One row per surface, plus one row for the window

- **Choice:** Store version 8 adds two tables. `surface` has `id` (the workspace id, or `scratch`), `layout`, `unreadable` (why the layout was rejected, or null) and `updated_at`. `workbench_state` has a single row with the selected workspace, the sidebar state, the upgrade notice and one revision for everything. Each `layout` is one surface in format 3: `{format, tabs, activeTab, recent}`.
- **Rejected:** One format 3 document that holds every surface, because one damaged part would make every folder's tabs unreadable. Also rejected: a revision per surface, because a pane limit across surfaces and a removal would then need several revisions to agree.
- **Reversal cost:** high. It is stored data. The evidence is direct: a validation failure applies to the whole document today.
- **Important:** yes, it binds future changes and has a high reversal cost.
- **Chosen by:** agent (one layout per folder is the owner's D57; the agent chose the tables)

### D2: Keep whole-snapshot saves

- **Choice:** `workbench/save` carries the whole workbench: the window state and every surface that has a tab. The host checks it and stores it in one transaction under the one revision. `LayoutSaver` keeps its rules.
- **Rejected:** Sending only changed surfaces, because the saver would then have to track what each unanswered or failed save held.
- **Reversal cost:** low
- **Important:** yes, it is the contract between desktop and host.
- **Chosen by:** agent

### D3: An unreadable layout is left alone

- **Choice:** A surface missing from a save has no tabs, so the host deletes its row. The one exception is a row marked unreadable: the host keeps it. A successful save that does include that surface replaces it. Loading reads Scratch first, then the workspaces in list order. It also counts a layout as unreadable when it holds a pane of another workspace, repeats an id already read, or passes a D4 limit with those already read. It stores the reason in the row's `unreadable` column, and a marked row is not read again on later starts. Loading returns the readable surfaces and a list of unreadable ones with reasons.
- **Rejected:** Replacing it on the next save, as ADR 0009 decision 6 has it, because any click in another folder would then erase it.
- **Reversal cost:** low
- **Important:** yes, users see the notice again on each start until they use or remove that folder.
- **Chosen by:** agent

### D4: Limits apply to all surfaces together

- **Choice:** The 128-pane and 16-panes-per-tab limits stay. The 128 covers all surfaces, as it covers all tabs today. The size limit moves from 256 KiB for the layout to 384 KiB for the whole workbench, encoded. The host also refuses a save where a pane's workspace is not its surface's, where a workspace is unknown, or where an id appears twice.
- **Rejected:** Limits per surface, because 65 surfaces could then exceed the 1 MiB control message (`packages/host_protocol/lib/src/frame_codec.dart:10`) and mount thousands of views. Also rejected: refusing a folder at open when the encoded workspace list passes a fixed share of the message, because it does not cover a list inherited from version 7; and refusing the upgrade for such a list, because the user would need the previous build to get back in.
- **Reversal cost:** low
- **Important:** yes, users meet the pane limit.
- **Chosen by:** agent

A load answer also carries the workspace list. A path may hold 4,096 bytes, and characters that JSON escapes take up to six bytes each (`packages/host_protocol/lib/src/messages.dart:481-508`, `packages/host_protocol/lib/src/messages.dart:874-887`, `packages/host_protocol/lib/src/messages.dart:927-935`, `packages/host_protocol/lib/src/messages.dart:967-975`). A list that fitted beside a small layout in version 7 can leave too little room for a later 384 KiB snapshot. The host therefore measures the load answer before sending it. When it would pass the 1 MiB control message, the host holds back stored surfaces, last in load order first, until it fits. A held-back surface is marked unreadable with the reason that it is too large to load, so D3 keeps it and the notice names its folder. No path is shortened and no workspace or session record is removed. A list too large to fit with every surface held back is a limit of the current release too; see *Notes for the builder*.

The 384 KiB has room for every upgraded layout. Splitting tabs adds at most 127 tab entries of about 250 bytes and 65 surface entries of about 200 bytes, under 48 KiB on top of the old 256 KiB.

### D5: The upgrade converts by each pane's own workspace

- **Choice:** The version 8 step reads the format 2 layout and the workspace ids from the store, and nothing from disk. It applies the rules in *Upgrade rules* below.
- **Rejected:** Converting when the desktop loads, because an interrupted conversion would leave a store that is neither old nor new. Also rejected: checking folders or Git during the upgrade, because a missing drive would then change where tabs go.
- **Reversal cost:** high. It runs once on each user's data. The evidence is direct: every pane already stores its workspace id.
- **Important:** yes, it has a high reversal cost.
- **Chosen by:** agent (D56 sets where panes go; the agent chose the rules for splitting a tab)

### D6: The old layout stays in the store

- **Choice:** The upgrade does not change the `working_set` row, and later builds neither read nor write it. With no old layout, the surfaces are empty and there is no notice. If the old layout does not decode, the upgrade completes with no tabs and records the reason in the notice. A pane that names an unsaved workspace is left out and counted in the notice, and the other panes move.
- **Rejected:** Refusing to start, because the user could then reach neither projects nor conversations. Also rejected: dropping the row after a good conversion, because it is the only way back if a conversion fault shows up later.
- **Reversal cost:** low
- **Important:** yes, users see the message, and it keeps at most 256 KiB in the store.
- **Chosen by:** user (the approved drawing states that the old copy is kept; the agent chose the rest)

### D7: The controller holds all surfaces and one selection

- **Choice:** The domain gets a `WorkbenchDocument`: surfaces by workspace id, with null for Scratch, plus the selection and the sidebar state. An operation on a pane finds its surface by pane id. Terminals and agents follow the panes of all surfaces. The page keeps every tab of every surface mounted and shows the selected surface's active tab. The empty state covers the others when the selected surface has no tab.
- **Rejected:** One controller per folder that is created and disposed on selection, because a hidden chat or shell would lose its owner. Unloading hidden surfaces belongs to `surface-sleep`.
- **Reversal cost:** medium
- **Important:** yes, `surface-sleep` builds on it.
- **Chosen by:** agent

### D8: A launch fixes its surface before it waits

- **Choice:** Each launch records its surface in the call that starts it, as a value that tells Scratch from "not given". The profile choice carries that value back. The launch flow, its pickers included, belongs to the workbench page and not to the button that started it, because the empty state goes away on a switch. When the launch finishes, its tab opens in that surface, and the selection and keyboard focus stay where the user is.
- **Rejected:** Cancelling a launch when the selection changes, because the user asked for the terminal and would have to ask again.
- **Reversal cost:** low
- **Important:** yes, it changes what users see.
- **Chosen by:** agent

### D9: The host owns the Scratch folder

- **Choice:** On a Scratch launch the host creates `Kumiko/scratch` under the home directory if it is missing, and uses it as the target. Creation runs in the host's existing folder resolver, with its pool and its 5 s deadline (`openspec/architecture.md:250`). If the folder cannot be created or does not answer, it refuses with `target-unavailable`, the path and the reason.
- **Rejected:** Falling back to the home directory, because the user would work in another folder than the one Kumiko names. Also rejected: a folder in Kumiko's application data, because users could not find their files.
- **Reversal cost:** medium, because files collect there.
- **Important:** yes, it changes what users see.
- **Chosen by:** agent (the path is in the approved first-launch drawing)

### D10: Protocol version 2

- **Choice:** `workbench/load` and `workbench/save` change shape, the saved-session answer gains a workspace and may come in parts (D11), and both sides accept protocol version 2 only.
- **Rejected:** A new capability flag beside the old messages. ADR 0002 decision 6 reserves flags for additions, and the two programs ship together.
- **Reversal cost:** low
- **Important:** yes, it is a contract.
- **Chosen by:** agent

### D11: A restored chat must match its folder

- **Choice:** The host's answer about a saved session also names the workspace it started in. Unless it equals the pane's workspace, the pane stays, shows the session's saved path and the reason, binds no draft and offers no **Continue**. A session record with no workspace counts as not equal. Such a pane is never the composer owner of the session, and ownership is worked out again once the records are known. Closing it ends none of the session's delegated-work views, which belong to the pane that runs the session. The check runs on every restore, after a host restart too. The host answers a request for saved sessions with the records that fit in one control message and names the ids it held back; the desktop asks again for those.
- **Rejected:** Moving the pane to the session's folder, because Kumiko would be guessing which of the two is wrong. Also rejected: checking in the upgrade, because the same mismatch can be in a layout saved later.
- **Reversal cost:** low
- **Important:** yes, it changes what users see and guards against work in the wrong folder.
- **Chosen by:** agent

### Decision summary

| # | Decision | Choice | Rejected | Reversal cost | Important | Chosen by |
|---|---|---|---|---|---|---|
| S1 | Two pull requests | Stored tabs and switching now, `project-frame` next | One large pull request | low | yes | user |
| S2 | Keep the current folder list | Flat list, Scratch in Personal's place | Part of the new frame here | low | yes | user |
| S3 | Agent status on the folder list | Most urgent status per folder | Wait for `project-frame` | low | yes | agent |
| S4 | Keep the Workspace overview | Panes and menu entry stay | Remove it here | low | no | agent |
| S5 | No notes in Scratch | Terminals only | A temporary notes view | low | yes | agent |
| D1 | Storage | One row per surface, one window row, one revision | One document; a revision per surface | high | yes | agent |
| D2 | Saves | Whole snapshot, one transaction | Changed surfaces only | low | yes | agent |
| D3 | Unreadable layout | Kept until its folder is used or removed | Replaced by the next save | low | yes | agent |
| D4 | Limits | 128 panes and 384 KiB over all surfaces; a load that would not fit holds surfaces back | Limits per surface; refuse at open; refuse the upgrade | low | yes | agent |
| D5 | Upgrade | By each pane's workspace, in one store step | At load; with folder checks | high | yes | agent |
| D6 | Old layout | Stays unchanged in the store | Refuse to start; drop it | low | yes | user |
| D7 | Live state | One controller over all surfaces | A controller per folder | medium | yes | agent |
| D8 | Launches | Surface fixed before waiting | Cancel on switch | low | yes | agent |
| D9 | Scratch folder | Created by the host, refused if it cannot be | Fall back to home; application data | medium | yes | agent |
| D10 | Protocol | Version 2 | Capability flag | low | yes | agent |
| D11 | Restored chat | Must match its pane's folder, else read-only with the reason | Move the pane; check in the upgrade | low | yes | agent |

## Assumptions

None

## Carried constraints

- **C1:** The version 8 step reads format 2 and writes format 3 with its own frozen code. It never calls the live codec, whose format will move on. Kind: invariant. Destination: doc comment: `packages/host/lib/src/store/layout_v8.dart` `convertLayoutToSurfaces`
- **C2:** `working_set` holds the layout from before version 8. Nothing reads or writes it. Kind: deliberate gap. Destination: doc comment: `packages/host/lib/src/store/store.dart` `schemaMigrations`
- **C3:** A save that omits a surface deletes its row unless the row is marked unreadable. A marked row is never opened again; only a save that replaces it, or removal of its workspace, ends that. Kind: invariant. Destination: doc comment: `packages/host/lib/src/workbench_service.dart` `WorkbenchService.save`
- **C4:** Terminals and agents follow the panes of every surface, never only the selected one. Kind: invariant. Destination: spec: specs/workbench-layout/spec.md → Requirement: Switching surfaces stops and retargets nothing
- **C5:** A launch fixes its surface before its first wait. Kind: invariant. Destination: spec: specs/workbench-layout/spec.md → Requirement: A launch finishes in the surface it started from
- **C6:** One stored layout per workspace and one for Scratch, under one revision. Grouping into projects never moves a pane. Kind: invariant. Destination: ADR 0021
- **C7:** The version 8 step reads only the store, never a folder or Git, so a missing drive cannot change where tabs go. Kind: rejected alternative. Destination: doc comment: `packages/host/lib/src/store/layout_v8.dart` `convertLayoutToSurfaces`
- **C8:** A Scratch launch never falls back to the home directory. Kind: rejected alternative. Destination: spec: specs/terminal-sessions/spec.md → Requirement: A terminal starts in its workspace or in the Scratch folder
- **C9:** A chat pane never continues a session unless its record names the pane's workspace. Such a pane never owns or changes the session's composer or draft, and closing it never ends or changes what the pane that runs the session shows, its delegated-work views included. Kind: invariant. Destination: spec: specs/agent-sessions/spec.md → Requirement: A saved chat opens only in its own workspace
- **C10:** Every save is a complete snapshot of all readable surfaces that have a tab. A save of only some of them would delete the rest. Kind: invariant. Destination: ADR 0021
- **C11:** Tab, split and pane ids are unique across all surfaces, because terminals and chats are keyed by pane id. Kind: invariant. Destination: doc comment: `packages/domain/lib/src/layout/workbench.dart` `WorkbenchDocument`
- **C12:** A load answer never passes the control message. The snapshot takes at most 384 KiB, and when the workspace list leaves too little room the host holds back stored surfaces, marked as in C3, rather than shorten a path or drop a record. Kind: invariant. Destination: ADR 0021
- **C13:** A confirmed close acts on each pane only while it holds the shell or chat whose activity was checked. A pane that holds another one by then is left open. Kind: invariant. Destination: spec: specs/workbench-layout/spec.md → Requirement: A close ends only the shell or chat it checked

## Diagrams

Components and who writes what:

```mermaid
flowchart LR
  Page[Workbench page] --> Ctl[Workbench controller]
  Exit[Exit coordinator] --> Ctl
  Ctl --> Doc[WorkbenchDocument, domain]
  Ctl --> Term[Terminal links, all surfaces]
  Ctl --> Ag[Agent links, all surfaces]
  Ctl --> Saver[LayoutSaver]
  Saver -- workbench/save --> Svc[Host workbench service]
  Svc --> DB[(surface, workbench_state)]
  Step[Version 8 step] -- once --> DB
  Old[(working_set, frozen)] --> Step
```

Upgrade from version 7:

```mermaid
stateDiagram-v2
  [*] --> v7
  v7 --> Converting: BEGIN IMMEDIATE
  Converting --> v8Tabs: layout decodes
  Converting --> v8Empty: layout unreadable, reason kept
  Converting --> v7: failure or kill, rolled back
  v8Tabs --> [*]
  v8Empty --> [*]
```

A launch while the user switches:

```mermaid
sequenceDiagram
  participant U as User
  participant C as Controller
  participant H as Host
  U->>C: New terminal (A selected)
  C->>C: target = A
  C->>H: profile/list
  U->>C: select B
  C->>C: show B, nothing sent to A
  H-->>C: profiles
  C->>C: open tab in A, B stays selected
  C->>H: terminal/open (workspace A)
```

## Upgrade rules

The step takes the old tabs in strip order.

1. A pane's destination is its workspace, or Scratch when it has none. A pane whose workspace is not saved has no destination and is left out. An old tab makes one new tab per destination, ordered by each destination's first pane in tree order.
2. A new tab keeps the old split tree without the other destinations' panes. A split that loses one side becomes its other side. A split that keeps both sides keeps its direction and ratio.
3. Panes are copied whole: id, kind, workspace, item and state. Unknown kinds are too.
4. The first destination keeps the tab id. Later ones get a short new id that is unused in the whole layout. A split can survive in several destinations, up to one per pane. The first copy keeps its id and every later copy gets its own new one.
5. A new tab focuses the old focused pane if it has it. Otherwise it focuses its pane that comes first in the focus history, then its first pane in tree order.
6. A surface's active tab comes from the old active tab if that gave it one. Otherwise it is the tab with the pane that comes first in the focus history, then the surface's first tab.
7. Each surface gets its part of the focus history, in order.
8. The selection and sidebar state are kept. A selection that names no saved workspace becomes Scratch.
9. The notice records how many tabs were split. It is set when any tab went to a surface other than the selected one, or a pane was left out. With no split it gives no number of splits, and with a pane left out it does not say that nothing was closed.

The result is checked before it is stored: the same set of pane ids less those left out, each exactly once, each in its own workspace's surface. If the check fails, the step throws and the store stays at version 7.

## State & Ownership

| State | Sole writer | Lifetime | Invalidation / rebuild | Authoritative copy |
|---|---|---|---|---|
| Live surfaces, selection, sidebar state | Desktop workbench controller | While the window is open; survives a lost host | Loaded once at start | The controller's, until saved |
| Stored surfaces and window row | Host workbench service | Until a tab list empties or the workspace is removed | Replaced by a save with a higher revision | Local store |
| Upgrade notice | Version 8 step writes it; a save clears it after **OK** | Until dismissed | Never set again | Local store |
| `working_set` row | Nobody after version 8 | Kept | Never | Local store, as a copy only |
| Unreadable mark of a surface | Host, at load | Until the surface is replaced or its workspace is removed | Never worked out again for a marked row | Local store |
| Launch target | The launch that took it | One launch | Dropped when the launch ends | The launch |
| Scratch folder | The user; the host only creates it | Kept | Created again when missing | Disk |

## Failure & Visibility

| What fails | Result | Recovery | Who finds out |
|---|---|---|---|
| Upgrade step throws, or the host is killed in it | Rolled back, store stays at version 7 | The next start runs it again | User: the existing store error, for a thrown failure |
| Old layout does not decode | Upgrade completes with no tabs, old row kept | None needed to keep working | User: upgrade notice with the reason |
| One surface does not decode, or conflicts with one already read | That surface opens empty, the others open and save | The first successful save with a tab of that surface replaces it | User: notice with the folder's name and the reason |
| A pane names an unsaved workspace at upgrade | It is left out, every other pane moves | The old row still holds it | User: upgrade notice with the number |
| The snapshot passes 384 KiB | Save refused, last stored layouts stay, tabs stay on screen | Closing panes brings it under the limit, and the next save succeeds | User: the existing *Layout not saved* notice with the reason |
| A save fails or times out | Live tabs stay, next save carries everything | Existing retry | User: the existing *Layout not saved* notice |
| Host dies | Every surface stays on screen | Existing restart, then the unsaved snapshot is sent (`packages/desktop/lib/src/workbench_controller.dart:397-404`) | User: the existing host notice |
| A chat pane names a session of another folder, or of none on record | The pane says so, no draft, no **Continue** | The user continues the session from its own folder when the record names one; a record with no folder cannot be continued, and the pane shows its saved path | User: in the pane |
| The load answer would pass the control message | Stored surfaces held back from the end of the load order, kept and marked | As for any unreadable surface: a saved tab in that folder replaces it | User: notice with each folder's name and the reason |
| Saved-session records would pass the control message | The host sends what fits and names the rest | The desktop asks again for the rest | Nobody; every pane gets its record |
| A pane got another shell or run before its close was confirmed | That pane stays open | The user closes it again | User: the pane is still there |
| A launch fails after the user switched | No tab, or an ended pane in the launch's own surface | Start again | User: the workbench message, or the pane |
| Scratch folder cannot be created, or does not answer in 5 s | No shell, also not later | Fix the path, start again | User: path and reason in the pane |
| A chat waits for approval out of sight | It keeps waiting | User answers it | User: status on the folder list, or on the expand control when the list is collapsed (S3) |

## Resource Bounds

| Resource | Bound | At the bound |
|---|---|---|
| Surfaces | 65: the existing cap of 64 workspaces (`openspec/architecture.md:249`), plus Scratch | Open folder is refused, as today |
| Panes, over all surfaces | 128 | Refused with the limit stated |
| Load answer | The 1 MiB control message (D4, C12) | Stored surfaces held back and marked, from the end of the load order |
| Saved-session records in one answer | At most 128 ids asked for, as today, and only the records that fit one control message | The rest is asked for again |
| Workbench snapshot | 384 KiB encoded (D4) | Save refused `layout-invalid`, shown as not saved |
| Pane state, item, ids, panes per tab | Unchanged | Unchanged |
| Saves in flight and waits | Unchanged (`openspec/architecture.md:244`) | Unchanged |
| Mounted views | 128, the pane limit, as today | Unchanged |
| Unreadable reasons in a load | 65, each clamped to 256 bytes, as today's reason is (`packages/host_protocol/lib/src/messages.dart:481`, `packages/host_protocol/lib/src/messages.dart:931`) | Clamped |

A pane may hold 4 KiB of state and 4 KiB of item, so about 48 of the largest panes reach 384 KiB before the pane limit. The old 256 KiB limit had the same property, and the failure table gives the result. At a hundred times a normal day the workspace and pane limits refuse first.

## Flow & State Gaps

- **Switch during a launch:** D8.
- **Switch during a close:** the close keeps, for each pane it was asked for, the shell or chat it checked, across the activity check and the warning. The warning names each pane's folder, since a terminal's title does not (`packages/desktop/lib/src/workbench_controller.dart:759-763`), with the path when another workspace or Scratch has the same name. Confirming closes those panes only, and each only while it still holds what was checked. A pane that started another shell or run meanwhile is left open, and the user can close it again. The warning is shown from the workbench page, as D8's pickers are, so it still appears after the tab that asked for it has left the strip.
- **Switch during a save:** the selection is part of the next snapshot. The save in flight is not affected.
- **Pane closes itself, an OMP child pane opens or a chat saves its state in a hidden surface:** the change applies to the pane's own surface. Selection and keyboard focus stay.
- **Tab closes:** focus goes to the right, then left, within the surface. It never moves to another folder.
- **Move and split:** both ends must be in one surface. The menus offer only the selected surface's tabs, and the domain refuses anything else.
- **Remove a folder while a launch for it waits:** the launch checks that its workspace is still saved and not being removed before it opens a tab, and fails with a message. The existing removal check (`packages/desktop/lib/src/workbench_controller.dart:1102`) covers the second part.
- **Remove a folder whose layout cannot be read:** allowed, as today (`packages/host/lib/src/workbench_service.dart:141-155`), and it deletes that layout with the folder.
- **Late answer to an earlier save:** every snapshot is complete, so the revision check is enough.
- **Reopen with a folder missing:** its tabs load from the store and stay bound to it. New work there is refused at launch, as today: terminals by the host (`packages/host/lib/src/terminal/terminal_service.dart:212-226`), chats by the current `agent-sessions` requirement *An agent session starts in the selected workspace*, scenario *Workspace unavailable*.
- **Second start after the upgrade:** the version is 8, so the step does not run.

## Mechanism Ledger

| Mechanism | Built? | Why, or what would change it |
|---|---|---|
| Check that every pane survives the upgrade, before commit | Yes | A lost pane loses the way back to a conversation, and nobody would notice in time |
| Keep the old layout | Yes | It cannot be added after the upgrade has run |
| Keep an unreadable surface | Yes | The next click in another folder would erase it |
| Keep a rejected surface out of later starts | Yes | Closing a pane elsewhere could let it in and push a good folder's tabs out |
| Check a restored chat against its folder | Yes | A draft or a Continue in the wrong folder looks right to the user |
| Host check of a pane's workspace against its surface | Yes | A pane in the wrong folder is stored data that looks right |
| Tell the user once that tabs moved | Yes | Tabs vanish from view after the upgrade; approved in the drawings |
| Hold back surfaces that do not fit a load answer | Yes | A workspace list inherited from version 7 can leave no room for the tabs, and nothing else covers it |
| Remember the checked shell or chat across a close warning | Yes | Without it a confirmation can stop a shell nobody checked |
| Saved-session answers in parts | Yes | Many saved chats in one folder with a long path could not be restored otherwise |
| Refuse a folder at open by encoded list size | No | Superseded by holding surfaces back at load |
| Restore the old layout from the app | No | A report of a bad conversion would change it; the data is there |
| Save only changed surfaces | No | Measured save times that users notice |
| Unload hidden surfaces | No | `surface-sleep` owns it |
| Fallback when the Scratch folder is refused | No | Reports of home directories that cannot hold it |
| Upgrade test against a copied real profile | No | Fixtures written by the tests cover each rule |

## Risks / Trade-offs

- [A conversion fault misplaces tabs] → The check before commit, the kept old layout, and tests for each rule.
- [Code that still looks only at the selected surface stops hidden work] → The controller exposes "all panes" and "selected surface" under different names, and there are tests for hidden shells, chats, child panes and the exit dialog.
- [An older build refuses the upgraded store] → Intended. It writes nothing, and the proposal marks it as breaking.
- [Old unresolved cleanups recorded for the home directory no longer block a Scratch terminal] → Accepted. The host blocks by target folder (`packages/host/lib/src/unit_manager.dart:179-185`), and Scratch is now a different one. The old entries stay in the cleanup list.

## ADRs

In force: 0002 (protocol versions), 0003 (the host alone writes the store), 0009 (formats change only in store upgrades), 0011 (tabs contain panes), 0014 (exit decisions), 0017 (no tests on elapsed time), 0020 (theme).

To record during apply: **ADR 0021, one surface per workspace**. It supersedes ADR 0011 decision 3 and amends ADR 0009 twice. In decision 1, "one document per working set" becomes one per surface. In decision 6, an invalid stored layout is no longer replaced by an unrelated save (D3). It also records format 3, the single revision, that every save is a complete snapshot, that a load answer holds surfaces back rather than pass the control message, and that grouping never moves a pane. The same task updates the state, limits and ADR rows of `openspec/architecture.md`.

### Contradictions resolved

The agent made these choices. They are listed so that the owner can see them.

| Conflict | Resolution |
|---|---|
| D56 asks for one transaction, but grouping needs folder and Git checks | Conversion is one transaction here. Grouping follows in `project-frame` and moves no pane |
| The header line shows a branch, but Git arrives in `project-git-and-session-history` | `project-frame` adds a small read-only Git check |
| D57 lets a deep link choose the first view, and Kumiko has no deep links | The clause waits until deep links exist |
| D57 puts notes in Scratch, and there is no editor | Scratch has terminals until `files-and-source-editor` |
| Current specs describe one shared tab list, and Personal terminals in the home directory | The spec changes replace both |

## Notes for the builder

- **The workspace list itself has no encoded size bound.** With 64 paths of 4,096 bytes that JSON escapes six times over, the list alone passes 1 MiB, and then neither `workbench/load` nor `workspace/list` can answer. It can wait: the current release has the same limit, holding surfaces back cannot make it worse, and it needs paths of control characters no user has reported. A later change can bound the list at open.

## Open Questions

None
