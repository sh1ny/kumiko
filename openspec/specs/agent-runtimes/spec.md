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

- **WHEN** an OMP profile specifies an absolute executable and the arguments `--mode rpc`

- **THEN** OMP receives exactly those arguments, unchanged and in order, over private stdio without an ACP wrapper, and Kumiko appends no argument

### Requirement: An installed adapter is detected as a built-in profile

At start the host SHALL look for `claude-agent-acp` on the user's PATH and the well-known install directories stated in the design, and when found offer it as a built-in runtime profile. That profile SHALL run the absolute `node` executable with the adapter package's script path, so it works without the desktop's PATH. Built-in profiles SHALL be read-only.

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

- **THEN** no Claude Code built-in runtime profile is listed, and the Claude Code launcher entry offers to add a profile, naming the npm package and Node ≥ 22

#### Scenario: Built-in profile cannot be edited

- **WHEN** the desktop asks the host to change or remove a built-in runtime profile

- **THEN** the request is refused with a reason and the profile is unchanged; the user can copy it into an editable profile instead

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

For each Claude ACP session the host SHALL record the adapter name and version reported in ACP `initialize`. It SHALL claim a capability only when the adapter advertised it and that adapter version is on the qualified-versions list for it. Unqualified versions SHALL get only the safe baseline: prompt, streamed messages, tool activity, permission requests and cancel. Every other capability SHALL be shown unavailable with the reason. Source: ADR 0004 decision 2.

#### Scenario: Qualified version

- **WHEN** the user chooses Continue on a saved session, and the adapter started for it reports a name and version on the qualified list for `load` and advertises `loadSession`
- **THEN** that run claims `load`, and the earlier conversation is loaded

#### Scenario: Unqualified version

- **WHEN** the user chooses Continue, and the adapter started for it reports a version that is not on the qualified list while advertising `loadSession` and `resume`
- **THEN** the pane shows *resume unavailable: adapter version not qualified* with that version, the adapter is terminated, and the saved record is unchanged

#### Scenario: Unqualified version in a new session

- **WHEN** the user starts a new session and the adapter reports a version that is not on the qualified list
- **THEN** the session runs with the baseline only, and its capabilities show load and resume as unavailable with the version named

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

The host SHALL offer an available installed Codex executable as a read-only built-in profile with native App Server stdio arguments. It SHALL resolve native executables without executing Windows batch shims. Tern or Zed private package directories SHALL NOT be automatic discovery roots. Explicit custom profiles SHALL remain supported. Source: D20 and owner decision 2026-11-10.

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

The host SHALL offer an installed native OMP executable found on PATH or in the official installer's directory as a read-only built-in profile with the arguments `--mode rpc`. It SHALL NOT execute Windows batch or PowerShell shims to find it. Another application's private package directory SHALL NOT be an automatic discovery root. Explicit custom profiles SHALL remain supported. Source: D20, ADR 0004.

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
