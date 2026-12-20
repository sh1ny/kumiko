# Tasks

## Test map

Test files: `panel_layout_test.dart`, `panel_edge_test.dart`, `project_frame_test.dart` and `workbench_test.dart` are under `packages/desktop/test/`; `integration_test/project_frame_test.dart` is under `packages/desktop/`; `workbench_messages_test.dart` is under `packages/host_protocol/test/`; `store/panel_widths_test.dart` and `it/project_protocol_test.dart` are under `packages/host/test/`. Time-dependent desktop tests drive the saver with its injected fake clock (ADR 0017); no test asserts elapsed time.

| Requirement | Scenario | Test file | Test name | State |
|---|---|---|---|---|
| desktop-host-protocol → Panel widths travel beside the workbench save | Widths round trip | it/project_protocol_test.dart | PW1 widths round trip through save and preferences | green |
| desktop-host-protocol → Panel widths travel beside the workbench save | Widths beside a full hidden-panel list | workbench_messages_test.dart | PW2 widths decode beside a 16 KiB hidden-panel list | green |
| desktop-host-protocol → Panel widths travel beside the workbench save | Malformed widths | workbench_messages_test.dart; it/project_protocol_test.dart | PW3 malformed widths are invalid parameters | green |
| desktop-host-protocol → Panel widths travel beside the workbench save | Older desktop | it/project_protocol_test.dart | PW4 a save without panelWidths keeps working | green |
| local-store → Panel widths are stored with the workbench revision | Widths saved and loaded | store/panel_widths_test.dart | PS1 widths saved and loaded at the revision | green |
| local-store → Panel widths are stored with the workbench revision | Reset clears a width | store/panel_widths_test.dart | PS2 a reset clears one width | green |
| local-store → Panel widths are stored with the workbench revision | Save from a desktop without widths | store/panel_widths_test.dart | PS3 a save without widths leaves the stored widths | green |
| local-store → Panel widths are stored with the workbench revision | Stale snapshot | store/panel_widths_test.dart | PS4 a stale snapshot stores no widths | green |
| local-store → Panel widths are stored with the workbench revision | Invalid width | it/project_protocol_test.dart | PS5 an invalid width stores nothing | green |
| local-store → Panel widths are stored with the workbench revision | Workbench at its size limit | store/panel_widths_test.dart | PS6 widths add no holdback at the size limit | green |
| local-store → Panel widths are stored with the workbench revision | Store keeps its version | store/panel_widths_test.dart | PS7 the store stays at version 11 and the version-11 migration set opens it | green |
| workbench-layout → Side panels resize from their inner edge | Drag the sidebar wider | project_frame_test.dart | R1 drag the sidebar wider | green |
| workbench-layout → Side panels resize from their inner edge | Pointer over an edge | panel_edge_test.dart | R2 pointer over an edge | green |
| workbench-layout → Side panels resize from their inner edge | Drag stopped by the centre minimum | panel_layout_test.dart; project_frame_test.dart | R3 drag stopped by the centre minimum | green |
| workbench-layout → Side panels resize from their inner edge | Drag does not push the other panel | project_frame_test.dart | R4 drag does not push the other panel | green |
| workbench-layout → Side panels resize from their inner edge | Squeezed panel grows back during a drag | project_frame_test.dart | R5 squeezed panel grows back during a drag | green |
| workbench-layout → Side panels resize from their inner edge | Drag below the minimum | project_frame_test.dart | R6 drag below the minimum | green |
| workbench-layout → Side panels resize from their inner edge | Reset by double-click | project_frame_test.dart | R7 reset by double-click | green |
| workbench-layout → Releasing far below the minimum collapses a panel | Release to collapse Projects | project_frame_test.dart | C1 release to collapse Projects | green |
| workbench-layout → Releasing far below the minimum collapses a panel | Release to hide Sessions | project_frame_test.dart | C2 release to hide Sessions | green |
| workbench-layout → Releasing far below the minimum collapses a panel | Release to close a floating panel | project_frame_test.dart | C3 release to close a floating panel | green |
| workbench-layout → Releasing far below the minimum collapses a panel | Release to close a preview's Sessions | project_frame_test.dart | C4 release to close a preview's Sessions | green |
| workbench-layout → Releasing far below the minimum collapses a panel | Escape cancels a drag | project_frame_test.dart | C5 Escape cancels a drag | green |
| workbench-layout → Releasing far below the minimum collapses a panel | Panel removed mid-drag | project_frame_test.dart | C6 panel removed mid-drag | green |
| workbench-layout → Releasing far below the minimum collapses a panel | Floating edge replaced mid-drag | project_frame_test.dart | C7 floating edge replaced mid-drag | green |
| workbench-layout → Side panels give way in a small window | The owner's small window | panel_layout_test.dart; project_frame_test.dart | G1 the owner's small window | green |
| workbench-layout → Side panels give way in a small window | Sessions on its rail | panel_layout_test.dart | G2 Sessions on its rail | green |
| workbench-layout → Side panels give way in a small window | Both panels on rails | panel_layout_test.dart; project_frame_test.dart | G3 both panels on rails | green |
| workbench-layout → Side panels give way in a small window | Saved widths survive a small window | project_frame_test.dart | G4 saved widths survive a small window | green |
| workbench-layout → Side panels give way in a small window | Scratch in a small window | panel_layout_test.dart; project_frame_test.dart | G5 Scratch in a small window | green |
| workbench-layout → Side panels give way in a small window | Window narrower than both rails and the centre minimum | panel_layout_test.dart | G6 window narrower than both rails and the centre minimum | green |
| workbench-layout → A panel opened from its rail floats over the centre | Open Sessions over the chat | project_frame_test.dart | F1 open Sessions over the chat | green |
| workbench-layout → A panel opened from its rail floats over the centre | Choose a chat from the floating panel | project_frame_test.dart | F2 choose a chat from the floating panel | green |
| workbench-layout → A panel opened from its rail floats over the centre | Floating width in a very small window | panel_layout_test.dart | F3 floating width in a very small window | green |
| workbench-layout → A panel opened from its rail floats over the centre | Resize a floating panel | panel_layout_test.dart; project_frame_test.dart | F4 resize a floating panel | green |
| workbench-layout → A panel opened from its rail floats over the centre | Open a collapsed sidebar that cannot expand | project_frame_test.dart | F5 open a collapsed sidebar that cannot expand | green |
| workbench-layout → A panel opened from its rail floats over the centre | Expand a collapsed sidebar that fits | project_frame_test.dart | F6 expand a collapsed sidebar that fits | green |
| workbench-layout → A floating panel closes and hands focus back | Escape closes the floating panel | project_frame_test.dart | H1 Escape closes the floating panel | green |
| workbench-layout → A centre click on a control also acts on it | Click a tab while a panel floats | project_frame_test.dart | H10 click a tab while a panel floats | green |
| workbench-layout → A centre click on a control also acts on it | Click the focused terminal while a panel floats | project_frame_test.dart | H11 click the focused terminal while a panel floats | green |
| workbench-layout → A centre click on a control also acts on it | Click empty centre space after moving into the float | project_frame_test.dart | H12 click empty centre space after moving into the float | green |
| workbench-layout → A centre click on a control also acts on it | Click empty centre space after moving to another control | project_frame_test.dart | H13 click empty centre space after moving to another control | green |
| workbench-layout → A floating panel closes and hands focus back | Window grows while a panel floats | project_frame_test.dart | H2 window grows while a panel floats | green |
| workbench-layout → A floating panel closes and hands focus back | Choose an empty folder from the floating sidebar | project_frame_test.dart | H3 choose an empty folder from the floating sidebar | green |
| workbench-layout → A floating panel closes and hands focus back | Window grows while an empty folder's Sessions floats | project_frame_test.dart | H4 window grows while an empty folder's Sessions floats | green |
| workbench-layout → A floating panel closes and hands focus back | Window grows while a collapsed sidebar floats | project_frame_test.dart | H5 window grows while a collapsed sidebar floats | green |
| workbench-layout → A floating panel closes and hands focus back | Escape during a drag on a floating edge | project_frame_test.dart | H6 Escape during a drag on a floating edge | green |
| workbench-layout → A floating panel closes and hands focus back | Restart with a floating panel open | project_frame_test.dart | H7 restart with a floating panel open | green |
| workbench-layout → A floating panel closes and hands focus back | Only one panel floats | project_frame_test.dart | H8 only one panel floats | green |
| workbench-layout → Panel edges work from the keyboard | Step with arrow keys | project_frame_test.dart | K1 step with arrow keys | green |
| workbench-layout → Panel edges work from the keyboard | Tab reaches the edge | project_frame_test.dart | K2 Tab reaches the edge | green |
| workbench-layout → Panel edges work from the keyboard | Sessions grows to the left | project_frame_test.dart | K3 Sessions grows to the left | green |
| workbench-layout → Panel edges work from the keyboard | Step past a limit | project_frame_test.dart | K4 step past a limit | green |
| workbench-layout → Panel edges work from the keyboard | Edge of a rail | project_frame_test.dart | K5 edge of a rail | green |
| workbench-layout → Panel edges work from the keyboard | Screen reader value | panel_edge_test.dart | K6 screen reader value | green |
| workbench-layout → Panel widths are saved with the workbench | Width restored on reopen | integration_test/project_frame_test.dart | S1 width restored on reopen | green |
| workbench-layout → Panel widths are saved with the workbench | Switching folders keeps the widths | project_frame_test.dart | S2 switching folders keeps the widths | green |
| workbench-layout → Panel widths are saved with the workbench | Layout from before this change | project_frame_test.dart | S3 layout from before this change | green |
| workbench-layout → Panel widths are saved with the workbench | Drag in progress at a failed save | workbench_test.dart | S4 drag in progress at a failed save | green |
| workbench-layout → Panel widths are saved with the workbench | Stale answer after a width change | workbench_test.dart | S5 stale answer after a width change | green |
| workbench-layout → Panel widths are saved with the workbench | Width change in a workbench at its size limit | it/project_protocol_test.dart | S6 width change in a workbench at its size limit | green |
| workbench-layout → Panel widths are saved with the workbench | Out-of-range saved width | project_frame_test.dart | S7 out-of-range saved width | green |
| workbench-layout → Each folder remembers its Sessions panel | Focus a split chat | project_frame_test.dart | W15 Focus a split chat | green |
| workbench-layout → Each folder remembers its Sessions panel | Small window with mixed chat states | project_frame_test.dart | W16 Small window with mixed chat states | green |
| workbench-layout → Each folder remembers its Sessions panel | Closed chat | project_frame_test.dart | W17 Closed chat | green |
| workbench-layout → Each folder remembers its Sessions panel | Independent panel state | integration_test/project_frame_test.dart | W18 Independent panel state | green |
| workbench-layout → Each folder remembers its Sessions panel | Left, right and both hidden | integration_test/project_frame_test.dart | W19 Left, right and both hidden | green |
| workbench-layout → Each folder remembers its Sessions panel | Width boundary | project_frame_test.dart | W20 Width boundary | green |
| workbench-layout → Each folder remembers its Sessions panel | No rail beside an open panel | project_frame_test.dart | W21 No rail beside an open panel | green |

