# workbench-layout Specification

## Purpose
Give Kumiko a project-optional desktop workbench: a Personal working set of tab groups and splits whose layout the host saves and restores, and whose tabs keep their workspace binding through any navigation or rearrangement (D7, D28, D30, D41, ADR 0004).

## Requirements

### Requirement: First launch opens Scratch without prompts
On a profile with no saved layout, Kumiko SHALL open Scratch with no tabs and the empty state. It MUST NOT ask for an account, project, repository, server or network connection first. Source: direction "Personal work does not require a project", D41, D57.

#### Scenario: Fresh profile
- **WHEN** the desktop starts on a profile with no store and the host connects
- **THEN** the workbench shows Scratch with no tabs, the empty state with **New terminal**, the tab strip's + menu, and an Open folder action, and no dialog or prompt is shown

#### Scenario: Host still reconciling
- **WHEN** the host reports that it is reconciling earlier processes at startup
- **THEN** the selected surface and its saved tabs are shown at once, and the reconciliation state is shown without blocking the workbench

### Requirement: A view's workspace binding never changes
A view's workspace binding SHALL be set when the view is created and kept for the view's whole life, including across save and restore. Focus changes, sidebar selection, splits, pane and tab closes, moves of panes and tabs, and sidebar collapse MUST NOT change it. A pane SHALL stay in the surface of the workspace it is bound to, or in Scratch when it is bound to none. A pane opened by a split SHALL take the split pane's binding. Source: ADR 0004 decision 3, D28.

#### Scenario: Binding after rearrangement and restore
- **WHEN** a pane bound to workspace A is moved to a new tab, that tab is moved into a split of another of A's tabs, workspace B is selected, and the app is quit and reopened
- **THEN** the restored pane is bound to workspace A and is in A's surface only

#### Scenario: A save that puts a pane in the wrong surface
- **WHEN** the host receives a save whose layout for workspace B holds a pane bound to workspace A
- **THEN** it refuses the whole save as `layout-invalid` and the stored layouts are unchanged

#### Scenario: Bound workspace becomes unavailable
- **WHEN** the directory of workspace A is missing when the app reopens
- **THEN** the pane stays bound to workspace A and shows the workspace as unavailable rather than rebinding to another workspace

### Requirement: The left sidebar collapses without changing work
The user SHALL be able to collapse and expand the left sidebar. The central area SHALL take its space, and tabs, panes, splits and focus MUST stay unchanged. The collapsed state SHALL be saved with the layout. Source: direction "Sidebars collapse independently without changing work" (left sidebar; the right sidebar arrives with its tools in M2).

#### Scenario: Collapse and expand
- **WHEN** the user collapses the left sidebar with a tab split into two panes open, then expands it again
- **THEN** the same tabs, panes, splits, active tab and focused pane are shown, and an expand control stays visible while collapsed

#### Scenario: Collapsed state survives reopen
- **WHEN** the user quits with the left sidebar collapsed and reopens the app
- **THEN** the sidebar is collapsed and its expand control is visible

### Requirement: Layout is saved through the host and restored on reopen
The desktop SHALL send each layout change to the host, which stores it in the local store. On reopen the workbench SHALL restore every surface: its tabs in order, each tab's split tree with its ratios and panes, each pane's view and binding, its active tab and each tab's focused pane. It SHALL also restore the sidebar selection and the sidebar state. A pane the user closed MUST NOT return. Source: direction "App reopening restores the open layout and saved session identities" (layout part), D7, D57.

#### Scenario: Quit and reopen
- **WHEN** the user arranges three tabs, one of them split into two panes, quits normally, and reopens Kumiko
- **THEN** the same tabs in the same order, split direction and ratio, panes, active tab and focused pane are shown

#### Scenario: Reopen with tabs in several surfaces
- **WHEN** workspaces A and B and Scratch each hold tabs, B is selected, and the user quits and reopens Kumiko
- **THEN** B is selected and shows its own tabs and active tab, and selecting A and then Scratch shows each one's tabs, splits and active tab as they were

#### Scenario: Closed tab stays closed
- **WHEN** the user closes a tab, quits and reopens
- **THEN** the closed tab and its panes are not in the restored layout

#### Scenario: Closed pane stays closed
- **WHEN** the user closes a pane, quits and reopens
- **THEN** the closed pane is not in the restored layout and its sibling holds its space

#### Scenario: Desktop killed after a change
- **WHEN** the desktop is killed after a layout change and its save period has passed
- **THEN** the next launch restores the layout including that change

#### Scenario: Desktop killed during continuous changes
- **WHEN** the user keeps changing the layout without pause, for example dragging a split for ten seconds, and the desktop is killed during the drag
- **THEN** the next launch restores a layout no older than the maximum save age before the kill, not the layout from before the drag began

### Requirement: A failed layout save is visible
When the host cannot store a layout, the workbench SHALL keep the current layout in memory and show that layout changes are not being saved, with the host's reason. It SHALL try again on the next change or on Retry, and clear the notice after a successful save.

#### Scenario: Store write fails
- **WHEN** the host reports a store error for a layout save
- **THEN** the workbench shows "Layout not saved" with the reason and a Retry action, and the arrangement on screen is unchanged

#### Scenario: Host does not answer a save
- **WHEN** the host accepts a layout save request but sends no answer within the save deadline
- **THEN** the workbench shows "Layout not saved" with a reason saying the host did not answer, and a later change or Retry sends a new save

#### Scenario: Retry succeeds
- **WHEN** the user chooses Retry after a failed save and the host stores the layout
- **THEN** the notice is cleared and a reopen restores that layout

### Requirement: A layout that cannot be restored is reported, not hidden
When a surface's saved layout fails validation, the workbench SHALL open that surface with no tabs and the empty state, and say which surface's tabs could not be read and why. Other surfaces SHALL open as saved. A pane holding a view of a kind this build does not know SHALL be kept in place as an *unsupported view*, and saved back unchanged.

#### Scenario: Invalid saved layout
- **WHEN** workspace A's stored layout fails validation at load and workspace B's is valid
- **THEN** A opens with no tabs and the empty state, a notice names A and the validation reason, B opens with its tabs, and both workspaces are still listed

#### Scenario: Focus names a missing tab or pane
- **WHEN** a surface's stored layout has an active tab that names no tab, a tab's focused pane is not in that tab, or the focus history names an unknown pane
- **THEN** the layout fails validation with that reason and is reported as a layout that cannot be restored

#### Scenario: Unknown view kind
- **WHEN** the saved layout holds a pane whose view kind this build does not support
- **THEN** that pane is shown in its place as an unsupported view naming the kind, it can be split, moved and closed like any other pane, and the next save keeps its view unchanged

### Requirement: The central area is a strip of tabs that contain panes
The central area SHALL show the selected surface as a strip of tabs. Each tab SHALL hold a split tree of panes, and each pane SHALL host exactly one view. The left sidebar, and any right sidebar, SHALL stay outside the tabs. A tab with one pane SHALL give its view the whole central area. View kinds are an open set: every kind SHALL be able to fill a tab or share a split tab with any other kind. Splits, moves and closes SHALL work the same for every kind. Source: user decision 2026-10-30.

#### Scenario: A terminal fills a tab
- **WHEN** the user opens a terminal in a new tab
- **THEN** the tab holds one pane, the terminal fills the whole central area, and the left sidebar stays beside the central area, unchanged

#### Scenario: Different view kinds side by side
- **WHEN** workspace A is selected, tab 1 holds a terminal bound to A, tab 2 holds the Workspace overview of workspace A, tab 1 is active, and the user moves tab 2 into a split to the right of tab 1
- **THEN** tab 1 shows the terminal and the Workspace overview side by side, each in its own pane, tab 2 is no longer in the strip, and the terminal keeps its shell and the overview stays bound to A

#### Scenario: A stored pane without a view
- **WHEN** the stored layout holds a pane with no view kind
- **THEN** the layout fails validation and is reported as a layout that cannot be restored, and no empty pane is shown

### Requirement: With no tabs, the central area shows an empty state
When the selected surface has no tab, the central area SHALL show a short message that no tab is open and one prominent **New terminal** button showing its keyboard shortcut. **New terminal** SHALL open a new tab holding one terminal pane with the default shell profile, bound to the workspace selected in the sidebar, or to no workspace in Scratch. The sidebars and the tab strip with its + menu SHALL stay visible. Source: user decision 2026-10-30.

