# Design

## Triage

| Trigger | Applies? | Evidence |
|---|---|---|
| T1 Components (new component, or 3+ with directed relationships) | yes | New desktop Settings view; host runtime profile service, agent service, store and both adapters' settings paths work together |
| T2 State (persistent state, caches, 3+ state machine) | yes | Store v11: three profile columns, a built-in edits table, the all-agents level setting; a host list generation |
| T3 Concurrency (background work, workers/isolates, async, retries) | yes | Settings requests after attach, list answers racing mutations, host loss during save |
| T4 Boundaries (data format, migration, shared interface, IPC, external) | yes | Protocol 4 → 5, store 10 → 11, ACP `session/set_config_option`, OMP command line |
| T5 Volume (grows without a fixed bound) | yes | Runtime list size (64 user profiles, three built-ins with edits, reported model lists) within one control message |
| T6 Risk (security, money, data loss, unrecoverable user data) | yes | The Permissions level decides what agents may run without asking; a shown level that does not apply is a safety defect |

TIER: FULL

## Context

The proposal (`proposal.md`) states the goal and the owner's answers. The approved drawing is `design/profile-settings/index.html`. The facts below are what the approach rests on.

**Profiles today.**
- A runtime profile is `{id, name, runtimeKind, executable, args, env}` on the wire (`packages/host_protocol/lib/src/messages.dart:1863-1910`). Its encoded size is checked against `maxProfileBytes` after decoding (`messages.dart:1885-1890`).
- The domain caps profiles as follows:
  - at most 64 user profiles (`packages/domain/lib/src/profile/profile.dart:8`);
  - at most 256 arguments of at most 4 KiB each (`profile.dart:16-20`);
  - at most 12 KiB encoded per profile (`profile.dart:25-28`);
  - no empty executable (`profile.dart:200`).
- Built-ins are detected once per host run (`packages/host/lib/src/agent/runtime_profile_service.dart:23`, `:34`). Their ids are `builtin:claude-code`, `builtin:codex` and `builtin:omp` (`adapter_detector.dart:15-17`).
- The Claude built-in's executable is the resolved Node and its only argument is the adapter script (`adapter_detector.dart:183-191`). The Codex built-in's argument is `app-server` (`adapter_detector.dart:242`), and OMP's are `--mode rpc` (`adapter_detector.dart:392`).
- `find` returns a detected built-in before stored profiles (`runtime_profile_service.dart:199-210`). `save` refuses a built-in (`:216`), and `remove` does too (`:298`).
- `save` upserts by the id the desktop sends (`runtime_profile_service.dart:260-264`). The desktop picks that id when editing starts: a new profile or a copy gets a new id, and an edit keeps the profile's id (`packages/desktop/lib/src/agent/runtime_profiles_dialog.dart:651-653`). A repeated save of the same form therefore updates the same row.
- Copy builds a new form from the source profile's executable, args and env (`runtime_profiles_dialog.dart:651-674`).
- `save` answers with an empty result (`runtime_profile_service.dart:294`), and the desktop lists again afterwards (`packages/desktop/lib/src/workbench_controller.dart:1143-1147`).
- `list` itself writes: it sets a missing default and refreshes a default's stored name (`runtime_profile_service.dart:122-156`).
- The desktop drops an older list answer only by request counter, and a failed list clears the shown list (`workbench_controller.dart:1117-1135`).

**Launch today.**
- The agent argv is the executable, then `profile.args`, then OMP's `--resume <file>` on Continue (`packages/host/lib/src/agent/agent_service.dart:1269-1273`).
- For a Claude profile whose executable is Node and whose overrides set no `PATH`, the environment puts Node's folder first on `PATH`. Otherwise it is the profile's overrides (`agent_service.dart:1097-1118`).
- OMP's version is probed by running the executable before launch (`agent_service.dart:1155-1170`). The minimum is 18.20.1 (`omp/version_probe.dart:3`).
- OMP Continue requires the profile's arguments to pass an allowlist (`agent_service.dart:1131-1137`). The allowlist holds passive flags, and `--mode rpc` must appear (`omp/omp_session_file.dart:85-125`). OMP starts apply no such check.
- `_open` returns only after the session exists. Start answers with the session id and event channel after that (`agent_service.dart:863-874`), and Continue does too (`:1065-1078`).
- A new session is bound and its record inserted in the `session/new` result callback (`agent_service.dart:1347-1365`).
- Registration publishes the session and binds its tool grant (`agent_service.dart:1631-1634`). For a new session it calls `ready()` (`:1713-1715`), then starts the attach deadline and the exit watcher (`:1720-1733`).
- On attach, the host publishes the session's state again and starts Continue's restoration (`agent_service.dart:1838-1845`). Restoration loads or resumes and then calls `ready()` (`:1866-1901`).
- A prompt is refused unless the session is idle (`agent_session.dart:317-325`), and `ready()` moves it from starting to idle (`:287-293`). Notices are ordered events on the session's event channel (`agent_session.dart:310-311`).
- The desktop drops agent state for a session id it does not know yet (`packages/desktop/lib/src/agent/agent_controller.dart:874-881`).
- ACP `request` takes an optional timeout, and only some methods pass one (60 s for `session/new` and `session/load`, `acp/acp_client.dart:172-213`, `:252-261`). Its timer counts active time and pauses while notifications are being consumed (`acp_client.dart:551-590`).
- The attach deadline comes from `options.attachTimeout` (`agent_service.dart:1720`), an injectable option.
- Qualification is a literal list of adapter name, version and extras, today `0.99.1` with `load` and `resume` (`qualified_adapters.dart:1-14`).

**Store and protocol.**
- The store has a `setting(key, value)` table (`packages/host/lib/src/store/store.dart:90-93`). The last migration is `_v10RuntimeDefaults` (`store.dart:153`).
- Drafts are saved only for a session whose record exists (ADR 0014 decision 8).
- The protocol range is `VersionRange(4, 4)` (`messages.dart:309`). A control message is at most 1 MiB (`frame_codec.dart:10`).

**Desktop.**
- The workbench handles New terminal in an early key handler, before the focused view. It ignores the chord under a modal route or worktree creation (`packages/desktop/lib/src/workbench_page.dart:53-92`).
- Before the workbench document loads, the page shows only a loading or error message (`workbench_page.dart:103-125`). After that it shows the workbench with the status bar, which holds global actions (`workbench_page.dart:340-400`).
- Kumiko uses the native title bar: `packages/desktop/pubspec.yaml` lists no window-chrome package.

