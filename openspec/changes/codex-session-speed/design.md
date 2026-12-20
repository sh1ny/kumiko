# Design

## Triage

| Trigger | Applies? | Evidence |
|---|---|---|
| T1 Components (new component, or 3+ with directed relationships) | yes | `AgentService._open` (`packages/host/lib/src/agent/agent_service.dart:1094`), `UnitManager.launch` (`packages/host/lib/src/unit_manager.dart:104`), the Codex driver and the desktop's agent pane each change, with directed calls between them. |
| T2 State (persistent state, caches, 3+ state machine) | yes | Private temporary folders live on disk across host deaths and follow their unit's cleanup states; preparation and hook runs have their own states. |
| T3 Concurrency (background work, workers/isolates, async, retries) | yes | Preparation runs beside the first turn; hook notifications race the start answer and each other. |
| T4 Boundaries (data format, migration, shared interface, IPC, external) | yes | New agent events behind a capability, and Codex app-server methods and fields (`thread/start` and `thread/resume` `sandbox`/`approvalPolicy`/`approvalsReviewer`/`model`, `turn/start` `effort`, `command/exec`, `hook/*`). |
| T5 Volume (grows without a fixed bound) | yes | Private temporary folders hold tool output for a session's life; hook runs arrive per turn. |
| T6 Risk (security, money, data loss, unrecoverable user data) | yes | The default makes Codex chats full access (no sandbox, no approvals); the host deletes folders it created. |

TIER: FULL

## Context

The proposal states the problem, the measurements and the owner's answers. What the approach has to fit:

- **Thread start sends only `cwd` and the private tool config** (`packages/host/lib/src/agent/runtime_driver.dart:900-904`). Its answer must carry `model`, `modelProvider`, `cwd`, `approvalsReviewer`, an `approvalPolicy` and a `sandbox` object, or the driver fails the start (`runtime_driver.dart:905-927`). `turn/start` sends only `threadId` and the text input (`runtime_driver.dart:1247-1255`); `thread/resume` sends `threadId`, `cwd`, `excludeTurns` and the tool config, and its answer is validated as history (`runtime_driver.dart:983-995`).
- **Native admission.** A prompt removes its stored draft before dispatch and is restored on refusal (`agent_service.dart:1905-1955`); `turn/start` requires native admission (`runtime_driver.dart:1247-1255`). This change keeps that path: it never holds a prompt (D4).
- **Early notifications.** Notifications that race the start answer are held in a bounded buffer of 64 entries and 256 KiB (`runtime_driver.dart:1391-1399`). Hook notifications that arrive before the root is known use it (D5).
- **The private tool config is thread config with dotted keys** (`runtime_driver.dart:407-415`).
- **Launch.** `_open` checks the Codex peer (`agent_service.dart:1099-1102`), resolves the executable and stats it (`agent_service.dart:1121-1123`), probes the Codex version in its own contained unit and restats the executable (`agent_service.dart:1153-1171`), registers the tool grant before the spawn (`agent_service.dart:1208-1233`), then launches the App Server as a unit with argv `[executable, ...profile.args]`, the target as working directory and the captured target identity, without inheriting the parent environment (`agent_service.dart:1235-1247`). The environment is the inherited one plus profile overrides (`packages/host/lib/src/agent/adapter_detector.dart:401-406`).
- **Units.** The launch refuses a target with unresolved cleanup, then allocates the unit id and commits a pending ledger row before the spawn (`unit_manager.dart:180-205`). A failed spawn with no doubt about its identity deletes that row (`unit_manager.dart:393-401`). The spawn layer inserts `KUMIKO_UNIT` after the caller's variables (`unit_manager.dart:114-115`).
- **Pane session lines.** The desktop already shows lines such as "Delegated activity" and "Kumiko tools: ..." above the transcript (`packages/desktop/lib/src/agent/agent_controller.dart:305`, `:378-389`).
- **Profiles.** Merged `profile-settings` owns the Settings window, the optional profile fields and the all-agents level in store version 10. `per-agent-default-profiles` keeps default selection per agent kind. This change adds no store migration. Main initially reports Codex settings as decided by Codex config; the negotiated path changes that report.
- **Request admission.** The Codex client refuses a request when 32 are pending, with a 60 s default timeout that pauses while output is consumed, and an interruption batch is refused when pending requests plus the turns it addresses exceed 32 (`packages/host/lib/src/agent/codex/codex_client.dart:160-224`).
- **Codex 0.179.0 app-server** (from `codex app-server generate-json-schema`, scratch only): `ThreadStartParams` and `ThreadResumeParams` take `sandbox` (`read-only` | `workspace-write` | `danger-full-access`), `approvalPolicy`, `approvalsReviewer` (`user` | `auto_review`), `model` and `config`; both answers report `sandbox`, `approvalPolicy`, `approvalsReviewer`, `model` and an optional `reasoningEffort`. `TurnStartParams` takes `effort`. `command/exec` runs an argv in the server sandbox with optional `sandboxPolicy`, `cwd`, `timeoutMs`, `outputBytesCap` and a client `processId`, answers `exitCode`, `stdout`, `stderr` after the process exits, and `command/exec/terminate {processId}` ends it. `hook/started` and `hook/completed` carry `threadId`, an optional `turnId` and a run summary with `id`, `eventName`, `status`, `startedAt` and `durationMs`.
- **Orca, from outside only.** Orca starts plain `codex -c hooks.state={...} app-server` with no sandbox or approval flag and sets full access per thread (`sandbox` `danger-full-access`, `approvalPolicy` `never`, effort `medium` in its rollout). `codex app-server` refuses `--dangerously-bypass-approvals-and-sandbox` (coordinator, msg_24267652e955). No Orca code was read.

