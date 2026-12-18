# Review

## Metadata

- **Round:** 2
- **Prior round:** REVISE, with three Critical and seven Moderate findings.
- **Reviewer:** OpenAI Codex, fresh-context review
- **Tier:** FULL
- **Reviewed:** `proposal.md`, `design.md`, all four spec deltas, the relevant requirements of the four existing specs, `openspec/architecture.md`, ADRs 0002, 0012, 0016, 0017, 0018 and 0020, the cited implementation paths, the round-1 responses and both installed testing skills.
- **Scope:** Design decisions and specification contracts. The approved drawing, the single Ctrl+O decision and the pane header content are excluded.

## Findings

### Critical (blocking)

#### C2. The fixed event budget still does not guarantee that tool identity survives

**Location:** `design.md` D3 and Resource Bounds; `specs/desktop-host-protocol/spec.md`, *Normalized fields fit the event bound before output does*.

The revised degradation order is sound: reserve space for normalized fields and let content yield. The claim that the fixed part always fits is not.

D3 relies on an existing 4 KiB title limit and location caps. Those limits do not apply uniformly across adapters.

- `packages/host/lib/src/agent/runtime_driver.dart:2020` clamps the Codex command title.
- `packages/host/lib/src/agent/normalizer.dart:36-59` passes through ACP tool identity, title, status, kind and location values without equivalent byte clamps.
- `packages/host_protocol/lib/src/agent_events.dart:283-303` limits the **number** of locations to 64, not their combined encoded size.
- `agent_events.dart:368` still replaces an oversized event with the too-large marker.

For example, 64 locations with 4 KiB ASCII paths already consume 256 KiB before their JSON structure, identity, attribution and normalized fields. Reducing the output to zero cannot make that event fit.

The revised protocol requirement expressly guarantees that identity, category, state, verb and subject always fit. The existing encoder cannot satisfy that guarantee.

**Required resolution:** Establish an encoded budget for the complete fixed part, including legacy fields, locations, attribution, escaping and loss markers. Specify the degradation order when the fixed part itself exceeds the allowance. Preserve usable tool identity without silently truncating identifiers into collisions.

Add scenarios for oversized ACP titles, aggregate location overflow, oversized identity and a fixed part that fits before normalization but exceeds the limit afterward. Keep the unnegotiated path unchanged.

#### C3. The ending table maps the wrong native OMP failure status

**Location:** `specs/agent-sessions/spec.md`, *The host reports each turn ending in shared terms*; `design.md` D2 and D9.

The separate `nativeReason` field fixes the original Codex problem. The OMP mapping remains incorrect.

The revised requirement maps OMP `failed` to failed. The root driver accepts these statuses instead:

| Native root status | Current session result |
|---|---|
| `completed` | `completed` |
| `aborted` | `cancelled` |
| `error` | `error`, with an exception |

See `packages/host/lib/src/agent/omp/omp_driver.dart:755-759,843-857`.

`failed` appears in the child lifecycle mapping at `omp_children.dart:207-213`. It is not the root prompt-result status.

This matters because an actual OMP provider failure would fall through the new mapping. The existing `omp-sessions` requirement at `openspec/specs/omp-sessions/spec.md:123-136` also requires the bounded, redacted native error message to remain visible.

There is a second distinction to settle. `omp_driver.dart:564-578` synthesizes a completed result for a prompt handled without invoking the agent. There is no native terminal reason to preserve on that path.

**Required resolution:** Map root OMP `error` to failed with `nativeReason: error`. Keep child lifecycle statuses distinct. Specify that synthesized results omit `nativeReason` when no native terminal reason exists. Preserve the existing error-message requirement and define how the transcript avoids duplicate failure lines.

Add scenarios for an OMP provider error, an oversized provider error, and admission without agent invocation.

#### C4. D9 cannot reliably identify the current turn from the proposed boundaries

**Location:** `design.md` D9, A5, State & Ownership and Failure & Visibility; `specs/agent-transcript-display/spec.md`, *An ending settles only its own turn's unfinished calls*; `specs/agent-sessions/spec.md`, *Running calls and waits are visible*.

