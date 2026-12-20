# Design

## Triage

| Trigger | Applies? | Evidence |
|---|---|---|
| T1 Components (new component, or 3+ with directed relationships) | yes | Three adapter mappings (ACP `normalizer.dart`, Codex `runtime_driver.dart`, OMP `omp_tool_activity.dart`) feed one shared mapping module, the protocol event and the desktop renderer |
| T2 State (persistent state, caches, 3+ state machine) | yes | Per-chat fold state in desktop memory; the normalized tool state has five values with sparse-update rules |
| T3 Concurrency (background work, workers/isolates, async, retries) | no | Mapping runs inline in the existing ordered event paths; no new async work |
| T4 Boundaries (data format, migration, shared interface, IPC, external) | yes | New optional fields on the agent event channel and a new `hello` capability |
| T5 Volume (grows without a fixed bound) | no | Fold state is one entry per transcript entry, bounded by the transcript's caps of 2000 entries and 8 MiB (`packages/desktop/lib/src/agent/agent_transcript.dart:6-7`) |
| T6 Risk (security, money, data loss, unrecoverable user data) | no | Display only; no stored data. Tool input already crosses today inside `content`, which is redacted; the new fields join the same redaction (D10) |

TIER: FULL

## Context

See proposal.md for the why. The current state the approach depends on:

- **One renderer, raw fields.**
  - Root and child views share one entry renderer (`packages/desktop/lib/src/agent/agent_pane_view.dart:597`, `:695`, `:702-709`).
  - The status history is kept per entry (`agent_transcript.dart:146-150`, capped at 32), and tool updates merge by `toolCallId` (`agent_transcript.dart:125-153`).
  - A turn entry is hidden only when `stopReason == 'end_turn'` (`agent_pane_view.dart:754-756`).
  - Pending questions render outside the transcript list, below it (`agent_pane_view.dart:235-256`).
- **Turn endings.**
  - Codex maps `completed`, `interrupted` and `failed` to `end_turn`, `cancelled` and `error` (`packages/host/lib/src/agent/runtime_driver.dart:1663-1669`).
  - OMP's root prompt result maps `completed` to `completed`, `aborted` to `cancelled` and `error` to `error` with the native message (`packages/host/lib/src/agent/omp/omp_driver.dart:755-759`, `:843-857`). A prompt handled without the agent gets a synthesized `completed` (`omp_driver.dart:564-578`). A subagent's end maps `aborted`, `failed` and other values to `cancelled`, `error` and `completed` (`omp/omp_children.dart:206-213`).
  - The session turns a result into a turn event with `stopReason` and `truncated`; an error without a result becomes a notice (`packages/host/lib/src/agent/agent_session.dart:650-665`). The desktop compares stop reasons only with `end_turn` (`agent_pane_view.dart:754`, `agent_transcript.dart:77`).
- **Claude (ACP).** A tool update keeps `title`, `status`, `kind`, content and locations, with no byte clamp on the title or location paths; raw input is dropped (`packages/host/lib/src/agent/normalizer.dart:36-59`). An update may omit `kind`.
- **Codex.**
  - The driver accepts `item/started`, `item/completed` and the output deltas (`runtime_driver.dart:1614-1624`, `:1741`).
  - A recognized `commandExecution` or `fileChange` already emits a tool event on start (`runtime_driver.dart:2091-2106`). The command goes in the title and `aggregatedOutput` in a text item (`runtime_driver.dart:2015-2031`). A file change has the title "File changes" and one diff item per path (`runtime_driver.dart:2034-2085`).
  - Streamed command output is kept as a bounded prefix (`runtime_driver.dart:1870-1896`).
  - MCP calls set `toolKind: 'mcpToolCall'` (`runtime_driver.dart:2167`). After relationships, reasoning, MCP and plans are handled, other item types do not become tool calls (`runtime_driver.dart:1980-2008`).
  - App-server 0.179.0's schema gives `dynamicToolCall` the status values `inProgress`, `completed` and `failed`, and `commandExecution` and `fileChange` also `declined`. `mcpToolCall` and `dynamicToolCall` carry `arguments`. A `dynamicToolCall` also has optional `success` and `contentItems`, each `inputText` (text) or `inputImage` (an image URL).
  - Encoded content items are truncated per item at `agent_events.dart:376-410`.
- **OMP.** Arguments are encoded as JSON, capped at 4096 bytes, with nesting and elision protection (`omp_tool_activity.dart:16`, `:115-129`). They are sent as a text item "Input: {json}" ahead of the result (`omp_tool_activity.dart:129`). The title is the native tool name (`omp_tool_activity.dart:62-80`, `:175-180`). A run that ends with open tools emits `incomplete` (`omp_tool_activity.dart:191-198`), and children finish separately (`omp_children.dart:200-213`).
- **Event attribution.** Thread identities are checked to be non-empty and at most 4 KiB encoded (`packages/host_protocol/lib/src/agent_events.dart:76-93`); `toolCallId` has no such bound, and Codex composes it from native values (`runtime_driver.dart:2096`, `:2722-2723`).
- **Secret redaction.** ACP updates are redacted as whole JSON before normalization (`agent_session.dart:405`, `:523`, `:591`). OMP redacts only `text`, `title`, `content` and `locations` (`omp/omp_driver.dart:821-840`), on live, child and history routes.
- **Protocol.**
  - Tool events validate `toolCallId`, `title`, `status`, `toolKind`, `content` and `locations`, and keep other keys (`packages/host_protocol/lib/src/agent_events.dart:124-158`).
  - The encoder measures every non-content field as a fixed base and fits a prefix of content items beside it, with loss markers (`agent_events.dart:283-364`). It caps the number of locations at 64 but not their size (`agent_events.dart:293-294`). An event whose base alone is too large is replaced by a too-large marker (`agent_events.dart:368`).
  - Capabilities are string constants (`packages/host_protocol/lib/src/messages.dart:84-99`), and negotiation intersects both sides' sets (`messages.dart:420-426`).
