# Review

## Metadata

- **Change:** `agent-transcript-structure`
- **Round:** 12
- **Tier:** FULL
- **Prior round:** round 11: REVISE, three criticals on the delegated summary, the input filter and the delegated reason
- **Scope:** the visual amendment in `1becd56` and `a0d9872`
- **Reviewer:** Fresh-context OMP reviewer
- **Reviewed:** Amended proposal, design, display, agent-sessions and protocol deltas, group 8 and its test map, round 11 review, HTML drawing, owner's screenshot, relevant main-spec requirements, desktop renderer and controller, theme definitions, host mappings, adapter qualification and protocol models.
- **Method:** Read-only static review. The drawing was inspected as HTML, CSS and JavaScript, not rendered in a browser. Pixel-level behaviour at the two requested resolutions remains unverified.

## Findings

### Critical (blocking)

**C1. D13 still hides meaningful Claude arguments by inferring provenance from equality.**

The new `subjectInput` field solves the original problem for OMP and Codex commands. Their mappings know which argument supplied the subject. Claude's mapping does not.

D13 and `specs/agent-sessions/spec.md:103` instead nominate the sole top-level string whose value equals the subject. Consider an ACP edit:

```json
{
  "locations": [{"path": "lib/a.dart"}],
  "rawInput": {
    "old_string": "lib/a.dart",
    "new_string": "lib/b.dart"
  }
}
```

The subject comes from the location. The proposed mapping emits `subjectInput: "old_string"`. The desktop consequently hides the text being replaced, even though the path in the header says nothing about which text the edit replaces.

The same problem occurs with `content`, `description` or an unrelated argument on a custom tool. Requiring exactly one match does not establish that the matching argument supplied the subject.

There is also a bounded-work conflict. The conversion requirement permits inspecting at most 256 top-level entries. Establishing that exactly one string matches across a larger object requires inspecting entries beyond that bound, or declining to make the inference when inspection is incomplete.

**Required resolution:** For Claude, nominate only an argument whose semantic role is established by the mapping, not an arbitrary matching value. Otherwise omit `subjectInput` and retain the input. Cover a matching `old_string`, matching `content`, an unrelated matching argument and input beyond the inspection bound. Keep the desktop runtime-independent.

**C2. The new field has no replacement or invalidation rule for sparse updates.**

`specs/agent-sessions/spec.md:137` requires receivers to retain omitted normalized fields. It makes exceptions for the input/clipping pair and the content/diff fields, but not `subjectInput`. D2 repeats that contract.

This produces a concrete failure:

1. A Claude call names `file_path` as `subjectInput`.
2. A later update replaces its input with two entries whose values equal the subject. Under D13, the host correctly omits `subjectInput`.
3. The desktop retains the earlier `subjectInput` and suppresses `file_path`, contrary to the new mapping's explicit decision not to identify an entry.

The current merge implementation in `agent_transcript.dart:533–543` removes the old clipping flag and merges the remaining fields. Adding an accessor and renderer filter does not fix that behaviour.

A subject-only replacement creates the same ownership question in the other direction.

The amendment must also define what happens when redacted input names collide. `subjectInput` identifies a name, not a unique list position. The field itself is a mapped presentation string and needs the same redaction and encoded-size treatment as input names.

**Required resolution:** Define `subjectInput` as provenance associated with a particular subject and input snapshot. Invalidate the previous association when either source is replaced without a valid replacement association. Preserve it for unrelated status-only updates. Require a unique retained matching entry after redaction and bounds; otherwise suppress nothing. Update D2, D10, D13, the protocol and merge requirements, and group 8 accordingly.

**C3. D14 promises capability reasons the desktop cannot obtain.**

The revised header correctly separates load from resume. Its details panel now promises the reason for each unavailable capability, including the distinction between an unqualified adapter version and a capability the adapter did not advertise.

The available data does not support that promise:

- `packages/host/lib/src/agent/qualification.dart:17–61` evaluates qualification and advertisement on the host. Its single `unavailableReason` is null when either capability is available.
- `packages/host_protocol/lib/src/messages.dart:2050–2059` gives `AgentAdapter` a name and version. The session results at lines 2124–2125 and 2208–2209 supply the adapter and the admitted capability list, not per-capability rejection reasons.
- `agent_controller.dart:1363–1364,1528–1529` stores those results.