**Adapter behaviour observed outside this repository (provisional evidence until the qualification tasks record it).**
- Claude ACP adapter 0.99.1, installed copy, probed 2026-12-19:
  - `session/new` answers with `configOptions` for `mode` (`default`, `acceptEdits`, `plan`, `auto`, `bypassPermissions`), `model` and `effort` (`default`, `low`, `medium`, `high`, `xhigh`, `max`).
  - `session/set_config_option {sessionId, configId, value}` answers with the updated `configOptions`, whose `currentValue` shows the change.
  - An unknown value is refused with -32602, and `session/set_model` does not exist (-32601).
  - The package source reads `CLAUDE_CODE_EXECUTABLE` as the Claude Code program (`dist/acp-agent.js:676-677`, `:9089` in the installed package).
- OMP 19.8.4 `--help` lists:
  - `--approval-mode=<always-ask|always-ask-cached|write|yolo>`, which overrides `tools.approvalMode` for the session;
  - `--model` (fuzzy, or `provider/id`) and `--thinking=<off|minimal|low|medium|high|xhigh|max|...>`;
  - `--provider` (legacy), `--preset`, `--plan-yolo`, `--auto-approve` and `--config` (an extra config overlay);
  - short options `-p`, `-c`, `-r` and `-e`, none of which sets model, effort or permissions;
  - positional messages, where a leading `@` names a file.
- Codex is out of scope here. `codex-session-speed` applies its fields (proposal S6).

**Round-3 findings this design closes** (`6e3c190:openspec/changes/per-agent-default-profiles/review.md`):

| Finding | Closed by |
|---|---|
| C1 | The `agent-runtimes` delta modifies the read-only built-in requirements, and ADR 0023 amends ADR 0012 |
| C2 | D6, D13 |
| C3 | D3 |
| C4 | D7, D8 |
| M1 | D5 |
| M3 | D10 |
| M4 | D4, D12 |
| M5 | D9 |
| M6 | Resource bounds |
| M7 | D10 |
| M8 | Context citations, narrowed to the lines that show each claim |
| M9 | Carried constraints |

## Decisions

### D1: Settings is an overlay inside the workbench page

- **Choice:**
  - Once the workbench document has loaded, `WorkbenchPage` holds a Settings layer in a `Stack` above the sidebar and central area. The status bar stays below it.
  - The workbench subtree stays mounted. It is excluded from focus and semantics while Settings is open.
  - A `SettingsSection` registry (id, label, builder) lists sections, and only `agents` is registered.
  - The early key handler gains **Ctrl+,** / **Cmd+,**, which toggles Settings. While Settings is open it handles only that chord; every other workbench chord, New terminal included, is ignored. The existing modal guards still win.
  - **Esc** closes Settings through its own focus scope. Closing restores the focus node that had focus when it opened.
  - Before the document loads, the chord does nothing, since there is no status bar or workbench to cover.
  - Deep links open Settings with a target `(section, profileId?, newKind?)`.
- **Rejected:** Pushing a Navigator route. Even with `maintainState`, the route covers the status bar, and focus restoration and the early key handler would then live in two places. A separate OS window was rejected by S1.
- **Reversal cost:** low
- **Important:** yes, changes what users see
- **Chosen by:** agent

### D2: The three settings are nullable profile columns

- **Choice:** Store v11 adds `model`, `reasoning_effort` and `permissions` (all `TEXT NULL`) to `runtime_profile`.
  - The wire `RuntimeProfile` gains `model?`, `reasoningEffort?` and `permissions?`. The domain enums are `ReasoningEffort {low, medium, high, xhigh}` and `PermissionLevel {ask, acceptEdits, approveForMe, fullAccess}`.
  - An unset field is left out of the JSON, so a stored profile's encoding, and therefore its size check, is unchanged by the upgrade.
  - Existing rows read as null, which keeps their meaning (unset).
  - Domain validation checks the values and the Model bound (256 bytes, no control character).
- **Rejected:** One `settings_json` column, which hides the fields from SQL checks and from the migration test. Storing the settings in `args`, which is exactly the bypass of round-3 C2.
- **Reversal cost:** medium (stored format)
- **Important:** yes, binds future changes (data format)
- **Chosen by:** agent

### D3: Built-in edits are stored per field and projected in one place

- **Choice:**
  - **Edits table.** New table `runtime_builtin_edit(id TEXT PRIMARY KEY, runtime_kind TEXT NOT NULL, edits_json TEXT NOT NULL, updated_at TEXT NOT NULL)`, keyed by the built-in id. `edits_json` is an object over a closed key set: `name`, `executable` (Codex and OMP only), `program` (Claude only, D9), `args` (extras after the detected base), `env`, `model`, `reasoningEffort` and `permissions`. An absent key keeps the detected value, and `null` clears an optional field. Encoded edits are at most 8 KiB.
  - **Projection.** One host function, `composeBuiltin(detected, edits)`, builds the profile. On the wire a built-in carries `baseArgs`, its detected base (script, `app-server`, `--mode rpc`), and `args`, its extras; user profiles leave `baseArgs` out.
    - `launchArgs(profile)` is `baseArgs + args`. Every reader goes through it: the managed-argument check (D6), the OMP Continue allowlist, launch, and Copy.
    - The Claude `program` reaches the environment as `CLAUDE_CODE_EXECUTABLE` in one function, `launchEnv(profile)`, used by launch and Copy.
  - **Copy of a built-in.** It becomes a user profile with the detected executable, `launchArgs` as its `args`, and `launchEnv` as its `env`. The program becomes `CLAUDE_CODE_EXECUTABLE`, since user profiles have no `program`. Model, effort and permissions are copied as set.
  - **Save and Reset.** Saving a built-in writes only the keys that differ from detection. It is refused if `baseArgs` differ from the detected base (`builtin-base-readonly`) or the encoded edits pass 8 KiB. Reset deletes the row.
  - **Size.** A detected executable or script path over 4 KiB is treated as not found, so a composed built-in is at most 8 KiB of edits plus 8 KiB of detected paths. Redetection cannot make a stored edit invalid.
  - **Not detected.** A built-in that is not detected in this host run but has an edits row is reported in a separate list field, `retainedEdits: [{id, runtimeKind, name}]`, never in `profiles`. Default resolution, the picker and the launcher read only `profiles`. A default naming that id therefore stays unavailable, as today. The desktop shows the retained row in its group with Reset only.
  - **Limit.** Edit rows never count toward `maxUserProfiles`.
  - **Codex effort.** The Codex built-in's detected effort is `medium`, which `codex-session-speed` S3 relies on. It is shown, and only applied once that change is built.
