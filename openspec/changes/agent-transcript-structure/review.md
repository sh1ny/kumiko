# Review

## Metadata

- **Round:** 3
- **Prior round:** REVISE, with three Critical and five Moderate findings. The owner subsequently approved the scope split recorded in proposal S6.
- **Reviewer:** OpenAI Codex, fresh-context review
- **Tier:** FULL
- **Reviewed:** `proposal.md`, `design.md`, all four spec deltas, the relevant requirements of the four existing specs, `openspec/architecture.md`, ADRs 0002, 0012, 0016, 0017, 0018 and 0020, every cited implementation range, the round-2 review and author responses, and both installed testing skills.
- **Scope:** Design decisions and specification contracts. The approved drawing, the single Ctrl+O decision and the pane header content are excluded.
- **Evidence limit:** The app-server 0.179.0 schema was not independently regenerated. The review uses the supplied schema findings and the repository's adapter implementation. No Codex session was launched.

## Findings

### Critical (blocking)

#### C2. The revised fixed-part budget still permits events larger than 64 KiB

**Location:** `design.md` D3, Resource Bounds and Failure & Visibility; `specs/desktop-host-protocol/spec.md`, *A tool event's fixed part has a bound*.

The revised design fixes the aggregate location problem from round 2. It also makes the right choice about oversized identities: omit the activity visibly rather than truncate an identifier into a possible collision.

The complete fixed-part guarantee remains unsupported.

**Two legacy strings have no bound.** The ACP normalizer copies `status` and `toolKind` directly from the native update at `packages/host/lib/src/agent/normalizer.dart:36-59`. The protocol validator at `packages/host_protocol/lib/src/agent_events.dart:124-158` checks their types, not their lengths. D3 assigns neither a byte allowance nor an overflow policy.

An ACP tool with a short identity and title, no locations, and a 70 KiB unknown status already exceeds the proposed fixed-part limit. The unknown-status mapping does not help because the protocol expressly retains the native `status`.

**The stated field limits do not establish an encoded aggregate bound.** D3 describes a UTF-8 title clamp and a 32 KiB allowance for locations. It does not consistently distinguish UTF-8 string bytes from encoded JSON bytes. A 4 KiB title composed of characters encoded as six-byte JSON escapes can consume 24 KiB on the wire.

Even if the location allowance includes escaping and metadata, the following combination exceeds 64 KiB:

| Fixed data | Encoded size |
|---|---:|
| Escaped title | 24 KiB |
| Locations | 32 KiB |
| Tool identity | 4 KiB |
| Structured input | 4 KiB |
| Subject | 1 KiB |
| **Subtotal** | **65 KiB** |

That excludes attribution, verb, native status, kind, property names and loss markers.

**The identity citation establishes less than D3 claims.** `agent_events.dart:76-93` validates `rootThreadId`, `threadId` and `parentThreadId`. It does not validate `toolCallId` against a 4 KiB bound. Codex constructs the latter from multiple native values at `runtime_driver.dart:2096,2722-2723`.

The existing encoder measures the base at `agent_events.dart:283-303` and ultimately substitutes the too-large marker at line 368. It does not enforce the proposed 64 KiB aggregate.

**Required resolution:** Define an encoded budget for every fixed field, including legacy status and kind, location metadata, all attribution fields, JSON overhead and loss markers. Specify the final degradation order against the actual encoded base, after redaction and before content selection. State whether the identity limit applies to the emitted composite identity or its native components.

Add deterministic cases for an oversized unknown status, escaped title and paths, a composite identity exceeding the limit, and simultaneous maximum-sized normalized and legacy fields. Verify both the 64 KiB base and the 256 KiB complete event.

#### C5. The proposed OMP fields bypass an existing secret-redaction boundary

**Location:** `design.md` D1, D2, D8 and T6; `specs/omp-sessions/spec.md`; `packages/host/lib/src/agent/omp/omp_driver.dart:821-840`.