The desktop can tell that resume is absent. It cannot reliably tell why. In particular, a host qualifying only one capability and a host whose adapter advertised only one can produce the same desktop-visible result.

Group 8.5 assigns this work to the desktop alone. A widget test that invents the missing reasons would not demonstrate feasibility.

The existing `agent-runtimes` requirement at lines 230–250 also distinguishes a failed resume attempt from capabilities displayed during a live session. The amendment still lacks the failed-resume scenario requested in round 11.

**Required resolution:** Define the authoritative host source and compatible transport for each unavailable capability's reason, including partial capability support and older peers. Specify truthful fallback wording when the reason is not supplied. Preserve the existing failed-Continue error path and test it separately from an unsupported capability. Do not duplicate the host qualification registry in the desktop.

### Moderate

**M1. The top-edge scenario still refers to a notice that D14 removed.**

`specs/agent-transcript-display/spec.md:300–302` says:

> WHEN the delegated activity notice appears or disappears under the header while the transcript is scrolled

D14 now keeps the delegated reason in the transcript. The only new notice under the header is the tools-unavailable notice. The test map at `tasks.md:73` already describes the latter.

Replace *delegated activity notice* with *Kumiko tools unavailable notice* and cover both its appearance and disappearance. Also exercise a header height change caused by status wrapping without any notice.

**M2. The delegated summary needs explicit precedence for overlapping states.**

The new header restores the always-visible root summary, which resolves the central issue from round 11. The remaining problem is how it composes counts and warnings.

The desktop's current `AgentLink.delegatedLabel` at `agent_controller.dart:310–324` independently preserves counts, incomplete/native-work uncertainty and unavailable child visibility. The drawing's `delegText` at HTML lines 448–450 instead:

- returns immediately for incomplete activity, losing known counts;
- returns *No subagents* for zero counts before considering `maybe`;
- does not represent `childVisibilityUnavailable`.

Consequently, an OMP root with zero known active children and native work still outstanding can appear idle without the required uncertainty message. An incomplete root with known active children can lose its visible counts.

The details panel similarly substitutes a reference to a chat notice for all counts when activity is incomplete.

Define the summary composition explicitly: retain known counts, append applicable warnings independently, and use *No subagents* only when the available facts justify it. Include a distinction between absent delegated state and a confirmed zero count. Test incomplete-with-active-children, native-work-only and unavailable visibility.

**M3. The delegated-reason source is corrected, but the drawing overstates its availability.**

D14 correctly abandons a second reason notice under the header. The host already emits a bounded transcript notice for permanent attribution failures.

However, `runtime_driver.dart:507,523–544` shows that `incomplete` is also true while `_unknownNative` contains pending attribution. That condition can arise before `_incomplete(reason)` emits any notice. The notice can also be evicted independently of the current control state.

The HTML tooltip at line 461 states that the reason is in the chat notice whenever `d.incomplete` is true. That is not guaranteed.

Keep the visible warning based on control state. Show the transcript reason when received, without promising that a notice exists or remains retained. Make the scenario conditional on receipt of the notice and test incomplete state arriving first.

This requires no new delegated-reason protocol field.

**M4. The drawing still has a broken window layout for the tools-unavailable example.**

The window's `.chat` grid at HTML line 209 defines four rows:

```css
grid-template-rows:auto auto 1fr auto
```

The template at line 518 always inserts an empty `<span>` between `header(...)` and the transcript. `header(...)` also emits an `.alert` sibling whenever tools are unavailable.

In Redrawn mode, the Claude warning example therefore has five participating children:

1. Header
2. Alert
3. Empty span
4. Transcript
5. Composer

The empty span receives the flexible row. The transcript receives an automatic row and the composer falls into an implicit row. This is precisely the warning case that needs to demonstrate a stable, clipped transcript above the composer.

Give the header and optional alert a single grid slot, remove the unconditional spacer and explicitly allocate the remaining height to a shrinkable transcript viewport.

