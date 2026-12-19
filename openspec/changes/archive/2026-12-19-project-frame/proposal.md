# Proposal

## Why

M2 change 9 gave each folder its own tabs, but the flat list still hides which folders share a repository and which chat needs attention. Change 10 completes M2's surface and restoration check: a `[user]` Windows walk switches between two projects and a worktree, quits and reopens, then checks the tabs, splits, panel and folder targets.

## What Changes

- Replace the Workspaces list with Projects. Show the main checkout on its project row, every linked worktree Git lists below it, and saved subfolders under their own checkout. Fold children without changing the selection. Keep Scratch under **Outside projects**.
- Count only folders the user opens toward the 64 saved folders. Discovery alone stores nothing, even when it brings in a checkout above a saved subfolder.
- Check repository membership without writing to Git. Bring in missing ancestors of a picked or saved folder, reusing any existing surface. Keep nested repositories and submodules independent. A plain folder is a project. A missing or unchecked saved folder stands alone, unavailable until a successful check.
- **New worktree** creates a new branch from a local branch in the sibling location shown before creation. Open the new checkout empty. **Remove from Kumiko** forgets a project only when none of its rows has tabs. It never removes files, branches or worktrees.
- Show the selected checkout's branch and chat activity above the tabs. Count waiting requests on each row and distinguish hidden children's requests. Sessions lists open chats on this surface and focuses the chosen pane. Remember its panel across switches and restarts. Below 1440 logical pixels, use the icon strip.
- Keep the native themed Windows caption. No mode switch, quick links, sleep controls, history, Git counters, Changes, Files or notes yet. Keep requests in their chats. Scratch still offers terminals without a project.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `execution-workspaces`: group folders, check availability, create worktrees and forget a project safely.
- `workbench-layout`: project navigation, header, status counts, panel restoration and open-chat selection.
- `desktop-host-protocol`: host checks, creation, removal and frame state across the desktop boundary.
- `local-store`: upgrade frame state without converting existing surface layouts again.

## Impact

One pull request across the domain, host, protocol and Flutter desktop. Git is a local executable, not a network service. **BREAKING**: older hosts refuse the upgraded store. No session target, draft, process or pane moves when membership changes.

D56–D57 describe conversion and grouping together. ADR 0021 and the [roadmap](../../roadmap.md) split them: version 8 already converted the panes. This change groups rows after startup. The standalone missing row takes precedence over the grouped example in [the drawings](../../../design/ux-pass-2026-11/project-surfaces.html#s=unavailable). D59's later modes stay absent. D60–D61 still govern rebuilds and appearance.

Manual branch check, 2026-12-18: the clean pre-created `feat/project-frame` matched fetched `main` at `bbf5322`. The coordinator authorized resuming there.

## Decision Making

DECISION_MAKING: autonomous
- **Source:** setting

### S1: Ship one frame

- **Choice:** Deliver grouping, creation, status and Sessions together.
- **Rejected:** A separate panel pull request would leave the surface restoration walk incomplete.
- **Reversal cost:** Low.
- **Important:** yes, changes what users see.
- **Chosen by:** user

### S2: Treat a project as the removal unit

- **Choice:** Forget the group only with no tabs anywhere in it. Rediscover its worktrees when the project returns. Keep missing saved folders standalone.
- **Rejected:** Removing a single checkout would make it reappear immediately under an open project. Guessing a missing folder's parent would imply a verified relationship.
- **Reversal cost:** Medium.
- **Important:** yes, changes what users see.
- **Chosen by:** user

### S3: Create a branch, not a general Git editor

- **Choice:** Ask for a new branch and a local starting branch. Show the automatic sibling destination.
- **Rejected:** Existing branch checkout and arbitrary destinations expand the operation beyond the approved dialog.
- **Reversal cost:** Low.
- **Important:** yes, changes what users see.
- **Chosen by:** user

### S4: Show waiting counts now

- **Choice:** Show numeric counts, with hidden children separate from the main checkout.
- **Rejected:** A hand alone cannot distinguish one waiting request from several.
- **Reversal cost:** Low.
- **Important:** yes, changes what users see.
- **Chosen by:** user

### S5: Count opens, not discoveries

- **Choice:** Show every Git worktree. Only an opened folder takes one of the 64 saved slots.
- **Rejected:** Saving discovered checkouts would let one repository exhaust the slots before the user opens a folder.
- **Reversal cost:** Medium.
- **Important:** yes, binds the storage boundary.
- **Chosen by:** user