## Decisions

### D1: Permissions travel as thread parameters, and a mismatch refuses the session

- **Choice:** Thread start and resume send `sandbox`, `approvalPolicy` and `approvalsReviewer` from the effective Permissions level: the profile override or the current all-agents level. Mapping is as in the `codex-sessions` delta; Full access sends reviewer `user`. Use the same effective-level resolution for `runtime/list` and Settings when negotiated. Without negotiation, leave Codex-owned settings marked not applied, with no effective level. Owner approval: 2026-12-20, item 583. The answer's `sandbox` is a `SandboxPolicy` object, compared by these rules:
  - Its `type` must be the one the mode names: `read-only` is `readOnly`, `workspace-write` is `workspaceWrite`, `danger-full-access` is `dangerFullAccess`.
  - For `readOnly` and `workspaceWrite`, `networkAccess` must not be true, since Kumiko sends no network setting. For every mode, the answer's `cwd` must equal the `cwd` string Kumiko sent, compared as a string with no filesystem work. A difference refuses Start or Continue. This keeps the thread's working folder the same as the one the host captured, granted tools for and prepares. For `workspaceWrite`, `writableRoots` must be empty or hold only that exact string, at most 4 entries; any other entry is a difference. The check is a string comparison with no filesystem work, so it can run inside the synchronous answer decoding (`runtime_driver.dart:900-934`). It fails closed: a root that Codex reports in another spelling refuses the session and is not resolved. Also, `excludeTmpdirEnvVar` must not be true, since the private `TEMP` relies on it.
  - Any other `type` (such as `externalSandbox`), a granular `approvalPolicy` object, or a field the driver cannot read counts as a difference. The driver fails closed.
  - `approvalPolicy` and `approvalsReviewer` must equal what was sent; `guardian_subagent` counts as `auto_review`, the legacy name the schema accepts.

  The check runs before the driver publishes the root and calls `onCreated` (`runtime_driver.dart:927-934`), and on Continue before history is accepted. Any difference fails the start (tool grant revoked, unit settled or reported unresolved, no record) or the Continue (record unchanged), naming both values. Preparation's `sandboxPolicy` is built from the same mode: `{type: readOnly}` or `{type: workspaceWrite}` with no writable roots, network or exclusions. The launch environment depends on the requested sandbox (D3), so a session never runs under a sandbox its launch was not built for. The rules come from the 0.179.0 schema (A8).
- **Rejected:** Continuing with Codex's reported values and a warning (the first draft), because a reported `workspace-write` for a full access launch would run with the user's large `TEMP` and bring back the 100 to 192 s wait, and a weaker reported policy than asked would run with only a warning. Launch flags such as `-c sandbox_mode=...`, because `codex app-server` refuses the bypass flag and a thread parameter is where the setting belongs per chat.
- **Reversal cost:** low
- **Important:** yes, binds future changes (shared Codex launch contract)
- **Chosen by:** agent (the mapping was accepted by the owner with S1)

### D2: Settings are a snapshot per session; model on thread start, effort on every turn

A profile effort uses the existing enum. A provider-reported default is separate display text: keep a nonempty string, truncate to 32 characters with an ellipsis, and omit a missing or non-string value. A value such as `minimal` never causes a settings or protocol decode error and is never sent as a turn override.

