# Tasks

## Test map

| Requirement | Scenario | Test file | Test name | State |
|---|---|---|---|---|
| local-store → The project frame preserves surface layouts | Existing surfaces | `packages/host/test/store/frame_v9_test.dart` | S1 Existing surfaces | green |
| local-store → The project frame preserves surface layouts | Earlier mixed tab | `packages/host/test/store/frame_v9_test.dart` | S2 Earlier mixed tab | green |
| local-store → The project frame preserves surface layouts | Interrupted upgrade | `packages/host/test/store/frame_v9_test.dart` | S3 Interrupted upgrade | green |
| local-store → Frame preferences survive empty surfaces | Last tab closed | `packages/host/test/store/frame_preferences_test.dart` | S4 Last tab closed | green |
| local-store → Frame preferences survive empty surfaces | Stale snapshot | `packages/host/test/store/frame_preferences_test.dart` | S5 Stale snapshot | green |
| desktop-host-protocol → Project operations require a compatible host | Discovery spans replies | `packages/host/test/it/project_protocol_test.dart` | P1 Discovery spans replies | green |
| desktop-host-protocol → Project operations require a compatible host | Stale or incompatible peer | `packages/host/test/it/project_protocol_test.dart` | P2 Stale or incompatible peer | green |
| desktop-host-protocol → Project mutations report their actual outcome | Preferences load separately | `packages/host/test/it/project_protocol_test.dart` | P3 Preferences load separately | green |
| desktop-host-protocol → Project mutations report their actual outcome | Verified open | `packages/host/test/it/project_protocol_test.dart` | P4 Verified open | green |
| desktop-host-protocol → Project mutations report their actual outcome | Stale removal | `packages/host/test/it/project_protocol_test.dart` | P5 Stale removal | green |
| desktop-host-protocol → Project mutations report their actual outcome | Lost creation result | `packages/desktop/test/project_actions_test.dart` | P6 Lost creation result | green |
| execution-workspaces → A local directory opens as a workspace | Open a checkout | `packages/host/test/it/project_folders_test.dart` | E1 Open a checkout | green |
| execution-workspaces → A local directory opens as a workspace | Directory is not a repository | `packages/host/test/it/project_folders_test.dart` | E2 Directory is not a repository | green |
| execution-workspaces → A local directory opens as a workspace | Picker cancelled | `packages/desktop/test/workbench_test.dart` | workbench > cancelled picker adds nothing | green |
| execution-workspaces → Saved workspaces are checked again on every start | Directory missing at reopen | `packages/host/test/it/project_folders_test.dart` | E4 Directory missing at reopen | green |
| execution-workspaces → Saved workspaces are checked again on every start | Older check finishes after a newer one | `packages/host/test/it/project_folders_test.dart` | E5 Older check finishes after a newer one | green |
| execution-workspaces → Saved workspaces are checked again on every start | Check finishes after its timeout | `packages/host/test/it/project_folders_test.dart` | E6 Check finishes after its timeout | green |
| execution-workspaces → Saved workspaces are checked again on every start | Directory back | `packages/host/test/it/project_folders_test.dart` | E7 Directory back | green |
| execution-workspaces → Saved workspaces are checked again on every start | Git is unavailable across restarts | `packages/host/test/it/project_folders_test.dart` | E8 Git is unavailable across restarts | green |
| execution-workspaces → Saved workspaces are checked again on every start | Git fails with a shell running | `packages/desktop/integration_test/project_frame_test.dart` | E9 Git fails with a shell running | green |
| execution-workspaces → Projects group verified folders without moving panes | Root and saved subfolder | `packages/desktop/integration_test/project_frame_test.dart` | E10 Root and saved subfolder | green |
| execution-workspaces → Projects group verified folders without moving panes | Open a subfolder in an unseen linked checkout | `packages/host/test/it/project_folders_test.dart` | E11 Open a subfolder in an unseen linked checkout | green |
| execution-workspaces → Projects group verified folders without moving panes | Already open main checkout | `packages/host/test/it/project_folders_test.dart` | E12 Already open main checkout | green |
| execution-workspaces → Projects group verified folders without moving panes | Nested repository and submodule | `packages/host/test/it/project_folders_test.dart` | E13 Nested repository and submodule | green |
| execution-workspaces → Projects group verified folders without moving panes | Cannot verify the containing checkout | `packages/host/test/it/project_folders_test.dart` | E14 Cannot verify the containing checkout | green |
| execution-workspaces → Projects group verified folders without moving panes | No ordinary main folder | `packages/host/test/it/project_folders_test.dart` | E15 No ordinary main folder | green |
| execution-workspaces → Discovery is not an open | More rows than slots | `packages/host/test/it/project_folders_test.dart` | E16 More rows than slots | green |
| execution-workspaces → Discovery is not an open | At capacity | `packages/host/test/it/project_folders_test.dart` | E17 At capacity | green |
| execution-workspaces → Discovery is not an open | Discovery becomes stale | `packages/host/test/it/project_folders_test.dart` | E18 Discovery becomes stale | green |
| execution-workspaces → Forget a project without changing its files | Removed workspace was the sidebar selection | `packages/desktop/integration_test/project_frame_test.dart` | E19 Removed workspace was the sidebar selection | green |
| execution-workspaces → Forget a project without changing its files | Unreadable saved copy | `packages/host/test/it/project_forget_test.dart` | E20 Unreadable saved copy | green |
| execution-workspaces → Forget a project without changing its files | Confirmation and cancellation | `packages/desktop/test/project_actions_test.dart` | E21 Confirmation and cancellation | green |
| execution-workspaces → Forget a project without changing its files | Removal during a check | `packages/host/test/it/project_forget_test.dart` | E22 Removal during a check | green |
| execution-workspaces → Forget a project without changing its files | Hidden child has tabs | `packages/desktop/test/project_actions_test.dart` | E23 Hidden child has tabs | green |
| execution-workspaces → New worktree creates and opens one checkout | Pick a base from a worktree | `packages/desktop/test/project_actions_test.dart` | E24 Pick a base from a worktree | green |
| execution-workspaces → New worktree creates and opens one checkout | Successful creation | `packages/host/test/it/project_create_test.dart` | E25 Successful creation | green |
| execution-workspaces → New worktree creates and opens one checkout | Successful creation | `packages/host/test/it/project_create_test.dart` | E25 base moves after verification | green |
| execution-workspaces → New worktree creates and opens one checkout | Cancel or reject before writing | `packages/host/test/it/project_create_test.dart` | E26 Cancel or reject before writing | green |
| execution-workspaces → New worktree creates and opens one checkout | Creation cannot be confirmed | `packages/host/test/it/project_create_test.dart` | E27 Creation cannot be confirmed | green |
| workbench-layout → The sidebar shows agent status for each workspace | Approval waits in a hidden surface | `packages/desktop/test/workbench_agent_status_test.dart` | approval waiting in hidden A shows on A's entry and B stays selected | green |
| workbench-layout → The sidebar shows agent status for each workspace | Approval waits while the sidebar is collapsed | `packages/desktop/test/workbench_agent_status_test.dart` | the collapsed sidebar's expand control marks a waiting approval until it is answered | green |
| workbench-layout → The sidebar shows agent status for each workspace | Idle root with a running child | `packages/desktop/test/workbench_agent_status_test.dart` | an idle root with a running child shows delegated work on its folder | green |
| workbench-layout → The sidebar shows agent status for each workspace | OMP activity cannot be ruled out | `packages/desktop/test/workbench_agent_status_test.dart` | an idle OMP root with unconfirmed work shows that OMP may still be working | green |
| workbench-layout → The sidebar shows agent status for each workspace | Work ends | `packages/desktop/test/workbench_agent_status_test.dart` | a folder whose only working chat goes idle with no delegated work shows no status | green |
| workbench-layout → The sidebar shows agent status for each workspace | Hidden failure | `packages/desktop/test/project_frame_test.dart` | W6 Hidden failure | green |
| workbench-layout → The project frame follows the selected surface | Fold the active child | `packages/desktop/test/project_frame_test.dart` | W7 Fold the active child | green |
| workbench-layout → The project frame follows the selected surface | First launch | `packages/desktop/test/project_frame_test.dart` | W8 First launch | green |
| workbench-layout → The project frame follows the selected surface | Unknown branch | `packages/desktop/test/project_frame_test.dart` | W9 Unknown branch | green |
| workbench-layout → The project frame follows the selected surface | Empty unavailable folder | `packages/desktop/test/project_frame_test.dart` | W10 Empty unavailable folder | green |
| workbench-layout → The project frame follows the selected surface | Plain, duplicate and unborn names | `packages/desktop/test/project_frame_test.dart` | W11 Plain, duplicate and unborn names | green |
| workbench-layout → Waiting counts distinguish a row from its folded children | Requests in several rows | `packages/desktop/test/project_frame_test.dart` | W12 Requests in several rows | green |
| workbench-layout → Waiting counts distinguish a row from its folded children | Host loss or chat failure | `packages/desktop/test/project_frame_test.dart` | W13 Host loss or chat failure | green |
| workbench-layout → Waiting counts distinguish a row from its folded children | A request disappears | `packages/desktop/test/project_frame_test.dart` | W14 A request disappears | green |
| workbench-layout → Each folder remembers its Sessions panel | Focus a split chat | `packages/desktop/test/project_frame_test.dart` | W15 Focus a split chat | green |
| workbench-layout → Each folder remembers its Sessions panel | Small window with mixed chat states | `packages/desktop/test/project_frame_test.dart` | W16 Small window with mixed chat states | green |
| workbench-layout → Each folder remembers its Sessions panel | Closed chat | `packages/desktop/test/project_frame_test.dart` | W17 Closed chat | green |
| workbench-layout → Each folder remembers its Sessions panel | Independent panel state | `packages/desktop/integration_test/project_frame_test.dart` | W18 Independent panel state | green |
| workbench-layout → Each folder remembers its Sessions panel | Left, right and both hidden | `packages/desktop/integration_test/project_frame_test.dart` | W19 Left, right and both hidden | green |
| workbench-layout → Each folder remembers its Sessions panel | Width boundary | `packages/desktop/test/project_frame_test.dart` | W20 Width boundary | green |