**Centre click on a control.** Pre-ship review 13 found that a click on a centre control while a float is open closes the float and also acts on the control. The owner decided on 2026-12-19 to keep that: the new requirement "A centre click on a control also acts on it" says so, with the scenario "Click a tab while a panel floats", which H10 tests. After pre-ship review 14 the owner extended it that day: focus goes where any centre click puts it, a terminal included, and a click on empty centre space leaves focus where it was before the float opened; Escape, the rail icon and the other side opening return it to the rail button. H11 and H12 test the new scenarios. After pre-ship review 16 the owner narrowed the empty-space rule that day: if the user moved focus while the float was open, an empty centre click leaves it where they put it, and only lost focus goes back to the focus from before the float opened. H13 tests that.

**PS7 scope.** The owner decided on 2026-12-19 that this change runs no check with a host built before it. The scenario was amended that day from "Store opened by an older host" to "Store keeps its version", which PS7 tests. The waivers of pre-ship reviews 3 to 6 on the old wording are superseded by that amendment.

W15-W20 exist and pass today against the 1440 px switch; the MODIFIED requirement moves them to the fit rule, so each starts `red` until it is rewritten for the new window sizes.

## 1. Decision records

- [x] 1.1 Write `docs/adr/0024-panel-widths-and-the-small-window-rule.md` as design.md's ADRs section describes: D1's fit rule replacing the 1440 px switch (amending D59's right-panel line and ADR 0022's 1440 consequence), D5's `panelWidths` field and its two `setting` rows at the save's revision with no store or protocol version change. It carries C3 and C4. Add it to `openspec/architecture.md`'s ADR index, and add `panelWidths` to the project-frame resource row (`openspec/architecture.md:250`) as an addition to the 16 KiB preference budget. Verify with `mise run check` and by reading the ADR for C3 and C4.
- [x] 1.2 Check that C5, C6, C7 and C8 are stated at their spec destinations in `specs/workbench-layout/spec.md` (C5 in "Side panels give way in a small window", C6 in "Panel widths are saved with the workbench", C7 in "A panel opened from its rail floats over the centre", C8 in "Side panels resize from their inner edge"); fix any gap there. Verify with `openspec validate resizable-side-panels --strict`.