- **Choice:** Start and Continue snapshot the profile model and effort and the effective Permissions resolved by D1. Changes to the profile or all-agents level do not alter an open run; Continue resolves them again. Thread start and resume send `model` when set; every `turn/start` sends `effort` when set. The unedited built-in has effort `medium` and no model (S3); older custom profiles send no effort unless set. The chat shows the effective Permissions and Codex's reported model. It shows a profile effort as "requested" because no turn answer confirms it, or the thread's reported `reasoningEffort` as "Codex default" when the profile sets none. With neither, no effort is shown. The acceptance record uses the same labels.
- **Rejected:** Reading the profile again on every turn, because an edit or removal mid-session would change a running chat with no visible point of change. Setting effort through thread config only, because the turn parameter is the documented override and a thread-config key for effort is not established.
- **Reversal cost:** low
- **Important:** yes, changes what users see
- **Chosen by:** agent

### D3: Private `TEMP` per unit, created after the pending ledger row, removed after settlement

- **Choice:** For a `workspace-write` launch, `UnitManager.launch` takes a `privateTemp` flag. After it commits the pending row (`unit_manager.dart:198-205`) it creates `<data>/codex-temp/<unit id>/` and adds `TEMP` and `TMP` for the spawn. Creation opens `codex-temp` without following a link or junction and checks that it is a real directory inside the data folder (creating it the same way when absent), then creates the unit folder exclusively, failing if anything already exists at that name. If either check fails, the launch fails before the spawn, with the pending row deleted as for any failed spawn. The folder is named by the unit id, so the ledger row is its durable owner. After the unit is settled the host deletes the folder with a routine that deletes links and junctions as entries and never descends into them. A failed spawn follows its existing settlement outcome (`unit_manager.dart:367-401`). When that outcome deletes the ledger row, the host queues the folder for background deletion after the row is gone; if the host dies first, the start-time sweep deletes it. When the outcome marks the unit unresolved, the row and the folder stay. A failed deletion is logged and kept for the next host start; it never marks the workspace unresolved, and it never clears or replaces a process-cleanup state the unit already has. At start, after reconciliation, the host deletes a `codex-temp` entry only when its unit is confirmed settled or no ledger row names it. A folder whose row is pending, unresolved or awaiting a scan is kept until reconciliation settles that row or the existing Confirm path clears it. Deletion opens `codex-temp` and each owned folder without following a link or junction, checks that each is a real directory inside the data folder, and deletes a link it meets as an entry. If `codex-temp` itself or an owned folder has been replaced by a link, the host deletes the link entry and nothing behind it. Folder deletion is filesystem reclamation, separate from process settlement: it runs on a background worker after the unit is settled, one folder at a time, and never delays settlement, control messages, host shutdown or the host becoming ready at start. At shutdown an unfinished deletion is abandoned; the folder stays on disk under its unit id, and the next host start finds it by listing `codex-temp`.
- **Rejected:** Creating the folder before the launch under a random name, because a crash between creation and the pending row leaves a folder no ledger row names. `sandbox_workspace_write.exclude_tmpdir_env_var = true`, because commands writing to `TEMP` would then fail inside the sandbox. One folder per profile, because it grows across sessions and each new folder's grant covers all of it again.
- **Reversal cost:** low
- **Important:** yes, changes what users see (tools see another `TEMP`)
- **Chosen by:** agent

### D4: Sandbox preparation is one `command/exec` beside the first turn, never in front of it

- **Choice:** For `read-only` and `workspace-write`, once the thread start answer has passed D1's check, the driver sends one `command/exec` with `processId` `kumiko-prepare`, the session folder as `cwd`, the session's sandbox policy, `timeoutMs` 120000 and `outputBytesCap` 4096. The host's deadline is that request's own client timeout, set to 150 s with `pauseForOutput` off, so one timer owns it; tests drive it with a fake clock. At expiry the client removes the correlation, which frees its pending slot and drops a later answer, and the pane reports preparation as not answered, not as ended. The request goes through the client's ordinary admission and counts against the existing bound of 32 native requests per run (ADR 0015) and the shared serialized writer, like any request. The host makes one attempt, and only when no more than 8 native requests are pending. Otherwise, or when request admission or the serialized writer refuses the request, preparation is skipped as busy and the pane says so. It is not retried. While it is outstanding it holds one of the 32 slots: a prompt or an interruption batch that would exceed the bound is refused busy by the existing rules, as it would be with any other outstanding request. Preparation never holds a prompt, but it can take one slot for up to 150 s. Its argv is a system executable the host verified: `%SystemRoot%\System32\cmd.exe /d /c exit 0` with `SystemRoot` read from the host's own environment and the file checked to exist, or `/usr/bin/true` (else `/bin/true`) on POSIX. A prompt starts its turn at once, as today; preparation never holds or reorders it. The answer, a JSON-RPC error, the host deadline or the end of the process ends preparation and sends one `preparation` event. Stop interrupts only the turn. Closing the session ends the unit, which ends the command; the session sends no preparation event after close. Continue never prepares.
- **Rejected:** Holding the first prompt until preparation ends (the first draft), because a held prompt needs its own admission, draft and Stop contract beside the native one. `windowsSandbox/setupStart`, because its parameters name only a mode and an optional cwd, and nothing shows it performs the per-folder grant. A model turn with a fixed prompt, because it costs a paid request.
- **Reversal cost:** low
- **Important:** no
- **Chosen by:** agent

