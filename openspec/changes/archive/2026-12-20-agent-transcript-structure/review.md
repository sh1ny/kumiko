# Review

## Metadata

- **Change:** `agent-transcript-structure`
- **Round:** 13
- **Tier:** FULL
- **Prior round:** round 12: REVISE, criticals on Claude subjectInput inference, sparse-update replacement and capability reasons
- **Reviewer:** Fresh-context OMP reviewer
- **Scope:** The visual amendment in `1becd56`, `a0d9872` and `45908fa`
- **Reviewed:** Current proposal, design, display and protocol deltas, task map, recorded round 12 findings, HTML drawing, owner's screenshot, relevant main-spec requirements and desktop source.
- **Verification limits:** Static, read-only review. Git commit access was unavailable. The HTML was inspected as source, not rendered in a browser at the two requested resolutions.

## Findings

### Critical (blocking)

None.

The three round 12 blockers are resolved in the current design.

**C1 — Claude subject provenance: resolved.** D13 no longer infers provenance from value equality. Claude retains every input entry. OMP uses the verified argument mapping, and Codex identifies `command` for command execution. A Claude `old_string` equal to the edited path is no longer suppressed.

**C2 — Sparse-update replacement: resolved.** D2, D13 and the agent-sessions delta replace `input`, `inputClipped` and `subjectInput` together. An input replacement without provenance clears the previous provenance. Status-only updates retain it. The display requirement additionally protects duplicate retained names and unequal values.

**C3 — Capability reasons: resolved.** D14 no longer promises a reason the desktop cannot obtain. It uses admitted capabilities and the adapter version, matching the existing pane's data. Failed Continue remains on its existing error path.

The amended input filter is materially safer than the original proposal. Empty content, equal-valued unrelated arguments, multiline commands, duplicate retained names and clipped input with no remaining rows all have defined outcomes.

### Moderate

**M1. The drawing still does not implement the narrow-header layout it describes.**

`transcript-structure.html:70–81` gives the details container a zero flex basis and allows wrapping inside that container. The enclosing header does not wrap. Each status also has `white-space:nowrap`, defeating the preceding `overflow-wrap:anywhere` rule.

Consequently, a long title can retain its allocation while the details wrap in a narrow strip beside it. An individual status can overflow that strip. This is different from D14's title-first truncation followed by details using another line below the title.

The normative requirement is buildable. The reference drawing should demonstrate it correctly.

**M2. Selecting an open subject still conflicts with the drawing's toggle handler.**

The open subject permits text selection in CSS, but `draw()` at approximately line 399 installs an unconditional click handler on the entire header. That handler replaces the header's DOM and folds the item.

A selection gesture that produces a click can therefore destroy the selection. The new display scenario and task 8.3 correctly require the opposite behaviour.

This is a drawing discrepancy, not a remaining defect in D13's data contract.

**M3. The details popup has keyboard access, but dismissal and clipping remain imperfect in the drawing.**

The button has an accessible name, a description, focus styling and native keyboard activation. Escape is handled. These are substantial improvements.

However:

- The panel is still positioned inside the drawing's clipping containers rather than demonstrated as an overlay.
- The Escape suppression class is removed on mouseout even if the button retains keyboard focus. The focus CSS can consequently reopen a dismissed panel.
- The fixed 320 px panel width does not accommodate every narrow pane.

The drawing acknowledges the clipping limitation. D14's overlay requirement is sufficient for implementation, but the dismissal behaviour deserves a deterministic regression case.

**M4. The drawing's diff classification remains approximate.**

The revised `isHead()` recognises adjacent `--- ` and `+++ ` lines as file headers without tracking the remaining hunk counts. Such a pair can also occur inside a valid counted hunk.

The approved display requirement explicitly distinguishes these cases. `summary()` and `diffLine()` can still disagree with that requirement.

The visible examples are improved, but the drawing should not present this helper as the authoritative diff algorithm. The existing production requirement must remain unchanged.

**M5. Two input scenarios omit the preconditions that make suppression safe.**

In the display delta:

- *Read with only its path* does not state that the named entry equals the subject.
- *Long command* does not state that `subjectInput` is `command`, that the command entry is unique, or that its retained value equals the subject.

Read literally, the latter scenario also applies to Claude and older hosts, where the design intentionally retains the command entry.

The governing requirement is explicit enough to implement correctly. Tighten the scenarios so their acceptance tests cannot accidentally demand the unsafe behaviour rejected in round 12.

**M6. The test map still contains one stale assertion and a few uncovered interaction details.**

`tasks.md:87` still says *nothing above the composer*. The display requirement and task 8.3 correctly say *no capability line above the composer*. Questions, approvals and other existing controls must remain possible.

The amended tasks otherwise cover the important new cases. Remaining useful additions are:

- Valid replacement input accompanied by malformed `subjectInput`, ensuring earlier provenance cannot survive.
- Escape followed by pointer movement while the details button remains focused.
- Copying the selected multiline subject and verifying the copied text, not merely observing a selection.
- An existing failed Continue regression check when the capability line moves.

All can be tested using explicit event sequences, fake input, widget geometry, focus and semantics. None needs elapsed-time assertions or real hover delays.

### Suggestions

**S1. Keep the Lattice muted colour.**

The current `#A89F90` muted role has approximately 7:1 contrast on the base surface, 6.6:1 on the raised surface and 5.9:1 on the selected surface. It clears the normal-text 4.5:1 threshold on the relevant dark surfaces.

The redesign can establish hierarchy through spacing, font size and weight without making muted text darker.

**S2. Preserve the existing main specs without amendment.**

| Main spec | Assessment |
|---|---|
| `agent-tool-access` | Compatible. The status remains visible, and unavailable retains its full reason in the notice. |
| `agent-runtimes` | Compatible. Unsupported capabilities remain named independently with the version. Failed Continue must retain its existing specific error. |
| `omp-sessions` | Compatible. The chat still explains native policy through a discoverable, keyboard-accessible control. The requirement does not demand continuous display. |
| `codex-sessions` | Compatible with the existing reason-delivery path. The amendment must not remove or suppress the host's transcript notice. |
| `desktop-host-protocol` | Compatible. The visible root summary retains counts and uncertainty together, independently of transcript delivery. |

D14 correctly distinguishes a warning derived from delegated control state from an explanatory notice delivered through transcript events. It does not claim that an evicted or undelivered notice remains available.

**S3. Keep the approved interaction requirements authoritative over the drawing.**

The normative delta retains the approved preview rules, individual folding, keyboard toggling, chat-local Ctrl+O, incoming-item defaults, reading-position anchoring, bottom following, pane remount behaviour and clipping.

The HTML's global Ctrl+O handler operates on every illustrated block. Its fixed-window transcript also uses `overflow:hidden`. Those are demonstration shortcuts, not evidence that per-chat isolation, scrolling or anchoring works.

The drawing should identify these limitations explicitly.

**S4. Complete the visual evidence during implementation.**

The drawing now exposes all eight scene selectors for all three runtimes and constructs both requested window sizes. The tools-unavailable notice and header are grouped correctly within the window grid.

Source inspection cannot establish pixel-level agreement, popup visibility, actual font metrics or scrolled-edge clipping at either resolution. Task 8.7 appropriately retains screenshot evidence. Include a partial-capability case alongside the warning and scrolled-notice cases.

## Round 12 disposition

| Finding | Round 13 disposition |
|---|---|
| C1 — Claude provenance | Resolved |
| C2 — Sparse replacement | Resolved |
| C3 — Capability reasons | Resolved |
| M1 — Removed notice in top-edge scenario | Resolved |
| M2 — Overlapping delegated states | Resolved |
| M3 — Delegated reason availability | Resolved |
| M4 — Tools-unavailable window grid | Resolved in source |
| M5 — Narrow header and popup | Partially resolved; M1 and M3 above |
| M6 — Drawing discrepancies | Mostly resolved; M2 and M4 above |
| M7 — Test coverage | Mostly resolved; M6 above |
| S1 — Muted colour | Resolved |
| S2 — Wording conflicts | Mostly resolved; stale test-map wording remains |
| S3 — Main-spec interpretation | Resolved |
| S4 — Visual evidence | Planned; rendered verification remains outstanding |

## Required Changes

1. **`specs/agent-transcript-display/spec.md` — Read with only its path:** Replace the WHEN clause with “the user opens a Read whose only input entry is named by `subjectInput` and whose retained value equals the subject”.
2. **Same file — Long command:** Replace the WHEN clause with “the user opens a Run whose subject is a three-line command wider than the pane, with `subjectInput` `command` and exactly one `command` entry equal to that subject”.
3. **`tasks.md:87`:** Replace “nothing above the composer” with “no capability line above the composer”.
4. **`transcript-structure.html` — header CSS:** Allow the details group to occupy a full subsequent row when necessary. Remove the conflicting unconditional `white-space:nowrap` on status spans and preserve the state chip and details button.
5. **Same drawing — `draw()` and details dismissal:** Prevent a subject-selection gesture from triggering the header toggle. Keep Escape dismissal effective while focus remains on the details button, including after pointer movement.
6. **Same drawing — interaction and diff documentation:** Explicitly label the global toggle, fixed-window scrolling and simplified diff classification as illustrative. State that the display spec governs per-chat Ctrl+O, anchoring and counted-hunk colouring.

## Verdict

The revised design is ready to build after these bounded corrections. None requires another architectural decision, a new capability or a change to the approved transcript behaviour.

VERDICT: APPROVE_WITH_CHANGES
CHANGES_APPLIED: yes