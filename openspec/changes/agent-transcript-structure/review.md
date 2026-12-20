# Review

## Metadata

- **Change:** agent-transcript-structure
- **Round:** 11
- **Tier:** FULL
- **Prior round:** round 10: approved the round 9 fixes
- **Reviewer:** Fresh-context design review, Codex
- **Scope:** the visual amendment in `1becd56`
- **Reviewed:** Proposal S2, design D12–D14 and decision summary, transcript-display spec delta, task group 8 and test map, HTML drawing, owner screenshot, referenced main specs, desktop rendering and controller code, delegated-state protocol and host implementation.
- **Verification limits:** Read-only static review. The commit URI was rejected by the available reader, so I reviewed the working-tree artifacts. No browser was available to render the drawing at either requested resolution.

## Findings

### Critical (blocking)

**C1. Moving delegated counts behind the details button violates an existing requirement.**

`openspec/specs/desktop-host-protocol/spec.md:351` explicitly requires that "A root summary SHALL remain visible." D14 moves delegated counts into the details button, except for incomplete or unavailable states.

An Idle root with two active children and one waiting request would therefore look like an Idle root with no work. The current `AgentLink.delegatedLabel` also preserves the distinction that OMP may still be working.

Keep a compact visible delegated summary for active children, waiting requests and uncertain native work. If the intended design hides the zero-count summary too, explicitly amend the protocol's visibility requirement to permit that exception. A tooltip is not a visible summary.

**C2. D13 can remove the only readable copy of an argument.**

The comparison at `design.md:228–232` assumes that equality with the subject means the value is redundant. That is not generally true.

| Input | Subject | Information lost |
|---|---|---|
| OMP Write: `path: a`, `content: a` | `a` | The content being written |
| OMP Write: `path: a`, `content: ""` | `a` | The file is intentionally being emptied |
| Codex Run: `command: pwd`, `cwd: pwd` | `pwd` | The working directory |
| Claude or OMP command containing several lines | Full command | Everything hidden by the one-line header |

The HTML explicitly ellipsizes subjects at `transcript-structure.html:109`. The existing renderer already recognizes this problem for fallback titles in `agent_transcript_blocks.dart:235–248`. Removing the corresponding input without another readable representation makes opening the item less informative than today.

Redaction and independent clipping can also make distinct received fields equal.

Suppress only a known subject-bearing entry, not every matching value. Preserve meaningful empty arguments, unrelated equal values and a selectable full subject when the header cannot display it. Specify how the desktop identifies the subject-bearing entry without introducing per-runtime rendering branches. Preserve the existing clipped note.

**C3. The proposed delegated-reason notice has no reliable data source.**

The new scenario requires a notice containing the reason whenever delegated activity becomes incomplete.

`AgentDelegated` in `packages/host_protocol/lib/src/messages.dart:2447–2475` carries counts and flags, but no reason. `runtime_driver.dart:523–528` sends the reason separately as a transcript notice and suppresses subsequent notices. `AgentLink.delegatedLabel` constructs its text from the flags alone.

Consequently, a widget test that supplies an invented reason directly to a header model would not establish that the real application can display it. Transcript eviction and independent control-state delivery make this particularly important.

Define how the reason reaches the header and survives for the relevant state lifetime. If this requires a protocol addition, include its compatibility, bounds, ownership and tests in the amendment. Otherwise retain the existing reason presentation and specify exactly what the header can guarantee.

### Moderate

**M1. D14 conflates independent capabilities and omits failure cases from the normative requirements.**

The current renderer checks `load` and `resume` independently at `agent_pane_view.dart:398`. D14 prescribes *No load or resume in \<version\>* when either is unavailable. That misreports a session supporting just one.

`agent-runtimes/spec.md:230–250` also requires the reason for unavailability and distinguishes an unqualified version from an unadvertised capability. D14 mentions a failed resume, but the new action-needed requirement covers only tools and delegated activity.

Specify all four capability combinations, retain the applicable reason and version, and add a failed-resume scenario. Distinguish an unsupported capability from an attempted resume that failed.

**M2. The header contract contradicts its narrow-pane layout.**

The spec requires one row unconditionally. D14 permits a second line below 700 logical pixels. The drawing uses `max-width:700px`, which includes 700 itself, and allows wrapping above that breakpoint through `.ph`.

A long session title, adapter version, tools status and warning can exceed the available width even in a pane wider than 700. `.detail` uses `overflow:hidden` and `white-space:nowrap` in that case, putting the warning at risk.

Define the priority order: truncate the title first, preserve the state and details button, and allow mandatory status information to wrap rather than disappear. Test widths immediately below, at and above the threshold, plus a long-title warning case.

**M3. The drawing contradicts several approved transcript behaviours.**

The approved folding, anchoring, Ctrl+O and clipping requirements remain in the spec. The drawing does not consistently illustrate them.