### D5: Verified settings reuse the settings entry; hooks and preparation use session lines

The Codex detail payload carries provider default effort as an optional bounded display string (D2), separate from the requested effort enum.

**Verified settings channel.** Reuse `AgentEvent.runSettings` and its `AgentRunSettings` payload; no second settings event or Start/state field. Add an optional Codex detail payload (verified cwd and reported model, plus requested or Codex-default effort) and a `codexThread` `RuntimeSettingsApplication` value. Only negotiated peers see either addition. The existing settings line renders the checked effective Permissions with those details, replacing the prior run's settings; its existing Send gate opens only for that run's `runSettings` and readiness. After a successful Start, publish once after the thread answer passes D1; on Continue defer it until both the resume check and history restoration succeed. Do not send the generic pre-restore event for negotiated Codex. On attach and flow-controlled restoration, deliver through the existing sequenced event path; hold Send even if readiness arrives before settings.

**Connection-scoped reporting.** Host dispatch supplies the negotiated capability to launch capture, `runtime/list`, and every profile mutation that returns a snapshot. All use one effective-settings resolver. Negotiated Codex returns `RuntimeSettingsApplied` with the effective level, configured model/effort and `appliedBy: codexThread`. The existing launch fingerprint includes captured profile/argv and resolved settings, including the application mode, not the later provider-reported details. Unnegotiated Codex retains the legacy status and fingerprint. The desktop uses its negotiated capabilities for the all-agents picker, row fallback and form eligibility; it renders host-reported status when available. Model, Reasoning effort and Permissions reuse the existing controls and styling for other agents.

- **Choice:** The driver maps root-thread `hook/started` and `hook/completed` to hook runs: `runId` (Codex's `id`, sent whole; a notification whose `id` exceeds 256 bytes is dropped with a diagnostic, never truncated), `turnId`, `event` (one of Codex's hook event names, else `other`), `status`, `startedAt`, `durationMs`, and `message` from the run's optional `statusMessage`, at most 1 KiB. Correlation has two release conditions, sharing the existing early buffer's budget (`runtime_driver.dart:1391-1399`):
  - Before the root thread is known, every hook notification waits. When the start answer names the root, notifications for it are applied, others dropped. A turnless hook is applied as soon as the root is known, without waiting for any turn; it never goes through the turn filter of `_takeBuffered` (`runtime_driver.dart:1410-1429`).
  - While a `turn/start` the driver sent has no answer yet, a hook whose `turnId` is not the current turn waits. When the answer names the turn, waiting hooks for it are applied and the rest dropped. When the turn is refused, they are dropped.

  The driver keeps two hook groups: turnless hooks and hooks of the latest sent turn. Each sent `turn/start` empties its turn group. A group stores 32 runs keyed by `runId`; when full, evict the oldest completed run or, if all are running, drop the new identity's notifications. Count distinct identities through a set of at most 256 entries; report "256+" beyond that bound. Stored runs never return from a terminal state to running, duplicate completions are ignored, and a completion without a stored start creates a terminal run. Evicted runs can be treated as new. Coalesce each group's `hookLines` snapshots to the latest, carrying at most 16 runs (running first, then newest completed) and the count seen minus shown. Keep the last sent turn's group after it ends, until the next turn is sent. The desktop replaces the group line on each snapshot; an empty snapshot clears it. Preparation sends one `preparation` event per state.
- **Rejected:** Hook runs as transcript items, because the transcript model belongs to `agent-transcript-structure` and a hook is not part of the conversation.
- **Reversal cost:** medium
- **Important:** yes, changes what users see; binds future changes (protocol events)
- **Chosen by:** agent

### D6: One capability gates the whole change

- **Choice:** Both peers must advertise `codex-session-settings` (ADR 0002 decisions 4 and 6). This gates native settings, private `TEMP`, preparation, hook events, verified Codex run details, profile reporting and managed arguments. Otherwise Codex-owned settings and their existing not-applied report remain unchanged. No new request, version bump or migration.
- **Rejected:** Gating only the display (round 3 draft), because an older desktop would then start full access sessions with no sign of it. A protocol version bump, because every part is additive and ADR 0002 gates additive features by capability.
- **Reversal cost:** medium
- **Important:** yes, binds future changes (protocol)
- **Chosen by:** agent