#### Scenario: Close the last tab
- **WHEN** the user closes the only tab of the selected surface
- **THEN** no tab is active, the central area shows the empty-state message and **New terminal** with its shortcut, the tab strip's + menu stays available, and the sidebar and its selection are unchanged

#### Scenario: New terminal from the empty area
- **WHEN** no tab is open, workspace A is selected in the sidebar, and the user chooses **New terminal**
- **THEN** a new tab opens and is active, holding one terminal pane bound to A and running the default profile in A's directory

#### Scenario: Terminals unavailable
- **WHEN** no tab is open and the connected host does not support terminals
- **THEN** **New terminal** is shown disabled with the reason, and the + menu's other entries work

### Requirement: New terminal has a keyboard shortcut
**Ctrl+Shift+T** on Windows and Linux, and **Cmd+T** on macOS, SHALL open a new terminal tab as **New terminal** does, whether or not tabs are open. The workbench SHALL handle the shortcut before the focused view, so a focused terminal SHALL NOT receive it. Source: user decision 2026-10-30.

#### Scenario: Shortcut with no tabs
- **WHEN** no tab is open, workspace A is selected, and the user presses the shortcut
- **THEN** a new active tab opens holding one terminal pane bound to A, running the default profile

#### Scenario: Shortcut while a terminal is focused
- **WHEN** a terminal pane running a shell is focused and the user presses the shortcut
- **THEN** a new terminal tab opens and is active, and the focused shell receives no input from the key press

#### Scenario: Shortcut without terminals
- **WHEN** the connected host does not support terminals and the user presses the shortcut
- **THEN** no tab opens and the workbench shows the reason

### Requirement: Splitting a pane opens a shell beside it
**Split right** and **Split down** on a pane of any view kind SHALL put a new pane beside it in half its space, with no picker, running a terminal with the default shell profile bound to the split pane's workspace, or to none, and focus it. This terminal is the pane model's only kind-specific rule. A split refused before the pane is made SHALL leave the layout unchanged and say why; if the host refuses the terminal, the new pane SHALL stay with the reason and **Start shell**.

#### Scenario: Split a terminal right
- **WHEN** the user chooses **Split right** on a terminal pane bound to workspace A
- **THEN** a new terminal pane opens to its right, focused, running the default profile in A's directory, and the first terminal keeps its shell and output

#### Scenario: Split a workspace overview down
- **WHEN** the user chooses **Split down** on a pane showing the Workspace overview of workspace B
- **THEN** a terminal pane opens below it, running the default profile in B's directory, and the overview pane keeps its view and binding

#### Scenario: Split at the pane limit
- **WHEN** the tab already holds the maximum number of panes per tab, or the working set the maximum number of panes, and the user chooses **Split right**
- **THEN** no pane is created, the layout is unchanged, and the split action reports the limit

#### Scenario: Default profile unavailable
- **WHEN** the default shell profile is unavailable and the user chooses **Split down**
- **THEN** no pane is created, the layout is unchanged, and the workbench says the default profile is unavailable, naming it, with a way to choose a default

#### Scenario: Host without terminals
- **WHEN** the connected host does not support terminals
- **THEN** **Split right** and **Split down** are shown disabled with the reason

#### Scenario: Host refuses the new terminal
- **WHEN** the user chooses **Split right** on a pane and the host refuses to start the new terminal, for example at its terminal limit
- **THEN** the new pane stays beside the split pane, focused, showing the host's reason and **Start shell**, and the split pane is unchanged

### Requirement: Closing a pane gives its space to its sibling
Closing a pane SHALL give its space to its sibling; closing a tab's last pane SHALL close the tab. No empty pane or paneless tab SHALL exist. If the closed pane was focused, the sibling's first pane in tree order SHALL be focused. Closing the active tab SHALL activate the tab to its right, else to its left, with that tab's own focused pane, else no tab. Closing another tab SHALL change no focus. A failed close of a single pane SHALL leave the arrangement unchanged.

#### Scenario: Close one of two panes
- **WHEN** the user closes the focused right pane of a tab split into two panes
- **THEN** the left pane fills the tab, the split is gone, and the left pane is focused

#### Scenario: Close a pane in a nested split
- **WHEN** a tab holds pane A beside a split of B above C, and the user closes B
- **THEN** C takes B's space, A and the ratio of the outer split are unchanged

#### Scenario: Close the focused pane beside a split
- **WHEN** a tab holds pane A beside a split of B above C, A is focused, and the user closes A
- **THEN** the split of B above C fills the tab and B, the first pane of the sibling in tree order, is focused

#### Scenario: Close the last pane of the active tab
- **WHEN** three tabs are open, the middle one is active with one pane, and the user closes that pane
- **THEN** the tab closes, and the tab that was to its right becomes active with its own focused pane focused

#### Scenario: Close the rightmost active tab
- **WHEN** the active tab is the last tab in the strip and another tab is open, and the user closes it
- **THEN** the tab to its left becomes active with its own focused pane focused

#### Scenario: Close a tab that is not active
- **WHEN** tab 1 is active and the user closes tab 2
- **THEN** tab 2 and its panes are gone, and tab 1 stays active with the same focused pane

#### Scenario: A terminal close cannot be confirmed
- **WHEN** the user confirms closing a single terminal pane and the host reports that its cleanup could not be confirmed
- **THEN** the pane stays in place showing the error, and its split and sibling are unchanged

### Requirement: Panes and tabs move without changing their views
The user SHALL be able to move a pane to a new tab, and to move a whole tab into a split of the active tab, to the right or below. A move SHALL keep every view it moves, with its session, running process and workspace binding; it SHALL NOT start, stop or retarget anything. Moves SHALL work the same for every view kind. Source: direction "Tabs contain panes and rearranging preserves sessions" (amended from "Tab groups and splits remain independent", user decision 2026-10-30).

#### Scenario: Move a pane to a new tab
- **WHEN** the user chooses **Move to new tab** on a terminal pane running vim in a tab of three panes
- **THEN** a new tab right after the source tab holds that pane alone and is active, the source tab keeps the other two panes, and vim keeps running with its scrollback and binding

#### Scenario: Move a tab into a split
- **WHEN** tab 1 is active with two panes and the user chooses **Move into split below** on tab 2, which holds a Workspace overview bound to B
- **THEN** tab 1's area is split, its two panes above and the overview below, tab 2 is gone from the strip, the overview pane is focused and stays bound to B

#### Scenario: A shell exits cleanly around a move
- **WHEN** a terminal's shell exits with status 0 and complete output just before or just after its pane is moved
- **THEN** that pane is removed once, by its pane id, from wherever it then is, and no other pane is closed or moved

#### Scenario: Nothing to move
- **WHEN** a pane is the only pane of its tab, or a tab is the active tab
- **THEN** **Move to new tab** on that pane, or **Move into split** on that tab, is shown disabled

#### Scenario: Focus after moving a pane out
- **WHEN** a tab holds pane A beside a split of B above C, A is focused, and the user moves A to a new tab
- **THEN** the new tab holding A is active with A focused, and in the source tab B, the first pane of A's sibling in tree order, is focused

#### Scenario: Move a terminal that is starting or closing
- **WHEN** the user moves a terminal pane whose shell is still starting, or whose confirmed close is in progress, to a new tab
- **THEN** the starting terminal attaches in its new place, or the closing terminal finishes closing and its pane is removed, as if it had not moved

#### Scenario: Move at the pane limit
- **WHEN** moving tab 2 into a split of tab 1 would put more than the maximum number of panes per tab in tab 1
- **THEN** the move is refused with the limit stated, and both tabs are unchanged

### Requirement: The launcher opens terminals
The + menu SHALL offer **Terminal**, which opens a new tab holding one terminal pane with the default shell profile, bound to the workspace selected in the sidebar, or to none in Scratch, and a way to choose another profile. Every Terminal launch SHALL open a new terminal; it SHALL NOT focus an existing one.

#### Scenario: Open a terminal from the launcher
- **WHEN** workspace A is selected in the sidebar and the user chooses **Terminal** from the + menu
- **THEN** a new tab opens, active and focused, holding one terminal pane bound to A and running the default profile in A's directory

#### Scenario: Open a second terminal
- **WHEN** the user chooses **Terminal** again
- **THEN** a second tab with a new terminal opens, and the first terminal is unchanged

