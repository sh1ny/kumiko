# Tasks

## Test map

Every row is new behaviour and starts red. Tests count events and check the settings sent; none asserts elapsed time. Deadlines under test (the 150 s preparation timeout) use the fake clock. Tests read only fixtures they write themselves. `codex_hooks_test.dart` is new.

| Requirement | Scenario | Test file | Test name | State |
|---|---|---|---|---|
| codex-sessions → Codex session settings apply only when both peers support them | Older desktop with a newer host | `packages/host_protocol/test/hello_test.dart`; `packages/host/test/it/codex_test.dart` | a desktop without codex-session-settings gets today's thread params, no private TEMP, no preparation and no settings or hook events, even with Permissions, model and effort set | red |
| codex-sessions → Codex session settings apply only when both peers support them | Newer desktop with an older host | `packages/host_protocol/test/hello_test.dart`; `packages/desktop/test/codex_agent_test.dart` | a host without the capability: Start and Continue behave as before and the pane shows no settings, hook or preparation line | red |
| codex-sessions → Codex session settings apply only when both peers support them | Both peers support it | `packages/host_protocol/test/hello_test.dart` | both peers advertising codex-session-settings negotiate it | red |
| codex-sessions → Codex permissions come from the profile | Settings shown before Send opens | `packages/desktop/test/codex_agent_test.dart`; `packages/host/test/it/codex_test.dart` | Idle before any event: Send stays off until the Start result's codexSettings is shown; a negotiated Start result without codexSettings fails the start | red |
| codex-sessions → Codex permissions come from the profile | Continue shows settings after restoration | `packages/desktop/test/codex_agent_test.dart`; `packages/host/test/it/agent_continue_test.dart` | Continue under held credit: Send stays off until the first ready state carries codexSettings for the run | red |
| codex-sessions → Codex permissions come from the profile | Restoration fails after valid settings | `packages/host/test/it/agent_continue_test.dart`; `packages/desktop/test/codex_agent_test.dart` | resume answer passes the check, history then fails: no settings sent, Send never opens | red |
| codex-sessions → Codex permissions come from the profile | Continue after a run with other permissions | `packages/desktop/test/codex_agent_test.dart` | an "Ask" line is replaced by "Full access" from the restored run's first ready state | red |
| codex-sessions → Codex permissions come from the profile | Ask | `packages/host/test/agent/codex_driver_test.dart` | Ask sends read-only, on-request, reviewer user | red |
| codex-sessions → Codex permissions come from the profile | Default profile starts with full access | `packages/host/test/agent/codex_driver_test.dart`; `packages/host/test/it/codex_test.dart` | unset Permissions sends danger-full-access, never, reviewer user and shows "Full access" | red |
| codex-sessions → Codex permissions come from the profile | Accept edits | `packages/host/test/agent/codex_driver_test.dart` | Accept edits sends workspace-write, on-request, reviewer user | red |
| codex-sessions → Codex permissions come from the profile | Approve for me | `packages/host/test/agent/codex_driver_test.dart` | Approve for me sends reviewer auto_review; guardian_subagent in the answer counts as auto_review | red |
| codex-sessions → Codex permissions come from the profile | Continue uses the profile's current value | `packages/host/test/it/agent_continue_test.dart` | Continue sends the profile's current Permissions, not the earlier run's | red |
| codex-sessions → Codex permissions come from the profile | Codex reports other permissions than sent | `packages/host/test/agent/codex_driver_test.dart`; `packages/host/test/it/codex_test.dart` | a start answer with another sandbox, approval or reviewer refuses the start and the process is settled or reported unresolved | red |
| codex-sessions → Codex permissions come from the profile | Continue reports other permissions than sent | `packages/host/test/agent/codex_driver_test.dart`; `packages/host/test/it/agent_continue_test.dart` | a resume answer with other permissions fails Continue before history | red |
| codex-sessions → Codex permissions come from the profile | Codex reports a sandbox Kumiko cannot compare | `packages/host/test/agent/codex_driver_test.dart` | externalSandbox, granular approval, networkAccess true or excludeTmpdirEnvVar true fail closed | red |
| codex-sessions → Codex permissions come from the profile | Continue answer lacks settings | `packages/host/test/agent/codex_driver_test.dart`; `packages/host/test/it/agent_continue_test.dart` | a resume answer missing sandbox, approvalPolicy, approvalsReviewer or cwd fails Continue | red |
| codex-sessions → Codex permissions come from the profile | History fails after valid settings | `packages/host/test/it/agent_continue_test.dart` | valid resume settings then a history failure: Continue fails and the grant is revoked | red |
| codex-sessions → Codex permissions come from the profile | Rejected start whose process does not end | `packages/host/test/it/codex_test.dart` | refused start whose process ignores the stop: unit reported unresolved, no session row published | red |
| codex-sessions → Codex permissions come from the profile | Codex reports another working folder | `packages/host/test/agent/codex_driver_test.dart`; `packages/host/test/it/agent_continue_test.dart` | an answer cwd that differs from the sent string refuses Start and Continue with both folders named, empty writableRoots included | red |
| codex-sessions → Codex permissions come from the profile | Codex reports another writable root | `packages/host/test/agent/codex_driver_test.dart` | writableRoots other than the exact sent cwd, another spelling or a fifth entry, refuse with no filesystem call | red |
| codex-sessions → Codex permissions come from the profile | Codex refuses a value | `packages/host/test/it/codex_test.dart` | a JSON-RPC error on thread/start names the refused setting in the start failure | red |
| codex-sessions → Codex model and effort come from the profile | Built-in profile | `packages/host/test/agent/codex_driver_test.dart`; `packages/host/test/it/codex_test.dart` | the unedited built-in sends effort medium and no model and shows medium as requested | red |
| codex-sessions → Codex model and effort come from the profile | Edited built-in profile | `packages/host/test/it/codex_profiles_test.dart` | an edited built-in sends its edited model and effort on Start and Continue | red |
| codex-sessions → Codex model and effort come from the profile | No effort anywhere | `packages/host/test/agent/codex_driver_test.dart`; `packages/desktop/test/codex_agent_test.dart` | unset effort and no reasoningEffort: no turn effort sent, no effort shown | red |
| codex-sessions → Codex model and effort come from the profile | Profile names a model | `packages/host/test/agent/codex_driver_test.dart` | a profile model is sent on thread start and resume and shown | red |
| codex-sessions → Codex model and effort come from the profile | Profile sets no effort | `packages/host/test/agent/codex_driver_test.dart`; `packages/desktop/test/codex_agent_test.dart` | unset effort sends none and shows the thread's reported effort as Codex default | red |
| codex-sessions → Codex model and effort come from the profile | Profile saved before effort existed | `packages/host/test/it/codex_profiles_test.dart` | a profile without the effort field sends no effort | red |
| codex-sessions → Codex model and effort come from the profile | Continue with an effort different from the thread default | `packages/host/test/it/agent_continue_test.dart` | Continue sends the profile effort on each turn, not the thread default | red |
| codex-sessions → Codex model and effort come from the profile | Continue with a model Codex refuses | `packages/host/test/it/agent_continue_test.dart` | a resume error for the model fails Continue naming the model | red |
| codex-sessions → Codex model and effort come from the profile | Profile edited during a session | `packages/host/test/it/codex_profiles_test.dart` | editing the profile mid-session leaves that session's snapshot unchanged | red |
| codex-sessions → Codex model and effort come from the profile | Unknown model or effort | `packages/host/test/it/codex_test.dart` | Codex's error for an unknown model or effort reaches the pane as the start or turn failure | red |
| codex-sessions → A sandboxed Codex session has its own small temporary folder | Accept edits session | `packages/host/test/it/codex_test.dart` | a workspace-write launch sets TEMP and TMP to an empty unit folder under codex-temp | red |
| codex-sessions → A sandboxed Codex session has its own small temporary folder | Full access session | `packages/host/test/it/codex_test.dart` | a full-access launch keeps the inherited TEMP and creates no folder | red |
| codex-sessions → A sandboxed Codex session has its own small temporary folder | Session closed | `packages/host/test/it/ledger_test.dart` | closing a settled unit queues its folder for background deletion and the folder is gone once the worker reports done | red |
| codex-sessions → A sandboxed Codex session has its own small temporary folder | Folder cannot be removed at close | `packages/host/test/it/ledger_test.dart` | a held file in the folder: deletion fails, diagnostics name it, the next start retries | red |
| codex-sessions → A sandboxed Codex session has its own small temporary folder | Link inside the folder | `packages/host/test/it/ledger_test.dart` | a link inside the folder is removed without touching its target | red |
| codex-sessions → A sandboxed Codex session has its own small temporary folder | Spawn fails with its identity unconfirmed | `packages/host/test/it/spawn_identity_test.dart` | an unconfirmed spawn leaves the unit unresolved and its folder in place | red |
| codex-sessions → A sandboxed Codex session has its own small temporary folder | Spawn fails cleanly and the folder cannot be removed | `packages/host/test/it/spawn_identity_test.dart` | a clean spawn failure deletes the row, a failed folder delete is reported and retried at the next start | red |
| codex-sessions → A sandboxed Codex session has its own small temporary folder | Parent folder is a link at creation | `packages/host/test/it/ledger_test.dart` | a codex-temp that is a link refuses the launch before spawn | red |
| codex-sessions → A sandboxed Codex session has its own small temporary folder | Folder cannot be created | `packages/host/test/it/ledger_test.dart` | an exclusive create failure fails the start before spawn with no folder left | red |
| codex-sessions → A sandboxed Codex session has its own small temporary folder | Host died with folders left | `packages/host/test/it/reconcile_test.dart` | the start-time sweep deletes folders of units with no row | red |
| codex-sessions → A sandboxed Codex session has its own small temporary folder | Unit cleanup unresolved after a host death | `packages/host/test/it/reconcile_test.dart` | folders of unresolved units survive the sweep | red |
| codex-sessions → A sandboxed Codex session has its own small temporary folder | Folder replaced by a link | `packages/host/test/it/ledger_test.dart` | a unit folder replaced by a link is unlinked, not followed | red |
| codex-sessions → Kumiko prepares the Codex sandbox before the first prompt | Prepared before the prompt | `packages/host/test/agent/codex_driver_test.dart`; `packages/host/test/it/codex_test.dart` | one command/exec with the verified executable, kumiko-prepare, 120000 ms and 4096 bytes, no model request | red |
| codex-sessions → Kumiko prepares the Codex sandbox before the first prompt | Prompt sent during preparation | `packages/host/test/agent/codex_client_test.dart`; `packages/host/test/agent/codex_driver_test.dart` | with preparation outstanding, at 31 other pending requests a prompt and an interruption batch are refused busy as without it; with room they are admitted at once | red |
| codex-sessions → Kumiko prepares the Codex sandbox before the first prompt | Preparation skipped as busy | `packages/host/test/agent/codex_client_test.dart`; `packages/host/test/agent/codex_driver_test.dart` | more than 8 pending, or admission or writer refusal: no command/exec, a skipped-busy event, no retry | red |
| codex-sessions → Kumiko prepares the Codex sandbox before the first prompt | Full access needs no preparation | `packages/host/test/agent/codex_driver_test.dart` | a full-access start sends no command/exec | red |
| codex-sessions → Kumiko prepares the Codex sandbox before the first prompt | Preparation fails or does not answer | `packages/host/test/agent/codex_driver_test.dart` | a nonzero exit shows the bounded reason; the fake clock firing the 150 s timeout shows not answered and frees the slot | red |
| codex-sessions → Kumiko prepares the Codex sandbox before the first prompt | System executable missing | `packages/host/test/agent/codex_driver_test.dart` | no verified executable: preparation skipped with a reason, no request sent | red |
| codex-sessions → Kumiko prepares the Codex sandbox before the first prompt | Continue | `packages/host/test/it/agent_continue_test.dart` | Continue sends no preparation | red |
| codex-sessions → Codex hook runs are shown with their durations | Hooks before the first answer | `packages/host/test/agent/codex_hooks_test.dart`; `packages/host/test/agent/codex_driver_test.dart` | hook notifications before the thread answer wait in the early buffer and appear after it | red |
| codex-sessions → Codex hook runs are shown with their durations | Hook still running | `packages/host/test/agent/codex_hooks_test.dart`; `packages/desktop/test/codex_agent_test.dart` | a started hook shows as running with its event | red |
| codex-sessions → Codex hook runs are shown with their durations | Turn hook before the turn is acknowledged | `packages/host/test/agent/codex_hooks_test.dart`; `packages/host/test/agent/codex_driver_test.dart` | a turn hook before the turn/start answer is held and attached to that turn | red |
| codex-sessions → Codex hook runs are shown with their durations | Turn refused with hooks waiting | `packages/host/test/agent/codex_hooks_test.dart`; `packages/host/test/agent/codex_driver_test.dart` | a refused turn/start drops its held hooks | red |
| codex-sessions → Codex hook runs are shown with their durations | Session start hook before any prompt | `packages/host/test/agent/codex_hooks_test.dart` | sessionStart lands in the turnless group | red |
| codex-sessions → Codex hook runs are shown with their durations | New turn without hooks | `packages/host/test/agent/codex_hooks_test.dart` | each sent turn/start empties the turn group and its line | red |
| codex-sessions → Codex hook runs are shown with their durations | Late completion of an earlier turn's hook | `packages/host/test/agent/codex_hooks_test.dart` | a completion for an older turn does not change the current group | red |
| codex-sessions → Codex hook runs are shown with their durations | Hook failed | `packages/host/test/agent/codex_hooks_test.dart`; `packages/desktop/test/codex_agent_test.dart` | a failed hook shows failed with its bounded status message | red |
| codex-sessions → Codex hook runs are shown with their durations | Completion arrives twice or before its start | `packages/host/test/agent/codex_hooks_test.dart` | duplicate completion ignored; completion before start stores completed; a stored terminal run never returns to running | red |
| codex-sessions → Codex hook runs are shown with their durations | Late start after the run was evicted | `packages/host/test/agent/codex_hooks_test.dart` | after 33 completed runs a late start for the first may show it running; at most 16 shown | red |
| codex-sessions → Codex hook runs are shown with their durations | Seventeen running hooks | `packages/host/test/agent/codex_hooks_test.dart` | 17 running: 16 shown, omitted 1 | red |
| codex-sessions → Codex hook runs are shown with their durations | Hook completes after its turn ended | `packages/host/test/agent/codex_hooks_test.dart`; `packages/host/test/agent/codex_driver_test.dart` | a completion after the turn ends and before the next prompt updates the turn group | red |
| codex-sessions → Codex hook runs are shown with their durations | More hooks than shown | `packages/host/test/agent/codex_hooks_test.dart` | 33 completed: 16 shown, omitted 17; past 256 identities omitted shows 256+ | red |
| codex-sessions → Codex hook runs are shown with their durations | Malformed hook notification | `packages/host/test/agent/codex_hooks_test.dart` | a notification without run id or event is dropped with one bounded diagnostic | red |
| codex-sessions → Kumiko adds no setting that turns off Codex hooks | User's hooks stay on | `packages/host/test/it/codex_test.dart` | launch argv and thread config carry no hooks key | red |
| codex-sessions → Kumiko adds no setting that turns off Codex hooks | User's own hooks argument | `packages/host/test/it/codex_profiles_test.dart` | -c features.hooks=false in profile args passes unchanged and in order | red |

