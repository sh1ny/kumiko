# Review

## Metadata

- **Round:** 2
- **Prior round:** REVISE — three Critical and seven Moderate findings concerning persistence, layout resolution, interaction and supporting evidence.
- **Reviewer:** Cross-model CLI (OMP), fresh context.
- **Reviewed:** `resizable-side-panels` proposal, design, change metadata, all three spec deltas and round 1 review with rebuttals; approved drawing and preview; main `workbench-layout` and `local-store` specs; architecture and ADRs 0017, 0020, 0021 and 0022; cited desktop, domain, host and host-protocol sources; desktop widget and integration `project_frame_test.dart`; installed `flutter-build-responsive-layout`, `flutter-add-widget-test` and `dart-add-unit-test` skills. Tracking and regular-file status came from the requester's HEAD `git ls-files -s` list. No referenced external store was identified.

## Findings

### Critical (blocking)

**C1. D1 gives floating edges an inline maximum that makes them impossible to resize.**

D1 defines an edge's maximum as the smaller of its panel maximum and the body width minus the opposite panel's shown width and 600. D4 applies that maximum to drag updates and keyboard steps. Neither decision gives floating edges a different maximum.

At 1024 px with Projects at 240, this gives a floating Sessions edge a maximum of 184 px, below its 240 px minimum and its 292 px default. At 800 px with both rails, it gives either floating edge a maximum of 156 px, below both minimums. A direct clamp has an invalid interval; raising the maximum to the minimum still makes the floating panel unresizable.

The approved drawing distinguishes inline and floating maxima explicitly in `design/resizable-side-panels/index.html:258-261`. Its `setWidth()` at `:436-438` also ensures the upper bound cannot fall below the minimum. The revised design correctly describes the floating *display* width but does not carry that distinction into the edge maximum.

Define separate inline and floating maxima. A floating edge's maximum must be the greater of its minimum and the smaller of its panel maximum and `bodyWidth − 88 − 160`. Use it for pointer, keyboard and accessibility actions. Add scenarios for resizing floating Sessions at 1024 px and both floating sides at 800 px, including End and a window where the minimum wins.

**C2. The active-edge clamp does not guarantee that only the dragged edge moves.**

The revised D4 fixes the original widening example. It does not fix a drag that releases space while the opposite panel is already compressed.

Take the new “Saved widths survive a small window” scenario: Projects saved at 400 and Sessions at 500 in an 1100 px window. D1 correctly shows 260 and 240. Now drag Projects from 260 to 220. Its current maximum is 260, so D4 accepts 220. Resolving that override against the unchanged Sessions preference of 500 produces Projects 220, Sessions 280 and centre 600. The Sessions edge moves 40 px even though the requirement says a drag shall move only the dragged edge.

The drawing's `resolve()` at `index.html:248-257` produces that same redistribution. Clamping the active input before resolution prevents the opposite panel from becoming narrower; it does not prevent it from becoming wider. D4's claim that the other panel never moves is therefore false.

Resolve the conflict between the approved drawing and the stronger requirement. If the intended guarantee is that a drag never **narrows** the opposite panel, state that precisely and allow it to recover toward its saved width. If both edges must remain independently stationary, specify how the opposite shown width is held during the drag and what happens on release, subsequent rebuilds and window resize without overwriting its saved preference. Add the compressed-panel example as a deterministic geometry test. A change to the owner's approved behaviour requires the owner's decision under the review rules.

### Moderate

**M1. A floating edge can disappear while D4 still considers the drag valid.**

D4 checks whether the dragged **side** still has an edge, beside or floating. That is not equivalent to checking whether the edge that began the gesture still exists.

Start dragging floating Sessions at 1024 px with Sessions visible for the folder. Grow the window to 1040 px. D7 closes the float and D3 replaces the floating layer's edge with a different edge inside the row. The side still has an edge, so D4's cancellation check passes. The original gesture target has nevertheless been removed. The page can retain the transient override or accept a late release from the removed floating edge, contrary to the cancellation requirement.

Include the originating presentation or edge identity in drag validity. Cancel when that originating edge leaves the layout, even if a replacement edge is immediately available on the same side. Test the floating-to-beside transition with a held pointer, a late release and an unchanged saved width.

**M2. D7 has no reliable focus destination for an empty folder or capacity preview.**

D7 says a choice leaves focus on the chosen pane or selection, which existing selection code already focuses. It also directs focus to the centre's focused pane when the opener disappears. The claim about existing focus behaviour has no citation and does not cover every supported selection.

`project_sidebar.dart:85,522` selects a workspace. `workbench_controller.dart:753-783` requires a pane and an appropriate input target to request keyboard focus. A non-input view explicitly relinquishes focus. The main workbench-layout requirement at `openspec/specs/workbench-layout/spec.md:118` permits a selected surface without a tab. ADR 0022 also preserves folders without layouts. Such a folder has no focused pane to receive focus when the floating sidebar disappears.