#### Scenario: Choose a profile
- **WHEN** the user opens the launcher's profile choice and picks fish
- **THEN** the new terminal pane runs fish

#### Scenario: Terminals unavailable
- **WHEN** the connected host does not support terminals
- **THEN** the **Terminal** entry is shown disabled with the reason, and the other launcher entries work

### Requirement: Terminal panes are saved with the layout
A terminal pane SHALL be saved in the layout with its workspace binding and profile identity, and SHALL NOT save its output, scrollback, running programs or command history.

#### Scenario: Save a layout with terminals
- **WHEN** the layout is saved with two terminal panes, one alone in a tab and one in a split beside a Workspace overview
- **THEN** the stored layout holds each terminal pane's tab, place in its split tree, workspace binding and profile identity, and no terminal output

#### Scenario: A build without terminal support reads a terminal pane
- **WHEN** a layout with terminal panes is opened by a build that does not know the terminal view kind
- **THEN** the terminal panes are kept in place as *unsupported view* and are not dropped on the next save

### Requirement: Closing a pane or tab checks for live work
Closing a pane or a tab SHALL first show one confirmation naming every view in it that warns: running agent sessions (agent-sessions) and busy or unknown-activity terminals (terminal-sessions). Cancel SHALL leave the pane or tab and its arrangement unchanged, except a pane whose shell exits on its own meanwhile. When some closes of a confirmed tab close fail, the closes that succeeded SHALL stay done, each failed pane SHALL stay with its error, and the tab SHALL stay while any pane remains.

#### Scenario: Close a tab holding live terminals
- **WHEN** the user closes a tab whose panes hold two terminals running programs and a Workspace overview
- **THEN** one confirmation names both terminals, and on confirm the tab closes and the terminals' processes end

#### Scenario: Cancel closing a tab
- **WHEN** the user closes a tab with a busy terminal and cancels the confirmation, and no shell in it exits while the confirmation is open
- **THEN** the tab, its panes, their split arrangement and ratios are unchanged, and the terminal keeps running

#### Scenario: Close a pane holding a live terminal
- **WHEN** the user closes a pane whose terminal runs a program
- **THEN** a confirmation names that terminal, and on confirm the pane closes and its sibling takes its space

#### Scenario: Tab with no live work
- **WHEN** the user closes a tab whose panes hold a Workspace overview, an ended terminal and a terminal at its shell prompt
- **THEN** the tab closes without a confirmation, and the idle shell is terminated

#### Scenario: Part of a tab close fails
- **WHEN** the user confirms closing a tab holding a Workspace overview and two busy terminals, and the host cannot confirm the cleanup of one terminal
- **THEN** the overview and the other terminal close and their space goes to the remaining pane, the failed terminal pane stays with the same identity and its error, and the tab stays open

### Requirement: A saved layout of the earlier format is discarded on upgrade
The first start on a store holding a layout of the earlier tab-group format SHALL discard that layout once and open the first-launch layout. The saved workspaces and every other stored record SHALL be kept. There are no released builds or users of the earlier format (user decision 2026-10-30), so no conversion and no notice is given.

#### Scenario: Earlier layout discarded on upgrade
- **WHEN** the store holds a format 1 layout with two split groups and three tabs, and the user starts this build
- **THEN** the workbench shows Scratch with no tabs and the empty state, as on first launch, with no restore notice, and the saved workspaces are still listed

#### Scenario: An earlier build meets the upgraded store
- **WHEN** a host that supports only the earlier store version starts on the upgraded store
- **THEN** it refuses the store as newer than supported without modifying it, and the desktop shows that error

#### Scenario: Upgrade interrupted
- **WHEN** the upgrade step fails before it completes, for example on a store write error
- **THEN** the store keeps its earlier version and content, the desktop shows the store error, and the next start runs the upgrade again

### Requirement: The tab strip has a labeled click launcher
The tab strip SHALL show a visible + control that opens, on click, a labeled menu of the view kinds this build supports. A view chosen there SHALL open in a new tab, bound to the workspace selected in the sidebar, or to no workspace in Scratch. Source: direction "The tab strip provides a labeled click launcher" (amended from "Each tab group provides a labeled click launcher", user decision 2026-10-30), D30.

#### Scenario: Open a view in a new tab
- **WHEN** workspace B is selected in the sidebar, workspace A's surface also holds tabs, and the user clicks + and chooses Workspace overview
- **THEN** a new tab opens in B's surface, active, holding the Workspace overview bound to B, and A's tabs are unchanged

#### Scenario: Launcher with no workspace selected
- **WHEN** Scratch is selected in the sidebar and the user opens +
- **THEN** the menu shows the view kinds, marks each one that needs a workspace as needing one with Open folder offered, and creates no tab for such a kind until a workspace is chosen; **Terminal** is offered without one

#### Scenario: Pane limit reached
- **WHEN** the working set already holds the maximum number of panes and the user chooses a view kind from +
- **THEN** no tab is created and the launcher reports the limit

### Requirement: Opening an open item focuses its pane
Opening an item that already has a pane in the working set SHALL focus that pane, activating whichever tab holds it, rather than create a second view. Source: direction "Opening an existing item focuses it by default".

#### Scenario: Overview already open in another tab
- **WHEN** the Workspace overview of workspace A is open in a pane of tab 1, tab 2 is active, and the user opens the Workspace overview of A
- **THEN** tab 1 becomes active with that pane focused, and the number of tabs and panes is unchanged

#### Scenario: Item's pane was closed
- **WHEN** the user closed the pane holding the Workspace overview of workspace A and then opens it again
- **THEN** a new tab holding a new overview pane for A opens

### Requirement: The launcher starts each agent with its default profile

There is one default profile per agent that has been configured, not a default agent for the workbench.

The + menu SHALL offer one entry per supported agent (Claude Code, Codex, OMP, and any kind added later). Each entry SHALL name the profile it will start, and choosing it SHALL open a new tab with one chat pane bound to the selected workspace and start a new session with that agent's default profile, with no prompt. Every launch SHALL start a new session; it SHALL NOT focus an existing one. Source: owner, Itsaplan item 540.

#### Scenario: Open Claude Code from the launcher

- **WHEN** workspace A is selected and the user chooses **Claude Code** from the + menu

- **THEN** a new tab opens, active and focused, holding one chat pane bound to A showing *Starting*

#### Scenario: Codex starts its own default in one click

- **WHEN** workspace A is selected, the Claude Code default is `Claude Code (built-in)`, the Codex default is `codex-work`, and the user chooses **Codex**

- **THEN** no dialog opens, and a new tab starts a Codex session with `codex-work`

#### Scenario: The entry names the default

- **WHEN** the user opens the + menu and the Codex default is `codex-work`

- **THEN** the **Codex** entry shows `codex-work` as the profile it will start

#### Scenario: Second session in the same workspace

- **WHEN** a session already runs in A and the user chooses **Claude Code** again

- **THEN** a second tab with a new session opens, and the first session is unchanged

#### Scenario: No runtime profile

- **WHEN** no OMP profile exists and the user chooses **OMP**

- **THEN** no tab opens, and the user is asked to add an OMP profile, naming how to install OMP; **Add OMP profile** opens the profile editor with runtime kind OMP

#### Scenario: Default names a missing profile

- **WHEN** the Codex default `codex-nightly` no longer exists, `Codex (built-in)` is detected, and the user chooses **Codex**

- **THEN** the entry has shown the default as missing, no tab opens yet, and a picker lists only Codex profiles with a message naming `codex-nightly`, and with **Make it the default for Codex** ticked; picking one starts it and, with the box left ticked, makes it the Codex default

#### Scenario: Missing default and no other profile of that agent

- **WHEN** the OMP default `omp-dev` was removed, no other OMP profile exists, and the user chooses **OMP**

- **THEN** no tab opens, and the user is told that `omp-dev` no longer exists and asked to add an OMP profile; the editor opens with kind OMP and **Make it the default for OMP** ticked, and a profile saved with the box cleared does not become the OMP default

### Requirement: Chat panes are saved with the layout
A chat pane SHALL be saved in the layout with its workspace binding and its Kumiko session id, and nothing from the conversation. On reopen it SHALL be restored in its tab and split position. A pane whose session started but has no saved record yet SHALL be restored as *Ended* with New session.

#### Scenario: Reopen a split with a chat and a terminal
- **WHEN** a tab holds a chat pane beside a terminal pane and the user quits and reopens Kumiko
- **THEN** the tab has the same split and ratio, the chat pane shows *Saved, not running* for the same session id, and the terminal shows *ended, not restored*