- **Rejected:** Saving a full copy of the built-in on first edit. The copy stops following detection, so a moved Node or OMP path breaks it (round-3 C3). Allowing edits to `baseArgs`, because the base is what makes the built-in speak Kumiko's protocol. Listing retained edits as a profile with an availability flag, because every selection path would then need to filter it.
- **Reversal cost:** medium (stored format)
- **Important:** yes, binds future changes (data format)
- **Chosen by:** agent

### D4: One host function resolves the effective settings

- **Choice:** `effectiveSettings(kind, profile, allAgentsLevel)` returns one of two shapes:
  - `Applied {level, inPlaceOf?, nativeMode, model?, effort?, appliedBy}`, where `appliedBy` is `confirmed` for Claude and `commandLine` for OMP.
  - `NotApplied {reason}` for Codex until `codex-session-speed` adds its mapping. It carries no level.

  The support table is const per kind:

  | Level | Claude `mode` | OMP `--approval-mode` |
  |---|---|---|
  | Ask | `default` | `always-ask` |
  | Accept edits | `acceptEdits` | `write` |
  | Approve for me | `auto` | unsupported |
  | Full access | `bypassPermissions` | `yolo` |

  An unsupported level walks towards Ask to the first supported one. The list, start, Continue and the fingerprint all call this function.

  The all-agents level is the `setting` row `agents.permissions`. A missing row reads as `fullAccess` (owner answer 3), so the migration writes nothing.
- **Rejected:** Resolving in the desktop, which could then show a level the host does not apply. A per-kind all-agents default, because the owner asked for one level. Giving Codex a nominal level, which would show a level that does not apply.
- **Reversal cost:** low
- **Important:** yes, changes behaviour users see
- **Chosen by:** agent

### D5: Every list entry carries a fingerprint of its resolved launch

- **Choice:**
  - The fingerprint is SHA-256, as lowercase hex, over the canonical JSON (keys sorted, lists in order) of the launch inputs: `kind`, `executable`, `launchArgs`, `launchEnv`, plus `nativeMode`, `model`, `effort` and `appliedBy` for an `Applied` result.
  - For a `NotApplied` result (Codex) only the launch inputs count, because the Kumiko settings do not reach the launch.
  - Two levels that resolve to the same native mode give the same fingerprint (OMP Accept edits and Approve for me). The launch is the same, and the list shows the substitution separately.
  - Retained edits have no fingerprint.
  - The run's settings event carries the fingerprint of the run's launch. For **Start anyway** that is the launch without settings.
  - Downstream changes (`codex-session-speed`, `chat-permission-modes`) compare fingerprints to detect that what would launch differs from what a chat started with.
- **Rejected:** A fingerprint of the requested settings. It changes when nothing about the launch changes, and it misses a moved executable. A stored revision counter per profile, which misses inherited changes and needs a write on every change.
- **Reversal cost:** low
- **Important:** yes, binds future changes (protocol field)
- **Chosen by:** agent

### D6: Managed arguments are checked at save, list, start and Continue

- **Choice:**
  - **The list.** The domain holds `managedArguments(kind)`: each flag with the field it sets, whether it takes a value, and how the form may convert it. The OMP entries:

    | Flag | Field | Takes a value | Conversion offered |
    |---|---|---|---|
    | `--approval-mode` | Permissions | yes | `always-ask` → Ask, `write` → Accept edits, `yolo` → Full access; `always-ask-cached` has none |
    | `--auto-approve` | Permissions | no | Full access |
    | `--plan-yolo` | Permissions | no | none |
    | `--model` | Model | yes | its value as Model |
    | `--provider` | Model | yes | none |
    | `--preset` | Model | yes | none |
    | `--thinking` | Reasoning effort | yes | `low`, `medium`, `high` or `xhigh` to that effort; other values have none |

    Claude has no entries: its settings go through ACP, which overrides nothing in argv. Codex has none here, and `codex-session-speed` fills its list.
  - **Matching.** A token matches when it equals the flag or starts with `flag=`. Its span is that one token for `flag=value` and for a flag without a value. For a value-taking flag it also takes the next token when that token exists and does not start with `-`. A value-taking flag with no value spans one token and has no conversion.
  - **Where it is checked.** The check runs on `launchArgs`:
    - validation refuses a save with `runtime-argument-conflict {flag, field}`;
    - the list reports every match per profile as `{flag, field, conversion?}`;
    - `_open` checks before the version probe or any launch, so start and Continue are refused with the same error and no process starts.
  - **The form's fixes.** **Use <value> for this profile** is offered only when every match for that field converts to the same value. **Remove the argument** removes the spans of all matches. Stored profiles are never rewritten.
  - **Reported flags only.** A report carries the canonical flag, never the value, which bounds its size (Resource bounds).
- **Rejected:** Letting the argument win and showing it, because the window would show a level that does not apply (round-3 C2). Stripping the argument at launch, because a silent rewrite surprises the user. Checking only at save, because profiles stored before this version would launch unchecked. Converting every permissions argument to a level, because `always-ask-cached` and `--plan-yolo` have no lossless match and a guess could loosen the user's policy.
- **Reversal cost:** medium
- **Important:** yes, changes behaviour users see
- **Chosen by:** agent

### D7: Claude settings are applied after attach, like Continue's restoration