The revised design correctly excludes child work from root settlement. Its remaining boundary rule, "after the turn's user entry", does not uniquely identify a turn.

**Steering creates another user entry within the same turn.** `packages/host/lib/src/agent/agent_session.dart:774-782` projects accepted steering text as `AgentEventKind.user`. The existing Codex specification requires steering to target the current turn rather than start another one.

Consider this sequence:

1. A root prompt starts.
2. Command A starts.
3. The user steers the same turn.
4. Command B starts.
5. The turn is interrupted.

Using the latest user entry as the boundary leaves A running. The design does not specify how the desktop distinguishes a steering entry from the original prompt. Eviction of the original prompt creates a related problem.

**A5 has an answer in the existing code, but it does not solve ordering.** `packages/desktop/lib/src/agent/agent_controller.dart:843-883` applies sequenced control state. Lines 2190-2201 recognize running, waiting for approval and stopping as active states. The controller receives transcript data separately at line 1776.

ADR 0012 decision 2 explicitly allows control state to overtake trailing transcript data. Consequently:

- Idle can arrive before the previous turn's terminal transcript event.
- A subsequent Running state can arrive while the desktop still has the preceding turn's transcript data to consume.
- An earlier running tool can suppress the new turn's working line if the desktop cannot distinguish the two.
- The previous turn's delayed ending can remove the new turn's working line.

D9 also removes the working line on a turn event, but the specified error-without-result path emits only a notice. A generic notice does not identify a terminal failure.

The failure table treats absence of the working line as an acceptable fallback. That contradicts the new normative requirement.

**Required resolution:** Settle A5 before task generation. Define a display-turn boundary that distinguishes admission from steering and survives transcript eviction. Specify how the working line reacts to sequenced control and ordered transcript data without treating either as the other.

The design must also cover failure without a turn event, replay, delayed credit, stale terminal data, and teardown. Keep the host authoritative for session state and Stop availability.

Add deterministic event-order scenarios for the steering sequence above, delayed previous-turn delivery after the next turn starts, failure without a result, and eviction of the initiating prompt.

### Moderate

#### M1. Sparse normalized updates can overwrite previously established information

**Location:** `design.md` D1, D2 and Flow & State Gaps; `specs/agent-sessions/spec.md`, *The host maps Claude tool calls to shared terms*; `specs/desktop-host-protocol/spec.md`.

The protocol now names the capability, fields, enum values, byte bounds and mixed-peer behavior. The remaining conflict is between default mapping and sparse replacement.

The Claude requirement maps a missing ACP kind to `other`. ACP updates may omit `kind`, and `normalizer.dart:36-59` preserves that omission. The desktop currently merges fields with `prior.fields.addAll(fields)` at `agent_transcript.dart:125-153`.

A Read that receives a subsequent status-only update would therefore become Other if the mapping function follows the new requirement literally. The same issue arises for a previously known state followed by an unknown native status. The scenario requires a neutral mark, while the design says absent fields preserve earlier values.

The contract also needs to distinguish replacement of structured input from retention of its previous `inputClipped` marker.

**Required resolution:** Define defaults separately for initial calls and sparse updates. Specify whether an omitted, invalid or explicitly empty field preserves or clears its prior value. Define `inputClipped` as a boolean and give it replacement semantics alongside `input`.

Add a Read start followed by a status-only update, a running item followed by an unknown status, and a clipped input followed by a complete replacement.

#### M3. The OMP mapping is compatible with ADR 0018, but the display and clipping contracts remain incomplete

**Location:** `design.md` D8 and A3; `specs/omp-sessions/spec.md`; existing `openspec/specs/omp-sessions/spec.md:262-279`.

Deriving a display category from a recognized native tool name and its designated argument is consistent with ADR 0018. It neither grants authority nor invents execution evidence. Verifying A3 before the mapping task is an appropriate dependency.

Two issues remain.

