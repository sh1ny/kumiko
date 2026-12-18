# Spec Delta

## MODIFIED Requirements

### Requirement: A local directory opens as a workspace
The user SHALL be able to open a local directory as a workspace through a native directory picker. The host SHALL resolve it to a canonical path and directory identity, store it, and the sidebar SHALL list it by folder name and path. Kumiko MUST NOT create a branch, worktree or project to do so. Source: direction "Work begins in the selected checkout", D4, D30.

#### Scenario: Open a checkout
- **WHEN** the user chooses Open folder and picks an existing directory
- **THEN** the sidebar lists a new workspace with the directory's folder name and canonical path, and that workspace becomes the sidebar selection, so its own surface is shown and new tabs bind to it

#### Scenario: Directory is not a repository
- **WHEN** the picked directory has no version control metadata
- **THEN** it opens as a workspace like any other directory, with no prompt to create a repository or project

#### Scenario: Picker cancelled
- **WHEN** the user cancels the directory picker
- **THEN** no workspace is added and the layout is unchanged

### Requirement: A failed open is reported and adds nothing
When the picked path cannot be resolved as a directory, does not answer within the resolution timeout, or the workspace limit is reached, the host SHALL refuse the open with a reason. The desktop SHALL show that reason and add no workspace.

#### Scenario: Directory vanished before resolution
- **WHEN** the picked directory is deleted before the host resolves it
- **THEN** the desktop shows that the folder cannot be opened, with the path and reason, and the workspace list is unchanged

#### Scenario: Resolution does not answer
- **WHEN** resolving the picked path does not finish within the resolution timeout
- **THEN** the open is refused as timed out, other host requests keep being answered meanwhile, and no workspace is added

#### Scenario: Workspace limit
- **WHEN** the maximum number of workspaces is already saved and the user opens another folder
- **THEN** the open is refused with the limit stated and no workspace is added

### Requirement: A workspace without bound views can be removed
The user SHALL be able to remove a workspace when no view is bound to it. Removal SHALL delete only Kumiko's workspace record, never the directory or its files. A workspace that still has bound views SHALL NOT be removable until the panes holding them are closed.

#### Scenario: Remove an unused workspace
- **WHEN** the user removes workspace C, which has no open pane bound to it
- **THEN** C is no longer listed after the change and after a reopen, and its directory and files are unchanged

#### Scenario: Removed workspace was the sidebar selection
- **WHEN** workspace C is the sidebar selection, no view is bound to it, and the user removes C
- **THEN** Scratch becomes the selection and shows its own tabs, the launcher offers Open folder for views that need a workspace, and after a reopen the layout does not refer to C

#### Scenario: Removal during a check
- **WHEN** the user removes workspace C while a check of C is still running
- **THEN** C stays removed, and the check's result is not shown

#### Scenario: Workspace still has bound panes
- **WHEN** the user tries to remove workspace A while a pane is bound to it, whether or not A's surface is selected
- **THEN** A is not removed, and the action states that the panes bound to A must be closed first