- **Choice:**
  - **Evidence.** For a Claude session the settings capability is claimed only when two conditions hold. First, the adapter version's qualified entry holds the new `settings` extra. Second, this run's session answer (`session/new`, `session/load` or `session/resume`) lists a `configOptions` entry `mode`, plus `model` and `effort` when they are set, each offering the requested value.
    - This is the runtime's advertisement for settings. It amends ADR 0004 decision 2 and ADR 0012 decision 5, which name `initialize` (ADR section).
    - When a load or resume answer carries no `configOptions`, the first settings answer lists them, and they are checked there before the next request.
    - A qualified adapter that does not advertise an option, or does not offer the value, fails closed with `settings-not-applied`. **Start anyway** is not offered for that.
  - **New start.**
    1. `_open` creates the session and inserts the record as today.
    2. Registration marks the session as needing settings and does not call `ready()`. The attach deadline and exit watcher start as today, so a session the desktop never attaches still ends.
    3. On attach, the host runs `_applySettings` where Continue runs `_restore`. It sends `mode`, then `model` if set, then `effort` if set, through `session/set_config_option`.
    4. After the last answer the host checks that its `configOptions` show every requested value together. A later request that reset an earlier value therefore fails.
    5. It then enqueues the settings event (D11) on the session's event channel and calls `ready()`.
  - **Continue.** `_restore` loads or resumes, then runs the same `_applySettings`, then `ready()`.
  - **Failure.** Any refusal, other value, missing option, malformed answer, adapter exit or expired bound goes through `_finishFailure`. That is the existing path for a session that fails after attach. The pane shows the failure naming the field. The session never became idle, so no prompt was accepted. The unit ends through the existing exit handling.
  - **The record after a failed new start.** It stays, like a record for any session that fails after creation. A later Continue applies and confirms the settings again, so the record never leads to an unconfirmed turn.
  - **Deadline.** Each request passes an explicit timeout from `options.settingsTimeout`, which defaults to 60 s. Like other ACP requests it counts active time and pauses during notification consumption. A stalled desktop consumer is already handled by the consumer and attach rules, not by this bound.
- **Rejected:** Applying settings inside `_open`, before the answer. Registration already made the session ready and started the attach deadline, and the desktop cannot yet see the session (round-4 C1, C2). Provisional registration with a separate publication step, which duplicates Continue's after-attach path. Passing settings as `_meta` on `session/new`, which no qualified adapter documents and nothing confirms. Environment variables, which carry no permissions and are not confirmed.
- **Reversal cost:** medium
- **Important:** yes, changes behaviour users see
- **Chosen by:** agent

### D8: An unqualified Claude adapter is refused unless the start asks for Start anyway

- **Choice:**
  - `agent/start` gains `startAnyway: bool`, default false.
  - After `initialize`, the host checks the adapter version. If its qualified entry lacks `settings` and `startAnyway` is false, the start fails with `settings-unqualified {adapterName, adapterVersion}` before `session/new`. Nothing is registered, the `_open` failure path ends the unit, and no record is inserted.
  - With `startAnyway`, the session starts with no settings requests. On attach it enqueues the settings event `{applied: false, reason: 'adapter-unqualified', adapterVersion}` and becomes ready.
  - A qualified adapter ignores `startAnyway` and always gets Kumiko's settings.
  - The waiver covers that one start. It is not stored and never applies to Continue.
  - Continue needs no flag. The qualification checker requires every entry with `load` or `resume` to hold `settings` too (C4 below). A Continue that reaches load or resume therefore has a settings-qualified version.
  - `settings` is added to 0.99.1 after the recorded run in `docs/qualification/claude-agent-acp.md` (the Claude qualification task). That run covers a new session, load and resume, and the combined sequence of mode, model and effort.
- **Rejected:** A remembered per-profile "always start anyway", because it hides the notice the owner asked for. Refusing with no way through, which S4 rejected.
- **Reversal cost:** low
- **Important:** yes, changes behaviour users see
- **Chosen by:** user (owner answer 4)

### D9: The Claude built-in's Command is the Claude Code program

- **Choice:** For `builtin:claude-code`, the form's Command edits `program`.
  - The host resolves `program` like an executable, so a missing file fails with *executable not found*. It then passes the program to the adapter as `CLAUDE_CODE_EXECUTABLE` through `launchEnv` (D3).
  - Node and the script show read-only under Advanced.
  - A save that holds both `program` and an env entry `CLAUDE_CODE_EXECUTABLE` is refused, naming the field.
  - For every other profile, Command is the executable. User Claude profiles keep their argv as stored, with no guessing (round-3 M5).
- **Rejected:** Making Command the Node path, which users do not think of as Claude Code. Parsing user profiles' argv to find a program, which is guessing.
- **Reversal cost:** low
- **Important:** yes, changes what users see
- **Chosen by:** agent

### D10: Mutations answer with a snapshot built inside their transaction

- **Choice:**
  - **One transaction.** `runtime/save {profile, makeDefault}`, `runtime/remove {id}`, `runtime/reset {id}`, `runtime/setDefault {id, runtimeKind}` and `runtime/setLevel {level}` each run one store transaction. It does three things in order:
    1. the change itself, with the default reconciliation `list` does today;
    2. building the full `RuntimeListResult` from the transaction's own reads;
    3. checking that the encoded result fits the control message.

    Only then does it commit. If any step fails, the transaction rolls back and the mutation is refused, so "refused" always means nothing was written.
  - **Generation.** A host-run counter bumps on every committed write that changes the list: these mutations, a `runtime/list` that reconciles a default or refreshes a name, and a Claude session report that changes `models` (D12). The bump happens in the same critical section as the change, and the snapshot carries the new value.
  - **The desktop.**
    - It shows a list whose generation is at least the one it shows. An equal generation is the same content, by the rule above.
    - A failed list request keeps the shown list and shows the error. It no longer clears it.
    - A new link starts with nothing shown.
    - After a lost connection the outcome is unknown, and the form stays.
  - **Retry.** A repeated save reuses the form's id and upserts (`runtime_profile_service.dart:260-264`).
  - **Make it the default.** `makeDefault` writes the default in the same transaction. For a profile that is already the default, the desktop disables the box.
  - **Unknown outcome.** After commit, only host or connection loss can stop the answer, and the desktop treats that as an unknown outcome.
- **Rejected:** Keeping empty answers and listing again, because a list answered before the mutation committed can overwrite the newer state (round-3 M7). A separate setDefault after save, which is not atomic (round-3 M3). Committing first and building the answer afterwards, because a failed build would then look like a refusal of a change that was written.
- **Reversal cost:** low
- **Important:** yes, binds future changes (protocol)
- **Chosen by:** agent

### D11: The applied settings are an ordered event of the run

