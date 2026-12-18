# Spec Delta

## RENAMED Requirements

- FROM: `### Requirement: One runtime profile is the default`
- TO: `### Requirement: Each runtime kind has its own default profile`

## MODIFIED Requirements

### Requirement: Each runtime kind has its own default profile

Each runtime kind SHALL have at most one default runtime profile, apart from every other kind's, so a later kind needs no stored-data change. Setting a default SHALL change only its own kind's. `runtime/list` SHALL report each supported kind's default: id, last known name, availability and reason. Launch, fresh recovery and Continue SHALL use only the session's own kind's default. A missing default SHALL be reported unavailable, never replaced silently. Source: owner, item 540.

#### Scenario: First start with the adapter installed

- **WHEN** the host starts with no stored default and a built-in Claude Code profile is detected

- **THEN** that profile is the Claude Code default

#### Scenario: Each detected runtime gets its own default

- **WHEN** the host starts with no stored defaults and built-in Claude Code, Codex and OMP profiles are detected

- **THEN** `runtime/list` reports each built-in as the default of its own kind, all three available

#### Scenario: Setting a Codex default leaves Claude Code's

- **WHEN** Claude Code's default is the built-in profile and the user makes the user profile `codex-work` the Codex default

- **THEN** the Codex default is `codex-work`, the Claude Code default is still the built-in profile, and both are listed again unchanged after a host restart

#### Scenario: Default profile removed from PATH

- **WHEN** the stored Claude Code default is the built-in profile and `claude-agent-acp` is absent from both PATH and the well-known install directories stated in the design at host start

- **THEN** the Claude Code default is reported unavailable with the reason, it stays stored, and starting a Claude Code session asks the user to choose or add a Claude Code profile

#### Scenario: Default user profile removed

- **WHEN** the user removes `codex-nightly`, the stored Codex default, while `Codex (built-in)` is detected

- **THEN** the Codex default is still `codex-nightly`, reported unavailable with a reason naming it, and no other Codex profile becomes the default until the user sets one

#### Scenario: Later detection does not replace a default

- **WHEN** OMP's stored default is the user profile `omp-dev` and a built-in OMP profile is detected at a later host start

- **THEN** `omp-dev` remains the OMP default

#### Scenario: Fresh Claude recovery with Codex default

- **WHEN** a Claude Code saved pane requests New session, its original profile was removed, and the Codex default is available

- **THEN** the Claude Code default starts if it is available; otherwise the user is asked for a Claude Code profile, and no Codex process starts

#### Scenario: Codex added beside existing Claude default

- **WHEN** Codex is detected, no Codex default is stored, and Claude Code's stored default is the built-in Claude Code profile

- **THEN** the Claude Code default is unchanged, the Codex built-in becomes the Codex default, and the Codex launcher starts it without a prompt

#### Scenario: Codex launcher with incompatible default

- **WHEN** the Codex launcher is used, Codex has no profile, and the Claude Code default is available

- **THEN** it asks the user to add a Codex profile and starts nothing; the Claude Code default is never used for Codex

#### Scenario: OMP is the only detected runtime

- **WHEN** the host starts with no stored default and only a built-in OMP profile is detected, and Claude Code is detected at a later start

- **THEN** the OMP profile becomes the OMP default, the later Claude Code built-in becomes the Claude Code default, and the OMP default is unchanged

#### Scenario: Default id reused by another kind

- **WHEN** the Codex default names `work`, `work` is removed, and a new OMP profile is later saved with the id `work`

- **THEN** the Codex default is reported unavailable (its profile is not a Codex profile), it is not used for Codex, and nothing changes the OMP default because of it

#### Scenario: Missing default shows its last name

- **WHEN** the Codex default has the id `rp-7f3a` and the name `codex-nightly`, the user removes it, and the host restarts

- **THEN** `runtime/list` reports the Codex default as unavailable with the id `rp-7f3a` and the name `codex-nightly`

#### Scenario: Default of a kind whose only profile was removed

- **WHEN** the only OMP profile, `omp-dev`, is the stored OMP default and the user removes it

- **THEN** `runtime/list` still reports `omp-dev` as the OMP default, unavailable, and nothing is chosen in its place

#### Scenario: Setting a default for an unknown profile

- **WHEN** the desktop asks to make the id `ghost` a default and no profile has that id

- **THEN** the request is refused with a reason naming `ghost`, and every stored default is unchanged

#### Scenario: Unsupported runtime kind keeps its default

- **WHEN** a profile stored by an earlier version has a runtime kind this host does not support, and it is that kind's stored default

- **THEN** the default stays stored but is not reported by `runtime/list`, no session of that kind starts, and no other kind's default changes

