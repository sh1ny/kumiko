# Tasks

## Test map

Every `#### Scenario` in this change's specs. New or changed behaviour starts `red`; scenarios carried unchanged inside a MODIFIED requirement that already pass start `green` and are re-run. Test names are the names the tests get; file paths are from the repository root. Paths and line numbers are checked again after the rebase onto `main` (task 1.1).

| Requirement | Scenario | Test file | Test name | State |
|---|---|---|---|---|
| agent-runtimes → A runtime profile is an argv launch description for an ACP adapter | Launch from an npx profile | `packages/host/test/it/runtime_profiles_test.dart` | a profile's executable and args reach the adapter unchanged (fixture agent reports its argv) | green |
| agent-runtimes → A runtime profile is an argv launch description for an ACP adapter | Argument with spaces and quotes | `packages/process_containment/test/pipes_test.dart` | pipes preserve exact argv spaces quotes and empty arguments | green |
| agent-runtimes → A runtime profile is an argv launch description for an ACP adapter | Override does not leak | `packages/host/test/it/runtime_profiles_test.dart` | profile env override reaches only its own sessions, not a terminal or another profile's session | green |
| agent-runtimes → A runtime profile is an argv launch description for an ACP adapter | Codex argv profile | `packages/host/test/it/codex_profiles_test.dart` | Codex: Codex argv profile | green |
| agent-runtimes → A runtime profile is an argv launch description for an ACP adapter | Unsupported runtime kind | `packages/host/test/it/codex_profiles_test.dart` | Codex: Unsupported runtime kind | green |
| agent-runtimes → A runtime profile is an argv launch description for an ACP adapter | OMP argv profile | `packages/host/test/it/omp_profiles_test.dart` | OMP: OMP argv profile | green |
| agent-runtimes → An installed adapter is detected as a built-in profile | Adapter installed with npm on Windows | `packages/host/test/agent/adapter_detector_test.dart` | Windows npm layout (fixture dir with claude-agent-acp.cmd, node_modules/.../dist/index.js, node.exe) yields node.exe + absolute index.js | green |
| agent-runtimes → An installed adapter is detected as a built-in profile | Adapter on PATH on macOS | `packages/host/test/agent/adapter_detector_test.dart` | POSIX npm layout (bin symlink to dist/index.js, node beside it) yields absolute node + absolute index.js | green |
| agent-runtimes → An installed adapter is detected as a built-in profile | Desktop started from the Dock | `packages/host/test/agent/adapter_detector_test.dart; tool/check_qualification.dart` | PATH without the install dir still finds the adapter in a well-known directory (fixture home); qualification check > the macOS Finder/Dock item is recorded pass or unproven (user-verified) | green |
| agent-runtimes → An installed adapter is detected as a built-in profile | Adapter not installed | `packages/host/test/it/runtime_profiles_test.dart` | runtimes: Adapter not installed | green |
| agent-runtimes → An installed adapter is detected as a built-in profile | Built-in profile cannot be edited | `packages/host/test/it/runtime_profiles_test.dart` | runtimes: Built-in profile cannot be edited | green |
| agent-runtimes → An installed adapter is detected as a built-in profile | Built-in profile edited | `packages/host/test/it/runtime_profiles_test.dart` | runtimes: Built-in profile edited | green |
| agent-runtimes → An installed adapter is detected as a built-in profile | Only Codex is installed | `packages/host/test/it/codex_profiles_test.dart; packages/desktop/test/agent_test.dart` | Codex: Codex is installed on PATH; focused agent UI launcher with no runtime profile offers Add profile naming package and Node >= 22 | green |
| agent-runtimes → Runtime capabilities are claimed only from evidence | Qualified version | `packages/host/test/agent/qualification_test.dart` | listed (name, version) advertising loadSession claims load | green |
| agent-runtimes → Runtime capabilities are claimed only from evidence | Unqualified version | `packages/host/test/it/agent_continue_test.dart` | same exact unlisted fixture without override is not-qualified; records remain known and read-only | green |
| agent-runtimes → Runtime capabilities are claimed only from evidence | Unqualified version in a new session | `packages/host/test/it/agent_test.dart` | runtimes: Unqualified version in a new session | green |
| agent-runtimes → Runtime capabilities are claimed only from evidence | Qualified version does not advertise an option | `packages/host/test/it/agent_test.dart` | runtimes: Qualified version does not advertise an option | green |
| agent-runtimes → Runtime capabilities are claimed only from evidence | Advertised feature missing | `packages/host/test/it/agent_continue_test.dart` | qualified fixture version advertising neither load nor resume answers not-advertised | green |
| agent-runtimes → Runtime capabilities are claimed only from evidence | Adapter speaks another protocol version | `packages/host/test/it/agent_test.dart` | fixture answering protocolVersion 2 fails the start with unsupported ACP protocol version and leaves no process | green |
| agent-runtimes → Runtime capabilities are claimed only from evidence | Codex follows minimum-version compatibility | `packages/host/test/it/codex_profiles_test.dart` | Codex: Codex follows minimum-version compatibility | green |
| agent-runtimes → Runtime capabilities are claimed only from evidence | OMP follows minimum-version compatibility | `packages/host/test/it/omp_test.dart` | OMP: OMP follows minimum-version compatibility | green |
| agent-runtimes → Native Codex detection never borrows another application's private installation | Codex is installed on PATH | `packages/host/test/it/codex_profiles_test.dart` | Codex: Codex is installed on PATH | green |
| agent-runtimes → Native Codex detection never borrows another application's private installation | Only a Windows batch shim exists | `packages/host/test/it/codex_profiles_test.dart` | Codex: Only a Windows batch shim exists | green |
| agent-runtimes → Native Codex detection never borrows another application's private installation | Only Tern has installed Codex | `packages/host/test/it/codex_profiles_test.dart` | Codex: Only Tern has installed Codex | green |
| agent-runtimes → Native OMP detection never borrows another application's private installation | OMP installed by its installer | `packages/host/test/agent/adapter_detector_test.dart` | OMP: OMP installed by its installer | green |
| agent-runtimes → Native OMP detection never borrows another application's private installation | Only a shim exists | `packages/host/test/agent/adapter_detector_test.dart; packages/host/test/it/omp_profiles_test.dart` | OMP: Only a shim exists | green |
| agent-runtimes → Native OMP detection never borrows another application's private installation | Only a private copy exists | `packages/host/test/agent/adapter_detector_test.dart; packages/host/test/it/omp_profiles_test.dart` | OMP: Only a private copy exists | green |
| agent-runtimes → A profile carries Model, Reasoning effort and Permissions | Upgrade keeps a profile's meaning | `packages/host/test/store/migrations_test.dart` | Upgrade keeps a profile's meaning | green |
| agent-runtimes → A profile carries Model, Reasoning effort and Permissions | Invalid value refused | `packages/domain/test/runtime_profile_test.dart` | runtimes: Invalid value refused | green |
| agent-runtimes → One Permissions level applies to every agent unless a profile sets its own | First start after the upgrade | `packages/host/test/it/agent_runtime_environment_test.dart` | runtimes: Command set; runtimes: First start after the upgrade | green |
| agent-runtimes → One Permissions level applies to every agent unless a profile sets its own | Profile overrides the level | `packages/host/test/it/omp_profiles_test.dart` | runtimes: Profile overrides the level | green |
| agent-runtimes → One Permissions level applies to every agent unless a profile sets its own | Unknown level refused | `packages/host/test/it/runtime_profiles_test.dart` | runtimes: Unknown level refused | green |
| agent-runtimes → An agent that cannot do a level uses the nearest stricter one | OMP asked to approve for the user | `packages/host/test/it/omp_profiles_test.dart` | runtimes: OMP asked to approve for the user | green |
| agent-runtimes → An agent that cannot do a level uses the nearest stricter one | Claude Code at Full access | `packages/host/test/it/agent_test.dart` | runtimes: Claude Code at Full access | green |
| agent-runtimes → An agent that cannot do a level uses the nearest stricter one | Codex levels not applied by Kumiko | `packages/host/test/it/codex_profiles_test.dart` | runtimes: Codex levels not applied by Kumiko | green |
| agent-runtimes → Arguments never set what Kumiko manages | Save refused | `packages/host/test/it/runtime_profiles_test.dart` | runtimes: Save refused | green |
| agent-runtimes → Arguments never set what Kumiko manages | Stored profile flagged and refused at start | `packages/host/test/it/omp_profiles_test.dart` | runtimes: Stored profile flagged and refused at start | green |
| agent-runtimes → Arguments never set what Kumiko manages | Continue refused | `packages/host/test/it/omp_test.dart` | runtimes: Continue refused | green |
| agent-runtimes → A managed argument is matched with the value it takes | Flag without a value | `packages/domain/test/runtime_profile_test.dart` | runtimes: Flag without a value | green |
| agent-runtimes → A managed argument is matched with the value it takes | Inline value before a positional argument | `packages/host/test/it/runtime_profiles_test.dart` | runtimes: Inline value before a positional argument | green |
| agent-runtimes → Claude Code settings are set and confirmed before the chat starts | Settings confirmed | `packages/host/test/it/agent_test.dart` | runtimes: Settings confirmed | green |
| agent-runtimes → Claude Code settings are set and confirmed before the chat starts | Continue applies settings after restoration | `packages/host/test/it/agent_continue_test.dart` | runtimes: Continue applies settings after restoration | green |
| agent-runtimes → A Claude Code session whose settings fail never becomes ready | Model not offered | `packages/host/test/it/agent_test.dart` | runtimes: Model not offered | green |
| agent-runtimes → A Claude Code session whose settings fail never becomes ready | Adapter reports another value | `packages/host/test/it/agent_test.dart` | runtimes: Adapter reports another value | green |
| agent-runtimes → A Claude Code session whose settings fail never becomes ready | A later request resets an earlier value | `packages/host/test/it/agent_test.dart` | runtimes: A later request resets an earlier value | green |
| agent-runtimes → A Claude Code session whose settings fail never becomes ready | Adapter exits while settings are applied | `packages/host/test/it/agent_test.dart; packages/host/test/it/agent_continue_test.dart` | runtimes: Adapter exits while settings are applied (process exit; stdout EOF; new and Continue) | green |
| agent-runtimes → A Claude Code session whose settings fail never becomes ready | Credit withheld while settings apply | `packages/host/test/it/agent_test.dart` | runtimes: Credit withheld while settings apply | green |
| agent-runtimes → A Claude Code session whose settings fail never becomes ready | Settings request not answered | `packages/host/test/it/agent_test.dart` | runtimes: Settings request not answered | green |
| agent-runtimes → A Claude Code session whose settings fail never becomes ready | Continue keeps the saved record | `packages/host/test/it/agent_continue_test.dart` | runtimes: Continue keeps the saved record | green |
| agent-runtimes → An unqualified Claude Code adapter starts only on request | Refused by default | `packages/host/test/it/agent_test.dart` | runtimes: Refused by default | green |
| agent-runtimes → An unqualified Claude Code adapter starts only on request | Start anyway | `packages/host/test/it/agent_test.dart` | runtimes: Start anyway | green |
| agent-runtimes → An unqualified Claude Code adapter starts only on request | Start anyway with a qualified adapter | `packages/host/test/it/agent_test.dart` | runtimes: Start anyway with a qualified adapter | green |
| agent-runtimes → An unqualified Claude Code adapter starts only on request | Start anyway is not remembered | `packages/host/test/it/agent_test.dart` | runtimes: Start anyway is not remembered | green |
| agent-runtimes → OMP settings go on its command line | Settings first | `packages/host/test/it/omp_profiles_test.dart` | runtimes: Settings first | green |
| agent-runtimes → OMP settings go on its command line | Profile arguments cannot take the settings | `packages/host/test/it/omp_profiles_test.dart` | runtimes: Profile arguments cannot take the settings | green |
| agent-runtimes → OMP settings go on its command line | Continue keeps the session selector | `packages/host/test/it/omp_test.dart` | runtimes: Continue keeps the session selector | green |
| agent-runtimes → OMP settings go on its command line | Continue with a start-only argument | `packages/host/test/it/omp_profiles_test.dart` | runtimes: Continue with a start-only argument | green |
| agent-runtimes → OMP settings go on its command line | Continue of the OMP built-in | `packages/host/test/it/omp_test.dart` | runtimes: Continue of the OMP built-in | green |
| agent-runtimes → OMP below the settings minimum is refused | OMP older than the settings minimum | `packages/host/test/it/omp_profiles_test.dart` | runtimes: OMP older than the settings minimum | green |
| agent-runtimes → A built-in profile stores only the edits made to it | Detection moves the executable | `packages/host/test/it/runtime_profiles_test.dart` | runtimes: Detection moves the executable | green |
| agent-runtimes → A built-in profile stores only the edits made to it | Saving all detected values clears the edits | `packages/host/test/it/runtime_profiles_test.dart` | runtimes: Saving all detected values clears the edits (built-in default / user profile default) | green |
| agent-runtimes → A built-in profile stores only the edits made to it | Reset | `packages/host/test/it/runtime_profiles_test.dart` | runtimes: Reset | green |
| agent-runtimes → A built-in profile stores only the edits made to it | Limit reached | `packages/host/test/it/runtime_profiles_test.dart` | runtimes: Limit reached | green |
| agent-runtimes → A built-in profile stores only the edits made to it | Edits too large | `packages/host/test/it/runtime_profiles_test.dart` | runtimes: Edits too large | green |
| agent-runtimes → A built-in profile stores only the edits made to it | Edits pass a count limit with the detected base | `packages/host/test/it/runtime_profiles_test.dart` | runtimes: Edits pass a count limit with the detected base | green |
| agent-runtimes → Edits of a built-in that is not detected are kept but never launched | Built-in not detected | `packages/host/test/it/runtime_profiles_test.dart` | runtimes: Built-in not detected | green |
| agent-runtimes → Edits of a built-in that is not detected are kept but never launched | Redetected with its edits | `packages/host/test/it/runtime_profiles_test.dart` | runtimes: Redetected with its edits | green |
| agent-runtimes → Edits of a built-in that is not detected are kept but never launched | Detected path puts the edits over a limit | `packages/host/test/it/runtime_profiles_test.dart` | runtimes: Detected path puts the edits over a limit | green |
| agent-runtimes → Edits of a built-in that is not detected are kept but never launched | Reset while not detected | `packages/host/test/it/runtime_profiles_test.dart` | runtimes: Reset while not detected | green |
| agent-runtimes → A copy of a built-in holds its complete launch | Copy of an unedited built-in | `packages/desktop/test/settings_test.dart` | runtimes: Copy of an unedited built-in | green |
| agent-runtimes → A copy of a built-in holds its complete launch | Copy keeps an edited Command | `packages/desktop/test/settings_test.dart; packages/host/test/it/runtime_profiles_test.dart` | runtimes: Copy keeps an edited Command | green |
| agent-runtimes → A copy of a built-in holds its complete launch | Copy of a built-in with the longest name | `packages/host/test/it/runtime_profiles_test.dart` | runtimes: Copy of a built-in with the longest name | green |
| agent-runtimes → A copy of a built-in holds its complete launch | Copy of an edited Claude Code built-in | `packages/desktop/test/settings_test.dart` | copy uses composed built-in launch and truncates its name before copy | green |
| agent-runtimes → The Claude Code built-in's Command is the Claude Code program | Command set | `packages/host/test/it/agent_runtime_environment_test.dart` | runtimes: Command set | green |
| agent-runtimes → The Claude Code built-in's Command is the Claude Code program | Command not found | `packages/host/test/it/agent_test.dart` | runtimes: Command not found | green |
| agent-runtimes → A start or Continue captures its launch once | Edit before the desktop attaches | `packages/host/test/it/agent_test.dart` | runtimes: Edit before the desktop attaches | green |
| agent-sessions → A chat shows the settings it started with | Claude Code confirmed | `packages/desktop/test/agent_test.dart` | ready cannot admit a prompt before the run settings (credit held: false) | green |
| agent-sessions → A chat shows the settings it started with | OMP with a stricter level | `packages/desktop/test/omp_agent_test.dart` | OMP reports the stricter level and keeps Send disabled until the report | green |
| agent-sessions → A chat shows the settings it started with | Start anyway | `packages/desktop/test/agent_test.dart` | Start anyway is one explicit retry in the same pane and waits for the warning | green |
| agent-sessions → A chat shows the settings it started with | Codex chat | `packages/desktop/test/codex_agent_test.dart` | Codex reports its own config and keeps Send disabled until the report | green |
| agent-sessions → A chat shows the settings it started with | Continue shows the settings of this run | `packages/desktop/test/agent_test.dart` | Continue waits for its own settings rather than the previous run’s line | green |
| agent-sessions → A running chat keeps the settings it started with | Level changed while a chat runs | `packages/host/test/it/agent_test.dart` | sessions: Level changed while a chat runs | green |
| agent-sessions → A running chat keeps the settings it started with | Profile removed while a chat runs | `packages/host/test/it/agent_test.dart` | sessions: Profile removed while a chat runs | green |
| agent-sessions → A chat accepts prompts only after showing its settings | Ready arrives before the settings | `packages/desktop/test/agent_test.dart` | ready cannot admit a prompt before the run settings (credit held: false) | green |
| agent-sessions → A chat accepts prompts only after showing its settings | Continue replay fills the channel | `packages/desktop/test/agent_test.dart` | ready cannot admit a prompt before the run settings (credit held: true) | green |
| agent-sessions → A chat accepts prompts only after showing its settings | OMP and Codex sessions | `packages/desktop/test/omp_agent_test.dart; packages/desktop/test/codex_agent_test.dart` | OMP reports the stricter level and keeps Send disabled until the report; Codex reports its own config and keeps Send disabled until the report | green |
| agent-sessions → A chat accepts prompts only after showing its settings | Start anyway warning comes late | `packages/desktop/test/agent_test.dart` | Start anyway is one explicit retry in the same pane and waits for the warning | green |
| agent-sessions → A chat accepts prompts only after showing its settings | Event channel fails first | `packages/desktop/test/agent_test.dart` | a premature event channel close prevents prompts and offers Close | green |
| agent-sessions → A chat accepts prompts only after showing its settings | Settings failure is not a stream failure | `packages/desktop/test/agent_test.dart` | settings failure is not a stream failure (exit first: true/false, events: 0/1) | green |
| desktop-host-protocol → Project operations require a compatible host | Discovery spans replies | `packages/host/test/it/project_protocol_test.dart` | P1 Discovery spans replies | green |
| desktop-host-protocol → Project operations require a compatible host | Stale or incompatible peer | `packages/host/test/it/project_protocol_test.dart` | P2 Stale or incompatible peer | green |
| desktop-host-protocol → Runtime profile changes answer with the current list | Save answers with the list | `packages/host/test/it/runtime_profiles_test.dart` | protocol: Save answers with the list | green |
| desktop-host-protocol → Runtime profile changes answer with the current list | Refused change | `packages/host/test/it/runtime_profiles_test.dart` | protocol: Refused change | green |
| desktop-host-protocol → Runtime profile changes answer with the current list | List cannot be built after the change | `packages/host/test/it/runtime_profiles_test.dart` | protocol: List cannot be built after the change | green |
| desktop-host-protocol → Runtime profile changes answer with the current list | Retried save keeps the profile identity | `packages/host/test/it/runtime_profiles_test.dart` | protocol: Retried save keeps the profile identity | green |
| desktop-host-protocol → Every runtime list carries a generation | Older list arrives late | `packages/desktop/test/agent_profiles_test.dart` | profile generations: an older answer never replaces a mutation snapshot | green |
| desktop-host-protocol → Every runtime list carries a generation | Failed list request keeps the shown list | `packages/desktop/test/agent_profiles_test.dart` | profile generations: a later list failure retains the name but blocks a failed launch | green |
| desktop-host-protocol → Every runtime list carries a generation | Model report raises the generation | `packages/host/test/it/runtime_profiles_test.dart` | protocol: Model report raises the generation | green |
| desktop-host-protocol → The runtime list reports what each profile will run with | Largest list | `packages/host_protocol/test/agent_messages_test.dart` | protocol: Largest list | green |
| desktop-host-protocol → The runtime list reports what each profile will run with | One flag repeated with different values | `packages/host/test/it/runtime_profiles_test.dart` | protocol: One flag repeated with different values | green |
| desktop-host-protocol → Each profile carries a fingerprint of its launch | Inherited level changes the fingerprint | `packages/host/test/it/runtime_profiles_test.dart` | protocol: Inherited level changes the fingerprint | green |
| desktop-host-protocol → Each profile carries a fingerprint of its launch | Same native mode keeps the fingerprint | `packages/host/test/it/runtime_profiles_test.dart` | protocol: Same native mode keeps the fingerprint | green |
| desktop-host-protocol → Each profile carries a fingerprint of its launch | Codex fingerprint ignores the level | `packages/host/test/it/runtime_profiles_test.dart` | protocol: Codex fingerprint ignores the level | green |
| desktop-host-protocol → Each profile carries a fingerprint of its launch | Start anyway fingerprints the launch without settings | `packages/host/test/it/runtime_profiles_test.dart` | protocol: Start anyway fingerprints the launch without settings | green |
| desktop-host-protocol → Each run reports its applied settings once on its event channel | Ready arrives first | `packages/desktop/test/agent_test.dart` | ready cannot admit a prompt before the run settings (credit held: false) | green |
| desktop-host-protocol → Each run reports its applied settings once on its event channel | Desktop attaches late | `packages/host/test/it/agent_test.dart` | protocol: Desktop attaches late | green |
| desktop-host-protocol → Each run reports its applied settings once on its event channel | Failure while applying | `packages/host/test/it/agent_test.dart` | protocol: Failure while applying | green |
| desktop-host-protocol → Each run reports its applied settings once on its event channel | Two runs of one saved chat | `packages/host/test/it/agent_continue_test.dart` | protocol: Two runs of one saved chat | green |
| omp-sessions → OMP versions below the minimum are refused before spawn | Supported version | `packages/host/test/it/omp_test.dart; packages/host/test/agent/version_probe_test.dart` | OMP: Supported version (extended: settings minimum and a newer unrecorded version) | green |
| omp-sessions → OMP versions below the minimum are refused before spawn | Version too old | `packages/host/test/it/omp_test.dart; packages/host/test/agent/version_probe_test.dart` | OMP: Version too old (below 18.20.1) | green |
| omp-sessions → OMP versions below the minimum are refused before spawn | Probe fails | `packages/host/test/it/omp_test.dart; packages/host/test/agent/version_probe_test.dart` | OMP: Probe fails | green |
| omp-sessions → OMP versions below the minimum are refused before spawn | Executable replaced after the probe | `packages/host/test/it/omp_test.dart` | OMP: Executable replaced after the probe | green |
| omp-sessions → OMP versions below the minimum are refused before spawn | Version below the settings minimum | `packages/host/test/it/omp_test.dart` | OMP: Version below the settings minimum | green |
| omp-sessions → Real OMP qualification is recorded separately from regression tests | Approved Windows desktop walk completes | `tool/test/check_qualification_test.dart` | reports a complete Windows attempt for its exact version | green |
| omp-sessions → Real OMP qualification is recorded separately from regression tests | A required observation fails or does not occur | `tool/test/check_qualification_test.dart` | does not combine failed and incomplete attempts | green |
| omp-sessions → OMP interactive requests are declined until supported | Tool approval requested | `packages/host/test/agent/omp_driver_test.dart` | OMP: Tool approval requested before admission is declined | green |
| omp-sessions → OMP interactive requests are declined until supported | Unrecognized or incomplete approval | `packages/host/test/agent/omp_driver_test.dart` | OMP: A redacted approval preview does not offer a choice | green |
| omp-sessions → OMP interactive requests are declined until supported | Open URL request | `packages/host/test/agent/omp_driver_test.dart` | OMP: Open URL request needs no response | green |
| omp-sessions → OMP interactive requests are declined until supported | Request after the turn | `packages/host/test/it/omp_test.dart` | OMP: Withdrawal and turn end retire the exact approval | green |
| omp-sessions → OMP interactive requests are declined until supported | Non-approval dialogs remain unavailable | `packages/host/test/agent/omp_driver_test.dart` | OMP: Non-approval dialogs cancel without accepting defaults | green |
| omp-sessions → OMP interactive requests are declined until supported | Native policy remains in force | `packages/desktop/test/omp_agent_test.dart` | OMP: Approval guidance states native policy and limits | green |
| omp-sessions → OMP interactive requests are declined until supported | Model and effort alongside the approval mode | `packages/host/test/it/omp_test.dart` | OMP: Model and effort alongside the approval mode | green |
| omp-sessions → OMP configuration and sign-in stay native | User-configured provider | `packages/host/test/it/omp_test.dart` | OMP: User-configured provider | green |
| omp-sessions → OMP configuration and sign-in stay native | Profile override does not leak | `packages/host/test/it/omp_profiles_test.dart` | OMP: Profile override does not leak | green |
| settings-window → Settings opens from the status bar, a shortcut and the launcher | Shortcut while a terminal is focused | `packages/desktop/test/settings_test.dart` | shortcut opens above a terminal, never types into it, and restores focus | green |
| settings-window → Settings opens from the status bar, a shortcut and the launcher | Opened from the launcher | `packages/desktop/test/settings_test.dart` | launcher offers Agent settings rather than Runtime profiles | green |
| settings-window → Settings opens from the status bar, a shortcut and the launcher | Host connection lost | `packages/desktop/test/settings_test.dart` | settings opened after host loss show no stale rows or level | green |
| settings-window → While Settings is open only its own shortcut reaches the workbench | New terminal while Settings is open | `packages/desktop/test/settings_test.dart` | settings suppress New terminal and preserve an edited form through host loss | green |
| settings-window → While Settings is open only its own shortcut reaches the workbench | Shortcut toggles Settings | `packages/desktop/test/settings_test.dart` | Settings toggles back to the chat composer and leaves keys with an upper dialog | green |
| settings-window → While Settings is open only its own shortcut reaches the workbench | Before the workbench loads | `packages/desktop/test/settings_test.dart` | settings shortcut is inert until the workbench loads | green |
| settings-window → Settings covers the workbench without stopping it | Terminal output while Settings is open | `packages/desktop/test/settings_test.dart` | a terminal keeps receiving output under Settings without changing its layout | green |
| settings-window → Settings covers the workbench without stopping it | Host lost while Settings is open | `packages/desktop/test/settings_test.dart` | real app root keeps the Settings form and permits host restart while it is open | green |
| settings-window → Settings lists its sections | Wide window | `packages/desktop/test/settings_test.dart` | wide Settings shows Agents alone and narrow Settings folds row actions | green |
| settings-window → Settings lists its sections | Narrow window | `packages/desktop/test/settings_test.dart` | wide Settings shows Agents alone and narrow Settings folds row actions | green |
| settings-window → Leaving with unsaved edits asks first | Esc with edits | `packages/desktop/test/settings_test.dart` | Esc closes a clean form but prompts before discarding an edited model | green |
| settings-window → Leaving with unsaved edits asks first | Discard | `packages/desktop/test/settings_test.dart` | Esc closes a clean form but prompts before discarding an edited model | green |
| settings-window → Leaving with unsaved edits asks first | No edits | `packages/desktop/test/settings_test.dart` | Esc closes a clean form but prompts before discarding an edited model | green |
| settings-window → A profile link opens that profile's form | Edit profile from a failed pane | `packages/desktop/test/agent_test.dart` | Edit profile from a failed pane opens the current form, or names a profile removed meanwhile | green |
| settings-window → A profile link opens that profile's form | The profile was removed meanwhile | `packages/desktop/test/agent_test.dart` | Edit profile from a failed pane opens the current form, or names a profile removed meanwhile | green |
| settings-window → The Agents section groups runtime profiles by agent | Set the OMP default | `packages/desktop/test/agent_profiles_test.dart` | profiles section: Set the OMP default | green |
| settings-window → The Agents section groups runtime profiles by agent | Start from the list | `packages/desktop/test/settings_test.dart` | profile Start uses the current project and does not change its default | green |
| settings-window → The Agents section groups runtime profiles by agent | Start with no workspace selected | `packages/desktop/test/settings_test.dart` | Scratch disables Start; missing default stays visible in its group | green |
| settings-window → The Agents section groups runtime profiles by agent | Missing default shown on its group | `packages/desktop/test/settings_test.dart` | Scratch disables Start; missing default stays visible in its group | green |
| settings-window → Each profile row shows how its permissions are decided | Rows of each agent | `packages/desktop/test/settings_test.dart` | permissions rows and picker name each agent’s effective level | green |
| settings-window → The level picker shows what each agent will do | Choose Accept edits | `packages/desktop/test/settings_test.dart` | choosing a level uses the mutation snapshot and a refused level is not shown | green |
| settings-window → The level picker shows what each agent will do | A level OMP cannot do | `packages/desktop/test/settings_test.dart` | permissions rows and picker name each agent’s effective level | green |
| settings-window → The level picker shows what each agent will do | Storing the level fails | `packages/desktop/test/settings_test.dart` | choosing a level uses the mutation snapshot and a refused level is not shown | green |
| settings-window → The profile form edits a profile's launch and settings | Models from this host run | `packages/desktop/test/settings_test.dart` | Claude models are offered with Other; Codex settings are disabled | green |
| settings-window → The profile form edits a profile's launch and settings | No models reported yet | `packages/desktop/test/settings_test.dart` | model byte limit and environment errors are shown without losing edits | green |
| settings-window → The profile form edits a profile's launch and settings | Codex fields before Kumiko applies them | `packages/desktop/test/settings_test.dart` | Claude models are offered with Other; Codex settings are disabled | green |
| settings-window → The form says when Arguments set a managed setting | OMP profile with approval mode in Arguments | `packages/desktop/test/settings_test.dart` | managed arguments --mode rpc --approval-mode yolo require explicit fix | green |
| settings-window → The form says when Arguments set a managed setting | Leave it unchanged | `packages/desktop/test/settings_test.dart` | leaving a managed argument keeps it and its row mark (edited: true) | green |
| settings-window → A managed argument converts to a field only without loss | Use the level | `packages/desktop/test/settings_test.dart` | managed arguments --mode rpc --approval-mode yolo require explicit fix | green |
| settings-window → A managed argument converts to a field only without loss | No lossless conversion | `packages/desktop/test/settings_test.dart` | managed arguments --mode rpc --approval-mode always-ask-cached require explicit fix | green |
| settings-window → A managed argument converts to a field only without loss | Conflicting matches | `packages/desktop/test/settings_test.dart` | managed arguments --approval-mode=write --config agent.json --auto-approve require explicit fix | green |
| settings-window → A managed argument converts to a field only without loss | Flag without a value | `packages/desktop/test/settings_test.dart` | managed arguments --mode rpc --thinking require explicit fix | green |
| settings-window → A managed argument converts to a field only without loss | Flag that takes no value | `packages/desktop/test/settings_test.dart` | managed arguments --auto-approve --mode rpc --auto-approve require explicit fix | green |
| settings-window → Saving reports its real outcome | Save and make default | `packages/desktop/test/settings_test.dart` | Save and make default is one mutation and a refused save stays in the form | green |
| settings-window → Saving reports its real outcome | Host lost before the answer | `packages/desktop/test/settings_test.dart` | unknown Save outcome preserves the form and Save after reconnect uses its original id | green |
| settings-window → Saving reports its real outcome | Save again after reconnecting | `packages/desktop/test/settings_test.dart` | unknown Save outcome preserves the form and Save after reconnect uses its original id | green |
| settings-window → Saving reports its real outcome | Save refused | `packages/desktop/test/settings_test.dart` | Save and make default is one mutation and a refused save stays in the form | green |
| settings-window → A built-in profile can be edited and reset | Reset an edited built-in | `packages/desktop/test/settings_test.dart` | built-in Edit and Reset keep the detected adapter and discard the edited model | green |
| settings-window → A built-in profile can be edited and reset | Edited built-in not detected | `packages/desktop/test/settings_test.dart` | retained built-in edits offer only Reset | green |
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
| workbench-layout → A failed start offers another profile of the same agent | Default Codex executable is gone | `packages/desktop/test/agent_test.dart` | failed start: Default Codex executable is gone | green |
| workbench-layout → A failed start offers another profile of the same agent | Another profile in the same pane | `packages/desktop/test/agent_test.dart` | failed start: Another profile in the same pane | green |
| workbench-layout → A failed start offers another profile of the same agent | The user cancels | `packages/desktop/test/agent_test.dart` | failed start: The user cancels | green |
| workbench-layout → A failed start offers another profile of the same agent | Unqualified Claude Code adapter | `packages/desktop/test/agent_test.dart` | Start anyway is one explicit retry in the same pane and waits for the warning | green |
| workbench-layout → A failed start offers another profile of the same agent | Start anyway in the same pane | `packages/desktop/test/agent_test.dart` | Start anyway is one explicit retry in the same pane and waits for the warning | green |
| workbench-layout → A failed start offers another profile of the same agent | Edit a built-in from a failed pane | `packages/desktop/test/agent_test.dart` | Edit profile from a failed pane opens the current form, or names a profile removed meanwhile | green |
| workbench-layout → A failed start offers another profile of the same agent | Qualified adapter fails its settings | `packages/desktop/test/agent_test.dart` | settings failure is not a stream failure | green |
| workbench-layout → A failed start offers another profile of the same agent | Continue fails its settings | `packages/desktop/test/agent_test.dart` | Continue that cannot apply settings keeps its record without Start anyway | green |
| workbench-layout → An empty folder offers each agent's start button | Start Codex from an empty folder | `packages/desktop/test/agent_profiles_test.dart` | empty state: Start Codex from an empty folder | green |
| workbench-layout → An empty folder offers each agent's start button | Agent with no profile | `packages/desktop/test/agent_profiles_test.dart` | empty state: Agent with no profile | green |
| workbench-layout → An empty folder offers each agent's start button | Labels before the first list | `packages/desktop/test/agent_profiles_test.dart` | empty state: Labels before the first list | green |
| workbench-layout → An empty folder offers each agent's start button | Listing fails | `packages/desktop/test/agent_profiles_test.dart` | empty state: Listing fails | green |
| workbench-layout → An empty folder offers each agent's start button | A later list fails | `packages/desktop/test/agent_profiles_test.dart` | profile generations: a later list failure retains the name but blocks a failed launch | green |
| workbench-layout → An empty folder offers each agent's start button | Host connection lost | `packages/desktop/test/agent_profiles_test.dart` | profile generations: host replacement does not show names from the old host | green |
| workbench-layout → An empty folder offers each agent's start button | Scratch shows no agent buttons | `packages/desktop/test/agent_profiles_test.dart` | empty state: Scratch shows no agent buttons | green |


