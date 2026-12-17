# Spec Delta

## ADDED Requirements

### Requirement: A saved chat opens only in its own workspace
When a restored chat pane names a saved session that Kumiko cannot confirm started in the pane's workspace, the pane and the record SHALL be kept, and the pane SHALL show the session's saved folder and the reason. Its draft SHALL NOT be shown or changed there, and **Continue** SHALL NOT be offered. Closing such a pane SHALL NOT end or change what the session's own pane shows, its delegated-work views included. This SHALL hold on every restore. Kumiko SHALL NOT rebind the pane or the session.

#### Scenario: Pane and session name the same workspace
- **WHEN** Kumiko reopens with a chat pane bound to A whose saved session started in A and can otherwise be continued
- **THEN** the pane shows the session's draft and offers **Continue** as before

#### Scenario: Session of another workspace after the upgrade
- **WHEN** the previous layout holds a chat pane bound to A whose saved session started in B, and the user starts this build and reopens it once more
- **THEN** both times the pane is in A's surface and names B, no draft is shown, **Continue** is not offered, B's draft is unchanged, and other chats in A can be continued

#### Scenario: Session with no recorded workspace
- **WHEN** a chat pane bound to A names a saved session whose record holds a folder path but no workspace, before the upgrade and after a later reopen
- **THEN** both times the pane stays in A's surface with the saved path and the reason, no draft is shown, and **Continue** is not offered

#### Scenario: Mismatched pane beside the real chat
- **WHEN** a chat pane bound to A and one bound to B both name the same saved session, which started in B, in either pane order
- **THEN** B's pane has the composer with the session's draft and, when the session can otherwise be continued, offers **Continue**; A's has neither, and closing A's pane changes nothing in B's

#### Scenario: Mismatched pane closed beside a live child view
- **WHEN** an OMP session started in B is named by a pane in A and one in B, the user continues it in B, it opens a live child view, and the user closes A's pane
- **THEN** the child view stays open and keeps showing the child's updates

#### Scenario: Mismatched chat after a host restart
- **WHEN** a chat pane bound to A names a saved session that started in B, and the host is lost and restarted
- **THEN** the pane still names B, with no composer, no draft and no **Continue**

#### Scenario: Many saved chats in a folder with a long path
- **WHEN** Kumiko reopens with 96 chat panes bound to A, each naming its own saved session of A, A's path holds characters that grow when encoded, and one more pane bound to C names a session of A
- **THEN** every pane in A shows its draft, and offers **Continue** when its session can otherwise be continued, and the pane in C offers neither

## MODIFIED Requirements

### Requirement: Host loss marks sessions stopped or unknown
When the host is lost, every open chat pane SHALL show *Stopped or unknown*, never *Running* or *Idle*. Pending permission requests SHALL be shown unanswerable. After the host restarts, the panes SHALL show *Saved, not running*, with Continue for sessions whose record names the pane's workspace and can otherwise be continued.

#### Scenario: Host killed mid-turn
- **WHEN** the host is killed while a session runs a turn
- **THEN** the pane shows *Stopped or unknown* within the host-loss detection bound, and Send, Stop and the request options are disabled

#### Scenario: Restart host
- **WHEN** the user restarts the host after the loss, and the session's record names the pane's workspace and can otherwise be continued
- **THEN** the pane shows *Saved, not running* with Continue, and no adapter is running for it

### Requirement: An agent session starts in the selected workspace

Starting a Claude Code or Codex session SHALL require a workspace selected in the sidebar. The session SHALL run with that workspace's absolute path as its working directory, with no branch, worktree or copy created. In Scratch, the launcher SHALL ask the user to open or select a folder and SHALL start nothing. Source: direction execution-workspaces "Work begins in the selected checkout", D4; user decision 2026-10-31.

#### Scenario: Start in a checkout

- **WHEN** workspace A at `/home/u/src/app` is selected and the user chooses **Claude Code** from the + menu

