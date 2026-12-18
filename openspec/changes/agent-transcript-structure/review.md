# Review

## Metadata

- **Change:** `agent-transcript-structure`
- **Round:** 5
- **Tier:** FULL
- **Prior round:** REVISE — one Critical finding (C5) and four Moderate findings (M4, M10, M11, M12). The owner requested another review after the revisions.
- **Reviewer:** OpenAI Codex
- **Reviewed:** Proposal, design, all four specification deltas, relevant existing requirements and architecture contracts, ADRs 0002, 0012, 0016, 0017, 0018 and 0020, cited implementation ranges, round-4 findings and author responses, and both installed testing skills.
- **Scope:** Design decisions and specification contracts. The approved drawing, single Ctrl+O binding and pane header content are excluded.
- **Evidence limit:** The app-server 0.179.0 schema was not independently regenerated. Schema-specific conclusions rely on the supplied evidence. No Codex session was launched.

## Findings

### Critical (blocking)

None.

**C5 is resolved.** D10 now explicitly requires redaction of mapped presentation strings on every route, including ACP input names and serialized nested object keys. It correctly distinguishes that operation from the existing recursive redaction of JSON values.

The revised protocol scenarios cover the exposure identified in round 4. The clipped-secret scenario also matches the existing boundary-fragment policy rather than promising protection the implementation does not provide.

### Moderate

#### M13. The preview cache cannot serve every specified state transition

**Location:** `design.md` D6 and Resource Bounds; `specs/agent-transcript-display/spec.md`, *Long output starts folded with a preview*; `specs/agent-sessions/spec.md`, *Sparse tool updates keep earlier normalized fields*.

D6 specifies that the desktop scans content when it changes and retains:

> the offsets of the first 12 diff lines or the last 4 text lines in the retained content

The display requirement chooses a preview by **state first**, then category. A status-only update can therefore change which portion of unchanged content must be displayed.

Consider an admitted edit:

1. A running edit supplies a 100-line diff.
2. While running, the folded card must show the last four received lines.
3. A status-only update reports success.
4. The folded card must now show the first twelve diff lines.

The reverse problem occurs when an edit carrying a diff subsequently fails without replacing its content.

The existing merge at `packages/desktop/lib/src/agent/agent_transcript.dart:125-153` preserves content on a status-only update. The new M12 replacement rule deliberately preserves its diff metadata too. Neither causes the content-change scan described in D6.

A cache containing only the first twelve offsets cannot supply the running or failed tail. A cache containing only the tail cannot supply the completed edit preview. Rescanning on every render would contradict the intended bounded preview mechanism.

**Required resolution:** Specify one of two bounded strategies in D6 and Resource Bounds:

- Retain up to twelve leading diff offsets **and** four trailing received-line offsets; or
- Rebuild the relevant offsets when a state or category transition changes the preview policy, even when content is unchanged.

The first strategy is simpler and needs at most sixteen offsets per entry. Neither requires copied output text or a full line index.

Add deterministic running-to-success and running-to-failure fixtures with unchanged diff content.

#### M14. The new Codex dynamic-tool mapping lacks a positive delivery contract

**Location:** `design.md` D1, D2 and A6; `specs/agent-sessions/spec.md`, *The host maps Codex items to shared terms*; `specs/desktop-host-protocol/spec.md`, *Normalized transcript fields require a compatible peer*.

The revised plan explicitly introduces a previously absent tool family:

> `dynamicToolCall` to other (verb its tool name), with input from the item's `arguments` when present.

The capability gate correctly excludes it for older peers. However, the only scenario that specifically names `dynamicToolCall` verifies that it remains absent without negotiation.

The current adapter at `packages/host/lib/src/agent/runtime_driver.dart:1980-2008` has a dedicated MCP path followed by a command/file-change whitelist. A dynamic call currently falls through without becoming a tool event.

Consequently, there is no existing output conversion for this new family that the builder can simply preserve. The revised contract establishes its category, verb, input and status mapping, but does not establish what happens to reported result content or failure details.

An implementation that emits the tool's name and status but discards every result could satisfy the explicit dynamic-call mapping and capability scenarios. That would be inconsistent with the proposal's shared tool-output behavior.

**Required resolution:** Define the supported dynamic-call result projection against the declared app-server version. State which reported result content becomes bounded display content, how unsupported result shapes are handled, and whether a reported failure carries displayable error information.