Tests follow ADR 0017 and the repository's Windows CI rules: no test asserts elapsed time or sleeps to let something settle. Settings deadlines are fired explicitly through an injected timer after the fixture adapter acknowledges the request; credit stalls advance the same injected clock. Ordering is asserted by events: Claude confirms before `ready()` on the host, the desktop may receive ready first and waits for the settings event, and a lower generation is dropped. Exit races are driven in both orders with controlled completions. Desktop tests answer host requests through controlled completions. No test reads prose documents.

## 1. Settle assumptions, qualify and record the ADR

- [x] 1.1 Rebase `feat/profile-settings` onto `main` if anything landed since `8eb26cf3fb`. Take the next protocol and store numbers and write them into design.md D14 if they differ from 5 and 11. Re-check the line numbers cited in design.md Context on the rebased tree. A changed claim is design drift: stop. Verify `git log main..HEAD` shows only this change's commits and `mise run check` passes.
- [x] 1.2 Verify A2 and A3 for Claude: on Windows and on Linux or macOS, run the installed `@agentclientprotocol/claude-agent-acp` 0.99.1 through a new session, `session/load` and `session/resume`. For each, set mode, model and effort with `session/set_config_option`, check the last answer shows all three, check `bypassPermissions` is accepted as a non-root user, and check `CLAUDE_CODE_EXECUTABLE` selects the Claude Code program. Record the runs in `docs/qualification/claude-agent-acp.md`. A failed case is design drift: stop.
- [x] 1.3 Verify A1 for OMP 19.8.4:
  - Freeze one scratch plan for all three trials with the exact executable, model, effort, overlay settings and allowed operations. Obtain separate owner approval before any live trial. Use its SHA-256 as the approval reference and an exclusive spent marker as for the desktop walk. Keep the workspaces, profile data, session storage and overlays in scratch. Do not write the owner's config.
  - Use Kumiko's launch order in each trial: `<omp> --approval-mode=<mode> --model=<model> --thinking=<effort> --config <scratch overlay> --mode rpc`, with the scratch session-directory argument in the profile args. Pick `tools.approvalMode` in each overlay so it would change at least one expected outcome. Observe that `always-ask` asks before a scratch file edit; `write` makes a scratch file edit without asking and asks before a scratch shell command; and `yolo` runs a scratch shell command without asking.
  - Record the approval reference, exact version, OS, Kumiko revision, argv order, selected model and effort, and observations per mode in a separate settings-probe section in `docs/qualification/omp-rpc.md`. State that the settings probe does not qualify that version on Windows. Set the minimum only after all trials pass. Record a missing observation as unverified and stop under the drift rule on a failure.