The design identifies the OMP projection paths but stops its citation immediately before the redaction implementation.

`OmpRuntimeDriver._visibleEvent` explicitly redacts only these presentation fields:

```dart
['text', 'title', 'content', 'locations']
```

The existing OMP argument preview is inside `content`, so it passes through that redaction. Moving arguments into `input` removes that protection unless the new fields are added to the redaction boundary. The derived `subject` and native-name `verb` are also absent from the allowlist.

This affects the live child path at `omp_driver.dart:811` and history encoding through `_encodeVisibleEvent`. An argument containing a known run secret can therefore be redacted in the legacy representation but exposed in the new representation if the builder follows the design without an additional decision.

The existing `agent-tool-access` requirement at `openspec/specs/agent-tool-access/spec.md:101` prohibits sending run secrets to the desktop. `packages/host/lib/src/agent/tool_secret_redaction.dart` provides the existing redaction mechanism, including handling clipped secret fragments.

This also makes T6's rationale incomplete. Tool input crosses today in a protected presentation field. Changing the field changes the protection boundary.

**Required resolution:** Carry forward the existing secret-redaction invariant explicitly. Cover every new presentation string, including input names and values, subject and verb, on live and replay routes. Preserve host-generated routing identities. Apply the final byte bounds after redaction, since replacement text can increase encoded size.

Add fixtures containing a known test secret in a recognized subject, nested input, an input name and a clipped value. Inspect the encoded events for root, child and history delivery. No raw secret or protected boundary fragment may reach the desktop.

### Moderate

#### M4. The preview requirements still contain an impossible scenario and an ambiguous diff representation

**Location:** `design.md` D6; `specs/agent-transcript-display/spec.md`, *Long output starts folded with a preview* and *Diff counts come only from diff items*.

The revised bounded preview metadata is a sound improvement. The text-only Edit fallback and multi-file aggregation also resolve parts of round 2.

Two issues remain.

**The newline-heavy scenario cannot produce its expected result through the specified transport.**

It requires a Run streaming 200,000 one-character lines to show a summary of 200,000 lines. Even with ASCII and LF, those lines occupy at least 399,999 bytes before JSON escaping.

The existing limits are:

- 256 KiB per event and 64 KiB per tool content item at `agent_events.dart:6-9`.
- A bounded cumulative command-output prefix at `runtime_driver.dart:1870-1896`.
- Replacement rather than accumulation of tool content at `agent_transcript.dart:125-153`.

The display requirement itself says counts cover received output after host truncation. Counting all 200,000 lines contradicts that rule.

Use a newline-heavy fixture that fits the received content bound, and a separate oversized fixture that verifies the retained prefix count and truncation mark.

**The renderer cannot always distinguish file text from unified diff text.**

Codex places unified diff text in `newText` at `runtime_driver.dart:2062-2072`. ACP's `_toolContent` at `normalizer.dart:79-100` can emit a diff containing `newText` without `oldText`.

Those representations can have the same shape. A newly created file whose ordinary contents include lines beginning with `+` or `-` must not be interpreted as a unified patch solely because `oldText` is absent.

The phrase "the line difference between them" also leaves the intended result unclear for equal-length replacements. Replacing one line with another should not silently become zero additions and zero removals if the intended summary is a change count.

**Required resolution:** Give the shared renderer an unambiguous representation rule, without a runtime-specific branch. Define counts for replacement, creation and incomplete diff data. Add a new-file fixture containing literal plus and minus prefixes, an equal-length replacement, and a truncated diff.

#### M8. D9 and the mixed-peer guarantee disagree about OMP turn events

**Location:** `proposal.md` S6; `design.md` D2, D9 and A5; both the OMP and protocol deltas.

D9 is sound as a normalization of a successful root result. The driver has three distinct relevant paths:

| Path | Current result | Proposed result |
|---|---|---|
| Root `completed` | `completed` | `end_turn` |
| Admission with `agentInvoked: false` | Synthesized `completed` | `end_turn` |
| Child `completed` | Callback result `completed` | Callback result `end_turn` |