### D7: Kumiko never turns Codex hooks off

- **Choice:** The launch argv stays `[executable, ...profile.args]`; Kumiko adds no hooks setting or thread config that modifies hooks. Valid user arguments pass unchanged, including hook overrides. To satisfy `profile-settings` C11, only negotiated Codex checks the complete argv for managed flags: `-m`/`--model`; `-s`/`--sandbox`, `-a`/`--ask-for-approval`, `--full-auto`, `--dangerously-bypass-approvals-and-sandbox`; and `-c`/`--config` overrides of `model`, `model_reasoning_effort`, `sandbox_mode`, `approval_policy`, `approvals_reviewer`, or `sandbox_workspace_write` (including subkeys). Match supported attached and separate values and parsed TOML key spelling, not substrings in values. A config match spans only its own flag and value. Report conflicts on save, list, Start and Continue before spawn; never rewrite stored argv. In the existing form offer removal or manual editing, not automatic conversion. Owner approval: 2026-12-20, item 583.
- **Rejected:** A per-profile hooks switch through `-c features.hooks=false` (the first draft), because the owner decided Kumiko must not turn off hooks the user enabled.
- **Reversal cost:** low
- **Important:** yes, changes what users see
- **Chosen by:** user (msg_b6a466e51770)

### D8: Missing support in an admitted Codex version is reported, never worked around

- **Choice:** Codex 0.166.0 stays the minimum. A JSON-RPC rejection of `sandbox`, `approvalPolicy`, `approvalsReviewer` or `model` fails the start or Continue with Codex's reason (D1). A rejected `effort` fails that turn. A `command/exec` answered with "method not found" reports preparation unsupported once per session. A missing `hook/*` stream shows no hook line. Answers that report other permissions are caught by D1. Nothing is probed with a paid turn.
- **Rejected:** Raising the minimum to 0.179.0, because the owner's install is that version and the other settings are additive.
- **Reversal cost:** low
- **Important:** no
- **Chosen by:** agent

### D9: Continue validates settings before history and publishes them with the restored run

- **Choice:** The resume answer must carry `model`, `cwd`, `approvalPolicy`, `approvalsReviewer` and `sandbox`. The driver checks D1 before accepting history. A missing or unreadable field fails Continue as malformed. Publish `runSettings` only after successful restoration (D5). On any refusal or history failure, publish no settings, keep Send closed and the saved record unchanged, revoke the fresh grant and settle the unit or report it unresolved; do not start a turn or replay a prompt.
- **Rejected:** Publishing settings as soon as the resume answer arrives, because a later history failure would leave settings shown for a run that never restored.
- **Reversal cost:** low
- **Important:** no
- **Chosen by:** agent

### Decision summary

| # | Decision | Choice | Rejected | Reversal cost | Important | Chosen by |
|---|---|---|---|---|---|---|
| S1 | Default Permissions | Profile override or current all-agents level, initially Full access | Separate Codex fallback | low | yes | user, item 583 |
| S2 | Hooks | Stay on; never overridden; timings shown | A per-profile switch, on or off by default | low | yes | user |
| S3 | Built-in model and effort | Effort `medium`, model from Codex config | Config defaults; fixed Orca model | low | yes | user |
| S4 | Process before the first prompt | Follow-up change under M2-F4, built only if the acceptance run needs it | A prepared spare in this change | low | yes | user |
| S5 | Roadmap | M2-F4 tracked follow-up | Numbered M2 change | low | no | user |
| S6 | Out of scope | Running tool calls in `agent-transcript-structure`; direct `claude.exe` under Later | Build them here | low | no | user |
| S7 | Field ownership | Generic fields and built-ins in `profile-settings` (a dependency); Codex application here | Codex-only fields here | low | yes | user |
| D1 | Permissions transport | Thread parameters; a reported cwd or permissions difference refuses; one verified `runSettings` event before Send opens | Continue with a warning; launch flags | low | yes | agent |
| D2 | Model and effort | Snapshot per session; model on start, effort per turn, shown as requested | Reread per turn; effort in thread config | low | yes | agent |
| D3 | Private `TEMP` | Per unit, confined and fresh at creation, deleted in the background only for settled units, link-safe | Random name before launch; `exclude_tmpdir_env_var`; per profile | low | yes | agent |
| D4 | Sandbox preparation | One verified `command/exec` beside the first turn, own timeout, within the 32-request bound | Hold the prompt; `windowsSandbox/setupStart`; a model turn | low | no | agent |
| D5 | Hook and settings display | Two correlation waits, bounded state, group snapshots to the pane | Transcript items; one event per run | medium | yes | agent |
| D6 | Protocol | One capability gates every new behaviour; older peers get today's behaviour | Gate only the display; version bump | low | yes | agent |
| D7 | Hooks | Kumiko adds no hooks key; user arguments unchanged | Per-profile `-c features.hooks=false` | low | yes | user |
| D8 | Older Codex | Report missing support; minimum stays 0.166.0 | Raise the minimum | low | no | agent |
| D9 | Continue | Settings checked before history, published after restoration | Publish on the resume answer | low | no | agent |

