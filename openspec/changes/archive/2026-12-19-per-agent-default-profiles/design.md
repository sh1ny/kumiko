# Design

## Triage

| Trigger | Applies? | Evidence |
|---|---|---|
| T1 Components (new component, or 3+ with directed relationships) | yes | Host profile service, store migration, protocol, desktop launcher, picker and profiles section all change and depend on each other; the profiles section becomes its own widget (D8). |
| T2 State (persistent state, caches, 3+ state machine) | yes | A new stored table of per-kind defaults replaces the `default_runtime` setting (`packages/host/lib/src/agent/runtime_profile_service.dart:13`, `:91-104`) |
| T3 Concurrency (background work, workers/isolates, async, retries) | yes | `runtime/list` writes an automatic default inside a read path (`runtime_profile_service.dart:116-124`); launch flows await the host across dialogs (`packages/desktop/lib/src/workbench_controller.dart:1021-1052`). |
| T4 Boundaries (data format, migration, shared interface, IPC, external) | yes | Store migration step, the `runtime/list` result shape (`packages/host_protocol/lib/src/messages.dart:1919-1944`). |
| T5 Volume (grows without a fixed bound) | no, by D11 | Today any non-empty kind is accepted on save (`packages/domain/lib/src/profile/profile.dart:154-168`) and removal keeps the default (`runtime_profile_service.dart:217-228`), so per-kind rows could grow with kind churn. D11 admits only supported kinds on save, and D4 reports only supported kinds, so rows and the reported list are bounded by `supportedRuntimeKinds` (`messages.dart:103`) plus kinds of profiles stored before this change (at most `maxUserProfiles`, 64, `profile.dart:8`). |
| T6 Risk (security, money, data loss, unrecoverable user data) | yes | The migration touches the owner's stored profiles and default, which the owner cannot easily recreate. |

TIER: FULL

## Context

The proposal (`proposal.md`) states the problem and the approved mockup (`design/per-agent-default-profiles/index.html`). What the approach has to fit:

- **One global default today.** The host stores one id under the `setting` key `default_runtime` (`runtime_profile_service.dart:13`, `:91-104`; table at `packages/host/lib/src/store/store.dart:90-93`). `list()` reports it as `defaultId`, `defaultAvailable` and `defaultReason`, and stores the first listed profile as the default when none is stored (`runtime_profile_service.dart:106-136`). The first user save also sets one when none is stored, preferring the Claude, then Codex built-in (`:207-211`). Removing a profile leaves the default as it is (`:217-228`). `setDefault` accepts any detected or stored id (`:230-243`).
- **A profile's kind can change today.** The editor keeps the id of an edited profile and lets the kind be changed (`packages/desktop/lib/src/agent/runtime_profiles_dialog.dart:270-276` keeps the id; the kind field and its `onChanged` are at `:450-473`), and the host updates `runtime_kind` on an id conflict (`runtime_profile_service.dart:178-205`). The editor makes fresh ids that are independent of names (`workbench_controller.dart:1131`), so an id is often not the name the user sees. Stored profiles are listed by `created_at, rowid` (`runtime_profile_service.dart:73-75`).
- **Built-in ids encode their kind.** Detected profiles have the ids `builtin:claude-code`, `builtin:codex` and `builtin:omp` (`packages/host/lib/src/agent/adapter_detector.dart:15-17`) and are never stored (`store.dart:102-104`). Stored profiles carry `runtime_kind` (`store.dart:107-116`), and saved session records carry both `runtime_kind` and `runtime_profile_id` (`store.dart:118-122`).
- **Migrations** run one step per transaction under `BEGIN IMMEDIATE`, bump `PRAGMA user_version`, and roll back on failure (`store.dart:267-280`). Main is at store version 8 (`store.dart:148`, the `_v8Surfaces` step); `project-frame` adds version 9.
- **Protocol.** `RuntimeListResult` has a single `defaultId`, `defaultAvailable` and `defaultReason` (`messages.dart:1919-1944`). `runtime/setDefault` takes `{id}` (`messages.dart:1962-1968`). The protocol range is `VersionRange(2, 2)` on main (`messages.dart:295`); `project-frame` moves it to 3. The supported kinds are `['claude-code', 'codex', 'omp']` (`messages.dart:103`).
- **Host default use.** `agent/start` without a profile id takes the global default and refuses it when its kind differs from the requested one (`packages/host/lib/src/agent/agent_service.dart:818-835`). Continue falls back to the global default when the saved profile is gone and then refuses a kind mismatch (`agent_service.dart:1020-1038`). Neither error names the kind when the default is unavailable (`agent_service.dart:825-829`, `:1028-1033`). The desktop passes `runtimeKind` on every start: `AgentController.start` puts it into `AgentStartParams` (`packages/desktop/lib/src/agent/agent_controller.dart:1287-1293`), from the launcher (`workbench_controller.dart:1075-1081`) and from fresh recovery (`agent_controller.dart:1547-1554`).
- **Desktop launch.** `launchAgent` lists profiles again before choosing (`workbench_controller.dart:1020`), filters them by kind and starts the global default only when it has the requested kind; otherwise it returns `chooseProfile` with "The default profile is for another runtime" (`workbench_controller.dart:1029-1052`). `refreshRuntimes` returns null when the host is unavailable or the list fails, and shows the failure (`workbench_controller.dart:938-958`); save, remove and set default each await it after their host call (`workbench_controller.dart:960-973`). Continue asks the picker only after the host answers `no-runtime-profile`, lists again, and continues the same saved session with the picked id (`agent_controller.dart:1394-1445`). Fresh recovery (`newSession`) narrows the list to the pane's kind and keeps the global default only when it has that kind (`packages/desktop/lib/src/agent/agent_controller.dart:1479-1490`, `:1513-1518`). A failed start ends the link with state *failed* (`agent_controller.dart:2451-2456`), and New session is offered whenever a pane's link has ended (`agent_controller.dart:473-474`; button at `packages/desktop/lib/src/agent/agent_pane_view.dart:307-323`).
- **Desktop UI.** The + menu has six agent entries: Claude Code, Codex and OMP, each with a "... with runtime profile..." twin, plus "Runtime profiles..." (`packages/desktop/lib/src/workbench_page.dart:1004-1072`). The picker is a flat list (`runtime_profiles_dialog.dart:20-60`). The profiles dialog shows one "(default)" across all kinds and "Set default" on other rows (`runtime_profiles_dialog.dart:376-392`). On `project-frame`, the same menu is rebuilt as a table of entries and the empty state gains one "New agent chat" button, which starts Claude Code.
- **Orca, behaviour only.** Orca keeps a separate active account per agent provider and uses it for every new launch of that agent without asking; the selection is changed from a switcher or settings (observed with `orca account select --help` and `orca account list`). No Orca code was read.

## Decisions

### D1: Store defaults in their own table, one row per runtime kind

Store schema version: 10 (version 9 added `frame_preference`).

- **Choice:** A new store version creates `runtime_default(runtime_kind TEXT PRIMARY KEY, profile_id TEXT NOT NULL, profile_name TEXT NOT NULL)`. No foreign key to `runtime_profile`, so built-in ids and removed profiles can stay named, as today (`store.dart:102-104`). `profile_name` is the name the profile had when it was last seen as the default: written when the default is set or chosen, updated when that profile is saved under a new name, and updated by a list that finds the default available under another name. It is what the launcher shows once the profile is gone; a legacy default whose name is no longer known stores its id there. A new kind (agy, pi) is a new row, with no schema change.
- **Rejected:** One `setting` row per kind (`default_runtime:<kind>`), because the kind would be parsed back out of a key string in the shared settings bag, and nothing would stop a malformed key. A JSON map in the single `default_runtime` row, because every set would rewrite every kind's default and the old value would lose its meaning in place.
- **Reversal cost:** medium (a later store step can move the rows)
- **Important:** yes, binds future changes (stored data format)
- **Chosen by:** agent