First, the existing requirement says the card must **show** the reported name and status. The new requirement preserves the name in the wire title, but the shared renderer replaces it with a normalized verb and mark. For example, `bash` becomes Run. Retaining a field that the user never sees does not satisfy the existing wording.

Second, `packages/host/lib/src/agent/omp/omp_tool_activity.dart:115-129` currently detects native elision, limits serialization and handles recursively nested arguments. The revised contract clamps JSON strings but does not state that native elision or a serialization failure sets `inputClipped`. An elided value can fit comfortably within 1 KiB.

**Required resolution:** Reconcile the existing visible-name requirement with the shared renderer. Define where native identity remains inspectable, or modify that requirement explicitly.

Require visible input-loss indication for native elision, excessive nesting and serialization failure as well as local byte cuts. Preserve bounded conversion without first constructing an arbitrarily large nested JSON string.

#### M4. Diff previews and the line-index memory budget need precise definitions

**Location:** `design.md` D6 and Resource Bounds; `specs/agent-transcript-display/spec.md`, *Long output starts folded with a preview*.

The revised precedence and received-output rules resolve most of round 1's preview concerns.

The remaining cases concern what constitutes a diff and what the index retains.

- Codex stores the native diff string in `newText` at `runtime_driver.dart:2062-2072`.
- ACP diff content can describe old and new file text.
- OMP can return ordinary text for an Edit or Write without a structured diff.

The proposal promises added and removed counts, but the plan does not say how to obtain them from these different representations without runtime-specific rendering or inventing a diff. The requirement also does not specify the preview for a successful Edit that has text but no diff.

The resource table describes the line index as bounded by the transcript's 8 MiB limit. That limit currently accounts for transcript content and metadata, not a separate list of line offsets. A newline-heavy transcript can require millions of offsets. The retained index can therefore consume substantially more memory than the source it indexes.

**Required resolution:** Define which structured representations support added and removed counts, how multi-file diffs are aggregated, and the fallback for text-only edits. Specify a retained-memory budget for preview metadata. A bounded first/last-line index plus counts may suffice if full random access is unnecessary.

Add scenarios for a text-only Edit, a multi-file diff, and newline-heavy retained output.

#### M5. The normative Ctrl+O anchor still conflicts with tail following

**Location:** `design.md` D5; `specs/agent-transcript-display/spec.md`, *Ctrl+O opens or folds the whole chat*.

D5 correctly gives tail following precedence and clamps the anchor to the scroll range. The normative Ctrl+O requirement still says the first visible item's header **shall** remain in place, without either qualification.

Opening every retained item while pinned to the tail cannot generally preserve both the first visible header's position and the tail. The existing follow-latest requirement at `openspec/specs/agent-sessions/spec.md:603-615` makes this a behavioral contract, not a drawing issue.

There is also no defined anchor when the first visible entry is an ordinary reply without a foldable header, or the viewport begins inside a tall open item.

**Required resolution:** Apply D5's priority and clamping rules to the normative Ctrl+O requirement. Define the anchor for ordinary text and partially visible items. Add a tail-pinned toggle-all scenario, a reading-position scenario and the pane-remount scenario requested in round 1.

#### M7. The adapter tables still omit state mappings and evidence for the newly admitted Codex types

**Location:** `design.md` D1, D9, A1 and A2; `specs/agent-sessions/spec.md`.

The ACP category and Codex file-change tables are improvements. They do not yet define the complete normalized state contract.

The requirement enumerates Codex statuses but does not give the corresponding ACP and OMP status tables. The current OMP paths emit `in_progress`, `completed`, `failed` and `incomplete` at `omp_tool_activity.dart:82-106,133-138,191-198`.

The newly admitted Codex types also need an explicit lifecycle rule. The supplied 0.179.0 evidence establishes that `webSearch`, `imageView` and `dynamicToolCall` are recognized item types. The design's schema summary does not establish that each supplies a `status` field or shares the command-execution status vocabulary.