## Assumptions

- **A1:** `command/exec` in a folder with a `workspace-write` or `read-only` sandbox policy performs the per-folder setup that a thread's first sandboxed command in that folder would otherwise wait for. Not checked because it needs a real run in a new folder (task 1.1). Depends on it: D4, the preparation requirement.
- **A2:** Retired: it concerned the hooks switch that S2 removed.
- **A3:** A thread started with `sandbox` `danger-full-access` never triggers the Windows sandbox setup. Seen in Orca's rollout and the report's Orca-like rows. Depends on it: S1's speed claim, task 1.1.
- **A4:** Verified against main `0c2fc31`: `RuntimeProfileDefinition` has optional Permissions, Model and Reasoning effort; the archived `profile-settings` spec preserves unset fields for old profiles; `AdapterDetector` provides `medium` effort for the unedited Codex built-in. Main resolves unset Permissions from the current all-agents level; D1 and D2 now follow that rule (owner approval, item 583).
- **A5:** `hook/started` and `hook/completed` carry the root thread's `threadId` for `sessionStart` and `userPromptSubmit`, and `turnId` for turn hooks. Not checked on a real run. Depends on it: D5, task 1.1.
- **A6:** Codex versions from 0.166.0 to 0.178.x reject unknown thread or turn parameters with a JSON-RPC error rather than ignoring them. Not checked because no older version is installed. Depends on it: D8; D1's comparison catches an ignored permission value either way.
- **A7:** `command/exec` runs an absolute argv path as given, with no search in `cwd` or `PATH`. Not checked in Codex code. Depends on it: D4, task 1.1.
- **A8:** The 0.179.0 `SandboxPolicy` variants and their fields (`type`, `networkAccess`, `writableRoots`, `excludeTmpdirEnvVar`) are what thread start and resume answers carry, both answers carry a required `cwd` equal to the one sent (the schema marks `cwd` required in `ThreadResumeResponse`), and a thread started with a mode reports the matching variant with no extra writable roots. Taken from the generated schema; not checked on a real run. Depends on it: D1, task 1.1.

## Carried constraints

- **C1:** Kumiko never edits `~/.codex/config.toml`, `hooks.json` or any Codex file, and adds no setting that turns off a hook; every Codex setting it applies is a thread or turn parameter. Kind: invariant. Destination: doc comment: packages/host/lib/src/agent/runtime_driver.dart `CodexRuntimeDriver`
- **C2:** On negotiated Start or Continue, verify Codex's cwd, sandbox, approval and reviewer before publishing the run's settings. Continue also requires successful history restoration. Send opens only for a ready run with its verified `runSettings` event. Kind: invariant. Destination: doc comment: packages/host/lib/src/agent/runtime_driver.dart `CodexRuntimeDriver._checkSettings`
- **C3:** A `codex-temp` folder is named by the unit that owns it and deleted only after that unit is confirmed settled or has no ledger row, without following links; a folder of a pending or unresolved unit is kept. Kind: invariant. Destination: doc comment: packages/host/lib/src/unit_manager.dart `UnitManager`
- **C4:** Preparation never holds, reorders or admits a prompt; prompts keep the native admission path. Kind: rejected alternative. Destination: spec: specs/codex-sessions/spec.md → Requirement: Kumiko prepares the Codex sandbox before the first prompt
- **C6:** Hook state is bounded (32 stored runs and 256 counted identities per group); order and duplicate rules hold only for stored runs; turn hooks wait for their turn's answer; the turn group keeps the last sent turn until the next one; `omitted` is seen identities minus shown runs; the pane gets group snapshots. Kind: invariant. Destination: doc comment: packages/host/lib/src/agent/codex/codex_hooks.dart `CodexHookLines`
- **C7:** New Codex behaviour applies only when both peers advertise `codex-session-settings`. Kind: invariant. Destination: doc comment: packages/host_protocol/lib/src/messages.dart `Capability.codexSessionSettings`
- **C5:** Hook runs are pane session lines, not transcript items. Kind: rejected alternative. Destination: spec: specs/codex-sessions/spec.md → Requirement: Codex hook runs are shown with their durations

## Diagrams (FULL)

Components (T1):

