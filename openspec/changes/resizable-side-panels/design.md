# Design

## Triage

| Trigger | Applies? | Evidence |
|---|---|---|
| T1 Components (new component, or 3+ with directed relationships) | yes | A new edge widget and a new pure layout rule. They connect the page row (`workbench_page.dart:132-147`), the sidebar (`project_sidebar.dart:98-106`), the Sessions slot (`project_sessions.dart:50-83`), the controller and the host store. |
| T2 State (persistent state, caches, 3+ state machine) | yes | Two saved widths join the host's `setting` rows. The edge has idle, hovered, dragging, past-collapse and focused states. A panel has beside, rail-closed and floating presentations. |
| T3 Concurrency (background work, workers/isolates, async, retries) | yes | Widths go through the existing debounced saver, its stale resend and its Retry (`layout_saver.dart:93-100`, `:246-276`). No new async path. |
| T4 Boundaries (data format, migration, shared interface, IPC, external) | yes | `workbench/save` and `project/preferences` gain an optional `panelWidths` field. The host stores it in the existing `setting` table. |
| T5 Volume (grows without a fixed bound) | no | Two numbers in total, not one per folder. |
| T6 Risk (security, money, data loss, unrecoverable user data) | no | Widths are preferences. No layout, session target or file is read or written differently. |

TIER: FULL

## Context

The proposal says what changes and why. The owner-approved drawing in `design/resizable-side-panels/index.html` holds the acceptance views. Its `resolve()` function is the reference for the numbers in the specs, with two corrections from the design review: unavailable Sessions takes no rail, and the active edge is clamped before the panels are resolved (D1, D4). On 2026-12-19, after review round 2, the owner confirmed the drawing's drag behaviour: a drag never narrows the other panel, and a squeezed one may grow back toward its saved width.

