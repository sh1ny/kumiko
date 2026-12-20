# Proposal

## Why

Claude Code, Codex and OMP chats in Kumiko each look different, and none of them folds long output. The owner asked on 2026-12-18 (Itsaplan item 538) for one structure across agents, and for output that the CLI agents fold behind Ctrl+O to fold the same way here. In the project-frame build, an OMP `read` of a skill file put every line of the file inline under the raw status history "in_progress → completed" and the raw JSON input.

The desktop already draws every agent with one renderer. The differences come from what each adapter mapping puts into the normalized tool event:
- Claude (ACP) sends titles, kinds and locations.
- Codex sends the command line as the title and its own item types and camelCase statuses.
- OMP sends the bare tool name and an "Input: {json}" text block in front of the whole result.

The renderer shows all of that as it arrives. It also treats only `end_turn` as a normal turn end. Codex already maps its `completed` to `end_turn`, but OMP sends `completed`, so OMP chats print "Turn ended: completed" after every reply.

The design review returned REVISE twice. Its hardest open finding was about turn ownership: which running calls a turn's ending should settle, and when a "working" line should show. Steering, late transcript data and eviction all make that unreliable. On 2026-12-18 the owner chose to split it out. This change keeps the shared look, folding, Ctrl+O, the top-edge fix and the host tool fields, and fixes the OMP end line in the host. Turn endings that settle calls and the working line for silent Codex waits (item 539) move to a follow-up change, M2-F5.

The owner's screenshots of 2026-12-18 also show the first visible transcript line cut off right under the pane's header lines (*Delegated activity*, *Kumiko tools*), in a small and a large window. The transcript list owns this: it sits flush under those lines with its top padding inside the scrolled area, so a half-scrolled row is cut exactly where the header text ends.

This serves M2, *Daily-driver workbench (Windows)*. It advances the first exit criterion: Codex and OMP "show tool activity" behind the shared session model. It also advances the daily-use criterion, since chats become readable while agents work. A `[user]` task in tasks.md checks it with a Windows walk of all three agents. The change is not in M2's numbered list. It is added to the roadmap's tracked follow-ups as M2-F3, the same way `agent-chat-composer-keys` (M2-F1) was.

The branch gate was checked by hand: the coordinator created `feat/agent-transcript-structure` clean at main `bbf5322` before the change started. Specwright's gate stopped only because the checkout was already on that branch, and the coordinator approved scaffolding the change there.

## What Changes

- **One transcript structure.**
  - A turn is the user's message, then the agent's blocks in arrival order: thinking, text, tool calls, plan and approvals. Questions keep their place below the transcript.
  - A normal turn end shows nothing; other turn ends keep their one end line.
  - The host reports a normal OMP end as `end_turn`, as it already does for Codex, so "Turn ended: completed" no longer follows normal OMP replies.
- **One tool-call line.**
  - The line shows a status mark, a verb from a shared set (Read, Edit, Write, Run, Search, Fetch, Agent, or `server.tool` for MCP), the subject (path, command or pattern) and a summary (line or match count, added and removed lines, exit code when reported).
  - A tool outside the set keeps its native name.
  - The raw status history is no longer shown. Input appears as a key/value list when the item is open, never as raw JSON text.
- **Folding.**
  - Tool output and thinking start folded with a short preview. Failed tools keep their last lines. Running tools show their live last lines. Edits show their diff; the host counts added and removed lines and says whether a diff is unified.
  - A click on an item's header, or Enter/Space when it has focus, opens or folds that item.
  - Ctrl+O in a focused chat opens or folds every item in that chat, and new items follow.
  - Fold state lives in memory only; each chat opens folded.
- **Host normalization.**
  - The host maps each adapter's tool events to shared fields: category, verb, subject, structured bounded input, normalized state and exit code. Sparse updates keep earlier fields.
  - The new fields are optional and additive on the agent event channel, behind a negotiated capability. A desktop without the capability gets today's events.
  - Under the capability, a tool event's fixed part has its own bound, so a long Claude title or many long locations can no longer push it past the event limit.
  - OMP's "Input: {json}" text block is replaced by the structured input. An open OMP card still shows the native tool name.
  - The new text fields pass the same run-secret redaction as titles and content do today.
- **One renderer.** The desktop renders only the shared fields, with no per-agent branches. OMP child views use the same blocks.
- **Running calls show at once.** A tool call shows as a running line as soon as the runtime reports it started, as Codex commands and file changes already do. Codex dynamic tool calls, dropped today, become tool lines too.
- **Clean top edge.** The transcript starts below the header lines with a fixed gap and a visible edge, and clips there, so no row is cut against the header text. Panel resizing and the small-window layout are a separate change.
- **Not in this change (M2-F5):** settling a turn's still-running calls when it ends, a shared ending field, and a working line while a turn runs with no call running.

## Capabilities

### New Capabilities
- `agent-transcript-display`: how any agent's chat transcript is structured and shown: turn shape, block kinds, the tool-call line, folded and open states, previews, per-item toggles and the Ctrl+O chat toggle.

