# Tasks

## Test map

Every row is new behaviour and starts red. Tests count events and check the settings sent; none asserts elapsed time. Deadlines under test (the 150 s preparation timeout) use the fake clock. Tests read only fixtures they write themselves. `codex_hooks_test.dart` is new.

| Requirement | Scenario | Test file | Test name | State |
|---|---|---|---|---|
| codex-sessions → Codex session settings apply only when both peers support them | Older desktop with a newer host | `packages/host_protocol/test/hello_test.dart`; `packages/host/test/it/codex_test.dart` | a desktop without codex-session-settings gets today's thread params, no private TEMP, no preparation and no settings or hook events, even with Permissions, model and effort set | red |
| codex-sessions → Codex session settings apply only when both peers support them | Newer desktop with an older host | `packages/host_protocol/test/hello_test.dart`; `packages/desktop/test/codex_agent_test.dart` | legacy settings opens Send; unnegotiated details and session lines are ignored | green |
| agent-sessions → A chat shows the settings it started with | Negotiated Codex chat | `packages/desktop/test/codex_agent_test.dart` | verified level, folder and sandbox, reported model, and requested or Codex-default effort | green |
| codex-sessions → Codex session settings apply only when both peers support them | Both peers support it | `packages/host_protocol/test/hello_test.dart` | both peers advertising codex-session-settings negotiate it | green |
| codex-sessions → Codex permissions come from the profile | Settings shown before Send opens | `packages/desktop/test/codex_agent_test.dart`; `packages/host/test/it/codex_test.dart` | an idle state alone cannot open Send | green |
| codex-sessions → Codex permissions come from the profile | Continue shows settings after restoration | `packages/desktop/test/codex_agent_test.dart`; `packages/host/test/it/codex_test.dart` | under held credit the report arrives after restored history; the new desktop channel waits for it | green |
| codex-sessions → Codex permissions come from the profile | Restoration fails after valid settings | `packages/host/test/it/codex_test.dart`; `packages/desktop/test/codex_agent_test.dart` | invalid history suppresses the report; a channel without verified settings cannot enable Send | green |
| codex-sessions → Codex permissions come from the profile | Continue after a run with other permissions | `packages/desktop/test/codex_agent_test.dart` | old Accept edits settings and hook state are cleared; the restored Ask run shows its own model and default effort | green |
| codex-sessions → Codex permissions come from the profile | Ask | `packages/host/test/agent/codex_driver_test.dart` | Ask sends read-only, on-request, reviewer user | red |
| codex-sessions → Codex permissions come from the profile | Default profile starts with full access | `packages/host/test/agent/codex_driver_test.dart`; `packages/host/test/it/codex_test.dart` | unset Permissions with the initial all-agents level sends danger-full-access, never, reviewer user and shows "Full access" | red |
| codex-sessions → Codex permissions come from the profile | Unset profile follows the current all-agents level | `packages/host/test/it/codex_test.dart`; `packages/host/test/it/agent_continue_test.dart` | Start inherits Ask; Continue inherits Accept edits after a global change | red |
| codex-sessions → Codex permissions come from the profile | Profile overrides the all-agents level | `packages/host/test/it/codex_test.dart`; `packages/host/test/it/agent_continue_test.dart` | explicit Ask wins over all-agents Full access on Start and Continue | red |
| codex-sessions → Codex Settings reports how Permissions will be applied | Settings reports inherited or overridden permissions | `packages/host/test/it/codex_profiles_test.dart`; `packages/desktop/test/settings_test.dart` | inherited Ask and overridden Accept edits; matching launch/list fingerprints on Start and Continue | green |
| codex-sessions → Codex Settings reports how Permissions will be applied | Settings with an older peer | `packages/host/test/it/codex_profiles_test.dart`; `packages/desktop/test/settings_test.dart` | legacy host snapshot status and fingerprint remain distinct; unnegotiated desktop fields remain disabled | green |
| settings-window → Each profile row shows how its permissions are decided | Rows of each agent | `packages/desktop/test/settings_test.dart` | row fallback and host status agree with runtime capabilities | green |
| settings-window → The level picker shows what each agent will do | Choose Accept edits | `packages/desktop/test/settings_test.dart`; `packages/host/test/it/codex_profiles_test.dart` | picker displays Codex's negotiated level and mutation snapshots preserve overrides | green |
| settings-window → The level picker shows what each agent will do | A level OMP cannot do | `packages/desktop/test/settings_test.dart` | OMP substitution remains independent of Codex capability | green |
| settings-window → The profile form edits a profile's launch and settings | Codex fields available with negotiation | `packages/desktop/test/settings_test.dart`; `packages/host/test/it/codex_profiles_test.dart` | negotiated permission and model controls reuse the existing form and persisted profile fields | green |
| agent-runtimes → An agent that cannot do a level uses the nearest stricter one | Codex levels not applied by Kumiko | `packages/host/test/it/codex_profiles_test.dart` | without negotiation and with global Ask, no effective Codex level is reported or applied | red |
| agent-runtimes → An agent that cannot do a level uses the nearest stricter one | Negotiated Codex rejects the effective level | `packages/host/test/it/codex_test.dart` | an auto-review refusal reports the effective level and provider reason without retry | red |
| agent-runtimes → Arguments never set what Kumiko manages | Codex managed overrides are gated | `packages/host/test/it/codex_profiles_test.dart`; `packages/desktop/test/settings_test.dart` | negotiated list, save, Start and Continue detect conflicts without rewriting stored argv | green |
| agent-runtimes → A managed argument is matched with the value it takes | Codex hook override is not managed | `packages/host/test/it/codex_test.dart`; `packages/desktop/test/settings_test.dart` | the user override passes unchanged and remains after removal of a managed option | green |
| agent-runtimes → A managed argument is matched with the value it takes | Codex model override is managed | `packages/domain/test/runtime_profile_test.dart`; `packages/host/test/it/codex_profiles_test.dart` | exact spans in argv; quoted and escaped TOML keys are matched, values aren't | green |
| codex-sessions → Codex permissions come from the profile | Accept edits | `packages/host/test/agent/codex_driver_test.dart` | Accept edits sends workspace-write, on-request, reviewer user and explicit network false; reject a true response | red |
| codex-sessions → Codex permissions come from the profile | Continue keeps workspace sandbox network access off | `packages/host/test/agent/codex_driver_test.dart`; `packages/host/test/it/agent_continue_test.dart`; `packages/desktop/test/codex_agent_test.dart` | Start and resume send network false with or without private tool config; refuse true, absent or malformed answers before ready; verified workspace-write line shows network off | red |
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
| codex-sessions → Codex model and effort come from the profile | Codex reports an effort outside Kumiko's profile choices | `packages/host/test/agent/codex_driver_test.dart`; `packages/desktop/test/codex_agent_test.dart` | with no override, default `minimal` is displayed and Send opens | red |
| codex-sessions → Codex model and effort come from the profile | Profile saved before effort existed | `packages/host/test/it/codex_profiles_test.dart` | a profile without the effort field sends no effort | red |
| codex-sessions → Codex model and effort come from the profile | Continue with an effort different from the thread default | `packages/host/test/it/agent_continue_test.dart` | Continue sends the profile effort on each turn, not the thread default | red |
| codex-sessions → Codex model and effort come from the profile | Continue with a model Codex refuses | `packages/host/test/it/agent_continue_test.dart` | a resume error for the model fails Continue naming the model | red |
| codex-sessions → Codex model and effort come from the profile | Profile edited during a session | `packages/host/test/it/codex_profiles_test.dart` | editing the profile mid-session leaves that session's snapshot unchanged | red |
| codex-sessions → Codex model and effort come from the profile | Unknown model or effort | `packages/host/test/it/codex_test.dart` | Codex's error for an unknown model or effort reaches the pane as the start or turn failure | red |
| codex-sessions → A sandboxed Codex session has its own small temporary folder | Accept edits session | `packages/host/test/it/codex_test.dart` | Windows workspace-write replaces inherited and profile case variants of TEMP/TMP with a fresh unit folder | green |
| codex-sessions → A sandboxed Codex session has its own small temporary folder | POSIX does not use a private folder | `packages/host/test/it/codex_test.dart` | workspace-write launch on POSIX preserves the launch environment and creates no private folder | POSIX CI pending |
| codex-sessions → A sandboxed Codex session has its own small temporary folder | Full access session | `packages/host/test/it/codex_test.dart` | a full-access launch keeps the inherited TEMP and creates no folder | green |
| codex-sessions → A sandboxed Codex session has its own small temporary folder | Session closed | `packages/host/test/it/codex_test.dart` | closing a settled unit queues background reclamation; wait on filesystem deletion | green |
| codex-sessions → A sandboxed Codex session has its own small temporary folder | Folder cannot be removed at close | `packages/host/test/it/codex_test.dart` | close reclamation and a real access-denied child retried on consecutive starts without restricting the workspace | green |
| codex-sessions → A sandboxed Codex session has its own small temporary folder | Link inside the folder | `packages/host/test/it/codex_test.dart` | closing a unit removes a child junction without touching its target | green |
| codex-sessions → A sandboxed Codex session has its own small temporary folder | Spawn fails with its identity unconfirmed | `packages/host/test/it/codex_test.dart` | injected unconfirmed spawn retains the unresolved row and folder | green |
| codex-sessions → A sandboxed Codex session has its own small temporary folder | Spawn fails cleanly and the folder cannot be removed | `packages/host/test/it/codex_test.dart` | clean spawn failure commits row removal; the shared worker's denied-removal logging and retry are covered separately | green |
| codex-sessions → A sandboxed Codex session has its own small temporary folder | The private root is unsafe at creation | `packages/host/test/it/codex_test.dart` | a root junction refuses launch before the App Server spawns | green |
| codex-sessions → A sandboxed Codex session has its own small temporary folder | Another profile owns the folder | `packages/host/test/it/codex_test.dart` | two profiles never sweep each other; a mismatched marker refuses cleanup | green |
| codex-sessions → A sandboxed Codex session has its own small temporary folder | Folder cannot be created | `packages/host/test/it/codex_test.dart` | occupied unit name refuses before spawn and leaves the pre-existing directory | green |
| codex-sessions → A sandboxed Codex session has its own small temporary folder | Host died with folders left | `packages/host/test/it/codex_test.dart` | restart sweeps recognized no-row folders and continues past inaccessible content | green |
| codex-sessions → A sandboxed Codex session has its own small temporary folder | Unit cleanup unresolved after a host death | `packages/host/test/it/codex_test.dart` | without prior job attestation, unresolved folders survive restart and Retry; Confirm permits later sweep | green |
| codex-sessions → A sandboxed Codex session has its own small temporary folder | Folder replaced by a link | `packages/host/test/it/codex_test.dart` | startup sweep removes a unit junction without touching its target | green |
| codex-sessions → Kumiko prepares the Codex sandbox before the first prompt | Prepared before the prompt | `packages/host/test/agent/codex_preparation_test.dart`; `packages/host/test/it/codex_test.dart` | exactly one bounded command with the system executable and session sandbox, no model request | transport green; POSIX CI pending |
| codex-sessions → Kumiko prepares the Codex sandbox before the first prompt | Windows omits preparation | `packages/host/test/it/codex_test.dart` | Windows starts send no command or preparation event; the user prompt completes | green |
| codex-sessions → Kumiko prepares the Codex sandbox before the first prompt | Prompt sent during preparation | `packages/host/test/agent/codex_preparation_test.dart` | preparation uses one native slot; prompt and Stop use remaining slots or are refused atomically at capacity | green |
| codex-sessions → Kumiko prepares the Codex sandbox before the first prompt | Preparation skipped as busy | `packages/host/test/agent/codex_preparation_test.dart` | more than eight pending or writer refusal results in no attempted command or retry | green |
| codex-sessions → Kumiko prepares the Codex sandbox before the first prompt | Full access needs no preparation | `packages/host/test/it/codex_test.dart` | a full-access start sends no command or preparation event | green |
| codex-sessions → Kumiko prepares the Codex sandbox before the first prompt | Preparation fails or does not answer | `packages/host/test/agent/codex_preparation_test.dart` | nonzero exit and remote errors report a reason; the explicit deadline reports not answered and drops the late response | green |
| codex-sessions → Kumiko prepares the Codex sandbox before the first prompt | System executable missing | `packages/host/test/agent/codex_preparation_test.dart` | no verified executable: skip with a reason, without sending a request | green |
| codex-sessions → Kumiko prepares the Codex sandbox before the first prompt | Continue | `packages/host/test/it/codex_test.dart` | Continue sends no preparation | green |
| codex-sessions → Codex hook runs are shown with their durations | Hooks before the first answer | `packages/host/test/agent/codex_hooks_test.dart`; `packages/host/test/it/codex_test.dart` | early hooks wait for the root; Start emits separate typed hook snapshots with both durations | green |
| codex-sessions → Codex hook runs are shown with their durations | Hook still running | `packages/host/test/agent/codex_hooks_test.dart`; `packages/desktop/test/codex_agent_test.dart` | a started hook is projected as running with its event | host green; desktop pending |
| codex-sessions → Codex hook runs are shown with their durations | Turn hook before the turn is acknowledged | `packages/host/test/agent/codex_hooks_test.dart` | the shared early buffer holds it and applies only the acknowledged turn | green |
| codex-sessions → Codex hook runs are shown with their durations | Turn refused with hooks waiting | `packages/host/test/agent/codex_hooks_test.dart` | drops held turn hooks while preserving the session group | green |
| codex-sessions → Codex hook runs are shown with their durations | Session start hook belongs to the session group | `packages/host/test/agent/codex_hooks_test.dart`; `packages/host/test/it/codex_test.dart` | first-turn ID does not change sessionStart grouping; failed Continue emits no snapshot | green |
| codex-sessions → Codex hook runs are shown with their durations | New turn without hooks | `packages/host/test/agent/codex_hooks_test.dart` | sent turn clears previous turn and leaves session group intact | green |
| codex-sessions → Codex hook runs are shown with their durations | Late completion of an earlier turn's hook | `packages/host/test/agent/codex_hooks_test.dart` | nonmatching turn notices do not enter the current group | green |
| codex-sessions → Codex hook runs are shown with their durations | Hook failed | `packages/host/test/agent/codex_hooks_test.dart`; `packages/desktop/test/codex_agent_test.dart` | failed hook projects its status and bounded message | host green; desktop pending |
| codex-sessions → Codex hook runs are shown with their durations | Completion arrives twice or before its start | `packages/host/test/agent/codex_hooks_test.dart` | duplicate and late starts cannot regress stored terminal state | green |
| codex-sessions → Codex hook runs are shown with their durations | Late start after the run was evicted | `packages/host/test/agent/codex_hooks_test.dart` | after 33 completions an evicted run can reappear, at most 16 shown | green |
| codex-sessions → Codex hook runs are shown with their durations | Seventeen running hooks | `packages/host/test/agent/codex_hooks_test.dart` | 17 running: 16 shown, omitted 1 | green |
| codex-sessions → Codex hook runs are shown with their durations | Hook completes after its turn ended | `packages/host/test/agent/codex_hooks_test.dart` | the latest ended turn still receives hook completions until the next prompt | green |
| codex-sessions → Codex hook runs are shown with their durations | More hooks than shown | `packages/host/test/agent/codex_hooks_test.dart` | omitted count subtracts shown runs and saturates at 256 identities | green |
| codex-sessions → Codex hook runs are shown with their durations | Malformed hook notification | `packages/host/test/agent/codex_hooks_test.dart`; `packages/host/test/it/codex_test.dart` | missing IDs, missing turn for Stop/submit, and overlong IDs are dropped; one diagnostic | green |
| codex-sessions → Kumiko adds no setting that turns off Codex hooks | User's hooks stay on | `packages/host/test/it/codex_test.dart` | launch argv and thread config carry no hooks key | green |
| codex-sessions → Kumiko adds no setting that turns off Codex hooks | User's own hooks argument | `packages/host/test/it/codex_test.dart` | user-supplied `-c features.hooks=false` passes unchanged and in order | green |