- **Choice:**
  - A new agent event `settings` goes on the run's event channel, before the session becomes ready. It is either `{applied: true, level, inPlaceOf?, model?, effort?, appliedBy, fingerprint}` or `{applied: false, reason, adapterVersion?, fingerprint}`.
  - The host enqueues it after attach, so the desktop has already registered the session and its channel.
  - Each start or Continue has its own channel, so an event belongs to exactly one run and is shown once.
  - The chat shows it as the *Started with* line. The line lives in the chat's in-memory transcript, like other Kumiko notices, and is not saved.
  - OMP sends it from the same after-attach step, with `appliedBy: commandLine`. Codex sends `{applied: false, reason: 'agent-config'}` until `codex-session-speed`.
- **Rejected:** A control notification sent before attach, which the desktop drops for an unknown session (`agent_controller.dart:874-881`). Putting it in the start result, because Continue's settings are known only after restoration.
- **Reversal cost:** low
- **Important:** yes, binds future changes (protocol)
- **Chosen by:** agent

### D12: The form's model list comes from this host run's reports

- **Choice:**
  - When a Claude session answer lists `configOptions.model.options`, the host keeps the ids for that kind in memory. It keeps at most 32 ids of at most 256 bytes without control characters, and the last report wins.
  - A report that changes the stored ids bumps the list generation (D10). The list reports them as `models[kind]`.
  - OMP and Codex report none in this change, so their Model is free text.
  - Whether Kumiko can apply a setting is a separate field from the offered models (round-3 M4).
- **Rejected:** Starting an adapter just to read its models, which costs a process start each time Settings opens. Storing the list, which goes stale across adapter updates.
- **Reversal cost:** low
- **Important:** no
- **Chosen by:** agent

### D13: OMP settings go first on its command line, from a settings minimum

- **Choice:**
  - **Argv.** The launch argv is `executable`, then the settings arguments, then `launchArgs`, then `--resume <file>` on Continue. The settings arguments are `--approval-mode=<mode>`, plus `--model=<m>` and `--thinking=<e>` when set.
  - **Why first.** Each settings argument is one `flag=value` token placed before every profile token, so no profile token can take it as its value, end option parsing before it, or reinterpret it.
  - **Later tokens.** No later token can override it, because D6 bans every flag that sets these fields, and OMP has no short alias for them (Context).
  - **Config overlays.** A `--config` overlay may set `tools.approvalMode`, which `--approval-mode` overrides. The OMP qualification run records this precedence for each level.
  - **Continue allowlist.** The settings arguments pass it as well (`omp_session_file.dart:85-125`). The allowlist is checked on `launchArgs`.
  - **Settings minimum.** It is the OMP version whose run of every level is recorded in `docs/qualification/omp-rpc.md`: 19.8.4, once the OMP qualification task records it.
    - The version probe already runs before launch (`agent_service.dart:1155-1170`).
    - An OMP at or above 18.20.1 but below the settings minimum is refused with `settings-unqualified`, naming the version and the minimum.
    - Newer versions follow minimum-version compatibility, as other OMP features do. This amends ADR 0016 decision 3's admission and ADR 0018 decision 1 (ADR section).
  - **Deliberate gap.** OMP extensions loaded with `-e` are user-trusted code and could change approvals. Kumiko does not police them, as today.
- **Rejected:** Appending the settings after the profile's arguments, because a trailing value-taking flag or a terminator could swallow them (round-4 C5). Validating OMP start profiles against the Continue allowlist, which refuses many working start profiles. An exact-version gate, which ADR 0018 decision 5 rejects for OMP. Starting older OMP without the arguments, which would show a level that does not apply.
- **Reversal cost:** low
- **Important:** yes, changes behaviour users see
- **Chosen by:** agent

### D14: Protocol 5 and store 11 in one step

- **Choice:** Protocol range `VersionRange(5, 5)`, taking the next number from whatever main has when this change is built. Store migration `_v11ProfileSettings` adds the columns and the table in one transaction, with no data rewrite.
- **Rejected:** An optional capability on protocol 4. The desktop and host ship together, so a second code path buys nothing.
- **Reversal cost:** low
- **Important:** yes, binds future changes (protocol and store)
- **Chosen by:** agent

### Decision summary

| # | Decision | Choice | Rejected | Reversal cost | Important | Chosen by |
|---|---|---|---|---|---|---|
| S1 | Settings window shape | Full-window view inside Kumiko's window | Separate OS window; dialog | low | yes | user |
| S2 | Sections built | Agents only, rest on the roadmap | Empty placeholders; moving shell profiles now | low | yes | user |
| S3 | All-agents level | One level, starts at Full access, profile may override | Per-agent only; start at Accept edits | medium | yes | user |
| S4 | Unqualified Claude adapter | Refuse with Start anyway | Hard refusal; silent start | low | yes | user |
| S5 | Built-ins editable | Store changed fields, Reset | Read-only with Copy | medium | yes | user |
| S6 | Codex | Fields shown disabled; `codex-session-speed` applies | Apply here | low | yes | user |
| S7 | Managed arguments | Banned and refused | Argument wins; rewrite on upgrade | medium | yes | agent |
| S8 | Native config files | Never written | Write native config | low | no | agent |
| S9 | Running chats | Keep their settings | Push changes live | low | yes | agent |
| D1 | Settings surface | Overlay in `WorkbenchPage`, section registry, only its own chord while open | Navigator route | low | yes | agent |
| D2 | Settings storage | Three nullable columns, left out of JSON when unset | JSON column; in args | medium | yes | agent |
| D3 | Built-in edits | Per-field edits, one launch projection, retained edits apart | Full copy; editable base; flagged placeholder | medium | yes | agent |
| D4 | Effective settings | One host resolver: Applied or NotApplied | Desktop resolves; nominal Codex level | low | yes | agent |
| D5 | Change detection | Fingerprint of resolved launch inputs | Requested-settings hash; revision counter | low | yes | agent |
| D6 | Managed-argument checks | Save, list, start, Continue; spans and lossless conversions | Argument wins; strip; save only; convert all | medium | yes | agent |
| D7 | Claude settings path | After attach, combined confirmation, session-answer advertisement | Inside `_open`; provisional registration; `_meta`; env | medium | yes | agent |
| D8 | Start anyway | `startAnyway` flag for one start, notice in chat | Remembered waiver; hard refusal | low | yes | user |
| D9 | Claude Command | `CLAUDE_CODE_EXECUTABLE` | Node path; parse argv | low | yes | agent |
| D10 | Mutation answers | Snapshot built inside the transaction; generation covers every list change | Empty answers; separate setDefault; commit then build | low | yes | agent |
| D11 | Applied settings | Ordered `settings` event of the run, after attach | Control notification before attach; start result | low | yes | agent |
| D12 | Model list | This host run's reports, bumping the generation | Probe adapter; store list | low | no | agent |
| D13 | OMP settings | First on the command line, settings minimum | Appended last; allowlist for starts; exact-version gate; no arguments | low | yes | agent |
| D14 | Versions | Protocol 5, store 11 | Capability on protocol 4 | low | yes | agent |

