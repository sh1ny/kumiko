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
- `save` answers with an empty result (`runtime_profile_service.dart:292-294`), and the desktop lists again afterwards (`packages/desktop/lib/src/workbench_controller.dart:1143-1147`).
- `list` itself writes: it sets a missing default and refreshes a default's stored name (`runtime_profile_service.dart:122-156`).
- The desktop drops an older list answer only by request counter, and a failed list clears the shown list (`workbench_controller.dart:1117-1135`).

**Launch today.**
- The agent argv is the executable, then `profile.args`, then OMP's `--resume <file>` on Continue (`packages/host/lib/src/agent/agent_service.dart:1269-1273`).
- For a Claude profile whose executable is Node and whose overrides set no `PATH`, the environment puts Node's folder first on `PATH`. Otherwise it is the profile's overrides (`agent_service.dart:1097-1118`).
- OMP's version is probed by running the executable before launch (`agent_service.dart:1155-1170`). The minimum is 18.20.1 (`omp/version_probe.dart:3`).
- OMP Continue requires the profile's arguments to pass an allowlist (`agent_service.dart:1131-1137`). The allowlist holds passive flags, and `--mode rpc` must appear (`omp/omp_session_file.dart:85-125`). The allowlist refuses blank values and values starting with `-` or `@`. OMP starts apply no such check.
- `_open` returns only after the session exists. Start then answers with the new session id and the event channel (`agent_service.dart:863-874`). Continue answers with the event channel, adapter, capabilities, mode and tools; the desktop already knows the saved session id (`:1065-1078`).
- A new session's record is built and inserted in the `session/new` result callback (`agent_service.dart:1347-1365`).
- Registration publishes the session and binds its tool grant (`agent_service.dart:1631-1634`). For a new session it calls `ready()` (`:1713-1715`), then starts the attach deadline and the exit watcher (`:1720-1733`).
- On attach, the host publishes the session's state again and starts Continue's restoration (`agent_service.dart:1838-1845`). Restoration loads or resumes and then calls `ready()` (`:1866-1901`).
- A prompt is refused unless the session is idle (`agent_session.dart:317-325`), and `ready()` moves it from starting to idle (`:287-293`). Notices are ordered events on the session's event channel (`agent_session.dart:310-311`).
- The desktop drops agent state for a session id it does not know yet (`packages/desktop/lib/src/agent/agent_controller.dart:874-881`).
- Agent state travels as control notifications (`agent_service.dart:1668-1669`), and transcript events travel on the run's event channel (ADR 0012). Control keeps moving while an event channel waits for credit (ADR 0002).
- A failed session's exit notification carries `error`, `resumeReason` and `message`. While restoring, every failure becomes `resume-unavailable`; otherwise only protocol exceptions keep a message, and other errors become `adapter-exited` (`agent_service.dart:2402-2479`). The desktop shows those fields as the pane's error (`agent_controller.dart:2440-2452`).
- Close is accepted for any registered session, including one still starting (`agent_service.dart:2130-2140`).
- ACP `request` takes an optional timeout, and only some methods pass one: 60 s for `session/new` (`acp/acp_client.dart:172-213`, `:252-261`) and for `session/load` (`:273-281`). Pending timers count active time (`:551-590`) and pause while a notification is consumed, which can wait on desktop credit (`:352-368`, comment at `:270-271`).
- The attach deadline comes from `options.attachTimeout` (`agent_service.dart:1720`), an injectable option.
- Qualification is a literal list of adapter name, version and extras, today `0.99.1` with `load` and `resume` (`qualified_adapters.dart:1-14`).

**Store and protocol.**
- The store has a `setting(key, value)` table (`packages/host/lib/src/store/store.dart:90-93`). The last migration is `_v10RuntimeDefaults` (`store.dart:153`).
- Drafts are saved only for a session whose record exists (ADR 0014 decision 8).
- The protocol range is `VersionRange(4, 4)` (`messages.dart:309`). A control message is at most 1 MiB (`frame_codec.dart:10`).