## 1. Check the dependencies and the assumptions

- [ ] 1.1 Confirm `project-frame`, `per-agent-default-profiles` and `profile-settings` are merged on main and rebase this branch onto it; verify with `git log main --oneline` naming each change's archive commit.
- [ ] 1.2 Verify A4: read `profile-settings`' archived spec and `RuntimeProfileDefinition` on main and confirm Permissions, Model and Reasoning effort exist, unset for older profiles, with the built-in Codex profile starting at effort `medium`. A difference is design drift: stop and amend D1 and D2 first. Record the result in design.md's A4 line.
- [ ] 1.3 [evidence] Verify A1, A3, A5, A7 and A8 on a real Codex 0.179.0 run: run `pwsh -NoProfile -File F:\Dev\Orca\Workspace\Mastermind\tools\gaming-check.ps1` first (exit 1: stop and wait). With the owner's normal sign-in, tiny prompts and scratch in `%TEMP%\kumiko-codex-session-speed`, drive `codex app-server` by hand: `command/exec` with a `workspace-write` policy in a new folder, then a thread's first sandboxed command there (A1); a `danger-full-access` thread with no sandbox setup (A3); hook notification `threadId` and `turnId` (A5); an absolute argv path not searched in `cwd` (A7); start and resume answers' `sandbox` variant, `writableRoots` and `cwd` (A8). Never change `~/.codex/config.toml` or `hooks.json`. A disproved assumption is design drift → evidence/assumptions.md
- [ ] 1.4 Verify A6: read the Codex 0.166.0 app-server schema (`codex app-server generate-json-schema` from that release if available, else its changelog) for how unknown thread and turn parameters are handled, and record the result in design.md's A6 line. D1's comparison covers either answer, so only D8's wording depends on it.

