# agent-runtimes Specification

## Purpose

Describes how Kumiko launches a user's installed coding-agent runtime adapter from an argv runtime profile, and how it decides which runtime capabilities it may claim from the adapter's advertised features and a qualified-versions list.

## Requirements

### Requirement: A runtime profile is an argv launch description for an ACP adapter

A runtime profile SHALL hold a name, a runtime kind (`claude-code`, `codex` or `omp`), an executable, an argument list and environment overrides. The host SHALL start the adapter from that executable and list without assembling or parsing a command string, and SHALL apply the overrides only to sessions that use the profile. The runtime kind SHALL select Claude ACP, native Codex App Server or native OMP RPC explicitly; existing profiles SHALL retain their meaning. Source: D6 amended by owner decision 2026-11-10, D20; ADR 0004 for OMP.

#### Scenario: Launch from an npx profile

- **WHEN** a profile has executable `npx`, arguments `-y`, `@agentclientprotocol/claude-agent-acp@0.99.1`, and the user starts a session with it on Linux (on Windows the same profile uses `node.exe` with npm's `npx-cli.js`, since `npx` is a batch file there)

- **THEN** the adapter process receives exactly those two arguments, in order, unchanged

#### Scenario: Argument with spaces and quotes

- **WHEN** a profile argument is `--setting="a b"`

- **THEN** the adapter receives that one argument byte for byte, not split or unquoted

#### Scenario: Override does not leak

- **WHEN** profile P sets `ANTHROPIC_LOG=debug` and a terminal and a session with profile Q are started

- **THEN** neither the terminal nor the Q session's adapter sees `ANTHROPIC_LOG=debug`

#### Scenario: Codex argv profile

- **WHEN** a Codex profile specifies an absolute executable and App Server arguments

- **THEN** it launches profile arguments unchanged and in order, with only non-secret per-run configuration arguments appended, over private stdio without an ACP wrapper

#### Scenario: Unsupported runtime kind

- **WHEN** a profile names an unsupported runtime kind

- **THEN** start is refused with that kind named, without launching it as Claude

#### Scenario: OMP argv profile

- **WHEN** an OMP profile specifies an absolute executable and the arguments `--mode rpc`, its effective Permissions is Accept edits, and Model and Reasoning effort are unset

- **THEN** OMP receives the settings argument Kumiko puts first (`--approval-mode=write`), then `--mode rpc` unchanged and in order, over private stdio without an ACP wrapper

### Requirement: An installed adapter is detected as a built-in profile

At start the host SHALL look for `claude-agent-acp` on the user's PATH and the well-known install directories stated in the design, and when found offer it as a built-in runtime profile. That profile SHALL run the absolute `node` executable with the adapter package's script path, so it works without the desktop's PATH. Built-in profiles SHALL be editable through stored edits and SHALL NOT be removable.

#### Scenario: Adapter installed with npm on Windows

- **WHEN** `npm install -g @agentclientprotocol/claude-agent-acp` has put `claude-agent-acp.cmd` on PATH and `node.exe` is on PATH

- **THEN** the built-in profile's executable is that `node.exe` and its first argument is the absolute path of the package's `dist/index.js`

#### Scenario: Adapter on PATH on macOS

- **WHEN** `claude-agent-acp` resolves on PATH to the npm bin link of the package

- **THEN** a built-in profile named Claude Code is listed whose executable is the absolute `node` path and whose only argument is the package's absolute `dist/index.js` path

#### Scenario: Desktop started from the Dock

- **WHEN** Kumiko is started from the macOS Dock with a PATH that lacks `/opt/homebrew/bin`, and Node and the adapter are installed there by Homebrew

- **THEN** the built-in profile is still detected, and a session started with it reaches *Idle*

#### Scenario: Adapter not installed

- **WHEN** `claude-agent-acp` is absent from both PATH and the well-known install directories stated in the design

- **THEN** no Claude Code built-in runtime profile is listed or offered by the launcher, which offers to add a profile, naming the npm package and Node ≥ 22; edits stored for that built-in are reported only as retained edits

#### Scenario: Built-in profile cannot be edited

- **WHEN** the desktop asks the host to remove a built-in runtime profile, or to change its detected base arguments (the adapter script, `app-server` or `--mode rpc`)

- **THEN** the request is refused with a reason and the profile and its stored edits are unchanged; its other fields can be edited

#### Scenario: Built-in profile edited

- **WHEN** the desktop saves the Claude Code built-in with Model `opus` and an extra argument `--debug`

- **THEN** the built-in is listed with Model `opus`, its executable and script argument are still the detected ones, and `--debug` follows the script argument

#### Scenario: Only Codex is installed

- **WHEN** Claude is absent and a native Codex executable is detected

- **THEN** only the Codex built-in is offered, while Claude-specific setup guidance remains accurate

### Requirement: The user can define, edit and remove runtime profiles

The user SHALL be able to add, edit and remove their own runtime profiles. The host SHALL validate a profile before saving and keep it in the local store across restarts. Removing a profile SHALL NOT end or change any running session or saved session record.

#### Scenario: Add a profile

- **WHEN** the user saves a profile with executable `node`, arguments `/opt/acp/dist/index.js` and no overrides

- **THEN** it is listed after a host restart with the same executable, arguments and overrides

#### Scenario: Invalid profile refused

- **WHEN** the user saves a profile with an empty executable, or an environment name containing `=`

- **THEN** the save is refused with the reason, and the stored profiles are unchanged

#### Scenario: Remove a profile in use

- **WHEN** the user removes the profile a running session was started with

- **THEN** the session keeps running, its saved record keeps its runtime kind and adapter version, and a later Continue of it uses an explicitly selected compatible profile or a compatible default; a different runtime kind is never substituted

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

- **THEN** the Codex default is still `codex-nightly`, reported unavailable with its id and last name `codex-nightly` and a reason, and no other Codex profile becomes the default until the user sets one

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

### Requirement: An unusable adapter executable is reported, never substituted
Starting a session whose profile executable is missing, not executable, or a Windows batch file (`.cmd`, `.bat`) SHALL fail with a reason naming the executable, and SHALL NOT start another adapter. An adapter that exits before answering `initialize` SHALL fail the start with its exit status and the last lines of its error output.

#### Scenario: Missing executable
- **WHEN** a profile's executable `/usr/local/bin/claude-agent-acp` does not exist and the user starts a session
- **THEN** the start fails with *executable not found* naming that path, no process is left running, and no session record is created

#### Scenario: Batch file refused
- **WHEN** a profile's executable on Windows is `C:\Users\u\AppData\Roaming\npm\claude-agent-acp.cmd`
- **THEN** the profile is refused with a reason that batch files cannot be launched directly and that the `node.exe` form is needed

#### Scenario: Bare name on Windows
- **WHEN** a profile's executable on Windows is `node` and `C:\Program Files\nodejs\node.exe` is on PATH
- **THEN** the session starts `C:\Program Files\nodejs\node.exe`

#### Scenario: Bare name resolving to a batch file on Windows
- **WHEN** a profile's executable on Windows is `npx` and the first match on PATH is `npx.cmd`
- **THEN** the start is refused with the batch-file reason, naming `npx.cmd` and the `node.exe ... npx-cli.js` form, and no process is started

#### Scenario: Node too old
- **WHEN** the adapter process exits with status 1 before answering `initialize`, writing an engine-version error to its error output
- **THEN** the start fails showing the exit status and the last lines of that output, and no session record is created

### Requirement: Runtime capabilities are claimed only from evidence

For each Claude ACP session the host SHALL record the adapter name and version reported in ACP `initialize`. It SHALL claim a capability only when the adapter advertised it and that adapter version is on the qualified-versions list for it. For `settings`, the advertisement SHALL be the `configOptions` of that run's session answer (or of its first settings answer when a load or resume answer lists none), offering each requested option and value; ADR 0023 amends ADR 0004 decision 2 and ADR 0012 decision 5 for this. Unqualified versions SHALL get only the safe baseline: prompt, streamed messages, tool activity, permission requests and cancel. Every other capability SHALL be shown unavailable with the reason. Source: ADR 0004 decision 2.

#### Scenario: Qualified version

- **WHEN** the user chooses Continue on a saved session, and the adapter started for it reports a name and version on the qualified list for `load` and advertises `loadSession`
- **THEN** that run claims `load`, and the earlier conversation is loaded

#### Scenario: Unqualified version

- **WHEN** the user chooses Continue, and the adapter started for it reports a version that is not on the qualified list while advertising `loadSession` and `resume`
- **THEN** the pane shows *resume unavailable: adapter version not qualified* with that version, the adapter is terminated, and the saved record is unchanged

#### Scenario: Unqualified version in a new session

- **WHEN** the user chooses **Start anyway** for a new session whose adapter reports a version that is not on the qualified list
- **THEN** the session runs with the baseline only, its capabilities show load, resume and settings as unavailable with the version named, and Kumiko's settings are not applied

#### Scenario: Qualified version does not advertise an option

- **WHEN** an adapter version qualified for `settings` answers `session/new` with no `mode` config option
- **THEN** the session fails naming the missing option before it becomes ready, no prompt is accepted, and **Start anyway** is not offered

#### Scenario: Advertised feature missing

- **WHEN** the user chooses Continue, and the adapter started for it is a qualified version but advertises neither `loadSession` nor `sessionCapabilities.resume` in that run
- **THEN** the pane shows *resume unavailable: not advertised by the adapter*, and the adapter is terminated

#### Scenario: Adapter speaks another protocol version

- **WHEN** the adapter answers `initialize` with a protocol version other than 1
- **THEN** the start fails with *unsupported ACP protocol version* naming the version, and the adapter's process tree is terminated

#### Scenario: Codex follows minimum-version compatibility

- **WHEN** Codex 0.166.0 or newer starts without an exact-version evidence row
- **THEN** native features use their supported contract and observed responses, not Claude's ACP advertisement or exact-version gate

#### Scenario: OMP follows minimum-version compatibility

- **WHEN** OMP at or above the minimum version starts without an exact-version evidence row
- **THEN** the session accepts and streams a prompt, can Stop it, and shows a supported approval and root tool card when OMP emits them. A successful registration or call updates Kumiko tools status without any exact-version evidence row. Native Continue, history and child activity depend on the record and observed OMP responses; steering remains unavailable.

### Requirement: Kumiko tool delivery is qualified per adapter version
Real qualification of an adapter version SHALL record a `kumiko tool call` item per OS: an authenticated `kumiko_session_info` call that succeeded, or the failure observed. The qualification checker SHALL require that item for every listed Claude adapter version and every recorded Codex evidence section. A version whose tool delivery was observed to fail SHALL be listed with that failure, and sessions on that exact version SHALL report it. Source: ADR 0005 qualification in M1; ADR 0012 decisions 5 to 7.

#### Scenario: Passing tool call recorded
- **WHEN** real qualification runs on an OS, and the adapter's session calls `kumiko_session_info` successfully
- **THEN** the evidence for that version and OS records `kumiko tool call` as `pass`

#### Scenario: Evidence missing the item
- **WHEN** a listed adapter version's evidence for an OS has no `kumiko tool call` result
- **THEN** the checker fails, naming the adapter version, the OS and the missing item

#### Scenario: Recorded failure is reported
- **WHEN** a version's tool delivery is listed as failed with its observed failure, and a session starts with that exact name and version
- **THEN** the session shows Kumiko tools *unavailable* for that version with that failure text, and other versions are not affected

#### Scenario: Failure without its observation
- **WHEN** evidence records `kumiko tool call` as `fail` without the observed failure text
- **THEN** the checker fails, naming the adapter version and OS

#### Scenario: Recorded failure matches evidence
- **WHEN** a version's evidence on every OS records `kumiko tool call` as `fail` with the same observed failure, and the failure list names that version with that text, and every other checked item passes
- **THEN** the checker reports **QUALIFIED** and prints the recorded tool delivery failure with adapter, version, OS and text

#### Scenario: Evidence failure without a list entry
- **WHEN** evidence records `kumiko tool call` as `fail` with an observed failure, and the failure list does not name that adapter version
- **THEN** the checker fails, naming the adapter version and OS

#### Scenario: List entry contradicts the evidence
- **WHEN** the failure list names an adapter version whose evidence records `kumiko tool call` as `pass`, or as `fail` with different text
- **THEN** the checker fails, naming the adapter version and OS

### Requirement: Native Codex detection never borrows another application's private installation

The host SHALL offer an available installed Codex executable as a built-in profile with native App Server stdio arguments. It SHALL resolve native executables without executing Windows batch shims. Tern or Zed private package directories SHALL NOT be automatic discovery roots. Explicit custom profiles SHALL remain supported. Source: D20 and owner decision 2026-11-10.

#### Scenario: Codex is installed on PATH

- **WHEN** an executable Codex binary is found by native discovery

- **THEN** the launcher offers a Codex built-in profile using its absolute executable path

#### Scenario: Only a Windows batch shim exists

- **WHEN** discovery finds codex.cmd but cannot verify its installed native binary

- **THEN** Codex is shown unavailable with explicit profile guidance and no shell wrapper is run

#### Scenario: Only Tern has installed Codex

- **WHEN** Codex exists only in Tern's private package directory

- **THEN** Kumiko does not silently bind to it, but accepts an explicit compatible argv profile

### Requirement: Native OMP detection never borrows another application's private installation

The host SHALL offer an installed native OMP executable found on PATH or in the official installer's directory as a built-in profile with the arguments `--mode rpc`. It SHALL NOT execute Windows batch or PowerShell shims to find it. Another application's private package directory SHALL NOT be an automatic discovery root. Explicit custom profiles SHALL remain supported. Source: D20, ADR 0004.

#### Scenario: OMP installed by its installer

- **WHEN** `omp.exe` exists in the official installer's directory on Windows and no other OMP is on PATH

- **THEN** the launcher offers an OMP built-in profile using that absolute executable and the arguments `--mode rpc`

#### Scenario: Only a shim exists

- **WHEN** discovery finds only `omp.cmd` or `omp.ps1` and no native executable

- **THEN** OMP is shown unavailable with explicit profile guidance, and no shell or script is run

#### Scenario: Only a private copy exists

- **WHEN** OMP exists only in another application's private package directory that is not on PATH

- **THEN** Kumiko does not offer it as a built-in profile, but accepts an explicit argv profile that names it

### Requirement: A runtime kind without a stored default gets one

When a supported runtime kind has profiles but no stored default, the host SHALL store one when it lists profiles or saves a profile of that kind, in the same store transaction: the kind's built-in profile if detected, else its first user profile in creation order. Only this automatic choice or the user's Set default action SHALL create a row. Only Set default SHALL replace a stored default; a missing default SHALL NOT be replaced automatically.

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

### Requirement: A profile carries Model, Reasoning effort and Permissions

A runtime profile SHALL hold an optional Model (at most 256 bytes, no control character), an optional Reasoning effort (`low`, `medium`, `high` or `xhigh`) and an optional Permissions level (`ask`, `acceptEdits`, `approveForMe` or `fullAccess`). An unset Model or effort SHALL leave the agent's own choice. An unset Permissions SHALL follow the all-agents level. Profiles stored before this SHALL read with all three unset.

#### Scenario: Upgrade keeps a profile's meaning

- **WHEN** a store from the earlier version holds `claude-opus-long` with arguments and environment, and the host starts on it
- **THEN** `claude-opus-long` is listed with the same executable, arguments and environment, and with Model, Reasoning effort and Permissions unset

#### Scenario: Invalid value refused

- **WHEN** the desktop saves a profile with Reasoning effort `extreme`, or a Model that holds a line break, is blank, or starts with `-` or `@`
- **THEN** the save is refused naming the field, and the stored profiles are unchanged

### Requirement: One Permissions level applies to every agent unless a profile sets its own

The host SHALL store one all-agents Permissions level, which starts at Full access and is always set. A profile's effective level SHALL be its own when set, else the all-agents level. Every start and Continue SHALL use the effective level at that moment. Source: owner answer 3, 2026-12-19.

#### Scenario: First start after the upgrade

- **WHEN** no level was ever stored and the user starts the Claude Code built-in, which sets no level
- **THEN** the session's effective level is Full access

#### Scenario: Profile overrides the level

- **WHEN** the all-agents level is Full access and `omp-review` sets Ask
- **THEN** a session started with `omp-review` uses Ask, and one started with the OMP built-in uses Full access

#### Scenario: Unknown level refused

- **WHEN** the desktop asks to store the all-agents level `trusted`
- **THEN** the request is refused naming the value, and the stored level is unchanged

### Requirement: An agent that cannot do a level uses the nearest stricter one

From strictest to loosest: Ask, Accept edits, Approve for me, Full access. Agents SHALL use native modes: Claude Code `default`, `acceptEdits`, `auto`, `bypassPermissions`; OMP `always-ask`, `write`, none, `yolo`. An unsupported level SHALL use the nearest supported stricter level, never a looser one. The list SHALL show the level used. Negotiated Codex SHALL follow the mapping and explicit refusals in `codex-sessions` without retrying with other settings.

#### Scenario: OMP asked to approve for the user

- **WHEN** an OMP profile's effective level is Approve for me
- **THEN** OMP runs with `--approval-mode=write`, and the list reports the profile's level as Accept edits, used in place of Approve for me

#### Scenario: Claude Code at Full access

- **WHEN** a Claude Code profile's effective level is Full access
- **THEN** the session's mode is set to `bypassPermissions`

#### Scenario: Codex levels not applied by Kumiko

- **WHEN** Codex settings are not negotiated and a Codex profile is listed while the all-agents level is Ask
- **THEN** the list reports the Codex profile's settings as not applied, decided by Codex's own config, with no effective level, and no Codex start sends them

#### Scenario: Negotiated Codex rejects the effective level

- **WHEN** an admitted Codex server refuses the reviewer for Approve for me
- **THEN** the run is refused with the effective level and provider reason, without attempting a different level

### Requirement: Arguments never set what Kumiko manages

For each kind the host SHALL hold a list of arguments that set model, effort or permissions. The check SHALL run on the complete launch arguments, a built-in's detected base included. A save holding one SHALL be refused, the list SHALL flag such a stored profile, and Start and Continue with it SHALL be refused before any process starts. Stored profiles SHALL NOT be rewritten. The Codex check SHALL apply only when Codex session settings are negotiated, and SHALL NOT match hook overrides.

#### Scenario: Save refused

- **WHEN** the desktop saves an OMP profile with arguments `--mode rpc --thinking=high`
- **THEN** the save is refused naming `--thinking` and the Reasoning effort field, and the stored profiles are unchanged

#### Scenario: Stored profile flagged and refused at start

- **WHEN** `omp-fast` was stored before this version with `--approval-mode yolo`, and the user starts it
- **THEN** the list flags `omp-fast` with `--approval-mode` and the Permissions field, the start fails naming both, no process starts, and `omp-fast` is stored unchanged

#### Scenario: Continue refused

- **WHEN** a saved OMP chat's profile holds `--model opus` and the user chooses Continue
- **THEN** Continue fails naming `--model` and the Model field before any process starts, and the saved record is unchanged

#### Scenario: Codex managed overrides are gated

- **WHEN** a Codex profile holds a model, effort or permissions argument and a hook override, and Settings, listing, Start or Continue handles it
- **THEN** with negotiation, only the managed argument is flagged and the host refuses save or launch without rewriting anything; without negotiation, the new rule neither flags nor refuses it

### Requirement: A managed argument is matched with the value it takes

For non-Codex agents, match `flag` or `flag=value`. Only a bare value-taking flag consumes the next token if present and not prefixed by `-`. OMP values: `--approval-mode`, `--model`, `--provider`, `--thinking`, `--preset`; no values: `--auto-approve`, `--plan-yolo`. Negotiated Codex adds supported attached short values. `-c` and `--config` (separate, attached short or equals) SHALL match only managed TOML keys, not hooks. Matches SHALL span only flag and value. Unnegotiated Codex is unchanged.

#### Scenario: Flag without a value

- **WHEN** the desktop saves an OMP profile whose last argument is `--approval-mode`, or that holds `--auto-approve`
- **THEN** the save is refused naming that flag and the Permissions field

#### Scenario: Inline value before a positional argument

- **WHEN** a stored OMP profile's arguments are `--thinking=high notes.md`
- **THEN** the match for `--thinking` spans only `--thinking=high`, and `notes.md` is never part of it

#### Scenario: Codex hook override is not managed

- **WHEN** negotiated Codex arguments contain `-c features.hooks=false`
- **THEN** there is no managed-argument match for the hook override

#### Scenario: Codex model override is managed

- **WHEN** negotiated Codex arguments contain `-c model=x`, `--config=model=x`, `-cmodel=x` or `-mx`
- **THEN** each spelling is marked as a Model match without consuming an unrelated token

### Requirement: Claude Code settings are set and confirmed before the chat starts

When the adapter version is qualified for `settings`, the host SHALL apply the settings after the desktop attaches to the session and before the session becomes ready, both for a new session and after Continue's load or resume. It SHALL set mode, then a set model, then a set effort through ACP `session/set_config_option`, each request bounded by the settings deadline. It SHALL accept them only when the last answer's `configOptions` show every requested value together.

#### Scenario: Settings confirmed

- **WHEN** a qualified Claude Code adapter starts a session for a profile with level Accept edits, Model `opus` and effort `high`, and its last answer shows all three
- **THEN** the session becomes ready only after that answer, and the chat reports Accept edits, `opus` and `high` as confirmed

#### Scenario: Continue applies settings after restoration

- **WHEN** a saved Claude Code chat continues and the adapter loads it
- **THEN** the settings are set and confirmed after the load and before the chat becomes ready

### Requirement: A Claude Code session whose settings fail never becomes ready

Any refusal, other value, missing or malformed option, adapter exit or expired settings deadline SHALL fail the session before it becomes ready, and no prompt SHALL be accepted. The pane SHALL show *settings not applied* with the field and the cause, also for Continue; an adapter exit SHALL show as an exit while applying that field. A new session's record SHALL be kept, a saved record SHALL be unchanged, and each later Continue SHALL apply the settings again.

#### Scenario: Model not offered

- **WHEN** the profile's Model is `opus-9` and the adapter refuses it
- **THEN** the pane shows *settings not applied* naming Model and the adapter's reason before the session becomes ready, no prompt is accepted, and the adapter is terminated

#### Scenario: Adapter reports another value

- **WHEN** the adapter answers the mode request with a current mode of `default` while `bypassPermissions` was asked for
- **THEN** the session fails saying the adapter did not apply Full access, before it becomes ready

#### Scenario: A later request resets an earlier value

- **WHEN** the adapter confirms mode `acceptEdits`, then answers the model request with `configOptions` whose mode is `bypassPermissions`
- **THEN** the session fails naming the Permissions field, before it becomes ready

#### Scenario: Adapter exits while settings are applied

- **WHEN** the adapter process exits after the desktop attached and before it answered the effort request, whether the exit or the failed request is noticed first
- **THEN** the session fails before it becomes ready, the pane shows an adapter exit while applying Reasoning effort, and the containment unit is settled once

#### Scenario: Credit withheld while settings apply

- **WHEN** the desktop stops granting credit on the event channel while the adapter sends notifications during the mode request
- **THEN** the session stays *Starting* while applying settings and the settings deadline does not run out; when credit is granted again the settings are confirmed, and Close instead ends the unit

#### Scenario: Settings request not answered

- **WHEN** the adapter never answers the mode request and the settings deadline expires
- **THEN** the pane shows *settings not applied* naming the Permissions field as not answered in time, and the adapter is terminated

#### Scenario: Continue keeps the saved record

- **WHEN** Continue of a saved Claude Code chat fails because its effort was refused
- **THEN** the pane shows *settings not applied* naming Reasoning effort, not *resume unavailable*, the saved record is unchanged, and Continue can be chosen again

### Requirement: An unqualified Claude Code adapter starts only on request

For an adapter not qualified for `settings`, the host SHALL refuse before `session/new` and name the adapter version. **Start anyway** SHALL use only the adapter's settings and report that Kumiko's settings were not applied. It applies to one new start, is never stored, and SHALL NOT apply to Continue. A qualified adapter SHALL always get Kumiko's settings. Source: owner answer 4 (C5).

#### Scenario: Refused by default

- **WHEN** the user starts a Claude Code profile whose adapter reports version 0.80.0, which is not qualified for settings
- **THEN** the start fails naming 0.80.0 and offers **Start anyway**, the adapter is terminated, and no session record is stored

#### Scenario: Start anyway

- **WHEN** the user chooses **Start anyway** for that profile
- **THEN** a session starts without any `session/set_config_option` request, and the chat says that Kumiko's level, model and effort are not applied

#### Scenario: Start anyway with a qualified adapter

- **WHEN** a start asks for **Start anyway** and the adapter reports a version qualified for settings
- **THEN** Kumiko's settings are set and confirmed as for any start

#### Scenario: Start anyway is not remembered

- **WHEN** the user chose **Start anyway** for a profile, and later starts the same profile again or continues that chat
- **THEN** the new start is refused again with **Start anyway** offered, and Continue applies no waiver

### Requirement: OMP settings go on its command line

The host SHALL put `--approval-mode=<mode>` for the effective level, `--model=<model>` when Model is set and `--thinking=<effort>` when effort is set, each as one `flag=value` token, after the executable and before every profile argument.

#### Scenario: Settings first

- **WHEN** OMP at or above the settings minimum starts a profile with arguments `--mode rpc`, level Full access and effort `high`
- **THEN** OMP receives `--approval-mode=yolo --thinking=high --mode rpc`

#### Scenario: Profile arguments cannot take the settings

- **WHEN** an OMP profile's arguments are `--mode rpc --append-system-prompt`, with the value-taking flag last, and its level is Ask
- **THEN** OMP receives `--approval-mode=always-ask` before `--mode rpc --append-system-prompt`, so no profile argument can take it as a value

#### Scenario: Continue keeps the session selector

- **WHEN** a saved OMP chat continues with a profile whose arguments are `--mode rpc`, at level Ask
- **THEN** OMP receives `--approval-mode=always-ask --mode rpc --resume` with the saved session file

#### Scenario: Continue with a start-only argument

- **WHEN** a saved OMP chat continues with the profile whose arguments end with `--append-system-prompt`
- **THEN** Continue is refused before spawn naming that argument, as for any argument outside the Continue allowlist, and the saved record is unchanged

#### Scenario: Continue of the OMP built-in

- **WHEN** a saved OMP chat started with the unedited OMP built-in continues
- **THEN** the Continue check reads the built-in's complete launch arguments, including `--mode rpc`, and Continue proceeds

### Requirement: OMP below the settings minimum is refused

OMP settings SHALL follow OMP's minimum-version compatibility from the version whose owner-approved live settings probe of the three native approval modes (`always-ask`, `write`, `yolo`) passed and was recorded. An older OMP SHALL be refused after the version probe and before the session process starts, naming its version and that minimum, with no **Start anyway**.

#### Scenario: OMP older than the settings minimum

- **WHEN** the version probe reports an OMP version that meets the OMP minimum but is below the settings minimum
- **THEN** the start fails naming that version and the settings minimum, no OMP session process starts, and **Start anyway** is not offered

### Requirement: A built-in profile stores only the edits made to it

For a built-in, the host SHALL store only changed fields, keyed by the built-in's id. The composed profile SHALL use the edited executable if set, else the detected one, and place extra arguments after the detected base arguments. List, start, Continue, copy and setting a default SHALL use the same composition. Reset or a save that restores every detected value SHALL delete the edits row. Stored edits SHALL NOT count toward the user profile limit.

#### Scenario: Detection moves the executable

- **WHEN** the OMP built-in has stored effort `high`, and on the next host start OMP is detected at another path
- **THEN** the OMP built-in uses the new path with effort `high`

#### Scenario: Saving all detected values clears the edits

- **WHEN** the desktop saves the edited Codex built-in with every field restored to its detected value, and Codex is not detected on the next host start
- **THEN** the save removes the edits row; the next list has no retained edits for that profile, and any default naming it remains unavailable

#### Scenario: Reset

- **WHEN** the desktop resets the Claude Code built-in
- **THEN** its stored edits are deleted and the list shows the detected profile

#### Scenario: Limit reached

- **WHEN** 64 user profiles are stored and the user edits the Claude Code built-in
- **THEN** the edit is stored, and saving a new user profile is still refused at the limit

#### Scenario: Edits too large

- **WHEN** the desktop saves edits to the OMP built-in whose composed profile would exceed 12 KiB less 256 bytes
- **THEN** the save is refused naming the size, and the stored edits are unchanged

#### Scenario: Edits pass a count limit with the detected base

- **WHEN** the desktop saves 255 extra arguments for the OMP built-in, whose detected base adds two, or 128 environment entries with a Command for the Claude Code built-in
- **THEN** the save is refused naming the argument or environment limit, and the stored edits are unchanged

### Requirement: Edits of a built-in that is not detected are kept but never launched

Edits of a built-in not detected in this host run SHALL be kept and reported apart from the profiles. They SHALL NOT be launchable, offered by a picker or chosen as an automatic or explicit default. An existing default naming that built-in SHALL stay unavailable. When the built-in is detected again it SHALL be listed with those edits.

#### Scenario: Built-in not detected

- **WHEN** the Codex built-in has stored edits and Codex is not detected
- **THEN** the Codex built-in is absent from the listed profiles and reported only as retained edits, a stored Codex default naming it is reported unavailable, and starting it fails as not installed

#### Scenario: Redetected with its edits

- **WHEN** Codex is detected again on a later host start
- **THEN** the Codex built-in is listed with its retained edits, and a default naming it is available again

#### Scenario: Detected path puts the edits over a limit

- **WHEN** the OMP built-in's stored edits fitted, and a later detection finds OMP at a path long enough that the composed profile exceeds its bound
- **THEN** the OMP built-in is reported only as retained edits marked over a limit, is not launchable, and can be reset

#### Scenario: Reset while not detected

- **WHEN** the desktop resets the Codex built-in while it is not detected
- **THEN** its retained edits are deleted, and nothing for it is listed

### Requirement: A copy of a built-in holds its complete launch

A copy of a built-in SHALL be a user profile holding the built-in's executable, base and extra arguments, environment and settings, with the Claude Code program as `CLAUDE_CODE_EXECUTABLE` in its environment. The copy SHALL hold only the built-in's own environment entries, never the inherited or host-built process environment. Its name SHALL be the original name followed by ` copy`, with the original shortened at a character boundary when the result would pass the 256-byte name limit.

#### Scenario: Copy of an unedited built-in

- **WHEN** the user copies the unedited OMP built-in
- **THEN** the new user profile's executable is the detected OMP and its arguments are `--mode rpc`

#### Scenario: Copy keeps an edited Command

- **WHEN** the OMP built-in is detected at `C:\tools\omp.exe`, the user sets its Command to `D:\runtimes\omp.exe`, copies it, and later resets the built-in
- **THEN** the copy's executable is `D:\runtimes\omp.exe` before and after the reset

#### Scenario: Copy of a built-in with the longest name

- **WHEN** the user copies an edited built-in whose name is 256 bytes and has a multibyte character across the shortening point
- **THEN** the copy's name ends with ` copy`, is at most 256 bytes, holds no partial character, and saves unchanged

#### Scenario: Copy of an edited Claude Code built-in

- **WHEN** the user copies the Claude Code built-in whose Command is `C:\tools\claude\claude.exe` and whose extra argument is `--debug`
- **THEN** the new user profile runs the detected Node with the adapter script and `--debug`, its environment sets `CLAUDE_CODE_EXECUTABLE=C:\tools\claude\claude.exe`, and it holds no `PATH` entry

### Requirement: The Claude Code built-in's Command is the Claude Code program

For the Claude Code built-in, Command SHALL name the Claude Code program the adapter runs, passed as `CLAUDE_CODE_EXECUTABLE`, and the detected Node and adapter script SHALL be shown read-only. An empty Command SHALL leave the adapter's own choice. For other profiles, Command SHALL be the profile's executable.

#### Scenario: Command set

- **WHEN** the user sets the Claude Code built-in's Command to `C:\tools\claude\claude.exe`
- **THEN** a session started with it passes `CLAUDE_CODE_EXECUTABLE=C:\tools\claude\claude.exe` to the adapter, and the adapter still runs from the detected Node and script

#### Scenario: Command not found

- **WHEN** the Command names a file that does not exist
- **THEN** the start fails with *executable not found* naming that path, before the adapter starts

### Requirement: A start or Continue captures its launch once

At the start of a start or Continue, the host SHALL resolve the profile, the all-agents level, the launch arguments, the environment and the settings once. Every later step of that run SHALL use that capture: the launch, the settings applied and confirmed, and the fingerprint reported with them. An edit made after capture SHALL apply from the next start or Continue.

#### Scenario: Edit before the desktop attaches

- **WHEN** a Claude Code start has captured its launch at Full access, and before the desktop attaches the user sets the profile to Ask and the all-agents level to Accept edits
- **THEN** the session applies and confirms Full access, its settings carry the fingerprint captured at start, and the next start uses Ask