- **Transcript list.**
  - The `ListView` takes the pane's `Expanded` slot directly below the header lines (`agent_pane_view.dart:157-166`, `:206-234`).
  - Its top padding is part of the scrolled content (`packages/desktop/lib/src/agent/agent_transcript_list.dart:161-164`).
  - Keyboard handling is on the list's own `Focus` (`agent_transcript_list.dart:124-126`, `:307-321`).
  - A search of `packages/desktop/lib` finds no `LogicalKeyboardKey.keyO` binding.
- **Coordination, not code:** the coordinator created the branch clean at main `bbf5322`. project-frame's diff against main changes only the Continue, New session and Retry buttons of `agent_pane_view.dart`.

## Decisions

Scope decisions S1-S6 are in proposal.md and summarized in the table below.

### D1: One host module with a mapping table per runtime

- **Choice:** A new host module, `agent/transcript_fields.dart`, holds the shared vocabulary and three pure mapping functions, one per runtime shape. They follow the tables in the `agent-sessions` and `omp-sessions` deltas (ACP kinds and statuses; Codex item types and statuses; the OMP tool table and statuses in D8). Each adapter calls its function where it builds the tool event today, while it still has the native shape.
  - A function emits a category, verb or subject only when the native update states its source; the default category other applies only to a call's first event.
- **Rejected:** Mapping inside `AgentSession` from finished `AgentEvent`s. By then the OMP arguments are flattened to text.
- **Reversal cost:** low
- **Important:** no
- **Chosen by:** agent

### D2: Optional fields on the existing events, behind `agent-transcript-v1`

- **Choice:**
  - The field names, values and bounds are those of the `desktop-host-protocol` delta. The normalized tool state is a new field, `state`; the native `status` keeps its meaning. Turn events are unchanged.
  - The host's projection adds the fields on every route that sends events only when the capability is negotiated, and the same check gates the newly mapped `dynamicToolCall` events. The routes that bypass `AgentSession._project` are named in the tasks: `normalizer.dart:75`, `omp/omp_driver.dart:504-518` and `:811-822`, and `transcript_record.dart:25`. Without the capability, tool events are byte-for-byte what they are today. D9 is the one change every desktop sees, and old desktops already treat `end_turn` as a normal end.
  - The desktop validates each normalized field on its own. An omitted or malformed field keeps its earlier value; an update with `input` replaces `input`, `inputClipped` and `subjectInput` together (D13), and an update with content replaces `linesAdded`, `linesRemoved` and `diffFormat` together.
  - Native admission is unchanged: events an adapter rejects today stay rejected (for example a Codex command without a status, `runtime_driver.dart:2007-2008`, or an invalid native identity, `:2379-2387`). Neutral display applies only to admitted events without usable state.
- **Rejected:**
  - A new event kind carrying only the normalized form. It duplicates the merge-by-`toolCallId` path and the bound enforcement.
  - A protocol version bump. The fields are additive, and the receiver already keeps unknown keys (`agent_events.dart:157-158`).
- **Reversal cost:** medium. It is a contract, and removing it needs a capability retirement.
- **Important:** yes. It binds future changes (a protocol contract).
- **Chosen by:** agent

### D3: A bounded fixed part; content yields

- **Choice:**
  - Every bound is on encoded JSON size, escapes included, applied after redaction. One exception: a runtime-supplied routing identity is not redacted as text (D10), so its bound is the admission check on the native id, before the desktop id mapping. Host-generated ids never hold a run secret and are bounded as they are sent. Normalized fields: subject 1 KiB, verb 128 B; input at most 4 KiB, names 64 B, values 1 KiB, cut by clamping long values, then dropping entries with long names, then dropping entries from the end; any cut sets `inputClipped`.
  - Under the capability, the host also bounds the legacy fixed fields: identity, each of three thread attributions and title 4 KiB each; `status` and `toolKind` 64 B each; each location path 4 KiB and all locations 32 KiB, dropping from the end with `locationsTruncated`.
  - A single string's bound counts its encoded contents without quotes, as `clampJsonString` does (`messages.dart:533-546`); list, location and whole-part bounds count their full JSON.
  - Budget: 4 + 12 + 4 + 0.125 + 32 + 1 + 0.125 + 4 KiB, plus key names, small integers and loss markers, stays under 64 KiB. The encoder's content-prefix selection then always has at least 192 KiB, so the too-large marker cannot come from the fixed part.
  - An identity is never cut, since a cut identity could collide with another call. A call whose emitted identity is over 4 KiB is dropped. The session keeps one flag per host turn, and per history load, and sends at most one omission notice for each; it keeps no identities.
  - Without the capability, events and their limits are as today.
- **Rejected:**
  - Dropping input values until the event fits, leaving output unchanged (round 1). An event whose output already fills 256 KiB cannot honour it.
  - Putting input in a separate event. It breaks the one-event-per-update merge.
  - Hashing a long identity into a short one. Every later update would need the same mapping, and a hash collision is still possible.
- **Reversal cost:** low
- **Important:** yes. It binds future changes (protocol bounds).
- **Chosen by:** agent

### D4: Fold state is held per chat, outside the list widget

- **Choice:**
  - Each chat's link holds a small fold-state object: the set of toggled entries and an `allOpen` flag. An item is open when `allOpen` differs from its membership.
  - Ctrl+O looks at all retained foldable entries of that chat, offscreen ones included. It sets `allOpen` to open if any entry is folded and to folded otherwise, then clears the set.
  - Eviction prunes the set; a history load resets both.
  - An OMP child view has its own object.
  - Because the object lives on the link, it survives the list's remount when the pane moves.
