# Review

## Metadata

- **Round:** 3
- **Prior round:** REVISE — two Critical and six Moderate findings. The owner settled C2 on 2026-12-19, choosing option A.
- **Reviewer:** Cross-model CLI (OMP), fresh context.
- **Reviewed:** `resizable-side-panels` proposal, design, all three spec deltas, round 2 review and rebuttals; approved drawing; architecture, roadmap and supplied repository instructions; ADRs 0017, 0020, 0021 and 0022; cited desktop, host and host-protocol sources; desktop widget and integration `project_frame_test.dart`. Tracking and regular-file status came from the supplied list at `8e28e49`. The domain citation is absent from that list and was not opened. No external store reference was identified.

## Findings

### Critical (blocking)

None.

### Moderate

**M1. A manually collapsed floating sidebar can stay open after the window grows enough to expand it.**

D7 closes a floating panel when its side leaves rail presentation. That works for an automatically collapsed sidebar, but not for a manually collapsed one.

Start with Projects manually collapsed at 800 px. Open it floating, then widen the window to 1920 px without dismissing it. D1 now returns `canExpand: true`, but Projects still has rail presentation because its saved collapsed state is true. D7 therefore leaves the float open. The workbench-layout requirement “A floating panel closes and hands focus back” requires it to close when the window grows until it fits.

The new “Open a collapsed sidebar that cannot expand” scenario dismisses the float before widening, so it misses this transition.

Close a floating Projects panel when `canExpand` becomes true, without changing its saved collapsed state. Specify the focus destination and cover the transition with the float still open. If its edge is being dragged, the same transition must invalidate that drag.

**M2. The local-store size-limit scenario requires a preference payload that ordinary saved folders cannot produce.**

The revised local-store scenario combines an exactly 384 KiB snapshot, a full 16 KiB hidden-panel list and both widths at the largest finite value.

`packages/host_protocol/lib/src/project_messages.dart:31-44` limits the list to 64 distinct IDs. `packages/host/lib/src/workspace_service.dart:942-944` generates each ID as 32 hexadecimal characters. The largest JSON list of those IDs is therefore 2,241 bytes, including quotes, separators and brackets. `packages/host/lib/src/workbench_store.dart:212-235` additionally requires every ID to match a saved workspace at commit.

The protocol allowance is real, but reaching it in a host test requires synthetic workspace IDs rather than a workbench created through the supported folder-opening path. The current scenario does not distinguish the two boundaries.

Exercise the exact 16 KiB allowance in the protocol decoder test, with both large widths present. Exercise the host transaction with 64 actual saved workspace IDs, the full valid snapshot and both large widths. Retain the comparison against the same store without widths. This proves both budget independence and persistence without making the host fixture depend on an undocumented workspace-ID format.

**M3. One source citation is outside the supplied tracked-file list, and the debounce citation does not establish its stated durations.**

The design's Host save paragraph cites `packages/domain/lib/src/layout/bounds.dart:37-39`. That path is absent from the supplied tracked-file list. Under the review's claims rule it cannot be opened, although the 384 KiB claim is independently supported by ADR 0021 decision 5 and `openspec/architecture.md:243`.

The Saver paragraph and held-arrow resource row cite `layout_saver.dart:93-100` for the 500 ms quiet timer and 2 s dirty-age timer. Those lines establish that the timers are started, but their actual default durations are at `packages/desktop/lib/src/layout_saver.dart:28-29`.

Replace the unavailable citation with the tracked ADR or architecture reference and add the timer-default citation. Neither correction changes the design.

**M4. The owner’s new drag decision is missing from the decision summary and carried constraints.**

Proposal S6, design D4 and the workbench-layout delta consistently record the owner's decision: an active drag must never narrow the other panel, but a compressed panel may recover toward its saved width. The new 1100 px example correctly demonstrates that behaviour.

The design's decision summary, however, lists S1 through S5 and then D1 through D8, omitting S6. The carried constraints cover transient drag writes but not the independently important geometry invariant or the rejected alternative of freezing the opposite panel.

This matters because a later implementation could satisfy the existing persistence constraint while restoring the stationary-opposite-edge interpretation rejected by the owner.

Add S6 to the summary and give the drag invariant one carried-constraint destination: the workbench-layout requirement “Side panels resize from their inner edge.” Preserve the owner's existing decision unchanged.

### Suggestions

**S1. Specify the precedence of drag cancellation and floating-panel dismissal.**

D8 says Escape cancels a drag, while D7 says Escape dismisses a float. The drawing at `design/resizable-side-panels/index.html:477-480` handles the active drag first and returns. Preserve that distinction explicitly: the first Escape cancels the floating-edge drag without closing the panel; a subsequent Escape closes it and restores rail focus.

**S2. Keep the promised reconciliation, identity and traversal tests in the task map.**

The round 2 rebuttals accept these tests, but no `tasks.md` is present in the supplied tracked-file list. The existing widget and integration tests provide useful identity assertions at `packages/desktop/test/project_frame_test.dart:729-761` and `packages/desktop/integration_test/project_frame_test.dart:283-306`. Move their breakpoint coverage to the new fit boundary without losing the surface, terminal and session checks.

