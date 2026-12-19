# Design

## Triage

| Trigger | Applies? | Evidence |
|---|---|---|
| T1 Components (new component, or 3+ with directed relationships) | yes | A new edge widget and a new pure layout rule. They connect the page row (`workbench_page.dart:132-147`), the sidebar (`project_sidebar.dart:98-106`), the Sessions slot (`project_sessions.dart:50-83`), the controller and the host store. |
| T2 State (persistent state, caches, 3+ state machine) | yes | Two saved widths join the workbench snapshot and the host's `setting` rows. The edge has idle, hovered, dragging, past-collapse and focused states. A panel has beside, rail-closed and rail-floating presentations. |
| T3 Concurrency (background work, workers/isolates, async, retries) | yes | A width goes through the existing debounced saver and its Retry (`layout_saver.dart:16`, `:93-100`). No new async path. |
| T4 Boundaries (data format, migration, shared interface, IPC, external) | yes | The workbench snapshot sent over the protocol gains two optional keys. The host stores them in the existing `setting` table. |
| T5 Volume (grows without a fixed bound) | no | Two numbers in total, not one per folder. |
| T6 Risk (security, money, data loss, unrecoverable user data) | no | Widths are preferences. No layout, session target or file is read or written differently. |

TIER: FULL

## Context

The proposal says what changes and why. The owner-approved drawing in `design/resizable-side-panels/index.html` holds the acceptance views. Its `resolve()` function is the reference for the numbers in the specs.

- **Row.** The page body is a `Row` of `ProjectSidebar` and an `Expanded` `ProjectSessions` that wraps the centre, both given the body width from one `LayoutBuilder` (`packages/desktop/lib/src/workbench_page.dart:132-147`).
- **Sidebar width.** The sidebar is a fixed-width container: 44 when collapsed, else a tier by window width (`packages/desktop/lib/src/project_sidebar.dart:98-106`, `packages/desktop/lib/src/layout_geometry.dart:4`, `:11-15`). Its collapse button calls `setSidebarCollapsed(true)` (`project_sidebar.dart:218`), and the rail's button calls it with false (`project_sidebar.dart:149`).
- **Sessions slot.** `ProjectSessions` keeps the centre in one `Expanded` slot and changes only the siblings on its right (`packages/desktop/lib/src/project_sessions.dart:11-12`, `:64-82`). `wide` is a fixed 1440 test (`project_sessions.dart:31`, `layout_geometry.dart:5`). Below it the strip always shows, and the panel shows beside it when toggled open (`project_sessions.dart:74-80`), which is screenshot 7. The narrow toggle is local state and resets when the folder, the preview or `wide` changes (`project_sessions.dart:33-47`). Sessions widths are tiers too (`layout_geometry.dart:17-21`).
- **Existing resize handle.** Splits inside a tab already use a 6 px `MouseRegion` with `SystemMouseCursors.resizeColumn` and a `GestureDetector` (`workbench_page.dart:1199-1222`, `layout_geometry.dart:30`). It writes the ratio through the controller on every drag update (`workbench_page.dart:1174-1177`, `workbench_controller.dart:1605-1609`). It has no keyboard path and no semantics.
- **Saved state.** `WorkbenchDocument` holds the surfaces, the selection and `sidebarCollapsed` (`packages/domain/lib/src/layout/workbench.dart:49-69`). Its JSON is `selected`, `sidebarCollapsed` and `surfaces` (`workbench.dart:342-352`). The decoder reads named keys and ignores any others (`workbench.dart:373-420`). The controller sends the whole snapshot through `LayoutSaver.change` (`workbench_controller.dart:811`, `:1627`). The saver debounces 500 ms, caps a dirty age at 2 s and keeps a visible notice with Retry until a save succeeds (`packages/desktop/lib/src/layout_saver.dart:16`, `:93-100`; `workbench_page.dart:207-218`).
- **Host store.** The host decodes the snapshot to validate it (`packages/host/lib/src/workbench_store.dart:185-198`). It writes surfaces, preferences and `workbench_state` in one call that refuses a revision not above the stored one (`workbench_store.dart:242-279`), inside a ledger transaction (`workbench_store.dart:282-299`). The load builds the document from `workbench_state` (`workbench_store.dart:89-100`, `:135-139`). A `setting(key, value)` table already exists (`packages/host/lib/src/store/store.dart:90-93`) and other services upsert keys in it (`packages/host/lib/src/profiles/profile_service.dart:276`).
- **ADR 0022.** Its consequences say: "Below 1440 logical pixels, open the panel temporarily from the strip" (`docs/adr/0022-derived-projects-and-frame-preferences.md:30`). Panel visibility lives in `frame_preference` at the snapshot's revision (ADR 0022 decision 2).