**Desktop.**
- The workbench handles New terminal in an early key handler, before the focused view. It ignores the chord under a modal route or worktree creation (`packages/desktop/lib/src/workbench_page.dart:53-92`).
- Before the workbench document loads, the page shows only a loading or error message (`workbench_page.dart:103-125`). After that it shows the workbench with the status bar, which holds global actions (`workbench_page.dart:340-400`).
- Kumiko keeps the native Windows window and caption buttons (`docs/adr/0020-desktop-semantic-theme.md:17`).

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
  - Domain validation checks the values and the Model bound: at most 256 bytes, not blank, no control character, and not starting with `-` or `@`, so OMP's Continue allowlist accepts it as a value.
  - The new fields count toward the existing 12 KiB encoded profile bound.
- **Rejected:** One `settings_json` column, which hides the fields from SQL checks and from the migration test. Storing the settings in `args`, which is exactly the bypass of round-3 C2.
- **Reversal cost:** medium (stored format)
- **Important:** yes, binds future changes (data format)
- **Chosen by:** agent

### D3: Built-in edits are stored per field and projected in one place

- **Choice:**
  - **Edits table.** New table `runtime_builtin_edit(id TEXT PRIMARY KEY, runtime_kind TEXT NOT NULL, edits_json TEXT NOT NULL, updated_at TEXT NOT NULL)`, keyed by the built-in id. `edits_json` is an object over a closed key set: `name`, `executable` (Codex and OMP only), `program` (Claude only, D9), `args` (extras after the detected base), `env`, `model`, `reasoningEffort` and `permissions`. An absent key keeps the detected value, and `null` clears an optional field. Encoded edits are at most 8 KiB.
  - **Projection.** One host function, `composeBuiltin(detected, edits)`, builds the profile. On the wire a built-in carries `baseArgs`, its detected base (script, `app-server`, `--mode rpc`), and `args`, its extras; user profiles leave `baseArgs` out.
    - `launchArgs(profile)` is `baseArgs + args`. Every reader goes through it: the managed-argument check (D6), the OMP Continue allowlist, launch, and Copy.
    - The Claude `program` reaches the environment as `CLAUDE_CODE_EXECUTABLE` in one function, `launchEnv(profile)`, used by launch and Copy. `launchEnv` holds only stored overrides: the profile's `env` plus that program entry.
    - The inherited process environment is not part of `launchEnv`. The host still builds the Node `PATH` at process start, as today (`agent_service.dart:1086-1118`), so Copy never stores an inherited or constructed `PATH`.
  - **Copy name.** Copy, of a built-in or a user profile, names the new profile `<name> copy`. When that would pass the 256-byte name limit (`profile.dart:12-13`, `:190-199`), the original name is shortened at a character boundary so the result fits, before ` copy` is added (`runtime_profiles_dialog.dart:654-658` appends it unbounded today).
  - **Copy of a built-in.** It becomes a user profile with the composed profile's executable (the edited Command for Codex and OMP, else the detected one), `launchArgs` as its `args`, and `launchEnv` as its `env`. The program becomes `CLAUDE_CODE_EXECUTABLE`, since user profiles have no `program`. Model, effort and permissions are copied as set.
  - **Save and Reset.** Saving a built-in writes only the keys that differ from detection. It is refused if `baseArgs` differ from the detected base (`builtin-base-readonly`) or the encoded edits pass 8 KiB. Reset, or a save that restores every detected value, deletes the edits row. If the runtime later disappears, there are no edits to retain; any default naming that built-in remains unavailable.
  - **Limits.** A composed built-in must also be valid as its own Copy, that is as a user profile (`profile.dart:16-23`, `:201-233`; decoder `messages.dart:1179-1197`, `:1874-1890`):
    - `baseArgs` plus `args` at most 256 arguments, each at most 4 KiB;
    - `env` plus the `CLAUDE_CODE_EXECUTABLE` entry, when a program is set, at most 128 entries;
    - the composed wire profile, `baseArgs` included, at most 12 KiB − 256 B encoded, so the copy, which adds at most the `CLAUDE_CODE_EXECUTABLE` key, stays under 12 KiB.

    A save whose composition breaks any of these is refused (`invalid-profile`, naming the limit). If a later detection breaks one (a longer path, a longer base), that built-in is reported as retained edits with reason `over-limit`, is not launchable, and offers Reset.
  - **Not detected.** A built-in that is not detected in this host run but has an edits row is reported in a separate list field, `retainedEdits: [{id, runtimeKind, name, reason}]` (`not-detected` or `over-limit`), never in `profiles`. Default resolution, the picker and the launcher read only `profiles`. A default naming that id therefore stays unavailable, as today. The desktop shows the retained row in its group with Reset only.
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
  - The run's settings event carries the fingerprint of the run's launch plan (D15). For **Start anyway** that is the launch without settings.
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
  - **Matching.** A token matches when it equals the flag or starts with `flag=`. Its span is that one token for `flag=value` and for a flag without a value. Only the bare spelling of a value-taking flag (`--thinking high`) also takes the next token, when that token exists and does not start with `-`; `--thinking=high` never takes the next token. A value-taking flag with no value spans one token and has no conversion.
  - **Where it is checked.** The check runs on `launchArgs`:
    - validation refuses a save with `runtime-argument-conflict {flag, field}`;
    - the list reports the matches (see **Report**);
    - `_open` checks before the version probe or any launch, so start and Continue are refused with the same error and no process starts.
  - **The form's fixes.** **Use <value> for this profile** is offered only when every match for that field converts to the same value. **Remove the argument** removes the spans of all matches. Stored profiles are never rewritten.
  - **Report.** The list reports matches per profile deduplicated by flag: `[{flag, field, count, convertible}]`, at most one entry per listed flag (seven for OMP). `count` is the number of matches of that flag. `convertible` is true when every occurrence of the flag has a defined lossless conversion and all occurrences convert to the same field value. A flag that takes no value converts by itself (`--auto-approve` to Full access); an occurrence of a value-taking flag without a value has no conversion. The report never carries a value or a span: the desktop holds the profile's arguments and computes the conversion and the spans with the same shared parser.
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
  - **Failure.** Any refusal, other value, missing option, malformed answer, adapter exit or expired bound goes through `_finishFailure`, the existing path for a session that fails after attach. The session never became idle, so no prompt was accepted, and the unit ends through the existing exit handling.
  - **Settings phase.** The registered run holds `settingsPhase`, the field being applied. The host sets it before sending each request and clears it once the settings are confirmed. Whichever producer claims termination first (`_watchExit`, client termination at `:2359-2385`, the request failure), `_finishFailure` classifies the end by that state: with a phase set, an adapter exit or closed connection is reported as an exit while applying that field. Cleanup ownership and Close are unchanged.
  - **Failure report.** `_applySettings` throws a typed `SettingsFailure {field, kind, detail}`, with `kind` one of `refused`, `other-value`, `missing-option`, `malformed`, `timeout` or `exited`. `_finishFailure` maps it before its restoring branch, for both new starts and Continue:
    - `error: settings-not-applied`, `resumeReason: null`;
    - `message`: `<field>: <kind>` plus the detail. For `refused` the detail is the adapter's message, redacted and clamped to 4 KiB like restore errors. For `other-value` it is the requested and reported values.
    - An adapter exit while applying stays `adapter-exited`, with the message `while applying <field>`.

    The desktop shows the message in the failed pane as it does today. A Continue that fails this way therefore reads *settings not applied* rather than *resume unavailable*, and the saved record is unchanged.
  - **The record after a failed new start.** It stays, like a record for any session that fails after creation. A later Continue applies and confirms the settings again, so the record never leads to an unconfirmed turn.
  - **Deadline.** Each request passes an explicit timeout from `options.settingsTimeout`, which defaults to 60 s. Like `session/load` it counts active time and pauses while a notification is consumed.
  - **Backpressure.** A desktop that stops granting credit while the adapter sends notifications holds the deadline, as replay does today. That is deliberate: a credit stall is the desktop's own state, not the adapter's fault. The pane stays *Starting* with *Applying settings*, its Close stays available and ends the unit (`agent_service.dart:2130-2140`), and when credit returns the deadline resumes where it stopped.