- **Row.** The page body is a `Row` of `ProjectSidebar` and an `Expanded` `ProjectSessions` that wraps the centre, both given the body width from one `LayoutBuilder` (`packages/desktop/lib/src/workbench_page.dart:132-147`).
- **Sidebar width.** The sidebar is a fixed-width container: 44 when collapsed, else a tier by window width (`packages/desktop/lib/src/project_sidebar.dart:98-106`, `packages/desktop/lib/src/layout_geometry.dart:4`, `:11-15`). Its collapse button calls `setSidebarCollapsed(true)` (`project_sidebar.dart:218`), and the rail's button calls it with false (`project_sidebar.dart:149`).
- **Sessions slot.** `ProjectSessions` keeps the centre in one `Expanded` slot and changes only the siblings on its right (`packages/desktop/lib/src/project_sessions.dart:11-12`, `:64-82`). Sessions is available for a saved folder or a capacity preview and absent on Scratch (`project_sessions.dart:52`). The panel's open state is the folder's saved preference only when the window is wide and no preview shows; otherwise it is a local toggle that never writes the folder's preference (`project_sessions.dart:33-62`). `wide` is a fixed 1440 test (`project_sessions.dart:31`, `layout_geometry.dart:5`). Below it the strip always shows, and the panel shows beside it when toggled open (`project_sessions.dart:74-80`), which is screenshot 7. Sessions widths are tiers too (`layout_geometry.dart:17-21`).
- **Existing resize handle.** Splits inside a tab use a 6 px `MouseRegion` with `SystemMouseCursors.resizeColumn` around a `GestureDetector` (`workbench_page.dart:1196-1222`, `layout_geometry.dart:30`). It writes the ratio through the controller on every drag update (`workbench_page.dart:1174-1177`, `workbench_controller.dart:1605-1609`). It has no keyboard path and no semantics.
- **Saved preferences beside the snapshot.** The desktop keeps hidden panels in a controller set (`packages/desktop/lib/src/workbench_controller.dart:294`). `setPanelHidden` changes the set and marks the snapshot dirty without changing the document (`workbench_controller.dart:1614-1628`). Each save sends the set as a separate `hiddenPanels` argument of the same `workbenchSave` call (`workbench_controller.dart:640-647`). The protocol budgets it apart from the snapshot (`packages/host_protocol/lib/src/messages.dart:1001-1039`, `packages/host_protocol/lib/src/project_messages.dart:5`, `:46-57`). The desktop reads it back through a revision-matched `projectPreferences` call after the load, and keeps toggles the user made since (`workbench_controller.dart:443-485`). The host answers that read only for the stored revision (`packages/host/lib/src/workbench_store.dart:54-66`, `packages/host/lib/src/workbench_service.dart:38-39`).
- **Saver.** `change` restarts a 500 ms quiet timer and starts a 2 s dirty-age timer once (`packages/desktop/lib/src/layout_saver.dart:93-100`; defaults at `:28-29`). Either expiry dispatches the newest snapshot, at most two unanswered at a time (`layout_saver.dart:46`, `:151-187`). A stale answer raises the revision counter and sends the newest local snapshot again, up to three times; other failures keep the snapshot dirty with a notice (`layout_saver.dart:40`, `:246-276`). Retry sends at once (`layout_saver.dart:109-117`), and the page shows the notice with a Retry button (`workbench_page.dart:207-218`).
- **Host save.** The host decodes the snapshot and checks it against the 384 KiB bound (`workbench_store.dart:185-198`; ADR 0021 decision 5, `openspec/architecture.md:243`). It writes surfaces, hidden panels and `workbench_state` in one ledger transaction that refuses a revision not above the stored one (`workbench_service.dart:47-70`, `workbench_store.dart:242-279`). A load holds surfaces back until the snapshot and the load answer fit their bounds (`workbench_store.dart:153-177`). A `setting(key, value)` table already exists (`packages/host/lib/src/store/store.dart:90-93`) and other services upsert keys in it (`packages/host/lib/src/profiles/profile_service.dart:276`).
- **Selection and keyboard focus.** Choosing a folder calls `selectWorkspace`, which installs the layout with `refocus: true` (`workbench_controller.dart:1666-1675`). Keyboard focus then goes to the focused pane only when it is a chat prompt or a terminal; any other view lets focus go, and a surface without a focused pane gets nothing (`workbench_controller.dart:754-783`). A surface without a tab shows `_EmptyState`, and a capacity preview shows `_NotOpened` (`workbench_page.dart:634-637`).
- **Resource row.** The architecture's project-frame row gives preferences a 16 KiB budget separate from the layout budget (`openspec/architecture.md:250`).
- **ADR 0022.** Its consequences say: "Below 1440 logical pixels, open the panel temporarily from the strip" (`docs/adr/0022-derived-projects-and-frame-preferences.md:30`). Panel visibility is saved at the snapshot's revision and read separately (decision 2), and frame preferences must not displace layouts (decision 3).

## Decisions

### D1: One pure layout rule decides every panel's presentation and width