Without a rule for a recognized `item/started` or `item/completed` lacking a status, the builder must choose between the running-line requirement and the unknown-status fallback.

The existing Codex history path additionally reconstructs items through `_item('item/completed', ...)` at `runtime_driver.dart:1199-1204`. Mapping every completion envelope to success would risk inventing historical outcomes.

**Required resolution:** Supply ACP and OMP state tables. Establish the relevant fields and lifecycle evidence for each newly recognized Codex type before its mapping task. Distinguish an observed start, a reported outcome, an unsupported status and a historical item without outcome evidence.

Add representative sparse, statusless and historical fixtures. Keep approval denial separate from a reported tool outcome.

### Suggestions

#### S1. Correct the remaining citations and qualify unsupported claims

The revised Context section fixes most of round 1's citation problems.

| Claim | Round-2 check |
|---|---|
| Transcript limits, merge and 32-status cap | Supported by `agent_transcript.dart:6-7,125-153`. |
| Shared root and child renderer | Supported by `agent_pane_view.dart:597,695,702-709`. |
| Turn suppression and question placement | Supported by `agent_pane_view.dart:235-256,754-756`. |
| List layout, padding and keyboard handling | Supported by `agent_pane_view.dart:157-166,206-234` and `agent_transcript_list.dart:124-126,161-164,307-321`. |
| Codex command starts, output prefix, file changes and stop conversion | Supported by the revised `runtime_driver.dart` references. |
| Every other Codex item returns nothing | Too broad. `runtime_driver.dart:1980-2008` handles relationships, reasoning, MCP and plans before the remaining-type exclusion. Say that other types do not become tool calls. |
| OMP prompt endings | Include `omp_driver.dart:843-857` for the actual root error mapping. Line 578 is a synthesized admission outcome. |
| OMP argument capture, clipping, title and incomplete status | Supported by the cited `omp_tool_activity.dart` ranges. |
| Child completion | `omp_children.dart:200-213` supports separate tool finalization and a lifecycle callback, not a general child transcript turn event. The revised design no longer requires that inference. |
| Protocol validation, unknown-key retention, negotiation and content truncation | Supported by `agent_events.dart:124-158,283-368` and `messages.dart:84-99,420-426`. |
| Universal 4 KiB title cap and safe fixed base | Unsupported. See C2. |
| No desktop Ctrl+O binding | The static search found no `LogicalKeyboardKey.keyO` binding in `packages/desktop/lib`. A4's shell test remains useful. |
| Sequenced session state | Cite `agent_controller.dart:843-883,1776,2190-2201` and ADR 0012 decision 2 rather than leaving A5 unchecked. |

The branch and project-frame statements are appropriately identified as coordination information.

#### S2. Keep the event-driven verification strategy

No revised scenario inherently requires a wall-clock assertion. The code-mode scenario can use the supplied evidence as its premise and a fixture that withholds the first command start. It need not launch a Codex session.

Use controlled event delivery for the remaining cases:

- Admit a turn, withhold tool starts, and assert the working line after a widget pump.
- Deliver a command start while holding output and completion independently.
- Hold transcript credit while delivering control transitions.
- Release prior-turn transcript events after the following turn has started.
- Measure widget positions before and after a pump for folding and clipping.
- Assert encoded byte counts and decoded loss markers for the protocol boundaries.

These tests follow ADR 0017 and the installed Dart and Flutter testing skills. Do not turn the observed sandbox wait into a timing threshold.

#### S3. Keep the capability boundary explicit on every projection route

The additive capability and unchanged protocol version are appropriate under ADR 0002. Normalized display fields on the credited event channel are appropriate under ADR 0012.

The implementation tasks should name the projection routes that bypass `AgentSession._project`:

- `packages/host/lib/src/agent/normalizer.dart:75`
- `packages/host/lib/src/agent/omp/omp_driver.dart:504-518,811-822`
- `packages/host/lib/src/agent/transcript_record.dart:25`

The capability must govern newly admitted Codex tool events as well as their additional fields. Otherwise a legacy peer could receive tool calls it never received before.