### D2: Migrate today's default to its own kind; leave the old setting

- **Choice:** The migration step reads `default_runtime` and finds its kind: from the built-in id (`builtin:<kind>` for the three known built-ins), else from `runtime_profile.runtime_kind`, else from the newest `agent_session` row naming that profile id (by `updated_at`, then `rowid`, both descending). A kind found → one `runtime_default` row. None found → no row. The `default_runtime` row stays, unchanged and unread, as `working_set` did at store version 8 (`store.dart:151-154`). Profiles are not touched.
- **Rejected:** Deleting `default_runtime`, because keeping it costs nothing and leaves the owner's old value in place if the step is ever investigated. Assigning an unattributable default to Claude Code, because that would invent a default the user never set.
- **Reversal cost:** high (it rewrites the owner's stored defaults); the evidence that settles it is the migration test over the cases in the `agent-runtimes` delta, run against a copy of a version-8/9 store holding real profile rows.
- **Important:** yes, high reversal cost and binds future changes
- **Chosen by:** agent

### D3: Choose a default per kind only when that kind has none stored

- **Choice:** One rule, used by `list()` for every supported kind and by `save()` for the saved profile's kind: a kind that has a profile and no row gets its built-in profile, else its first user profile by `created_at, rowid`. The rows are inserted in the same write transaction as the save, or in one transaction for the list, with `INSERT ... ON CONFLICT(runtime_kind) DO NOTHING`, then re-read. So saving a second migrated profile before any list still picks the first one. A stored row is never replaced by either; only `setDefault` replaces one.
- **Rejected:** Choosing at read time without storing, because a later detection or a new first profile would then move the default silently, which the spec forbids.
- **Reversal cost:** low
- **Important:** yes, changes what users see
- **Chosen by:** agent

### D4: `runtime/list` reports a list of per-kind defaults; protocol version up by one

Protocol range: `VersionRange(4, 4)` (rebased range: `VersionRange(3, 3)`).

`agent-transcript-structure` is being built in parallel and may bump the same protocol version. Whichever change lands second rebases onto the first and takes the next version.

- **Choice:** `RuntimeListResult` drops `defaultId`, `defaultAvailable` and `defaultReason` and gains `defaults`: one `RuntimeDefault {runtimeKind, profileId?, profileName?, available, reason?}` per supported kind, in `supportedRuntimeKinds` order. `available` is true only when a listed profile has both that id and that kind (D11). Rows of unsupported kinds stay stored and are not reported. `runtime/setDefault` becomes `{id, runtimeKind}`: the kind the user chose it for. In one store transaction the host checks that a profile with that id has that kind and is supported, then writes the row; otherwise it refuses and writes nothing. This closes the race where an id is removed and reused by another kind while the picker is open. `reason` is fixed host text of at most 256 bytes that names the kind, never the id or name, which travel in their own fields. Size: an id and a name together are part of a profile whose JSON encoding is capped at 12 KiB (`maxProfileBytes`, checked on the encoded form, `profile.dart:28`, `:244-249`), so one entry, escaping included, is under 13 KiB, and a legacy name that is an id is at most 768 bytes encoded. Three entries add under 40 KiB. The existing answer is at most 64 user profiles of 12 KiB plus the built-ins, about 770 KiB, so the whole answer stays under the 1 MiB control limit (`maxControlMessage`, `packages/host_protocol/lib/src/frame_codec.dart:10`); a boundary test encodes 64 maximum-size profiles with control-character names and three maximum defaults. The protocol range moves up by one from whatever main has when this change is built (3 → 4 if `project-frame` merged first).
- **Rejected:** Keeping the old single fields next to the new list, because there is no single default to report any more and two answers would drift. `setDefault {id}` with the kind taken from the profile, because a reused id would then set another agent's default (review round 2).
- **Reversal cost:** medium
- **Important:** yes, binds future changes (shared interface)
- **Chosen by:** agent

### D5: The host uses only the session's own kind default

- **Choice:** `agent/start` without a profile id uses the default of `params.runtimeKind`. An absent kind means `claude-code`: a new compatibility rule, since today an absent kind takes the global default whatever its kind (`agent_service.dart:818-835`); a host test covers it. Continue treats the saved profile as missing when it is gone or now has another kind, and then uses the default of the record's `runtime_kind`; an explicitly picked id of another kind is refused, never substituted. An unavailable default fails with `no-runtime-profile`; the message now names the kind, which today's messages do not.
- **Rejected:** Letting the desktop always send an explicit profile id and dropping the host fallback, because Continue's fallback lives in the host and the desktop cannot know a saved profile is gone before asking.
- **Reversal cost:** low
- **Important:** no
- **Chosen by:** agent

### D6: One launcher entry per agent, named by its default

- **Choice:** The + menu and the empty state build their agent entries from one list (supported kinds, with labels Claude Code, Codex, OMP). Each entry's second line is the kind's default name, "default missing: <name>", or "no profile, add one...", taken from `controller.runtimes`. The controller requests a list when a host connects and agents are available (the same point where shell profiles are refreshed, `workbench_controller.dart:380`), when the + menu opens, and after save, remove and set default; a host replacement clears it with the rest of the per-host state (`workbench_controller.dart:367`). Before the first answer, or after a failed list, the entries show the agent name only and still work. The launch itself lists profiles again (`workbench_controller.dart:1020`), so a stale label never starts a stale profile. The three "... with runtime profile..." entries become one **Start with another profile...**.
- **Rejected:** A split button per agent with a dropdown of its profiles, because it needs a custom menu widget the theme does not have yet, and the picker already serves the exception.
- **Reversal cost:** low
- **Important:** yes, changes what users see
- **Chosen by:** user (approved mockup, states 1 and 2)

### D7: One picker, grouped by agent, with an explicit "Make it the default"

- **Choice:** The picker takes the full list and an optional kind to show only that agent. It returns the picked row's id, its runtime kind as shown, and whether **Make it the default** was ticked; the kind is never looked up again after the pick, and every later call (set default, start, Continue) uses that id and kind. The box starts unticked, except when the picker opens because the kind's default is missing. With the box ticked, the desktop calls `runtime/setDefault` first. Four outcomes: the host refuses the selection (`invalid-profile`: the id is gone or now has another kind): show the reason, start nothing, and list again; the host refuses the write for a valid selection (any other error, such as a store failure): show the reason and still start the picked profile; the host stores it but the following list fails: start the picked profile, because storing it already checked its id and kind (C1 of round 2), and the labels catch up at the next successful list; the connection is lost before the answer: start nothing, retry nothing, show host lost, and read the default from the next successful list. Keyboard: Up and Down move between rows, Enter starts the focused row, Space toggles the box. Continue uses the same picker, scoped to the saved kind, when the host answers `no-runtime-profile`; it applies the box the same way and continues the same saved session with the picked id, as it does today (`agent_controller.dart:1425-1445`). A missing default with no other profile of the kind opens the no-profile prompt instead, naming the missing default; its **Add <agent> profile** opens the editor with a **Make it the default** box, ticked. **Add profile** from the picker carries its choice into the editor. Saving with the box ticked saves the profile, then calls `runtime/setDefault {id, runtimeKind}`; the editor keeps the new profile's id, so a retry after a failure updates the same profile and never creates a second one. If the default write fails, the profile stays saved and the failure is shown; if the host is lost, the next successful list shows what was stored. A cleared box saves the profile only; it cannot become the default automatically, because the kind already has a stored (missing) default (D3).
- **Rejected:** Making every pick the new default, because starting a profile once is the exception the owner described, and it would move the default by accident. Refusing to start when the default cannot be stored, because the user asked to start a chat and the default is secondary.
- **Reversal cost:** low
- **Important:** yes, changes what users see
- **Chosen by:** user (approved mockup, states 3 and 5)

### D8: The profiles body is one section widget

- **Choice:** The body of Runtime profiles becomes `RuntimeProfilesSection`, grouped by agent, and **Add <agent> profile** for an empty group. A supported built-in row offers Start, Copy and, when it is not the default, Set default; built-ins stay read-only (editing them belongs to `profile-settings`). A supported user row offers Start, Edit, Remove and, when it is not the default, Set default. A kind this version does not support, named by a profile stored earlier, gets a read-only group with only Copy as new profile and Remove; its default is not claimed and its profiles are not offered by the picker or launcher. The dialog only frames it. The later Settings panel hosts the same widget.
- **Rejected:** Building the Settings panel now (proposal S2). Keeping the flat list with a kind label per row, because "default" then needs a per-row kind qualifier and the empty agents are invisible.
- **Reversal cost:** low
- **Important:** yes, changes what users see
- **Chosen by:** user (approved mockup, state 4; task brief on the Settings panel)

### D9: A failed start offers another profile in the same pane

- **Choice:** A pane whose new session failed and ended shows **Start with another profile...** beside New session, and **Edit profile** for a user profile. The first calls `newSession` with a forced picker scoped to the pane's kind, so the chosen profile starts in the same pane.
- **Rejected:** Opening the pick in a new tab, because the failed pane would stay behind as clutter.
- **Reversal cost:** low
- **Important:** yes, changes what users see
- **Chosen by:** user (approved mockup, state 6)

### D10: Settings panel goes on the roadmap under Later

- **Choice:** `openspec/roadmap.md` (already edited on this branch) has a Later entry for a Settings panel (a whole panel with sections, as Orca has), whose first sections are Runtime profiles and Shell profiles. M2's change list names this change as an owner-requested insertion. The rebase onto `project-frame` keeps both entries.
- **Rejected:** Scheduling it in M2, because M2's exit criteria do not need it and it would compete with the remaining numbered changes.
- **Reversal cost:** low
- **Important:** no
- **Chosen by:** user (task brief)

### D11: A profile keeps its kind; only supported kinds are saved

- **Choice:** The host refuses a save that changes the `runtime_kind` of an existing id, and a save of a kind not in `supportedRuntimeKinds`. The editor locks the kind field when editing an existing profile; Copy as new profile is how a kind changes. A default is available only while a profile with its id has its kind, so an id reused by another kind after removal reads as missing, not as the old kind's default.
- **Rejected:** Keeping editable kinds and moving or clearing the default when a kind changes, because it either replaces a default silently or needs a second rule for every place a default is read. Bounding unsupported kinds by a separate cap instead of refusing them, because a profile of an unsupported kind can never start, so storing new ones has no use.
- **Reversal cost:** low (relaxing the refusal later needs no stored-data change)
- **Important:** yes, changes what users see (the kind is fixed once saved)
- **Chosen by:** agent

### Decision summary

| # | Decision | Choice | Rejected | Reversal cost | Important | Chosen by |
|---|---|---|---|---|---|---|
| S1 | Default scope | One default profile per runtime kind; no default agent | Global default agent | medium | yes | user |
| S2 | Settings panel | Not built; roadmap entry; profiles body movable | Build the panel now | low | yes | user |
| S3 | Exception entry | One "Start with another profile..." | Three per-agent "with runtime profile..." entries | low | yes | user |
| S4 | Sequencing | Build after `project-frame` merges | Build in parallel on main | low | no | agent |
| D1 | Storage | `runtime_default` table keyed by kind, with last known name | Per-kind setting keys; JSON map | medium | yes | agent |
| D2 | Migration | Old default to its own kind; old row kept | Delete old row; assign unknown to Claude | high | yes | agent |
| D3 | Automatic default | Stored once per kind with none; never replaces | Compute at read time | low | yes | agent |
| D4 | Protocol | `defaults` per supported kind with name; version +1; `setDefault {id, runtimeKind}` checked atomically | Keep single fields too; `setDefault {id}` | medium | yes | agent |
| D5 | Host fallback | Session's own kind only | Desktop-only resolution | low | no | agent |
| D6 | Launcher | One entry per agent naming its default | Split button per agent | low | yes | user |
| D7 | Picker | Grouped; "Make it the default" explicit; four setDefault outcomes; keyboard; also for Continue | Every pick becomes default; refuse start on failure | low | yes | user |
| D8 | Profiles UI | One section widget, grouped by agent | Settings panel now; flat list | low | yes | user |
| D9 | Failed start | Another profile in the same pane | New tab | low | yes | user |
| D10 | Roadmap | Settings panel under Later | Schedule in M2 | low | no | user |
| D11 | Profile kind | Fixed once saved; only supported kinds saved | Editable kind with default moves; separate cap | low | yes | agent |

## Assumptions

- **A1:** Confirmed after rebase. The launcher passes `runtimeKind` to `agents.start` (`workbench_controller.dart:1279-1286`), fresh recovery passes `link.runtimeKind` to `start` (`agent_controller.dart:1607-1613`), and `AgentController.start` forwards it in `AgentStartParams` (`agent_controller.dart:1336-1342`). D5 still applies.
- **A2:** Confirmed after rebase. The + menu renders the six agent entries from a table (`workbench_page.dart:752-789`). The empty folder shows one "New agent chat" button that calls `launchAgentFlow` with the default kind (`workbench_page.dart:1098-1109`). D6 still applies.

## Carried constraints

- **C1:** A runtime kind's default row is created only by the automatic choice for a kind with no row (on list or save) or by the user, and replaced only by the user's `setDefault`; a missing default is never replaced automatically. Kind: invariant. Destination: spec: specs/agent-runtimes/spec.md → Requirement: A runtime kind without a stored default gets one
- **C2:** `runtime_default.profile_id` has no foreign key, so a removed profile stays named as the default and is reported missing. Kind: invariant. Destination: doc comment: packages/host/lib/src/store/store.dart the `runtime_default` migration step
- **C3:** The `default_runtime` setting row is left unchanged and unread after the migration; nothing may read it again. Kind: deliberate gap. Destination: doc comment: packages/host/lib/src/agent/runtime_profile_service.dart `RuntimeProfileService`
- **C4:** Adding a runtime kind (agy, pi) adds it to `supportedRuntimeKinds` and its label, and rechecks the `runtime/list` size bound (D4); it needs no store step. Kind: invariant. Destination: doc comment: packages/host_protocol/lib/src/messages.dart `supportedRuntimeKinds`
- **C5:** Kumiko has a default profile per agent and no "default agent"; each agent gets its own entry and empty-state button. Kind: rejected alternative. Destination: spec: specs/workbench-layout/spec.md → Requirement: The launcher starts each agent with its default profile
- **C6:** Starting a profile once from the picker or the profiles list never moves the default; only the ticked box or Set default does. Kind: invariant. Destination: spec: specs/workbench-layout/spec.md → Requirement: Another profile starts once from one picker
- **C7:** A failed start is recovered in its own pane, not in a new tab. Kind: rejected alternative. Destination: spec: specs/workbench-layout/spec.md → Requirement: A failed start offers another profile of the same agent
- **C8:** A profile's runtime kind never changes after it is saved, and a default is available only when id and kind both match. Kind: invariant. Destination: spec: specs/agent-runtimes/spec.md → Requirement: A runtime profile keeps its runtime kind

## Diagrams (FULL)

Components and who writes the defaults (T1, T2):

```mermaid
flowchart LR
  subgraph Desktop
    M[+ menu / empty state] --> L[WorkbenchController.launchAgent]
    P[Picker] --> L
    S[RuntimeProfilesSection] -->|setDefault, save, remove| C[(controller.runtimes cache)]
    F[Failed pane] -->|newSession choose| A[AgentController.newSession]
  end
  L -->|runtime/list, agent/start| H
  A -->|runtime/list, agent/start| H
  S --> H
  subgraph Host
    H[RuntimeProfileService] -->|sole writer| T[(runtime_default)]
    H --> R[(runtime_profile)]
    G[AgentService start/Continue] -->|defaultFor kind| H
  end
```

Migration step (T2, T4):

```mermaid
flowchart TD
  A[Read setting default_runtime] -->|none| Z[Create table only]
  A -->|id| B{builtin:claude-code / codex / omp?}
  B -->|yes| K[kind from id]
  B -->|no| C{runtime_profile row?}
  C -->|yes| K2[kind = runtime_kind]
  C -->|no| D{agent_session names id?}
  D -->|yes| K3[kind = newest record's runtime_kind]
  D -->|no| N[No row; old setting kept]
  K --> W[INSERT runtime_default kind, id]
  K2 --> W
  K3 --> W
```

Launch with a missing default (T3, T4):

```mermaid
sequenceDiagram
  participant U as User
  participant D as Desktop
  participant H as Host
  U->>D: + menu, Codex
  D->>H: runtime/list
  H-->>D: defaults[codex] = {codex-nightly, available: false}
  D->>U: Picker (Codex only, box ticked)
  U->>D: picks Codex (built-in)
  D->>H: runtime/setDefault {builtin:codex, codex}
  alt default stored
    H-->>D: ok
    D->>H: runtime/list (labels only; a failure does not block)
    D->>H: agent/start {runtimeKind: codex, runtimeProfileId: builtin:codex}
  else write failed, selection still valid
    H-->>D: error (not invalid-profile), shown
    D->>H: agent/start {runtimeKind: codex, runtimeProfileId: builtin:codex}
  else selection no longer valid
    H-->>D: invalid-profile, shown
    D->>H: runtime/list (no start)
  else connection lost
    D->>U: host lost (no start, no retry)
  end
```

## State & Ownership (FULL)

| State | Owner (sole writer) | Lifetime | Invalidation / rebuild | Authoritative copy |
|---|---|---|---|---|
| `runtime_default` rows (id and last known name) | Host `RuntimeProfileService` (set, automatic choice on list or save, name refresh) and the one migration step | Until the user sets another; never removed with a profile | Never rebuilt; a missing profile is reported by its stored name, not repaired | Local store |
| `default_runtime` setting | Nobody after the migration | Kept as is | Never read again (C3) | Local store, historical |
| `controller.runtimes` | Desktop `WorkbenchController.refreshRuntimes` | Until the next list or host replacement | Requested on host connect, menu open, launch, save, remove and set default; cleared on host replacement | Host answer |
| Picker's "Make it the default" | The picker dialog | One dialog | Discarded on close | Dialog |

## Failure & Visibility (FULL)

| Component | Fails / dies mid-operation → | Recovery | Retry safe? | Who finds out |
|---|---|---|---|---|
| Migration step | Transaction rolls back, version unchanged (`store.dart:267-280`) | Fix and restart | yes | User: startup error |
| Automatic choice in `list()` | Store error; no row written | Next list tries again | yes (`ON CONFLICT DO NOTHING`) | User: "Could not list runtime profiles" (`workbench_controller.dart:949-953`) |
| `setDefault` | Refused (unknown id, id of another kind, unsupported kind, store error): rows unchanged. Stored but the next list fails: rows changed, labels stale. Connection lost before the answer: outcome unknown | Refused: user sets again. Stale or unknown: the next successful list shows the stored default | Refused: yes. Lost: no automatic retry; the launch does not start (D7) | User: the refusal, the list failure or host lost |
| Start with default | Adapter missing or refused; pane *Failed* with reason | Start with another profile, Edit profile, New session | yes | User, in the pane |
| Save that changes a kind | Refused; profile and defaults unchanged | Copy as new profile | yes | User, in the editor |
| Host dies during launch | Desktop shows host lost; no tab or a pane that is ended | Restart host | yes | User |

## Resource Bounds (FULL)

| Queue / buffer / cache / transfer | Bound | At the bound | Timeout | At 10x / 100x |
|---|---|---|---|---|
| `runtime_default` rows | One per supported kind, plus at most one per kind of the ≤ 64 profiles stored before this change (D11 refuses new unsupported kinds) | Save of an unsupported kind refused | n/a | Rows are tiny; churn of unsupported kinds is impossible after D11 |
| `defaults` in `runtime/list` | One per supported kind (3 today), each under 13 KiB encoded (D4) | n/a | Existing control timeouts | Whole answer about 810 KiB at the profile cap, under the 1 MiB control message |
| Picker list | All profiles: ≤ 64 user plus built-ins (`profile.dart:8`) | Scrolls | n/a | n/a |

## Flow & State Gaps (FULL)

- **A profile id reused by another kind.** The old kind's default reads as missing (D11); the new profile can become its own kind's default only by the normal rule.
- **Ties in ordering.** Equal `created_at` is ordered by `rowid`; equal session `updated_at` by `rowid` descending (D2, D3).
- **Two lists race the automatic choice.** Both run `BEGIN IMMEDIATE`; the second sees the first's row and inserts nothing (`ON CONFLICT DO NOTHING`). Both return the same default.
- **Profile removed while the picker is open.** Two checks, kept apart. Without the box, the desktop lists again before starting, as `newSession` already does (`agent_controller.dart:1527-1533`); a removed pick is reported, a failed list is reported as *Could not list runtime profiles*, and nothing else starts. With the box, `setDefault {id, runtimeKind}` is the check: a refusal for a removed or reused id starts nothing, and a stored default starts the pick even when the label refresh after it fails. The host checks id and kind again when the session starts. A label refresh never decides whether a launch goes ahead.
- **Default changed in another window of the same profile.** One host per user profile (ADR 0001); the next list shows the change.
- **Workspace removed during the launch.** Unchanged: `launchAgent` checks the workspace after each await (`workbench_controller.dart:1024-1028`).
- **Restart mid-migration.** The step is one transaction; a restart reruns it from the earlier version.
- **setDefault succeeds, start fails.** The default stays changed (the user asked for it), and the pane shows why the start failed.

## Mechanism Ledger (FULL)

| Mechanism | Built? | Why (harm nobody catches / expensive later) | Evidence that would change the call |
|---|---|---|---|
| Kind table keyed by `runtime_kind` | yes | Stored format; expensive later (D1) | none |
| Stored last known name of the default | yes | Without it a removed default shows only a generated id, which the user cannot recognise; adding it later needs another store step | none |
| Refusing kind changes and unsupported kinds on save | yes | Without it a default can silently serve another agent, and rows can grow with kind churn | Owner asks to edit kinds in place |
| Session-record lookup in the migration | yes | Without it a removed Claude default silently becomes the built-in, which the owner would not notice | none |
| Foreign key from default to profile | no | It would delete or block the default when a profile is removed, hiding a missing default | A request to clear the default on remove |
| Probing a default's executable at list time | no | The start already names the missing executable (`packages/host/lib/src/agent/executable_resolver.dart:158-161`); probing every list costs file checks for little | Owner asks for the warning before clicking |
| "Default agent" setting | no | Out of scope (S1) | Owner asks for it |
| Retry of `setDefault` | no | The user sees the refusal and can set again | none |

## Risks / Trade-offs

- [The migration misattributes a default] → Attribution only uses facts in the store, in a fixed order; tests cover each branch; the old row is kept.
- [The rebase onto `project-frame` conflicts in the menu, empty state, store and protocol] → Built only after it merges (S4); the store step and protocol number are taken at build time.
- [Menu labels go stale between list refreshes] → The launch lists again and starts only what the host reports; the label is refreshed when the menu opens.
- [Auto-picked defaults surprise a user with several profiles of one kind] → Only for kinds with no stored default; the profiles section shows the choice, and Set default changes it.

## ADRs

- **In force, constraining this change:** ADR 0002 (versioned protocol and hello: the version bump of D4), ADR 0003 and 0008 (host-owned store, one transaction per migration step), ADR 0001 (one host per profile, so one writer of defaults), ADR 0017 (tests never gate on elapsed time).
- **To record during apply:** none. The per-kind default is a store and protocol detail of the runtime profile service, carried by the `agent-runtimes` delta and the doc comments in C2-C4.