#### Scenario: Pane state holds no conversation text
- **WHEN** a chat pane's session exchanged prompts and replies and the layout is saved
- **THEN** the saved pane holds the session id and display state only, and no prompt or reply text

#### Scenario: Session never got a record
- **WHEN** the app is killed while a chat pane is still *Starting*, and it is reopened
- **THEN** the pane shows *Ended* with New session and no Continue

### Requirement: Each workspace has its own surface
Every saved workspace SHALL have its own surface: its tabs, splits, active tab and focused pane. Scratch SHALL be the surface for views bound to no workspace. Selecting a workspace or Scratch in the sidebar SHALL show its surface as it was left, and the central area SHALL show only that surface's tabs. Source: D57.

#### Scenario: Switch between two workspaces
- **WHEN** workspace A shows tab 2 of three with its right pane focused, and the user selects workspace B and then A again
- **THEN** B's own tabs are shown while B is selected, and A then shows tab 2 with its right pane focused and the same splits and ratios

#### Scenario: Workspace with no tabs
- **WHEN** the user selects workspace C, whose surface has no tab, while A's surface holds tabs
- **THEN** the empty state is shown with no tab in the strip, and A's tabs are unchanged

#### Scenario: Workspace folder is missing
- **WHEN** the user selects workspace A while it is shown as *unavailable*
- **THEN** A's own tabs are shown as they were left, each bound to A, and no other workspace's tab is shown

### Requirement: Switching surfaces stops and retargets nothing
Selecting another surface SHALL NOT stop, start, duplicate or retarget any session, shell or draft in the surface that goes out of view. A hidden surface SHALL keep receiving output and state changes, and changes to its panes SHALL be saved. Source: D57.

#### Scenario: Agent works in a hidden surface
- **WHEN** a chat runs a turn in workspace A, the user selects B, and the turn ends while B is shown
- **THEN** B stays shown, nothing was sent to A's session, and selecting A shows the finished turn in its place

#### Scenario: Shell runs in a hidden surface
- **WHEN** a terminal in workspace A prints output while B is selected, and the user selects A again
- **THEN** the same shell is running and its terminal shows the output printed meanwhile

#### Scenario: Shell exits in a hidden surface
- **WHEN** a shell in workspace A exits with status 0 and complete output while B is selected
- **THEN** only that pane is removed from A's surface, and B's tabs, active tab and focused pane are unchanged

### Requirement: A launch finishes in the surface it started from
A terminal or agent launch SHALL bind to the surface that was selected, or that held the split pane, when the user started it. Selecting another surface before the launch finishes SHALL NOT change where its pane opens or the folder it runs in, and the finished launch SHALL NOT change the selection.

#### Scenario: Switch while a terminal launch is under way
- **WHEN** the user chooses **New terminal** in workspace A and selects B before the host lists the shell profiles
- **THEN** the terminal's tab opens in A's surface with its shell in A's directory, and B stays selected with its tabs unchanged

#### Scenario: Switch while choosing a profile
- **WHEN** the profile choice opened from Scratch is showing and the selection changes to A before the user picks a profile
- **THEN** the terminal opens in Scratch, not in A

#### Scenario: Switch while an agent launch is under way
- **WHEN** the user starts a Claude Code chat in workspace A and selects B before the host answers with the agent profiles
- **THEN** the chat opens in A's surface and runs in A's directory, and B stays selected with its tabs and focused pane unchanged

#### Scenario: Switch before a launch needs a profile choice
- **WHEN** the default shell profile is missing, the user chooses **New terminal** in the empty surface of A, and selects B, which has tabs, before the host lists the profiles
- **THEN** the profile choice is shown over B, and the chosen profile opens the terminal in A's surface

#### Scenario: Workspace removed during a launch
- **WHEN** workspace A is removed while a launch that started in A waits for the profile list
- **THEN** no pane opens, no process starts, and the workbench says that the launch failed

### Requirement: A close warning names its folder and closes only its own panes
A warning before closing a pane or tab SHALL name the workspace, or Scratch, of each pane it lists, with the path when another workspace or Scratch has the same name. Confirming SHALL act only on the panes the close was asked for, whichever surface is selected when the warning appears or is confirmed. The warning SHALL appear even when the tab that asked for it is no longer shown. The close SHALL NOT change the selection.

#### Scenario: Switch before the close warning appears
- **WHEN** workspaces A and B each hold a terminal of the same profile running vim, the user closes A's terminal, selects B before the host answers with the activity, and confirms the warning that then appears
- **THEN** the warning names A, A's shell ends and its pane is removed, B's terminal keeps running, and B stays selected

#### Scenario: Cancel after a switch
- **WHEN** the same warning appears over B and the user chooses Cancel
- **THEN** both terminals keep running and no pane is removed

#### Scenario: Busy tab closed, then an empty folder selected
- **WHEN** the user closes a tab in A whose terminal runs vim and selects C, whose surface has no tab, before the host answers with the activity
- **THEN** the warning appears over C's empty state and names A, and confirming ends A's shell and removes the tab from A's surface

### Requirement: A close ends only the shell or chat it checked
Confirming a close SHALL act on each pane only while it holds the shell or chat whose activity was checked for that close. A pane that holds another shell or run by then SHALL stay open, and that shell or run SHALL keep going. Source: ADR 0014 decision 7.

#### Scenario: Shell replaced before the warning is confirmed
- **WHEN** the user closes A's terminal while it runs vim, its shell exits with an error before the host answers with the activity, the user chooses **Start shell** in that pane and selects B, and then confirms the warning about vim
- **THEN** the new shell keeps running, its pane stays in A's surface, and B stays selected

#### Scenario: Chat run again before the warning is confirmed
- **WHEN** the user closes a tab in A holding a terminal that runs vim and a chat whose run ends with an error before the warning appears, and the user continues the chat and then confirms the warning
- **THEN** the terminal's shell ends, the continued chat keeps running, and its pane stays

### Requirement: A workbench too large to load holds folders back
When the stored surfaces and the saved workspaces together would not fit one load answer, the host SHALL hold back stored surfaces, last in load order first, until the answer fits. A held-back surface SHALL be treated as unreadable, with the reason that it is too large to load. No path SHALL be shortened, and no workspace or session record removed. Source: D4.

#### Scenario: Workspace list inherited from the previous version
- **WHEN** the previous store holds saved workspaces with long paths of characters that grow when encoded, and tabs that together with that list would not fit one load answer after the upgrade
- **THEN** the workbench opens, the surfaces that fit show their tabs, a notice names each held-back folder and the reason, every workspace is listed with its whole path, and each held-back layout is unchanged in the store

#### Scenario: A folder opened later makes the next load too large
- **WHEN** the saved workspaces have such paths, the user opens one more such folder, and Kumiko is reopened
- **THEN** the folder is listed with its whole path, the last stored surface in load order that does not fit is held back with the notice, and the other surfaces show their tabs

### Requirement: The pane limit covers every surface together
All surfaces together form the working set. The maximum number of panes SHALL apply to the working set, not to each surface. An action that would pass it SHALL be refused with the limit stated and change no surface.

#### Scenario: Limit reached by panes in several surfaces
- **WHEN** A, B and Scratch together hold the maximum number of panes and the user opens a terminal in A
- **THEN** no pane or tab is created in any surface, and the limit is stated

#### Scenario: Stored size limit reached before the pane limit
- **WHEN** a change makes the tabs of all surfaces together larger than the host stores, with fewer panes than the maximum
- **THEN** the change stays on screen, the workbench says that the layout is not saved and why, the last stored layouts are unchanged, and saving succeeds once the user closes enough panes

#### Scenario: Room after a close
- **WHEN** the working set is at the limit, the user closes a pane in B and then opens a terminal in A
- **THEN** the terminal opens in A

### Requirement: An unreadable surface keeps its stored layout
A surface's stored layout that cannot be read SHALL stay stored until a save that holds a tab of that surface succeeds, or its workspace is removed. Until then it SHALL stay out of every later start, with the same reason shown. Saves of other surfaces SHALL NOT change it. Amends ADR 0009 decision 6.

#### Scenario: Work elsewhere keeps the unreadable layout
- **WHEN** A's stored layout cannot be read and the user opens tabs in B only, then quits and reopens Kumiko
- **THEN** B's tabs are restored, A's stored layout is unchanged, and the notice about A is shown again