- **Rejected:** Applying settings inside `_open`, before the answer. Registration already made the session ready and started the attach deadline, and the desktop cannot yet see the session (round-4 C1, C2). Provisional registration with a separate publication step, which duplicates Continue's after-attach path. Passing settings as `_meta` on `session/new`, which no qualified adapter documents and nothing confirms. Environment variables, which carry no permissions and are not confirmed.
- **Reversal cost:** medium
- **Important:** yes, changes behaviour users see
- **Chosen by:** agent

### D8: An unqualified Claude adapter is refused unless the start asks for Start anyway

- **Choice:**
  - `agent/start` gains `startAnyway: bool`, default false.
  - After `initialize`, the host checks the adapter version. If its qualified entry lacks `settings` and `startAnyway` is false, a new Claude start fails with `settings-unqualified {adapterName, adapterVersion}` before `session/new`. This error is used for nothing else, so the desktop offers **Start anyway** exactly when a new Claude Code start fails with it. Nothing is registered, the `_open` failure path ends the unit, and no record is inserted.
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
  - Every run publishes one new agent event, `settings`, on its event channel after attach. Claude enqueues it before host readiness; new OMP and Codex sessions may already be ready on the host when it is enqueued. It is either `{applied: true, level, inPlaceOf?, model?, effort?, appliedBy, fingerprint}` or `{applied: false, reason, adapterVersion?, fingerprint}`.
  - The host enqueues it after attach, so the desktop has already registered the session and its channel.
  - Each start or Continue has its own channel, so an event belongs to exactly one run and is shown once.
  - The chat shows it as the *Started with* line. The line lives in the chat's in-memory transcript, like other Kumiko notices, and is not saved.
  - OMP sends it with `appliedBy: commandLine` and Codex sends `{applied: false, reason: 'agent-config'}` until `codex-session-speed`. For both, the host enqueues it on attach as the run's first Kumiko event, before restoration starts.
  - **Readiness barrier.** The event channel and the ready state travel separately: state as control, the event as data, and control may run ahead while the channel waits for credit (ADR 0002). So the desktop, not the host, holds the barrier. A chat link accepts a prompt only when the host state is idle **and** the link has processed that run's settings event. Until then the composer is disabled with *Waiting for the session's settings*.
    - The barrier applies to every runtime, to new starts and to Continue, and to **Start anyway**. The not-applied warning is therefore always on screen before the first prompt.
    - If the event channel ends before the settings event and before the exit's final event count, the link stays without prompts and shows the stream failure, as a premature end of stream does today (`agent_controller.dart:1916-1942`). Close stays available.
    - A run that failed while applying settings is complete without a settings event: its exit notification carries `settings-not-applied` (D7) and its final event count. When the link has received that count, the desktop shows the settings failure, never a stream failure, through the existing failed-exit path (the same lines). The channel lifecycle is unchanged: the channel ends only after release, so an end before the exit is still a premature end. Tests deliver the exit and the last event in both orders, including a failed run with zero events, and keep a separate premature-end case that shows the stream failure and Close.
    - Claude enqueues its settings event before calling `ready()`. Because control and event delivery are independent (ADR 0002 decision 5 sends pending control first), ready may arrive first even with event credit available. The desktop always waits for both.
