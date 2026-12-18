# ADR 0022: Derived projects and frame preferences

- Status: Accepted
- Date: 2026-12-18
- Supersedes: none. Extends [ADR 0021](0021-one-surface-per-workspace.md).

## Context

The saved folder owns a surface. Git can add, move or remove a worktree while Kumiko is closed. A saved subfolder can belong to a checkout the user never opened. Empty surfaces have no layout row, yet their panel settings must survive restart.

## Decision

1. The host derives membership from verified checkout and common Git directory identities after the store opens. The tree is a view, not a second owner of panes. Discovery stores nothing. Only opening a directory consumes a saved slot. Folder rows keep their own execution targets; only their branch and checkout operations follow the containing checkout. A failed check never authorizes a parent launch.
2. Store version 9 adds `frame_preference(workspace_id TEXT PRIMARY KEY)` for saved folders with Sessions hidden. The absence of a row means visible. Scratch has no project panel. Keep format 3, including unreadable layouts, unchanged. Save preferences and the complete snapshot at one revision in one transaction. Explicitly delete preferences when forgetting the project.
3. Protocol 3 and `projectFrame` require both peers to understand group removal and frame state. Read preferences separately at the loaded revision so they cannot displace layouts. Discovery pages use connection-scoped handles. A stale generation cannot authorize an open or mutation.
4. The host selects an absolute Git executable, never one supplied by the desktop or found relative to the checkout. Probes are read-only with optional locks disabled. Use machine-readable output, not human error text, to decide membership. Disable hooks and `core.fsmonitor` for probes and worktree creation. Later Git actions must state their own hook policy. Never automatically repeat or undo an uncertain creation.

## Consequences

Older hosts refuse the upgraded store. Git must be available to verify saved folders. Scratch remains usable without it. A check can change the tree but cannot stop a process, change its target or take another folder's tabs.

Kumiko saves up to 64 folders, including subfolders and missing folders. Scratch and worktrees listed but never opened do not count. At the limit, switch to an open folder or forget a project before opening another worktree. Forgetting removes the project's saved layouts, not its files.

If a check fails, restore access to the folder or repair the Git installation or repository, then choose **Check again**. If the worktree moved, check the project again before opening it from the refreshed list.

**Create and open** creates a local branch and a sibling folder. Check the base branch and destination before confirming. Even an empty destination folder blocks creation. If Kumiko cannot confirm the result, inspect the displayed path and choose **Check again**. Open the worktree from the refreshed list if it appears. A missing row does not prove that Git left no branch or files behind.

Sessions lists the chats open in the selected folder's tabs, including ended chats. Select a chat to focus its pane without restarting it. Closing the pane removes it from Sessions, not from saved history. Scratch has no Sessions panel.

Hide or show Sessions independently for each folder. Below 1440 logical pixels, open the panel temporarily from the strip. Collapsing the project sidebar applies to the whole window. Neither control closes tabs or stops work.

Git for Windows 2.55.0.windows.4 returned NUL-separated fields and a double NUL between records from `git worktree list --porcelain -z` on a temporary main checkout and a detached linked checkout. The linked path retained its space; the records distinguished `branch refs/heads/main` from `detached`. This checks the required output, not a minimum version.