Define a mounted fallback for empty surfaces and previews, such as the centre's primary available action or a focusable centre container. Cite the existing selection and keyboard-focus paths, and add widget scenarios for selecting an empty folder from floating Projects and growing the window while an empty folder's Sessions panel floats.

**M3. The claimed wire bound is false for values D5 and D6 explicitly accept.**

Resource Bounds says the `panelWidths` object is under 64 bytes and a larger object is refused. The new protocol requirement accepts any two finite positive numbers with the permitted keys. For example, `{"sidebar":1.7976931348623157e+308,"sessions":1.7976931348623157e+308}` exceeds 64 bytes before the enclosing field name is counted. Neither D5 nor the protocol delta defines the advertised byte refusal.

The existing `hiddenPanels` budget is real: `project_messages.dart:5,46-57` counts encoded bytes and refuses excess. The architecture's project-frame row at `openspec/architecture.md:250` describes a 16 KiB preference budget. Adding a separately budgeted field also needs an explicit accounting rule for that existing budget.

Replace the unsupported byte claim with a correct bound on the canonical representation, distinguish it from the incoming control-message bound, and state whether the new field is additional to the 16 KiB hidden-panel allowance. Do not silently reduce the existing allowance. Align the architecture's resource row and cover a full hidden-panel allowance with both widths, including large but valid finite values.

**M4. The preview toggle's ownership does not match the proposed layout data flow.**

D1 says the page resolves the layout once per build and gives the result to the sidebar, Sessions slot and floating layer. The ownership table leaves the preview toggle in `ProjectSessions` local state. The components diagram supplies Sessions state directly to the page's resolver without identifying how that child-owned toggle reaches it.

Today `project_sessions.dart:33-62` changes `_toggled` with local `setState`, and `:64-82` constructs the affected widgets in that same state object. Under D1 and D3 the sidebar width and the floating layer depend on that toggle too. A child-only rebuild cannot update the parent's resolved geometry. For example, hiding a preview's inline Sessions at 1100 px must allow a compressed Projects sidebar to recover its wanted width.

Put the temporary preview toggle in the page state alongside the other inputs to resolution, or name an explicit single-owner notification path that rebuilds the resolver. Preserve invalidation on a changed preview or folder and keep the saved folder's preference untouched. Add a widget test that checks both panel visibility and recovered sidebar width.

**M5. Two acceptance scenarios assume that the full snapshot alone guarantees a full load.**

The new local-store “Workbench at its size limit” and workbench-layout “Width change in a workbench at its size limit” scenarios require every surface to load. That conclusion does not follow from the snapshot fitting 384 KiB.

`workbench_store.dart:153-177` separately checks the encoded load answer and holds back surfaces when the combined answer exceeds its budget. ADR 0021 decision 7 requires that behaviour even for a valid snapshot. A large workspace list can therefore make these scenarios fail independently of widths.

Constrain the fixtures to a snapshot whose complete load answer also fits, or compare the returned surfaces with the same store before widths are added. Assert that widths cause no **additional** holdback. Preserve the existing load-answer protection.

**M6. D7 does not define the result of expanding a manually collapsed sidebar when it cannot fit.**

The revised design distinguishes automatic rails from a manually collapsed sidebar that fits. It omits the remaining combination: a manually collapsed sidebar in a window too small to expand it.

At 800 px with both rails, the sidebar can be manually collapsed from a previous wide window. Expanding it beside the centre is impossible. D7 permits floating only when the panel is on its rail because it does not fit, while this sidebar is on its rail because the user collapsed it. The drawing's click handler at `index.html:493-502` opens it temporarily when expansion cannot fit.

Define the action using the layout that would result from expanding the sidebar, not just its current rail reason. When expansion cannot fit, open it floating and preserve the saved collapsed state. Test opening and dismissing it at 800 px, then widening the window and confirming that it remains manually collapsed.

### Suggestions

**S1. Exercise preference reconciliation with a changed and an unchanged side.**

D5's adoption rule follows `workbench_controller.dart:474-485`. A useful regression test would change Projects locally during replacement-host attachment, then supply a newer matched preference read containing both widths. Assert that the locally edited Projects width survives while Sessions adopts the host value. Include a reset as a local edit so that `null` cannot be mistaken for an untouched side.

**S2. Preserve the existing identity assertions and observe real focus traversal.**

The round 1 suggestions remain appropriate. `packages/desktop/test/project_frame_test.dart:729-761` and the integration test at `:283-306` establish useful surface, terminal and session identity checks. Keep them at the new fit boundary. Exercise actual Tab traversal rather than requesting focus directly on the edge; placing an edge last in a `Stack` is not itself a traversal test.

**Round 1 rebuttal dispositions**

