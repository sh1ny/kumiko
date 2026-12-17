# Proposal

## Why

Today every folder shares one list of tabs, so choosing a folder leaves other folders' tabs on screen. M2 change 9 gives each folder its own tabs and splits, and replaces Personal with Scratch (decisions [D56](../document-kumiko-direction/design.md#d56-project-means-a-repo-checkouts-and-plans) and [D57](../document-kumiko-direction/design.md#d57-one-surface-per-checkout-scratch-replaces-personal)).

The owner split the roadmap entry into two pull requests. This change is the first: the stored tabs, their upgrade, and switching between folders. The second, `project-frame`, adds projects, worktree rows, the header line, the right panel and the approved look.

It advances this M2 exit criterion: "Selecting a project or worktree shows its own tab strip, active tab, splits and right panel as the user left them." It delivers the tab strip, active tab, splits, reopening and the upgrade of stored tabs. Projects, worktrees and the right panel follow in `project-frame`. Automated tests cover switching, reopening and the upgrade. A `[user]` task here also checks how the folder part feels on Windows. The full walk with two projects and a worktree is in `project-frame`.

## What Changes

- Each saved folder has its own tabs, splits, active tab and focused pane. Choosing a folder shows them as they were left. Nothing that runs in another folder stops.
- Scratch replaces Personal. It holds terminals that belong to no folder, and a first launch opens it empty.
- Scratch terminals start in `Kumiko/scratch` in the user's home folder, which Kumiko creates. Until now they started in the home folder itself.
- The host stores one layout per folder and one for Scratch, plus the window's own state. **BREAKING** for stored data: the store moves to version 8, so an older Kumiko refuses to open it.
- The upgrade moves every stored pane to its own folder, and panes with no folder to Scratch. A tab that mixes folders becomes one tab in each. No pane is duplicated or pointed at another folder. The only pane left out is one whose folder is no longer saved, and the user is told. The old layout stays in the store.
- The warning before closing a busy terminal or chat names its folder.
- A message says once that the tabs moved. Another says when saved tabs could not be read.
- The folder list shows when an agent in a folder is working, waiting for approval or failed, because that folder's tabs may be out of sight.
- The exit dialog covers every folder and names the folder of each item.
- The desktop and host move to protocol version 2, because loading and saving a layout change shape.

Not in this change: Git, grouping folders into projects, worktree and folder rows, New worktree, the header line, the right panel, the status bar and title bar look (all `project-frame`); sleep (`surface-sleep`); the mode switch and Needs you (`mode-switch-and-needs-you`); notes in Scratch.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `workbench-layout`: tabs belong to a folder or to Scratch; selection shows them; saving, restoring and the upgrade cover all of them.
- `execution-workspaces`: Scratch takes Personal's place when a folder is opened, refused or removed.
- `terminal-sessions`: a terminal with no folder starts in the Scratch folder.
- `agent-sessions`: the start rule names Scratch, a chat pane stays in its folder's tabs, and a saved chat can be continued only in the folder it started in.
- `app-exit`: the exit dialog lists items from every folder and names the folder.

## Impact

- `packages/domain`: layout format 3, one document per folder, and the whole-window model that holds them.
- `packages/host`: store version 8 with its upgrade step, the workbench service, the Scratch folder.
- `packages/host_protocol`: the `workbench/load` and `workbench/save` messages, the workspace in the saved-session answer, which may now come in parts, protocol version 2.
- `packages/desktop`: the workbench controller, the layout saver, the page, the exit coordinator.
- A new ADR supersedes ADR 0011 decision 3. `openspec/architecture.md` follows it.
- No new dependency, no Git command, no network access.

Where this departs from an agreed decision:

- D56 asks for the conversion and the grouping into projects together. The conversion runs here, in one store transaction that needs no folder or Git check. Grouping comes with `project-frame` and never moves a pane.
- D57 lets a deep link choose the first view. Kumiko has no deep links yet, so that clause waits for them.
- D57 puts notes in Scratch. There is no editor before `files-and-source-editor`, so Scratch holds terminals only.

## Decision Making

DECISION_MAKING: autonomous
- **Source:** setting

### S1: Two pull requests

- **Choice:** This change delivers stored tabs per folder, the upgrade and switching. `project-frame` follows as its own roadmap entry and is planned after this one merges.
- **Rejected:** One pull request for the whole roadmap entry, because it would be about 8,000 lines and hard to review.
- **Reversal cost:** low
- **Important:** yes, it binds the next change.
- **Chosen by:** user

### S2: Keep the current folder list

- **Choice:** The left pane keeps its flat list, with Scratch in Personal's place. Rows, projects and the approved look come with `project-frame`.
- **Rejected:** Building part of the new frame here, because it needs the Git check that `project-frame` adds.
- **Reversal cost:** low
- **Important:** yes, it changes what users see between the two changes.
- **Chosen by:** user (by approving the split)

### S3: Show agent status on the folder list now

- **Choice:** Each folder in the list shows its most urgent agent status: waiting for approval, failed, stopped or unknown, or at work. Delegated work under an idle chat counts as work. With the list collapsed, its expand button shows that a chat waits for approval. Other idle and ended chats show nothing.
- **Rejected:** Waiting for `project-frame`, because a chat that waits for permission in another folder would be out of sight until then.
- **Reversal cost:** low
- **Important:** yes, it changes what users see.
- **Chosen by:** agent

### S4: Keep the Workspace overview

- **Choice:** Existing overview panes stay and the + menu still offers the view.
- **Rejected:** Removing it here, because nothing replaces it before `project-frame`.
- **Reversal cost:** low
- **Important:** no
- **Chosen by:** agent

### S5: No notes in Scratch

- **Choice:** Scratch offers terminals. Notes wait for the editor in `files-and-source-editor`.
- **Rejected:** A small notes view here, because it would be replaced by the editor.
- **Reversal cost:** low
- **Important:** yes, D57 names notes.
- **Chosen by:** agent