## ADDED Requirements

### Requirement: A runtime kind without a stored default gets one

When a supported runtime kind has profiles but no stored default, the host SHALL store one when it lists profiles or saves a profile of that kind, in the same store transaction: the kind's built-in profile if detected, else its first user profile in creation order. A stored default, available or not, SHALL never be replaced this way; only the user replaces it.

#### Scenario: First Codex profile saved

- **WHEN** no Codex profile is detected or stored, no Codex default is stored, and the user saves `codex-work` with runtime kind `codex`

- **THEN** `codex-work` is the Codex default, and no other kind's default changes

#### Scenario: Saving after the only default was removed

- **WHEN** the only Codex profile, `codex-a`, is the stored Codex default, the user removes it, then saves a new Codex profile `codex-b` without setting a default

- **THEN** the Codex default is still `codex-a`, reported unavailable, and `codex-b` is not the default

#### Scenario: Several user profiles, no built-in

- **WHEN** OMP has no stored default, no built-in OMP profile is detected, and the user profiles `omp-a` and then `omp-b` are stored with kind `omp`

- **THEN** listing profiles stores `omp-a` as the OMP default

#### Scenario: Editing a later profile before the first list

- **WHEN** the migration left two stored Codex profiles, `codex-a` then `codex-b`, with no Codex default and no Codex built-in, and the user edits `codex-b` before any list

- **THEN** `codex-a` becomes the Codex default

#### Scenario: Kind with no profile

- **WHEN** no OMP profile is detected or stored, and no OMP default is stored

- **THEN** `runtime/list` reports no OMP default, with a reason that names how to install OMP or add a profile, and nothing is stored for OMP

#### Scenario: Store write fails while choosing

- **WHEN** the store refuses the write that would record an automatically chosen default

- **THEN** `runtime/list` fails with a store error, and no default is recorded for any kind

### Requirement: An upgrade keeps today's default

The store migration to per-kind defaults SHALL keep every stored runtime profile unchanged and SHALL make the single stored default the default of its own runtime kind. The kind SHALL come from the built-in id, else the stored profile, else the newest saved session record that used that profile id. A legacy default whose kind none of these shows SHALL not become any kind's default. The old setting SHALL stay stored, unchanged and unread.

#### Scenario: Claude Code built-in was the default

- **WHEN** a store whose single default is `builtin:claude-code` is opened by the new host

- **THEN** `builtin:claude-code` is the Claude Code default, no other kind has a stored default, and every stored profile is unchanged

#### Scenario: A user Codex profile was the default

- **WHEN** the single default is the stored user profile `codex-work` with runtime kind `codex`

- **THEN** `codex-work` is the Codex default after the migration

#### Scenario: The default profile was already removed

- **WHEN** the single default names `old-claude`, which is no longer stored, and a saved session record with runtime kind `claude-code` names `old-claude` as its profile

- **THEN** `old-claude` is the Claude Code default after the migration, reported unavailable, and named by its id because its name is no longer stored

#### Scenario: Removed default with no trace of its kind

- **WHEN** the single default names `gone`, which is no longer stored and no saved session record names

- **THEN** no kind's default is `gone`, the old setting row still holds `gone`, and the next listing chooses defaults as for a kind without a stored default

#### Scenario: Migration fails part way

- **WHEN** the migration step fails after creating the new table

- **THEN** the step's transaction rolls back, the store keeps its earlier version and old default, and the host reports the migration failure at startup

### Requirement: A runtime profile keeps its runtime kind

The host SHALL refuse a save that changes the runtime kind of an existing profile id, and a save of a profile whose kind this host does not support. A profile of another kind is made by copying it as a new profile. A default SHALL count as available only while a profile with its id and its kind exists.

#### Scenario: Copy to change the kind

- **WHEN** the user copies the Codex profile `work` as a new profile and sets its kind to OMP

- **THEN** a new OMP profile with a new id is saved, and `work` and the Codex default are unchanged

#### Scenario: Changing the kind of an existing profile is refused

- **WHEN** the desktop saves the existing Codex profile `work` with runtime kind `omp`

- **THEN** the save is refused with a reason saying the kind cannot change and the profile must be copied, and the stored profile and every default are unchanged

#### Scenario: Unsupported kind refused

- **WHEN** the desktop saves a new profile with runtime kind `agy` and this host supports only `claude-code`, `codex` and `omp`

- **THEN** the save is refused with a reason naming `agy`, and nothing is stored

### Requirement: Setting a default names the kind it is for