## 1. Check the dependencies and the assumptions

- [x] 1.1 Confirm `project-frame`, `per-agent-default-profiles` and `profile-settings` are merged on main and merge `origin/main` into this branch; verify with `git log origin/main --oneline` naming each change's archive commit.
- [x] 1.2 Verify A4: read `profile-settings`' archived spec and `RuntimeProfileDefinition` on main and confirm Permissions, Model and Reasoning effort exist, unset for older profiles, with the built-in Codex profile starting at effort `medium`. A difference is design drift: stop and amend D1 and D2 first. Record the result in design.md's A4 line.
- [x] 1.3 [evidence] Run the gaming check before using real Codex 0.179.0 on Windows. Use normal sign-in, tiny prompts and scratch under `%TEMP%\kumiko-codex-session-speed`. Record bounded preparation acceptance or rejection, full-access Start and turn, hook thread/turn attribution, and the explicit network-disabled workspace sandbox on Start and Continue. Do not edit Codex config or hooks. Distinguish observations from unmeasured latency and executable resolution → evidence/assumptions.md
- [x] 1.4 Verify A6: read the Codex 0.166.0 app-server schema (`codex app-server generate-json-schema` from that release if available, else its changelog) for how unknown thread and turn parameters are handled, and record the result in design.md's A6 line. D1's comparison covers either answer, so only D8's wording depends on it.