| Finding | Disposition | Evidence |
|---|---|---|
| C1 — stale resend | Accepted by reviewer | D5 sends current controller widths on every dispatch. This matches `layout_saver.dart:246-276` and the controller's existing save path at `:640-647`. |
| C2 — unavailable Sessions and preview | Accepted by reviewer | D1 distinguishes unavailable Sessions and D4 preserves the preview's temporary visibility. The new Scratch and preview scenarios cover the original cases. Round 2 M4 concerns the new cross-widget ownership problem. |
| C3 — snapshot capacity | Accepted by reviewer | The separate protocol field and transactional setting rows keep widths outside the snapshot checked at `workbench_store.dart:185-198`. Round 2 M3 and M5 concern the remaining byte accounting and load-answer assertions. |
| M1 — active-edge clamp | Not accepted | The original widening example is fixed, but D4's unrestricted claim that the opposite edge never moves fails when a compressed panel recovers space. See round 2 C2. |
| M2 — floating collapse and focus | Not accepted | Floating collapse and ordinary manual expansion are corrected. Empty selections and manually collapsed panels that cannot fit remain unspecified. See round 2 M2 and M6. |
| M3 — floating minimum | Accepted by reviewer | D1 now gives the minimum precedence and the risk description correctly allows only 40 px of exposed centre. Round 2 C1 concerns the separate interaction maximum. |
| M4 — removed gesture target | Not accepted | The drag ID handles disappearance into a closed rail, but the side-only validity check misses replacement of one edge by another. See round 2 M1. |
| M5 — save rate | Accepted by reviewer | The revised resource table matches the quiet timer, dirty-age timer and unanswered cap in `layout_saver.dart:40-46,93-100,151-187`. |
| M6 — evidence and assumptions | Accepted by reviewer | The cited saver, split-handle, revision-matched read and transactional save paths now support the corrected round 1 claims. The separate uncited D7 focus claim is addressed in round 2 M2. |
| M7 — carried constraints | Accepted by reviewer | C6 and C7 each identify one destination covering transient drag writes and exclusive, unsaved floating state. |
| S1, S2 — identity and traversal tests | Accepted by reviewer as planned coverage | Both are appropriate automated checks. The referenced `tasks.md` was not in the supplied tracked-file list, so its contents were not independently verified. |

## Verdict

VERDICT: REVISE

This is the second consecutive REVISE. Escalate to the user before another revision round. In particular, the owner needs to settle whether a compressed opposite panel may recover space during a drag, because the approved drawing and the revised requirement disagree.

## Required Changes

CHANGES_APPLIED: n/a

## Rebuttals

Round 2 dispositions, after the owner's decision of 2026-12-19 (option A: a drag never narrows the other panel, and a squeezed one may grow back toward its saved width, as drawn).

- **C1 accepted.** D1 gives a floating edge its own maximum, max(minimum, min(panel maximum, body − 88 − 160)), used by pointer, keys and semantics. New scenario "Resize a floating panel" covers End at 1024 and 800, and every key at 400.
- **C2 resolved by the owner.** The requirement now says a drag stops at its edge maximum and never narrows the other panel; a squeezed one may grow back. New scenario "Squeezed panel grows back during a drag" (1100 px, 400/500 saved, Projects to 220 gives Sessions 280, only Projects saved). D4 records the owner's choice and rejects holding the other panel still.
- **M1 accepted.** The drag records the presentation it started in; a change of presentation, even to another edge on the same side, drops it. New scenario "Floating edge replaced mid-drag" at 1024 → 1040.
- **M2 accepted.** D7 adds a focusable centre node as the fallback when selection gives no keyboard target (no pane, a pane without keyboard input, a preview), citing `workbench_controller.dart:754-783` and `workbench_page.dart:634-637`. Two scenarios cover an empty folder chosen from the floating sidebar and the window growing while an empty folder's Sessions floats.
- **M3 accepted.** The resource row now states the real canonical bound (two keys, finite doubles, under 80 bytes) and that it adds to the 16 KiB hidden-panel allowance and the snapshot bound; the protocol requirement says the same. The ADR 0023 task also updates the project-frame row at `openspec/architecture.md:250`.
- **M4 accepted.** The preview's Sessions toggle moves to the page, beside the floating side, so the resolver has one owner for every input; the state table and D4 say so.
- **M5 accepted.** Both size-limit scenarios now assert that the widths cause no additional holdback compared with the same store without widths, not that every surface loads.
- **M6 accepted.** D1 adds `canExpand`; D7 and the floating requirement say a collapsed sidebar floats when it cannot expand and stays saved as collapsed. New scenario "Open a collapsed sidebar that cannot expand" at 800 px.
- **S1, S2 accepted** for tasks.md: a reconciliation test with one changed and one unchanged side, including a reset, and tests that assert widget identity and use real Tab traversal.