- **Rejected:** A control notification sent before attach, which the desktop drops for an unknown session (`agent_controller.dart:874-881`). Putting it in the start result, because Continue's settings are known only after restoration. A host-side barrier that holds `ready()` until the event is delivered, because delivery waits on desktop credit and control must not (ADR 0002).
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
  - **Config overlays.** A `--config` overlay may set `tools.approvalMode`, which `--approval-mode` overrides. The live settings probe records this precedence for each supported native mode.
  - **Continue allowlist.** On Continue the allowlist (`omp_session_file.dart:85-125`) is checked on the settings arguments followed by `launchArgs`. The settings arguments are allowlisted flags, and D2's Model rule keeps their values acceptable. A profile with a start-only argument such as `--append-system-prompt` is still refused for Continue, as today.
  - **Settings minimum.** It comes from a separately owner-approved live settings probe of an exact installed OMP version. The candidate is 19.8.4. Each trial uses Kumiko's launch order with settings first, then `--config <scratch overlay>` and `--mode rpc` in the profile arguments. The overlay's `tools.approvalMode` must differ in at least one expected outcome: a scratch edit asks in `always-ask`; a scratch edit runs without asking and a scratch command asks in `write`; a scratch command runs without asking in `yolo`. The record in `docs/qualification/omp-rpc.md` names the approval, version, OS, Kumiko revision, argv order, selected model and effort, and observations per mode. Missing observations are unverified and leave the minimum unset. These probes establish admission for settings only. Full OMP qualification still needs its own owner-approved Windows desktop walk.
    - The version probe already runs before launch (`agent_service.dart:1155-1170`).
    - An OMP at or above 18.20.1 but below the settings minimum is refused after the version probe and before the session process starts, with `settings-version-unsupported`, naming the version and the minimum. No **Start anyway** applies.
    - Newer versions follow minimum-version compatibility, as other OMP features do. This amends ADR 0016 decision 3's admission and ADR 0018 decision 1 (ADR section).
  - **Deliberate gap.** OMP extensions loaded with `-e`, and OMP's own configuration other than what `--approval-mode`, `--model` and `--thinking` override, are user-trusted inputs that could change behaviour. Kumiko chooses and passes the native mode; it does not enforce OMP's behaviour against user-installed code (C15).