## 2. Roadmap

- [x] 2.1 Add M2-F4 to `openspec/roadmap.md` under Tracked follow-up: this change, with the prepared spare Codex process as a conditional follow-up change built only if the acceptance run (10.4) shows the start is still too long. Add a Later entry for launching `claude.exe` directly (report technique 8). Verify both lines are present and `mise run check` still passes.

## 3. Capability and messages

- [x] 3.1 Write failing tests in `hello_test.dart` and `codex_messages_test.dart`: capability negotiation in both upgrade orders; optional Codex details in `AgentRunSettings`, `codexThread` application; `hookLines` and `preparation` events (model label 128 characters, preparation reason 512 bytes, truncated with an ellipsis).
- [x] 3.2 Add `Capability.codexSessionSettings`, the negotiated `AgentRunSettings` additions and new hook and preparation events without a version bump. Write C7 as the capability doc comment. Verify 3.1's tests and `mise run test:host_protocol`.

## 4. Permissions and the settings check

- [x] 4.1 Write failing driver and integration tests for every row of "Codex permissions come from the profile", using the fake app-server's start and resume answers.
- [x] 4.2 Map Permissions to thread parameters in `CodexRuntimeDriver` and add `_checkSettings`: cwd string equality, sandbox type per mode, networkAccess, writableRoots (at most 4, exact cwd only, no filesystem work), excludeTmpdirEnvVar, approval and reviewer (guardian_subagent equals auto_review); run it before root publication and `onCreated` on Start and before history on Continue, failing closed. Write C1 as the doc comment on `CodexRuntimeDriver` and C2 on `CodexRuntimeDriver._checkSettings`. Verify 4.1's tests pass.
- [x] 4.3 Use one verified `runSettings` event for negotiated Codex, after Start validation or successful Continue restoration. Suppress the generic pre-restore event for this path. Thread the capability through connection dispatch, launch capture and the shared resolver; verify the settings ordering and failure rows, then run `mise run test:host`.

