# Spec Delta

## MODIFIED Requirements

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

## ADDED Requirements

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

The levels from strictest to loosest SHALL be Ask, Accept edits, Approve for me, Full access. An agent SHALL run each level it supports as its native mode: Claude Code `default`, `acceptEdits`, `auto`, `bypassPermissions`; OMP `always-ask`, `write`, none, `yolo`. A level an agent lacks SHALL run as the nearest stricter level it supports, never a looser one, and the list SHALL report the level actually used.

#### Scenario: OMP asked to approve for the user

- **WHEN** an OMP profile's effective level is Approve for me
- **THEN** OMP runs with `--approval-mode=write`, and the list reports the profile's level as Accept edits, used in place of Approve for me

#### Scenario: Claude Code at Full access

- **WHEN** a Claude Code profile's effective level is Full access
- **THEN** the session's mode is set to `bypassPermissions`

#### Scenario: Codex levels not applied by Kumiko

- **WHEN** the host does not apply Codex settings and a Codex profile is listed while the all-agents level is Ask
- **THEN** the list reports the Codex profile's settings as not applied, decided by Codex's own config, with no effective level, and no Codex start sends them

### Requirement: Arguments never set what Kumiko manages

For each kind the host SHALL hold a list of arguments that set model, effort or permissions. The check SHALL run on the complete launch arguments, a built-in's detected base included. A save holding one SHALL be refused, the list SHALL flag such a stored profile, and start and Continue with it SHALL be refused before any process starts. Stored profiles SHALL NOT be rewritten.

#### Scenario: Save refused

- **WHEN** the desktop saves an OMP profile with arguments `--mode rpc --thinking=high`
- **THEN** the save is refused naming `--thinking` and the Reasoning effort field, and the stored profiles are unchanged

#### Scenario: Stored profile flagged and refused at start

- **WHEN** `omp-fast` was stored before this version with `--approval-mode yolo`, and the user starts it
- **THEN** the list flags `omp-fast` with `--approval-mode` and the Permissions field, the start fails naming both, no process starts, and `omp-fast` is stored unchanged

#### Scenario: Continue refused

- **WHEN** a saved OMP chat's profile holds `--model opus` and the user chooses Continue
- **THEN** Continue fails naming `--model` and the Model field before any process starts, and the saved record is unchanged

### Requirement: A managed argument is matched with the value it takes

The list SHALL say for each managed argument whether it takes a value: for OMP, `--approval-mode`, `--model`, `--provider`, `--thinking` and `--preset` do, and `--auto-approve` and `--plan-yolo` do not. A token SHALL match when it equals the flag or starts with `flag=`. Only the bare spelling of a flag that takes a value SHALL also take the next token, when it exists and does not start with `-`; a `flag=value` token SHALL take only itself.

#### Scenario: Flag without a value

- **WHEN** the desktop saves an OMP profile whose last argument is `--approval-mode`, or that holds `--auto-approve`
- **THEN** the save is refused naming that flag and the Permissions field

#### Scenario: Inline value before a positional argument

- **WHEN** a stored OMP profile's arguments are `--thinking=high notes.md`
- **THEN** the match for `--thinking` spans only `--thinking=high`, and `notes.md` is never part of it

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