- **Rejected:**
  - Keeping it in the `AgentTranscriptList` state. That is lost when the pane moves and remounts the list.
  - A flag on `AgentTranscriptEntry`. Root and child views share entries, and Ctrl+O would become a write over every entry.
- **Reversal cost:** low
- **Important:** no
- **Chosen by:** agent

### D5: Ctrl+O is a pane-level shortcut over the list and the composer

- **Choice:**
  - One `Shortcuts`/`Actions` pair around the transcript list and the composer binds Ctrl+O (Cmd+O on macOS) to a toggle-all intent for that chat. The intent is marked handled, so the composer gets no text.
  - A header is a focusable button, and Enter and Space toggle it.
  - Anchoring:
    - A chat pinned to the tail stays pinned, and Jump to latest is unchanged.
    - Otherwise, before a toggle, record the anchor's offset in the viewport: the clicked header, or for Ctrl+O the topmost item whose top is visible, of any kind. When no item top is visible, the anchor is the item under the top edge, with its negative offset.
    - After layout, jump so the anchor keeps that offset, clamped to the scroll range.
- **Rejected:** Handling Ctrl+O in the list's `_keyboardScroll`. It sees keys only while the list has focus, and the owner expects Ctrl+O from the composer as in the CLIs.
- **Reversal cost:** low
- **Important:** yes. It changes what users see (a new key binding).
- **Chosen by:** user. On 2026-12-18 the owner approved Ctrl+O for everything, with no separate Ctrl+T.

### D6: Previews by state, then category, from bounded per-entry data

- **Choice:**
  - The preview order, counting and loss rules are those of the `agent-transcript-display` requirements.
  - When a tool entry's content changes, the desktop scans it once and keeps a line count, the offsets of the first 12 diff lines and the offsets of the last 4 received lines in the retained content: at most 16 offsets, no copied text. A status-only update changes which range shows without a rescan. The open view renders the content itself.
  - The host computes `linesAdded` and `linesRemoved` over the whole native diff and sends `diffFormat`: Codex `update` changes are unified, Codex `add` changes are texts as a new file and `delete` changes get no counts and make the event texts (A7); ACP diffs are old and new texts. For texts, lines outside the common leading and trailing lines count; new text without old text counts as a new file; a diff without new text gets no counts. Counts describe the whole native diff even when content is cut. The desktop colours `+` and `-` lines only for unified diffs, so a new file's own `+` lines are never read as a patch. An edit with only text output shows its last 4 text lines.
  - A diff item with old text, which only texts diffs carry, counts and previews its changed region: the lines it removes, then the lines it adds, without the lines both texts share at their start and end (as the counts skip them). Folded, removed lines show in the removal colour and added lines in the addition colour, because no Before heading sets them apart. A new file stays plain.
  - In a unified diff, the counts in each hunk's `@@ -a,b +c,d @@` header mark which lines are inside the hunk. There the first character decides the colour, so a changed line starting with `+++` or `---` is coloured; outside a counted hunk such a line is a file header.
  - CRLF counts as one break, and a final line without a newline counts once.
- **Rejected:**
  - A summary string computed by the host. Tests would have to match prose; the host sends counts, not words.
  - Counting diffs in the desktop. It cannot tell a unified diff from a new file's text without a runtime-specific branch.
  - A full line-offset index. A newline-heavy transcript would need far more memory than its text.
- **Reversal cost:** low
- **Important:** yes. It changes what users see.
- **Chosen by:** user. The owner approved the drawn layout on 2026-12-18.

### D7: The transcript's top edge is a fixed inset with a rule line

- **Choice:**
  - The list's viewport sits below a fixed gap (`spacing.sm`) and a one-pixel rule in the theme's divider role.
  - The `ListView` keeps only horizontal and bottom padding, and its viewport clips at its own top.
  - The header lines keep their content. (Superseded on 2026-12-20 by D14, which moves them into one header row.)
- **Rejected:**
  - A fading top mask. Text still reads against the header in a short pane.
  - Moving the header lines into the scrolled list. That changes what they are, and project-frame owns them.
- **Reversal cost:** low
- **Important:** yes. It changes what users see.
- **Chosen by:** user. On 2026-12-18 the owner asked for clipping at the list's own top edge.

### D8: OMP tool table

- **Choice:**
  - `read` → read, subject from `path`
  - `edit` → edit, subject from `path`
  - `write` → write, subject from `path`
  - `bash` → run, subject from `command`
  - `grep` → search, subject from `pattern`
  - `glob` → search, subject from `path`
  - `web_search` → fetch, subject from `query`
  - `task` → agent, subject from `task`
  - Corrected by A3 against OMP 18.13.3: `glob` has no `pattern` argument (its pattern is `path`), `task` has no `description` (its instruction is `task`), and OMP has no built-in `find` or `fetch` tool (`fetch` is `read` of a URL), so those two names fall to other.
  - The subject is taken only from that argument, and only when it is a non-empty string without an elision marker.
  - Every other name → other, with the native name as the verb.
  - Statuses `in_progress`, `completed`, `failed` and `incomplete` → running, succeeded, failed and incomplete.
  - The open card shows the native name when the verb differs from it.
  - Input reuses the existing conversion's bounded-work technique (`omp_tool_activity.dart:115-129`) per entry, not its finished text: one entry per top-level argument, strings as text, other values as a bounded prefix of their JSON text; conversion inspects at most 256 top-level entries, never builds a dropped value, and marks the rest clipped; the subject lookup reads the named argument directly. Elision, nesting and serialization failure set `inputClipped`. The subject is read from the original argument, not from the bounded input. The same conversion serves ACP `rawInput` and Codex `arguments`; a top-level value that is not an object becomes one entry named `input`.
  - The table is verified against OMP's tool schemas (A3) before the mapping task, and corrected there if needed.