Add positive negotiated scenarios for:

- A started call followed by completion, updating one card.
- A failed call with reported output or error information.
- A historical dynamic call first seen completed.

Keep the existing older-peer exclusion. If the schema provides no usable output for a particular shape, specify that absence rather than inventing output.

#### M15. The input conversion's bounded-work claim needs an explicit limit for rejected entries

**Location:** `design.md` D3, D8 and Resource Bounds; `specs/agent-sessions/spec.md`, *Tool input becomes named entries*; `specs/desktop-host-protocol/spec.md`, *Normalized fields have fixed byte bounds*.

The revised design correctly bounds **retained input** and directs conversion to stop once the retained prefix is decided. The ordinary case is substantially improved.

There is still a distinction between the output budget and the work needed to discover that output.

Consider a native argument object containing:

- Many entries whose encoded names exceed 64 bytes.
- A final entry with a short, valid name.

Under the stated drop order, each oversized name is discarded, consuming no space in the retained 4 KiB input list. The final valid entry may still fit. The mapper therefore cannot stop merely because the source has supplied substantially more than 4 KiB.

This differs from the existing OMP conversion at `omp_tool_activity.dart:117-129`, where the serialized argument prefix consumes a fixed budget regardless of whether an entry would later be useful.

The current design does not say whether bounded work means bounded by the native frame limit or by a separate conversion budget. Its resource table describes only retained bytes.

This is not an unlimited-memory finding: the existing native frame boundary still matters. It is an unresolved work-accounting contract for the new conversion.

**Required resolution:** State the intended work bound explicitly. Either document the existing admitted native-frame bound as the worst-case traversal limit, with no construction of discarded values, or introduce a fixed inspection budget and mark uninspected input as clipped.

Preserve independent lookup of the designated OMP subject. A late `path` argument must not disappear merely because the display-input traversal stopped.

Add a fixture containing many rejected names followed by an admissible argument. Verify the selected behavior with conversion-operation counts, not elapsed time.

### Suggestions

#### S1. The source citations now support the main implementation claims

The following audit records the cited implementation ranges. Paths are relative to the packages named in the design.

| Citation | Assessment |
|---|---|
| `agent_transcript.dart:6-7,77,125-153` | Supported. Entry and byte caps, normal-end comparison, sparse merge and the 32-status limit are present. |
| `agent_pane_view.dart:157-166,206-256,597,695,702-709,754-756` | Supported. Transcript placement, question separation, shared renderer and normal-end suppression are present. |
| `agent_transcript_list.dart:124-126,161-164,307-321` | Supported. The list owns focus, keyboard scrolling and internal padding. |
| Desktop `LogicalKeyboardKey.keyO` search | No explicit binding found. A4's real-shell widget test remains appropriate. |
| `normalizer.dart:36-59,75` | Supported. ACP retains selected metadata, drops raw input and projects within normalization. |
| `runtime_driver.dart:1614-1624,1663-1669,1741` | Supported. Notification admission, terminal mapping and item dispatch exist. |
| `runtime_driver.dart:1870-1896,1980-2106,2167` | Supported. Cumulative command prefix, item dispatch, file changes, command titles and MCP kind are present. |
| `runtime_driver.dart:2007-2008,2379-2387` | Supported. Invalid mandatory statuses and native identities remain distinct from optional presentation-field fallback. |
| `runtime_driver.dart:2096,2722-2723` | Supported. Tool identity is composed from native values. |
| `omp_driver.dart:564-578,755-759,843-857` | Supported. Synthetic completion, ordinary completion, abort and native errors are distinguished. |
| `omp_children.dart:200-213`, `omp_driver.dart:808`, `agent_session.dart:245-250` | Supported. Child results feed native Stop settlement rather than ordinary transcript turn events. |
| `omp_tool_activity.dart:16,62-80,115-129,175-180,191-198` | Supported. Argument-prefix conversion, native title and explicit incomplete updates exist. D8 correctly identifies the need to adapt the conversion rather than reuse its finished text. |
| `agent_session.dart:405,523,591` | Supported for the respective native-event and ACP redaction routes. D10 now correctly states the limitation of pre-mapping JSON redaction. |
| `tool_secret_redaction.dart:5-36,41-49` | Supported. Boundary protection starts at four characters, and map keys survive recursive JSON-value redaction. |
| `agent_session.dart:650-665,674-713` | Supported. The ordered event and turn-ended control notification both use the result's stop reason. |
| `omp_driver.dart:268,422,504-518,811-840` | Supported. History encoder wiring, replay delivery, child projection and presentation-field redaction are present. |
| `transcript_record.dart:25` | Supported. Record projection calls the agent event encoder directly. |
| `agent_events.dart:76-93,124-158,283-368` | Supported. Attribution validation, unknown-key retention, fixed-base accounting, content-prefix selection and fallback are present. |
| `messages.dart:84-99,420-426` | Supported. Capability constants and mutual intersection are present. |