Bounded extraction of argument values is consistent with the raw-frame boundary. The mapping must not forward an entire runtime envelope serialized into a string.

## Verdict

VERDICT: REVISE

Round 2 resolves the unsupported Codex code-mode attribution and improves the protocol contract substantially. Three blocking issues remain: the fixed-part byte guarantee, the incorrect OMP root failure mapping, and turn ownership when steering or delayed transcript delivery changes the apparent boundary.

The working-line requirement is achievable without inventing calls. Its relationship to sequenced control and ordered transcript delivery must be decided before implementation tasks are generated.

This is the second consecutive REVISE round. The repository review template requires escalation to the user. No user override is recorded.

## Required Changes

1. **C2:** Define a complete encoded fixed-part budget and a degradation policy that preserves valid identity and visible loss.
2. **C3:** Correct OMP native failure mapping and distinguish synthesized endings from reported native reasons.
3. **C4:** Settle A5 and define ordered display-turn ownership across steering, eviction, delayed credit, replay and failure without a result.
4. **M1:** Specify sparse-update defaults, replacement semantics and independent input-loss metadata.
5. **M3:** Reconcile visible OMP identity with the existing requirement and preserve bounded conversion and native clipping evidence.
6. **M4:** Define diff representation, text-only edit behavior and retained preview-index memory bounds.
7. **M5:** Make the normative Ctrl+O anchoring contract agree with D5 and follow-latest.
8. **M7:** Complete the runtime state tables and verify lifecycle evidence for newly mapped Codex items before their adapter tasks.

CHANGES_APPLIED: n/a

## Rebuttals

| Round-1 finding | Round-2 disposition | Assessment of author's response |
|---|---|---|
| C1. Unknown Codex items treated as calls | **Resolved** | Accepted by reviewer. The schema and supplied session evidence support dropping unknown types and displaying a working line instead of inventing a code-mode call. The working line's ordering is a separate issue under C4. |
| C2. Unsatisfiable event-bound guarantee | **Unresolved** | Content yielding and encoded input limits are correct. D3 still assumes fixed-part limits that ACP does not enforce. |
| C3. Native stop reason unavailable | **Unresolved** | Capturing `nativeReason` at the adapter fixes the original loss. The root OMP error mapping is wrong, and synthesized outcomes need an omission rule. |
| M1. Incomplete wire contract | **Unresolved** | The capability, vocabulary, receive validation and mixed-peer routes are substantially improved. Sparse-update semantics still conflict with adapter defaults. |
| M2. Ownership of unfinished tools | **Unresolved** | Excluding children and preserving terminal states are correct. Steering, evicted boundaries and overtaking control remain unresolved under C4. |
| M3. OMP subject and identity | **Unresolved** | The named-argument rule and A3 ordering are accepted. Visible native identity and clipping evidence remain unspecified. |
| M4. Preview precedence and bounds | **Unresolved** | The revised precedence, aggregate counting and last-received rule are accepted. Diff semantics and retained index memory still need decisions. |
| M5. Toggle scope and scroll behavior | **Unresolved** | All-retained scope and per-chat ownership are accepted. The normative toggle-all anchor still omits D5's exceptions. |
| M6. Question placement | **Resolved** | Accepted by reviewer. Questions remain outside the ordered transcript and retain their existing priority-control presentation. |
| M7. Claude and Codex mappings | **Unresolved** | The category, location and mixed-file rules are improved. State tables and statusless lifecycle evidence remain incomplete. |
| S1. Implementation citations | **Partially resolved** | Most references are corrected. The unsupported fixed-base claim and missing OMP error and A5 references remain. |
| S2. Event-driven verification | **Resolved** | Accepted by reviewer. The revised scenarios can be exercised with controlled event delivery and widget pumps. |
| S3. Fold-state ownership and macOS shortcut | **Resolved** | Accepted by reviewer. The proposal and D4 agree on ownership, and the display spec names Cmd+O on macOS. |