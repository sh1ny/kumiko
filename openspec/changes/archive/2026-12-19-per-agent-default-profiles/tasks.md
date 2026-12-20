# Tasks

## Test map

Every `#### Scenario` in this change's specs. New or changed behaviour starts `red`; scenarios carried unchanged inside a MODIFIED requirement that already pass start `green` and are re-run. Test names are the names the tests get; file paths are from the repository root. Paths and line numbers are checked again after the rebase onto `project-frame` (task 1.1).

| Requirement | Scenario | Test file | Test name | State |
|---|---|---|---|---|
| desktop-host-protocol → Project operations require a compatible host | Discovery spans replies | `packages/host/test/it/project_protocol_test.dart` | P1 Discovery spans replies | green |
| desktop-host-protocol → Project operations require a compatible host | Stale or incompatible peer | `packages/host/test/it/project_protocol_test.dart` | P2 Stale or incompatible peer | green |
| agent-runtimes → Each runtime kind has its own default profile | First start with the adapter installed | `packages/host/test/it/runtime_profiles_test.dart` | with no stored default the detected built-in is the default | green |
| agent-runtimes → Each runtime kind has its own default profile | Each detected runtime gets its own default | `packages/host/test/it/runtime_profiles_test.dart` | per-kind default: Each detected runtime gets its own default | green |
| agent-runtimes → Each runtime kind has its own default profile | Setting a Codex default leaves Claude Code's | `packages/host/test/it/runtime_profiles_test.dart` | per-kind default: Setting a Codex default leaves Claude Code's | green |
| agent-runtimes → Each runtime kind has its own default profile | Default profile removed from PATH | `packages/host/test/it/runtime_profiles_test.dart` | per-kind default: Default profile removed from PATH | green |
| agent-runtimes → Each runtime kind has its own default profile | Default user profile removed | `packages/host/test/it/runtime_profiles_test.dart` | per-kind default: Default user profile removed | green |
| agent-runtimes → Each runtime kind has its own default profile | Later detection does not replace a default | `packages/host/test/it/runtime_profiles_test.dart` | per-kind default: Later detection does not replace a default | green |
| agent-runtimes → Each runtime kind has its own default profile | Codex added beside existing Claude default | `packages/host/test/it/runtime_profiles_test.dart` | per-kind default: Codex added beside existing Claude default | green |
| agent-runtimes → Each runtime kind has its own default profile | OMP is the only detected runtime | `packages/host/test/it/runtime_profiles_test.dart` | per-kind default: OMP is the only detected runtime | green |
| agent-runtimes → Each runtime kind has its own default profile | Default id reused by another kind | `packages/host/test/it/runtime_profiles_test.dart` | per-kind default: Default id reused by another kind | green |
| agent-runtimes → Each runtime kind has its own default profile | Missing default shows its last name | `packages/host/test/it/runtime_profiles_test.dart` | per-kind default: Missing default shows its last name | green |
| agent-runtimes → Each runtime kind has its own default profile | Default of a kind whose only profile was removed | `packages/host/test/it/runtime_profiles_test.dart` | per-kind default: Default of a kind whose only profile was removed | green |
| agent-runtimes → Each runtime kind has its own default profile | Setting a default for an unknown profile | `packages/host/test/it/runtime_profiles_test.dart` | per-kind default: Setting a default for an unknown profile | green |
| agent-runtimes → Each runtime kind has its own default profile | Unsupported runtime kind keeps its default | `packages/host/test/it/runtime_profiles_test.dart` | per-kind default: Unsupported runtime kind keeps its default | green |
| agent-runtimes → Each runtime kind has its own default profile | Fresh Claude recovery with Codex default | `packages/host/test/it/agent_test.dart` | per-kind default: Fresh Claude recovery with Codex default | green |
| agent-runtimes → Each runtime kind has its own default profile | Codex launcher with incompatible default | `packages/host/test/it/agent_test.dart` | per-kind default: Codex launcher with incompatible default | green |
| agent-runtimes → A runtime kind without a stored default gets one | First Codex profile saved | `packages/host/test/it/runtime_profiles_test.dart` | automatic default: First Codex profile saved | green |
| agent-runtimes → A runtime kind without a stored default gets one | Saving after the only default was removed | `packages/host/test/it/runtime_profiles_test.dart` | automatic default: Saving after the only default was removed | green |
| agent-runtimes → A runtime kind without a stored default gets one | Several user profiles, no built-in | `packages/host/test/it/runtime_profiles_test.dart` | automatic default: Several user profiles, no built-in | green |
| agent-runtimes → A runtime kind without a stored default gets one | Editing a later profile before the first list | `packages/host/test/it/runtime_profiles_test.dart` | automatic default: Editing a later profile before the first list | green |
| agent-runtimes → A runtime kind without a stored default gets one | Kind with no profile | `packages/host/test/it/runtime_profiles_test.dart` | automatic default: Kind with no profile | green |
| agent-runtimes → A runtime kind without a stored default gets one | Store write fails while choosing | `packages/host/test/it/runtime_profiles_test.dart` | automatic default: Store write fails while choosing | green |
| agent-runtimes → An upgrade keeps today's default | Claude Code built-in was the default | `packages/host/test/store/migrations_test.dart` | runtime_default migration: Claude Code built-in was the default | green |
| agent-runtimes → An upgrade keeps today's default | A user Codex profile was the default | `packages/host/test/store/migrations_test.dart` | runtime_default migration: A user Codex profile was the default | green |
| agent-runtimes → An upgrade keeps today's default | The default profile was already removed | `packages/host/test/store/migrations_test.dart` | runtime_default migration: The default profile was already removed | green |
| agent-runtimes → An upgrade keeps today's default | Removed default with no trace of its kind | `packages/host/test/store/migrations_test.dart` | runtime_default migration: Removed default with no trace of its kind | green |
| agent-runtimes → An upgrade keeps today's default | Migration fails part way | `packages/host/test/store/migrations_test.dart` | runtime_default migration: Migration fails part way | green |
| agent-runtimes → A runtime profile keeps its runtime kind | Copy to change the kind | `packages/desktop/test/agent_profiles_test.dart` | profile kind: Copy to change the kind | green |
| agent-runtimes → A runtime profile keeps its runtime kind | Changing the kind of an existing profile is refused | `packages/host/test/it/runtime_profiles_test.dart` | profile kind: Changing the kind of an existing profile is refused | green |
| agent-runtimes → A runtime profile keeps its runtime kind | Unsupported kind refused | `packages/host/test/it/runtime_profiles_test.dart` | profile kind: Unsupported kind refused | green |
| agent-runtimes → Setting a default names the kind it is for | Id reused by another kind while the picker is open | `packages/host/test/it/runtime_profiles_test.dart` | setDefault kind: Id reused by another kind while the picker is open | green |
| agent-runtimes → Setting a default names the kind it is for | Default set for its own kind | `packages/host/test/it/runtime_profiles_test.dart` | setDefault kind: Default set for its own kind | green |
| workbench-layout → The launcher starts each agent with its default profile | Open Claude Code from the launcher | `packages/desktop/test/agent_profiles_test.dart` | launcher: Open Claude Code from the launcher | green |
| workbench-layout → The launcher starts each agent with its default profile | Codex starts its own default in one click | `packages/desktop/test/agent_profiles_test.dart` | launcher: Codex starts its own default in one click | green |
| workbench-layout → The launcher starts each agent with its default profile | The entry names the default | `packages/desktop/test/agent_profiles_test.dart` | launcher: The entry names the default | green |
| workbench-layout → The launcher starts each agent with its default profile | Second session in the same workspace | `packages/desktop/test/agent_profiles_test.dart` | launcher: Second session in the same workspace | green |
| workbench-layout → The launcher starts each agent with its default profile | No runtime profile | `packages/desktop/test/agent_profiles_test.dart` | launcher: No runtime profile | green |
| workbench-layout → The launcher starts each agent with its default profile | Default names a missing profile | `packages/desktop/test/agent_profiles_test.dart` | launcher: Default names a missing profile | green |
| workbench-layout → The launcher starts each agent with its default profile | Missing default and no other profile of that agent | `packages/desktop/test/agent_profiles_test.dart` | launcher: Missing default and no other profile of that agent | green |
| workbench-layout → Another profile starts once from one picker | Start a non-default profile once | `packages/desktop/test/agent_profiles_test.dart` | picker: Start a non-default profile once | green |
| workbench-layout → Another profile starts once from one picker | Pick and make default | `packages/desktop/test/agent_profiles_test.dart` | picker: Pick and make default | green |
| workbench-layout → Another profile starts once from one picker | The picked profile was removed meanwhile | `packages/desktop/test/agent_profiles_test.dart` | picker: The picked profile was removed meanwhile | green |
| workbench-layout → Another profile starts once from one picker | Storing the default fails for a valid pick | `packages/desktop/test/agent_profiles_test.dart` | picker: Storing the default fails for a valid pick | green |
| workbench-layout → Another profile starts once from one picker | The pick is no longer valid when setting the default | `packages/desktop/test/agent_profiles_test.dart` | picker: The pick is no longer valid when setting the default | green |
| workbench-layout → Another profile starts once from one picker | Removed after the default is stored, before the start | `packages/desktop/test/agent_profiles_test.dart` | picker: Removed after the default is stored, before the start | green |
| workbench-layout → Another profile starts once from one picker | Default stored but the list after it fails | `packages/desktop/test/agent_profiles_test.dart` | picker: Default stored but the list after it fails | green |
| workbench-layout → Another profile starts once from one picker | The host is lost while making it the default | `packages/desktop/test/agent_profiles_test.dart` | picker: The host is lost while making it the default | green |
| workbench-layout → Another profile starts once from one picker | Keyboard use | `packages/desktop/test/agent_profiles_test.dart` | picker: Keyboard use | green |
| workbench-layout → Another profile starts once from one picker | Continue after the default is stored but the list fails | `packages/desktop/test/codex_agent_test.dart` | picker: Continue after the default is stored but the list fails | green |
| workbench-layout → Another profile starts once from one picker | Continue asks for a profile | `packages/desktop/test/codex_agent_test.dart` | picker: Continue asks for a profile | green |
| workbench-layout → An empty folder offers each agent's start button | Start Codex from an empty folder | `packages/desktop/test/agent_profiles_test.dart` | empty state: Start Codex from an empty folder | green |
| workbench-layout → An empty folder offers each agent's start button | Agent with no profile | `packages/desktop/test/agent_profiles_test.dart` | empty state: Agent with no profile | green |
| workbench-layout → An empty folder offers each agent's start button | Labels before the first list | `packages/desktop/test/agent_profiles_test.dart` | empty state: Labels before the first list | green |
| workbench-layout → An empty folder offers each agent's start button | Listing fails | `packages/desktop/test/agent_profiles_test.dart` | empty state: Listing fails | green |
| workbench-layout → An empty folder offers each agent's start button | Scratch shows no agent buttons | `packages/desktop/test/agent_profiles_test.dart` | empty state: Scratch shows no agent buttons | green |
| workbench-layout → Runtime profiles are grouped by agent | Set the OMP default | `packages/desktop/test/agent_profiles_test.dart` | profiles section: Set the OMP default | green |
| workbench-layout → Runtime profiles are grouped by agent | Start from the list | `packages/desktop/test/agent_profiles_test.dart` | profiles section: Start from the list | green |
| workbench-layout → Runtime profiles are grouped by agent | Start with no workspace selected | `packages/desktop/test/agent_profiles_test.dart` | profiles section: Start with no workspace selected | green |
| workbench-layout → Runtime profiles are grouped by agent | Missing default shown on its group | `packages/desktop/test/agent_profiles_test.dart` | profiles section: Missing default shown on its group | green |
| workbench-layout → Profiles of an unsupported kind are read-only | Profile of an unsupported kind | `packages/desktop/test/agent_profiles_test.dart` | profiles section: Profile of an unsupported kind | green |
| workbench-layout → A failed start offers another profile of the same agent | Default Codex executable is gone | `packages/desktop/test/agent_test.dart` | failed start: Default Codex executable is gone | green |
| workbench-layout → A failed start offers another profile of the same agent | Another profile in the same pane | `packages/desktop/test/agent_test.dart` | failed start: Another profile in the same pane | green |
| workbench-layout → A failed start offers another profile of the same agent | The user cancels | `packages/desktop/test/agent_test.dart` | failed start: The user cancels | green |
| codex-sessions → Continue restores native history without executing it | Continue a saved thread | `packages/host/test/it/codex_test.dart` | Codex: Continue a saved thread | green |
| codex-sessions → Continue restores native history without executing it | Missing native history | `packages/host/test/it/codex_test.dart` | Codex: Missing native history | green |
| codex-sessions → Continue restores native history without executing it | Empty native thread has no resumable history | `packages/host/test/it/codex_test.dart` | Codex: Empty native thread has no resumable history | green |
| codex-sessions → Continue restores native history without executing it | Interactive capacity reached | `packages/host/test/it/codex_test.dart` | Codex: Interactive capacity reached and Stop cancellation precedes interruption | green |
| codex-sessions → Continue restores native history without executing it | Untracked child asks permission | `packages/host/test/it/codex_test.dart` | Codex: Untracked child asks permission | green |
| codex-sessions → Continue restores native history without executing it | Saved profile id now belongs to another kind | `packages/host/test/it/codex_test.dart` | Codex: Saved profile id now belongs to another kind | green |
| codex-sessions → Continue restores native history without executing it | Saved Codex profile removed, Codex default available | `packages/host/test/it/codex_test.dart` | Codex: Saved Codex profile removed, Codex default available | green |
| codex-sessions → Continue restores native history without executing it | Another runtime profile is the default | `packages/host/test/it/codex_test.dart` | Codex: Another runtime profile is the default | green |