The root and synthetic paths are supported by `omp_driver.dart:564-578,755-759`. Root `error` retains its existing message handling at `:843-857`. The child status mapping is supported by `omp_children.dart:206-213`.

The inconsistency is that D2 promises:

> Without the capability, the event is byte-for-byte what it is today.

The protocol delta likewise says that without the capability each side sends and expects its previous events. D9 changes an existing event value without conditioning that change on negotiation.

There is also a second wire consequence. `agent_session.dart:650-665,674-713` uses the result's stop reason in both the ordered turn event and the `agent/turnEnded` control notification. D9 is not confined to transcript encoding.

Changing a successful reason to `end_turn` does not inherently require a protocol version bump. The old desktop already recognizes it. The design simply needs to state that this is a compatible correction independent of the new tool capability, or gate it consistently.

The child result needs a separate clarification. `omp_children.dart:206-213` produces a lifecycle callback. `omp_driver.dart:808` passes it to `onNativeTurnEnded`, and `agent_session.dart:245-250` uses that callback for Stop settlement. It does not establish a child transcript turn event.

**Required resolution:** Narrow D2's byte-for-byte promise to the negotiated tool-event changes if D9 is unconditional. Document the root control-notification consequence and distinguish the child lifecycle callback from a transcript event.

Add old-desktop/new-host and new-desktop/old-host OMP completion scenarios, plus a child completion case that preserves existing child lifecycle and Stop behavior.

#### M9. The mapping contract does not define how every admitted argument shape becomes structured input

**Location:** `design.md` D1, D3 and D8; `specs/agent-sessions/spec.md`; `specs/desktop-host-protocol/spec.md`.

The wire representation is now clear for ordinary key/value arguments. The source conversion remains incomplete.

The existing OMP conversion at `omp_tool_activity.dart:115-129` produces a bounded prefix of the **entire serialized argument value**, wrapped in an `Input:` text item. It does not produce a bounded list of independently converted entries.

The new design needs to preserve its bounded serialization technique, not reuse its finished text output. A truncated JSON prefix cannot reliably be decoded back into entries. It can also hide a designated subject argument that appears after the prefix.

Several cases remain undecided:

- A top-level ACP `rawInput` that is a list, string or number rather than an object.
- A top-level OMP argument value that cannot be represented as named entries.
- A nested value whose encoded prefix is no longer valid JSON after clipping.
- An input for which every entry is dropped, leaving only evidence of loss.
- The source of structured input for Codex MCP and dynamic tool calls when arguments are available.

The protocol scenario *Raw native data* says an object or list is sent as a JSON string clamped to the value bound. It should distinguish a bounded display prefix from a syntactically complete JSON document.

**Required resolution:** Define conversion for the supported top-level shapes and primitive values. Specify how to represent completely omitted input while keeping the clipped indication visible. Extract the designated OMP subject from the original named argument independently of the bounded input preview. Preserve the existing conversion's bounded-work protections.

#### M10. The display-state diagram does not cover first-seen terminal and historical updates

**Location:** `design.md` T2 diagram and Flow & State Gaps; `specs/agent-sessions/spec.md`, Codex mappings and sparse updates.

The narrowed Codex mapping resolves the unsupported decision to treat `webSearch` and `imageView` as ordinary calls. The ACP and OMP status tables are now present.

The state diagram still permits only an initial transition to Running. The actual history path at `runtime_driver.dart:1199-1204` reconstructs an item through `_item('item/completed', ...)`, and the transcript can receive an update after the original entry has been evicted.

A first-seen completed item should not need an invented running transition. A first-seen item with an unsupported state has no earlier mark to preserve.

The normative scenarios cover a running item followed by an unknown status, but not a historical tool with a reported outcome or a first-seen update with no usable outcome.