- **Choice:** A pure function in `layout_geometry.dart` takes the body width, both wanted widths, `sidebarCollapsed`, and the Sessions state: `unavailable` (Scratch with no preview), `shown` or `hidden`. It returns each panel's presentation (beside, rail, absent), shown width, the centre width, each edge's current maximum and each floating width. The order is: shrink Sessions to 240, then Projects to 200, then Sessions to its rail, then Projects to its rail. Unavailable Sessions takes no width and no rail. A Sessions rail shows whenever Sessions is available and does not fit, whatever its visibility. An edge beside the centre has the maximum min(panel maximum, body width − other panel's shown width − 600). A floating edge has the maximum max(panel minimum, min(panel maximum, body width − 88 − 160)), and its shown width is the wanted width clamped to [minimum, that maximum]; pointer, keys and the semantics actions all use the maximum of the edge being moved. A collapsed sidebar is `canExpand` when expanding it would leave it beside the centre under the same rule. Sessions shown or hidden includes the page's preview toggle (D4). The page calls it once per build and hands the result to the sidebar, the Sessions slot and the floating layer.
- **Rejected:** Each panel decides from the window width, as today, because whether Sessions fits depends on the sidebar's shown width and the reverse. A `MultiSplitView`-style package, which would own the row and become an ancestor of the centre (D3).
- **Reversal cost:** Low.
- **Important:** yes, changes what users see.
- **Chosen by:** user (the approved drawing's rule); the unavailable state, floating maximum and `canExpand` are agent clarifications from review

### D2: One edge widget, a slider over a drag target

- **Choice:** A new `PanelEdge` widget sits inside each panel, 6 px wide on its edge next to the centre, as the last child of the panel's `Stack`, so Tab reaches it after the panel's controls. Pointer: `MouseRegion(cursor: resizeColumn)`, horizontal drag and double-click reset. Keyboard: `Focus` with Left, Right, Home, End, Enter and Escape. `Semantics(slider: true)` with label, value in px, and increase and decrease. Drawing: nothing at rest beyond the panel's 1 px border; a 2 px accent line and grip on hover, drag or keyboard focus; the error colour past the collapse point. Colours and sizes come from theme tokens (ADR 0020). The edge owns no width: it reports the pointer's asked width, and the page clamps it (D4).
- **Rejected:** Reusing the split handle, which has no keyboard or semantics and writes the controller per drag update. A visible slider control, which is the wrong affordance at an edge.
- **Reversal cost:** Low.
- **Important:** yes, changes what users see.
- **Chosen by:** user (drawing), widget shape by agent

### D3: The centre's ancestors never change

- **Choice:** The body becomes a `Stack` whose first child is today's `Row`, always present, with a floating panel as a later `Positioned` child. Moving a panel between beside, rail and floating changes only siblings of the centre's `Expanded` slot and the stack's later children, never the centre's ancestor chain. This keeps the rule in `project_sessions.dart:11-12` for every new state.
- **Rejected:** Wrapping the centre in a `Stack` only while a panel floats, which would reparent every terminal and chat on open and close and lose their state.
- **Reversal cost:** Low.
- **Important:** no.
- **Chosen by:** agent

### D4: The page owns the live drag; the controller writes once at the end

- **Choice:** The page holds one active drag: its side, its starting width, the raw asked width and a drag id. Each update clamps the asked width to the side's minimum and the current edge maximum from D1 for the presentation the drag started in, and feeds only that clamped value to D1. The other panel is never narrowed; if it was squeezed below its wanted width, D1 lets it grow back toward that width as the drag frees room, as the drawing does and as the owner confirmed. Its saved width does not change. The raw width decides only whether the edge shows past-collapse. Drag end with a raw width at or above minimum − 64 calls `setPanelWidth(side, clamped)`. Below it, release collapses by the panel's presentation: beside Projects calls `setSidebarCollapsed(true)`; beside Sessions on a saved folder calls `setPanelHidden(folder, true)`; beside Sessions on a preview closes the preview toggle; a floating panel closes the float. None of these writes a width. Escape or a gesture cancel drops the drag. The drag also records the presentation it started in (beside or floating). After each layout the page checks that the side still has an edge in that same presentation; if not, even when the side now has an edge in the other presentation, it drops the drag at once, and any later end or update carrying that drag id is ignored. Key steps and reset call `setPanelWidth` directly, clamped the same way. The preview's Sessions toggle moves from `ProjectSessions` to the page, beside the floating side, so every input of D1 has one owner that rebuilds the resolver; it resets when the selected folder or the preview changes, as today, and never writes the folder's preference.
- **Rejected:** Holding the other panel at its shown width for the whole drag, which the owner declined (it would jump on release). Writing the controller on every update, as the split handle does: every frame would rebuild every controller listener and restart the saver's debounce. Relying on a gesture cancel callback when the edge is removed, which Flutter does not promise for a widget taken out mid-drag. Keeping the preview toggle in `ProjectSessions`, whose local rebuild cannot reach the resolver that also sizes the sidebar.
- **Reversal cost:** Low.
- **Important:** yes, changes what users see (the other panel may grow during a drag).
- **Chosen by:** user (option A, 2026-12-19); drag validity and toggle ownership by agent

### D5: Widths travel beside the snapshot, as hidden panels do, and are stored as two `setting` rows

- **Choice:** The controller keeps `sidebarWidth` and `sessionsWidth` as nullable doubles next to `_hiddenPanels`. `setPanelWidth` changes them and marks the snapshot dirty the way `setPanelHidden` does. Each save sends `panelWidths: {sidebar?, sessions?}` as a separate argument of `workbenchSave`, so a resend after a stale answer carries the current widths. `WorkbenchSaveParams` decodes it as optional: absent means "leave the stored widths"; present replaces both, and a side left out clears its row. Each value must be a finite number above 0 and no other key is allowed, else `invalidParams`. The host writes rows `workbench.sidebarWidth` and `workbench.sessionsWidth` inside the same `write` as the snapshot and reads them in `hiddenPanels(revision)`'s revision-matched read, which becomes a preferences read returning both. `ProjectPreferencesResult` gains the optional field. The desktop adopts read widths under the same rule as hidden panels: a width the user changed since the last acknowledged save is kept. The snapshot, the domain package, the protocol version and the store version do not change.
- **Rejected:** Keys inside the workbench snapshot, as the drawing's note proposed: they count against the 384 KiB bound, so a snapshot at the limit would refuse every save after the first width change, and the load would hold back surfaces to make room, against ADR 0022 decision 3. New `workbench_state` columns, which need store version 10 and make every older host refuse the store for two numbers.
- **Reversal cost:** Medium: the field and the row keys are a stored and wire format.
- **Important:** yes, binds future changes (data format).
- **Chosen by:** agent

### D6: The limits live in the desktop, not in the stored format

- **Choice:** Minimums, maximums, the 600 px centre minimum, the 16 px step and the 64 px collapse threshold are desktop constants next to the existing geometry. The protocol and the host only check that a stored width is a finite positive number. The desktop clamps a stored width when it shows it and keeps the stored value until that edge moves.
- **Rejected:** Range checks in the protocol decoder, which would make a later change to a limit refuse stored widths.
- **Reversal cost:** Low.
- **Important:** no.
- **Chosen by:** agent

### D7: Floating panels are temporary page state, one at a time

- **Choice:** The page holds at most one floating side. Sessions' rail opens it floating. The sidebar's rail button expands it in place when D1 says `canExpand`, as today; otherwise it floats and the saved collapsed state stays. A float closes on Escape when no drag is active (D8), a tap in the centre outside it, its rail icon, a choice in it, a folder switch, the other side opening, the side leaving rail presentation, or, for a sidebar the user collapsed, D1 turning `canExpand` true; that close keeps the saved collapsed state, drops any drag on its edge (D4) and returns focus to the Projects rail button, which stays. Focus after a close: Escape, the rail icon and the other side opening return it to the rail button that opened the float. A centre tap also acts on what it hits, and focus goes where the tap puts it, a terminal included; a tap on empty centre space leaves focus where the user last put it, and only focus that was lost (it sat in the float) goes back to where it was when the float opened, which the page records then (owner's decisions of 2026-12-19, after pre-ship reviews 13, 14 and 16); a choice leaves it where the selection code puts it, on a chat prompt or terminal (`workbench_controller.dart:754-783`); the side leaving rail presentation removes the opener, so focus goes to the centre's focused pane. Where that code gives no target (no pane, a pane without keyboard input, a preview), the page focuses a `Focus` node wrapping the centre slot, from which Tab reaches the empty state's or preview's actions. The node is part of the centre's fixed ancestors (D3), so it adds no reparenting.
- **Rejected:** A modal route, which blocks the centre. Saving the open state, which the drawing excludes.
- **Reversal cost:** Low.
- **Important:** yes, changes what users see.
- **Chosen by:** user (drawing); focus targets and the centre fallback by agent from review

### D8: Escape cancels a drag through the edge's focus

- **Choice:** A drag start requests focus for the edge, so Escape reaches it while the button is held. On drag end or cancel, focus returns to the node that had it before the drag. During a drag Escape cancels only the drag and is not passed on, so a floating panel stays open; the next Escape closes it (D7), as in the drawing (`index.html:477-480`).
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
| S6 | Other panel during a drag | Never narrowed; a squeezed one may grow back toward its saved width | Hold it at its shown width for the whole drag | Low | yes | user |
| D1 | Layout rule | One pure function, with unavailable Sessions, floating maximum and `canExpand` | Per-panel window tests, split package | Low | yes | user |
| D2 | Edge widget | `PanelEdge` slider over a 6 px target | Reuse split handle, visible slider | Low | yes | user |
| D3 | Centre ancestors | Constant `Stack` around the row | Stack only while floating | Low | no | agent |
| D4 | Live drag | Never narrow the other panel, let a squeezed one grow back; drag id with start presentation; preview toggle in the page | Hold the other panel still, write per frame, cancel callback | Low | yes | user |
| D5 | Storage | `panelWidths` beside the save, two `setting` rows | Snapshot keys, new columns | Medium | yes | agent |
| D6 | Limits | Desktop constants; storage checks finite > 0 | Range checks in the decoder | Low | no | agent |
| D7 | Floating panels | Page state, one side, focus targets with a centre fallback | Modal route, saved state | Low | yes | user |
| D8 | Escape in a drag | Edge takes focus at drag start | Global key handler | Low | no | agent |

## Assumptions

None.

## Carried constraints

- **C1:** The centre's ancestor chain never changes when a panel moves between beside, rail and floating; only siblings and later stack children change. Kind: invariant. Destination: doc comment: packages/desktop/lib/src/workbench_page.dart the body `Stack` built in `WorkbenchPage.build`
- **C2:** Stored panel widths are checked only as finite positive numbers; the limits are presentation and may change without a store or protocol change. Kind: invariant. Destination: doc comment: packages/host_protocol/lib/src/messages.dart `WorkbenchSaveParams.panelWidths`
- **C3:** The Sessions rail follows fit, not a fixed window width. The change that adds a second right-panel tab decides where its tab row goes. Kind: deliberate gap. Destination: ADR 0023
- **C4:** Widths travel beside the snapshot and are stored as `setting` rows at its revision, not as snapshot keys or store columns, so they never count against the snapshot bound and older hosts keep opening the store. Kind: rejected alternative. Destination: ADR 0023
- **C5:** A window resize never writes a width, visibility or collapsed state. Kind: invariant. Destination: spec: specs/workbench-layout/spec.md → Requirement: Side panels give way in a small window
- **C6:** Drag updates and cancelled drags never write a width or start a save; only a drag end, a key step or a reset does. Kind: invariant. Destination: spec: specs/workbench-layout/spec.md → Requirement: Panel widths are saved with the workbench
- **C7:** At most one panel floats, and whether it floats is never saved. Kind: invariant. Destination: spec: specs/workbench-layout/spec.md → Requirement: A panel opened from its rail floats over the centre
- **C8:** A drag never narrows the other panel, and a panel squeezed by the window may grow back toward its saved width while the other edge moves; holding the other panel still for the whole drag was rejected by the owner. Kind: rejected alternative. Destination: spec: specs/workbench-layout/spec.md → Requirement: Side panels resize from their inner edge

## Diagrams (FULL)

Components (T1):

```mermaid
graph LR
  LB[Body LayoutBuilder] --> R[resolvePanels<br/>layout_geometry.dart]
  CW[Controller widths<br/>and sidebarCollapsed] --> R
  SS0[Sessions state<br/>unavailable, shown, hidden] --> R
  OV[Page state<br/>active drag, floating side] --> R
  R --> SB[ProjectSidebar<br/>beside, rail]
  R --> SS[ProjectSessions<br/>beside, rail, absent]
  R --> FL[Floating layer]
  SB --> E1[PanelEdge Projects]
  SS --> E2[PanelEdge Sessions]
  FL --> E3[PanelEdge of the float]
  E1 -->|asked width| OV
  E2 -->|asked width| OV
  E3 -->|asked width| OV
  OV -->|end, key, reset| C[WorkbenchController.setPanelWidth]
  C --> S[LayoutSaver] --> H[Host workbench save<br/>snapshot + hiddenPanels + panelWidths]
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
  Dragging --> PastCollapse: raw width < min - 64
  PastCollapse --> Dragging: raw width >= min - 64
  Dragging --> Idle: release / save clamped width
  PastCollapse --> Idle: release / collapse by presentation, no width
  Dragging --> Idle: Escape, cancel or edge removed / restore start width
  PastCollapse --> Idle: Escape, cancel or edge removed / restore start width
```

Save and load (T3, T4):

```mermaid
sequenceDiagram
  participant E as PanelEdge
  participant P as Page
  participant C as Controller
  participant S as LayoutSaver
  participant H as Host
  E->>P: asked width per drag update
  P->>P: clamp to edge maximum, resolvePanels (no save)
  E->>P: release
  P->>C: setPanelWidth(side, w)
  C->>S: change(snapshot)
  S-->>S: 500 ms quiet or 2 s dirty age
  S->>H: workbench/save(snapshot, revision, hiddenPanels, panelWidths)
  H->>H: one transaction: surfaces, frame_preference, setting rows, workbench_state
  alt stale
    H-->>S: stale-revision
    S->>H: resend with the controller's current widths
  else failure
    H-->>S: error
    S-->>P: notice with Retry; width stays shown
  end
  Note over C,H: load: workbench/load, then project/preferences(revision) returns hiddenPanels and panelWidths
```

## State & Ownership (FULL)

| State | Owner (sole writer) | Lifetime | Invalidation / rebuild | Authoritative copy |
|---|---|---|---|---|
| Saved Projects and Sessions widths | `WorkbenchController.setPanelWidth`; the load adopts read values under the hidden-panel rule | Until reset or a new value | Replaced by a drag end, key step or reset | The controller's values; the host's `setting` rows at the stored revision once a save lands |
| Active drag (side, start width, start presentation, raw, id) | The page state | One drag | Dropped at end, cancel, Escape, or when its edge leaves the layout | Page state |
| Floating side (none, Projects, Sessions) | The page state | Until closed | D7's close events | Page state, never saved |
| Preview Sessions toggle | The page state (moved from `ProjectSessions`) | Until the preview or folder changes | Reset on a folder or preview change, as `project_sessions.dart:40-47` does today | Page state, never saved |
| Shown widths and presentations | `resolvePanels`, pure | One build | Recomputed every build | Derived, never stored |
| `sidebarCollapsed`, folder Sessions visibility | Unchanged owners | As today | As today | As today |
| Edge hover, focus and drag visuals | `PanelEdge` | While mounted | Reset on dispose | Widget state |

## Failure & Visibility (FULL)

| Component | Fails / dies mid-operation → | Recovery | Retry safe? | Who finds out |
|---|---|---|---|---|
| Save carrying widths | Host refuses or is gone | The saver keeps the snapshot dirty and shows the existing notice with Retry | Yes: each save replaces the snapshot, hidden panels and widths whole | User (notice) |
| Stale answer | An earlier save of this desktop raced it | The saver resends at a higher revision; the resend reads the controller's current widths, so the desktop's latest widths win | Yes | Nobody needs to: the resend stores the current state |
| Invalid `panelWidths` | Host answers `invalidParams` | Nothing stored; the save notice shows | No, until fixed; only a bug sends one | User (notice), protocol test |
| Drag interrupted (edge removed, pointer cancel) | No end event, or a late one | The page drops the drag when the edge leaves; a late end with that drag id is ignored | Yes | Nobody needs to: nothing changed |
| Host older than the desktop | `panelWidths` ignored by its decoder | Widths not stored; panels show defaults after restart | Yes | User sees defaults; the desktop and host ship together, so this needs a mixed install |
| Desktop older than the host | Saves without `panelWidths` | Stored widths unchanged | Yes | Nobody |

## Resource Bounds (FULL)

| Queue / buffer / cache / transfer | Bound | At the bound | Timeout | At 10x / 100x |
|---|---|---|---|---|
| `panelWidths` on the wire | A fixed shape: at most the keys `sidebar` and `sessions`, each a finite JSON number. Dart writes a finite double in at most 24 characters, so the canonical object is under 80 bytes. It is in addition to the 16 KiB hidden-panel allowance and the 384 KiB snapshot bound, and reduces neither; the incoming request stays under the existing control-message bound | Any other shape or value is refused as invalid parameters | Saver's existing deadline | Not per folder, so no growth |
| Saves from one drag | One `change` at the end | As any layout change | As today | Independent of drag length |
| Saves from held arrow keys | One `change` per step; the saver dispatches after 500 ms quiet or 2 s dirty age, with at most two unanswered (`layout_saver.dart:28-29`, `:46`, `:93-100`, `:151-187`) | About one save per 2 s while the key is held, then one after release | As today | Holding 10x longer sends 10x more saves at the same rate, as any repeated layout change does |
| Rebuilds per drag frame | One page body layout | Same as a window resize | None | Terminals relayout per frame as they do on a window resize |

## Flow & State Gaps (FULL)

- **Window resize during a drag:** D1 uses the current width. If the edge is still shown in the presentation the drag started in, the drag goes on and its clamp follows the new maximum. If the panel becomes a rail, or a floating panel moves beside the centre, the page drops the drag (D4).
- **Folder switch during a drag:** the widths are global, so a Projects drag continues. A Sessions drag whose panel disappears, because the new folder hides Sessions or is Scratch, is dropped.
- **Release to collapse a floating panel:** the float closes; nothing else changes (D4).
- **Key step at a limit:** the width does not change and no save is sent.
- **Reset while the window clamps the default:** the saved width is cleared and the shown width is the default clamped by D1.
- **Stale race:** the resend carries the controller's current widths (D5), so a width set after the stale save was taken is not lost.
- **Restart mid-save:** the host stores all of a save or none of it (one transaction), so the widths match the stored layout revision.
- **Preference read races a save:** the read is revision-matched and refused as stale; the desktop then reloads, as it does for hidden panels (`workbench_controller.dart:446-458`).

## Mechanism Ledger (FULL)

| Mechanism | Built? | Why (harm nobody catches / expensive later) | Evidence that would change the call |
|---|---|---|---|
| Separate `panelWidths` field outside the snapshot | Yes | Inside the snapshot a near-limit workbench would refuse every save (harm), and moving it later changes a stored format (expensive) | None |
| Drag id with start presentation that ignores a late end | Yes | Without it a release after a removed or replaced edge could save a width the user never saw | None |
| Centre focus fallback node | Yes | Without it, closing a float over an empty folder or preview leaves focus nowhere and keyboard users are stuck | None |
| Store version bump | No | Two `setting` rows need no schema change, and a bump would make older hosts refuse the store | A need to query widths per folder |
| Protocol capability for `panelWidths` | No | Both peers treat the field as optional, and desktop and host ship together; a mixed install only loses saved widths | A peer that refuses unknown fields |
| Range validation in the stored format | No | Limits are presentation (D6) | A width that breaks layout despite the desktop clamp |
| Width per folder | No | Owner chose one per side (S3) | Owner asks for it |
| Throttling drag rebuilds | No | A drag lays out the same as a window resize, which is not throttled | A profile showing drag frames over 16 ms with many terminals |
| Saving floating state | No | Drawing excludes it (D7) | Owner asks |
| Native minimum window size | No | Out of scope (S5); the centre takes what is left | Owner asks after the walk |

## Risks / Trade-offs

- [A floating Sessions panel can cover most of the centre; at 1024 px with Projects at 380 a 560 px float leaves 40 px of a 600 px centre in view] → It is temporary, it closes on a click in the centre or Escape, and its width follows the user's own setting.
- [Taking focus at drag start moves keyboard focus away from a terminal] → Focus goes back to the node that had it before the drag (D8).
- [`panelWidths` and two `setting` keys are a format future changes must keep] → ADR 0023 names them, and C4 records why they are not snapshot keys or columns.
- [The 600 px centre minimum is fixed for all views, including terminals] → One constant (S2); the walk checks it with a chat, the narrowest common view.

## ADRs

- **In force, constraining this change:** ADR 0017 (tests never gate on elapsed time: drag, debounce and focus tests use fake clocks and events), ADR 0020 (semantic theme: the edge's colours and sizes come from tokens), ADR 0021 (one surface per workspace: widths are not per surface), ADR 0022 (frame preferences saved at the snapshot's revision, read separately, never displacing layouts; its 1440 px consequence is amended).
- **To record during apply:** ADR 0023, "Panel widths and the small-window rule". It records D1's fit rule replacing the fixed 1440 px switch (amending D59's right-panel line and ADR 0022's consequence for the one panel built), D5's `panelWidths` field and its two `setting` rows at the save's revision with no store or protocol version change, and C3 and C4. The same task updates `openspec/architecture.md`'s ADR index and adds `panelWidths` to its project-frame resource row as an addition to the 16 KiB preference budget.