#### Scenario: Tab opened and closed before a save
- **WHEN** A's stored layout cannot be read, and the user opens a tab in A and closes it before any save is sent
- **THEN** A's stored layout is unchanged

#### Scenario: Tab saved in the unreadable surface
- **WHEN** A's stored layout cannot be read, the user opens a tab in A and the save succeeds
- **THEN** A's stored layout holds that tab, and no notice about A is shown on the next start

### Requirement: Stored surfaces that conflict open one at a time
On load, Scratch SHALL be read first, then the workspaces in list order. A surface that holds a pane of another workspace, repeats an id already read, or passes a limit together with those already read SHALL be treated as unreadable. The surfaces already read SHALL stay usable and SHALL be saved as usual.

#### Scenario: Two surfaces hold the same pane id
- **WHEN** the stored layouts of A and B each hold a pane with the same id, A is listed first, and Scratch is valid
- **THEN** A and Scratch open with their tabs, B opens with no tabs and a notice that names it and the reason, B's stored layout is unchanged, and a later change in A is saved

#### Scenario: A rejected surface never displaces a good one
- **WHEN** A holds 69 panes, B 60 and C 59, so A and C open and B does not, and the user closes one pane in A, saves and reopens Kumiko
- **THEN** A opens with 68 panes and C with 59, B is still reported, and B's stored layout is unchanged

#### Scenario: A layout stored under the wrong workspace
- **WHEN** B's stored layout holds a pane bound to A
- **THEN** B opens with no tabs and a notice that names it, and that pane is shown in no surface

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

### Requirement: An upgrade moves saved tabs to their workspaces
The first start of this build on a store of the previous version SHALL move each saved pane to the surface of the saved workspace it is bound to, and each pane bound to none to Scratch. It SHALL keep the pane's id, view, state and binding, the tab order, and the sidebar selection and state. It SHALL need no access to the folders. Source: D56, D57, ADR 0009 decision 2.

#### Scenario: Upgrade tabs of two workspaces
- **WHEN** the saved layout holds a tab with a split of two panes bound to A, a tab bound to B and a tab bound to none, and the user starts this build
- **THEN** A's surface holds the split tab, B's holds its tab and Scratch holds the third, each pane with the same id, state and binding, and the split keeps its direction and ratio

#### Scenario: Active tab after the upgrade
- **WHEN** the previously active tab was bound to B, and the most recently used pane bound to A was in A's second tab
- **THEN** B's active tab is the previously active one, and A's active tab is its second one

#### Scenario: Folder missing at upgrade
- **WHEN** workspace A's folder cannot be reached when the upgrade runs
- **THEN** A's panes move to A's surface with their bindings, A is shown as *unavailable*, and no pane moves to another workspace

#### Scenario: Unknown view kind at upgrade
- **WHEN** a saved pane bound to B has a view kind that this build does not know
- **THEN** it is in B's surface with the same kind, item and state, shown as an unsupported view

#### Scenario: No saved layout
- **WHEN** the store holds no saved layout, or the format 1 layout it held is discarded by an earlier upgrade step
- **THEN** every surface opens with no tabs, the selection is Scratch, and no message about saved tabs is shown

#### Scenario: Upgrade interrupted
- **WHEN** the upgrade fails or the host is killed before it completes
- **THEN** the store keeps its previous version and layout, and the next start runs the upgrade again

### Requirement: An upgrade splits tabs that mix workspaces
A saved tab whose panes belong to several surfaces SHALL become one tab in each of those surfaces. Each new tab SHALL hold only its own panes, in their relative split arrangement. No pane SHALL be duplicated or bound to another workspace, and every pane bound to a saved workspace or to none SHALL be kept. Source: D56.

#### Scenario: A mixed tab with a nested split
- **WHEN** a tab holds pane P1 bound to A beside a split of P2 bound to B above P3 bound to A, and the upgrade runs
- **THEN** A's surface holds one tab with P1 beside P3, B's surface holds one tab with P2 alone, and each of the three panes exists once

#### Scenario: A mixed tab with panes outside any workspace
- **WHEN** a tab holds a terminal bound to none beside a chat bound to A whose folder is missing
- **THEN** Scratch holds one tab with the terminal, and A's surface holds one tab with the chat and the same session id

#### Scenario: A split that survives in three surfaces
- **WHEN** a tab is split into two halves, and each half holds a split of panes bound to A, B and C, and the upgrade runs
- **THEN** A, B and C each hold one tab with their two panes in the same arrangement, and every tab, split and pane id is used once across all surfaces

#### Scenario: Focus in a mixed tab
- **WHEN** the focused pane of a mixed tab belongs to B
- **THEN** B's new tab focuses that pane, and each other new tab focuses its own most recently used pane, or its first pane when none was used

### Requirement: The upgrade says where the tabs went
When the upgrade puts a tab in a surface other than the selected one, the workbench SHALL show once that tabs now belong to their folders, how many tabs were split if any were, and that nothing was closed. When a pane was left out, the message SHALL give the number left out and SHALL NOT say that nothing was closed. The message SHALL stay across restarts until the user dismisses it.

#### Scenario: Tabs moved
- **WHEN** the upgrade split two tabs and the user starts this build
- **THEN** the message is shown with the number two, and after the user dismisses it and reopens Kumiko it is not shown

#### Scenario: Tabs moved without a split
- **WHEN** the previous layout holds one tab bound to A and one bound to B, A is selected, and the user starts this build
- **THEN** the message says that tabs now belong to their folders and that nothing was closed, and it names no number of split tabs

#### Scenario: Tabs moved and a pane was left out
- **WHEN** the previous layout holds a tab bound to A, a tab bound to B and a chat bound to a workspace that is not saved, and A is selected
- **THEN** one message says that tabs now belong to their folders, that one pane was left out and that the old copy is kept, and it does not say that nothing was closed

#### Scenario: Quit before reading the message
- **WHEN** the message is shown and the user quits without dismissing it
- **THEN** it is shown again on the next start

#### Scenario: Nothing moved out of view
- **WHEN** every saved tab belongs to the selected surface, or no tab was saved
- **THEN** no message is shown

### Requirement: An upgrade keeps a layout it cannot read
When the previous layout cannot be read, the upgrade SHALL still complete, open every surface with no tabs, and say that the saved tabs could not be read and why. The upgrade SHALL always leave the previous layout unchanged in the store. Saved workspaces and session records SHALL be kept.

#### Scenario: Previous layout cannot be read
- **WHEN** the previous layout is damaged
- **THEN** Scratch is shown with no tabs, a notice states the reason and that the old copy is kept, and the workspaces and saved conversations are still there

#### Scenario: Previous layout kept after later saves
- **WHEN** the upgrade has run, with a readable or an unreadable layout, and the user then opens tabs that are saved
- **THEN** the store still holds the previous layout exactly as it was before the upgrade

### Requirement: An upgrade leaves out only panes with no saved workspace
When the previous layout can be read but a pane is bound to a workspace that is not saved, the upgrade SHALL move every other pane, leave that pane out of every surface, and say how many panes it left out. It SHALL NOT bind the pane to another workspace.

#### Scenario: One pane names an unknown workspace
- **WHEN** the previous layout holds ten panes bound to saved workspaces and one bound to a workspace that is not saved
- **THEN** the ten panes are in their workspaces' surfaces, the eleventh is in none, and a notice says that one pane was left out and that the old copy is kept

#### Scenario: Every pane names an unknown workspace
- **WHEN** every pane of the previous layout is bound to a workspace that is not saved
- **THEN** every surface opens with no tabs, and the notice gives the number of panes left out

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
The Sessions panel SHALL list only open chat panes of the selected surface with runtime, title and status. Selection SHALL focus the existing pane. Restore panel visibility per opened folder, even without tabs, and sidebar collapse across restarts. When Sessions does not fit beside the centre, use an icon rail to open it over the centre; when it fits, show no rail. Do not list saved history or offer unbuilt panels. Source: D57, D59 as amended by ADR 0024, M2 change 10 and M2-F6.

#### Scenario: Focus a split chat
- **WHEN** the user chooses one of two same-title chats in different panes
- **THEN** its own tab and pane gain focus without launching, resuming or duplicating a session

