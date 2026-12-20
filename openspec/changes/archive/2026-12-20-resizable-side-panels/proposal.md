# Proposal

## Why

After trying the project-frame build on 2026-12-18 (Ormy item 542), the owner reported two gaps. The Projects sidebar and the Sessions panel cannot be resized: their edges show no resize cursor (screenshot 11). At 1266 × 710 the Sessions panel opened in full beside its own icon strip and squeezed the chat (screenshot 7). Orca and Mythspine both let the user drag these edges, and Orca stays usable in a small window.

This change is M2-F6, a tracked follow-up of M2 (Daily-driver workbench). It serves the exit criterion that the author completes an ordinary development task in Kumiko, which the owner judges at the M2 close. A `[user]` Windows walk in tasks.md checks the edges, the saved widths and the small-window states on the built app, and the change posts screenshots to item 542 under the UI-evidence rule.

The owner approved [the drawing](../../../design/resizable-side-panels/index.html) as drawn on 2026-12-19, with a 600 px chat minimum. The drawing's states and numbers are the acceptance views.

## What Changes

- The inner edge of the Projects sidebar and of the Sessions panel can be dragged. Within 6 px of the edge, inside the panel, the pointer shows the column-resize cursor and a 2 px accent line with a grip. Double-click resets the default width. Releasing more than 64 px below the minimum collapses the sidebar to its rail or hides Sessions for the folder; a floating panel only closes. Escape during a drag restores the starting width.
- Widths: Projects defaults to 240, 272 or 300 by window width, as today, with a 200 minimum and a 480 maximum. Sessions defaults to 292, 340 or 400, with a 240 minimum and a 560 maximum. The centre keeps at least 600 logical pixels. A drag can never push it below that, and never narrows the other panel; a panel squeezed by a small window may grow back toward its saved width while the other edge moves.
- Small windows: the panels first show narrower, down to their minimums, without changing what is saved. If the centre still lacks 600 px, Sessions becomes its 44 px rail, then the sidebar becomes its rail for as long as the window stays that small. With default widths that is below 1040 and below 844 px. A panel opened from a rail floats over the centre without changing the centre's width. It closes on Escape, a click in the centre, its rail icon or a choice in it. Focus returns to the rail button after a dismissal and goes to the chosen item after a choice. On Scratch, which has no Sessions panel, no Sessions rail takes space.
- The Sessions icon strip appears only when Sessions does not fit beside the centre. This replaces the fixed 1440 px switch, so the strip no longer sits next to an open panel.
- Keyboard and screen readers: each edge is a focusable slider named "Resize Projects" or "Resize Sessions". The arrow keys move it 16 px, Home and End go to the minimum and the current maximum, and Enter resets it. No new global shortcut is added.
- Saved widths: one width per side for every folder. A width is saved when a drag ends or a key moves the edge, never during a drag or because the window changed size. A missing width means the default for the current window size, so a layout saved before this change opens as it does now.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `workbench-layout`: resizable panel edges with keyboard access, the small-window rule with rails and floating panels, saved widths, and the Sessions requirement without the fixed 1440 px strip.
- `local-store`: the host stores the two widths as `setting` rows in the save's transaction and revision, outside the snapshot's size bound, with no store version change.
- `desktop-host-protocol`: `workbench/save` and `project/preferences` carry an optional `panelWidths` object beside the hidden-panel preferences, within protocol 3.

## Impact

Desktop (`packages/desktop`): `project_sidebar.dart`, `project_sessions.dart`, `layout_geometry.dart` and `workbench_page.dart`, plus a new edge widget. Protocol (`packages/host_protocol`): `WorkbenchSaveParams` and `ProjectPreferencesResult` gain an optional `panelWidths`. Host (`packages/host`): `workbench_store.dart` saves the widths as `setting` rows in the save's transaction and reads them with the hidden panels. The workbench snapshot and `packages/domain` do not change. The drawing's note put the widths into the snapshot; the design review showed that a snapshot at its size limit would then refuse every save, so they travel beside it, as the hidden panels already do. The protocol version stays 3: the new field is optional both ways. Older hosts ignore the rows, so the store stays readable both ways.

This amends one line of D59 and the matching consequence in ADR 0022: below 1440 px the right panel no longer always turns into an icon strip. The strip now follows whether the panel fits beside the centre. D59 wrote the 1440 rule for a right panel with several tabs. Kumiko builds only Sessions, so the change that adds a second right-panel tab decides where its tab row goes. The new rule is recorded in ADR 0024.

The first transcript line cut off under the pane header in screenshot 7 belongs to `agent-transcript-structure`, not to this change.

## Decision Making

DECISION_MAKING: autonomous
- **Source:** setting

### S1: Both panels and small windows in one change

- **Choice:** Ship the resizable edges, saved widths and the small-window rule together, as drawn.
- **Rejected:** Edges first and small windows later: at 1270 px the owner's main complaint (the strip beside the open panel) would stay.
- **Reversal cost:** Low.
- **Important:** yes, changes what users see.
- **Chosen by:** user (drawing approved as drawn, 2026-12-19)

### S2: A 600 px centre minimum

- **Choice:** The centre keeps at least 600 logical pixels. This one number sets the rail breakpoints, 1040 and 844 px with default widths.
- **Rejected:** 760 px, which would put Sessions on its rail at 1270 × 710.
- **Reversal cost:** Low (one constant).
- **Important:** yes, changes what users see.
- **Chosen by:** user

### S3: One saved width per side

- **Choice:** One Projects width and one Sessions width for every folder.
- **Rejected:** A width per folder, which would move the chat each time the selection changes.
- **Reversal cost:** Medium: per-folder widths would need new storage.
- **Important:** yes, sets saved data.
- **Chosen by:** user (drawing approved as drawn)

### S4: Replace the 1440 px strip switch

- **Choice:** Show the Sessions strip only when Sessions does not fit beside the centre. This amends D59's right-panel line and ADR 0022's consequence for the one panel built today.
- **Rejected:** Keeping the 1440 switch and only removing the strip while the panel is open: below 1440 the panel would still squeeze the chat with no way to drag it narrower first.
- **Reversal cost:** Low.
- **Important:** yes, amends an agreed decision.
- **Chosen by:** user (the drawing names the change)

### S5: Out of scope

- **Choice:** No global show/hide shortcut, no native minimum window size, no right-panel tabs, no change to splits inside a tab, and no fix for the cut-off transcript line.
- **Rejected:** A Ctrl+B toggle, because terminal programs and agents use such chords. A native minimum window size, which needs runner changes on each platform; below 688 px the centre gets what is left.
- **Reversal cost:** Low.
- **Important:** no.
- **Chosen by:** agent

### S6: The other panel during a drag

- **Choice:** A drag never narrows the other panel, and a panel squeezed by a small window may grow back toward its saved width as the dragged panel narrows, as the drawing does.
- **Rejected:** Holding the other panel at its shown width for the whole drag, after which it would jump on release.
- **Reversal cost:** Low.
- **Important:** yes, changes what users see.
- **Chosen by:** user (2026-12-19, after design review round 2)