- **Rejected:** The first string argument as the subject. It can put an unrelated value in the header.
- **Reversal cost:** low
- **Important:** no
- **Chosen by:** agent

### D9: OMP's normal turn end is reported as `end_turn`

- **Choice:** The OMP driver reports a root `completed` and a prompt handled without the agent with stop reason `end_turn`, as Codex already does. This reaches every desktop, in the ordered turn event and the `agent/turnEnded` notice (`agent_session.dart:650-665`, `:674-713`); old desktops already treat `end_turn` as normal. `cancelled` and `error` and the error-message path are unchanged. Subagent results stay as they are: they feed Stop settlement (`omp_driver.dart:808`, `agent_session.dart:245-250`), not a transcript turn event.
- **Rejected:**
  - A shared ending field on turn events (round 2). Its value comes with settling a turn's calls, which moves to M2-F5.
  - Hiding `completed` in the desktop. It would add a runtime-specific case to the one renderer.
  - Gating the change on `agent-transcript-v1`. Old desktops would keep the wrong line for no gain.
- **Reversal cost:** low
- **Important:** no. Kumiko code compares only with `end_turn`.
- **Chosen by:** user. Part of the owner's split choice on 2026-12-18.

### D11: Codex dynamic tool calls show their text output

- **Choice:** A negotiated `dynamicToolCall` becomes one card: verb the tool name, state from `status`, input from `arguments`, and its `inputText` items as bounded text output, in order. `inputImage` items are not fetched or shown; the card says image output is not shown. A failed call shows its text items as the error; with none, it shows only the failed mark.
- **Rejected:** Showing the image URL. It can point anywhere and the desktop does not fetch remote content.
- **Reversal cost:** low
- **Important:** no
- **Chosen by:** agent

### D10: Mapped presentation strings are redacted after mapping

- **Choice:** One host step redacts every mapped presentation string (input names, input values including serialized object keys, `subject`, `verb`) after the mapping builds it and before its byte bound, on every route: ACP through `AgentSession`, Codex, and OMP live, child and history (`omp_driver.dart:268`, `:422`, `:811-840`). The existing pre-mapping JSON redaction stays, but it keeps object keys (`tool_secret_redaction.dart:41-49`), so it does not count for the new fields. Clipped secret fragments use the existing boundary handling (`tool_secret_redaction.dart:5-36`). Routing identities (`toolCallId`, `rootThreadId`, `threadId`, `parentThreadId`) are not redacted as text, since redaction could merge two calls. Runtime-supplied ids are mapped at one choke point, `DesktopIds` in the agent service, which every agent message to the desktop passes: control notifications through one notify path, RPC results and transcript records. The agent service holds no raw connection, only an outbound whose notify takes the mapper, so a notification cannot skip it. A record is decoded as Codex or as an OMP child event, whichever reading accepts it, and rebuilt the same way. Each run has its own mapper, which keeps the run's own secret for the run's whole life, so records that drain after its grant is revoked stay mapped; messages that belong to no run use a service mapper with every live and recently revoked secret. It maps every id field (a key `id` or ending in `Id`, at any depth) of every message type, so no message can miss it. An id that holds a run secret, or that starts with `redacted-`, reaches the desktop as a stand-in, `redacted-` and the first 32 hex digits of the SHA-256 of the whole native id, so the same id gives the same stand-in in every event and two ids keep apart. Because no native id starting with `redacted-` is ever passed through, a native id cannot equal another id's stand-in. Each run's mapper keeps the native id of every stand-in it sent in a notification or result, with no cap, and maps that run's desktop requests back through the same choke point; it is dropped with the run. Transcript stand-ins are not kept, since the desktop never names them in a request. A record whose ids change is encoded again from its mapped event, so the encoder selects content against the stand-in's size and the record stays within the event bounds. The identity bound is checked on the native id: an oversized call is omitted before any stand-in is made. On the ACP route `rawInput` skips the whole-JSON pass and goes unread to the bounded conversion, which redacts each entry it inspects.
- **Rejected:** Leaving redaction to `content` only. Moving OMP arguments out of `content` would expose run secrets that are redacted today (`agent-tool-access` requirement on run secrets).
- **Reversal cost:** low
- **Important:** yes. It is a security boundary.
- **Chosen by:** agent

### D12: The transcript is a reading column with distinct text roles (amended 2026-12-20)

- **Choice:**
  - The transcript list and the composer share one column, at most 760 logical pixels wide and centred in the pane. A wider pane adds margin, not line length.
  - Each role has its own style, all from Lattice roles in `kumiko_theme.dart` (ADR 0020), not raw values:
    - agent prose: the body font at 14/1.65 in the primary text role, at most 640 logical pixels wide;
    - the user's message: the body font at 14/1.55 on the selected surface, right-aligned, at most 82% of the column;
    - the agent's name above its blocks: body font 12.5, weight 600, secondary role, with the runtime's mark;
    - a tool line: at least 36 logical pixels tall; verb in the body font 13/600 primary; subject in the mono font 12.5 secondary; summary in the body font 12 muted with tabular figures; the chevron at the right end;
    - consecutive tool and thinking items share one raised surface with a one-pixel border, radius 10 and a hairline between items;
    - tool output: the mono font 12/1.6 on the terminal surface, radius 6, inset to line up under the verb;
    - thinking: the body font 13/1.65 italic in the muted role.
  - Spacing: 32 logical pixels between turns, 14 between blocks of a turn, 20 on every side of the transcript.
  - The mono font is used only for code, paths, commands, tool output and input values.
  - Every rule of the approved structure stays: previews, folding, Ctrl+O, anchoring, the top edge, verbs, subjects and statuses. Only their styling changes.