## 5. Model and effort

- [x] 5.1 Write failing tests for every row of "Codex model and effort come from the profile".
- [x] 5.2 Snapshot model, effort and Permissions per session; send model on thread start and resume and effort on each `turn/start`; report requested effort, or the thread's reported effort as Codex default, or none. Verify 5.1's tests pass.

## 6. Private TEMP

- [x] 6.0 [evidence] Verify private TEMP writes, ancestor ACLs, job membership and exit on termination; report restricted-directory removal failure and record the owner-approved leftovers policy (2026-12-20, item 583) → evidence/assumptions.md

- [x] 6.1 Cover Windows private TEMP launch and reclamation, actual access-denied restart retries, and clean and unconfirmed spawn outcomes. The initial Windows Accept edits launch test failed before implementation. `test/store/ledger_removal_test.dart` proves no notification on rollback. POSIX launch assertions run in three-platform CI.
- [x] 6.2 Verify the Windows owner-only temp root with a bounded contained helper. Create after the pending row, reclaim from committed deletion or startup under the profile lock, and preserve unresolved units. A profile-local existence hint avoids spawning a startup helper for profiles that have never used private TEMP, without authorizing any cleanup. Windows `mise run test:host`: 1,564 passed, 33 skipped.

## 7. Sandbox preparation

