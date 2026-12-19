## MODIFIED Requirements

### Requirement: A local directory opens as a workspace
The user SHALL be able to open a local directory through a native picker. The host SHALL save its canonical path and directory identity. The sidebar SHALL show its name and make its path available under Projects. Opening a folder MUST NOT create a repository, branch or worktree. Source: D4, D30, D56.

#### Scenario: Open a checkout
- **WHEN** the user picks an existing directory
- **THEN** its row becomes selected and new tabs bind to its own surface

#### Scenario: Directory is not a repository
- **WHEN** the picked directory is confirmed outside version control
- **THEN** it opens without a prompt as a one-folder project without branch or worktree controls

#### Scenario: Picker cancelled
- **WHEN** the user cancels the directory picker
- **THEN** no workspace is added and the layout is unchanged

### Requirement: Saved workspaces are checked again on every start
The host SHALL resolve saved directories and check repository membership at load and on Check again. A missing, unreadable or unchecked saved folder SHALL stand alone as unavailable with path and reason. Keep its tabs and original targets. Until verified, refuse new launches there without stopping existing work. Source: D56 and M2 change 10.

#### Scenario: Directory missing at reopen
- **WHEN** Git still lists a saved worktree whose directory disappeared
- **THEN** one standalone unavailable row keeps its panes and targets, no duplicate child appears and other folders remain usable

#### Scenario: Older check finishes after a newer one
- **WHEN** a newer check completes before a stale startup result
- **THEN** only the newer result determines the identity, availability and grouping

#### Scenario: Check finishes after its timeout
- **WHEN** directory resolution or Git times out and later returns success
- **THEN** the folder stays unavailable and that late result changes neither identity nor grouping

#### Scenario: Directory back
- **WHEN** a missing folder returns and Check again succeeds
- **THEN** the same row rejoins its verified project and its overview panes show the folder again

#### Scenario: Git is unavailable across restarts
- **WHEN** Git is missing even for a saved plain folder, or an affected repository rejects ownership or lacks required Git support
- **THEN** affected rows explain the check failure and offer Check again, no parent or plain-folder fallback launches, Scratch remains usable and a successful recheck restores availability

#### Scenario: Git fails with a shell running
- **WHEN** Git cannot run or fails to verify a previously checked repository
- **THEN** Check again remains available, the shell continues and neither a new chat, a continued saved chat nor a terminal starts there or in a substitute folder.

## REMOVED Requirements

### Requirement: A workspace without bound views can be removed
**Reason**: Forgetting one checkout would immediately rediscover it under its open project.
**Migration**: Use Remove from Kumiko on the whole project. Standalone folders are their own removal unit.

## ADDED Requirements

### Requirement: Projects group verified folders without moving panes
Kumiko SHALL use read-only Git checks to group checkouts by repository and saved subfolders by checkout, both after upgrades and on open. Bring in the main checkout and any containing worktree even if never opened. Keep each saved folder's own ID, tabs, splits, sessions and launch directory. A profile working directory still overrides a terminal's start directory. Source: D56–D57.

#### Scenario: Root and saved subfolder
- **WHEN** a saved root and its saved packages/host resolve to the same checkout
- **THEN** the relative folder row shares the checkout branch but keeps its own tabs, and a new chat and default terminal there target packages/host

#### Scenario: Open a subfolder in an unseen linked checkout
- **WHEN** only a folder inside a linked checkout was picked or saved
- **THEN** the tree shows main, linked checkout and its folder row; opening either previously unseen checkout starts empty, and opening its root again selects the same row

#### Scenario: Already open main checkout
- **WHEN** a saved linked worktree joins a project whose main checkout has a split tab
- **THEN** both keep their own surfaces including that split, without a second main row

#### Scenario: Nested repository and submodule
- **WHEN** an opened root contains a saved independent repository and an initialized submodule with distinct repository identities
- **THEN** each is a separate project, with no inherited parent branch or worktree operations

