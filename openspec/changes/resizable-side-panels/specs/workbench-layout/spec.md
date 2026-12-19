# Spec Delta

## ADDED Requirements

### Requirement: Side panels resize from their inner edge
The Projects sidebar and the Sessions panel SHALL resize by dragging their edge next to the centre. A 6 px target inside the panel SHALL show the column-resize cursor and a visible edge on hover. Projects SHALL stay within 200 to 480 and Sessions within 240 to 560 logical pixels, and the centre MUST keep at least 600. A double-click SHALL reset the default width. Source: Ormy item 542, owner-approved drawing 2026-12-19.

#### Scenario: Drag the sidebar wider
- **WHEN** the window is 1920 px wide and the user drags the Projects edge from 272 to 360 px
- **THEN** Projects shows at 360 px, the centre narrows by 88 px, and tabs, panes, focus and the selected folder are unchanged

#### Scenario: Pointer over an edge
- **WHEN** the pointer rests within 6 px of the Projects or the Sessions edge, inside the panel
- **THEN** the cursor is the column-resize cursor and the edge shows its hover line; away from the edge neither shows

#### Scenario: Drag stopped by the centre minimum
- **WHEN** the window is 1440 px wide with Projects at 272 and the user drags the Sessions edge as far as it goes
- **THEN** Sessions stops at 560 px, its maximum; in a 1300 px window with Projects at 272 the same drag stops at 428 px, where the centre has exactly 600

#### Scenario: Drag below the minimum
- **WHEN** the user drags the Projects edge to 160 px, less than 64 px under its minimum, and releases
- **THEN** Projects shows and keeps 200 px and does not collapse

#### Scenario: Reset by double-click
- **WHEN** Sessions was dragged to 500 px in a 1920 px window and the user double-clicks its edge
- **THEN** Sessions shows the 340 px default and its saved width is cleared

### Requirement: Releasing far below the minimum collapses a panel
Releasing a drag more than 64 px below a panel's minimum SHALL collapse that panel: Projects to its rail, Sessions hidden for the selected folder. While the drag is past that point the edge SHALL show that releasing collapses it. The saved width MUST stay the width before the drag. Escape during a drag SHALL cancel it and restore the starting width. Source: owner-approved drawing 2026-12-19.

#### Scenario: Release to collapse Projects
- **WHEN** Projects is saved at 272 px and the user drags its edge to 120 px and releases
- **THEN** the sidebar collapses to its rail, the collapsed state is saved, and expanding it again shows 272 px

#### Scenario: Release to hide Sessions
- **WHEN** the user drags the Sessions edge to 150 px and releases with folder A selected
- **THEN** Sessions is hidden for A only, the header offers Panel, and showing it again uses the width saved before the drag

#### Scenario: Escape cancels a drag
- **WHEN** the user drags the Projects edge from 272 to 400 px, or past the collapse point, and presses Escape before releasing
- **THEN** Projects shows 272 px, stays expanded and nothing is saved

#### Scenario: Panel removed mid-drag
- **WHEN** the window shrinks during a drag so that the dragged panel turns into its rail
- **THEN** the drag ends as cancelled, the panel keeps its width from before the drag, and no width is saved

### Requirement: Side panels give way in a small window
When the centre would get less than 600 logical pixels, Sessions and then Projects SHALL show narrower down to their minimums. If that is not enough, Sessions SHALL become its 44 px rail, then Projects SHALL become its rail while the window stays that small. A larger window SHALL undo these steps in reverse. Window size changes MUST NOT change any saved width, visibility or collapsed state. Source: Ormy item 542, owner screenshots 7 and 11.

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

#### Scenario: Window narrower than both rails and the centre minimum
- **WHEN** the window is 640 px wide
- **THEN** both panels show their rails and the centre gets the remaining 552 px, with no panel overlapping it until one is opened

