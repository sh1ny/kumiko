# Review

## Metadata

- **Change:** `agent-transcript-structure`
- **Round:** 4
- **Tier:** FULL
- **Reviewer:** OpenAI Codex
- **Prior round:** REVISE — two Critical and four Moderate findings.
- **Reviewed:** Proposal, design, all four specification deltas, relevant existing requirements and architecture contracts, ADRs 0002, 0012, 0016, 0017, 0018 and 0020, cited implementation ranges, round-3 findings and author responses, and both installed testing skills.
- **Scope:** Design decisions and specification contracts. The approved drawing, single Ctrl+O binding and pane header content are excluded.
- **Evidence limit:** The app-server 0.179.0 schema was not independently regenerated. Schema-specific observations rely on the supplied evidence. No Codex session was launched.

## Findings

### Critical (blocking)

#### C5. ACP input names still bypass secret redaction

**Location:** `design.md` D8, D10 and carried constraint C6; `specs/desktop-host-protocol/spec.md`, *New presentation strings are redacted like the old ones*.

The revised design correctly extends OMP's presentation-field redaction to `input`, `subject` and `verb`. It also correctly requires final byte bounds after redaction.

The remaining problem is D10's assertion:

> ACP's whole-JSON redaction already covers `rawInput` before mapping.

It covers string **values**, not object **keys**.

The implementation at `packages/host/lib/src/agent/tool_secret_redaction.dart:41-49` recursively redacts map values while retaining their original keys:

```dart
for (final e in m.entries)
  e.key! as String: redactToolJson(e.value, redact),
```

`agent_session.dart:523` applies that transformation before calling `normalizeAcpUpdate`. The current normalizer drops raw input altogether. The proposed mapping introduces a new projection of the surviving keys into display strings.

Consider an ACP input of this form, using a known fixture secret:

```json
{
  "<known-run-secret>": "ordinary value"
}
```

The pre-normalization redactor leaves the key intact. D8 converts it into an input entry:

```json
{
  "name": "<known-run-secret>",
  "value": "ordinary value"
}
```

A typical encoded 256-bit secret can fit within the 64-byte name allowance. The input bound therefore does not guarantee its removal.

Nested object keys present the same problem when the mapper serializes a non-string value into a JSON-text prefix. The original key becomes part of a display string after the existing ACP redaction has finished.

This is a new exposure of data that the existing normalizer never sends. It violates both the revised protocol requirement and `openspec/specs/agent-tool-access/spec.md:101`.

The implementation also distinguishes protected boundary fragments from arbitrary fragments: `tool_secret_redaction.dart:5-36` protects matching boundary fragments of at least four characters. The revised clipped-secret scenario should reflect that distinction or require redaction before any potentially lossy conversion.

**Required resolution:** Apply redaction to the mapped ACP presentation strings, including input names and serialized nested values, before their final encoded bounds. Do not rely exclusively on pre-normalization JSON traversal. Preserve routing identities and native argument lookup semantics.

Add deterministic ACP fixtures covering:

- A known secret in a top-level input key.
- A known secret in a nested object key.
- A secret crossing the input-value clipping boundary.
- Live and history delivery through the actual encoded event path.

Keep the newly added OMP coverage. The OMP portion of the previous finding is resolved.

### Moderate

#### M4. The revised newline-heavy fixture still exceeds the encoded content-item bound

**Location:** `specs/agent-transcript-display/spec.md`, *Diff counts come from the host*, scenario *Newline-heavy output*; `design.md` D6 and Resource Bounds.

The author replaced the impossible 200,000-line case with:

> a Run's received output is 30,000 one-character lines within the content bound

That fits a **raw UTF-8** allowance of 64 KiB, but not the existing **encoded JSON** content-item allowance.

For a single command-output text item containing one ASCII character per line:

| Representation | Minimum bytes |
|---|---:|
| 30,000 ASCII characters | 30,000 |
| 29,999 LF separators in raw text | 29,999 |
| Raw text total | 59,999 |
| 29,999 LF separators encoded as `\n` | 59,998 |
| Encoded string contents | **89,998** |
| Existing encoded content-item bound | **65,536** |