- **Rejected:** Appending the settings after the profile's arguments, because a trailing value-taking flag or a terminator could swallow them (round-4 C5). Validating OMP start profiles against the Continue allowlist, which refuses many working start profiles. An exact-version gate, which ADR 0018 decision 5 rejects for OMP. Starting older OMP without the arguments, which would show a level that does not apply.
- **Reversal cost:** low
- **Important:** yes, changes behaviour users see
- **Chosen by:** agent; owner approved the separate live RPC probe and desktop walk evidence paths.

### D14: Protocol 5 and store 11 in one step

- **Choice:** Protocol range `VersionRange(5, 5)`, taking the next number from whatever main has when this change is built. Store migration `_v11ProfileSettings` adds the columns and the table in one transaction, with no data rewrite.
- **Rejected:** An optional capability on protocol 4. The desktop and host ship together, so a second code path buys nothing.
- **Reversal cost:** low
- **Important:** yes, binds future changes (protocol and store)
- **Chosen by:** agent

### D15: Each start or Continue captures one launch plan

- **Choice:**
  - At the start of `_open`, after the profile is found, the host resolves once an immutable `LaunchPlan`: the composed profile, `launchArgs`, `launchEnv`, the settings arguments, `effectiveSettings` with the all-agents level read at that moment, and the fingerprint.
  - Everything in that run reads the plan: the executable, argv and environment, the managed-argument check, `_applySettings` and its confirmation, and the settings event with its fingerprint.
  - A profile or level edit after capture changes nothing for that run, even before attach. It applies from the next start or Continue, and the list's fingerprint then differs from the run's.
- **Rejected:** Reading the profile and level again when settings are applied, which can combine an old launch with new settings (round-2 M7).
- **Reversal cost:** low
- **Important:** yes, changes behaviour users see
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
| D3 | Built-in edits | Per-field edits, one launch projection, no row after restoring every detected value, retained edits apart | Full copy; editable base; flagged placeholder | medium | yes | agent; clearing on save approved by user |
| D4 | Effective settings | One host resolver: Applied or NotApplied | Desktop resolves; nominal Codex level | low | yes | agent |
| D5 | Change detection | Fingerprint of resolved launch inputs | Requested-settings hash; revision counter | low | yes | agent |
| D6 | Managed-argument checks | Save, list, start, Continue; spans and lossless conversions | Argument wins; strip; save only; convert all | medium | yes | agent |
| D7 | Claude settings path | After attach, combined confirmation, session-answer advertisement | Inside `_open`; provisional registration; `_meta`; env | medium | yes | agent |
| D8 | Start anyway | `startAnyway` flag for one start, notice in chat | Remembered waiver; hard refusal | low | yes | user |
| D9 | Claude Command | `CLAUDE_CODE_EXECUTABLE` | Node path; parse argv | low | yes | agent |
| D10 | Mutation answers | Snapshot built inside the transaction; generation covers every list change | Empty answers; separate setDefault; commit then build | low | yes | agent |
| D11 | Applied settings | Ordered `settings` event of the run, after attach; desktop readiness barrier | Control notification before attach; start result; host-side barrier | low | yes | agent |
| D12 | Model list | This host run's reports, bumping the generation | Probe adapter; store list | low | no | agent |
| D13 | OMP settings | First on the command line; settings minimum from separately approved live RPC probes, not the full desktop walk | Appended last; allowlist for starts; exact-version gate; no arguments | low | yes | agent; probe boundary chosen by user |
| D14 | Versions | Protocol 5, store 11 | Capability on protocol 4 | low | yes | agent |
| D15 | Launch capture | One immutable launch plan per start or Continue | Re-reading at settings time | low | yes | agent |