| Section | Discrepancy |
|---|---|
| Normal turn | The caption says all three opened items have no input. Codex retains `cwd`. |
| Long tool result | Claude and Codex open examples retain only 12 of 46 lines. The Codex example additionally claims host truncation while retaining the original count. |
| Failed tool | Declined Claude and Codex edits display diff output, contrary to the declined-call scenario. |
| Thinking | Completed folded thinking lacks its first-line preview. Streaming thinking shows the latest line instead of the specified first line. |
| Multi-tool turn | The Codex example uses `2 files` instead of the first path and counts `---` file headers as removed lines. |
| Running tool | The drawing introduces elapsed times and runtime-specific waiting copy without corresponding amended requirements. |
| Window and header | No example demonstrates an active delegated root, partial capability support, tools unavailable or a failed resume. |

The drawing's Ctrl+O handler also keeps `_pinned` examples open, even when the page says everything is folded. Its global toggle does not account for individual item changes.

Correct the examples or clearly label deliberate illustration-only exceptions. The drawing is now normative for the visual treatment, so conflicting behaviour is particularly likely to reach implementation.

**M4. The details interaction is not fully accessible or consistently implemented in the drawing.**

The native HTML button and `:focus-visible` rule provide a keyboard entry point. However:

- The tooltip has no explicit accessible description association.
- There is no Escape dismissal.
- The click handler is installed only once. Switching looks or rebuilding the window replaces the buttons without reinstalling it.
- A fixed 320 px tooltip inside an overflow-clipped pane can lose content.
- Replacing a tool header through `innerHTML` loses its keyboard focus, undermining consecutive Enter/Space toggles.

D14 promises hover, focus and click, while the spec scenario omits click. Specify keyboard activation, dismissal, accessible naming and description, focus retention and popup positioning. Test keyboard-only access to the full OMP policy text.

**M5. Group 8 does not identify the actual tool renderer or cover the new failure paths.**

Task 8.2 names `agent_pane_view.dart` and `agent_transcript_list.dart`, but the open-input renderer is `agent_transcript_blocks.dart:224–268`. That file also preserves the native tool title, locations and clipping information.

Add it explicitly. Extend the test map to cover C1–C3, partial capabilities, tools unavailable, failed resume, narrow headers, keyboard activation and meaningful empty inputs.

The existing planned cases are otherwise suitable for deterministic widget tests under ADR 0017. Use widget geometry, resolved styles, semantics, focus state and explicit controller updates. No elapsed-time assertions or real hover delays are necessary.

**M6. D12's typography contract is more specific than the testable spec.**

D12 specifies a 68-character prose measure, responsive message width, typography, spacing and minimum tool-row height. The spec checks only the overall column and two styles.

The drawing uses `68ch`, which is a font-relative width, not a guarantee of 68 proportional-font characters. It also uses `20px 18px 24px` transcript padding rather than D12's stated 20 px around the transcript.

Define the prose measure as a logical or font-relative width and reconcile the padding. Add geometry assertions for the user message, tool row and block spacing. Avoid tests that assume a particular number of rendered proportional-font characters.

### Suggestions

**S1. Preserve the existing muted colour.**

The drawing's Lattice muted role `#A89F90` has approximately 7.1:1 contrast on the base surface, 6.7:1 on raised and 5.9:1 on selected. The normal muted text therefore clears the 4.5:1 threshold on those surfaces. The main readability improvement should come from the proposed size, spacing and hierarchy.

Check the focus indicator separately. Muted text contrast does not establish that the focus treatment or subtle dividing edge is distinguishable.

**S2. Clarify which existing main specs actually need amendment.**

- **`agent-tool-access`:** No amendment is necessary if the visible shortened statuses remain unambiguous and unavailable retains its adapter, version and recorded failure.
- **`agent-runtimes`:** No amendment is necessary if capabilities remain independently accurate and their required reasons remain accessible.
- **`omp-sessions`:** The existing wording requires the chat to explain the policy, not expressly to display it continuously. An accessible, discoverable details control can satisfy that reading. Record the owner's acceptance as D14 requests.
- **`codex-sessions`:** The visible incomplete warning and reason are compatible, provided C3 is resolved.
- **`desktop-host-protocol`:** The visible root-summary requirement must be preserved or expressly amended.

**S3. Keep the approved interaction regressions in the acceptance walk.**

The amendment retains the existing normative rules for per-item folding, preview selection, Ctrl+O scope, anchoring, pane remounts, verbs, subjects and top-edge clipping. Preserve the existing tests while changing the layout.

Task 8.6's instruction that "nothing sits above the composer" should say "no capability line sits above the composer." Questions, approvals and other legitimate controls must remain available.

**S4. Reconcile stale proposal text and strengthen visual evidence.**

`proposal.md:68` still says the change does not touch the pane header lines. Remove that obsolete statement.

Both real-size HTML window examples are hard-coded to OMP. The three-agent galleries do not demonstrate every section at both requested window sizes. Add a runtime and scene selector to the window examples, or supply equivalent captures. Include a scrolled transcript with a notice appearing and disappearing.

The owner screenshot supports the stated motivation for the redesign. The static drawing supports the proposed reading-column direction, but I cannot certify pixel-level behaviour at either resolution without rendered evidence.

## Verdict

The visual direction is sound. The amendment is not ready to implement as written because it can hide tool arguments, removes a required visible delegated summary and promises a reason notice without defining a reliable source for that reason. These require design decisions rather than editorial corrections.

VERDICT: REVISE
CHANGES_APPLIED: n/a