- [x] 1.4 Write `docs/adr/0023-kumiko-managed-agent-settings.md` with the content listed in design.md's ADRs section. It carries C1, C8, C10 and C15 and amends ADR 0004 decision 2, ADR 0012 decisions 4 and 5, ADR 0016 decision 3 and ADR 0018 decision 1 (approval policy only). Add an "Amended by ADR 0023" note to each amended ADR, and update the ADR index and the Runtime protocols line in `openspec/architecture.md`. Verify by reading the diff; `mise run check` passes.

## 2. Domain, protocol and store

- [x] 2.1 Write failing tests in `packages/domain/test/runtime_profile_test.dart`:
  - the "A profile carries Model, Reasoning effort and Permissions" rows;
  - the "A managed argument is matched with the value it takes" rows;
  - `managedArguments('omp')` spans for `flag=value`, `flag value`, a trailing value-taking flag and a value that starts with `-`;
  - lossless conversions (`always-ask-cached` and `--plan-yolo` have none);
  - an unset field left out of the JSON.

  Verify they fail for the missing fields and list.
- [x] 2.2 Implement in `packages/domain/lib/src/profile/profile.dart`:
  - `ReasoningEffort` and `PermissionLevel`;
  - the three optional fields with the Model bound;
  - `managedArguments(kind)` with spans and conversions, with the C2 doc comment;
  - validation that refuses a managed argument as `runtime-argument-conflict {flag, field}`.

  Verify task 2.1's tests pass and flip their rows green.