## 1. Rebase and settle assumptions

- [x] 1.1 After `project-frame` (and any other change that lands first) merges, rebase `feat/per-agent-default-profiles` onto `main`; take the next store version and the next protocol version (design Open Questions) and write both numbers into design.md D1 and D4. Verify `git log main..HEAD` shows only this change's commits and `mise run check` passes.
- [x] 1.2 Verify A1: read `AgentController.start` and the launcher and recovery callers on the rebased tree and confirm `runtimeKind` is still passed on every `agent/start`; record the result and the lines in design.md A1. If it is not, stop: design drift.
- [x] 1.3 Verify A2: read the merged + menu and empty state in `packages/desktop/lib/src/workbench_page.dart` and confirm the entry table and the "New agent chat" button match what D6 builds on; record the lines in design.md A2. If not, stop: design drift.

## 2. Atomic per-kind defaults cutover

Protocol v4 removes fields and changes a required request parameter. Store, host, desktop and tool callers therefore land in one verified commit with no compatibility fields. This regroups the original tasks 2–6 without changing the scenario map; `mise run check` still gates the commit.

### Protocol

- [x] 2.1 Write failing tests in `packages/host_protocol/test/agent_messages_test.dart` for `RuntimeDefault` (`runtimeKind`, `profileId?`, `profileName?`, `available`, `reason?`) round-trip, `RuntimeListResult.defaults` replacing `defaultId`/`defaultAvailable`/`defaultReason`, `runtime/setDefault {id, runtimeKind}` with a missing kind refused as `invalid-params`, the bumped protocol version range, and a boundary test that encodes 64 maximum-size user profiles with control-character names plus three maximum defaults and asserts the encoded answer is under `maxControlMessage` (D4). Verify they fail for the missing types.
- [x] 2.2 Implement the message changes and the version bump in `packages/host_protocol/lib/src/messages.dart`; add the C4 doc comment on `supportedRuntimeKinds` (adding a kind adds it there and its label and rechecks the `runtime/list` size bound; no store step). Verify task 2.1's tests pass and `mise run test:host_protocol` is green.