The JSON object and string delimiters increase the encoded size further.

This matters because:

- `packages/host/lib/src/agent/runtime_driver.dart:1870-1896` emits one cumulative command-output text item.
- `packages/host_protocol/lib/src/agent_events.dart:305-320,376-410` measures the encoded item and truncates its string values to fit.
- `packages/desktop/lib/src/agent/agent_transcript.dart:125-153` replaces supplied content rather than accumulating successive snapshots.

Consequently, a Codex Run using the ordinary command-output path cannot deliver the specified 30,000 one-character lines in that item.

The scenario could be constructed with multiple independently bounded content items, but it does not say so and would no longer exercise the ordinary single-item command path.

The remainder of the M4 response is sound. Explicit `diffFormat`, host-provided counts, the equal-length replacement rule and the literal-plus/minus new-file case resolve the earlier representation ambiguity.

Two smaller gaps remain:

- The new oversized-output scenario covers a Run, not the previously requested truncated diff. The distinction matters because diff counts describe the whole native diff while preview line counts describe received content.
- D6 gives a rule for counting old and new texts but does not define whether an absent required text means creation, deletion or incomplete data in every admitted diff shape. The existing ACP normalization at `normalizer.dart:90-97` can omit either field.

**Required resolution:** Use a single-item fixture that fits the encoded bound, such as 20,000 one-character ASCII lines, or explicitly specify several independently bounded content items. Add a truncated-diff fixture and define the handling of incomplete diff data without claiming counts unsupported by the native event.

#### M10. The new first-event rule conflicts with existing Codex validation

**Location:** `specs/agent-sessions/spec.md`, *A tool's first event may be terminal*; `design.md` D1, D2, T2 and Failure & Visibility.

The revised historical completion and neutral-state rules are improvements. They correctly avoid inventing a running transition for a historical item.

However, the new requirement also states:

> A first event with an unknown status or no status SHALL carry no state and show a neutral mark.

And:

> An event without a tool identity SHALL be dropped as today.

These statements describe different behavior from the current Codex adapter.

| Native input | Existing Codex behavior |
|---|---|
| Unknown string status on a command or file change | Accepted as a native status; suitable for neutral normalization. |
| Missing or non-string command/file-change status | Throws `CodexProtocolException('invalid tool status')` at `runtime_driver.dart:2007-2008`. |
| Missing or non-string MCP status | Returns no item at `runtime_driver.dart:2139-2143`. |
| Missing, empty or oversized native item identity | `_identity` throws at `runtime_driver.dart:1900,2379-2387`. |

The historical path uses the same item mapping through `runtime_driver.dart:1199-1204`. The distinction applies to replay as well as live traffic.

A missing mandatory native field is not equivalent to an admitted event with an unknown optional presentation field. The revised design does not say whether it intends to relax Codex's existing native protocol validation. D2's compatibility promise makes that omission consequential.

T2 also omits direct initial transitions to `Declined` and `Incomplete`, although the normative mapping now permits those reported states without requiring a previous running event.

**Required resolution:** Separate native admission from normalized-state interpretation.

- Preserve existing native validation for malformed mandatory fields unless changing it is an explicit design decision.
- Apply neutral fallback to admitted events lacking usable state evidence.
- Distinguish invalid native identities from valid native identities whose composed display identity exceeds D3's bound.
- Add first-seen declined, incomplete and status-less update cases, plus malformed Codex core-item cases.

This does not require turn ownership or any M2-F5 mechanism.

#### M11. The oversized-identity notice has no bounded deduplication policy

**Location:** `design.md` D1, D3, State & Ownership and Resource Bounds; `specs/desktop-host-protocol/spec.md`, *A tool call with an oversized identity is omitted visibly*.

D3 now correctly applies the 4 KiB identity limit to the emitted composite identity. It correctly rejects truncation as a way to make identities fit.

The remaining issue is the requirement to send **one notice per omitted call**.

A Codex command can produce:

1. A start event.
2. Multiple cumulative output updates.
3. A completion event.

The output updates use the same composite key at `runtime_driver.dart:1870-1896`. A straightforward check at each projection would therefore emit repeated notices for one omitted call.