- [x] 2.3 Write failing tests in `packages/host_protocol/test/agent_messages_test.dart` for:
  - the wire fields: `model`, `reasoningEffort`, `permissions`, `baseArgs`;
  - `RuntimeListResult.generation`, the per-entry status (`Applied` or `NotApplied`, managed matches without values, edited flag, fingerprint), `retainedEdits` and `models`;
  - the mutation messages `runtime/reset`, `runtime/setLevel` and `runtime/save {profile, makeDefault}`, all answering with `RuntimeListResult`;
  - `agent/start {startAnyway}`;
  - the `settings` agent event in both shapes;
  - the `settings-unqualified`, `settings-version-unsupported` and `settings-not-applied` errors;
  - the managed-argument report `{flag, field, count, convertible}` and `retainedEdits` reasons `not-detected` and `over-limit`;
  - the boundary row "One flag repeated with different values";
  - the protocol range 5;
  - the boundary row "Largest list", with escaping strings, 256 arguments, 4 KiB detected paths, pre-upgrade profiles holding every OMP managed flag (from a store fixture), and decoding of every profile.

  Verify they fail.
- [x] 2.4 Implement the message changes and the version bump in `packages/host_protocol/lib/src/messages.dart` and the event in the agent event types. Verify task 2.3's tests pass, re-run `P1 Discovery spans replies`, make `P2 Stale or incompatible peer` speak version 4 against 5, and flip the rows green. Write C13 and C19 into their spec destinations; verify `openspec validate profile-settings --strict`.
- [x] 2.5 Write failing tests in `packages/host/test/store/migrations_test.dart`: "Upgrade keeps a profile's meaning", the new table and columns exist, and a store at 10 migrates in one transaction with no row rewritten. Verify they fail.
- [x] 2.6 Implement `_v11ProfileSettings` in `packages/host/lib/src/store/store.dart`. Verify task 2.5's tests pass, flip the row green, and run `mise run test:host_protocol` and `mise run test:domain`.

