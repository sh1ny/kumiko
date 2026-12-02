# Session streaming design

## Triage

| Trigger | Applies? | Evidence |
|---|---|---|
| T1 Components | Yes | Native driver normalization feeds the shared session and relay; the desktop decodes the event channel into agent links and paints the workbench (`packages/host/lib/src/agent/agent_session.dart:582-605`, `packages/host/lib/src/agent/agent_service.dart:1535-1538`, `packages/desktop/lib/src/agent/agent_controller.dart:1508-1529`, `packages/desktop/lib/src/workbench_page.dart:85-87`). |
| T2 State | Yes | Adds per-link invalidation, bounded pending text, permission positions, and a Markdown render cache. The existing transcript already owns eviction (`packages/desktop/lib/src/agent/agent_transcript.dart:165-178`). No persistent format changes. |
| T3 Concurrency | Yes | Adds independently scheduled flushes on the host and desktop alongside the relay's admission and delivery loop (`packages/host/lib/src/agent/agent_service.dart:232-252,274-307`). |
| T4 Boundaries | Yes | Host and desktop share an event stream and priority permission DTO; the optional position crosses that process seam (`packages/host_protocol/lib/src/agent_events.dart:17-39`, `packages/host_protocol/lib/src/messages.dart:2543-2568`). |
| T5 Volume | Yes | Incoming text may keep streaming indefinitely even though the relay and retained transcript are bounded (`packages/host/lib/src/agent/agent_service.dart:232-252`, `packages/desktop/lib/src/agent/agent_transcript.dart:6-7,165-169`). |
| T6 Risk | Yes | Transcript rendering consumes agent-produced text. Permission cards grant real native actions, and batching touches the path after redaction and before delivery (`packages/host/lib/src/agent/agent_session.dart:441-463,923-934`, `packages/desktop/lib/src/agent/agent_pane_view.dart:558-573`). |

TIER: FULL

## Context

- Workbench forwards all `AgentController` changes (`packages/desktop/lib/src/workbench_controller.dart:197-198`). The page builds its sidebar and central area from that subscription (`packages/desktop/lib/src/workbench_page.dart:85-87,107-121`); the root chat and read-only OMP child also listen to the controller (`packages/desktop/lib/src/agent/agent_pane_view.dart:102-108,603-610`). Inactive tabs are offstage but stay mounted (`packages/desktop/lib/src/workbench_page.dart:624-640`).
- The desktop appends each decoded record immediately, counts it for failed-exit draining, then notifies the controller (`packages/desktop/lib/src/agent/agent_controller.dart:1511-1529`). The transcript coalesces adjacent text rows only to its per-entry size limit, and merges tool updates by id (`packages/desktop/lib/src/agent/agent_transcript.dart:76-101,102-131`). The reply renderer only splits triple backticks, and the pane's follow callback uses a distance heuristic (`packages/desktop/lib/src/agent/agent_pane_view.dart:80-91,694-704,727-747`).
- The existing control handler appends permission cards on receipt (`packages/desktop/lib/src/agent/agent_controller.dart:710-736`). Turn-end control already changes only action and outcome metadata (`packages/desktop/lib/src/agent/agent_controller.dart:746-758`). Existing `eventCount` counts actual accepted NDJSON records at terminal drain (`packages/host_protocol/lib/src/messages.dart:2712-2718`).
- The shared host session serializes normalized output (`packages/host/lib/src/agent/agent_session.dart:582-622`). ACP/native text has redaction carry before encoding (`packages/host/lib/src/agent/agent_session.dart:411-464,473-507`). OMP stages pre-admission output and routes a recognized admitted approval through the shared session (`packages/host/lib/src/agent/omp/omp_driver.dart:933-948,1124-1136,1154-1169`). Codex can unpack a reserved delivery containing both text and an approval (`packages/host/lib/src/agent/runtime_driver.dart:1402-1445`). Existing queue admission pauses native reads at its budget, while the writer chooses pending control before the next data frame (`packages/host/lib/src/agent/agent_service.dart:232-252`, `packages/host_protocol/lib/src/fair_writer.dart:299-312`).
- D60 provides the behavior. The final mockup fixes the Jump placement and treatment (a centered down-chevron pill and new-line count), interruption by scrolling up, return to follow mode and focus on the transcript (`design/ux-pass-2026-11/final.html:162-164,734-764`). Its Markdown function and sample timing are examples, not block-settlement rules (`design/ux-pass-2026-11/final.html:591-607,707-727`).
- Owner approved the proposal scope on Itsaplan item 223, event `e6026`, and requested this design for review. Approval to implement is separate.