## Assumptions

- **A1:** OMP's `--approval-mode`, `--model` and `--thinking` behave in RPC mode as `--help` describes, and `--approval-mode` wins over `tools.approvalMode` from OMP's config and a `--config` overlay. Not checked because it needs a run of each level against a real model. Depends on it: D13 and the OMP qualification task. If a level does not behave as described, its row in the support table becomes unsupported and the nearest-stricter rule applies.
- **A2:** Claude ACP 0.99.1 accepts `bypassPermissions` on Linux and macOS when not running as root, and answers `session/load` and `session/resume` so that settings can be set and confirmed afterwards. Not checked because only a Windows new-session probe was run. Depends on it: D7, D8 and the Claude qualification task. If a case fails, the session fails visibly (D7), and the qualification record names it.
- **A3:** The observations in Context marked as provisional (adapter options, `CLAUDE_CODE_EXECUTABLE`, OMP `--help`) come from installed packages outside the repository. Not checked in-repo because they are third-party. Depends on it: D7, D9 and D13, through the two qualification tasks that record them.

## Carried constraints

- **C1:** The level the user sees must be the level that applies. No argument, environment variable or adapter default may silently override a Kumiko-managed setting. A kind that cannot apply or confirm a level reports so instead of showing one. Kind: invariant. Destination: ADR 0023.
- **C2:** A kind's managed-argument list is the one place that names arguments setting model, effort or permissions, with their spans and lossless conversions. A new kind, alias or runtime version adds its flags there before its settings are applied. Kind: invariant. Destination: doc comment: `packages/domain/lib/src/profile/profile.dart` `managedArguments`.
- **C3:** A Claude session becomes ready only after every requested setting is confirmed together, or after a one-start **Start anyway** on an adapter without settings evidence. Kind: invariant. Destination: doc comment: `packages/host/lib/src/agent/agent_service.dart` `_applySettings`.
- **C4:** Every qualified Claude adapter entry with `load` or `resume` must also hold `settings`. Kind: invariant. Destination: doc comment: `packages/host/lib/src/agent/qualified_adapters.dart` `qualifiedAdapters`.
- **C5:** **Start anyway** applies to one new start only. It is never stored, never remembered per profile and never applies to Continue. Kind: rejected alternative. Destination: spec: specs/agent-runtimes/spec.md → Requirement: An unqualified Claude Code adapter starts only on request.
- **C6:** Built-in edits store only changed keys. Every reader composes through `composeBuiltin`, and every launch reads `launchArgs` and `launchEnv`. A new profile field adds its key to the closed key set. Kind: invariant. Destination: doc comment: `packages/host/lib/src/agent/runtime_profile_service.dart` `composeBuiltin`.
- **C7:** Retained edits of an undetected built-in are never a launchable profile, a picker entry or an automatic default. Kind: invariant. Destination: spec: specs/agent-runtimes/spec.md → Requirement: Edits of a built-in that is not detected are kept but never launched.
- **C8:** Kumiko never writes a runtime's native config file to apply a setting. Kind: rejected alternative. Destination: ADR 0023.
- **C9:** A running session never receives edited settings. Edits apply from the next start or Continue. Kind: deliberate gap. Destination: spec: specs/agent-sessions/spec.md → Requirement: A running chat keeps the settings it started with.
- **C10:** OMP settings follow minimum-version admission from a recorded settings minimum, never an exact-version gate. Kind: rejected alternative. Destination: ADR 0023.
- **C11:** Codex settings stay unapplied, reported as the agent's own config, until `codex-session-speed` adds its mapping and managed-argument list. Kind: deliberate gap. Destination: doc comment: `packages/host/lib/src/agent/runtime_profile_service.dart` `effectiveSettings`.
- **C12:** A runtime mutation is refused only if nothing was committed. Its answer is built and size-checked before commit, and a retried save keeps the form's profile id. Kind: invariant. Destination: spec: specs/desktop-host-protocol/spec.md → Requirement: Runtime profile changes answer with the current list.
- **C13:** The runtime list must stay within one control message. A new per-entry field is added to the boundary test. Kind: invariant. Destination: spec: specs/desktop-host-protocol/spec.md → Requirement: The runtime list reports what each profile will run with.
- **C14:** OMP settings arguments precede every profile argument. Kind: invariant. Destination: doc comment: `packages/host/lib/src/agent/agent_service.dart` `_open`.

## Diagrams (FULL)

Components (T1):

```mermaid
flowchart LR
  subgraph Desktop
    SW[Settings view<br/>Agents section] --> WC[WorkbenchController<br/>runtime list + generation]
    FP[Failed pane / picker] -->|deep link| SW
    CH[Chat pane] -->|settings event| AC[AgentController]
  end
  WC -->|runtime/* , agent/start startAnyway| RPS
  subgraph Host
    RPS[RuntimeProfileService<br/>composeBuiltin, launchArgs/Env,<br/>effectiveSettings, fingerprint, generation] --> ST[(Store v11)]
    AS[AgentService._open / _applySettings] --> RPS
    AS -->|managed-argument check| DOM[domain managedArguments]
    RPS --> DOM
    AS -->|set_config_option after attach| CL[Claude ACP adapter]
    AS -->|settings first in argv| OMP[OMP RPC]
    AS -->|settings event on run channel| AC
  end
```

A Claude session from start to ready (T2, T3):