## 2. Roadmap

- [ ] 2.1 Add M2-F4 to `openspec/roadmap.md` under Tracked follow-up: this change, with the prepared spare Codex process as a conditional follow-up change built only if the acceptance run (10.4) shows the start is still too long. Add a Later entry for launching `claude.exe` directly (report technique 8). Verify both lines are present and `mise run check` still passes.

## 3. Capability and messages

- [ ] 3.1 Write failing tests in `hello_test.dart` and `codex_messages_test.dart`: `codex-session-settings` negotiation in both upgrade orders; `codexSettings` on `AgentStartResult` and `AgentStateParams` (bounded: model label 128 characters, reason 512 bytes, truncated with an ellipsis); `hookLines` and `preparation` events with their bounds. Rows: Older desktop with a newer host, Newer desktop with an older host, Both peers support it.
- [ ] 3.2 Add `Capability.codexSessionSettings`, the `codexSettings` fields and the new events in `packages/host_protocol`, with no version bump; write C7 as the doc comment on `Capability.codexSessionSettings`. Verify 3.1's tests pass and `mise run test:host_protocol` is green.

## 4. Permissions and the settings check

- [ ] 4.1 Write failing driver and integration tests for every row of "Codex permissions come from the profile", using the fake app-server's start and resume answers.
- [ ] 4.2 Map Permissions to thread parameters in `CodexRuntimeDriver` and add `_checkSettings`: cwd string equality, sandbox type per mode, networkAccess, writableRoots (at most 4, exact cwd only, no filesystem work), excludeTmpdirEnvVar, approval and reviewer (guardian_subagent equals auto_review); run it before root publication and `onCreated` on Start and before history on Continue, failing closed. Write C1 as the doc comment on `CodexRuntimeDriver` and C2 on `CodexRuntimeDriver._checkSettings`. Verify 4.1's tests pass.
- [ ] 4.3 Carry the checked settings in `AgentStartResult` and in the first `agent/state` after restoration on Continue, and only when the capability is negotiated. Verify the Settings shown before Send opens, Continue shows settings after restoration and Restoration fails after valid settings rows on the host side, then run `mise run test:host`.

