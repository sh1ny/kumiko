# Spec Delta

## ADDED Requirements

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

## MODIFIED Requirements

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
