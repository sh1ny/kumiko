# Review

## Metadata

- **Round:** 1
- **Prior round:** none
- **Reviewer:** Cross-model CLI (OMP), fresh context
- **Reviewed:** `resizable-side-panels` proposal, design, both spec deltas and change metadata; approved drawing and preview; main `workbench-layout` and `local-store` specs; architecture and ADRs 0017, 0020, 0021 and 0022; cited desktop, domain and host source ranges; desktop widget and integration `project_frame_test.dart`; installed `flutter-build-responsive-layout`, `flutter-add-widget-test` and `dart-add-unit-test` skills. Tracking and regular-file status came from the requester's HEAD `git ls-files -s` list.

## Findings

### Critical (blocking)

**C1. The proposed stale-save recovery contradicts the saver.**

The Failure & Visibility table says stale handling reloads the workbench and the newer stored widths win. `packages/desktop/lib/src/layout_saver.dart:243-264` instead raises the revision counter and dispatches the latest local snapshot again, up to three times. `workbench_controller.dart:629-657` sends that snapshot without reloading it.

For example, a local snapshot without widths refused at revision 11 against stored revision 12 can be resent at revision 13. Under D5, that successful resend deletes both width rows. The assertion in Flow & State Gaps that an older snapshot without widths cannot lose an existing preference does not establish otherwise.

Distinguish the host's rejection of an individual stale request from the desktop's subsequent higher-revision replacement. Specify which snapshot wins, align the failure table and recovery claims with that decision, and cover the resend with a deterministic saver test. If the intended policy is the existing complete-snapshot replacement, no new reload mechanism is necessary.

**C2. The layout rule lacks the distinction between unavailable Sessions and hidden Sessions.**

D1 takes the folder's Sessions visibility, but `project_sessions.dart:50-80` distinguishes three cases: a saved folder, a temporary capacity preview, and Scratch with no panel at all. ADR 0022 decision 2 and the main workbench-layout first-launch scenario prohibit a Sessions panel on Scratch.

The drawing's `resolve()` at `index.html:248-254` assigns a 44 px rail whenever Sessions does not fit, even when `seHidden` is true. Passing a hidden flag for Scratch therefore reserves a nonexistent rail. At 820 px, Scratch has room for a 200 px Projects sidebar and a 620 px centre, but the drawing's two-panel calculation puts Projects on its rail unnecessarily. At larger widths the calculated edge maximum can likewise disagree with the actual row.

The preview also has a distinct ownership rule: its toggle must not modify the saved folder behind it. D4's unconditional use of the folder collapse path does not preserve that distinction.

Give D1 an explicit unavailable state, preserve temporary preview visibility, and define the corresponding collapse and maximum-width rules. Add scenarios for Scratch and a capacity preview, including a preview over a folder whose Sessions preference is visible.

**C3. The snapshot budget can turn a panel resize into a permanently failing layout save.**

D5 adds widths to the bounded snapshot. Resource Bounds says the keys take under 40 bytes, but even `,"sidebarWidth":360.0,"sessionsWidth":420.0` exceeds that estimate. D6 also accepts arbitrary finite positive doubles.

More importantly, an existing valid snapshot can already occupy the full 384 KiB. `workbench_store.dart:185-198` refuses oversized incoming and canonical snapshots. Its load path at `:141-178` removes and marks readable surfaces when the combined answer exceeds its bounds. ADR 0022 decision 3 specifically keeps frame preferences from displacing layouts.

The design provides no outcome for a previously valid near-limit workbench gaining its first width. The saver would retry the same oversized document; unrelated subsequent layout changes could remain unsaved. A mixed-version host that retains the setting rows while saving a full-size snapshot also creates a load-time displacement case.

Define how the existing layout capacity and readable surfaces are protected when widths are present. Cover both the first resize at the snapshot limit and reopening a near-limit snapshot with existing width rows. The design must not rely on Retry to resolve a deterministic size refusal.

### Moderate

**M1. D1 and D4 do not specify the drawing's active-edge clamp.**

The drawing's `setWidth()` clamps the active edge against the current opposite panel's shown width before rendering. D4 instead feeds the asked width into D1, whose shrink priority is always Sessions first.

At 1300 px with Projects at 272 and Sessions at 340, the Projects edge's current maximum is 360. Feeding a raw Projects request of 480 into the ordinary shrink rule instead yields Projects 460 and Sessions 240. The other panel moves even though the drawing stops the active edge at 360.

Specify that the raw pointer width drives the collapse indication, while the active override is constrained by the current edge maximum before ordinary resolution. Test both drag directions and End with the opposite panel above its minimum.

**M2. Floating-panel collapse and focus have contradictory acceptance criteria.**

The workbench-layout delta requires releasing Sessions past the threshold to hide it for the folder. Flow & State Gaps and the drawing's `endDrag()` instead close a floating Sessions panel without changing folder visibility. The delta also requires focus to return to the opener on every close, while its chat-selection scenario requires the chosen pane to gain focus. D7 repeats the unconditional focus return, including when a growing window removes the opener.

The same delta says every rail opens floating, whereas D7 and the drawing expand a manually collapsed Projects sidebar in place when it fits.

Separate automatic and manual rails, inline and floating collapse, and dismissal versus selection. Specify a focus destination for each, including when the opener disappears. Add assertions for the floating collapse and manual expansion cases.

**M3. The floating-width guarantee is not achievable at every supported window size.**

D1 caps floating widths at the window minus two rails and 160 px. At 400 px that leaves 152 px, below both panel minimums. The drawing's `resolve()` at `index.html:258-261` gives the panel minimum precedence instead. The specification makes both bounds mandatory, and S5 explicitly excludes a native minimum window size.