```mermaid
stateDiagram-v2
  [*] --> Checked: managed args ok
  Checked --> Initialized: initialize
  Initialized --> Refused: no settings evidence and not startAnyway
  Initialized --> Created: session/new, record inserted, registered (starting)
  Created --> Attached: desktop attaches (attach deadline running)
  Created --> Closed: attach deadline expires
  Attached --> Applying: set mode, model, effort
  Applying --> Ready: final configOptions match every request; settings event; ready()
  Applying --> Failed: refused, other value, missing option, exit, bound expired
  Attached --> Ready: Start anyway on unqualified adapter; settings event (not applied); ready()
  Refused --> [*]: unit ended, nothing registered, no record
  Failed --> [*]: _finishFailure; no prompt was accepted
```

Save with default (T3, T4):

```mermaid
sequenceDiagram
  participant D as Desktop form
  participant H as Host RuntimeProfileService
  participant S as Store
  D->>H: runtime/save {profile, makeDefault}
  H->>H: validate (domain, managed args, base args, edit size)
  H->>S: BEGIN; upsert profile or built-in edits; default if asked; reconcile
  H->>S: read snapshot in the same transaction; encode; size check
  alt snapshot fits
    H->>S: COMMIT; generation += 1
    H-->>D: RuntimeListResult {generation, ...}
  else build or size check fails
    H->>S: ROLLBACK
    H-->>D: error (nothing written)
  end
  D->>D: show if generation >= shown
  Note over D,H: Host lost before answer: form kept, "outcome unknown"; Save again upserts the same id
```

## State & Ownership (FULL)

| State | Owner (sole writer) | Lifetime | Invalidation / rebuild | Authoritative copy |
|---|---|---|---|---|
| Profile settings columns | Host `RuntimeProfileService` mutation transaction | Until edited or removed | Never rebuilt | Store `runtime_profile` |
| Built-in edits | Host `RuntimeProfileService` save and reset | Until Reset | Deleted by Reset only; kept when not detected | Store `runtime_builtin_edit` |
| All-agents level | Host `RuntimeProfileService.setLevel` | Until changed | Missing row reads Full access | Store `setting['agents.permissions']` |
| List generation | Host `RuntimeProfileService`, bumped with every list-changing write and model report | One host run | Starts at 1 on host start | Host memory |
| Reported models per kind | Host `RuntimeProfileService`, fed by `AgentService` from Claude session answers | One host run | Replaced by the next differing report | Host memory |
| Applied settings of a run | Host `AgentService._applySettings` | One run | New on each start or Continue | `settings` event; desktop chat memory |
| Shown list and its generation | Desktop `WorkbenchController` | One link | Reset on a new link | Desktop memory |
| Form edits | Desktop Settings view | Until Save, Discard or host answer | Kept on host loss | Desktop memory |

## Failure & Visibility (FULL)

| Component | Fails / dies mid-operation → | Recovery | Retry safe? | Who finds out |
|---|---|---|---|---|
| Mutation transaction (change, snapshot, size check) | Rolled back; nothing changes | User saves again | Yes (same id upserts) | User: form shows the error |
| Host lost after commit, before answer | Outcome unknown | Reconnect, list, Save again | Yes | User: *may or may not have happened* |
| Store migration 11 | Store stays at 10, startup stops | Existing migration error path | Yes | User: store-migration error |
| `_applySettings`: refused, other value, missing option, final mismatch, exit, bound | `_finishFailure`; no prompt accepted; unit ends | User picks another profile or edits this one; Continue re-applies | Yes | User: pane names field, value and reason |
| Desktop never attaches | Existing attach deadline closes the session | n/a | n/a | Log; the pane never showed the session |
| Unqualified Claude adapter | Start refused before `session/new`, nothing registered | **Start anyway** or another profile | Yes | User: pane names the version |
| Managed argument stored | Start or Continue refused before any process | Fix in Settings | Yes | User: pane and list name flag and field |
| OMP below settings minimum | Start refused after the version probe | Update OMP | Yes | User: pane names version and minimum |
| List request fails | Shown list kept | Next list | Yes | User: error shown beside the list |
| Built-in not detected | Retained edits shown, not launchable | Install, or Reset | Yes | User: row says not detected |

## Resource Bounds (FULL)

| Queue / buffer / cache / transfer | Bound | At the bound | Timeout | At 10x / 100x |
|---|---|---|---|---|
| Runtime list answer | User profiles: 64 × 12 KiB encoded with escaping = 768 KiB. Built-ins: 3 × (8 KiB edits + 2 × 4 KiB detected paths, doubled to 16 KiB for escaping) = 72 KiB. Status per entry ≤ 768 B × 67 = 50 KiB (below). Models: 3 × 32 × 512 B escaped = 48 KiB. Defaults: 3 × < 13 KiB = 39 KiB. Retained edits: 3 × < 1 KiB. Total ≈ 980 KiB plus the envelope, under 1 MiB | Checked on every mutation snapshot before commit (D10). `list` reports `list-too-large` if it is ever reached. A boundary test encodes the worst case | n/a | Fixed counts; does not grow with use |
| Per-entry status | Effective settings: level and inPlaceOf enums ≤ 40 B; model ≤ 512 B escaped; effort ≤ 10 B; appliedBy ≤ 16 B. Managed matches: at most 7 distinct flags per kind, each ≤ 20 B, with field and conversion enums ≤ 30 B; repeated matches of a flag are reported once with a count. Built-in flags ≤ 20 B. Fingerprint 64 B. Keys and punctuation ≤ 200 B. Total ≤ 768 B | n/a | n/a | Fixed |
| Built-in edits row | ≤ 8 KiB encoded | Save refused `invalid-profile` | n/a | Three rows at most |
| Detected paths | Executable and script ≤ 4 KiB each | Longer treated as not found | n/a | Fixed |
| Reported models | ≤ 32 ids × ≤ 256 B, no control characters, per kind | Extra ids dropped, longer or invalid ids skipped | n/a | Fixed |
| Settings requests per start | ≤ 3 sequential ACP requests | n/a | `options.settingsTimeout` (60 s) per request, active time | n/a |
| Managed-argument scan | ≤ 256 arguments × ≤ 4 KiB per profile (existing bounds) | n/a | n/a | Linear in a fixed bound |

## Flow & State Gaps (FULL)