Use the row IDs in the Test name column. For each red task run the named files through mise and see the expected behavior fail, not a setup error. For each green task run the same files, update the map and include the corresponding user-facing help. Use isolated temporary Git repositories with local fixture identities, no network or developer configuration, and test fixtures or shipped inputs only. Await explicit readiness, replies, exits and handle closure. Drive deadlines with one injected clock per test. Use a generous outer hang guard; never sleep, retry for green or assert elapsed time.

## 1. Record the boundary

- [x] 1.1 Write ADR 0022 carrying C3, C5 and C8. Update the architecture index, protocol and bounds. Check links and confirm the ADR distinguishes workspace identity, derived membership, preferences and Git hook policy.
- [x] 1.2 Verify A1 before depending on Git: run local Git against a temporary main and linked checkout, inspect NUL-delimited porcelain including a spaced path and detached HEAD. Record version and supported output in the ADR. Stop on mismatch.

## 2. Upgrade the store

- [x] 2.1 Write failing S1–S5 against real profile stores. Include an injected step failure, interruption at a transaction barrier, older-host refusal, old unreadable bytes, v4 discard regression, unknown kinds, orphan notices and a full v8 snapshot. Confirm the old store lacks preference support.
- [x] 2.2 Implement D2 and the preference transaction in D6 without rewriting format 3. Verify S1–S5 green and rerun layout_v8_test.dart including existing notice and split tests.