```mermaid
flowchart LR
  subgraph Desktop
    P[Agent pane] -->|agent/start, agent/prompt| H
    E[Session lines: settings, hooks, preparation]
  end
  subgraph Host
    H[AgentService] -->|launch, privateTemp for workspace-write| U[UnitManager]
    U --> T[codex-temp folder per unit]
    H --> D[Codex driver]
    D -->|thread/start, thread/resume: sandbox, approval, reviewer, model| X[codex app-server]
    D -->|command/exec preparation| X
    D -->|turn/start effort| X
    X -->|hook/started, hook/completed| D
    D -->|verified settings, hookLines, preparation| H
    H -->|runSettings, hookLines, preparation| E
  end
```

Start with a sandbox (T3, T4). Preparation may end before or after the prompt; the turn never waits for it:

```mermaid
sequenceDiagram
  participant D as Desktop
  participant H as Host
  participant C as codex app-server
  D->>H: agent/start A, P (accept edits)
  H->>H: resolve executable, probe version (own unit), restat, grant tools
  H->>C: launch unit (TEMP=codex-temp/u1, argv unchanged)
  H->>C: initialize, prepareTools (config/read)
  H->>C: thread/start cwd A, sandbox, approval, reviewer, model?
  C-->>H: thread, model, sandbox policy, approval, reviewer
  H->>H: compare settings (D1)
  H-->>D: started
  H-->>D: runSettings
  H->>C: command/exec cmd.exe /d /c exit 0, cwd A, workspaceWrite
  H-->>D: preparation running
  D->>H: agent/prompt
  H->>C: turn/start effort medium
  C-->>H: hook/started, hook/completed (turnId, durationMs)
  H-->>D: hookLines snapshots
  C-->>H: command/exec answer (or host deadline)
  H-->>D: preparation done / failed / not answered
```

Preparation states (T2, T3):

```mermaid
stateDiagram-v2
  [*] --> None: full access, or Continue
  [*] --> Skipped: no verified system executable
  [*] --> Busy: more than 8 requests pending, or admission refused
  [*] --> Running: start answer passed D1, sandbox mode
  Running --> Done: exit code 0
  Running --> Failed: non-zero exit or JSON-RPC error
  Running --> Unsupported: method not found
  Running --> NotAnswered: host deadline
  Running --> [*]: session closed (no event)
```

## State & Ownership (FULL)

| State | Owner (sole writer) | Lifetime | Invalidation / rebuild | Authoritative copy |
|---|---|---|---|---|
| Private temporary folder | Host `UnitManager`, named by its unit | The unit's life, longer if its cleanup is unresolved | Deleted after confirmed settlement or at host start | Ledger row plus disk |
| Session settings snapshot | Host for the current run | Session life | Not rebuilt; Continue takes a new one | Captured settings and checked driver answer, delivered by `runSettings` |
| Preparation state | Codex driver of the session | Until its terminal state or close | Not rebuilt | Driver |
| Hook run state | Codex driver of the session | Session start group: session life; turn group: until the next `turn/start` | Replaced per turn | Driver; the desktop mirrors events |
| Pane session lines | Desktop `AgentController`, from events | Session view's life | Replaced by newer events | Host events |

## Failure & Visibility (FULL)

| Component | Fails / dies mid-operation → | Recovery | Retry safe? | Who finds out |
|---|---|---|---|---|
| Sandbox preparation fails, unsupported, skipped or not answered | One `preparation` event | Turns run; Codex sets up on its own | yes | User, in the pane |
| Permissions differ from what was sent | Start or Continue refused, grant revoked, unit settled or reported unresolved (its folder kept), record kept | User edits the profile | yes | User, in the pane |
| Resume answer lacks settings or history fails | Continue refused, record unchanged, unit settled or reported unresolved | User retries | yes | User, in the pane |
| Temp folder create | Start fails; spawn not attempted; pending row deleted | User retries | yes | User, in the pane |
| Temp folder delete | Folder kept; deletion failure adds no workspace restriction; cleanup state unchanged | Next host start tries again | yes | Host diagnostics |
| Temp folder parent replaced by a link at creation | Launch fails before spawn | User removes the link | yes | User, in the pane |
| Host dies with folders | Units are orphans in the ledger | Next host reconciles, then deletes folders of settled units only | yes | Existing cleanup reporting |
| Malformed hook notification | Dropped with a bounded diagnostic | None needed | yes | Host log |

## Resource Bounds (FULL)