#### Scenario: Small window with mixed chat states
- **WHEN** Sessions opens from its rail over the centre at 1024 × 640 with long names, ended chats and a missing runtime
- **THEN** the header fits two lines with status intact, clipped names show on hover, and the list in tab order marks focus and explains unavailable chats while retaining ended panes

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
- **WHEN** with default widths the window changes from 1040 to 1039 logical pixels and back
- **THEN** Sessions beside the centre gives way to its rail and returns, and resizing alone neither forgets the folder's visibility nor changes the selected surface

#### Scenario: No rail beside an open panel
- **WHEN** the window is 1266 × 710 and Sessions is visible
- **THEN** Sessions shows beside the centre and no Sessions rail is shown

### Requirement: Another profile starts once from one picker

**Start with another profile...** SHALL list all launchable profiles of supported agents, grouped by agent, with each default marked; edits kept for a built-in that is not detected SHALL NOT be listed. A pick SHALL start once in a new tab; Cancel SHALL open no tab. One-off starts from either the picker or the Agents section of Settings SHALL NOT move the default. Only the picker's **Make it the default**, initially unticked here, or the Agents section's **Set default** SHALL move it. The picker SHALL offer **Add profile**, which opens Settings at a new profile form for that agent.

#### Scenario: Start a non-default profile once

- **WHEN** the Codex default is `codex-work` and the user picks `codex-personal` with the box unticked

- **THEN** a Codex session starts with `codex-personal` in a new tab, and the Codex default is still `codex-work`

#### Scenario: Pick and make default

- **WHEN** the user picks `claude-opus-long` and ticks **Make it the default**

- **THEN** the session starts with `claude-opus-long` and it becomes the Claude Code default; the other agents' defaults are unchanged

#### Scenario: The picked profile was removed meanwhile

- **WHEN** the picker is open and `codex-personal` is removed before the user picks it

- **THEN** no session starts with another profile, and the user is told that `codex-personal` no longer exists

#### Scenario: Storing the default fails for a valid pick

- **WHEN** the user picks the Codex profile `codex-personal` with **Make it the default** ticked, `codex-personal` still exists, and the host fails to store the default

- **THEN** the session still starts with `codex-personal`, the default is unchanged, and the failure is shown with its reason

#### Scenario: The pick is no longer valid when setting the default

- **WHEN** the user picks the Codex row `work` with **Make it the default** ticked, and `work` has since been removed or now belongs to another agent

- **THEN** the default is refused, no default changes, no session starts, the user is told `work` is no longer a Codex profile, and the profiles are listed again

#### Scenario: Removed after the default is stored, before the start

- **WHEN** the user picks `codex-personal` with the box ticked, the host stores it as the Codex default, and `codex-personal` is removed before the start request

- **THEN** the start is refused because the profile no longer exists, no other profile starts, and the Codex default is reported missing

#### Scenario: Default stored but the list after it fails

- **WHEN** the user ticks **Make it the default**, the host stores it and answers with the list, and a later profile list request fails

- **THEN** the picked profile starts, the labels show the new default from the host's answer, and the failed list leaves them in place

#### Scenario: The host is lost while making it the default

- **WHEN** the user ticks **Make it the default** and the host connection is lost before the answer

- **THEN** no session starts, host lost is shown, nothing is retried by itself, and the next successful list shows whichever default the host has

#### Scenario: Keyboard use

- **WHEN** the picker is open and the user presses Down twice, Space, then Enter

- **THEN** focus moves to the third profile, **Make it the default** is ticked, and that profile starts with the box's value applied

#### Scenario: Continue after the default is stored but the list fails

- **WHEN** Continue opens the picker for a saved Codex chat, the user picks `codex-work` with the box ticked, the host stores it and answers with the list, and a later list request fails

- **THEN** the same native thread continues once with `codex-work`, and the labels show the new default from the host's answer

#### Scenario: Continue asks for a profile

- **WHEN** the user chooses Continue on a saved Codex chat whose profile was removed and whose Codex default is missing, then picks `codex-work` with **Make it the default** ticked

- **THEN** the picker lists only Codex profiles, the same native thread continues in the same pane with `codex-work`, and `codex-work` becomes the Codex default; cancelling instead leaves the pane saved, with nothing started

### Requirement: An empty folder offers each agent's start button

When a folder's surface has no tab, the empty state SHALL show one button per supported agent beside **New terminal**. Each button SHALL name the agent's default profile, as last listed by the host, and start it as the + menu's agent entry does. Before the first successful list on a host connection, a button SHALL show no profile name and still work. A failed later list SHALL keep the names last shown, and a lost host connection SHALL discard them. An agent without a profile SHALL still show its button, which leads to adding a profile.

#### Scenario: Start Codex from an empty folder

- **WHEN** folder A has no tab, the Codex default is `codex-work`, and the user clicks **Codex**

- **THEN** a new tab in A starts a Codex session with `codex-work`

#### Scenario: Agent with no profile

- **WHEN** no OMP profile exists and the user clicks **OMP** in the empty state

- **THEN** no tab opens, and the user is asked to add an OMP profile

#### Scenario: Labels before the first list

- **WHEN** the host has just connected, the desktop has not yet received a profile list, and folder A has no tab

- **THEN** each agent button shows its agent name without a profile name, a list is requested, and the buttons show the default names once it arrives, without any user action

#### Scenario: Listing fails

- **WHEN** the first profile list request after the host connected fails

- **THEN** the buttons show no profile name, clicking **Codex** lists again and starts the Codex default, and a failure of that list is shown as *Could not list runtime profiles* with nothing started

#### Scenario: A later list fails

- **WHEN** the buttons show `codex-work` from a successful list, and a later list request fails

- **THEN** the buttons keep showing `codex-work`, the failure is shown, and a click whose launch-time list fails starts nothing

#### Scenario: Host connection lost

- **WHEN** the host connection is lost and a new host connects

- **THEN** the buttons show no profile name until the new connection's first list arrives

#### Scenario: Scratch shows no agent buttons

- **WHEN** Scratch is selected and has no tab

- **THEN** the empty state shows **New terminal** and no agent button

### Requirement: Profiles of an unsupported kind are read-only

A group for a kind this version does not support SHALL say it cannot run that kind and offer only **Copy as new profile** and **Remove**. It SHALL NOT claim a default or offer **Start** or **Set default**, and the picker and launcher SHALL NOT list its profiles.

#### Scenario: Profile of an unsupported kind

- **WHEN** a profile `agy-old` of kind `agy`, stored by an earlier version and stored as the `agy` default, is listed by a host that supports only `claude-code`, `codex` and `omp`

- **THEN** an `agy` group shows `agy-old` with **Copy as new profile** and **Remove** only, says this version cannot run `agy`, and the stored `agy` default is unchanged

### Requirement: A failed start offers another profile of the same agent

On a failed start, the pane SHALL show the reason and offer **Start with another profile...** scoped to the same agent, and **Edit profile**, which opens the profile in Settings. Only `settings-unqualified`, emitted for a new Claude Code start without settings evidence, SHALL offer **Start anyway** (C18). Nothing SHALL start without a pick. The chosen profile SHALL start in the failed pane, not a new tab, and SHALL NOT move the default unless **Make it the default** is ticked.

#### Scenario: Default Codex executable is gone

- **WHEN** the Codex default's executable `C:\tools\codex-old\codex.exe` does not exist and the user chooses **Codex**

- **THEN** the new pane shows *Failed* with *executable not found* naming that path, and offers **Start with another profile...**

#### Scenario: Another profile in the same pane

- **WHEN** the user chooses **Start with another profile...** in that failed pane and picks `Codex (built-in)`

- **THEN** the session starts with `Codex (built-in)` in the same pane, no other tab opens, and the Codex default is unchanged

#### Scenario: The user cancels

- **WHEN** the user cancels the picker opened from the failed pane

- **THEN** the pane stays *Failed* with the same reason, and no process starts

#### Scenario: Unqualified Claude Code adapter

- **WHEN** a Claude Code start is refused because adapter 0.80.0 is not qualified for settings

- **THEN** the pane shows the reason naming 0.80.0 and offers **Start anyway**, **Start with another profile...** and **Edit profile**

#### Scenario: Start anyway in the same pane

- **WHEN** the user chooses **Start anyway** in that pane

- **THEN** the session starts in the same pane on the adapter's own settings, and no other tab opens

#### Scenario: Edit a built-in from a failed pane

- **WHEN** a start of `OMP (built-in)` failed because its version is below the settings minimum and the user chooses **Edit profile**