## 5. Model and effort

- [ ] 5.1 Write failing tests for every row of "Codex model and effort come from the profile".
- [ ] 5.2 Snapshot model, effort and Permissions per session; send model on thread start and resume and effort on each `turn/start`; report requested effort, or the thread's reported effort as Codex default, or none. Verify 5.1's tests pass.

## 6. Private TEMP

- [ ] 6.1 Write failing tests for every row of "A sandboxed Codex session has its own small temporary folder", including the spawn-failure rows driven through the existing settlement outcomes.
- [ ] 6.2 Add the `privateTemp` launch flag to `UnitManager.launch`: confined creation under the real `codex-temp` after the pending row, exclusive unit folder, failure before spawn; link-safe background deletion for confirmed settled or no-row units only; the start-time sweep. Write C3 as the doc comment on `UnitManager`. Verify 6.1's tests pass and `mise run test:host` is green.

## 7. Sandbox preparation

- [ ] 7.1 Write failing tests for every row of "Kumiko prepares the Codex sandbox before the first prompt": the 32-request boundary with preparation outstanding (prompt, interruption batch, writer saturation), skipped as busy above 8 pending, and the 150 s timeout fired by the fake clock.
- [ ] 7.2 Send one `command/exec` after D1 passes for read-only and workspace-write Start only, through ordinary admission, with the verified system executable; emit one `preparation` event per state. Confirm C4 is stated in the preparation requirement ("SHALL NOT hold a prompt") and that the code admits prompts only through the native path. Verify 7.1's tests pass.