The design's new mapping functions are pure. The state-ownership table introduces no owner for remembering omitted identities, and the resource table provides no bound or retirement rule for such a collection.

Keeping every oversized identity until the session closes would introduce a new unbounded history of the very values the design rejects. Relying on receiving a start or completion is also insufficient for replay, first-seen updates and missing terminal frames.

This is separate from the arithmetic of C2, which is now correct.

**Required resolution:** Specify the notice's scope and bounded ownership. A coalesced omission notice per bounded activity scope would avoid indefinite identity retention. If exactly one notice per call is required, define the tracking cap, retirement behavior and overflow visibility.

Add a fixture with an oversized composite identity, several output updates and completion. Verify that notices do not multiply and subsequent valid tools remain visible.

#### M12. Sparse content replacement can leave stale diff summaries

**Location:** `design.md` D2 and D6; `specs/agent-sessions/spec.md`, *Sparse tool updates keep earlier normalized fields*; `specs/agent-transcript-display/spec.md`, *Diff counts come from the host*.

The sparse-update rule now has a specific replacement policy for `input` and `inputClipped`. It does not provide an equivalent policy for the newly introduced content-derived fields:

- `linesAdded`
- `linesRemoved`
- `diffFormat`

Consider these two admitted updates for one call:

| Update | Content | Normalized fields |
|---|---|---|
| First | A diff | `linesAdded: 8`, `linesRemoved: 2`, `diffFormat: texts` |
| Second | A replacement text-only result | No diff fields |

The current desktop merge replaces `content` but retains absent fields. It explicitly clears only content-loss metadata before the merge (`agent_transcript.dart:130-145`).

Under the revised general sparse rule, the item can therefore display the replacement text together with obsolete `+8 −2` counts. D6's preview rebuild does not itself clear normalized metadata.

The same issue arises when a new diff replaces an old one but the new counts are unavailable.

**Required resolution:** Treat diff metadata as belonging to its content snapshot. A status-only update should preserve it. A replacement content snapshot should replace or clear its associated diff metadata according to an explicit rule.

Add fixtures for diff-to-text replacement, status-only preservation and replacement by a diff of unknown completeness.

### Suggestions

#### S1. Most source citations now support their claims

The following table records the implementation citation audit. Paths are relative to the packages named in the design.

| Citation | Assessment |
|---|---|
| `agent_transcript.dart:6-7,77,125-153` | Supported. Entry and byte caps, normal-end comparison, merge and 32-status limit are present. |
| `agent_pane_view.dart:157-166,206-256,597,695,702-709,754-756` | Supported. Transcript placement, question separation, shared renderer and normal-end suppression are present. |
| `agent_transcript_list.dart:124-126,161-164,307-321` | Supported. The list owns focus, keyboard scrolling and internal padding. |
| Desktop `LogicalKeyboardKey.keyO` search | No explicit binding found. A4's real-shell widget test remains appropriate. |
| `normalizer.dart:36-59,75` | Supported. Raw input is absent, metadata is forwarded without the proposed clamps, and projection occurs within normalization. |
| `runtime_driver.dart:1614-1624,1663-1669,1741` | Supported. The listed notifications, terminal mapping and item dispatch exist. |
| `runtime_driver.dart:1870-1896,1980-2106,2167` | Supported. Cumulative command prefix, recognized item dispatch, file changes, command titles and MCP kind are present. |
| `runtime_driver.dart:2096,2722-2723` | Supported. The tool identity is composed from native values. |
| `omp_driver.dart:564-578,755-759,843-857` | Supported. Synthetic completion, normal completion, abort and native error handling are correctly distinguished. |
| `omp_children.dart:200-213`, `omp_driver.dart:808`, `agent_session.dart:245-250` | Supported. Child completion feeds native Stop settlement rather than a general transcript turn event. |
| `omp_tool_activity.dart:16,62-80,115-129,175-180,191-198` | Supported. Bounded argument conversion, native title and explicit incomplete update are present. |
| `agent_session.dart:405,523,591` | Partially supported. Line 523 covers ACP pre-normalization redaction; line 405 covers native mapped events. Neither establishes that ACP object keys are redacted. See C5. |
| `agent_session.dart:650-665,674-713` | Supported. Both the ordered event and turn-ended control notification use the result's stop reason. |
| `omp_driver.dart:504-518,811-840` | Supported for the named bypass and redaction mechanisms. Add `:268,422` to establish the history encoder's actual wiring. |
| `transcript_record.dart:25` | Supported. The record projection calls the agent event encoder directly. |
| `agent_events.dart:76-93,124-158,283-368` | Supported. Attribution validation, unknown-key retention, fixed-base accounting, content-prefix selection and fallback are present. |
| `messages.dart:84-99,420-426` | Supported. Capability constants and mutual intersection are present. |