Two evidence improvements remain worthwhile:

- Cite `agent_events.dart:376-410` for the encoded per-item truncation behavior.
- Provide the schema or recorded evidence for D6's assertion that every relevant Codex file-change diff uses unified syntax. The adapter citation establishes that a string is accepted and placed in `newText`; it does not establish the string's grammar. The existing Codex fixture at `packages/host/test/it/codex_test.dart:5953-5964` uses a minimal `+x` string, not a complete unified patch.

These are evidence improvements, not grounds for assuming the supplied schema claims are false.

#### S2. Make encoded-string accounting terminology exact

D3's fixed-part arithmetic remains sound:

| Allowance | KiB |
|---|---:|
| Tool identity | 4 |
| Three thread attributions | 12 |
| Title | 4 |
| Status and tool kind | 0.125 |
| Locations | 32 |
| Subject | 1 |
| Verb | 0.125 |
| Input | 4 |
| **Total** | **57.25** |
| **Remaining below 64 KiB** | **6.75** |

The remainder is ample for the enumerated key names, delimiters, integer fields and markers.

One terminology detail matters at exact boundaries. `packages/host_protocol/lib/src/messages.dart:533-546` defines `clampJsonString` in terms of encoded string **contents**, excluding enclosing quotes. The delta sometimes describes bounds as the encoded JSON size of a string.

Specify that individual string allowances follow `clampJsonString`'s convention, while aggregate list, location and event allowances include their complete JSON serialization. This avoids disagreement over two bytes in boundary tests without altering the design.

#### S3. Clarify two residual fallback cases

The new neutral-state requirement is under *A tool's first event may be terminal*, but its normative sentence says:

> An admitted event with an unknown status ... SHALL carry no state and show a neutral mark.

The separate sparse-update requirement and Codex unknown-status scenario correctly require an existing running mark to survive.

Add “first” before “admitted event” in the neutral-state sentence. That makes the intended distinction explicit.

Similarly, distinguish a genuinely empty argument object from an object whose entries were all discarded. The latter must produce `input: []` with `inputClipped: true`; an intact empty object has not necessarily suffered loss. The current “with no entry left” wording can be read either way.

#### S4. The protocol gate and the M2-F5 split are coherent

The principal architecture decisions are sound.

- **ADR 0002:** Optional tool fields and newly projected dynamic tool events are behind a mutually negotiated additive capability. No protocol version bump is needed.
- **ADR 0012:** The new `state` is tool presentation metadata on the credited transcript channel. It does not replace sequenced agent state, authorize operations or settle Stop. The bounded string representation of arguments does not tunnel native runtime frames.
- **ADRs 0016 and 0018:** Mapping a recognized native tool name to a shared display category and reading its designated argument does not invent a native operation, location or outcome. The existing OMP root-card requirement remains compatible with preserving the native name and reported input and output.
- **ADR 0020:** Semantic status, diff and divider roles keep appearance in the desktop.

A3 remains an important prerequisite. Verify the OMP tool names and argument keys before implementing the mapping table. Unknown tools must remain unknown rather than being classified from an incidental argument.

D9 is also coherent. Both root completion paths should emit `end_turn`, independently of the new capability. Existing subagent results retain their Stop-settlement meaning. The reverse mixed-peer scenario now correctly allows an older host's `completed` line to remain visible.

None of the remaining findings requires turn ownership, inferred settlement of running calls, a shared ending field or a working indicator. Those remain appropriately deferred to M2-F5.

#### S5. The scenarios can be verified without elapsed-time assertions

The revised scenarios are compatible with ADR 0017 and the installed testing skills.

