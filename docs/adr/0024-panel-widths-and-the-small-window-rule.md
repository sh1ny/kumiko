# ADR 0024: Panel widths and the small-window rule

- Status: Accepted
- Date: 2026-12-19
- Supersedes: none. Amends [ADR 0022](0022-derived-projects-and-frame-preferences.md) Consequences (the 1440 px sentence) and the right-panel line of D59.

## Context

The owner asked for the Projects sidebar and the Sessions panel to be resizable by dragging their inner edge, and for Kumiko to stay usable in a small window (Ormy item 542, drawing of 2026-12-19). Until now Sessions switched to an icon strip below a fixed 1440 logical pixels, whatever the sidebar's width, and at 1266 × 710 it opened beside its own strip and squeezed the chat. Widths need to survive a restart, so they must be saved somewhere, and the workbench snapshot is already bounded at 384 KiB (ADR 0021).

## Decision

1. Whether a side panel sits beside the centre, on its 44 px rail or nowhere follows fit, not a fixed window width. The centre keeps at least 600 logical pixels. As the window narrows, Sessions shrinks to its minimum, then Projects, then Sessions becomes its rail, then Projects. Unavailable Sessions (Scratch with no capacity preview) takes no space. A panel on its rail opens over the centre without changing the centre's width. This replaces the 1440 px switch.
2. The desktop owns the limits: Projects 200 to 480 px, Sessions 240 to 560 px, the 600 px centre minimum, the 16 px key step and the 64 px collapse threshold. A stored width is clamped when shown and kept as stored until its edge moves.
3. `workbench/save` carries an optional `panelWidths` object beside the snapshot, as `hiddenPanels` already travels, with optional `sidebar` and `sessions` numbers that must be finite and above 0 and no other key. `project/preferences` returns them at the matching revision. Absent means leave the stored widths; present replaces both, and a side left out is cleared. The protocol stays at 3.
4. The host stores the widths as two rows of the existing `setting` table, `workbench.sidebarWidth` and `workbench.sessionsWidth`, written in the save's ledger transaction and read only for the matching revision. The store version stays 9.
5. The Sessions rail follows fit, not a fixed window width. The change that adds a second right-panel tab decides where its tab row goes; this decision leaves that open on purpose. (C3)
6. Widths travel beside the snapshot and are stored as `setting` rows at its revision, not as snapshot keys or store columns, so they never count against the snapshot bound and older hosts keep opening the store. Snapshot keys were rejected because a snapshot at its 384 KiB limit would then refuse every save after a width change, and the load would hold surfaces back to make room. New `workbench_state` columns were rejected because they need store version 10 and every older host would refuse the store for two numbers. (C4)

## Consequences

`panelWidths` and the two `setting` keys are a wire and stored format later changes must keep. The field adds to the 16 KiB hidden-panel allowance and to the snapshot bound and reduces neither; its canonical form is under 80 bytes.

An older host ignores the field and keeps saving and loading the workbench; its desktop shows default widths. An older desktop sends no field, so the stored widths stay as they are.

Drag the inner edge of Projects or Sessions to resize it, or focus the edge with Tab and use the arrow keys, Home and End. Double-click the edge or press Enter on it to reset the default width. Releasing well below the minimum collapses Projects to its rail or hides Sessions for the folder. In a small window the panels give way to their rails; choose a rail icon to open the panel over the centre, and press Escape or click the centre to close it. Resizing the window never changes a saved width, visibility or collapsed state.
