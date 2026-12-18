# Spec Delta

## RENAMED Requirements

- FROM: `### Requirement: First launch opens Personal without prompts`
- TO: `### Requirement: First launch opens Scratch without prompts`

## ADDED Requirements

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
Each workspace in the sidebar SHALL show the most urgent status among the chats in its surface when one is waiting for approval, failed, stopped or unknown, or at work, whether or not that surface is selected. A chat whose root is idle SHALL count as at work while its delegated work runs or cannot be ruled out. Other idle, saved and ended chats SHALL show no status. While the sidebar is collapsed, its expand control SHALL show that a chat waits for approval in any workspace.

#### Scenario: Approval waits in a hidden surface
- **WHEN** B is selected and a chat in workspace A starts waiting for approval while another chat in A runs a turn
- **THEN** A's entry shows *Waiting for approval* and B stays selected

#### Scenario: Approval waits while the sidebar is collapsed
- **WHEN** the sidebar is collapsed, B is selected and a chat in workspace A starts waiting for approval
- **THEN** the expand control shows that a chat waits for approval, and shows it no longer once the request is answered

#### Scenario: Idle root with a running child
- **WHEN** B is selected and the only chat in workspace A has an idle root and a running child
- **THEN** A's entry shows that delegated work is running

#### Scenario: OMP activity cannot be ruled out
- **WHEN** the only chat in workspace A is an OMP session whose root is idle but whose work is not confirmed ended
- **THEN** A's entry shows that OMP may still be working

#### Scenario: Work ends
- **WHEN** the only working chat in workspace A becomes idle with no delegated work
- **THEN** A's entry shows no agent status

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

## MODIFIED Requirements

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

## REMOVED Requirements

### Requirement: Workspace selection focuses existing work without retargeting
**Reason**: With one tab list for all workspaces, selection jumped to a workspace's last pane and left other workspaces' tabs on screen. Each workspace now has its own surface (D57).
**Migration**: "Each workspace has its own surface" and "Switching surfaces stops and retargets nothing" replace it. Selection still changes no binding.