## 8. Hook timings

- [ ] 8.1 Write failing tests in the new `codex_hooks_test.dart` and the driver tests for every row of "Codex hook runs are shown with their durations" and "Kumiko adds no setting that turns off Codex hooks".
- [ ] 8.2 Add `CodexHookLines` in `packages/host/lib/src/agent/codex/codex_hooks.dart`: two groups, 32 stored runs, 256 counted identities, `omitted`, the turn group kept until the next sent turn, coalesced `hookLines` snapshots; the two correlation waits in the driver sharing the early buffer. Write C6 as the doc comment on `CodexHookLines`. Confirm C5 is stated in the hook requirement ("not as transcript items"). Verify 8.1's tests pass and launch argv carries no hooks key.

## 9. Desktop

- [ ] 9.1 Write failing tests in `codex_agent_test.dart` for the desktop rows: Send gated on the run's settings from the Start result or the first ready state, replacement on a new run, the settings, preparation and hook lines, and no lines without the capability.
- [ ] 9.2 Gate `canSend` for negotiated Codex runs and add the settings, preparation and hook lines to the pane. Verify 9.1's tests pass and `mise run test:desktop` is green.

## 10. Check the whole change on Windows

- [ ] 10.1 Run `mise run check` and `mise run test:host` (gaming-check first); both pass.
- [ ] 10.2 Run `openspec validate codex-session-speed --strict`; it passes.
- [ ] 10.3 [evidence] Capture the running Windows window: a Codex chat's settings line with full access, an accept-edits chat preparing its sandbox, hook lines with durations including an omitted count, and Send disabled until the settings line appears. Give the images to the coordinator for Itsaplan item 539 and record when they are posted → evidence/windows-codex-session.md
- [ ] 10.4 [user] Acceptance run: in a new worktree, run the same tiny prompt as the report and record the time to the first answer, the model, effort, sandbox, the hook durations Kumiko shows and the measurement's start and end points. Compare with the report's hooks-on Orca-like row (29.1 s) and give the time minus the shown hook durations as an estimate beside the hooks-off row (4.7 s). The owner approves the result and decides whether the prepared-spare follow-up under M2-F4 is built. Record it on item 539.

## Workflow follow-up

- Archive the change after the pull request is ready; the archive syncs the `codex-sessions` delta into the main spec.
