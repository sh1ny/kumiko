# Review

## Metadata

- **Round:** 3 (re-check)
- **Prior round:** APPROVE_WITH_CHANGES — first re-check confirmed Required Changes 2–4 and found Required Change 1 partially applied.
- **Reviewer:** Cross-model CLI (OMP), fresh context.
- **Reviewed:** `resizable-side-panels` proposal, design, all three spec deltas, round 3 review and rebuttals; approved drawing; relevant provisions of ADRs 0017, 0020, 0021 and 0022 and `openspec/architecture.md`; cited desktop, host and host-protocol sources; desktop widget and integration `project_frame_test.dart`. Tracking and regular-file status came from the supplied list at `5a3ef8c`. No external store reference was identified.

## Findings

### Critical (blocking)

None.

### Moderate

**M1. A manually collapsed floating sidebar can stay open after the window grows enough to expand it. — Fixed.**

D7 and the amended workbench-layout requirement “A floating panel closes and hands focus back” now distinguish the two widening transitions:

- When the rail disappears, focus goes to the centre's focused pane or the centre fallback.
- When manually collapsed Projects becomes expandable, the float closes, the saved collapsed state stays unchanged, and focus returns to the Projects rail button, which remains visible.

The scenario “Window grows while a collapsed sidebar floats” covers the 800 → 1920 px transition with and without an active drag. D4 cancels the removed edge's drag and ignores subsequent events carrying its drag ID. A late release therefore cannot save a width.

The parent requirement, D7 and the scenarios now agree. D8's drag cancellation and the centre fallback remain consistent with these transitions.

**M2. The local-store size-limit scenario requires a preference payload that ordinary saved folders cannot produce. — Fixed.**

The local-store scenario retains 64 saved folders, an exactly 384 KiB snapshot and both widths at the largest finite value. It compares surface holdback against the same store without widths.

The separate desktop-host-protocol scenario “Widths beside a full hidden-panel list” exercises the exact 16 KiB decoder boundary with both maximum finite widths.

These fixtures respect the distinct decoder and storage constraints in `project_messages.dart:31-57`, `workspace_service.dart:942-944` and `workbench_store.dart:212-235`. The load comparison preserves the independent holdback rule at `workbench_store.dart:153-177`.

**M3. One source citation is outside the supplied tracked-file list, and the debounce citation does not establish its stated durations. — Fixed.**

The Host save paragraph cites ADR 0021 decision 5 and `openspec/architecture.md:243`. Both establish the 384 KiB snapshot bound.

The Saver paragraph and held-arrow resource row cite `layout_saver.dart:28-29`, which establishes the 500 ms debounce and 2 s maximum dirty age. The accompanying timer, dispatch and unanswered-save citations support the remaining claims.

**M4. The owner’s new drag decision is missing from the decision summary and carried constraints. — Fixed.**

The decision summary retains S6, identifies the owner as the decision-maker and records the rejected alternative of holding the opposite panel stationary.

C8 records both parts of the invariant and has exactly one destination: `specs/workbench-layout/spec.md → Requirement: Side panels resize from their inner edge`.

Proposal S6, D4, the summary, C8 and the 1100 px scenario agree. The owner’s decision is preserved.

### Suggestions

**S1. Specify the precedence of drag cancellation and floating-panel dismissal. — Applied.**

The amended parent requirement explicitly limits Escape dismissal to when no drag is active. During a drag, Escape cancels only the drag.

D7 now states that condition and refers to D8. The scenario “Escape during a drag on a floating edge” requires the first Escape to restore the starting width while keeping the float open and the second to dismiss it and return focus to the rail button. This matches `index.html:477-480`.

**S2. Keep the promised reconciliation, identity and traversal tests in the task map. — Accepted as planned coverage; not independently verified.**

The prior disposition stands. `tasks.md` is absent from the supplied tracked-file list and was not opened.

The existing identity assertions remain available at `packages/desktop/test/project_frame_test.dart:729-761` and `packages/desktop/integration_test/project_frame_test.dart:283-306`. No additional design change is required for this suggestion.

### Settled decisions and prior dispositions

The revised artifacts preserve S1–S6:

- **S1:** Resizable edges, saved widths and small-window behaviour ship together.
- **S2:** The centre minimum remains 600 logical pixels, subject to the existing narrow-window fallback.
- **S3:** One saved width per side applies across folders.
- **S4:** The Sessions rail follows fit rather than a fixed 1440 px threshold.
- **S5:** Global shortcuts, native minimum window size, additional panel tabs, split changes and the transcript fix remain excluded.
- **S6:** A drag never narrows the other panel; a squeezed panel may recover toward its saved width.

The amendments introduce no new contradiction with the proposal, design, spec deltas or applicable ADR constraints. The round 2 findings accepted in round 3 remain accepted.

## Verdict

VERDICT: APPROVE_WITH_CHANGES

All four Required Changes have been applied and re-checked. The focus-destination and Escape-precedence discrepancies identified in the first re-check are resolved.

## Required Changes

1. **D7 and workbench-layout — applied.** Retain the `canExpand` close condition, saved collapse preference, drag cancellation and 800 → 1920 px scenario. Amend “A floating panel closes and hands focus back” so that:
   - When widening removes the opener, focus goes to the centre's focused pane or centre fallback.
   - When manually collapsed Projects becomes expandable and its rail remains, focus returns to the Projects rail button.
   - Escape dismisses a float only when no drag is active; during a drag it cancels only the drag.
2. **Local-store and desktop-host-protocol deltas — applied.** Separate the exact 16 KiB decoder-boundary scenario from the host transaction scenario. Use 64 generated saved-folder IDs for the latter. Keep both maximum finite widths, the valid 384 KiB snapshot and the no-additional-holdback assertion.
3. **Design citations — applied.** Replace the unavailable domain bounds citation with ADR 0021 decision 5 or `openspec/architecture.md:243`. Add `layout_saver.dart:28-29` wherever the debounce and dirty-age default durations are claimed.
4. **Decision summary and carried constraints — applied.** Add the existing user-chosen S6 decision to the summary. Add one carried constraint recording that a drag never narrows the other panel and may let it recover toward its saved width, with the single destination `specs/workbench-layout/spec.md → Requirement: Side panels resize from their inner edge`.

CHANGES_APPLIED: yes

## Rebuttals