### Host store: the `runtime_default` migration

- [x] 2.3 Write failing tests in `packages/host/test/store/migrations_test.dart` for each "An upgrade keeps today's default" row of the test map, using equal `updated_at` values for the tie-break (by `rowid`) rather than sleeps, and asserting the old `default_runtime` row is unchanged. Verify they fail for the missing step.
- [x] 2.4 Add the migration step in `packages/host/lib/src/store/store.dart`: `runtime_default(runtime_kind TEXT PRIMARY KEY, profile_id TEXT NOT NULL, profile_name TEXT NOT NULL)` and the attribution of D2, in one transaction; write the C2 doc comment on the step (`profile_id` has no foreign key, so a removed profile stays named and is reported missing). Verify task 2.3's tests pass and flip their rows green.

### Host: per-kind defaults in `RuntimeProfileService`

- [x] 2.5 Write failing tests in `packages/host/test/it/runtime_profiles_test.dart` for the host rows of "Each runtime kind has its own default profile", "A runtime kind without a stored default gets one", "A runtime profile keeps its runtime kind" and "Setting a default names the kind it is for", plus a rename fixture (round-3 S1): a default whose id differs from both names is renamed, removed and the host restarted, and the latest name is reported. Verify each fails for the right reason.
- [x] 2.6 Implement D3, D4 (host side), D11 and the last-known-name rules of D1 in `packages/host/lib/src/agent/runtime_profile_service.dart`; write the C3 doc comment on `RuntimeProfileService` (the `default_runtime` row is kept and never read again). Verify task 2.5's tests pass, re-run `with no stored default the detected built-in is the default`, and flip the rows green.
- [x] 2.7 Write the carried constraints C1 and C8 into their spec destinations: C1 into "A runtime kind without a stored default gets one" (rows are created only by the automatic choice or the user, replaced only by the user's set default, and a missing default is never replaced automatically); C8 into "A runtime profile keeps its runtime kind" (kind never changes after save; a default is available only when id and kind both match). Verify `openspec validate per-agent-default-profiles --strict`.

### Host: start and Continue use the session's own kind

- [x] 2.8 Write failing tests for D5: in `packages/host/test/it/agent_test.dart` "Fresh Claude recovery with Codex default", "Codex launcher with incompatible default" and an absent `runtimeKind` treated as `claude-code`; in `packages/host/test/it/codex_test.dart` "Saved profile id now belongs to another kind", "Saved Codex profile removed, Codex default available" and "Another runtime profile is the default", each asserting the same native thread is used. Verify they fail.
- [x] 2.9 Implement D5 in `packages/host/lib/src/agent/agent_service.dart` (start and Continue look up the default of the session's own kind; a saved id of another kind counts as missing; an explicit pick of another kind is refused; `no-runtime-profile` messages name the kind). Verify task 2.8's tests pass, re-run the five green `codex-sessions` rows, flip rows green, and run `mise run test:host`.

### Desktop: launcher, picker, empty state, profiles section, failed start

- [x] 2.10 Write failing widget and controller tests in `packages/desktop/test/agent_profiles_test.dart` for every launcher, picker, empty-state, profiles-section and unsupported-kind row of the test map, using controlled completions for the host answers (no real-time waits); in `packages/desktop/test/codex_agent_test.dart` for the two Continue picker rows; in `packages/desktop/test/agent_test.dart` for the three failed-start rows. Verify each fails for the right reason.
- [x] 2.11 Implement D6 (one + menu entry per agent named by its default, refresh on host connect, menu open and mutations, cleared on host replacement) and the empty-state buttons in `workbench_controller.dart` and `workbench_page.dart`. Verify the launcher and empty-state rows pass and flip green.
- [x] 2.12 Implement D7 in `runtime_profiles_dialog.dart` and the controllers: the grouped picker returning id, kind and box state; the four set-default outcomes; keyboard; the Continue path; the no-profile prompt with the ticked box and same-id retry. Verify the picker rows pass and flip green.
- [x] 2.13 Implement D8 (`RuntimeProfilesSection`: built-in rows Start, Copy, Set default; user rows Start, Edit, Remove, Set default; read-only unsupported groups; editor kind locked when editing) and D9 (failed start offers another profile and Edit profile in the same pane). Verify the profiles-section, unsupported-kind and failed-start rows pass and flip green.
- [x] 2.14 Write the carried constraints C5, C6 and C7 into their spec destinations: C5 into "The launcher starts each agent with its default profile" (a default profile per agent, no default agent), C6 into "Another profile starts once from one picker" (a one-off start never moves the default; only the box or Set default does), C7 into "A failed start offers another profile of the same agent" (recovered in its own pane, not a new tab). Verify `openspec validate per-agent-default-profiles --strict`.
- [x] 2.15 Run `mise run test:desktop` and `mise run check`; all green.

## 7. Documentation and evidence

- [x] 7.1 Update `openspec/architecture.md` (round-3 S2): the ownership row for runtime defaults names `runtime_default` as authoritative and `default_runtime` as historical; leave the read-only built-in description as it is (`profile-settings` changes it). Verify by reading the diff.
- [x] 7.2 Confirm `openspec/roadmap.md` still has this change as the M2 insertion and the Settings panel under Later after the rebase; verify by reading both entries.
- [x] 7.3 [evidence] Capture screenshots of the + menu with one entry per agent naming its default, the empty-folder buttons, the grouped picker and the grouped Runtime profiles section, from a real run of the built desktop and host → evidence/launcher-and-profiles.png
- [x] 7.4 Post the screenshots from task 7.3 with one line on what changed. Ormy attached the evidence to Orca item 540 and confirmed the attachment.
- [x] 7.5 [user] The owner checks on the real app that a Claude Code, a Codex and an OMP chat each start with that agent's default in one click, and that setting the Codex default leaves the Claude Code default unchanged. Owner result: Passed (2026-12-19).

## 8. Integration

- [x] 8.1 Run `mise run test:host` and `mise run test` on the final tree. All host and fast suites passed in `mise run test`; its native Windows Close build hit `LNK1104` on the long worktree path. Both Close tests passed when built from a short physical copy of the same source. The Windows launcher integration files ran as in `.github/workflows/ci.yml`; all eight tests passed.

## Workflow follow-up

- Pre-ship review, PR as KintsugiBot, `@codex review` as sh1ny, then archive (`finish: pr`).
- After this change merges, the coordinator starts `profile-settings` in its own worktree on `feat/profile-settings` from the new `main`; `codex-session-speed` depends on it.