## 3. Establish protocol and load state

- [x] 3.1 Write failing P2–P3 for incompatible ranges, missing capability, invalid generation, preference revision mismatch and control budget. Confirm rejection and preservation assertions catch the old contract.
- [x] 3.2 Implement protocol 3, typed project messages, revision-matched preference read and whole-save integration. Replace old peer ranges in both peers and fixtures. Verify P2–P3 green and check host protocol and desktop handshake callers.

## 4. Check and group saved folders

- [x] 4.1 Write failing E1–E2, E4–E8 and E11–E15 with real Git and resolver barriers. Cover missing plain folders as well as worktrees, aliases, independent nested repos, initialized submodules, bare and detached checkouts, unsupported Git, ownership refusal and reordered checks. Verify failures expose directory-only state.
- [x] 4.2 Implement D1, D3 and D8 checks. Resolve only absolute executable candidates from absolute host PATH entries, never relative or current-directory lookup. Let desktop initiate startup once after restore. Publish one generation through WorkspaceService. Verify the preceding rows green, including no repository changes or hook execution. Preserve C1 and C7 in the grouping and startup requirements; check them against the tests.
- [x] 4.3 Write failing E9–E10 with the bundled test host and real temporary folders. Hold the probe while a live shell accepts input, then fail it. Check terminal, new and continued chat refusal after awaits. Assert actual chat targets and terminal working directories, including profile override.
- [x] 4.4 Enforce host admission on all three launch paths and preserve original bindings through switches. Verify E9–E10 green and rerun the picker cancellation green row.