## Decisions

### D1: One pure layout rule decides every panel's presentation and width

- **Choice:** A pure function in `layout_geometry.dart` takes the body width, both saved widths, `sidebarCollapsed` and the folder's Sessions visibility. It returns each panel's presentation (beside, rail) and shown width, the centre width, and each edge's current maximum. The page calls it once per build from its `LayoutBuilder` and hands the result to the sidebar and the Sessions slot. The order is the drawing's: shrink Sessions to 240, then Projects to 200, then Sessions to its rail, then Projects to its rail. Floating widths are capped at the window minus both rails and 160.
- **Rejected:** Each panel decides from the window width, as today, because the panels depend on each other: whether Sessions fits depends on the sidebar's shown width, and the reverse. A `MultiSplitView`-style package would own the row and become an ancestor of the centre (D3).
- **Reversal cost:** Low.
- **Important:** yes, changes what users see.
- **Chosen by:** user (the approved drawing's rule)

### D2: One edge widget, a slider over a drag target

- **Choice:** A new `PanelEdge` widget sits inside each panel, 6 px wide on its edge next to the centre, as the last child of the panel's `Stack`, so Tab reaches it after the panel's controls. Pointer: `MouseRegion(cursor: resizeColumn)`, horizontal drag and double-click reset. Keyboard: `Focus` with Left, Right, Home, End, Enter and Escape. `Semantics(slider: true)` with label, value in px, and increase and decrease. Drawing: nothing at rest beyond the panel's 1 px border; a 2 px accent line and grip on hover, drag or keyboard focus; the error colour past the collapse point. Colours and sizes come from theme tokens (ADR 0020). The edge owns no width: it reports the width the pointer asks for, unclamped, and the owner clamps it.
- **Rejected:** Reusing the split handle, which has no keyboard or semantics and writes the controller per drag update. A visible slider control, which is the wrong affordance at an edge.
- **Reversal cost:** Low.
- **Important:** yes, changes what users see.
- **Chosen by:** user (drawing), widget shape by agent

### D3: The centre's ancestors never change

- **Choice:** The body becomes a `Stack` whose first child is today's `Row`, always present, with floating panels as later `Positioned` children. Moving a panel between beside, rail and floating changes only siblings of the centre's `Expanded` slot and the stack's later children, never the centre's ancestor chain. This keeps the rule in `project_sessions.dart:11-12` for every new state.
- **Rejected:** Wrapping the centre in a `Stack` only while a panel floats, which would reparent every terminal and chat on open and close and lose their state.
- **Reversal cost:** Low.
- **Important:** no.
- **Chosen by:** agent

### D4: The live drag width is page state; the controller writes once at the end

- **Choice:** During a drag the page holds the asked width as a transient override that feeds D1. A drag end, a key step or a reset calls one controller method, `setPanelWidth(side, width or null)`, which writes the document once and sends one snapshot to the saver. Release past the collapse point calls the existing collapse paths (`setSidebarCollapsed(true)`, `setPanelHidden(folder, true)`) and writes no width. Escape or a cancel drops the override.
- **Rejected:** Writing the controller on every drag update, as the split handle does. Every frame would then rebuild every listener of the controller and restart the saver's debounce.
- **Reversal cost:** Low.
- **Important:** no.
- **Chosen by:** agent

### D5: Widths travel in the snapshot and are stored as two `setting` rows

- **Choice:** `WorkbenchDocument` gains `sidebarWidth` and `sessionsWidth`, both nullable doubles. The JSON writes `sidebarWidth` and `sessionsWidth` only when set. The decoder accepts a missing key or null, refuses anything that is not a finite number above 0 with `LayoutInvalid`, and does not apply the panel limits. The host stores them as `setting` rows `workbench.sidebarWidth` and `workbench.sessionsWidth` inside `write()`, deleting a row when the snapshot has no value, and reads them in `load()` with `workbench_state`. The protocol version and the store version stay the same.
- **Rejected:** New `workbench_state` columns, which need store version 10 and make every older host refuse the store for two numbers. A separate protocol message for preferences, as `hiddenPanels` has, which would let widths and layouts land at different revisions; the snapshot already carries `sidebarCollapsed` this way.
- **Reversal cost:** Medium: the keys and the JSON fields are a stored format.
- **Important:** yes, binds future changes (data format).
- **Chosen by:** agent

### D6: The limits live in the desktop, not in the stored format

- **Choice:** Minimums, maximums, the 600 px centre minimum, the 16 px step and the 64 px collapse threshold are desktop constants next to the existing geometry. The domain and the host only check that a stored width is a finite positive number. The desktop clamps a stored width when it shows it and keeps the stored value until that edge moves.
- **Rejected:** Range checks in the domain decoder, which would make a later change to a limit refuse stored workbenches.
- **Reversal cost:** Low.
- **Important:** no.
- **Chosen by:** agent

### D7: Floating panels are temporary page state

- **Choice:** Whether a rail's panel floats is page state, at most one side at a time, as today's narrow toggle is (`project_sessions.dart:33-47`). It closes on Escape, a tap in the centre outside it, its rail icon, a choice in it, a folder switch, or the side leaving rail presentation. Focus returns to the rail button that opened it. A collapsed sidebar that would fit beside the centre expands in place when its rail button is pressed, as today; one that is on its rail because the window is too narrow opens floating instead.
- **Rejected:** A modal route, which blocks the centre, and saving the open state, which the drawing excludes.
- **Reversal cost:** Low.
- **Important:** yes, changes what users see.
- **Chosen by:** user (drawing)

### D8: Escape cancels a drag through the edge's focus

- **Choice:** A drag start requests focus for the edge, so Escape reaches it while the button is held. A drag that ends because the edge was removed (the window shrank so the panel became a rail) is treated as cancelled after the frame.
- **Rejected:** A global early key handler like the Ctrl+Shift+T one (`workbench_page.dart:66-93`), which would need its own drag state.
- **Reversal cost:** Low.
- **Important:** no.
- **Chosen by:** agent

### Decision summary

| # | Decision | Choice | Rejected | Reversal cost | Important | Chosen by |
|---|---|---|---|---|---|---|
| S1 | Scope | Edges, widths and small windows in one change | Edges first | Low | yes | user |
| S2 | Centre minimum | 600 px | 760 px | Low | yes | user |
| S3 | Width scope | One per side for all folders | Per folder | Medium | yes | user |
| S4 | Strip switch | Strip only when Sessions does not fit | Keep the 1440 switch | Low | yes | user |
| S5 | Out of scope | No shortcut, native minimum size, panel tabs or transcript fix | Ctrl+B toggle, native minimum | Low | no | agent |
| D1 | Layout rule | One pure function for both panels | Per-panel window tests, split package | Low | yes | user |
| D2 | Edge widget | `PanelEdge` slider over a 6 px target | Reuse split handle, visible slider | Low | yes | user |
| D3 | Centre ancestors | Constant `Stack` around the row | Stack only while floating | Low | no | agent |
| D4 | Drag writes | Page override, one controller write at the end | Controller write per frame | Low | no | agent |
| D5 | Storage | Snapshot keys and two `setting` rows | New columns, separate message | Medium | yes | agent |
| D6 | Limits | Desktop constants; storage checks finite > 0 | Range checks in the decoder | Low | no | agent |
| D7 | Floating panels | Page state, one at a time, never saved | Modal route, saved state | Low | yes | user |
| D8 | Escape in a drag | Edge takes focus at drag start | Global key handler | Low | no | agent |

## Assumptions

- **A1:** The host handles one request at a time on its isolate, so `load()` reads `workbench_state`, the surfaces and the new `setting` rows with no save in between. Not checked because the request dispatch was not traced end to end. Depends on it: D5, task 2.2 (which reads the rows in the same call as `_state()`).
- **A2:** Flutter's `GestureDetector` reports a drag cancel when the widget is removed mid-drag on Windows, as it does in widget tests. Not checked on a real window. Depends on it: D8, the `[user]` walk step that shrinks the window during a drag.

## Carried constraints

- **C1:** The centre's ancestor chain never changes when a panel moves between beside, rail and floating; only siblings and later stack children change. Kind: invariant. Destination: doc comment: packages/desktop/lib/src/workbench_page.dart the body `Stack` built in `WorkbenchPage.build`
- **C2:** The stored panel widths are checked only as finite positive numbers; the limits are presentation and may change without a store or protocol change. Kind: invariant. Destination: doc comment: packages/domain/lib/src/layout/workbench.dart `WorkbenchDocument.sidebarWidth`
- **C3:** The Sessions rail follows fit, not a fixed window width. The change that adds a second right-panel tab decides where its tab row goes. Kind: deliberate gap. Destination: ADR 0023
- **C4:** Widths are stored as `setting` rows at the snapshot's revision, not as store columns, so older hosts keep opening the store. Kind: rejected alternative. Destination: ADR 0023
- **C5:** A window resize never writes a width, visibility or collapsed state. Kind: invariant. Destination: spec: specs/workbench-layout/spec.md → Requirement: Side panels give way in a small window

## Diagrams (FULL)

Components (T1):

```mermaid
graph LR
  LB[Body LayoutBuilder] --> R[resolvePanels<br/>layout_geometry.dart]
  DOC[WorkbenchDocument<br/>widths, collapsed] --> R
  HP[panelHidden folder] --> R
  OV[Page state<br/>drag override, floating side] --> R
  R --> SB[ProjectSidebar<br/>beside or rail]
  R --> SS[ProjectSessions<br/>beside or rail]
  R --> FL[Floating panel layer]
  SB --> E1[PanelEdge Projects]
  SS --> E2[PanelEdge Sessions]
  FL --> E3[PanelEdge of the floating panel]
  E1 -->|drag update| OV
  E2 -->|drag update| OV
  E1 -->|end, key, reset| C[WorkbenchController.setPanelWidth]
  E2 -->|end, key, reset| C
  C --> S[LayoutSaver] --> H[Host workbench_store.write]
```

Edge states (T2):

```mermaid
stateDiagram-v2
  [*] --> Idle
  Idle --> Hovered: pointer within 6 px
  Hovered --> Idle: pointer leaves
  Idle --> Focused: Tab
  Focused --> Idle: focus leaves
  Focused --> Focused: arrow, Home, End, Enter / save width
  Hovered --> Dragging: drag start / take focus
  Dragging --> PastCollapse: asked width < min - 64
  PastCollapse --> Dragging: asked width >= min - 64
  Dragging --> Idle: release / save width
  PastCollapse --> Idle: release / collapse, no width saved
  Dragging --> Idle: Escape or cancel / restore start width
  PastCollapse --> Idle: Escape or cancel / restore start width
```

Save and load (T3, T4):

```mermaid
sequenceDiagram
  participant E as PanelEdge
  participant P as Page
  participant C as Controller
  participant S as LayoutSaver
  participant H as Host store
  E->>P: asked width per drag update
  P->>P: resolvePanels with override (no save)
  E->>C: drag end: setPanelWidth(side, w)
  C->>S: change(snapshot with widths)
  S-->>S: 500 ms quiet
  S->>H: workbench.save(snapshot, revision)
  H->>H: one transaction: surfaces, frame_preference, workbench_state, setting rows
  H-->>S: revision
  Note over S,H: failure: notice and Retry, the width stays shown
```

## State & Ownership (FULL)

| State | Owner (sole writer) | Lifetime | Invalidation / rebuild | Authoritative copy |
|---|---|---|---|---|
| Saved Projects and Sessions widths | `WorkbenchController.setPanelWidth` | Until reset or a new value | Replaced by a drag end, key step or reset | Host `setting` rows at the stored revision; the controller's document until the save lands |
| Live drag width | The page state (`_WorkbenchPageState`) | One drag | Dropped at drag end, cancel or Escape | Page state |
| Floating side (none, Projects, Sessions) | The page state | Until closed | Closed by D7's events and by the side leaving rail presentation | Page state, never saved |
| Shown widths and presentations | `resolvePanels`, pure | One build | Recomputed every build | Derived, never stored |
| `sidebarCollapsed` and folder Sessions visibility | Unchanged owners (`setSidebarCollapsed`, `setPanelHidden`) | As today | As today | As today |
| Edge hover, focus and drag visuals | `PanelEdge` | While mounted | Reset on dispose | Widget state |

## Failure & Visibility (FULL)

| Component | Fails / dies mid-operation → | Recovery | Retry safe? | Who finds out |
|---|---|---|---|---|
| Save of a width | Host refuses or is gone | The saver keeps the snapshot dirty and shows the existing notice with Retry | Yes: the snapshot replaces the whole state at a higher revision | User (notice) |
| Stale save | A newer revision was stored | Existing stale handling reloads; the newer widths win | Yes | As today |
| Invalid width in a snapshot | Decoder refuses `LayoutInvalid` | Nothing stored; desktop shows the save notice | No, until the value is fixed; only a bug can send one | User (notice), test |
| Drag interrupted (edge removed, pointer cancel) | No end event | Cancel after the frame: start width shown, nothing saved | Yes | Nobody needs to: nothing changed |
| Host older than the desktop | Unknown snapshot keys ignored by its decoder | Widths not stored; panels show defaults after restart | Yes | User sees defaults; the desktop and host ship together, so this needs a mixed install |

## Resource Bounds (FULL)

| Queue / buffer / cache / transfer | Bound | At the bound | Timeout | At 10x / 100x |
|---|---|---|---|---|
| Snapshot keys | Two numbers, under 40 bytes | Counted in the existing 384 KiB workbench bound | Saver's existing timeout | Not per folder, so no growth |
| Saves from one drag | One, at the end | Key repeat produces one change per step; the saver's 500 ms debounce coalesces them | As today | Holding an arrow key 10x longer still sends one save after release, within the 2 s dirty age |
| Rebuilds per drag frame | One page body layout | Same as a window resize | None | Terminals relayout per frame as they do on a window resize |

## Flow & State Gaps (FULL)

- **Window resize during a drag:** D1 uses the current width. If the panel stays beside the centre, the drag goes on and the end saves the clamped width. If it becomes a rail, the edge is removed and the drag cancels (D8).
- **Folder switch during a drag:** the widths are global, so the drag continues. A Sessions drag whose panel disappears because the new folder hides Sessions cancels as above.
- **Release to collapse while a floating panel is dragged:** the floating Projects panel closes and the sidebar's collapsed state is saved; the floating Sessions panel closes and the folder's visibility does not change, because on a rail there is no beside-panel to hide.
- **Key step at a limit:** the width does not change and no save is sent.
- **Reset while the window clamps the default:** the saved width is cleared and the shown width is the default clamped by D1.
- **Restart mid-save:** the host stores all of a snapshot or none of it (one transaction), so the widths match the stored layout.
- **Snapshot from before this change in a dirty saver:** it carries no widths and clears them on save. This can happen only in the first session after the upgrade, before any width was set, so nothing is lost.

## Mechanism Ledger (FULL)

| Mechanism | Built? | Why (harm nobody catches / expensive later) | Evidence that would change the call |
|---|---|---|---|
| Store version bump for widths | No | Two `setting` rows need no schema change, and a bump would make older hosts refuse the store | A need to query widths per folder |
| Range validation in the stored format | No | Limits are presentation (D6) | A width that breaks layout despite the desktop clamp |
| Width per folder | No | Owner chose one per side (S3) | Owner asks for it |
| Throttling drag rebuilds | No | A drag lays out the same as a window resize, which is not throttled | A profile showing drag frames over 16 ms with many terminals |
| Saving floating state | No | Drawing excludes it (D7) | Owner asks |
| Native minimum window size | No | Out of scope (S5); the centre takes what is left | Owner asks after the walk |

## Risks / Trade-offs

- [A floating Sessions panel covers the right side of the chat, including its scroll bar] → It closes on a click in the centre or Escape, and it leaves at least 160 px of the chat visible.
- [Taking focus at drag start moves keyboard focus away from a terminal] → On drag end or cancel, focus goes back to the node that had it before the drag.
- [Two `setting` keys are a format future changes must keep] → ADR 0023 names them, and C4 records why they are not columns.
- [The 600 px centre minimum is fixed for all views, including terminals] → One constant (S2); the walk checks it with a chat, the narrowest common view.

## ADRs

- **In force, constraining this change:** ADR 0020 (semantic theme: the edge's colours and sizes come from tokens), ADR 0021 (one surface per workspace: widths are not per surface), ADR 0022 (frame preferences saved at the snapshot's revision; its 1440 px consequence is amended), ADR 0017 (tests never gate on elapsed time).
- **To record during apply:** ADR 0023, "Panel widths and the small-window rule". It records D1's fit rule replacing the fixed 1440 px switch (amending D59's right-panel line and ADR 0022's consequence for the one panel built), D5's storage as two `setting` rows at the snapshot revision with no store or protocol version change, and C3. The same task updates `openspec/architecture.md`'s ADR index.