## Assumptions

- **A1:** OMP's `--approval-mode`, `--model` and `--thinking` behave in RPC mode as `--help` describes, and `--approval-mode` wins over `tools.approvalMode` from a `--config` overlay. Not checked because it needs a separately approved live run of each supported native mode against a real model. Depends on it: D13 and task 1.3. If a mode does not behave as described, stop under the drift rule before changing the support table or recording a minimum.
- **A2:** Claude ACP 0.99.1 accepts `bypassPermissions` on Linux and macOS when not running as root, and answers `session/load` and `session/resume` so that settings can be set and confirmed afterwards. Not checked because only a Windows new-session probe was run. Depends on it: D7, D8 and the Claude qualification task. If a case fails, the session fails visibly (D7), and the qualification record names it.
- **A3:** The observations in Context marked as provisional (adapter options, `CLAUDE_CODE_EXECUTABLE`, OMP `--help`) come from installed packages outside the repository. Not checked in-repo because they are third-party. Depends on it: D7, D9 and D13, through the two qualification tasks that record them.

## Carried constraints

- **C1:** The level the user sees must be the level Kumiko selected and passed through the runtime's own interface. No profile argument, environment variable or adapter default may silently override it. A kind that cannot apply or confirm a level reports so instead of showing one. Kind: invariant. Destination: ADR 0023.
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
- **C15:** Kumiko chooses and passes the native mode; it does not enforce a runtime's behaviour against user-installed code or configuration it does not override (OMP extensions loaded with `-e`, OMP config other than the three settings flags). Kind: deliberate gap. Destination: ADR 0023.
- **C16:** A chat accepts a prompt only after the desktop has processed that run's settings event, for every runtime, start and Continue. Readiness on control alone is never enough. Kind: invariant. Destination: spec: specs/agent-sessions/spec.md → Requirement: A chat accepts prompts only after showing its settings.
- **C17:** A start or Continue resolves its launch plan once, and every later step of that run reads the plan. Kind: invariant. Destination: doc comment: `packages/host/lib/src/agent/agent_service.dart` `LaunchPlan`.
- **C18:** `settings-unqualified` is used only for a new Claude start without settings evidence, and only it offers **Start anyway**. Other settings refusals use their own codes. Kind: invariant. Destination: spec: specs/workbench-layout/spec.md → Requirement: A failed start offers another profile of the same agent.
- **C19:** The fingerprint represents resolved launch inputs, not requested settings or a stored profile revision. Equivalent native modes give the same fingerprint, unapplied settings are excluded, and a **Start anyway** run fingerprints the launch without Kumiko's settings. Kind: invariant. Destination: spec: specs/desktop-host-protocol/spec.md → Requirement: Each profile carries a fingerprint of its launch.
- **C20:** The settings minimum comes from separately owner-approved live RPC probes of the three native modes, not fixtures or the Windows desktop walk. Those probes do not count toward full OMP qualification, which still requires its own owner-approved Windows desktop walk. Kind: invariant. Destination: spec: specs/omp-sessions/spec.md → Requirement: Real OMP qualification is recorded separately from regression tests.
- **C21:** A save that restores every detected value removes the built-in's edits row. Runtime disappearance alone never clears stored edits or changes an existing default. Kind: invariant. Destination: spec: specs/agent-runtimes/spec.md → Requirement: A built-in profile stores only the edits made to it.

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
| Built-in edits | Host `RuntimeProfileService` save and reset | Until Reset or a save restoring every detected value | Deleted by either; otherwise kept when not detected | Store `runtime_builtin_edit` |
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
| `_applySettings`: refused, other value, missing option, final mismatch, exit, bound | `_finishFailure` with `settings-not-applied` (or `adapter-exited` while applying); no prompt accepted; unit ends | User picks another profile or edits this one; Continue re-applies | Yes | User: pane names field, kind and reason |
| Desktop withholds credit while settings apply | Deadline held; pane *Applying settings* | Credit returns, or the user closes | Yes | User: pane state; Close available |
| Event channel fails before the settings event | Link never accepts prompts | Close; Continue later | Yes | User: stream failure shown |
| Desktop never attaches | Existing attach deadline closes the session | n/a | n/a | Log; the pane never showed the session |
| Unqualified Claude adapter | Start refused before `session/new`, nothing registered | **Start anyway** or another profile | Yes | User: pane names the version |
| Managed argument stored | Start or Continue refused before any process | Fix in Settings | Yes | User: pane and list name flag and field |
| OMP below settings minimum | Start refused after the version probe, before the session process, `settings-version-unsupported` | Update OMP | Yes | User: pane names version and minimum; no Start anyway |
| List request fails | Shown list kept | Next list | Yes | User: error shown beside the list |
| Built-in not detected | Retained edits shown, not launchable | Install, or Reset | Yes | User: row says not detected |