- **List answered before a mutation commits, arriving after its answer:** its generation is lower, so the desktop drops it (D10).
- **Model report and mutation race:** both bump the generation in the host's single list owner. The later snapshot carries both changes.
- **Failed list after a successful mutation:** the shown list stays. The mutation's own answer already carried the post-change list.
- **Profile edited while its chat runs:** the chat is unchanged (C9). The next start or Continue uses the new settings, and the fingerprint shows the difference (D5).
- **Level changed between list and start:** the start resolves the level when it applies settings. The chat line shows what was applied, not what the list showed.
- **Built-in detected at a new path:** composition uses the new path with the stored edits (D3).
- **Built-in no longer detected:** its edits are retained apart. A default naming it is reported missing, and redetection restores it with its edits (D3).
- **New start fails while applying settings:** the record stays, as for any session that fails after creation. Continue re-applies and confirms settings, so no turn runs on unconfirmed settings (D7).
- **Draft before ready:** the desktop learns the session id from the start answer, after the record is inserted (`agent_service.dart:863-874`, `:1347-1365`). A draft save therefore always finds the record (ADR 0014 decision 8).
- **Two runs of the same saved session:** each run has its own event channel, so a late settings event of the earlier run cannot reach the new one (D11).
- **Host restarts mid-save:** the transaction either committed or not, and after reconnect the list shows which (D10).
- **Deep link to a removed profile:** Settings opens at Agents and says so (settings-window spec).
- **Two desktops:** not possible; one host per profile lock (ADR 0001).

## Mechanism Ledger (FULL)

| Mechanism | Built? | Why (harm nobody catches / expensive later) | Evidence that would change the call |
|---|---|---|---|
| Managed-argument check at start and Continue | yes | Profiles stored before this version would apply a hidden level nobody sees | none |
| Combined confirmation of Claude settings | yes | An adapter resetting an earlier value would leave the shown level wrong (C1) | An ACP guarantee that set_config_option changes only its own option |
| Settings first in OMP argv | yes | A profile token could otherwise swallow the level | none |
| Snapshot inside the mutation transaction | yes | A committed change could otherwise be reported as refused | none |
| List generation over every list change | yes | Stale lists overwrite newer state silently (round-3 M7) | none |
| Fingerprint | yes | Downstream change detection; a protocol field is expensive to add later | none |
| Retry of settings requests | no | A failed request fails the start visibly, and the user retries | Observed transient refusals from the adapter |
| Remembered Start anyway | no | Owner wants the notice each time | Owner request |
| Settings search | no | One section; nothing to search | More than three sections |
| Live settings change for running chats | no | Not qualified for any agent | A qualified mid-session mode change and an owner request |
| Model probe at Settings open | no | Costs a process per open | Users report an empty model list as a problem |
| Policing OMP extensions | no | User-trusted code; out of Kumiko's authority (ADR 0018 Consequences) | An extension that silently changes approvals in practice |

## Testing approach (ADR 0017)

- No test asserts elapsed time.
- **Settings request timeout:** driven by a fixture adapter that never answers `set_config_option`, with `options.settingsTimeout` set to zero. A peer that never answers makes expiry the only possible outcome, so a slow runner cannot change it.
- **No answer:** also covered by the fixture exiting.
- **Attach deadline:** keeps its existing tests.
- **Ordering:** checked by events. The settings event comes before ready; a lower-generation list is dropped; a late event of an earlier run is ignored.

## Risks / Trade-offs

- [Claude Code stops asking after the upgrade, because Full access is the new starting level] → Owner decision. The chat's *Started with Full access* line makes it visible from the first start, and the release note says so.
- [Profiles with managed arguments stop starting after the upgrade] → The list flags them, and the failed pane links to the form with its fixes.
- [OMP older than the settings minimum stops starting] → The pane names the minimum. The owner's OMP is 19.8.4.
- [A new Claude adapter version is refused until qualified] → **Start anyway** keeps Claude usable, with the notice.
- [A failed new start leaves a session record with no conversation] → Same as any early failure today. Continue re-applies settings.

## ADRs

- **In force, constraining this change:**
  - ADR 0002: versioned protocol.
  - ADR 0003: host-owned store and migrations.
  - ADR 0004 and ADR 0012: runtime adapters and evidence-based claims.
  - ADR 0014: drafts need a record.
  - ADR 0016 and ADR 0018: OMP RPC, admission and approvals.
  - ADR 0017: tests never gate on elapsed time.
  - ADR 0020: semantic theme for the new view.
- **To record during apply:** ADR 0023, *Kumiko-managed agent settings*. It records C1, C8 and C10:
  - one Permissions level, applied per session through each runtime's own session interface;
  - managed arguments banned from profiles;
  - editable built-ins through stored per-field edits;
  - confirmation before a session becomes ready;
  - no native config writes.

  It amends these decisions:
  - **ADR 0004 decision 2 and ADR 0012 decision 5:** for Claude settings, the advertisement is the `configOptions` in the session's own answer, not `initialize`. Qualification still needs the exact-version `settings` extra.
  - **ADR 0012 decision 4 and its Consequences:** built-ins stay detected in host memory, but stored edits now apply to them and they are no longer read-only.
  - **ADR 0016 decision 3:** OMP admission adds the settings minimum above 18.20.1. It is still minimum-version compatibility.
  - **ADR 0018 decision 1, for the approval policy only:** Kumiko now chooses OMP's approval mode per session through `--approval-mode`, and profile arguments may no longer set it. One-shot cards and declined dialogs are unchanged.

  The architecture file's ADR index and its Runtime protocols line are updated in the same task.

## Builder notes (prototype polish, not decisions)

- **Gear placement:** the drawing puts the gear in a title bar. Kumiko uses the native title bar, so the gear goes at the right end of the status bar.
- **Layout and theme:** the drawing's widths, colours and spacing are illustrative. Use the theme roles (ADR 0020) and existing row and button components.
- **Level picker:** the drawing's mapping table is the content to show. Its layout can follow the existing menu components.
- **Narrow window:** the 720 px switch can reuse the existing layout geometry helpers.
- **Pane status label:** the drawing labels the refused-start pane *Not started*, while other failures read *Failed*. Keep *Failed* if a separate label would add a new state to the pane model.
- **Copy:** copying a built-in now copies its whole launch (D3), so the copy runs the same adapter as the built-in.