## 3. Host runtime profile service

- [x] 3.1 Write failing tests in `packages/host/test/it/runtime_profiles_test.dart` for every row of these requirements mapped to that file:
  - "A built-in profile stores only the edits made to it";
  - "Edits of a built-in that is not detected are kept but never launched";
  - "One Permissions level applies to every agent unless a profile sets its own";
  - "Runtime profile changes answer with the current list";
  - "Every runtime list carries a generation" (host row);
  - "Each profile carries a fingerprint of its launch";
  - the changed rows "Adapter not installed", "Built-in profile cannot be edited" and "Built-in profile edited";
  - "Save refused" for a managed argument;
  - "Edits too large", "Edits pass a count limit with the detected base" and "Detected path puts the edits over a limit";
  - "Copy keeps an edited Command" and "Copy of a built-in with the longest name" (host side: the copy validates as a user profile).

  Use a store fault injected after the change and before commit for "List cannot be built after the change". Verify each fails for the right reason.
- [x] 3.2 Implement D3 in `packages/host/lib/src/agent/runtime_profile_service.dart`: the edits table, `composeBuiltin`, `launchArgs`, `launchEnv`, the 8 KiB edit bound, the composed limits (256 arguments with `baseArgs`, 128 environment entries with the program entry, 12 KiB − 256 B encoded), `retainedEdits` with `over-limit` kept out of `profiles` and default resolution, and `launchEnv` holding stored overrides only, never the inherited or host-built `PATH`. Write the C6 doc comment on `composeBuiltin`. Verify the built-in rows pass and flip green.
- [x] 3.3 Implement D4, D5, D10 and D12 in the same service:
  - `effectiveSettings`, with the C11 doc comment;
  - the `agents.permissions` setting, read as Full access when missing;
  - the fingerprint;
  - every mutation as one transaction that builds and size-checks its answer before commit;
  - the generation raised in the same critical section as every list-changing write and model report;
  - model reports.

  Verify the remaining rows from task 3.1 pass and flip green. Write C7 and C12 into their spec destinations; verify `openspec validate profile-settings --strict`.