## Resource Bounds (FULL)

The 12 KiB bound is on a profile's encoded JSON (`messages.dart:1885-1890`), so it already includes escaping.

| Queue / buffer / cache / transfer | Bound | At the bound | Timeout | At 10x / 100x |
|---|---|---|---|---|
| Runtime list answer | User profiles 64 × 12 KiB = 768 KiB. Built-ins 3 × 12 KiB = 36 KiB (D3). Status 67 × 1.25 KiB ≈ 84 KiB (below). Models 3 × 32 × 516 B ≈ 49 KiB. Defaults 3 × < 1 KiB (kind, id ≤ 128 B, name ≤ 256 B escaped to ≤ 512 B, reason). Retained edits 3 × < 1 KiB. Generation and envelope < 1 KiB. Total ≈ 943 KiB, under 1 MiB | Each mutation's snapshot is size-checked before commit (D10). `list` reports `list-too-large` if it is ever reached. A boundary test encodes and decodes the worst reachable case | n/a | Fixed counts; does not grow with use |
| Per-entry status | Settings: level and in-place-of enums ≤ 40 B, appliedBy ≤ 16 B, or not-applied reason ≤ 32 B. Model and effort are profile fields, not repeated here. Managed matches: ≤ 7 entries, each `{flag ≤ 20 B, field ≤ 20 B, count ≤ 3 digits, convertible}` with keys ≈ 100 B, so ≤ 700 B. Edited flag ≤ 20 B. Fingerprint 64 B. Keys and punctuation ≤ 200 B. Total ≤ 1,072 B, budgeted at 1.25 KiB | n/a | n/a | Fixed |
| Composed built-in | ≤ 256 arguments with `baseArgs`, ≤ 128 env entries with the program entry, ≤ 12 KiB − 256 B encoded | Save refused `invalid-profile`; after redetection reported as retained edits `over-limit` | n/a | Three at most |
| Copy of a built-in | Composed ≤ 12 KiB − 256 B, plus `CLAUDE_CODE_EXECUTABLE=` (< 32 B); name ≤ 256 B after the bounded copy suffix | Fits a user profile by construction | n/a | n/a |
| Reported models | ≤ 32 ids × ≤ 256 B, no control characters, per kind | Extra ids dropped, longer or invalid ids skipped | n/a | Fixed |
| Settings requests per start | ≤ 3 sequential ACP requests | n/a | `options.settingsTimeout` (60 s) per request, active time; held during credit stalls (D7) | n/a |
| Settings failure message | ≤ 4 KiB, redacted | Clamped with `[truncated]` | n/a | Fixed |
| Managed-argument scan | ≤ 256 arguments × ≤ 4 KiB per profile (existing bounds) | n/a | n/a | Linear in a fixed bound |

The boundary test (C13) uses reachable maximum states only:
- 64 user profiles at 12 KiB with escaping strings;
- user profiles stored before this version holding every OMP managed flag, loaded from a store fixture rather than saved;
- three built-ins at the composed limit with 4 KiB detected paths;
- full model lists.

## Flow & State Gaps (FULL)

- **List answered before a mutation commits, arriving after its answer:** its generation is lower, so the desktop drops it (D10).
- **Model report and mutation race:** both bump the generation in the host's single list owner. The later snapshot carries both changes.
- **Failed list after a successful mutation:** the shown list stays. The mutation's own answer already carried the post-change list.
- **Profile edited while its chat runs:** the chat is unchanged (C9). The next start or Continue uses the new settings, and the fingerprint shows the difference (D5).
- **Level changed between list and start:** the start captures the level in its launch plan (D15). The chat line shows the plan's settings, not what the list showed.
- **Profile or level edited after capture, before attach:** the run keeps its plan, and the list's fingerprint differs from the run's (D15).
- **Settings event stalled behind credit while ready arrives:** the composer stays off until the event is processed (D11).
- **Event channel fails before the settings event:** no prompt is ever accepted on that link; the pane shows the stream failure and Close (D11).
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
| Policing OMP extensions | no | User-trusted code; Kumiko passes the mode and does not sandbox the runtime (C15) | An extension that silently changes approvals in practice |
| Desktop readiness barrier | yes | Without it the first prompt can run before the level or the Start anyway warning is shown | none |
| Launch plan per run | yes | Without it an edit before attach can mix revisions in one run | none |