**Required resolution:** Permit an initial reported terminal state and a neutral initial state when evidence is absent. State that the completion envelope alone does not establish success. Add historical completion, unknown initial status and first-seen update fixtures. Define the handling of missing mandatory native fields separately from an unknown but well-formed status.

This does not require the deferred turn-ownership mechanism.

### Suggestions

#### S1. Most revised implementation citations are accurate

The following claims were checked against the cited source ranges.

| Claim | Round-3 assessment |
|---|---|
| Transcript limits, sparse merge and 32-status history | Supported by `agent_transcript.dart:6-7,125-153`. |
| Shared root and child renderer | Supported by `agent_pane_view.dart:597,695,702-709`. |
| Normal end suppression and question placement | Supported by `agent_pane_view.dart:235-256,754-756` and `agent_transcript.dart:77`. |
| Transcript placement, padding and list keyboard handling | Supported by the cited `agent_pane_view.dart` and `agent_transcript_list.dart` ranges. |
| No explicit desktop `LogicalKeyboardKey.keyO` binding | Supported by static search. A4's real-shell widget test remains appropriate. |
| ACP fields and absence of raw input | Supported by `normalizer.dart:36-59`. |
| Codex command starts, file changes, output prefix and stop conversion | Supported by the revised `runtime_driver.dart` ranges. |
| Other Codex item types do not become tool lines | Supported by `runtime_driver.dart:1980-2008`, with the named relationship, reasoning, MCP and plan exceptions. |
| OMP native result and synthesized completion | Supported by `omp_driver.dart:564-578,755-759,843-857`. |
| OMP tool capture, argument bounds and incomplete status | Supported by the cited `omp_tool_activity.dart` ranges. |
| OMP child completion | Supports the lifecycle callback, not a general child transcript turn event. See M8. |
| Protocol field validation and unknown-key retention | Supported by `agent_events.dart:124-158`. |
| Capability negotiation | Supported by `messages.dart:84-99,420-426`. |
| Encoder prefix selection and too-large fallback | Supported by `agent_events.dart:283-368`. |
| Existing identity limits | Supported for thread attribution only. See C2. |
| Projection routes outside `AgentSession._project` | The named routes exist. Include the OMP redaction implementation immediately following them. See C5. |

Correct the T4 sequence example as well. The negotiated OMP input example should use `{name: path, value: ...}` rather than `{path, ...}`, and it should retain the native `status` alongside `state`.

The T1 diagram should show that the new normalized fields belong to tool events. Turn events do not acquire the new fields under S6.

#### S2. Retain the event-driven verification strategy

No revised scenario inherently requires an elapsed-time assertion. The newline-heavy case is an input-size contradiction, not a timing problem.

The deterministic tests can use:

- Adapter fixtures that deliver a start and withhold output or completion.
- Explicit ordered delivery of sparse updates and replay markers.
- Encoded byte counts and decoded loss markers for protocol boundaries.
- Widget pumps and measured widget positions for per-item folding, Ctrl+O, remounting and viewport clipping.
- Explicit eviction and history replacement for fold-state cleanup.
- A controlled large input with assertions on retained preview metadata rather than execution time.

These approaches agree with ADR 0017 and the installed Dart unit-test and Flutter widget-test skills.

Add a case for Ctrl+O while the viewport lies entirely inside one tall open item. The normative anchor rule now covers it, but the scenarios do not exercise that branch.

#### S3. Keep the scope split and the shared renderer

The owner's S6 decision removes the principal architectural problem from round 2.

The revised display requirement keeps each tool's last reported state when a turn ends. It does not require the desktop to infer turn ownership from user entries, steering, sequenced control or trailing transcript data.

OMP's existing explicit `incomplete` update remains valid. It comes from the adapter's own tool tracking rather than a new desktop inference.

The negotiated fields remain display data on the credited event channel. They do not grant permission, establish session state or replace native Stop evidence. That division agrees with ADRs 0002 and 0012.