- [x] 7.1 Exercise the admitted bounded command red first, then test 32-request capacity, writer saturation, skipped-busy above eight, native errors, explicit 150 s deadline, and late/closed transport handling. The integration case covers actual platform selection; Linux/macOS await CI.
- [x] 7.2 Send one `command/exec` after verified settings on Linux/macOS eligible Start, through ordinary native admission. No preparation on Windows, Full access or Continue. Verified 99 driver/client/preparation cases plus 8 Windows integration cases.

## 8. Hook timings

- [x] 8.1 Run the hook API and driver tests red first. Exercise native hook notification shape, both correlation waits, refusal, late/duplicate updates, eviction, saturation, negotiation and preservation of user hook arguments.
- [x] 8.2 Implement C6 on `CodexHookLines`; share the early reservation with transcript/approval correlation and coalesce snapshots across relay waits. The hook requirement explicitly keeps them outside transcript items (C5). Hook, preparation, driver, native Start/Continue and wire codec tests passed on Windows.

## 9. Desktop

- [x] 9.1 Observed red chat cases for disabled negotiation and missing verified labels, and red Settings cases for inherited Codex permissions.
- [x] 9.2 Scope Send and status lines to the current channel; show verified folder and sandbox, reported model, and requested or Codex-default effort in the existing settings entry. Verified `mise run test:desktop`: 715 passed.
- [x] 9.3 Scope list and mutation replies to negotiation and the shared resolver and fingerprint. Match exact managed spans and TOML keys, preserve hooks and unrelated argv, and refuse conflicts before Start and Continue spawn. Verified `codex_profiles_test.dart`, `runtime_profile_test.dart` and `settings_test.dart`.