`runtime/setDefault` SHALL carry the profile id and the runtime kind the user chose it for. The host SHALL check, in the same store transaction as the write, that a profile with that id has that kind, and otherwise refuse and change no default. Source: design review round 2.

#### Scenario: Id reused by another kind while the picker is open

- **WHEN** the picker shows the Codex profile `work`, then `work` is removed and an OMP profile is saved with the id `work`, and the user picks the Codex row with **Make it the default** ticked

- **THEN** setting the default is refused because `work` is no longer a Codex profile, the OMP and Codex defaults are unchanged, and no session starts

#### Scenario: Default set for its own kind

- **WHEN** the desktop sets `omp-dev` as the default for `omp` and `omp-dev` is an OMP profile

- **THEN** `omp-dev` is the OMP default and no other kind's default changes

### Requirement: Every runtime profile has the same settings

Every runtime profile SHALL carry Command, Model, Reasoning effort, Permissions, Arguments and Environment, whatever its kind. Model, Reasoning effort and Permissions SHALL be unset by default, meaning the agent's own default; a profile stored before this change SHALL read as unset. Arguments SHALL come after the arguments the host adds for these settings. Each save SHALL raise the profile's revision. Source: owner, item 540.

#### Scenario: Profile stored before the upgrade

- **WHEN** the user profile `claude-opus-long` was stored before this change and the host lists profiles

- **THEN** its Model, Reasoning effort and Permissions are unset, and its executable, arguments and environment are unchanged

#### Scenario: Saving raises the revision

- **WHEN** the user changes the Model of `codex-work` from unset to `gpt-6.3-astra` and saves

- **THEN** `runtime/list` reports `codex-work` with that model and a higher revision than before

#### Scenario: An argument duplicates a setting

- **WHEN** the user saves an OMP profile whose Model is `opus` and whose Arguments contain `--model`

- **THEN** the save is refused with a reason naming `--model` and the Model field, and nothing is stored

### Requirement: A built-in profile can be edited and reset

The user SHALL be able to edit a built-in profile. The host SHALL store only the changed settings under the built-in id and lay them over what it detects, on every detection. Removing a built-in id SHALL reset it to what was detected; a built-in SHALL never disappear while it is detected. Source: owner, item 540.

#### Scenario: Edit the built-in Codex profile

- **WHEN** the user sets Permissions to Full access on `Codex (built-in)` and the host restarts with Codex still detected

- **THEN** the built-in Codex profile is listed with Permissions Full access and the detected executable

#### Scenario: Reset a built-in profile

- **WHEN** the user resets `Codex (built-in)` after changing its Permissions

- **THEN** the stored changes are removed, the profile is listed with unset Permissions and the detected executable, and the Codex default is unchanged

#### Scenario: Changed built-in whose runtime disappears

- **WHEN** the user changed `OMP (built-in)` and OMP is no longer detected

- **THEN** no OMP built-in is listed, the stored changes stay, and they apply again when OMP is detected

### Requirement: Permissions have one level for all agents

The host SHALL store one Permissions level for all agents, unset by default. A profile with unset Permissions SHALL use that level; when it is unset too, the agent's own default applies. Levels SHALL be Ask, Accept edits, Approve for me and Full access. Source: owner, item 540.

#### Scenario: Profile follows all agents

- **WHEN** the all-agents level is Accept edits and `omp-dev` has unset Permissions

- **THEN** an `omp-dev` session starts with Accept edits

#### Scenario: Nothing set anywhere

- **WHEN** the all-agents level and the profile's Permissions are both unset

- **THEN** the session starts with the agent's own default, which for Codex is set by `codex-session-speed`

### Requirement: A setting a runtime cannot honour is reported, never ignored

`runtime/list` SHALL report, per supported kind, which Permissions levels and Reasoning effort levels the runtime can honour, with a reason for each it cannot, and the models it last reported. A session SHALL NOT start with a setting its runtime cannot honour; it SHALL fail with that reason. Source: owner, item 540.

#### Scenario: Unavailable level on OMP

- **WHEN** `runtime/list` is read and OMP cannot review requests on the user's behalf

- **THEN** the OMP entry reports Approve for me unavailable with that reason

#### Scenario: Start with an unavailable level

- **WHEN** the all-agents level is Approve for me and the user starts `omp-dev` with unset Permissions

- **THEN** no session starts and the pane shows that OMP cannot honour Approve for me, with **Edit profile**

#### Scenario: OMP settings reach the runtime

- **WHEN** `omp-dev` has Model `opus`, Reasoning effort High and Permissions Ask, and a session starts

- **THEN** the OMP process receives that model, the high thinking level and its asking approval mode from the host, before the profile's own arguments