### Modified Capabilities
- `agent-sessions`: *Replies and tool activity stream into the chat* changes from per-runtime tool cards that show title, kind and status "as reported" to the shared tool-call line with a normalized state and folded output. New requirements give the Claude and Codex mapping and status tables and say that sparse updates keep earlier fields.
- `omp-sessions`: a new requirement maps OMP tool names to shared terms by a fixed table, takes the subject only from the one argument the table names, and sends input as bounded names and values instead of a text block. An unrecognized tool keeps its native name, an open card shows the native name, and input loss is marked. A normal OMP turn end is reported as `end_turn`. *OMP root tool events update the corresponding card* is unchanged.
- `desktop-host-protocol`: the agent event channel gains optional normalized tool fields behind capability `agent-transcript-v1`, with fixed names, values and byte bounds, and a bound on a tool event's fixed part.

## Impact

- **Host:** `packages/host/lib/src/agent/normalizer.dart` (ACP), the Codex item mapping in `runtime_driver.dart`, `omp/omp_tool_activity.dart`, `omp/omp_history.dart`, the OMP turn results and redaction in `omp/omp_driver.dart`, and ACP redaction of mapped strings in `agent_session.dart`.
- **Protocol:** `packages/host_protocol/lib/src/agent_events.dart` and the `hello` capability list. The protocol version and the encoder's size bounds are unchanged.
- **Desktop:**
  - `agent_transcript.dart`: the tool model and bounded preview data per tool entry.
  - A new per-chat fold-state object held with the chat's link.
  - `agent_pane_view.dart`: `_readOnlyEntry` and `_toolContent` are replaced by the shared block widgets.
  - `agent_transcript_list.dart`: the top edge, and scroll anchoring when an item opens or folds.
  - The pane: the Ctrl+O shortcut over the list and the composer.
- **Overlap:** the `project-frame` change (heading to its PR) reworks the shell around chats, including `agent_pane_view.dart`. Since the 2026-12-20 amendment it also replaces the pane header lines (S2). It rebases after project-frame merges and resolves any overlap in `agent_pane_view.dart` then.
- **Design:** `design/agent-transcript-structure/transcript-structure.html` holds the drawings. Its working line and its stopped and incomplete marks on a turn's unfinished calls belong to M2-F5 and are not built here.
- **Roadmap:** two tracked follow-ups are added: M2-F3 (this change) and M2-F5 (turn endings and the working line; M2-F4 is `codex-session-speed`).
- **UI evidence rule:** screenshots go to Itsaplan item 538 before the change is called ready.

## Decision Making

DECISION_MAKING: autonomous
- **Source:** setting

### S1: Normalize in the host and render once in the desktop

- **Choice:** The host derives the shared tool fields per adapter and sends them as optional event fields. The desktop has one renderer with no per-agent branches.
- **Rejected:** Desktop-only heuristics over today's events. They would parse OMP's "Input: {json}" text and Codex's command titles in the UI, spread adapter knowledge into the desktop, and break when an adapter's shape changes. A new event kind per runtime was rejected for the same reason.
- **Reversal cost:** medium. The fields become part of the protocol contract.
- **Important:** yes. It binds future changes (a protocol contract).
- **Chosen by:** agent

### S2: The pane header lines become one quiet row (amended 2026-12-20)

- **Choice:** The lines above the transcript ("Delegated activity", "Kumiko tools", the OMP settings note) and the Load/Resume line above the composer become one header row with a details button (design D14). What they say does not change; where and how loudly it is shown does.
- **Rejected:** Leaving them as they are. The owner's walk of the build on 2026-12-20 found them to be noise during a chat. The first version of this decision kept them out of scope because `project-frame` was editing the shell; that change has merged.
- **Reversal cost:** low
- **Important:** yes. It changes what users see.
- **Chosen by:** user. The owner asked for it on 2026-12-20.

### S3: Fold state is not stored

- **Choice:** Each chat opens folded, and its fold state lives only in memory while the pane is loaded.
- **Rejected:** Storing fold state in the layout or per session. Transcripts themselves are never stored (D65), and storing a view preference for content that is not stored adds a format for little gain.
- **Reversal cost:** low
- **Important:** no
- **Chosen by:** agent

### S4: The transcript's top edge is fixed here

- **Choice:** This change gives the transcript a fixed top gap and a visible edge outside the scrolled area, so rows clip at the transcript's own edge. The owner asked for it on 2026-12-18 if the transcript list owns the cause, and it does.
- **Rejected:** Leaving it to project-frame. That change does not touch the header lines or the transcript list.
- **Reversal cost:** low
- **Important:** yes. It changes what users see.
- **Chosen by:** user

### S5: Placement on the roadmap

- **Choice:** M2 tracked follow-up M2-F3, advancing exit criterion 1 and the daily-use criterion, checked by a `[user]` Windows walk.
- **Rejected:** A numbered M2 change. The numbered list is the owner's agreed order, and inserting an entry renumbers the D56-D66 references.
- **Reversal cost:** low
- **Important:** no
- **Chosen by:** agent

### S6: Turn endings and the working line move to a follow-up

- **Choice:** Split. This change keeps the shared look, folding, Ctrl+O, the top-edge fix and the host tool fields, and fixes the OMP end line by mapping OMP `completed` to `end_turn` in the host. Settling a turn's running calls at its end, a shared ending field and the working line for silent Codex waits go to M2-F5.
- **Rejected:** Keeping them here. Two design-review rounds found that the turn boundary breaks under steering, late transcript data and eviction. That is a control-and-transcript ordering problem that needs its own plan.
- **Reversal cost:** low
- **Important:** yes. It changes scope.
- **Chosen by:** user. The owner chose the split on 2026-12-18 after the second REVISE round.