### Requirement: A panel opened from its rail floats over the centre
A panel shown as a rail SHALL open from its rail icon over the centre, from its own side, without changing the centre's width, scroll position or focus target. It SHALL close on Escape, a click in the centre, its rail icon, or choosing a chat or folder in it, and focus SHALL return to the control that opened it. Whether it is open MUST NOT be saved. Its width SHALL be its saved width, at most the window minus both rails and 160 px. Source: owner-approved drawing 2026-12-19, D59.

#### Scenario: Open Sessions over the chat
- **WHEN** the window is 1024 px wide and the user chooses the Sessions rail icon
- **THEN** Sessions opens over the right side of the centre at its saved or default width, the centre still measures 740 px, and the rail icon shows as selected

#### Scenario: Choose a chat from the floating panel
- **WHEN** Sessions floats over the centre and the user chooses a chat in it
- **THEN** that chat's pane gains focus and the floating panel closes

#### Scenario: Escape closes the floating panel
- **WHEN** Projects floats over the centre in an 800 px window and the user presses Escape
- **THEN** it closes, focus returns to the Projects rail button, and the selected folder is unchanged

#### Scenario: Window grows while a panel floats
- **WHEN** Sessions floats over the centre and the window grows past the point where Sessions fits beside the centre
- **THEN** the floating panel closes and Sessions shows beside the centre according to the folder's saved visibility

#### Scenario: Restart with a floating panel open
- **WHEN** the user quits with Sessions floating over the centre and reopens the app in the same window size
- **THEN** Sessions shows as its rail, closed

### Requirement: Panel edges work from the keyboard
Each edge SHALL be reachable with Tab after the last control of its panel while the panel is shown beside or over the centre. Left and Right SHALL move it 16 px, Home and End SHALL set the minimum and the current maximum, and Enter SHALL reset the default. Screen readers SHALL get a slider named "Resize Projects" or "Resize Sessions" with its value in pixels and increase and decrease actions. Source: owner-approved drawing 2026-12-19.

#### Scenario: Step with arrow keys
- **WHEN** the Projects edge has focus at 272 px and the user presses Right twice
- **THEN** Projects shows 304 px and the width is saved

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
One Projects width and one Sessions width SHALL apply to every folder and be saved with the workbench. A width SHALL be saved when a drag ends or a key moves an edge, never during a drag. A missing width SHALL mean the default for the window size: 240, 272 or 300 for Projects and 292, 340 or 400 for Sessions, for windows up to 1366, between, and from 2200 px. A reset SHALL clear the saved width. Source: owner-approved drawing 2026-12-19.

#### Scenario: Width restored on reopen
- **WHEN** the user drags Sessions to 420 px, quits and reopens the app in a 1920 px window
- **THEN** Sessions shows 420 px for every folder that shows it

#### Scenario: Switching folders keeps the widths
- **WHEN** Projects is 360 px and Sessions 300 px with folder A selected and the user selects folder B
- **THEN** both panels keep those widths and the centre's width does not change

#### Scenario: Layout from before this change
- **WHEN** the app opens a workbench saved by a build without panel widths
- **THEN** both panels show the defaults for the window size and nothing is written until the user moves an edge

#### Scenario: Drag in progress at a failed save
- **WHEN** the save after a drag fails
- **THEN** the new width stays shown, the failed-save notice appears as for any layout change, and Retry saves the width with the rest of the workbench

#### Scenario: Out-of-range saved width
- **WHEN** a stored Projects width is outside 200 to 480 px
- **THEN** the panel shows the nearest limit, and the stored value stays until the user moves or resets that edge

## MODIFIED Requirements

### Requirement: Each folder remembers its Sessions panel
The Sessions panel SHALL list only open chat panes of the selected surface with runtime, title and status. Selection SHALL focus the existing pane. Restore panel visibility per opened folder, even without tabs, and sidebar collapse across restarts. When Sessions does not fit beside the centre, use an icon rail to open it over the centre; when it fits, show no rail. Do not list saved history or offer unbuilt panels. Source: D57, D59 as amended by ADR 0023, M2 change 10 and M2-F6.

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