#### Scenario: Cannot verify the containing checkout
- **WHEN** a saved subfolder's repository identity cannot be verified even though the parent is available
- **THEN** the subfolder stands alone as unavailable with its panes intact and does not inherit the parent's branch or launch target

#### Scenario: No ordinary main folder
- **WHEN** the common repository is bare and a linked worktree has detached HEAD
- **THEN** the parent identifies the lack of a main folder, cannot launch there, and the linked row opens with its commit instead of an invented branch

### Requirement: Discovery is not an open
Every worktree Git lists SHALL have a row. Discovery alone SHALL store nothing. Only folders opened by the user count toward the 64 saved folders. Selecting a discovered checkout SHALL verify it before saving or launching. Source: M2 change 10.

#### Scenario: More rows than slots
- **WHEN** Git reports 80 linked worktrees under the only saved root
- **THEN** all 80 are reachable, only one slot is used, and opening a verified new row uses one more slot

#### Scenario: At capacity
- **WHEN** 64 folders are saved and the user selects an unsaved worktree
- **THEN** the reason names the limit, no record or tab is added, and already saved folders remain selectable

#### Scenario: Discovery becomes stale
- **WHEN** the discovered path now leads to a different repository
- **THEN** selecting that stale row saves and launches nothing and requests a fresh check

### Requirement: Forget a project without changing its files
Remove from Kumiko SHALL forget all saved rows of a project together only when none has tabs. It SHALL preserve the directories, branches, worktrees and session history. Source: M2 change 10.

#### Scenario: Removed workspace was the sidebar selection
- **WHEN** the selected folder belongs to a tabless project and the user removes it
- **THEN** Scratch shows its own tabs, the launcher offers Open folder for folder-bound views, and reopening keeps the entire project absent until opened again, when Git worktrees reappear as discoveries

#### Scenario: Unreadable saved copy
- **WHEN** a tabless project includes a marked unreadable layout and the user confirms forgetting after seeing which saved copy will be deleted
- **THEN** that copy is removed with the project, even for an unavailable folder, and no unrelated layout changes

#### Scenario: Confirmation and cancellation
- **WHEN** the user requests removal of a tabless project and cancels the single confirmation listing the saved folders and what stays on disk
- **THEN** every folder, preference and selection stays unchanged

#### Scenario: Removal during a check
- **WHEN** a check returns after its project was removed
- **THEN** it restores no row or selection and leaves the files intact

#### Scenario: Hidden child has tabs
- **WHEN** a folded child still has a tab or a launch is outstanding there
- **THEN** removal explains the blocker and forgets no row; choosing a listed blocking row unfolds and selects it

### Requirement: New worktree creates and opens one checkout
Only explicit Create and open SHALL create a new branch from a chosen local branch in the sibling folder shown to the user. Verify the result before opening its empty surface. Never overwrite, force, prune or retry a write automatically. Source: D56 and direction execution-workspaces, separate worktrees.

#### Scenario: Pick a base from a worktree
- **WHEN** the user opens New worktree from a saved worktree on a local branch
- **THEN** that branch is the default, the picker shows local tips only, invalid input disables creation with a reason, and submission locks the fields while existing shells stay interactive

#### Scenario: Successful creation
- **WHEN** the user confirms an unused branch and destination with room to open the result
- **THEN** the new branch starts at the selected local tip, its checkout opens empty, and existing tabs and processes stay in place

#### Scenario: Cancel or reject before writing
- **WHEN** the dialog is cancelled, the limit is reached, the branch name is invalid or taken even without a worktree, the base disappeared, or the destination already exists even outside Kumiko
- **THEN** no Git write occurs, selection stays put and any refusal explains why

#### Scenario: Creation cannot be confirmed
- **WHEN** Git fails or the checkout cannot be verified after creation
- **THEN** Kumiko reports the failure or uncertainty and path, refreshes discovery when possible, starts no session and deletes nothing