| Queue / buffer / cache / transfer | Bound | At the bound | Timeout | At 10x / 100x |
|---|---|---|---|---|
| Preparation command | One per started session; output 4 KiB | Codex truncates | `timeoutMs` 120000 to Codex; host deadline 150 s on an injected clock | n/a |
| Private temp folder size | Not bounded by Kumiko; one session's life | Deleted after settlement | n/a | Long sessions fill it as they would the user's `TEMP`; deletion at close bounds it |
| Hook run state | 32 stored runs and 256 counted identities per group, two groups per session | Oldest completed evicted; with 32 running, new identities dropped and counted; past 256 shown as "256+" | n/a | Fixed per session |
| Hook runs shown | 16 per group snapshot, coalesced | Running first, then newest completed, hidden count | n/a | Line stays one row |
| Preparation request | One of the run's 32 native requests, sent only with at most 8 pending | Skipped as busy | 150 s client timeout | n/a |
| Reported `writableRoots` | 4 entries, string comparison only | A difference | n/a | n/a |
| Settings display | Model label 128 characters, preparation reason 512 bytes, truncated with an ellipsis | Truncated | n/a | n/a |
| Temp folder deletion | One folder at a time on a background worker | Queued | None; abandoned at shutdown, resumed at next start | A 962,000-entry folder takes long but blocks nothing |
| Hook run fields | `runId` up to 256 bytes (else dropped), `message` 1 KiB, `event` from a fixed set | Dropped, truncated or `other` | n/a | n/a |
| Early and pending-turn hook notifications | Existing early buffer, 64 entries and 256 KiB, shared | Existing capacity failure | n/a | n/a |

## Flow & State Gaps (FULL)

- **Prompt during preparation.** The turn starts at once (D4).
- **Stop during preparation.** Stop interrupts the turn; preparation runs on and reports its own end.
- **Close during preparation.** The unit ends; no preparation event follows.
- **Late hook completion.** Dropped if its turn is no longer the latest (D5).
- **Hook before its turn's answer.** Waits, then applied or dropped with the answer (D5).
- **Older peer.** No new behaviour at all (D6).
- **Late preparation answer after the host deadline.** Dropped; the pane keeps "not answered".
- **Restart with folders on disk.** The next host deletes only folders of settled units (D3).

## Mechanism Ledger (FULL)

| Mechanism | Built? | Why (harm nobody catches / expensive later) | Evidence that would change the call |
|---|---|---|---|
| Comparing reported permissions with what was sent, refusing on difference | yes | A session could run with a launch environment or policy other than the one shown | none |
| Unit-named temp folders, deleted only for settled units | yes | Without it folders pile up unseen, or files of a live process are deleted | none |
| Link-safe folder deletion | yes | Deleting through a junction can delete user files | none |
| Host-owned preparation deadline | yes | A stalled server would leave "Preparing" shown for ever | none |
| Prepared spare process | no | Owner decision S4: follow-up change, built only if the acceptance run shows the start is still too long | The `[user]` acceptance run |
| Holding prompts during preparation | no | Needs a second admission contract; the first turn runs fine without it | Measurements showing the first turn still waits minutes beside preparation |
| Retrying preparation | no | Turns still run; Codex sets up on its own | Real runs where preparation fails transiently |
| Kumiko bound on temp folder size | no | One session's life, deleted at close | Reports of disks filling during long sessions |
| Showing auto-review decisions | no | Codex's notifications for them are marked unstable in 0.179.0 | A stable notification in a later Codex |
| Turning hooks off per profile | no | Owner decision S2 | Owner asks for it |

## Risks / Trade-offs

- [Full access by default lets an agent write anywhere the user can] → The settings line says "Full access"; a profile can choose ask, accept edits or approve for me; the default is the owner's choice (S1).
- [`command/exec` does not perform the per-folder setup (A1)] → Task 1.1 checks it on a real run before D4 is built; if it fails, preparation is dropped from the change by a planning amendment, not worked around.
- [Tools inside the sandbox see a different `TEMP`] → Only for `workspace-write`; the folder is writable and empty.
- [Without a spare, each chat pays Kumiko's probe and initialize time] → The acceptance run records it; the follow-up change exists for that case (S4).
- [The acceptance timing depends on the model and hooks] → The `[user]` run records model, effort, sandbox, the shown hook durations, and where the measurement starts (prompt sent) and stops (first answer text shown). Hooks stay on (S2), so the time without hook durations is reported as an estimate beside the report's hooks-off row, not as a hooks-off run.

## ADRs

- **In force, constraining this change:** ADR 0001 (contained units, cleanup after host death, confirmed versus unresolved cleanup), ADR 0002 (versioned protocol, capabilities for additive features), ADR 0003 (host-owned store), ADR 0012 (agent session transport), ADR 0015 (native Codex App Server: one contained process per root session, honest Stop), ADR 0017 (tests never gate on elapsed time).
- **To record during apply:** none. The prepared spare, which would have needed one, moved to its follow-up change.

## Open Questions

None.