- **THEN** Settings opens with the `OMP (built-in)` form shown, and **Start anyway** is not offered

#### Scenario: Qualified adapter fails its settings

- **WHEN** a Claude Code start with a qualified adapter fails because the adapter refused the model

- **THEN** the pane names the model and offers **Start with another profile...** and **Edit profile**, without **Start anyway**

#### Scenario: Continue fails its settings

- **WHEN** Continue of a saved Claude Code chat fails because its effort was refused

- **THEN** the pane shows the failure without **Start anyway**

### Requirement: Side panels resize from their inner edge
Projects and Sessions SHALL resize from a 6 px edge target inside the panel, next to the centre, with the column-resize cursor and a hover line. Projects SHALL stay within 200 to 480 px and Sessions within 240 to 560 px, and the centre MUST keep at least 600 px. A drag SHALL stop at the edge's current maximum and MUST NOT narrow the other panel; a squeezed one SHALL grow back toward its saved width. A double-click SHALL reset the default width. Source: Ormy item 542, drawing of 2026-12-19.

#### Scenario: Drag the sidebar wider
- **WHEN** the window is 1920 px wide and the user drags the Projects edge from 272 to 360 px
- **THEN** Projects shows at 360 px, the centre narrows by 88 px, and tabs, panes, focus and the selected folder are unchanged

#### Scenario: Pointer over an edge
- **WHEN** the pointer rests within 6 px of the Projects or the Sessions edge, inside the panel
- **THEN** the cursor is the column-resize cursor and the edge shows its hover line; away from the edge neither shows

#### Scenario: Drag stopped by the centre minimum
- **WHEN** the window is 1440 px wide with Projects at 272 and the user drags the Sessions edge as far as it goes
- **THEN** Sessions stops at 560 px, its maximum; in a 1300 px window with Projects at 272 the same drag stops at 428 px, where the centre has exactly 600

#### Scenario: Drag does not push the other panel
- **WHEN** the window is 1300 px wide with Projects at 272 and Sessions at 340, and the user drags the Projects edge to 480 px or presses End on it
- **THEN** Projects stops at 360 px, Sessions stays at 340 px and the centre has exactly 600; the same holds the other way round for the Sessions edge

#### Scenario: Squeezed panel grows back during a drag
- **WHEN** Projects is saved at 400 and Sessions at 500 in an 1100 px window, so they show 260 and 240, and the user drags the Projects edge to 220 px
- **THEN** Projects shows 220 px, Sessions grows to 280 px instead of holding its shown 240 px (the owner rejected holding it), the centre stays at 600 px, and only the Projects width is saved on release

#### Scenario: Drag below the minimum
- **WHEN** the user drags the Projects edge to 160 px, less than 64 px under its minimum, and releases
- **THEN** Projects shows and keeps 200 px and does not collapse

#### Scenario: Reset by double-click
- **WHEN** Sessions was dragged to 500 px in a 1920 px window and the user double-clicks its edge
- **THEN** Sessions shows the 340 px default and its saved width is cleared

### Requirement: Releasing far below the minimum collapses a panel
Releasing a drag more than 64 px below a panel's minimum SHALL collapse it: Projects to its saved rail, Sessions hidden for the saved folder or closed for a capacity preview, and a floating panel closed with nothing saved. The edge SHALL show this past that point, and the saved width MUST stay unchanged. Escape SHALL cancel a drag. A drag whose starting edge disappears SHALL end cancelled, even if the same side gets a new edge; a later release saves nothing. Source: drawing of 2026-12-19.

#### Scenario: Release to collapse Projects
- **WHEN** Projects is saved at 272 px and the user drags its edge to 120 px and releases
- **THEN** the sidebar collapses to its rail, the collapsed state is saved, and expanding it again shows 272 px

#### Scenario: Release to hide Sessions
- **WHEN** the user drags the Sessions edge to 150 px and releases with folder A selected
- **THEN** Sessions is hidden for A only, the header offers Panel, and showing it again uses the width saved before the drag

#### Scenario: Release to close a floating panel
- **WHEN** Sessions floats over the centre in a 1024 px window with folder A selected and the user drags its edge to 150 px and releases
- **THEN** the floating panel closes, A's saved Sessions visibility is unchanged, and no width is saved

#### Scenario: Release to close a preview's Sessions
- **WHEN** a capacity preview shows Sessions beside the centre over saved folder A, whose Sessions is visible, and the user drags the Sessions edge to 150 px and releases
- **THEN** the preview's Sessions closes and A still shows Sessions when it is selected again

#### Scenario: Escape cancels a drag
- **WHEN** the user drags the Projects edge from 272 to 400 px, or past the collapse point, and presses Escape before releasing
- **THEN** Projects shows 272 px, stays expanded and nothing is saved

#### Scenario: Panel removed mid-drag
- **WHEN** the window shrinks during a drag so that the dragged panel turns into its rail
- **THEN** the drag ends as cancelled when the panel turns into its rail; releasing the pointer afterwards saves nothing, and when the window grows again the panel shows its width from before the drag

#### Scenario: Floating edge replaced mid-drag
- **WHEN** the user drags the edge of a floating Sessions panel in a 1024 px window, with Sessions visible for the folder, and the window grows to 1040 px before release
- **THEN** the float closes, Sessions shows beside the centre at 240 px with Projects at 200, the drag ends as cancelled, the release saves nothing, and Sessions' saved width is the one from before the drag

### Requirement: Side panels give way in a small window
When the centre would get less than 600 px, Sessions and then Projects SHALL narrow to their minimums, then Sessions SHALL become its 44 px rail, then Projects its rail. A larger window SHALL undo them. Window size changes MUST NOT change any saved width, visibility or collapsed state. Unavailable Sessions (Scratch with no capacity preview) SHALL take no space and show no rail. A Sessions rail SHALL show even when Sessions is hidden. Source: Ormy item 542, screenshots 7 and 11.

#### Scenario: The owner's small window
- **WHEN** the window is 1270 × 710 with default widths and Sessions visible
- **THEN** Projects shows 240 px, Sessions 292 px beside the centre with no icon rail, and the centre has 738 px

#### Scenario: Sessions on its rail
- **WHEN** the window is 1024 × 640 with default widths
- **THEN** Projects shows 240 px, Sessions shows only its 44 px rail, and the centre has 740 px

#### Scenario: Both panels on rails
- **WHEN** the window is 800 × 600 with the sidebar expanded
- **THEN** both panels show their 44 px rails, the centre has 712 px, and the sidebar's saved collapsed state is still expanded

#### Scenario: Saved widths survive a small window
- **WHEN** Projects is saved at 400 px and Sessions at 500 px, the window shrinks to 1100 px and grows back to 1920 px
- **THEN** at 1100 px Projects shows 260 and Sessions 240, at 1920 px they show 400 and 500 again, and no save was sent for the resize

#### Scenario: Scratch in a small window
- **WHEN** Scratch is selected with no capacity preview and the window is 820 px wide with the sidebar expanded
- **THEN** no Sessions rail or panel shows, Projects stays beside the centre at 220 px, and the centre has 600 px; with a Sessions rail Projects would have had to go to its rail

#### Scenario: Window narrower than both rails and the centre minimum
- **WHEN** the window is 640 px wide
- **THEN** both panels show their rails and the centre gets the remaining 552 px, with no panel overlapping it until one is opened

### Requirement: A panel opened from its rail floats over the centre
A panel on a rail because it does not fit SHALL open from its rail icon over the centre, leaving the centre's width, scroll and focus. A collapsed sidebar's rail button SHALL expand it when it would fit, else float it, keeping it saved as collapsed. At most one panel SHALL float. Floating MUST NOT be saved. Its width and edge maximum SHALL be capped at the window minus both rails and 160 px, never below its minimum. Source: drawing of 2026-12-19, D59.

#### Scenario: Open Sessions over the chat
- **WHEN** the window is 1024 px wide and the user chooses the Sessions rail icon
- **THEN** Sessions opens over the right side of the centre at its saved or default width, the centre still measures 740 px, and the rail icon shows as selected

#### Scenario: Choose a chat from the floating panel
- **WHEN** Sessions floats over the centre and the user chooses a chat in it
- **THEN** that chat's pane gains focus and the floating panel closes

#### Scenario: Floating width in a very small window
- **WHEN** the window is 400 px wide and the user opens Sessions from its rail
- **THEN** Sessions floats at 240 px, its minimum, although the window minus both rails and 160 px is only 152 px; at 1024 px with Projects at 380 and Sessions saved at 560, Sessions floats at 560 px over the 600 px centre