## 10. Check the whole change on Windows

- [x] 10.1 Run `mise run check` and `mise run test:host` (gaming-check first); both passed on Windows. Host: 1,586 passed, 33 skipped.
- [x] 10.2 Run `openspec validate codex-session-speed --strict`; it passes.
- [x] 10.3 [evidence] Capture the Windows settings and hook lines, including omitted count, no Windows preparation line, and Send held until verified settings. Run two successive Accept edits sessions, measure the first sandboxed command with private `TEMP`, verify the root and namespace ACLs afterwards, and record cleanup of ordinary sandbox-created files and logging/retry for inaccessible directories. Report the measurement boundaries, not a timing gate. Coordinator posted the images on item 583 on 2026-12-20 → evidence/windows-codex-session.md
- [x] 10.4 [user] Owner accepted the Windows CI bundle walk on item 583 and approved the prepared-spare follow-up under M2-F4 as a separate change after merge. The exact-prompt comparison, reported settings, hook durations, and measurement boundaries are recorded in `evidence/windows-codex-session.md`; item 539 contains the closed baseline report.

## Workflow follow-up

- As requested by the owner after the Windows walk, archive on the feature branch before opening the pull request. The archive syncs the `codex-sessions`, `agent-runtimes`, `agent-sessions` and `settings-window` deltas.
