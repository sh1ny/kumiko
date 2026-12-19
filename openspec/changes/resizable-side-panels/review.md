# Review

## Metadata

- **Round:** 3 (re-check)
- **Prior round:** APPROVE_WITH_CHANGES — four Moderate findings and two Suggestions.
- **Reviewer:** Cross-model CLI (OMP), fresh context.
- **Reviewed:** `resizable-side-panels` proposal, design, all three spec deltas, round 3 review and rebuttals; approved drawing; relevant architecture and ADR provisions; cited desktop, host and host-protocol sources; desktop widget and integration `project_frame_test.dart`. Tracking and regular-file status came from the supplied list at `1bf3639`. No external store reference was identified.

## Findings

### Critical (blocking)

None.

### Moderate

**M1. A manually collapsed floating sidebar can stay open after the window grows enough to expand it. — Partially fixed.**

D7 now closes the floating sidebar when `canExpand` becomes true, preserves the saved collapsed state, cancels any active edge drag and returns focus to the Projects rail button.

The new workbench-layout scenario “Window grows while a collapsed sidebar floats” correctly covers the 800 → 1920 px transition, with and without a drag. D4 also ensures that a late release cannot save the cancelled drag.

However, the parent requirement “A floating panel closes and hands focus back” still says:

> When the window grows, focus SHALL go to the centre's focused pane, or to the centre itself when it has no pane.

The new scenario requires focus on the Projects rail button instead. Both apply to the same transition. An implementation following D7 and the new scenario would violate the parent requirement.

Qualify the parent requirement: when the opener disappears, focus goes to the centre's focused pane or its fallback; when manually collapsed Projects becomes expandable but remains on its rail, focus returns to its rail button.

**M2. The local-store size-limit scenario requires a preference payload that ordinary saved folders cannot produce. — Fixed.**

The revised local-store scenario uses 64 saved folders, an exactly 384 KiB snapshot and both widths at the largest finite value. It retains the comparison against the same store without widths.

The separate protocol scenario “Widths beside a full hidden-panel list” exercises the exact 16 KiB decoder boundary with both maximum finite widths.

These fixtures now match the distinct constraints in `project_messages.dart:31-57`, `workspace_service.dart:942-944` and `workbench_store.dart:212-235`. The load comparison preserves the independent holdback rule at `workbench_store.dart:153-177`.

**M3. One source citation is outside the supplied tracked-file list, and the debounce citation does not establish its stated durations. — Fixed.**

The Host save paragraph now cites ADR 0021 decision 5 and `openspec/architecture.md:243`. Both establish the 384 KiB snapshot bound.

The Saver paragraph and held-arrow resource row now cite `layout_saver.dart:28-29`, which establishes the 500 ms debounce and 2 s maximum dirty age. The accompanying timer and dispatch citations support the remaining claims.

**M4. The owner’s new drag decision is missing from the decision summary and carried constraints. — Fixed.**

The decision summary now includes S6, identifies the owner as the decision-maker and records the rejected alternative of holding the opposite panel stationary.

C8 records both parts of the invariant and has exactly one destination: `specs/workbench-layout/spec.md → Requirement: Side panels resize from their inner edge`.

Proposal S6, D4, the summary, C8 and the 1100 px scenario agree. The edits preserve the owner's decision.

### Suggestions

**S1. Specify the precedence of drag cancellation and floating-panel dismissal. — Applied in D8 and the scenario; parent requirement needs qualification.**

D8 and “Escape during a drag on a floating edge” correctly specify that the first Escape cancels the drag without closing the float and the second Escape dismisses it. This matches `index.html:477-480`.

The parent requirement still states unconditionally that Escape closes a floating panel. Qualify that statement to apply when no drag is active, alongside the M1 correction.

**S2. Keep the promised reconciliation, identity and traversal tests in the task map. — Accepted as planned coverage; not independently verified.**

The author reports that `tasks.md` includes reconciliation, identity, traversal, fit-boundary and preview-toggle coverage. That file is absent from the supplied tracked-file list and was not opened.

The existing identity assertions remain available at `packages/desktop/test/project_frame_test.dart:729-761` and `packages/desktop/integration_test/project_frame_test.dart:283-306`. No additional design change is required for this suggestion.

### Settled decisions and prior dispositions

The edits preserve S1–S6: combined scope, the 600 px centre minimum, global widths, fit-based Sessions rail, explicit exclusions and the owner's opposite-panel drag rule. The round 2 findings accepted in round 3 remain accepted.

The outstanding discrepancy concerns the wording of the floating-panel requirement, not a reversal of any settled decision.

## Verdict

VERDICT: APPROVE_WITH_CHANGES

Three Required Changes are complete. M1's design and scenario are correct, but the parent requirement still prescribes a conflicting focus destination. The same requirement also needs to reflect the accepted Escape precedence.

## Required Changes

1. **D7 and workbench-layout — partially applied.** Retain the new `canExpand` close condition, saved collapse preference, drag cancellation and 800 → 1920 px scenario. Amend “A floating panel closes and hands focus back” so that:
   - When widening removes the opener, focus goes to the centre's focused pane or centre fallback.
   - When manually collapsed Projects becomes expandable and its rail remains, focus returns to the Projects rail button.
   - Escape dismisses a float only when no drag is active; during a drag it cancels only the drag.
2. **Local-store and desktop-host-protocol deltas — applied.** Separate the exact 16 KiB decoder-boundary scenario from the host transaction scenario. Use 64 generated saved-folder IDs for the latter. Keep both maximum finite widths, the valid 384 KiB snapshot and the no-additional-holdback assertion.
3. **Design citations — applied.** Replace the unavailable domain bounds citation with ADR 0021 decision 5 or `openspec/architecture.md:243`. Add `layout_saver.dart:28-29` wherever the debounce and dirty-age default durations are claimed.
4. **Decision summary and carried constraints — applied.** Add the existing user-chosen S6 decision to the summary. Add one carried constraint recording that a drag never narrows the other panel and may let it recover toward its saved width, with the single destination `specs/workbench-layout/spec.md → Requirement: Side panels resize from their inner edge`.

CHANGES_APPLIED: no

## Rebuttals

Re-check Required Change 1, applied by the author: the requirement "A floating panel closes and hands focus back" now closes a float on Escape only when no drag is active, says Escape during a drag cancels only the drag, closes a float when a collapsed sidebar could expand, returns focus to the rail button after a dismissal or that close, and sends focus to the centre's focused pane or the centre when the rail goes away. D7 names the no-drag condition and points at D8. Required Changes 2-4 were confirmed applied by the re-check.