## Testing approach (ADR 0017)

- No test asserts elapsed time.
- **Settings request timeout:** the fixture adapter acknowledges receiving `set_config_option` and never answers. After that acknowledgement the test fires the pending settings deadline through an injected timer. It asserts the *settings not applied* timeout in the pane, that no prompt is admitted, and that the unit is settled once. No real timer expiry is an expected outcome.
- **No answer:** also covered by the fixture exiting.
- **Attach deadline:** keeps its existing tests.
- **Credit stall:** the fixture sends notifications during `set_config_option` and the test withholds credit at a known event. With the same injected clock, the test advances time while credit is withheld and asserts the deadline has not fired; it then either grants credit (the remaining budget resumes and settings are confirmed) or sends Close (unit ends).
- **Exit race:** controlled completions order the adapter exit before and after the request failure, for a new start and for Continue. Both orders show the same exit while applying that field, and the unit is settled once.
- **Readiness barrier:** desktop tests deliver the idle state before the settings event through controlled completions, with event credit available and with it withheld, and assert the composer stays disabled until the event is processed.
- **Launch plan:** a host test holds attach, saves the profile and the level, then attaches, and asserts the applied settings and fingerprint are the captured ones.
- **Ordering:** checked by events. For Claude the host confirms settings before `ready()`; on the desktop, ready may arrive before the settings event and the composer waits for both; a lower-generation list is dropped; a late event of an earlier run is ignored.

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
- **To record during apply:** ADR 0023, *Kumiko-managed agent settings*. It records C1, C8, C10 and C15:
  - one Permissions level, applied per session through each runtime's own session interface;
  - managed arguments banned from profiles;
  - editable built-ins through stored per-field edits;
  - confirmation before a session becomes ready;
  - no native config writes.

  It amends these decisions:
  - **ADR 0004 decision 2 and ADR 0012 decision 5:** for Claude settings, the advertisement is the `configOptions` in the session's own answer, not `initialize`. Qualification still needs the exact-version `settings` extra.
  - **ADR 0012 decision 4 and its Consequences:** built-ins stay detected in host memory, but stored edits now apply to them and they are no longer read-only.
  - **ADR 0016 decision 3:** OMP admission adds the settings minimum above 18.20.1. It comes from the live settings probe, not full OMP qualification, which remains outside the admission gate. It is still minimum-version compatibility. The `omp-sessions` admission and qualification requirements are modified to match.
  - **ADR 0018 decision 1, for the approval policy only:** Kumiko now chooses OMP's approval mode per session through `--approval-mode`, and profile arguments may no longer set it. One-shot cards, declined dialogs, no synthetic prompts and the not-a-sandbox notice are unchanged. The `omp-sessions` spec is modified to match.

  ADR 0023 also records C15.

  The architecture file's ADR index and its Runtime protocols line are updated in the same task.

## Builder notes (prototype polish, not decisions)

- **Gear placement:** the drawing puts the gear in a title bar. Kumiko keeps the native window chrome (ADR 0020), so the gear goes at the right end of the status bar. This is a placement choice, not a platform limit.
- **Layout and theme:** the drawing's widths, colours and spacing are illustrative. Use the theme roles (ADR 0020) and existing row and button components.
- **Level picker:** the drawing's mapping table is the content to show. Its layout can follow the existing menu components.
- **Narrow window:** the 720 px switch can reuse the existing layout geometry helpers.
- **Pane status label:** the drawing labels the refused-start pane *Not started*, while other failures read *Failed*. Keep *Failed* if a separate label would add a new state to the pane model.
- **Copy:** copying a built-in now copies its whole launch (D3), so the copy runs the same adapter as the built-in.