- **Rejected:**
  - One small size and one grey for every role, as built. The owner's walk found it dense and hard to scan.
  - Full pane width. Lines of 2,700 px in a 3440 px window are unreadable.
  - A measure in characters. A proportional font gives no fixed character count, so the measure is a width.
- **Reversal cost:** low. Styles only; no data or protocol change.
- **Important:** yes. It changes what users see.
- **Chosen by:** user. The owner asked for distinct weights and spacing on 2026-12-20; the values are the agent's, shown in the drawing.

### D13: An open item leaves out only the entry its subject came from (amended 2026-12-20)

- **Choice:**
  - The host names the input entry it took the subject from, in a new optional field `subjectInput` (the entry's name, at most 64 bytes, the bound on input names), under `agent-transcript-v1`:
    - OMP: the argument of the D8 table (`path`, `command`, `pattern`, `query`, `task`);
    - Codex `commandExecution`: `command`;
    - Claude: none. Its subject comes from `locations[0].path` or the title, not from a named argument, so the host cannot know which entry, if any, supplied it;
    - every other call: none.
  - `subjectInput` is one of the fixed argument names above, so it needs no redaction and no bound of its own. The host sends it only on an event that carries `input`, and an update with `input` replaces `input`, `inputClipped` and `subjectInput` together (D2): a new input without the field clears the old one. A status-only update keeps all three.
  - When an item opens, the desktop leaves out that one entry, and only when exactly one retained entry has that name and its value still equals the received subject. Redaction or clipping that made them differ keeps the entry. Every other entry stays, including entries whose value is empty or equals the subject.
  - When an item is open, its header shows the whole subject, wrapped over as many lines as it needs and selectable, so a long or multi-line command is readable even though its input entry is left out.
  - A value without a line break shows as its name (body font 12, muted) and the value (mono 12, secondary) on one row of a two-column list under a hairline. A value with a line break shows as its name over its own output block.
  - With no entry left, the item has no input part. A *clipped* note still shows when `inputClipped` is set.
  - The desktop has no per-runtime branch: it reads `subjectInput` only.
- **Rejected:**
  - Leaving out every entry equal to the subject, the first version of this decision. Round 11 of the design review showed it hides real values: a Write whose content equals its path, a `cwd` equal to the command, an empty content that empties a file.
  - A desktop guess at the subject's entry by name or position. It needs per-runtime knowledge in the desktop.
  - For Claude, naming the one top-level entry whose value equals the subject (round 11's fix). Round 12 showed an `old_string` equal to the edited path would be hidden, and that proving a single match can need more entries than the bounded conversion reads. Claude items keep every entry; the duplicate path is the cost.
  - Showing every entry, as built. The OMP Write showed `path:` with the same path as its line.
- **Reversal cost:** low. One optional field; an older desktop ignores it, and an older host never sends it, so the desktop shows every entry.
- **Important:** yes. It changes what users see and adds a protocol field.
- **Chosen by:** user. The owner asked for it on 2026-12-20 and approved the `subjectInput` field, with Claude Code items keeping every entry, on 2026-12-20 (Orca message msg_67b8e03ced57).

### D14: Session details sit in one quiet header row (amended 2026-12-20)

- **Choice:**
  - The pane header is the runtime mark, the session title, a state chip, a details line in the muted role, then a details button.
  - The details line keeps what the specs require the pane to show, shortened:
    - the adapter and version;
    - the Kumiko tools status: *Tools connected*, *Tools not yet used*, *Tools not started by the adapter*, or *Tools unavailable*;
    - the delegated summary, whenever the session has delegated state (today's `AgentLink.delegatedLabel` shows nothing without it, and so does this). It is built from the same facts as that label, each part on its own: the counts (*No subagents* only when both counts are zero and no flag is set, else *2 subagents working · 1 waiting*, zeros included); then *OMP may still be working* for an OMP root with native work or incomplete activity, or *incomplete* for another runtime's incomplete activity; then *subagent activity unavailable*. This keeps the root summary the `desktop-host-protocol` spec requires to stay visible;
    - load and resume, each on its own: nothing when both are available, else *No load in <version>*, *No resume in <version>*, or *No load or resume in <version>* when both are unavailable.
  - The details button holds the full text: the runtime, the Kumiko tools status with its reason, the delegated activity line as the pane shows it today, the load and resume line as the pane shows it today (*Load: unavailable for 19.8.6 · Resume: unavailable for 19.8.6*), and for OMP the sentence that OMP settings decide when tools ask and that Kumiko does not sandbox OMP.
  - The details button is a focusable button with an accessible name, *Session details*. Hover or focus shows its panel and click or Enter pins it; Escape or a click elsewhere closes it, and focus stays on the button. The panel is an overlay, so the pane does not clip it, and it is the button's accessible description.
  - States that need action show in the details line in the warning colour: Kumiko tools *unavailable*, incomplete or unavailable delegated activity, and subagent activity unavailable. Kumiko tools *unavailable* also gets a notice under the header with the full text the `agent-tool-access` spec gives, reason included, because the session state carries that reason.
  - The reason for incomplete delegated activity stays where it is shown today, in the transcript notice the host sends when attribution fails (`runtime_driver.dart:523-528`). Delegated state can turn incomplete before that notice arrives, or without one, and the notice can be evicted; the header shows the warning from the state alone and never points at a notice.
  - The desktop does not learn why load or resume is unavailable: the session result carries the admitted capabilities only, and the host keeps the reason (`qualification.dart`). The header says which is unavailable and for which version, as the pane does today, and promises no reason. A failed Continue keeps its own error path, unchanged.
  - Layout: the title truncates first. The state chip and details button are never cut. When the details do not fit beside the title, they wrap onto a second line below it and keep wrapping rather than cutting a status.
  - The Load/Resume line above the composer is removed; its content is in the header. Questions, approvals and other controls in the composer area stay.
- **Rejected:**
  - Keeping four lines of status around the chat. The owner's walk found them noise.
  - Hiding the delegated summary when it is zero. The `desktop-host-protocol` spec requires the root summary to stay visible; *No subagents* is its shortest form.
  - Carrying the delegated reason in `AgentDelegated`. A protocol addition for a reason the transcript already shows.
  - Per-capability reasons in the header (round 11's version). The desktop has no source for them; adding one is a protocol change for text the owner did not ask for.
  - Hiding all of it behind a menu. The `agent-tool-access` and `agent-runtimes` specs require the pane to show the Kumiko tools status and the load and resume capability.
- **Readings of existing requirements:** `agent-runtimes` asks that the pane show load and resume as unavailable with the version named; the details line does, without a reason, as today. `codex-sessions` asks that incomplete delegated activity be shown with its reason; the warning shows in the header and the reason in the transcript notice, when the host sent one, as today. `omp-sessions` asks that "the chat explains that OMP settings decide when it asks". The explanation stays in the pane, behind the details button, with the same words, reachable by keyboard. The owner accepted this reading with the drawing on 2026-12-20 (msg_67b8e03ced57), and noted that the header names which of load and resume is unavailable without a reason.
- **Reversal cost:** low
- **Important:** yes. It changes what users see.
- **Chosen by:** user. The owner asked for it on 2026-12-20.

### Decision summary

| # | Decision | Choice | Rejected | Reversal cost | Important | Chosen by |
|---|---|---|---|---|---|---|
| S1 | Where normalization happens | Host maps, desktop renders once | Desktop heuristics; per-runtime event kinds | medium | yes | agent |
| S2 | Pane header lines | One quiet header row (D14), amended 2026-12-20 | Leave them as they are | low | yes | user |
| S3 | Fold state storage | Memory only | Stored per layout or session | low | no | agent |
| S4 | Transcript top edge | Fixed here | Leave to project-frame | low | yes | user |
| S5 | Roadmap placement | M2-F3 follow-up | Numbered M2 entry | low | no | agent |
| S6 | Turn endings and working line | Split to M2-F5 | Keep them here | low | yes | user |
| D1 | Mapping location | Host module, one table per runtime | Map in `AgentSession` from finished events | low | no | agent |
| D2 | Wire shape | Optional fields behind `agent-transcript-v1`, new `state`, sparse updates keep fields | New event kind; version bump | medium | yes | agent |
| D3 | Encoded budget | Every fixed field bounded by encoded size after redaction; 64 KiB total; content yields | Keep output, drop input only; separate event; hashed identity | low | yes | agent |
| D4 | Fold state owner | Per-chat object on the link | List widget state; entry flag | low | no | agent |
| D5 | Ctrl+O binding and anchoring | Pane-level shortcut; tail pin first, then topmost visible item, clamped | List-only key handler | low | yes | user |
| D6 | Previews | State, then category; bounded preview data; host counts diffs and names their format | Host summary; desktop diff counting; full line index | low | yes | user |
| D7 | Top edge | Fixed gap plus rule, clip at viewport | Fade mask; header in the list | low | yes | user |
| D8 | OMP tool table | Verified table, subject from one named string argument, native name visible | First string argument | low | no | agent |
| D9 | OMP normal end | Report `end_turn` for root and admission, every desktop | Shared ending field; desktop special case; capability gate | low | no | user |
| D10 | Redaction | Every mapped string redacted after mapping, on every route, before bounds; runtime ids that hold a run secret mapped to stand-ins at one choke point | Redact `content` only; rely on pre-mapping JSON redaction | low | yes | agent |
| D11 | Codex dynamic calls | Text items as output, images noted, not shown | Show the image URL | low | no | agent |
| D12 | Transcript look | Reading column at most 760 px; separate type, weight and surface per role; mono only for code and output | Keep one size for everything; full pane width | low | yes | user |
| D13 | Open input | Host names the subject's entry (`subjectInput`, OMP and Codex commands only), replaced with `input`; the desktop leaves out only that entry; open header shows the whole subject | Drop every entry equal to the subject; desktop guess; Claude match by value; show every entry | low | yes | user |
| D14 | Pane header | Title, state chip, details line (version, tools, delegated summary with counts and flags, load and resume each), details button with today's lines; action-needed states in the warning colour; details wrap, never cut | Keep four lines; hide the zero delegated summary; reason in `AgentDelegated`; per-capability reasons; hide everything in a menu | low | yes | user |

## Assumptions

- **A1:** Codex `commandExecution.exitCode` is an optional int on completion. Checked in the 0.179.0 schema (`exitCode`: `["integer","null"]`). Verified 2026-12-19 (task 1.1): the owner's 17 Codex rollouts in `~/.codex/sessions` hold 49 completed `CommandExecution` items, each with an integer exit code (46 `completed` with 0, 3 `failed` with 1; the rollout spells it `exit_code`, the app-server wire `exitCode`). The repository fixture `packages/host/test/it/codex_test.dart:3986` sends `'exitCode': 0`. Holds.
- **A2:** Claude agent ACP 0.99.1 sends `rawInput` as a JSON object on `tool_call` or a later `tool_call_update`. Verified 2026-12-19 (task 1.2) in the installed `@agentclientprotocol/claude-agent-acp` 0.99.1 (`dist/tool-calls/renderer.js`): `tool_call` carries the input as it stands (an empty object while it still streams), and `tool_call_update` refinements carry the partial and then the complete input object. The Kumiko fixture test (`normalizer_test.dart:36`) sends an object too. Holds; a later update with `rawInput` replaces the earlier input.
- **A3:** OMP's built-in tools use the names and arguments in D8. Verified 2026-12-19 (task 1.3) against the installed `@oh-my-pi/pi-coding-agent` 18.13.3 (`src/tools/builtin-names.ts` and each tool's schema): `read`, `write`, `edit` (replace and patch modes) take `path`; `bash` takes `command`; `grep` takes `pattern`; `glob` takes `path`; `web_search` takes `query`; `task` takes `task`. There is no built-in `find` or `fetch`. D8 is corrected accordingly. `edit` in its `input`-only modes (apply_patch, hashline) has no `path`, so it shows no subject, as C2 requires.
- **A4:** No ancestor of the agent pane handles Ctrl+O before the pane does. The static search found no binding in `packages/desktop/lib`, but a runtime shortcut from the platform menu was not ruled out. Depends on it: the Ctrl+O task, whose widget test runs inside the real shell.
- **A5:** Nothing outside Kumiko's own tests reads OMP's `completed` stop reason. Verified again 2026-12-19 on the rebased branch (task 1.4): a search of `packages/*/lib` for `stopReason` and `'completed'` finds stop-reason comparisons only with `end_turn` (`agent_pane_view.dart:765`, `agent_transcript.dart:76`); the other `'completed'` strings are native tool, plan or prompt statuses. Depends on it: D9. The OMP tests that expect `completed` change with it.
- **A7:** Codex `fileChange` `diff` text is a unified diff for every change kind. The 0.179.0 schema types it only as a string, and the repository fixture (`packages/host/test/it/codex_test.dart:5953-5964`) holds a minimal `+x`. Checked 2026-12-19 (task 1.6): the owner's 17 Codex rollouts hold no file-change item (edits ran as shell commands), so no kind could be confirmed unified. The fallback applies: `update` counts as unified; `add` counts as texts, as a new file; `delete` gets no counts. An event whose changes with diff text are all `update` sends `diffFormat` unified, otherwise texts, so the desktop never colours a new or deleted file's own text as a patch. Amended 2026-12-19 by the owner after pre-ship round 16: a `delete` makes the event texts, as an `add` does.
- **A6:** Codex `arguments` on MCP and dynamic tool calls is JSON a bounded conversion can walk. The schema types it as any value. Checked 2026-12-19 (task 1.5): the owner's rollouts hold 9 `McpToolCall` items whose `arguments` are JSON objects (for example `{}` for `hindsight_list_pages`), and no `dynamicToolCall`. Holds for MCP; dynamic calls rely on the schema. Depends on it: the Codex input task, which falls back to one `input` entry.

## Carried constraints

- **C1:** The normalized fields are optional, and the desktop renders an event with any subset of them. The host sends them only under `agent-transcript-v1`. Kind: invariant. Destination: `spec: specs/desktop-host-protocol/spec.md → Requirement: Normalized transcript fields require a compatible peer`
- **C2:** An OMP subject comes only from the argument the table names for that tool, never from another argument. Kind: invariant. Destination: `doc comment: packages/host/lib/src/agent/transcript_fields.dart ompToolFields`
- **C3:** Fold state is view state held per chat and never stored. Kind: deliberate gap. Destination: `doc comment: packages/desktop/lib/src/agent/agent_fold_state.dart AgentFoldState`
- **C4:** The transcript's top padding sits outside the scrolled area, so rows clip at the rule. Kind: invariant. Destination: `doc comment: packages/desktop/lib/src/agent/agent_transcript_list.dart AgentTranscriptList`
- **C5:** A Codex item type becomes a tool line only when it is a call by the schema, never because it is unknown. Kind: rejected alternative. Destination: `doc comment: packages/host/lib/src/agent/transcript_fields.dart codexItemFields`
- **C6:** Every presentation string on a tool event passes the run-secret redaction before its bound is applied. Kind: invariant. Destination: `doc comment: packages/host/lib/src/agent/transcript_fields.dart redactMappedFields`

## Diagrams (FULL)

T1, the components and data flow:

```mermaid
flowchart LR
  ACP[Claude ACP update] --> N[normalizer.dart]
  CX[Codex item] --> RD[runtime_driver.dart _item]
  OMP[OMP tool frame] --> OT[omp_tool_activity.dart]
  N --> TF[transcript_fields.dart]
  RD --> TF
  OT --> TF
  TF -->|1 derive fields| RX[2 redact mapped strings]
  RX -->|3 encoded bounds| AE[AgentEvent tool]
  AE --> AS[AgentSession projection, if agent-transcript-v1]
  AS -->|event channel| DT[AgentTranscript model]
  DT --> FS[AgentFoldState per chat]
  DT --> TL[AgentTranscriptList]
  FS --> TL
  TL --> TB[Shared tool / thinking / turn-end blocks]
```

T2, an item's display state (all moves come from reported frames):

```mermaid
stateDiagram-v2
  [*] --> Running: start event
  Running --> Succeeded: reported
  Running --> Failed: reported or non-zero exit
  Running --> Declined: reported
  Running --> Incomplete: OMP incomplete
  [*] --> Succeeded: first seen completed
  [*] --> Failed: first seen failed
  [*] --> Declined: first seen declined
  [*] --> Incomplete: first seen incomplete
  [*] --> Neutral: first seen without a known state
  Neutral --> Running: reported
  Neutral --> Succeeded: reported
  Neutral --> Failed: reported
  Running --> Running: update without a known state
```

T4, the capability gate:

```mermaid
sequenceDiagram
  participant D as Desktop
  participant H as Host
  D->>H: hello {capabilities: [..., agent-transcript-v1]}
  H-->>D: welcome {capabilities ∩}
  Note over H: OMP tool_execution_start(read, {path})
  alt negotiated
    H-->>D: tool {title: read, status: in_progress, category: read, subject, input:[{name: path, value: ...}], state: running}
  else not negotiated
    H-->>D: tool {title: read, content:[Input: {...}], status: in_progress}
  end
```

## State & Ownership (FULL)

| State | Owner (sole writer) | Lifetime | Invalidation / rebuild | Authoritative copy |
|---|---|---|---|---|
| Normalized tool fields | Host mapping module (D1) | One event | Rebuilt on each update; omitted or malformed fields keep earlier values | Event on the channel |
| Fold state (toggled set, `allOpen`) | `AgentFoldState` on the chat's link | While the link lives | Cleared by Ctrl+O and history load; pruned on eviction | Desktop memory |
| Preview data per tool entry | `AgentTranscript` on content change | With the entry | Rebuilt on each content update | Desktop memory |

## Failure & Visibility (FULL)

| Component | Fails / dies mid-operation → | Recovery | Retry safe? | Who finds out |
|---|---|---|---|---|
| Field mapping | Unexpected native shape | Field left out; the event is sent without it (C1) | n/a | User sees the fallback line |
| Input clamp | Over a bound, or native elision | Clamped or dropped in D3's order, `inputClipped` set | n/a | User sees *clipped* in the open input |
| Fixed-part bound | Long title or locations; identity over 4 KiB | Clamped and `locationsTruncated`; an oversized identity drops the call with one notice | n/a | User sees the notice |
| Desktop field validation | Malformed or unknown value | That field keeps its earlier value | n/a | User sees the last known mark |
| Ctrl+O | Swallowed by an ancestor (A4) | Per-item toggles still work | n/a | User, in the `[user]` walk; the shell-level widget test fails first |

## Resource Bounds (FULL)

| Queue / buffer / cache / transfer | Bound | At the bound | Timeout | At 10x / 100x |
|---|---|---|---|---|
| `input` per tool event | 4 KiB encoded; names 64 B; values 1 KiB | D3 cut order, `inputClipped` | none | Fixed per event |
| `subject`, `verb` | 1 KiB, 128 B | Clamped at a UTF-8 boundary | none | Fixed |
| Fixed part of a tool event | 64 KiB encoded: title, identity and each attribution 4 KiB; status and kind 64 B; locations 4 KiB each and 32 KiB together | Clamp, drop locations from the end; oversized identity drops the call | none | Fixed per event |
| Tool event | Existing 256 KiB; 64 KiB per content item | Existing content-prefix truncation | none | Unchanged |
| Preview data | Per tool entry: a line count and at most 16 line offsets (first 12 diff, last 4 received) into retained content; no copied text | Rebuilt per update; scan work bounded by the 256 KiB event | none | Bounded by the 2000-entry cap |
| Omission notice state | One flag per host turn and per history load | Reset at the next turn or load | none | Fixed |
| Fold state | ≤ retained entries | Pruned with eviction | none | Bounded by the transcript cap |

## Flow & State Gaps (FULL)

- **Sparse or out-of-order updates:** merge by `toolCallId` as today. Omitted fields keep their earlier values, and category other is sent only on a call's first event.
- **Turn ends while a call runs:** the call keeps its last reported state. Settling it is M2-F5's work.
- **Ctrl+O during streaming:** new entries take `allOpen`. An open running entry shows its received output as it grows.
- **Pane move or remount:** the fold state stays on the link (D4).
- **History load:** fold state resets, and replayed events carry normalized fields when negotiated.
- **Mixed peers:** each side falls back to today's tool events and rendering. Turn events change only by D9, for every desktop.
- **Omitted calls:** one notice per host turn or history load (D3); later updates for the same call add nothing.
- **Content replaced:** an update with content replaces diff counts and format together; a status-only update keeps them (D2).

## Mechanism Ledger (FULL)

| Mechanism | Built? | Why (harm nobody catches / expensive later) | Evidence that would change the call |
|---|---|---|---|
| Capability gate | yes | Protocol contract; expensive later | none |
| Per-field receive validation | yes | A malformed field would otherwise drop whole events | none |
| Desktop fallback for missing fields | yes | Mixed peers and unmapped tools would render blank | none |
| Derived terminal overlay and working line | no, M2-F5 | Turn ownership under steering and late transcript data needs its own plan | M2-F5's design |
| Fixed-part bound | yes | A long Claude title or many long locations would replace the whole event with the too-large marker | none |
| Scroll anchoring on toggle | yes | Toggling a tall item would jump the view, and users would lose their place | none |
| Stored fold state | no | No harm; transcripts are not stored | Owner asks for remembered folds |
| Separate Ctrl+T | no | Owner chose one key | Owner asks for it |
| Unknown Codex types as calls | no | No evidence they are calls (C5) | Codex documents a new call type; add it to the table |

## Risks / Trade-offs

- [A3 false: OMP argument names differ] → The verify task runs before the mapping task. A wrong name yields no subject (C2), never a wrong one.
- [Codex adds a call item type in a later release] → It stays hidden until added to the table.
- [Calls stay running after a stopped turn] → Today's behaviour, unchanged here; M2-F5 settles them.
- [Rebase onto project-frame] → The overlap is the button block of `agent_pane_view.dart`. Rebase after it merges and before the PR.

## ADRs

- **In force, constraining this change:** ADR 0002 (capability negotiation), ADR 0012 (transcript data separate from control state; raw runtime frames never cross), ADR 0016 and ADR 0018 (OMP root tool cards), ADR 0017 (tests never gate on elapsed time), ADR 0020 (theme roles for marks and the rule line).
- **To record during apply:** none. D2 is an additive capability under ADR 0002's existing rule and is recorded in the protocol spec.

## Open Questions

None.