| Behavior | Deterministic evidence |
|---|---|
| Running line before completion | Deliver the start fixture, inspect the transcript, then release completion. |
| Sparse updates and replay | Deliver ordered fixtures and assert the resulting fields and card identity. |
| Fixed-part and content limits | Measure encoded JSON bytes and inspect retained fields and loss markers. |
| Secret redaction | Inspect encoded live, child and replay events using known fixture secrets. |
| Conversion and preview work | Count inspected entries and retained offsets. |
| Ctrl+O and individual toggles | Send key or pointer events, pump the widget tree and inspect state. |
| Scroll anchoring | Compare widget coordinates and scroll extents after layout. |
| Eviction and pane movement | Drive explicit eviction and remount operations. |
| OMP normal completion | Deliver the native result and inspect both ordered and control messages. |

The revised 20,000-line case is feasible as a single encoded text item: 20,000 one-byte characters and 19,999 escaped LF separators require 59,998 bytes before the small JSON wrapper, below 65,536 bytes.

No scenario inherently needs a real-time correctness deadline.

For streaming widget tests, use explicit pumps after fixture delivery rather than waiting for an indefinitely animated running indicator to settle.

## Verdict

VERDICT: APPROVE_WITH_CHANGES

All five round-4 blocking or moderate findings are resolved. The host normalization boundary, capability negotiation, fixed-part budget, redaction policy, OMP completion correction and narrowed scope are suitable to retain.

The remaining issues are local specification and design corrections. The preview cache needs to support state-only transitions, the newly admitted Codex call family needs a positive result contract, and the conversion-work bound needs to be explicit. None requires reconsidering the approved layout or reopening M2-F5.

## Required Changes

1. **M13 — Preview transitions:** Amend D6 and Resource Bounds to retain both required preview ranges or rebuild offsets on relevant state/category changes. Add unchanged-content success and failure transition scenarios.
2. **M14 — Dynamic tool calls:** Define the supported Codex `dynamicToolCall` result and error projection using version-specific evidence. Add negotiated live, failure and history scenarios.
3. **M15 — Conversion work:** Define the worst-case inspection bound for discarded input entries, preserve independent subject lookup, and add an operation-count fixture for many rejected names followed by a valid argument.

CHANGES_APPLIED: yes

## Rebuttals

| Round-4 finding | Round-5 disposition | Assessment of author's response |
|---|---|---|
| C5. ACP input keys bypass redaction | **Resolved** | Accepted by reviewer. D10 explicitly covers mapped input names and serialized nested keys after mapping and before final bounds. The revised live/history scenarios and boundary-fragment wording address the reported exposure. |
| M4. Encoded newline fixture and incomplete diffs | **Resolved** | Accepted by reviewer. The 20,000-line fixture fits the encoded item bound. The truncated-diff scenario distinguishes whole-native counts from received preview content. Missing new text receives no counts. |
| M10. Native admission versus neutral display | **Resolved** | Accepted by reviewer. D2 preserves native validation, the delta distinguishes admitted events from malformed core items, and T2 includes directly reported declined and incomplete states. S3 is a wording clarification. |
| M11. Oversized-identity notice ownership | **Resolved** | Accepted by reviewer. D3 assigns one flag per host turn or history load, retains no rejected identities and coalesces repeated updates. The new fixture covers multiple oversized calls and subsequent valid activity. |
| M12. Stale diff summaries | **Resolved** | Accepted by reviewer. Content replacement now replaces or clears all three diff fields together. Status-only updates retain them. The diff-to-text scenario exercises both behaviors. M13 concerns preview offsets, not stale diff metadata. |
| S1. Source citations | **Substantially resolved** | Accepted by reviewer for the revised redaction and history citations. The remaining encoded-item and Codex diff-format evidence improvements are recorded above. |
| S2. Mixed peers and child results | **Resolved** | Accepted by reviewer. Compatibility wording is narrowed to tool events, the obsolete child-result impact is removed, and the reverse mixed-peer scenario is present. |
| S3. Redaction diagram and carried constraints | **Resolved for the reported ordering and formatting** | Accepted by reviewer. T1 now shows derivation, redaction and encoded bounds in the intended order. C5 and C6 have separate destinations. D2 remains the authoritative description of projection bypasses. |
| S4. Preview memory and conversion work | **Partially resolved** | The offset-only cache resolves copied-preview memory. Early termination resolves the ordinary retained-prefix case. The remaining state-transition and rejected-entry cases are M13 and M15. |
| S5. Scope split and deterministic verification | **Resolved** | Accepted by reviewer. The revised artifacts retain the owner's split, and the scenarios remain testable without wall-clock assertions. |