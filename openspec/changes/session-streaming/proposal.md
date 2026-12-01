# Session streaming

## Why

Every transcript update currently reaches the workbench, even when the chat is hidden. M2 needs three agents to stream without redrawing each other's panes or the workbench before more UI is built ([roadmap change 7](../../roadmap.md#now-m2---daily-driver-workbench-windows), [D60](../document-kumiko-direction/design.md#d60-stream-agent-replies-without-redrawing-the-window)). Count-based tests will check rebuilds, batches and block renders; a `[user]` task will record the Windows walk with three agents streaming at once. The PR will link screenshots or a clip showing that run and **Jump to latest**.

## What Changes

- Give each session its own desktop notifier. Text updates only its visible chat; a hidden chat catches up when shown, without losing the session or its place. Actual session status changes still reach the tab strip.
- Batch text in the host and desktop without losing text or reordering it across tool, permission or turn events. Permission requests and answers and Stop still use priority control. A control acknowledgement does not mean native work finished. An OMP approval not yet read from native output can still wait behind its run's full event queue ([ADR 0012 decision 2](../../../docs/adr/0012-agent-session-transport-and-qualification.md#decision), [ADR 0018 decision 4](../../../docs/adr/0018-omp-approvals-and-private-host-tools.md#decision)).
- Render agent replies as Markdown in blocks. Keep settled blocks intact and update a block when later text changes its rendering, including a link reference defined later in the same message. A completed message renders the same as a full render of its text.
- Follow the stream until the reader scrolls away. Show **Jump to latest** with a count of new lines, as in the [approved final mockup](../../../design/ux-pass-2026-11/final.html#co=kumiko-stream&scroll=1). Jump returns to the bottom and resumes following.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `agent-sessions`: isolated live chat updates, hidden-pane catch-up, ordered display, Markdown, and following the latest output.
- `desktop-host-protocol`: ordered text batching on the existing transcript channel, with permission and Stop progress independent of transcript delivery.

## Impact

Touches the host's shared agent event path, desktop session state and transcript view, and their tests. Both peers can opt into a transcript position on the existing permission notification (`agent-stream-order`, owner decision on Itsaplan item 223, event `e6060`). There is no new required capability, method, channel, protocol version, database migration, transcript journal, runtime policy change, or workbench redesign. The Windows walk and UI evidence do not replace the required automated checks, including OMP approval and Stop at zero transcript credit with room in the host queue.

## Decision Making

DECISION_MAKING: autonomous
Source: setting

### S1: Ship streaming as change 7, before the next workbench UI

- **Choice:** Deliver D60 for the existing runtime integrations and workbench. Use the approved final mockup and the current desktop widgets; leave theme tokens, per-checkout surfaces and Needs you to their roadmap changes.
- **Rejected:** Bundle streaming with the new workbench frame or defer it until that frame ships.
- **Reversal cost:** Medium; later views would inherit the current workbench-wide invalidation path.
- **Important:** Yes; changes what users see and sets the state boundary for later views.
- **Chosen by:** user (D60 and M2 roadmap).

### S2: Keep transport and recovery boundaries unchanged

- **Choice:** Retain the credited transcript channel and independent priority control, the existing OMP native output limit, and memory-only display transcripts. Do not change runtime admission, approval policy, or saved-session identity.
- **Rejected:** Add a native approval transport or a durable transcript backfill to avoid the existing backpressure limit.
- **Reversal cost:** High; those alternatives change IPC or persistence contracts.
- **Important:** Yes; binds transport and privacy boundaries.
- **Chosen by:** user (D60 and D65, ADRs 0012 and 0018).

### S3: Add to the existing session and protocol specifications

- **Choice:** Keep chat behavior in `agent-sessions` and host-facing delivery behavior in `desktop-host-protocol`. Use the existing OMP approval and Stop requirements as carried constraints.
- **Rejected:** Create a separate streaming capability or restate the shared contract in every runtime spec.
- **Reversal cost:** Low; only the organization of requirements would move.
- **Important:** No.
- **Chosen by:** agent.

The automatic branch gate requires the current checkout to be on main. Orca had already created the assigned `feat/session-streaming` checkout. The manual gate confirmed that it was clean and at `629c356`, that local and freshly fetched remote main matched that base, and that neither held an archive for `session-streaming`. The installed, pinned Specwright 0.39.1 reported interface 3; no shared checkout or tool installation was changed.

## Release Notes

Agent replies stream without redrawing other chats or the workbench. Replies render as Markdown, and **Jump to latest** returns to the live reply after you scroll back.