The distinction between encoded and raw bytes deserves one additional citation: `agent_events.dart:376-410`, which establishes the per-item encoded bound relevant to M4.

The app-server status vocabulary remains dependent on the supplied schema evidence. The claim that Codex file changes always contain unified patch text should also have its own evidence reference; the cited adapter code establishes where `diff` is stored, not what syntax the runtime guarantees for every change kind.

#### S2. Reconcile residual wording about mixed peers and child results

D9 now correctly applies the root `end_turn` correction independently of the new capability.

Three passages still use broader earlier wording:

- The protocol delta says that without the capability each side sends and expects its previous events.
- Flow & State Gaps says mixed peers fall back to today's events and rendering.
- The proposal's Impact section still names `omp_children.dart` under changed OMP turn results, although D9 explicitly leaves those results unchanged.

Narrow the first two statements to tool-event compatibility and remove the obsolete child-result impact.

Add the missing **new desktop / old host** completion scenario. With an old OMP host still emitting `completed`, the new desktop should apply the ordinary non-`end_turn` fallback. It must not infer a runtime-specific exception.

These edits clarify an otherwise sound compatibility decision.

#### S3. Make the capability and redaction diagrams match the intended ordering

T1 and T4 have improved. T4 now retains native `status` and shows the correct input-entry shape.

T1 still labels the mapper-to-event edge as carrying already-clamped optional fields and shows all event delivery passing through `AgentSession` projection. D2 and D10 correctly describe a more complicated reality: ACP projects within normalization, and OMP child and history paths can project or encode independently.

Show the shared invariant across those routes:

1. Derive presentation fields from admitted native data.
2. Redact every resulting presentation string.
3. Apply final encoded bounds.
4. Encode and deliver under the negotiated capability.

Also repair the carried-constraint formatting. C5 has lost its kind and destination, which appear appended to C6. The Codex rejected-alternative annotation belongs to C5; the redaction invariant belongs to C6.

#### S4. Tighten preview memory and conversion-work accounting

D6's choice to retain a count and a small set of preview lines is preferable to a full line index.

The resource table should distinguish retained line count from retained bytes. Four lines can still contain nearly an entire content item, and twelve lines can contain most of an event. If preview strings are copied, the existing transcript byte accounting does not automatically include the copies.

Prefer bounded offsets into the retained content, or explicitly account for copied preview data within the transcript's memory policy.

Similarly, D8 should state that entry conversion stops once the retained input prefix is determined. A native object containing many small entries should not require constructing every converted entry before discarding the suffix. Direct lookup of the designated subject remains independent of that prefix.

Both properties can be tested using retained metadata and conversion work counts, without elapsed-time assertions.

#### S5. Retain the scope split and event-driven verification strategy

The owner's S6 split remains coherent.

The retained requirements do not need a shared ending field, inferred turn ownership or a working-line mechanism. Existing OMP `incomplete` activity is adapter evidence, not a desktop inference about a turn's unfinished calls.

The architecture decisions are otherwise sound:

- **ADR 0002:** The new optional tool fields and newly admitted dynamic calls fit a mutually negotiated additive capability.
- **ADR 0012:** Display metadata remains on the credited transcript channel. It does not grant permission, replace native Stop evidence or determine sequenced agent state.
- **ADRs 0016 and 0018:** Deriving a display category from a recognized native tool name and a subject from its designated argument is compatible with OMP's native authority and existing root-card requirement. It does not invent a native operation or outcome.
- **ADR 0017:** No proposed scenario inherently requires a wall-clock assertion. The M4 problem is an encoded-size contradiction, not a timing requirement.
- **ADR 0020:** Semantic theme roles for marks, diffs and the transcript edge keep appearance in the desktop.