## 5. Discover and open on demand

- [x] 5.1 Write failing P1 and E16–E18. Use protocol fixtures crossing the frame limit, real linked worktrees, a stale identity, and 63, 64 and excess folders. Assert no discovery writes and no truncated successful result.
- [x] 5.2 Implement D5 handles, paging, virtual rows and explicit open. Verify those rows green and confirm C2 in Discovery is not an open. Document the saved-folder limit and failed-check recovery.

## 6. Forget a project

- [x] 6.1 Write failing P5 and E19–E23. Hold a launch, removal flush and late refresh independently; inject a failed transaction and a lost reply. Verify the tests detect partial deletes, stale selection and deletion without unreadable-copy acknowledgement.
- [x] 6.2 Implement D7 group removal, including acknowledged unreadable IDs in the request, exact confirmation list, pending-launch labels and navigation to blocking rows. Verify P5 and E19–E23 green after reopening the store and checking disk and session history.

## 7. Create a worktree

- [x] 7.1 Write failing P4, P6 and E24–E27. Cover validation, existing empty destination, taken local branch, cancelled dialog, changed base, reservation race, successful real checkout and unknown result. Hold Git at a barrier, fire the deadline and prove no kill, second write or slot reuse before exit.
- [x] 7.2 Implement preview, base picker, contained creation, validation and verification. Include New worktree from this branch and Check again on discovered rows as drawn. Verify P4, P6 and E24–E27 green, including late rediscovery without automatic retry. Check C6 in the creation requirement and document recovery.
- [x] 7.3 Reproduce the race in owner item 536: move the base in `beforeWrite`, verify the new branch and checkout HEAD keep the selected commit, the base retains its new tip and the checkout opens. Update `_HeldWriter` and the writer test name.
- [x] 7.4 Pass the checked commit ID to `git worktree add -b` after full source ref revalidation. Verify E25–E27 and the checks in 9.1.

## 8. Present the project frame

- [x] 8.1 Write failing W6–W14. Exercise live updates with folded children, duplicated names, missing and unchecked folders, unavailable launches, approval retirement and text-only rebuild counts. Confirm flat navigation fails the new assertions.
- [x] 8.2 Implement the themed tree, Scratch grouping, header, N waiting, hidden counters, existing notices and launch controls. Verify W6–W14 green and rerun all five green workbench_agent_status_test.dart rows. Check the existing Windows caption and theme contrast tests.
- [x] 8.3 Write failing W15–W20 covering exact pane focus, dead chats, 1024 × 640, 1439 and 1440 widths, independent visibility, sidebar collapse, hidden combinations and real reopen. Assert session IDs and terminal input survive navigation and resize.
- [x] 8.4 Implement Sessions and responsive panel without remounting panes. Verify W15–W20 green and C4 in the Sessions requirement. Document panel toggles and the open-chat scope. Rerun close, quit and draft regression tests with hidden surfaces.

## 9. Verify the complete frame

- [x] 9.1 Run `mise run check`, `mise run test:host`, `mise run audit` and `openspec validate project-frame --strict`. Run Windows desktop integration files one at a time against the appropriate bundled host per CI. Confirm all mapped rows green, with no red retries.
- [x] 9.2 [evidence] Capture the running Windows frame against both approved drawing sets, including hidden panels, missing rows, creation recovery and restored selection. Eight screenshots posted on owner item 536 (no web URL). Record the revision and check results → evidence/windows-frame.md
- [x] 9.3 [user] On Windows walk two projects and a linked worktree, switch with chats and terminals open, fold and reopen the project, hide panels and restart. Judge whether finding the right folder, returning to its tabs and recognizing waiting work feel clear and match the approved frame. Owner, item 536, 2026-12-18, release build: “Passes, go to PR”.