The preview-toggle test should also verify that hiding inline Sessions releases space to Projects, not merely that the Sessions widget disappears.

### Round 2 rebuttal dispositions

| Finding | Disposition | Evidence |
|---|---|---|
| C1 — floating edge maximum | Accepted by reviewer | D1 now distinguishes inline and floating maxima and applies the floating minimum floor. The 1024, 800 and 400 px examples agree with the drawing's geometry. |
| C2 — opposite panel during a drag | Accepted by reviewer; settled by owner | Proposal S6, D4 and the workbench-layout requirement agree. The 1100 px example produces Projects 220, Sessions 280 and centre 600 without changing the saved Sessions width. Round 3 M4 concerns recording that decision, not reopening it. |
| M1 — replacement edge during drag | Accepted by reviewer | D4 records the originating presentation and invalidates the drag on replacement. The 1024 → 1040 scenario checks the late release. |
| M2 — empty-folder and preview focus | Accepted by reviewer | D7 supplies a mounted centre fallback. `workbench_controller.dart:754-783` supports the distinction between input panes and other views; `workbench_page.dart:579-587,634-637` provides the preview dismissal and empty-state paths. |
| M3 — wire bound | Accepted by reviewer | The canonical two-number object fits under 80 bytes, and the revised design and protocol delta preserve the independent 16 KiB allowance. Round 3 M2 concerns the host fixture, not the accounting rule. |
| M4 — preview toggle ownership | Accepted by reviewer | D4 and the ownership table move the toggle to the page and preserve invalidation on a changed folder or preview. |
| M5 — load-answer holdback | Accepted by reviewer | Both size-limit scenarios now compare against the same store without widths, preserving the independent load-answer check at `workbench_store.dart:153-177`. |
| M6 — manually collapsed sidebar that cannot expand | Accepted by reviewer for the reported opening case | D1's `canExpand` and D7 correctly float a manually collapsed sidebar at 800 px without altering its saved state. Round 3 M1 covers the subsequent widening transition. |
| S1 — preference reconciliation | Accepted by reviewer as planned coverage | The rebuttal includes changed and unchanged sides and a local reset. Task contents were not independently available. |
| S2 — identity and traversal | Accepted by reviewer as planned coverage | The rebuttal commits to real Tab traversal and identity checks. Task contents were not independently available. |

## Verdict

VERDICT: APPROVE_WITH_CHANGES

The revised design resolves both blocking findings from round 2. The remaining issues have specific corrections that preserve the owner's decisions, the storage format and the proposed component boundaries.

## Required Changes

1. **D7 and workbench-layout:** Close floating Projects when a manually collapsed sidebar becomes expandable, even though its presentation remains a rail. Preserve the saved collapse preference, define focus after the close, and add an automated 800 → 1920 px scenario with the float still open, including cancellation of an active floating-edge drag.
2. **Local-store and desktop-host-protocol deltas:** Separate the exact 16 KiB decoder-boundary scenario from the host transaction scenario. Use 64 generated saved-folder IDs for the latter. Keep both maximum finite widths, the valid 384 KiB snapshot and the no-additional-holdback assertion.
3. **Design citations:** Replace the unavailable domain bounds citation with ADR 0021 decision 5 or `openspec/architecture.md:243`. Add `layout_saver.dart:28-29` wherever the debounce and dirty-age default durations are claimed.
4. **Decision summary and carried constraints:** Add the existing user-chosen S6 decision to the summary. Add one carried constraint recording that a drag never narrows the other panel and may let it recover toward its saved width, with the single destination `specs/workbench-layout/spec.md → Requirement: Side panels resize from their inner edge`.

CHANGES_APPLIED: no

## Rebuttals

Round 3 Required Changes, applied by the author for the reviewer to re-check:

1. **M1 fixed.** D7 closes a floating sidebar the user collapsed when D1 turns `canExpand` true; the close keeps the saved collapsed state, drops any drag on its edge and returns focus to the Projects rail button. New scenario "Window grows while a collapsed sidebar floats" (800 → 1920 px with the float open, with and without a drag).
2. **M2 fixed.** The local-store scenario now uses hidden panels for 64 saved folders with the full snapshot and both largest widths, keeping the no-additional-holdback comparison. The exact 16 KiB list moved to a new protocol scenario, "Widths beside a full hidden-panel list", tested at the decoder.
3. **M3 fixed.** The host-save paragraph cites ADR 0021 decision 5 and `openspec/architecture.md:243` instead of the domain bounds file; the saver paragraph and the held-arrow row cite `layout_saver.dart:28-29` for the default durations.
4. **M4 fixed.** The decision summary has an S6 row, and C8 carries the drag invariant to the workbench-layout requirement "Side panels resize from their inner edge".
5. **S1 taken.** D8 says Escape during a drag cancels only the drag; the next Escape closes a float. New scenario "Escape during a drag on a floating edge".
6. **S2 taken** in tasks.md: reconciliation, identity and traversal tests, the breakpoint tests moved to the fit boundary, and the preview-toggle test checks that Projects gets the released space.