- [x] 3.4 Re-run the green rows in `runtime_profiles_test.dart` and `codex_profiles_test.dart`, then `mise run test:host`. All green.
  Evidence: [Ubuntu CI 50537776616](https://github.com/sh1ny/kumiko/actions/runs/50537776616/job/155938574451) passed the full test step, including the host runtime profile and Codex profile regressions.

## 4. Host agent service: checks, OMP and Claude settings

- [x] 4.1 Write failing tests in `packages/host/test/it/omp_profiles_test.dart` and `omp_test.dart` for every OMP row:
  - "OMP settings go on its command line";
  - the OMP rows of the managed-argument and level requirements;
  - "OMP argv profile";
  - "Continue of the OMP built-in", "Continue with a start-only argument" and "OMP below the settings minimum is refused";
  - the omp-sessions rows: the three admission scenarios, the approval-mode and model-and-effort scenarios, and the qualification and native-configuration rows.

  The fixture OMP reports its argv and a configurable version. Verify they fail.
- [x] 4.2 Implement in `packages/host/lib/src/agent/agent_service.dart`:
  - the managed-argument check in `_open`, before the version probe;
  - OMP settings first in argv, with the C14 doc comment on `_open`;
  - one effective OMP minimum after the probe (the higher of 18.20.1 and the recorded settings minimum), refused as `settings-version-unsupported` with no **Start anyway**;
  - the Continue allowlist on the settings arguments followed by `launchArgs`.

  Verify task 4.1's tests pass and flip green.
- [x] 4.3 Extend the fixture Claude adapter under `packages/host/test/it/fixtures/`. It answers `session/new`, `session/load` and `session/resume` with `configOptions` and answers `session/set_config_option`. It can be scripted to:
  - refuse a value;
  - report another value;
  - reset an earlier option on a later answer;
  - omit an option;
  - never answer;
  - exit mid-sequence;
  - report a chosen version;
  - acknowledge receiving a request before answering, so a test can fire the deadline after it;
  - send notifications while a request is pending, for credit-stall tests.

  Verify by a fixture self-test in `fixture_support_test.dart`.
- [x] 4.4 Write failing tests for every Claude row:
  - in `packages/host/test/it/agent_test.dart`: "Claude Code settings are set and confirmed before the chat starts", "A Claude Code session whose settings fail never becomes ready", "An unqualified Claude Code adapter starts only on request", "Qualified version does not advertise an option", "Unqualified version in a new session", "Claude Code at Full access", "First start after the upgrade", "The applied settings reach the chat before the session is ready", "A running chat keeps the settings it started with" and "Command not found";
  - the Continue rows in `agent_continue_test.dart`;
  - "Command set" in `agent_runtime_environment_test.dart`.

  - "A start or Continue captures its launch once" (attach held while the profile and level change);
  - "Credit withheld while settings apply", with the injected clock;
  - "Adapter exits while settings are applied" in both orders, for a new start and Continue.

  "Settings request not answered" fires the injected deadline after the fixture acknowledges the mode request. "Desktop attaches late" attaches only after the start answer is received. Each Claude test asserts the host confirms settings before `ready()` and that a prompt before ready is refused. Verify they fail.
- [x] 4.5 Implement D7, D8, D9 and D11:
  - D15: one immutable `LaunchPlan` resolved at `_open` entry and read by every later step, with the C17 doc comment;
  - `_applySettings` after attach, beside `_restore`, with the combined confirmation and the explicit `settingsTimeout`;
  - the run's `settingsPhase` and the typed `SettingsFailure`, mapped in `_finishFailure` before its restoring branch to `settings-not-applied` or an exit while applying the field;
  - registration that does not call `ready()` while settings are pending;
  - `startAnyway` and `settings-unqualified` before `session/new`;
  - `CLAUDE_CODE_EXECUTABLE` through `launchEnv`;
  - one `settings` event per run on its event channel, from Claude, OMP and Codex.

  Add `settings` to 0.99.1 in `qualified_adapters.dart` with the C4 doc comment and the checker rule, and write the C3 doc comment on `_applySettings`. Verify task 4.4's tests pass and flip green. Re-run the green capability and detection rows in `agent_test.dart`, `agent_continue_test.dart`, `adapter_detector_test.dart`, `codex_profiles_test.dart` and `omp_test.dart`.
- [x] 4.6 Write C5 and C9 into their spec destinations; verify `openspec validate profile-settings --strict`. Run `mise run test:host`; all green.
  Evidence: [Ubuntu CI 50539889147](https://github.com/sh1ny/kumiko/actions/runs/50539889147/job/155945104772) passed all 1,545 host tests (13 skipped), including both exit paths for new and continued Claude chats.

## 5. Desktop Settings

- [x] 5.1 Write failing widget tests in `packages/desktop/test/settings_test.dart` for every settings-window row and the Copy rows:
  - pump `WorkbenchPage` with a fake host whose runtime and settings answers are controlled completions;
  - send key events for the shortcut and New terminal;
  - check focus with `FocusManager.instance.primaryFocus`;
  - drive layout width with `tester.view.physicalSize`.

  Verify each fails for the right reason.
- [x] 5.2 Implement D1 in `packages/desktop/lib/src/workbench_page.dart` and a new `packages/desktop/lib/src/settings/` folder:
  - the overlay over the loaded workbench and the `SettingsSection` registry with Agents;
  - the gear in the status bar;
  - the shortcut in the early key handler, which handles only that chord while Settings is open and keeps modal priority;
  - Esc and focus restoration;
  - deep links;
  - the Discard dialog;
  - the 720 px narrow mode.

  Verify the shell rows pass and flip green.
- [x] 5.3 Implement the Agents section:
  - groups, rows and actions, with retained edits not launchable;
  - the level picker with its per-agent mapping;
  - the profile form with models, the Permissions follow option and disabled Codex fields;
  - managed-argument marks and lossless fixes;
  - Save with **Make it the default**, and the unknown-outcome state;
  - built-in Edit and Reset;
  - Copy of a built-in as its complete launch, with the composed executable and the bounded copy name (shortened at a character boundary before ` copy`).

  Move the grouped list out of `runtime_profiles_dialog.dart` and replace **Runtime profiles...** with **Agent settings...**. Verify the remaining settings rows pass and flip green.
- [x] 5.4 Write failing tests and implement the controller changes in `packages/desktop/lib/src/workbench_controller.dart`:
  - mutations take their answer as the list;
  - a list is shown only when its generation is at least the shown one;
  - a failed list keeps the shown list; a lost host connection clears it.

  Cover the empty-state rows ("Listing fails", "A later list fails", "Host connection lost"), the generation rows and the two changed picker rows in `agent_profiles_test.dart` and `codex_agent_test.dart`. Verify they pass, re-run the green picker rows, and flip rows green.
- [x] 5.5 Write failing tests and implement the failed pane and chat line:
  - in `agent_test.dart`: **Start anyway** and **Edit profile** opening Settings, the failed-start rows (including OMP below the minimum, Continue and a qualified adapter, none offering **Start anyway**), and the *Started with* line rows;
  - the readiness barrier rows of "A chat accepts prompts only after showing its settings", with ready delivered first while event credit is available and while it is withheld, and "Settings failure is not a stream failure" in both orders and with zero events, beside a premature-end case;
  - in `codex_agent_test.dart` and `omp_agent_test.dart`: the Codex and OMP chat lines.

  Write C16 and C18 into their spec destinations. Verify they pass, re-run the green failed-start rows, and flip rows green.
- [x] 5.6 Run `mise run test:desktop` and `mise run check`; all green.
  Evidence: [Ubuntu CI 50539889147](https://github.com/sh1ny/kumiko/actions/runs/50539889147/job/155945104772) passed formatting, analysis and all 707 desktop tests. The later Settings-status UI regression has a dedicated passing widget case.

## 6. Documentation and evidence

- [x] 6.1 Update `openspec/architecture.md`: built-ins are editable through stored edits, the settings path per runtime, and the ownership rows for `runtime_builtin_edit`, `agents.permissions` and the list generation. Update `docs/qualification/omp-rpc.md` so the full desktop walk uses the profile's Model field and Permissions set to Ask. Keep `--config` and `--session-dir` in Arguments. Update the Differences table to match, separately from the settings-probe record. Verify by reading the diff.
- [x] 6.2 [evidence] Capture screenshots from a real run of the built desktop and host → evidence/settings-window.png. They show:
  - the Settings window at Agents;
  - the level picker;
  - a profile form with a managed-argument mark;
  - a failed pane with **Start anyway**;
  - a chat's *Started with* line after **Start anyway**.
  Evidence: `evidence/settings-window.png`, `evidence/settings-level.png`, `evidence/settings-managed-argument.png`, `evidence/settings-start-anyway.png`, and `evidence/settings-unapplied.png`. Captured on Windows with the bundled release at `de353fcf` and a test-only unqualified ACP adapter. No live provider was started.
- [x] 6.3 Send the coordinator the paths to the five screenshots from task 6.2 with one line on what changed. There is no Itsaplan issue for this change; the coordinator posts the evidence for the owner.
- [x] 6.4 [user] The owner checks on the real app. This check is neither settings-probe evidence nor the full OMP qualification walk:
  - Settings opens with **Ctrl+,** and closes back to the same pane;
  - a Claude Code chat started at Ask shows Ask, confirmed by Claude Code;
  - an OMP chat started at Approve for me shows Accept edits in place of it;
  - an unqualified adapter offers **Start anyway** and the chat says the settings are not applied.
  Owner report: all four checks passed on the staged Windows release (`62529b6a`). This is the owner walk only, not a settings probe or full OMP qualification.

## 7. Integration

- [x] 7.1 Run `mise run test:host` and `mise run test` on the final tree, and the desktop integration tests as `.github/workflows/ci.yml` runs them for this OS. All green.
  Evidence: [CI 50551675634](https://github.com/sh1ny/kumiko/actions/runs/50551675634) passed on Windows, Ubuntu and macOS at `62529b6a`, the final runtime and test revision: format, analysis, host and desktop tests, desktop integration tests in debug and profile mode, and bundled release builds.

## Workflow follow-up

- Pre-ship review, push and PR, then archive after merge, as the Specwright workflow runs them.