Likewise, deriving an OMP category and subject from a recognized tool name and its designated argument is compatible with ADR 0018 and the existing OMP tool-card requirement. It describes reported activity without granting authority or inventing a native outcome. A3's schema verification should remain a prerequisite to the mapping task.

The semantic theme decision in D7 is consistent with ADR 0020.

## Verdict

VERDICT: REVISE

The owner's scope split resolves the turn-ownership blocker. The revised plan also fixes the incorrect OMP root error mapping, sparse-update defaults, native-name visibility and the Ctrl+O anchoring conflict.

Two blocking issues remain. D3 does not yet guarantee its complete encoded fixed-part budget, and moving OMP input into new fields bypasses the existing presentation-field redaction boundary unless the design explicitly extends it.

Neither issue requires restoring the deferred M2-F5 features. Both can be resolved within the approved scope.

## Required Changes

1. **C2:** Complete the encoded fixed-part budget, including all legacy fields, escaping, attribution, loss markers and the final overflow policy.
2. **C5:** Preserve secret redaction across every new presentation field and projection route. Reapply byte bounds after redaction.
3. **M4:** Replace the impossible newline-heavy expectation and distinguish structured file text from unified patches.
4. **M8:** Reconcile D9 with mixed-peer compatibility, the control notification and the actual child callback path.
5. **M9:** Define structured input conversion, bounded serialization and complete-input-loss behavior for all supported argument shapes.
6. **M10:** Complete the initial-state and historical-item rules without inferring success from a completion envelope.

CHANGES_APPLIED: n/a

## Rebuttals

| Round-2 finding | Round-3 disposition | Assessment of author's response |
|---|---|---|
| C2. Fixed-part budget | **Unresolved** | The aggregate location allowance and oversized-identity policy are improvements. Native status and kind remain unbounded, escaping is not accounted for consistently, and the attribution citation does not cover tool identity. |
| C3. OMP failure mapping | **Resolved** | Accepted by reviewer. S6 removes the shared ending fields. D9 correctly distinguishes native root `error`, synthesized admission completion and child `failed`. The remaining compatibility question is M8. |
| C4. Turn ownership | **Resolved by scope split** | Accepted by reviewer. The owner explicitly moved settlement, shared ending fields and the working line to M2-F5. No retained requirement needs that mechanism. |
| M1. Sparse normalized updates | **Resolved for the reported conflict** | Accepted by reviewer. Defaults apply only to the initial call, unknown updates preserve prior fields, and input replacement clears an absent clipping flag. First-seen historical state is addressed separately in M10. |
| M3. OMP identity and clipping | **Resolved for the reported conflict** | Accepted by reviewer. The open card exposes the native name, and the delta carries native elision, nesting and serialization loss into `inputClipped`. Conversion of the existing bounded prefix into structured entries still needs M9. |
| M4. Diff previews and retained memory | **Partially resolved** | The text-only fallback, multi-file aggregation and bounded preview metadata are accepted. The representation ambiguity and impossible newline-heavy expectation remain. |
| M5. Ctrl+O anchoring | **Resolved** | Accepted by reviewer. The normative rule now gives tail following precedence, includes ordinary entries, covers an item above the viewport and clamps the anchor. The pane-remount scenario is present. |
| M7. Runtime state tables and Codex evidence | **Partially resolved** | The ACP and OMP tables and narrower Codex scope are accepted. The supplied dynamic-tool status evidence supports the chosen vocabulary. Initial terminal states, missing outcomes and historical reconstruction still need explicit treatment under M10. |
| S1. Implementation citations | **Partially resolved** | The corrected Codex and OMP citations support their revised claims. The tool identity assertion remains unsupported, and the child callback needs narrower wording. |
| S2. Event-driven verification | **Resolved** | Accepted by reviewer. No wall-clock gate is necessary. |
| S3. Capability projection routes | **Resolved for capability gating** | Accepted by reviewer. D2 names the bypass routes and gates newly admitted dynamic calls. The separate redaction requirement at those routes is C5. |