A3's verification against OMP tool schemas should remain a prerequisite to mapping.

The installed testing skills support deterministic verification using fixture-controlled starts and completions, ordered event delivery, exact encoded byte measurements, explicit replay and eviction, widget pumps, focus and key events, and measured widget positions. The new tall-item anchoring scenario is particularly useful.

## Verdict

VERDICT: REVISE

Round 4 resolves the fixed-part arithmetic, the principal OMP compatibility conflict and most of the structured-input and diff-representation issues.

One security blocker remains: the ACP pre-normalization redactor does not redact keys that the new mapping converts into presentation text. The revised plan expressly promises that protection but does not provide it on that route.

The remaining moderate findings concern deterministic fixture feasibility, native validation, bounded omission reporting and content-derived metadata replacement. All can be addressed inside the approved scope. None requires restoring M2-F5 or revisiting the approved drawing.

## Required Changes

1. **C5:** Redact mapped ACP input names and nested serialized keys before final bounds. Add live and replay secret-leak fixtures.
2. **M4:** Make the newline-heavy fixture fit the encoded item limit and specify truncated and incomplete diff behavior.
3. **M10:** Separate native protocol admission from neutral display fallback and complete the initial-state cases.
4. **M11:** Define bounded ownership, deduplication and retirement for oversized-identity omission notices.
5. **M12:** Define replacement semantics for diff metadata when tool content changes.

CHANGES_APPLIED: n/a

## Rebuttals

| Round-3 finding | Round-4 disposition | Assessment of author's response |
|---|---|---|
| C2. Fixed-part budget | **Resolved** | Accepted by reviewer. The revised D3 accounts for encoded escaping, legacy status and kind, three attributions, aggregate locations and the emitted composite identity. The listed variable-size allowances total 57.25 KiB, leaving 6.75 KiB for the enumerated small fields, keys and markers. The new boundary scenarios cover the original arithmetic defect. Notice ownership is a separate issue under M11. |
| C5. Secret redaction | **Partially resolved** | The OMP allowlist extension, history coverage and post-redaction bounds address the original OMP exposure. The broader assertion that ACP pre-normalization redaction covers all newly displayed input strings is false for object keys. The security invariant remains unresolved. |
| M4. Preview bounds and diff representation | **Partially resolved** | Explicit format and count fields resolve the representation ambiguity. Replacement and new-file counting are substantially improved. The revised 30,000-line single-item fixture still exceeds the encoded limit, and truncated-diff behavior needs explicit coverage. |
| M8. OMP completion and mixed peers | **Resolved for the design decision** | Accepted by reviewer. D9 correctly separates root completion, synthetic admission, both wire consequences and unchanged child Stop settlement. D2 narrows the compatibility promise appropriately. Residual wording and the reverse mixed-peer fixture are listed in S2. |
| M9. Structured input conversion | **Resolved for the reported conversion contract** | Accepted by reviewer. Top-level objects, non-object values, bounded JSON-text prefixes, complete input loss, independent subject extraction and Codex argument sources are now specified. The separate security and conversion-work concerns are C5 and S4. |
| M10. Initial and historical states | **Partially resolved** | Historical completion and neutral initial state are correctly introduced. The response does not distinguish absent optional evidence from malformed mandatory Codex fields, and T2 still omits directly reported declined and incomplete initial states. |
| S1. Citation and diagram corrections | **Partially resolved** | The corrected T4 input and native status are supported. T1 still obscures projection bypasses and the ordering of redaction and final bounds. The ACP redaction citation supports less than D10 claims. |
| S2. Event-driven verification | **Resolved** | Accepted by reviewer. The tall-item scenario is present, and no elapsed-time correctness gate is necessary. |
| S3. Scope split and shared renderer | **Resolved** | Accepted by reviewer. The revised plan preserves the owner-approved split, shared rendering and separation of transcript data from control authority. |