- **THEN** a new tab opens holding a chat pane bound to A, and the adapter's session is created with working directory `/home/u/src/app`

#### Scenario: No workspace selected

- **WHEN** Scratch is selected and the user opens the + menu

- **THEN** **Claude Code** is marked as needing a workspace with Open folder offered, and no tab, process or session record is created

#### Scenario: Workspace unavailable

- **WHEN** the selected workspace's folder has been deleted and the user starts a Claude Code session in it

- **THEN** the start is refused with *workspace unavailable*, and no adapter process or session record is created

#### Scenario: Codex launcher

- **WHEN** workspace A is selected and the user chooses Codex from the + menu

- **THEN** a chat pane starts bound to A after a compatible profile is selected; an incompatible default opens the compatible picker and starts nothing

#### Scenario: Codex without a workspace

- **WHEN** Scratch is selected and the user chooses Codex

- **THEN** Open folder is offered and no process, tab or record is created

### Requirement: A session's execution target never changes
A session's target SHALL be its host and its workspace's absolute path and directory identity, fixed when the session is created. Sidebar selection, focusing another workspace, moving its pane or tab, and layout changes SHALL NOT change it. Moving work to another workspace SHALL need a new session. Source: ADR 0004 decision 3, D5, D28.

#### Scenario: Focus another workspace
- **WHEN** a session runs in workspace A and the user selects workspace B, then selects A again and sends the session a prompt
- **THEN** the switch itself sends the session nothing, the prompt goes to the same adapter session, whose working directory is still A's path, and the saved record still names A's path and identity

#### Scenario: Move the chat pane
- **WHEN** the user moves a running session's pane to a new tab and then into a split beside a terminal in the same workspace, and selects workspace B
- **THEN** the session keeps its process, native session id, transcript and target A, and nothing is sent to the adapter

#### Scenario: Folder replaced behind the workspace
- **WHEN** a saved session's workspace path now holds a different directory (another identity) and the user chooses Continue
- **THEN** Continue is refused with *resume unavailable: target changed*, and no adapter is started

### Requirement: Permission requests are answered only by an explicit choice
A supported permission request SHALL be shown in its chat with the tool call it concerns and its supported options, with their names. Claude and Codex SHALL show their offered options as before. OMP SHALL show only its supported one-shot choices. Only the user choosing an option, Stop, or closing the session SHALL answer a displayed request. Stop and close SHALL answer it as cancelled. Native withdrawal SHALL retire the card without answering. While it is pending the session status SHALL be *Waiting for approval*. Source: D37.

#### Scenario: Allow once
- **WHEN** the agent asks permission to run `npm test` with options Allow, Always allow and Reject, and the user chooses Allow
- **THEN** the adapter receives the selected option's id, the request is shown answered with Allow, and the status returns to *Running*

#### Scenario: Pane moved while a request is pending
- **WHEN** a request is pending in workspace A, and the user moves the pane to another tab, selects workspace B and then selects A again
- **THEN** A's sidebar entry shows *Waiting for approval* while B is selected, the request is still pending in the chat with its options after A is selected, and no answer has been sent

#### Scenario: Stop with a pending request
- **WHEN** the user presses Stop with a permission request pending
- **THEN** the adapter receives the request's answer as cancelled before or with the cancel, and the request is shown cancelled

#### Scenario: OMP withdraws a displayed approval
- **WHEN** OMP withdraws a pending approval or reports the end of the turn before the user answers
- **THEN** the host marks that exact request cancelled without a native reply, and a stale desktop answer cannot reach OMP or answer another request

#### Scenario: OMP permission action with no transcript credit
- **WHEN** the OMP session's event channel has no credit but its host event queue has room, and OMP raises an approval
- **THEN** the card and waiting state arrive on control. An admitted explicit reply or Stop is acknowledged there, and native turn completion is reported separately. If native input cannot admit the action, it returns busy without claiming it was sent.