The example also uses `.win .chat .tr{overflow:hidden}`, with no interactive scroll or simulated scroll offset. It cannot demonstrate the amended clipping scenario or notice transition at either requested resolution.

**M5. Narrow headers and the details popup remain insufficiently demonstrated.**

D14's layout priority is now coherent. The CSS does not implement that priority reliably:

- `.ph .title` retains a minimum width of `4em`.
- `.ph .detail` gets the remaining width but remains beside the title.
- `.ph .detail>span` forbids wrapping inside individual statuses.

A long adapter name, version or compound delegated warning can therefore exceed the available details width. Wrapping flex items is not equivalent to moving the details beneath the title or allowing an oversized item to wrap.

The tooltip remains a fixed-width, absolutely positioned 320 px descendant of the button. The gallery pane no longer clips it, but `.winwrap` still does. D14 specifically promises an overlay that remains readable independently of the pane.

Keyboard interaction has improved: the button has an accessible name, `aria-describedby`, focus disclosure and delegated Escape and click handlers. One issue remains: Escape adds `.shut` to a hovered button, but only `focusout` clears it. A pointer-only dismissal can leave subsequent hover disclosure disabled until the button receives focus or is clicked.

Demonstrate narrow wrapping and popup placement with a constrained pane, a long version and simultaneous warnings. Verify focus-only disclosure before Enter, activation, dismissal, re-entry and accessible description separately.

**M6. Several drawing examples still contradict the approved behaviour or cannot be produced by the mappings.**

The round 11 corrections to the long-result examples, declined output, first-line thinking preview, Codex file count and global toggle logic are visible in the source. Remaining discrepancies include:

| Section | Remaining discrepancy |
|---|---|
| Normal turn | `draw()` adds a *Show N more lines* button for every folded Read with retained output. The long-Read scenario explicitly requires only its header. |
| Multi-tool | The OMP Edit illustrates a coloured diff, but the OMP mapping supplies text output, not the demonstrated diff structure. The unknown `todo_write` call also invents a `3 items` subject. |
| Running | The drawing's generic preview function tests failure before category, but not running. A running Read or Edit would not follow the required running-first preview rule. |
| Diff treatment | `summary()` and `diffLine()` exclude every line beginning `+++` or `---`, including changed lines inside a counted hunk. The approved requirements explicitly distinguish these cases. |
| Failed and endings | The drawing introduces a `stopped` tool state, while the normalized state vocabulary has `incomplete` and the turn uses a separate cancellation reason. |
| Real-size windows | The scene selector offers header, long, multi and failed only. Normal, running, thinking and endings cannot be inspected in either real-size window. |

The drawing can remain illustrative rather than becoming a second implementation. Where it simplifies behaviour, label the simplification explicitly and ensure the visible examples do not teach a conflicting rule.

**M7. The test map still misses the interactions most likely to regress.**

Group 8 now names `agent_transcript_blocks.dart`, includes host and protocol work and retains the existing preview, folding, anchoring and clipping regressions. Those are meaningful improvements.

Add explicit coverage for:

- The false-positive Claude match and bounded inspection in C1.
- Replacement, omission, malformed provenance and redacted-name collisions in C2.
- A negotiated and an older peer receiving events containing the new field.
- Per-capability reason delivery, missing reasons and a failed Continue in C3.
- Overlapping delegated states and control-state-before-notice ordering.
- Showing and removing the tools warning while scrolled.
- Selecting and copying an open multiline subject without folding its header.

The last case matters because D13 puts selectable text inside an actionable header. The drawing currently redraws and toggles the entire header on click. Selection must not inadvertently collapse the item or lose the selected text.

These cases are suitable for deterministic widget and protocol tests under ADR 0017. Use explicit event sequences, fake input, widget geometry, semantics and focus state. No elapsed-time assertions or real delays are necessary.

### Suggestions

**S1. Keep the Lattice muted role.**

The actual theme still defines muted text as `#A89F90`. Its contrast is approximately 7.1:1 on the base surface, 6.7:1 on raised and 5.9:1 on selected. The proposed muted roles clear the 4.5:1 normal-text threshold on those surfaces.

The accent focus outline is a sensible direction. Verify its visibility independently from text contrast, particularly against the surrounding warning and raised surfaces.