There is also a separate overstatement in Risks: at 1024 px with Projects at 380 and Sessions on its rail, the centre is 600 px. A floating Sessions panel at its allowed 560 px leaves only 40 px of the centre exposed, not 160.

State the precedence at very small widths and distinguish the drawing's window-based cap from a guarantee about exposed centre width. Give an assertable example for each boundary.

**M4. Edge removal during a drag relies on an unverified cancellation callback.**

A2 assumes that removing the drag target delivers a cancellation callback. D8 needs that event to clear an override owned by the page, which outlives the edge. The current split handle at `workbench_page.dart:1199-1222` establishes no such guarantee.

Make the page invalidate the active drag when resolution removes its edge, independently of gesture callbacks. Ensure a late release cannot commit the cancelled width. The existing “Panel removed mid-drag” scenario is a deterministic widget test: start a gesture, change the surface size, pump, release, grow the window and inspect the shown width and save count. It should not depend on the `[user]` walk described in A2.

**M5. The save-rate claim contradicts the dirty-age timer.**

Resource Bounds says holding an arrow key ten times longer still sends one save after release. `layout_saver.dart:93-100` restarts the quiet timer but retains the original dirty-age timer. `_expired()` and `_dispatch()` at `:147-180` send during continuous input, subject to the in-flight and unanswered limits. This is also the architecture's maximum-dirty-age contract.

Distinguish one controller change per completed drag from repeated keyboard changes coalesced by the existing saver. Cite the dispatch path and describe the actual bound. Use a fake clock for any timing coverage, as required by ADR 0017.

**M6. Several existing-behaviour claims need narrower or corrected evidence.**

- The split-handle citation starts at `workbench_page.dart:1199`, after the `MouseRegion` and resize cursor at `:1196-1198`.
- The saver citations `layout_saver.dart:16` and `:93-100` do not establish notice persistence, Retry or stale recovery. The relevant paths include `:109-117` and `:203-264`.
- D5 describes `hiddenPanels` as a separate protocol message. `workbench_controller.dart:640-647` sends it as a separate argument in the same `workbenchSave` call. ADR 0022 distinguishes the separate **read**, not a separate save revision. This matters because the rejected alternative is presented as necessarily losing transactional consistency.
- A1 assumes serial handling of all host requests. The relevant `workbench_store.dart:85-178` load is synchronous, with no asynchronous suspension between its reads. The design can establish the narrower property it needs without making an unchecked claim about the entire dispatcher.

Correct these claims and reassess D5's rejected alternative against the actual save contract.

**M7. The carried constraints omit two decisions that future changes could silently break.**

D4 deliberately separates the page's transient drag from the controller's durable document. D7 deliberately keeps floating presentation temporary and exclusive to one side. Neither invariant appears in Carried constraints. C5 covers window resize, not intermediate drag updates or saving an open overlay.

Record each with one destination. D4 could point to the panel-width persistence requirement, explicitly covering cancellation and no intermediate writes. D7 could point to the floating-panel requirement, with the one-open-side rule made explicit.

### Suggestions

**S1. Preserve the existing identity checks when updating the breakpoint tests.**

`packages/desktop/test/project_frame_test.dart:729-761` already checks surface identity, terminal focus, session identity and both folder visibility states across a breakpoint. `packages/desktop/integration_test/project_frame_test.dart:283-306` also checks the running terminal and mounted pane. Move the relevant assertions to the new fit boundary and add the unchanged centre-width assertion while floating. These are stronger regression checks than testing only for the presence of the rail.

**S2. Make keyboard traversal an observable test outcome.**

D2 relies on the edge being the last child of a `Stack` to put it after the panel controls in traversal order. Test actual Tab traversal from the last control on each side, including floating panels, rather than only requesting focus directly on the slider.

## Verdict

VERDICT: REVISE

## Required Changes

CHANGES_APPLIED: n/a

## Rebuttals- **C1:** fixed. D5 keeps widths in the controller and sends them with every save, so a stale resend carries the current widths; Failure & Visibility and Flow & State Gaps say the desktop's latest widths win. Spec scenario "Stale answer after a width change".
- **C2:** fixed. D1 takes `unavailable`, `shown` or `hidden` Sessions; unavailable takes no rail. D4 collapses a preview's Sessions through its local toggle. Scenarios "Scratch in a small window" and "Release to close a preview's Sessions".
- **C3:** fixed by moving the widths out of the snapshot: D5 sends `panelWidths` beside it, as `hiddenPanels` is sent, with its own bound. New desktop-host-protocol delta; local-store scenario "Workbench at its size limit".
- **M1:** fixed. D4 clamps the asked width to the current edge maximum before D1; the raw width only drives the past-collapse state. Scenario "Drag does not push the other panel".
- **M2:** fixed. D7 separates manual and automatic rails and names a focus target per close; the floating collapse closes only the float. New requirement "A floating panel closes and hands focus back" and scenarios.
- **M3:** fixed. The panel minimum wins over the cap (D1); the Risks entry no longer claims an exposed-centre guarantee. Scenario "Floating width in a very small window".
- **M4:** fixed. D4 drops the drag when its edge leaves the layout and ignores a late end by drag id; A2 removed. The scenario is a widget test.
- **M5:** fixed. Resource Bounds describes the dirty-age dispatch with its citations.
- **M6:** fixed. Citations corrected; D5's rejected alternative now matches the save contract; A1 removed, the read is revision-matched.
- **M7:** fixed. C6 and C7 added.
- **S1, S2:** taken into tasks.md (identity assertions moved to the fit boundary; Tab traversal test).
