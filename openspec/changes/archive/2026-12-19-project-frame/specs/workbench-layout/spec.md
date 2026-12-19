## MODIFIED Requirements

### Requirement: The sidebar shows agent status for each workspace
Every visible workspace SHALL show its most urgent chat status: waiting for approval, failed, stopped, unknown or working. An idle root with running or uncertain delegated work SHALL count as working. Other idle, saved and ended chats show no status. Folded descendants contribute waiting and working indicators only; expanding restores individual statuses. The collapsed sidebar SHALL show pending approvals across all workspaces.

#### Scenario: Approval waits in a hidden surface
- **WHEN** B is selected and a chat in workspace A starts waiting for approval while another chat in A runs a turn
- **THEN** A's visible entry shows *Waiting for approval* and B stays selected

#### Scenario: Approval waits while the sidebar is collapsed
- **WHEN** the sidebar is collapsed, B is selected and a chat in workspace A starts waiting for approval
- **THEN** the expand control shows that a chat waits for approval, and shows it no longer once the request is answered

#### Scenario: Idle root with a running child
- **WHEN** B is selected and the only chat in workspace A has an idle root and a running child
- **THEN** A's visible entry shows that delegated work is running

#### Scenario: OMP activity cannot be ruled out
- **WHEN** the only chat in workspace A is an OMP session whose root is idle but whose work is not confirmed ended
- **THEN** A's visible entry shows that OMP may still be working

#### Scenario: Work ends
- **WHEN** the only working chat in workspace A becomes idle with no delegated work
- **THEN** A's entry shows no agent status

#### Scenario: Hidden failure
- **WHEN** a folded worktree's only chat fails
- **THEN** main does not inherit the failure and expanding reveals it on the worktree

## ADDED Requirements

### Requirement: The project frame follows the selected surface
Projects SHALL show the main checkout, foldable children and New worktree for eligible repositories. Scratch SHALL sit under Outside projects. A header above the tabs SHALL identify the selected row, its checkout branch when known and its chat activity. Keep the native themed Windows caption. Folding and hiding panels SHALL NOT change selection, focus history, bindings or process lifetime. Source: D56, D57, D59, D61.

#### Scenario: Fold the active child
- **WHEN** a linked checkout's folder row is selected and its project folds
- **THEN** its header still identifies project, checkout and relative folder, and the same tabs, focused pane and sessions remain active

#### Scenario: First launch
- **WHEN** there is no saved work
- **THEN** Scratch opens empty with its folder path and New terminal, Open folder is reachable, and no coding chat, branch, project panel or unbuilt mode appears there

#### Scenario: Unknown branch
- **WHEN** the selected checkout is detached or a repository check failed
- **THEN** the header shows the verified detached commit or the check problem, never a previous selection's branch

#### Scenario: Empty unavailable folder
- **WHEN** an unchecked saved folder has no tabs
- **THEN** New terminal and New agent chat are disabled with the reason, while the existing shell and chat launch choices remain reachable in available folders

#### Scenario: Plain, duplicate and unborn names
- **WHEN** the user switches from a plain folder to a same-named nested repository and then a repository with no commits
- **THEN** the header distinguishes the plain path without Git, the nested full path and containing project, and the unborn branch without offering worktree creation there

### Requirement: Waiting counts distinguish a row from its folded children
Rows and the selected header SHALL count outstanding chat requests once each alongside working status. A folded project SHALL distinguish its own requests from those in hidden descendants. The collapsed sidebar SHALL show the total. Count changes SHALL follow the live requests even off screen. Transcript text alone MUST NOT rebuild these controls. Source: D57, D60.

#### Scenario: Requests in several rows
- **WHEN** one request waits in main and two in hidden children including a folder row while another chat works
- **THEN** main shows one of its own and two hidden, working status remains visible, the selected header says **N waiting** for its own count and the collapsed sidebar shows three

#### Scenario: Host loss or chat failure
- **WHEN** a chat with pending requests fails, ends or loses its host
- **THEN** its retired requests disappear from header, row, folded and collapsed totals without an answer

#### Scenario: A request disappears
- **WHEN** a hidden request is withdrawn or answered and the chat streams more text
- **THEN** the corresponding totals drop once, zero marks clear and text alone causes no further frame rebuild

### Requirement: Each folder remembers its Sessions panel
The Sessions panel SHALL list only open chat panes of the selected surface with runtime, title and status. Selection SHALL focus the existing pane. Restore panel visibility per opened folder, even without tabs, and sidebar collapse across restarts. Below 1440 logical pixels use an icon strip to toggle Sessions. Do not list saved history or offer unbuilt panels. Source: D57, D59 and M2 change 10.

#### Scenario: Focus a split chat
- **WHEN** the user chooses one of two same-title chats in different panes
- **THEN** its own tab and pane gain focus without launching, resuming or duplicating a session

#### Scenario: Small window with mixed chat states
- **WHEN** Sessions opens beside the strip at 1024 × 640 with long names, ended chats and a missing runtime
- **THEN** the strip replaces the panel tab row, the header fits two lines with status intact, clipped names show on hover, and the list in tab order marks focus and explains unavailable chats while retaining ended panes

#### Scenario: Closed chat
- **WHEN** the listed chat closes before the action reaches it
- **THEN** the list drops the entry without focusing a different chat, and shows an empty message if none remain

#### Scenario: Independent panel state
- **WHEN** the user hides Sessions on empty A, leaves it visible on B, switches twice and reopens the app
- **THEN** A still hides Sessions and B shows its own list

#### Scenario: Left, right and both hidden
- **WHEN** the user hides the sidebar alone, the panel alone, then both, and restarts with both hidden
- **THEN** each hidden pane gives space to the centre, each can be restored independently and both remain hidden on restart

#### Scenario: Width boundary
- **WHEN** the width changes from 1440 to 1439 logical pixels and back
- **THEN** wide tabs give way to a Sessions icon that opens and closes one panel, and resizing alone neither forgets wide visibility nor changes the selected surface