#### Scenario: Resize a floating panel
- **WHEN** Sessions floats in a 1024 px window with Projects at 240 and the user presses End on its edge
- **THEN** Sessions grows to 560 px; in an 800 px window with both on rails, End gives a floating Projects 480 px and a floating Sessions 552 px, and in a 400 px window a floating Sessions stays at 240 px for every key

#### Scenario: Open a collapsed sidebar that cannot expand
- **WHEN** the user collapsed Projects, the window is 800 px wide, and the user chooses its rail button
- **THEN** Projects floats over the centre; after Escape and widening the window to 1920 px it is still collapsed

#### Scenario: Expand a collapsed sidebar that fits
- **WHEN** the window is 1920 px wide, the user collapsed Projects, and chooses its rail button
- **THEN** Projects expands beside the centre, the centre narrows, and the expanded state is saved

### Requirement: A floating panel closes and hands focus back
A floating panel SHALL close on Escape when no drag is active, a centre click, its rail icon, a choice in it, a folder switch, or the window growing until it fits or a collapsed sidebar could expand. During a drag Escape SHALL cancel only the drag. After Escape or its rail icon, or once a collapsed sidebar can expand, focus SHALL go to the rail button. After a choice it SHALL go to what was chosen; when the rail goes away, to the centre's focused pane or the centre. Source: drawing, 2026-12-19.

#### Scenario: Escape closes the floating panel
- **WHEN** Projects floats over the centre in an 800 px window and the user presses Escape
- **THEN** it closes, focus returns to the Projects rail button, and the selected folder is unchanged

#### Scenario: Window grows while a panel floats
- **WHEN** Sessions floats over the centre and the window grows past the point where Sessions fits beside the centre
- **THEN** the floating panel closes, Sessions shows beside the centre according to the folder's saved visibility, and focus is on the centre's focused pane

#### Scenario: Choose an empty folder from the floating sidebar
- **WHEN** Projects floats in an 800 px window and the user chooses folder B, which has no tabs
- **THEN** the float closes, B is selected, and focus is in B's empty centre, from which Tab reaches its actions

#### Scenario: Window grows while an empty folder's Sessions floats
- **WHEN** Sessions floats for a folder with no tabs and the window grows until Sessions fits
- **THEN** the float closes and focus is in the folder's empty centre

#### Scenario: Window grows while a collapsed sidebar floats
- **WHEN** the user collapsed Projects, opened it floating in an 800 px window, and widens the window to 1920 px with the float still open, while dragging its edge or not
- **THEN** the float closes, any drag on its edge ends as cancelled and saves nothing, Projects shows its rail and is still saved as collapsed, and focus goes to the Projects rail button

#### Scenario: Escape during a drag on a floating edge
- **WHEN** Sessions floats in a 1024 px window, the user drags its edge from 340 to 420 px and presses Escape before releasing, then presses Escape again
- **THEN** the first Escape cancels the drag and Sessions stays floating at 340 px; the second closes it and focus returns to the Sessions rail button

#### Scenario: Restart with a floating panel open
- **WHEN** the user quits with Sessions floating over the centre and reopens the app in the same window size
- **THEN** Sessions shows as its rail, closed

#### Scenario: Only one panel floats
- **WHEN** Projects floats over the centre in an 800 px window and the user chooses the Sessions rail icon
- **THEN** Projects closes and Sessions floats

### Requirement: A centre click on a control also acts on it
A click in the centre while a panel floats SHALL close the float and act on what it hits in one click. Focus SHALL go where the click puts it, a terminal included, not to the rail button. A click on empty centre space SHALL leave focus where the user last put it; only when focus was lost, as when it sat in the float, SHALL it return to where it was before the float opened. Source: owner's decisions of 2026-12-19.

#### Scenario: Click a tab while a panel floats
- **WHEN** Sessions floats over the centre in a 1024 px window and the user clicks another tab of the centre
- **THEN** the float closes, that tab is active, and focus is where the tab switch puts it, on its chat's prompt

#### Scenario: Click the focused terminal while a panel floats
- **WHEN** a terminal has focus, Sessions floats over the centre in a 1024 px window, and the user clicks the terminal
- **THEN** the float closes, the terminal keeps focus, and typing reaches it

#### Scenario: Click empty centre space after moving into the float
- **WHEN** a chat prompt holding typed text has focus, the user opens Sessions floating, moves focus into it, and clicks empty centre space
- **THEN** the float closes, focus is back on the chat prompt, and its text is unchanged

#### Scenario: Click empty centre space after moving to another control
- **WHEN** a chat prompt holding typed text has focus, the user opens Sessions floating in a 1024 px window, moves focus to the Projects edge beside the centre, and clicks empty centre space
- **THEN** the float closes, focus stays on the Projects edge, and the prompt's text is unchanged

### Requirement: Panel edges work from the keyboard
Each edge SHALL be reachable with Tab after the last control of its panel while the panel is shown beside or over the centre. Left and Right SHALL move it 16 px, Home and End SHALL set the minimum and the current maximum, and Enter SHALL reset the default. Screen readers SHALL get a slider named "Resize Projects" or "Resize Sessions" with its value in pixels and increase and decrease actions. Source: owner-approved drawing 2026-12-19.

#### Scenario: Step with arrow keys
- **WHEN** the Projects edge has focus at 272 px and the user presses Right twice
- **THEN** Projects shows 304 px and the width is saved

#### Scenario: Tab reaches the edge
- **WHEN** focus is on the last control of the Projects panel, beside or floating, and the user presses Tab
- **THEN** the Projects edge gets focus and shows its focus line

#### Scenario: Sessions grows to the left
- **WHEN** the Sessions edge has focus at 340 px and the user presses Left
- **THEN** Sessions shows 356 px

#### Scenario: Step past a limit
- **WHEN** the Projects edge has focus at 200 px and the user presses Left or Home
- **THEN** Projects stays at 200 px and does not collapse

#### Scenario: Edge of a rail
- **WHEN** Sessions is shown as its rail and closed
- **THEN** its edge is not in the tab order and screen readers find no Sessions slider

#### Scenario: Screen reader value
- **WHEN** a screen reader reaches the Projects edge at 288 px
- **THEN** it announces a slider named "Resize Projects" with the value "288 px"

### Requirement: Panel widths are saved with the workbench
One Projects width and one Sessions width SHALL apply to every folder and be saved with the workbench. A width SHALL be saved when a drag ends or a key moves an edge; drag updates and cancelled drags MUST NOT save. Every save, including a resend after a stale answer, SHALL carry the current widths. A missing width SHALL mean the window-size default: Projects 240, 272 or 300 and Sessions 292, 340 or 400, up to 1366, between, and from 2200 px. Reset clears it. Source: drawing of 2026-12-19.

#### Scenario: Width restored on reopen
- **WHEN** the user drags Sessions to 420 px, quits and reopens the app in a 1920 px window
- **THEN** Sessions shows 420 px for every folder that shows it

#### Scenario: Switching folders keeps the widths
- **WHEN** Projects is 360 px and Sessions 300 px with folder A selected and the user selects folder B
- **THEN** both panels keep those widths and the centre's width does not change

#### Scenario: Layout from before this change
- **WHEN** the app opens a workbench saved by a build without panel widths
- **THEN** both panels show the defaults for the window size and no width is stored until the user moves an edge

#### Scenario: Drag in progress at a failed save
- **WHEN** the save after a drag fails
- **THEN** the new width stays shown, the failed-save notice appears as for any layout change, and Retry saves the width with the rest of the workbench

#### Scenario: Stale answer after a width change
- **WHEN** the desktop sets Sessions to 420 px and its save is refused as stale
- **THEN** the save sent again at a higher revision carries Sessions 420 px, and the stored width is 420 px once it succeeds

#### Scenario: Width change in a workbench at its size limit
- **WHEN** the saved workbench is at its 384 KiB limit and the user drags Projects to 360 px
- **THEN** the save succeeds, the widths count against neither the workbench's bound nor the hidden-panel allowance, and the next load holds back no surface that the same store without widths would load

#### Scenario: Out-of-range saved width
- **WHEN** a stored Projects width is outside 200 to 480 px
- **THEN** the panel shows the nearest limit, and the stored value stays until the user moves or resets that edge