## Decisions

### D1: Split session presentation from workbench updates

- **Choice:** Give the existing `AgentLink` one pane-local notifier for its session's state and transcript. A read-only child view observes only its own projection; child text does not spuriously update the parent or other children. Keep a controller-level signal for registry/lifecycle, tab status, shared draft state and exit/focus consumers. Text and other chat-only updates never fire it. A pane subscribes to its link only while its tab is visible; offstage is not visibility gating by itself. On reveal, observe the current link revision once, with the same scroll state and without replaying intermediate frames. Keep model ingestion independent of visibility.
- **Rejected:** Forward all changes to the workbench and add selectors in each downstream widget. Every future panel would need to defend against transcript invalidation, and hidden chat would still materialize intermediate state.
- **Reversal cost:** Medium; the desktop follows this notification seam for later chat consumers.
- **Important:** yes (binds the shared desktop state seam).
- **Chosen by:** user (D60 specifies the per-session notifier); agent (link ownership and separate controller signal).

### D2: Coalesce after normalization, before host transcript admission

- **Choice:** Use one relay-owned bounded text accumulator per run. At the existing typed normalization seam, carry normalized/redacted assistant or thinking deltas as values until the relay encodes the batch; keep the existing encoded path for replay, oversized records and non-text output. Preserve normalization, pre-admission and correlation limits, stream redaction, and put already-reserved deliveries through the same ordered admission path. A batch can contain only adjacent deltas with identical kind and attribution/loss metadata; no merging across a truncated delta or one requiring existing codec split/markers. Flush on the first-delta deadline, size limit, differing attribution or any ordered non-text/interaction boundary. Do not accumulate raw runtime frames or encode/decode each small text record just to combine it.
- **Rejected:** Debounce without a deadline or wait for a transcript channel write before accepting another delta. The first can starve continuous output; the second ties native ingestion to desktop delivery even while there is room in the host queue.
- **Reversal cost:** Medium; the implementation touches all three native output paths.
- **Important:** yes (binds the host's ordered delivery seam).
- **Chosen by:** agent.

### D3: Gate permission placement, not permission authority

- **Choice:** At the permission's position in the normalized admission sequence, flush text and stamp the current accepted NDJSON record count `afterEventCount` on the existing `agent/permissionRequested` control DTO. This is placement metadata, not request identity, approval authority, a data-channel permission, or a request to wait for delivery. ADR 0002's additive rule is met with optional bilateral `agent-stream-order` negotiation; mixed peers retain existing control behavior without the position. No new required agent capability, method, channel, version or runtime behavior. The desktop publishes the live card immediately, shows it once using the pending-card area if its position has not arrived, and moves that same permission state into the ordered transcript after the count is consumed and the local text batch flushed. On credit stall the control action can still use the same request ID. On old peers without the capability, retain current arrival-order placement.
- **Rejected:** Make control wait for a data marker, or use an opaque permission ID to carry the watermark. The first violates priority control and can deadlock with native approval. The second mixes authority with a presentation hint and lacks a negotiated contract.
- **Reversal cost:** Medium; optional placement metadata is confined to the two peers and can be retired independently of permission control.
- **Important:** yes (additive wire contract under ADR 0002).
- **Chosen by:** user. Owner on Itsaplan item 223, event `e6060`: “Allow the extension (recommended).” The owner approved this narrow addition to the proposal's Impact and authorized the design review, not implementation.

### D4: Coalesce desktop text independently of control and painting

- **Choice:** One bounded pending text batch per ingested channel; key it by text kind and exact presentation identity, including replay view token. Apply it as one mutation to the owning transcript, preserving the existing entry/byte accounting. Flush before each non-text record, before an ordered permission insertion, and before final drain/release. Control requests and action state remain immediately applied, without awaiting the presentation clock, text not yet received, or Markdown. On priority permission arrival, flush only already received text and stage the ordered position as necessary. A hidden view ingests and batches normally but neither parses Markdown nor receives display invalidations until revealed.
- **Rejected:** Pause the desktop `StreamSubscription` for hidden panes, or use an animation-frame callback as the only way to drain the staging buffer. It would withhold credit behind visibility and could block unread native approvals or never ingest while minimized.
- **Reversal cost:** Low; batch scheduling lives behind transcript ingestion.
- **Important:** yes (keeps ingestion out of the paint path).
- **Chosen by:** agent.

### D5: Reuse the rendered Markdown blocks, not an assumed stable source prefix

- **Choice:** Parse each dirty, retained reply as one Markdown document with `package:markdown` 7.3.1, `ExtensionSet.commonMark` and `encodeHtml: false`, then reconcile its ordered top-level AST blocks by exact rendered data (tags, relevant attributes, children and literal text). Support paragraphs, ATX and setext headings, ordered and unordered tight and loose lists, fenced and indented code, block quotes, thematic breaks, line breaks, emphasis, strong text, inline code, links, reference definitions and CommonMark angle-bracket autolinks. Do not enable GFM tables, strikethrough, bare-URL autolinks or footnotes. Render any node outside the supported projection as literal text. Reuse unchanged block presentation/widget identity; a later definition can revise an earlier block during the turn. No separate partial grammar or blank-line heuristic. Complete and streaming rendering use the same projection. Keep the existing 64 KiB accounting slices and group contiguous assistant slices of the same identity as one reply for parsing, until a canonical non-assistant boundary or marked loss; eviction starts a fresh retained prefix. A permission row ends the preceding display reply at its ordered position, or at its arrival position on an older peer. Its pending control card is not a boundary until it becomes a transcript row. A priority Idle/turn outcome never finalizes a reply before its data boundary. Cache by reply and revision, not by entire pane rebuild. Parse only the changed/revealed reply; offload oversized retained replies to one long-lived parser worker with one in-flight job and keyed latest-wins admission for visible messages. Use native selectable Flutter widgets and the existing theme. Render images as selectable alt text, raw HTML as literal text, and links as styled text that cannot navigate. Never execute HTML, read resources or launch actions from Markdown. Keep permission previews, user prompts, thinking text with its label, and tool output on their existing literal presentations.
- **Rejected:** Freeze slices at blank lines or use a new Markdown widget over the full transcript. The first loses setext/list/fence or reference context; the second recreates prior render work and makes trust policy depend on the widget defaults.
- **Reversal cost:** Medium; the package and the Flutter node projection are isolated behind the reply renderer.
- **Important:** yes (changes visible replies and their untrusted-content rendering).
- **Chosen by:** agent (parser and render reuse), user (D60 and approved mockup set the render contract and visual direction).

### D6: Keep scrolling a chat-local reader decision

- **Choice:** Follow until explicit movement away; do not infer user intent from a growing content extent. Observe user scroll input and layout metrics separately, schedule one post-layout follow adjustment while pinned, and keep the offstage pane's follow state and reading position. Reaching bottom manually resumes follow. Jump is the final mockup's centered down-chevron pill near the transcript bottom, above the existing composer, using current button shape, colors and focus treatment. Focus the transcript on activation, move to its latest extent and resume following while new text arrives. Count newly appended logical line breaks since leaving bottom, not wrapped display rows or rebuilds; a partial line without a new line break and a non-text row add zero. The pill remains while scrolled away; no badge when zero. Preserve the reader anchor on retained entries when reflow or head eviction changes geometry. If the anchor is evicted, the existing earlier-history marker explains the first retained line. No new composer or frame UI.
- **Rejected:** Always follow while close to the bottom, or compute unread from rendered rows. Either can steal scroll from the reader or increment on resize without arrival of text.
- **Reversal cost:** Low; state is local and not persisted.
- **Important:** yes (visible interaction).
- **Chosen by:** user (approved interaction); agent (implementation with existing widgets).

### Decision summary

| # | Decision | Choice | Rejected | Reversal cost | Important | Chosen by |
|---|---|---|---|---|---|---|
| S1 | Scope | D60 on current workbench | Bundle with future frame | Medium | Yes | User |
| S2 | Transport and recovery | Preserve control, credit, native backpressure and memory-only history | Alternate native approval channel or journal | High | Yes | User |
| S3 | Spec ownership | Existing agent and protocol specs | New streaming capability spec | Low | No | Agent |
| D1 | Desktop ownership | Session link signal; separate lifecycle signal | Global notification with selectors | Medium | Yes | User, agent |
| D2 | Host coalescing | Bounded post-normalization admission | Delivery wait or unbounded debounce | Medium | Yes | Agent |
| D3 | Permission positions | Optional bilateral control position | Credit-gated control or encoded IDs | Medium | Yes | User |
| D4 | Desktop coalescing | Bounded channel staging independent of painting | Paused hidden streams or frame-only ingestion | Low | Yes | Agent |
| D5 | Markdown | Document parse, exact block reuse | Blank-line freezing or transcript-wide rendering | Medium | Yes | Agent, user |
| D6 | Reader navigation | Follow latch; mockup Jump; logical line count | Distance heuristic or visual row count | Low | Yes | User, agent |

## Assumptions

- **A1:** The desktop can resolve the selected `markdown` version in the mise-pinned workspace without incompatible resolutions. The public `Document.parse` and `Element` AST are [documented for 7.3.1](https://pub.dev/documentation/markdown/7.3.1/markdown/Document-class.html), but this planning step changes no package manifest or SDK state. Depends on D5; verify package resolution and dependency audit before implementing the renderer.

## Carried constraints

- **C1:** A text delta belongs to its session presentation; hidden panes catch up without per-delta builds. Kind: invariant. Destination: spec: specs/agent-sessions/spec.md → Requirement: Text updates are local to the streaming chat.
- **C2:** Text is batched without moving it through a canonical boundary; pending permissions remain actionable before their transcript position. Kind: invariant. Destination: spec: specs/agent-sessions/spec.md → Requirement: Desktop chat batches text in transcript order.
- **C3:** Reference definitions can change an earlier block before completion; settled renders are retained and final display matches a full render. Kind: invariant. Destination: spec: specs/agent-sessions/spec.md → Requirement: Agent replies render as Markdown blocks.
- **C4:** Appending output does not take scroll control from a reader who moved away. Kind: invariant. Destination: spec: specs/agent-sessions/spec.md → Requirement: The chat follows latest output until the user scrolls away.
- **C5:** Pending host text is charged before native consumption advances; boundary flush transfers ownership into the ordered queue and cannot wait for credit just to publish recognized priority control. Kind: invariant. Destination: spec: specs/desktop-host-protocol/spec.md → Requirement: Host text batches preserve ordered transcript boundaries.
- **C6:** OMP approvals still unread behind a full queue have no priority bypass; already-admitted control and native outcomes are distinct. Kind: deliberate gap. Destination: spec: specs/desktop-host-protocol/spec.md → Requirement: OMP approval and Stop progress without transcript credit.
- **C7:** Markdown is a local presentation projection, never a source of further authority or external fetches. Kind: invariant. Destination: spec: specs/agent-sessions/spec.md → Requirement: Agent replies render as Markdown blocks.
- **C8:** Permission placement is negotiated presentation metadata, never a new authority or control dependency. Kind: invariant. Destination: spec: specs/desktop-host-protocol/spec.md → Requirement: Permission notifications can identify their ordered transcript position.
- **C9:** Desktop ingestion, wire record counting and credit grants never depend on pane visibility, mounting or frame callbacks; a hidden or minimized chat drains its channel like a visible one. Kind: rejected alternative. Destination: spec: specs/agent-sessions/spec.md → Requirement: Text updates are local to the streaming chat.

## Diagrams (FULL)

T1 — owned seams:

```mermaid
flowchart LR
    Native[ACP / Codex / OMP] --> Session[AgentSession normalizes and orders]
    Session --> Relay[Run relay and batch]
    Relay --> Data[Credited data channel]
    Session --> Control[Priority channel 0]
    Data --> Link[Session link and transcript]
    Control --> Link
    Link --> Chat[Visible owning pane]
    Link -- lifecycle projection only --> Tab[Tab status and exit]
    Chat --> Blocks[Markdown block presentation]
```

T2 — reader follow state:

```mermaid
stateDiagram-v2
    [*] --> Following
    Following --> ReadingEarlier: user moves up
    ReadingEarlier --> ReadingEarlier: new lines count up
    ReadingEarlier --> Following: Jump or manual return to bottom
    Following --> Following: new layout follows latest extent
```

T3 — an approval with zero transcript credit:

```mermaid
sequenceDiagram
    participant N as Native OMP
    participant H as Host admission
    participant C as Priority control
    participant D as Desktop
    N->>H: text, text, approval
    H->>H: insert batched text within queue room
    H->>C: approval and preceding record count
    C->>D: live permission is actionable
    D->>C: answer, then Stop
    C->>H: admit native writes
    H-->>D: control acknowledgements
    N-->>H: later native terminal evidence
    H-->>D: Stop outcome
    D->>H: grant transcript credit
    H-->>D: earlier text, later canonical records
```

T4 — permission position crosses control, not the transcript channel:

```mermaid
flowchart TD
    Exact[Accepted record count at permission boundary] --> DTO[Optional permission notification field]
    DTO --> Choice[Actionable pending request]
    DTO --> Position[Ordered card position]
    Records[Consumed wire records] --> Position
    Position --> Card[One card in bounded transcript]
```

## State & Ownership (FULL)

| State | Owner (sole writer) | Lifetime | Invalidation / rebuild | Authoritative copy |
|---|---|---|---|---|
| Post-redaction pending text, deadline and accepted count | Host run relay | Until batch commit or run ends | Flush/close cancels deadline; a generation/closed guard prevents stale timer work | Relay; count increases only for inserted records |
| Native pending permissions and cancellation | Existing `AgentSession` | Exact live request/run | Existing native withdrawal/decision/close; no data counter use | Host permission map |
| Decoded record count, pending display text and position barriers | Desktop channel receiver for the link | One live attachment | Reset/fence when host or run changes; accepted failure drains before release | Desktop channel receiver |
| Bounded transcript and request projection | `AgentLink` and owning child projection | Life of the open view | Normal eviction; private memory is dropped on close, not written | Retained canonical records and control request state |
| Visible pane listener, reader anchor, count cursor | Pane state | Mounted pane; stays mounted offstage | Swap subscriptions on link/visibility change; hidden view resumes from latest retained revision | Current pane state |
| Reply AST and reused block views | Reply renderer | Retained reply, current presentation | Intermediate worker results fenced by id, visibility ownership, retained-prefix epoch and last painted revision; invalidate on text change or eviction | Transcript source; cache is disposable |

## Failure & Visibility (FULL)

| Part | Failure | Recovery | Retry safe? | Who finds out |
|---|---|---|---|---|
| Host relay | No credit, native failure, or explicit close | Pause native reads only at existing bound; on unexpected exit flush accepted text before sealing count; explicit dismissal may abandon output | No automatic retry of native actions | Chat status and existing truncation/exit signals |
| Native interaction | Unread, denied, withdrawn or input admission busy | Preserve current runtime semantics; resolved or unavailable cards are not writable | Explicit retry only where admission refused without a native write | User through chat and tab status |
| Desktop ingress | Truncated data, invalid position, obsolete callback | Use the existing stream-failure UI for invalid event data. Bad placement metadata is a distinct, visible transcript-order failure; it cannot retire a valid live control request. On close or host loss settle deferred cards without waiting for unattainable positions | Continue is explicit and rechecks the saved identity | Chat user |
| Markdown worker / renderer | Parse error or worker failure | Do not erase transcript; present retained source as selectable plain text and show the rendering failure in the pane. Retry by rendering the next valid source revision, never resending the turn | Local render only | Chat user |
| Scrolling | Scheduled follow races user scroll or view hides | Recheck view owner and follow latch at execution; preserve reading anchor if retained | User can Jump or scroll manually | Chat user |

## Resource Bounds (FULL)

| Queue / buffer / cache / transfer | Bound | At the bound | Timeout | At 10x / 100x |
|---|---|---|---|---|
| Host live text batch | One per run; at most 16 KiB encoded including line overhead, charged to the existing 1 MiB queue alongside encoded bytes and reservations; no new overflow allowance | Commit charged bytes in place, then use the existing bounded admission for the next value. Larger normalized input uses the existing codec and chunk path; no repartition of a truncated value | 32 ms after first compatible delta on an injected scheduler test code fires explicitly (ADR 0017); not a sliding debounce | Burst work grows in admitted records, not in timers or uncharged storage; native read stops at the existing limit |
| Host reserved/replay deliveries | Existing Codex shared reservation and OMP pre-admission/history limits; no second retained queue | Convert already-reserved output atomically; preserve current failure and admission rules | Existing runtime deadlines | No amplified copies of staged outputs |
| Permission positioning | One count within the existing notification size limit; charge bytes including field in size policy. At most 16 active decisions per run. Deferred historical cards share the 2,000-entry/8 MiB transcript allowance, not a second history; live requests are never evicted with history | Evict oldest resolved history with the existing marker; unresolved controls retain their existing bounded state | No deadline waits on transcript credit | Repeated answered approvals at zero credit cannot retain unbounded deferred cards |
| Desktop pending text | One batch per channel, up to 64 KiB of text; apply large existing records directly and charge text to existing transcript budget on append | Flush previous compatible run before new text would exceed the cap; no accumulation of raw frames or separate pending transcript | 16 ms after first delta on an injected scheduler test code fires explicitly, or immediate boundary; no vsync dependency | Work scales with batches, not hidden paints; stream reassembly and admission limits unchanged |
| Retained transcript and reply views | Existing 2,000 entries / 8 MiB text and metadata per chat, with 64 KiB text slices. Allow only render state for retained replies. Budget AST/presentation cache by source bytes plus node counts and evict offscreen memoized renders before affecting transcript retention | Parse active reply off-isolate above 64 KiB; lazy materialization for completed blocks; never change displayed source because a memoization cache filled | No deadline alters rendered meaning | Single oversized reply has at most the retained 8 MiB source; no parsing all history on a delta and no concurrent copies for the same reply |
| Parser workload | One worker job in flight process-wide; at most one replaceable pending reply id per visible pane, bounded by the 16-pane layout cap. A job owns one bounded request and its result; enqueue keys/revisions, not whole text snapshots | Pick pending visible panes fairly; resolve the latest retained revision at dispatch. On first reveal render visible rows lazily; later rows request work as they come into view | No timer in parser correctness | Incoming changes replace pending work, not create a backlog proportional to deltas |
| Scroll | One reader anchor and seen-line cursor per pane, one pending post-layout follow callback | New change reuses scheduled work; callbacks no-op after revocation | No elapsed-time dependency | Resize/reflow does not increment unread counts |

## Flow & State Gaps (FULL)

- **Host admission versus delivery.** Admission owns one FIFO per run. Boundaries flush a pending accumulator synchronously into that FIFO using bytes already charged; do not call the credit-waiting `flush()` used for OMP Continue. Insert the hosted permission operation exactly where a runtime delivery reports it. For Codex early correlation, carry it as an ordered operation inside the reserved delivery rather than publish while collecting the delivery. Keep its already-reserved byte budget until conversion; publish an actionable permission before awaiting post-admission space. A failed or rejected native offer keeps its existing behavior. Recheck existing authority before publishing a deferred offer, so a stopped, withdrawn, closed or replaced run cannot revive it.
- **Exact control fence.** `afterEventCount` counts records after batching, across all attribution on that one attachment. It can be equal for successive approvals; display in control delivery order. Enqueue the notification before admitting later data. Current writer selection and synchronous desktop dispatch ensure control cannot trail later records (`packages/host_protocol/lib/src/fair_writer.dart:299-312`, `packages/host_protocol/lib/src/connection.dart:74-76,379-407,445-449`, `packages/host_protocol/lib/src/launcher.dart:257-268,273-283`, `packages/desktop/lib/src/launcher_link.dart:344-357,471-475`). Exercise the same read containing earlier records, permission, and later records. Insert at the consumed watermark, not from adapter text or delivery timing. If a negotiated watermark is missing, malformed, negative, backward on the same attachment, or beyond a known final event count, show a transcript-order failure for that session and stop using watermarks for the faulty attachment. Settle its deferred cards at the retained transcript end, without claiming their exact positions. Validate the authority fields separately so a live request with invalid placement is still actionable; this failure does not close the run or disable Stop. A legitimate older peer omits the field because the capability was not negotiated.
- **Authority before placement.** Use a single shared permission projection for both the pending-card area and its later transcript row, not two enabled copies. A fast answer or withdrawal can precede data; its later row is already resolved. Once the watermark is crossed, the model flushes earlier display text then inserts before the next record. A pending approval evicted with earlier entries remains actionable via the existing pending-card path. If explicit close, release, host loss or run replacement makes a watermark unattainable while the pane still exists, append each retained deferred card once at the transcript end after flushing received text, in request order, resolved or marked unavailable as appropriate. Do not discard a recorded answer just because the transport closed. Pane dismissal still discards its in-memory transcript. Never process permission/Stop by reading a transcript row.
- **Failure and teardown.** Unexpected leader exit/delivery failure flushes accepted, redacted host text before sealing; explicit dismiss, unattached abandonment or connection loss may discard contents already allowed to be abandoned. Desktop decodes and increments its wire counter regardless of whether a child view exists. Flush the last local batch before testing a drain complete; a stale timer receiving no new input cannot repopulate the transcript after reset. A held redaction suffix must not cross a displayed boundary as clear text: preserve the existing split-secret protection when publishing safe text before approval, and verify an interleaved canary as well as neighboring ordinary text.
- **Storage slicing is not a Markdown boundary.** A size-capped text entry split in one retained compatible reply does not close fences, end lists, or lose link reference definitions. Type/attribution transitions and inserted permission rows do separate display replies. A definition after the card cannot rewrite the prior reply. Old-peer permission cards use their arrival position as the boundary; a temporary pending control card or priority turn-end status does not split a reply. If eviction drops the earliest slice, invalidate only the affected reply; rebuild it from retained text with the existing omission marker and no attempt to fetch lost data.
- **Arrival versus painting.** The session owns transcript and logical arrival line count, not the widget. Showing a hidden chat catches up once; if the reader previously left bottom, count unseen lines relative to that pane's cursor even if old display entries were evicted. Offstage and replaced views cannot accept a worker result or perform a scheduled Jump. While a first worker render is in flight, show selectable retained source. If an append beats a worker response, paint it only if the reply is still owned and the revision is newer than the last painted one for that retained-prefix epoch; queue a newer revision without discarding every result of a continuously streaming reply.

## Mechanism Ledger (FULL)

| Mechanism | Built? | Why | Evidence that would change the call |
|---|---|---|---|
| One notifier per link and one bounded batch per ingress | Yes | Directly removes the observed redraw and per-record mutation path without stalling native reading for hidden chats | A different desktop state owner replaces link ownership |
| Optional permission position on existing priority notification | Yes | Control can demonstrably precede its ordered rows without credit; no local timing heuristic can recover that position | An owner-approved replacement for the existing mixed-peer contract |
| Ordered permission or Stop through data | No | Would make approval and cancellation depend on credit, against ADR 0012 | Only an owner-approved ADR change |
| Full-document parse of changed reply, block identity cache | Yes | Correctness for multiline structure and references without a second grammar; avoids earlier block widget reconstruction | Count or performance evidence that active-reply rescans dominate; then optimize the parser seam without changing rendering |
| Parser worker for large replies | Yes | An 8 MiB retained active reply would otherwise perform synchronous parsing on the desk­top isolate that handles controls | Evidence that existing retention or parser work has a lower hard ceiling |
| Transcript journal, runtime-side reordering or extra native channel | No | No requirement to recover beyond retained history; not a workaround for an unread OMP frame | Owner-approved later roadmap decision |

## Risks / Trade-offs

- **Run and attribution contamination:** Coalescing below native normalization can silently erase attribution or split-secret protection. Test ACP redaction across a batch and a permission boundary; test root/child and replay-view keys with mixed events and replay/exit fencing. Retain all current codec validation and wire-byte limits.
- **Markdown correctness versus parser work:** Full parse of the dirty reply makes global dependencies exact and render reuse testable, but a long mutable reply still costs parser work. Keep it off the input/UI isolate at the stated bound, limit scheduler work, and do not copy retained messages unnecessarily. Run full-render parity across the enabled constructs, including late link reference definitions (the only enabled document-wide late definitions), setext, fences split between records, tight-to-loose lists and partial Markdown before completion. Exercise nested, delimiter-heavy input and an injected parse failure; compare actual rendered block work, not just rebuild notifications or wall-clock time.
- **Priority regression at zero credit:** A host producer can already pause its own OMP reader. Test independently that an already-read approval is actionable, the exact explicit answer and Stop acknowledge at zero credit with queue room, and no completion is shown until a scripted peer releases native completion. Also prove the full-queue case separately. Use the existing native fixture and explicit gates, not delays (`packages/host/test/it/omp_test.dart:582-650` is the current starting coverage).
- **Batch counts must not depend on the runner:** Unit and widget tests drive the injected flush schedulers and assert counts at explicit boundaries and deadline firings (ADR 0017 decision 2). Native-process integration tests assert byte/content order and outcomes behind event barriers, never the number of records produced by a timed burst.
- **Priority UI versus layout UI:** Continue, permission retirement, close warnings, draft transitions, focus and tab status must keep working. Count real widget builds of the sidebar, tab strip and the three chat panes after a stable setup; separately assert genuine control state still updates the relevant status and exit consumers.
- **Visual evidence:** Use existing desktop styling plus the final mockup, not sample replay UI or a new chat layout. Record the Windows walk and upload three-agent plus Jump evidence to Itsaplan item 223 and link it on the PR; if Itsaplan cannot be reached, post to the PR and notify the coordinator. Do not substitute fixture screenshots for the owner walk.

## ADRs

- **In force, constraining this change:** ADR 0001 (host owns execution), ADR 0002 decisions 3–6 (typed control and credited data with bilateral evolution), ADRs 0003/0004 (local storage, immutable identity and recovery), ADR 0011 decisions 1–3 (existing tab/pane ownership), ADR 0012 decision 2 (separate data and priority control), ADR 0014 decisions 1 and 8–11 (exit and drafts), ADR 0015 decisions 4–9 (Codex correlation and control), ADR 0016 as amended by ADR 0018 decision 4 and ADR 0019 decisions 3–5 (OMP backpressure and run identity), ADR 0017 (deterministic evidence).
- **To record during apply:** No new or superseding ADR. The approved placement metadata implements the existing bilateral evolution rule. Record the batching/parser budgets in `openspec/architecture.md` and the negotiated wire contract in the corresponding specs.

## Open Questions

None.