**S2. Reconcile the remaining wording conflicts.**

- D7 still says the header lines keep their content and that project-frame owns them. D14 and S2 now supersede that decision.
- `specs/agent-sessions/spec.md:50` still describes an open command whose header cuts it off. D13 requires the open header to show the full command.
- The display spec's *Tool calls show one line* should distinguish a folded single-line header from an open, wrapping header.
- The quiet-session test-map row still says *nothing above the composer*. Use *no capability line above the composer*, consistent with task 8.8.
- Task 8.8 should not require a missing `path` row for every runtime regardless of provenance. The amended fallback intentionally preserves entries when the host cannot safely identify one.

**S3. Record the main-spec interpretation explicitly.**

| Main spec | Assessment |
|---|---|
| `agent-tool-access` | No amendment needed if the shortened status remains unambiguous and unavailable retains its full adapter, version and recorded failure. |
| `agent-runtimes` | The existing requirement can stand. The implementation contract must provide the reasons and preserve failure reporting, as C3 explains. |
| `omp-sessions` | A discoverable, keyboard-accessible details panel can satisfy *the chat explains*. The requirement does not explicitly demand continuous display. Record the owner's acceptance of that interpretation. |
| `codex-sessions` | A persistent incomplete warning and the actual transcript reason are compatible. Do not invent a reason or promise a retained notice. |
| `desktop-host-protocol` | The visible root summary is restored. Keep known counts and uncertainty together and define the new field's replacement and compatibility rules. |

**S4. Keep visual evidence distinct from behavioural verification.**

The owner's screenshot supports the redesign. The 760 px reading column, 640 px prose limit, differentiated text roles, increased spacing and grouped tool surfaces address the reported density directly.

Task 8.7 should include the new warning and partial-capability cases at both requested sizes, plus a scrolled transcript before and after the notice changes. The screenshot evidence should complement, not replace, the geometry and keyboard tests.

## Rebuttals

### Round 11 disposition

| Finding | Status | Round 12 assessment |
|---|---|---|
| C1 — Visible delegated summary | Resolved in principle | D14 restores the always-visible summary. Overlapping states still need M2. |
| C2 — Input filter loses information | Partially resolved | OMP and Codex provenance are substantially improved. Claude equality inference and sparse replacement remain blocking. |
| C3 — Delegated reason source | Resolved in principle | The reason is no longer promised by the header model. M3 corrects the remaining assumption about notice availability. |
| M1 — Independent capabilities and failures | Partially resolved | Independent short labels are specified. The reasons and failed-resume path remain unresolved. |
| M2 — Narrow header | Resolved in the written design | The drawing still needs the layout corrections in M5. |
| M3 — Drawing discrepancies | Partially resolved | Several examples are corrected; M4 and M6 identify the remaining conflicts. |
| M4 — Accessible details | Partially resolved | Naming, description, Escape and rebuilt-button handling improved. Popup bounds and interaction edge cases remain. |
| M5 — Renderer and test coverage | Partially resolved | Correct renderer and broader test scope; missing failure and replacement cases remain. |
| M6 — Typography contract | Resolved | Logical prose width, spacing, minimum row height and user-message geometry are specified and mapped to tests. |
| S1 — Muted colour | Resolved | Existing accessible muted role retained. |
| S2 — Main-spec interpretation | Mostly resolved | D14 records the interpretation. Capability reason transport remains outstanding. |
| S3 — Interaction regressions | Mostly resolved | Earlier regression tests and the acceptance walk remain. One test-map description is stale. |
| S4 — Proposal and visual evidence | Partially resolved | S2 is amended and runtime selectors exist. Full scene coverage and scrolled warning evidence are still missing. |

## Verdict

The revised visual direction preserves the approved folding, preview, Ctrl+O, anchoring and clipping requirements in the normative display spec. The amendment is not ready to implement as written. Claude's inferred provenance can still hide meaningful input, sparse updates can retain invalid provenance, and the proposed capability reasons lack an authoritative desktop data source.

This is the second consecutive REVISE round. Escalate the outstanding design decisions to the owner under the Specwright review workflow.

VERDICT: REVISE
CHANGES_APPLIED: n/a