## 2. Protocol field

- [x] 2.1 Write failing PW2 and PW3 in `packages/host_protocol/test/workbench_messages_test.dart`: `panelWidths` decodes beside an exactly 16 KiB hidden-panel list with both widths at `double.maxFinite`; a string, a negative number, a non-finite number or an unknown key is refused. Verify they fail because the field does not exist.
- [x] 2.2 Add optional `panelWidths` (`sidebar`, `sessions`) to `WorkbenchSaveParams` and `ProjectPreferencesResult`, outside the hidden-panel budget, with C2 as the doc comment on `WorkbenchSaveParams.panelWidths`. Verify PW2 and PW3 pass with `mise run test:host_protocol`, and flip their rows green.

## 3. Host storage

- [x] 3.1 Write failing PS1-PS4, PS6 and PS7 in `packages/host/test/store/panel_widths_test.dart`. PS6 saves an exactly 384 KiB snapshot, hidden panels for 64 saved folders created through the folder-opening path, and both widths at `double.maxFinite`, then compares the load's held-back surfaces with the same store saved without widths. Verify they fail for the missing rows.
- [x] 3.2 Store `workbench.sidebarWidth` and `workbench.sessionsWidth` as `setting` rows in the save's ledger transaction, matched to the revision; a save with `panelWidths` replaces both (an absent side clears its row) and a save without it leaves them; return them from `project/preferences` for the matching revision. Verify PS1-PS4, PS6 and PS7 pass and flip them green.
- [x] 3.3 Write PW1, PW3 (wire), PW4, PS5 and S6 in `packages/host/test/it/project_protocol_test.dart` against the test host; make them pass. Verify with `mise run test:host` (required for a host or protocol change) and flip the rows green.

## 4. Panel layout rule

- [x] 4.1 Write failing R3, G1, G2, G3, G5, G6, F3 and F4 (resolver part) in `packages/desktop/test/panel_layout_test.dart` against a pure `resolvePanels`: the window widths 1440, 1300, 1270, 1100, 1024, 820, 800, 640 and 400 from the scenarios, Sessions unavailable/shown/hidden, the inline edge maximum, the floating maximum and `canExpand`. Include the 1100 px recovery case (R5's numbers) and the 1040/1039 boundary. Verify they fail because the function does not exist.
- [x] 4.2 Implement `resolvePanels` (D1) and the limit constants (D6) in `packages/desktop/lib/src/layout_geometry.dart`; verify 4.1's tests pass and flip their resolver rows green.

## 5. Saved widths in the controller

- [x] 5.1 Write failing S4 and S5 in `packages/desktop/test/workbench_test.dart` with the saver's fake clock: a failed save during a drag sends the widths from before the drag on Retry; a stale answer after a width change resends the current widths. Add a reconciliation test for the preference answer with one side changed locally and the other unchanged, including a local reset as an edit (review S1). Verify they fail.
- [x] 5.2 Hold the two widths in `WorkbenchController` beside `_hiddenPanels`, add `setPanelWidth(side, width?)`, send `panelWidths` on every `workbench/save` including stale resends, and adopt the preference answer with the hidden-panel rule (D5). Verify 5.1's tests pass, flip S4 and S5 green, and run `mise run test:desktop`.

## 6. Panel edge and live drag

- [x] 6.1 Write failing R2 and K6 in `packages/desktop/test/panel_edge_test.dart` (cursor and hover line within 6 px inside the panel; slider semantics with label, value and actions), and R1, R4-R7, C1-C7 and S2, S3, S7 in `packages/desktop/test/project_frame_test.dart`. Each asserts that the centre's pane widgets keep their identity (the same `State` object) across the change (review S2). Verify they fail.
- [x] 6.2 Add the `PanelEdge` widget (D2) and wrap the body `Row` in the constant `Stack` (D3), with C1 as the doc comment on that `Stack` in `WorkbenchPage.build`. Verify R2 and K6 pass and flip them green.
- [x] 6.3 Implement the page's active drag (D4): clamp to the edge maximum of the presentation it started in, never narrow the other panel, release-collapse by presentation, drop on Escape or when the edge leaves that presentation, ignore late ends by drag id, write once at the end. Move the preview's Sessions toggle from `ProjectSessions` to the page; its test checks that hiding inline Sessions gives Projects the released width (review S2). Verify R1, R3-R7, C1-C7 and S2, S3, S7 pass and flip them green.

## 7. Floating panels and focus

- [x] 7.1 Write failing F1, F2, F4 (page part), F5, F6 and H1-H8 in `packages/desktop/test/project_frame_test.dart`. Focus checks use real Tab traversal and `FocusManager.instance.primaryFocus` (review S2). Verify they fail.
- [x] 7.2 Implement floating panels (D7): one floating side in page state, the floating width and edge maximum from D1, the close triggers including `canExpand` for a collapsed sidebar, focus back to the rail button or to the chosen target, and the centre `Focus` fallback for an empty folder or preview. Implement D8: during a drag, Escape cancels only the drag. Verify F1-F6 and H1-H8 pass and flip them green.

## 8. Keyboard

- [x] 8.1 Write failing K1-K5 in `packages/desktop/test/project_frame_test.dart`, with Tab traversal from the panel's last control. Verify they fail.
- [x] 8.2 Wire Left, Right, Home, End and Enter on the edge through `setPanelWidth`, clamped like a drag, with Sessions growing to the left. Verify K1-K5 pass and flip them green.

## 9. Small-window rule in the page

- [x] 9.1 Rewrite W15, W16, W17 and W20 in `packages/desktop/test/project_frame_test.dart` for the fit rule (the boundary becomes 1040/1039 with default widths), keeping their surface, terminal and session identity checks; add W21 (1266 × 710, no rail beside an open panel), G1, G3, G4 and G5 (page parts). Verify they fail against the 1440 px switch.
- [x] 9.2 Replace `LayoutGeometry.sessionsWide` and `ProjectSessions`' 1440 px test with `resolvePanels`; show the Sessions rail only when Sessions is on its rail or hidden, never beside the open panel, and none when Sessions is unavailable. Verify W15-W17, W20, W21, G1 and G3-G5 pass and flip them green; run `mise run test:desktop`.
- [x] 9.3 Update W18 and W19 in `packages/desktop/integration_test/project_frame_test.dart` for the fit rule and add S1 (a width restored after reopening). Run each file with `--dart-define=KUMIKO_HOST=<test host bundle>` as `.github/workflows/ci.yml` does; flip W18, W19 and S1 green.

## 10. Checks and walk

- [x] 10.1 Run `mise run check`, `mise run test` and `mise run test:host`; all pass.
- [x] 10.2 [user] On Windows, the owner drags both edges, double-clicks to reset, releases far below the minimum, uses the keyboard on an edge, and resizes the window from 1920 through 1270 × 710, 1024 and 800, opening each panel from its rail. Kumiko behaves as the approved drawing shows, and widths survive a restart.
- [x] 10.3 [evidence] Capture screenshots at 1920, 1270 × 710, 1024 with Sessions floating, and 800 with both rails, and post them to Ormy item 542 → evidence/screenshots.md

## Workflow follow-up

- After apply: pre-ship review, PR, archive with the roadmap M2-F6 entry following the archive on main.
