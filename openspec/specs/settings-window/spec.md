# settings-window Specification

## Purpose
The Settings window: one place, with sections, for the choices that apply across Kumiko. Its first section is Agents, which holds the runtime profiles and the Permissions level for all agents.

## Requirements

### Requirement: Settings opens from the status bar, a shortcut and the launcher

Settings SHALL open from a gear button in the status bar, from **Ctrl+,** on Windows and Linux or **Cmd+,** on macOS, and from the + menu's **Agent settings...**. The workbench SHALL handle the shortcut before the focused view. The same shortcut, **Esc**, the close button and **Back to workbench** SHALL close it, and closing SHALL return focus to where it was when Settings opened. Source: owner, 2026-12-19.

#### Scenario: Shortcut while a terminal is focused

- **WHEN** a terminal pane is focused and the user presses **Ctrl+,** on Windows
- **THEN** Settings opens at the Agents section and the shell receives no input from the key press

#### Scenario: Opened from the launcher

- **WHEN** the user chooses **Agent settings...** from the + menu
- **THEN** Settings opens at the Agents section, and the + menu no longer offers **Runtime profiles...**

#### Scenario: Host connection lost

- **WHEN** the host connection was lost after the workbench loaded, and the user opens Settings
- **THEN** Settings opens, the Agents section says the host is needed to show and edit agent settings, and no profile row or level picker is shown

### Requirement: While Settings is open only its own shortcut reaches the workbench

Settings SHALL open only once the workbench has loaded; before that its shortcut SHALL do nothing. While Settings is open, its shortcut SHALL be the only workbench shortcut handled, and a dialog above Settings SHALL keep its keys.

#### Scenario: New terminal while Settings is open

- **WHEN** Settings is open with an edited profile form and the user presses the New terminal shortcut
- **THEN** no terminal is created, the active tab underneath is unchanged, and the form keeps its edits

#### Scenario: Shortcut toggles Settings

- **WHEN** a chat's composer is focused, and the user presses **Ctrl+,** twice on Windows with no unsaved edits
- **THEN** Settings opens and closes again, and the chat's composer has focus

#### Scenario: Before the workbench loads

- **WHEN** the workbench is still loading and the user presses **Ctrl+,**
- **THEN** nothing opens, and the loading message stays

### Requirement: Settings covers the workbench without stopping it

Settings SHALL cover the workbench in the same window. Terminals, chats and saves SHALL go on as before. Closing Settings SHALL show the same tab, panes and focus as before it opened. Settings SHALL replace the ordinary status bar with a compact host and protocol footer, hidden in the short editor. Host loss, restart when offered and unresolved cleanup SHALL remain visible or directly accessible even without the footer.

#### Scenario: Terminal output while Settings is open

- **WHEN** a terminal is printing output and the user opens Settings, waits for the output to finish, then closes Settings
- **THEN** the terminal shows all of that output, and the tab and pane that were active before are active again

#### Scenario: Host lost while Settings is open

- **WHEN** Settings is open with an edited profile form and the host connection is lost
- **THEN** Settings stays open, the form keeps the edits, Save is disabled with the reason that the host is not connected, and the workbench shows host lost as it does today

#### Scenario: Recovery without the usual footer

- **WHEN** the 820 by 430 editor loses its host and restart is available
- **THEN** it shows the loss and offers Restart host without closing the draft, and unresolved cleanup when present still opens its list

### Requirement: Settings lists its sections

Settings SHALL list its sections on the left, with the current one marked. This change builds only Agents; a section that is not built SHALL NOT be listed. Below 720 logical pixels of window width the list SHALL become a menu at the top, and each launchable profile row's actions SHALL fold into **Start** and a **More** menu holding the rest.

#### Scenario: Wide window

- **WHEN** Settings is open in a window 1280 logical pixels wide
- **THEN** the section list shows Agents, marked current, and no other entry

#### Scenario: Narrow window

- **WHEN** Settings is open in a window 640 logical pixels wide
- **THEN** the sections are a menu at the top, every launchable profile row shows **Start** and **More**, and **More** offers each other action the wide row offers

### Requirement: Leaving with unsaved edits asks first

When the profile form or the level picker has unsaved edits, closing Settings, switching section, or opening another profile SHALL ask **Discard changes?** with **Keep editing** and **Discard**. **Keep editing** SHALL leave everything as it was. Without unsaved edits nothing SHALL be asked.

#### Scenario: Esc with edits

- **WHEN** the user changed the Model field without saving and presses **Esc**
- **THEN** **Discard changes?** is shown, and **Keep editing** returns to the form with the edited model still in it

#### Scenario: Discard

- **WHEN** **Discard changes?** is shown and the user chooses **Discard**
- **THEN** Settings closes, and the stored profile is unchanged

#### Scenario: No edits

- **WHEN** the form has no unsaved edits and the user presses **Esc**
- **THEN** Settings closes at once with no dialog

### Requirement: A profile link opens that profile's form

A failed pane's **Edit profile** SHALL open Settings at that profile's form. The picker's **Add profile** SHALL open Settings at a new profile form for the picker's agent. If the profile no longer exists, Settings SHALL open at the Agents section and say so.

#### Scenario: Edit profile from a failed pane

- **WHEN** a pane failed to start `omp-fast` and the user chooses **Edit profile**
- **THEN** Settings opens with the `omp-fast` form shown

#### Scenario: The profile was removed meanwhile

- **WHEN** the user chooses **Edit profile** for `omp-fast` after it was removed
- **THEN** Settings opens at the Agents section and says that `omp-fast` no longer exists

### Requirement: The Agents section groups runtime profiles by agent

The Agents section SHALL list profiles grouped by agent: every supported agent, then one read-only group per unsupported kind that a stored profile names. Each supported group SHALL show its default, or that it is missing, and offer **Set default** on each other launchable row and **Start** on every launchable row. An agent with no profile SHALL show how to install it and an **Add <agent> profile** action.

#### Scenario: Set the OMP default

- **WHEN** the user chooses **Set default** on `omp-dev` in the OMP group
- **THEN** the OMP group marks `omp-dev` as its default and the Claude Code and Codex groups are unchanged

#### Scenario: Start from the list

- **WHEN** workspace A is selected and the user chooses **Start** on `claude-opus-long`
- **THEN** Settings closes, a Claude Code session starts with `claude-opus-long` in a new tab in A, and the Claude Code default is unchanged

#### Scenario: Start with no workspace selected

- **WHEN** Scratch is selected and the user opens Settings
- **THEN** every **Start** is disabled with the reason that a project folder is needed

#### Scenario: Missing default shown on its group

- **WHEN** the Codex default `codex-nightly` no longer exists
- **THEN** the Codex group shows that its default `codex-nightly` is missing until the user sets another

### Requirement: Each profile row shows how its permissions are decided

Each launchable row SHALL show its effective Permissions level and the level it is used in place of, or, when Kumiko does not apply that agent's settings, that its own config decides. A negotiated Codex row SHALL also distinguish a profile override from the all-agents level.

#### Scenario: Rows of each agent

- **WHEN** the all-agents level is Approve for me and no profile sets its own
- **THEN** Claude Code rows show Approve for me, OMP rows show Accept edits in place of Approve for me, and Codex rows show inherited Approve for me when negotiated or say Codex's own config decides otherwise

### Requirement: The level picker shows what each agent will do

The Agents section SHALL show **Permissions for all agents** with the four levels. For each level the picker SHALL show what each supported agent does at it, including the stricter level used where an agent cannot do it and **from your Codex config** without negotiated Codex settings. Choosing a level SHALL store it at once.

#### Scenario: Choose Accept edits

- **WHEN** the level is Full access and the user chooses Accept edits
- **THEN** the picker shows Accept edits, inherited Claude Code, OMP and negotiated Codex rows show Accept edits after refresh, explicit overrides stay unchanged, and unnegotiated Codex rows still say their own config decides

#### Scenario: A level OMP cannot do

- **WHEN** the picker is open
- **THEN** the Approve for me row says OMP uses Accept edits instead, and the Codex column shows Approve for me if negotiated or **from your Codex config** otherwise

#### Scenario: Storing the level fails

- **WHEN** the user chooses Ask and the host refuses to store it
- **THEN** the picker shows the level the host still has, and the failure is shown with its reason

### Requirement: The profile form edits a profile's launch and settings

The form SHALL show Name, Command, Arguments, Environment, Model, Reasoning effort and Permissions. Model SHALL offer the models the agent reported in this host run and **Other...** for free text. Permissions SHALL offer **Follow all agents (<level>)** and the four levels. Fields Kumiko does not apply for that agent SHALL be disabled with the reason. Negotiated Codex SHALL reuse the same controls as the other agents.

#### Scenario: Models from this host run

- **WHEN** a Claude Code session in this host run reported the models `default`, `opus` and `sonnet`, and the user opens a Claude Code profile
- **THEN** Model offers `default`, `opus`, `sonnet` and **Other...**

#### Scenario: No models reported yet

- **WHEN** no session of that agent has reported models in this host run
- **THEN** Model is a free-text field that accepts at most 256 bytes and no control character, and saving a longer value is refused with the reason

#### Scenario: Codex fields before Kumiko applies them

- **WHEN** a Codex profile is opened without negotiated Codex settings
- **THEN** Model, Reasoning effort and Permissions are disabled and say that Codex uses its own config, while Name, Command, Arguments and Environment can be edited

#### Scenario: Codex fields available with negotiation

- **WHEN** the user opens a Codex profile with the capability negotiated
- **THEN** Model, Reasoning effort and Permissions can be edited using the existing form controls and saved on the profile

### Requirement: The form says when Arguments set a managed setting

When Arguments hold an argument that sets model, effort or permissions for that agent, the form SHALL mark each match, name the field that owns the setting, and disable Save. It SHALL offer **Remove the argument**, which removes each match with the value it takes. Nothing SHALL change until the user picks a fix.

#### Scenario: OMP profile with approval mode in Arguments

- **WHEN** the user opens `omp-fast`, whose Arguments hold `--mode rpc --approval-mode yolo`
- **THEN** `--approval-mode yolo` is marked as setting Permissions, Save is disabled, and **Use Full access for this profile** and **Remove the argument** are offered

#### Scenario: Leave it unchanged

- **WHEN** the user picks neither and closes the form with **Discard**
- **THEN** the stored `omp-fast` keeps `--approval-mode yolo`, and its row stays marked

### Requirement: A managed argument converts to a field only without loss

The form SHALL offer **Use <value> for this profile** only when every match for that field converts to the same value without loss, which sets the field and removes those matches. A match with no lossless conversion, such as `--approval-mode always-ask-cached` or `--plan-yolo`, SHALL offer only removal or editing by hand.

#### Scenario: Use the level

- **WHEN** the user chooses **Use Full access for this profile** and then Save
- **THEN** the stored `omp-fast` has Permissions Full access and Arguments `--mode rpc`

#### Scenario: No lossless conversion

- **WHEN** a profile's Arguments hold `--mode rpc --approval-mode always-ask-cached`
- **THEN** the match is marked as setting Permissions, only **Remove the argument** is offered, and removing it leaves `--mode rpc`

#### Scenario: Conflicting matches

- **WHEN** a profile's Arguments hold `--approval-mode=write` and `--auto-approve`
- **THEN** both are marked, no level is offered, and **Remove the argument** removes both and leaves the other arguments in order

#### Scenario: Flag without a value

- **WHEN** a profile's last argument is `--thinking`
- **THEN** it is marked as setting Reasoning effort, no effort is offered, and **Remove the argument** removes that one token

#### Scenario: Flag that takes no value

- **WHEN** a profile's Arguments hold `--auto-approve` once, or twice
- **THEN** **Use Full access for this profile** is offered, and choosing it removes every `--auto-approve`

### Requirement: Saving reports its real outcome

Save SHALL store the profile and, when **Make it the default** is ticked, its default in one step. The box SHALL be disabled when the profile is already the default. If the host is lost before it answers, the form SHALL stay open with the edits and say the outcome is unknown. A repeated Save SHALL update the same profile, never add a second one.

#### Scenario: Save and make default

- **WHEN** the user saves a new Claude Code profile `claude-long` with **Make it the default** ticked
- **THEN** `claude-long` is listed and marked as the Claude Code default

#### Scenario: Host lost before the answer

- **WHEN** the user saves `claude-long` and the host connection is lost before the answer
- **THEN** the form stays open with its edits and says the save may or may not have happened

#### Scenario: Save again after reconnecting

- **WHEN** the host had stored `claude-long` before the connection was lost, and the user saves the same form again after reconnecting
- **THEN** exactly one `claude-long` profile is listed

#### Scenario: Save refused

- **WHEN** the user saves a profile whose environment name contains `=`
- **THEN** the form stays open, the Environment field shows the reason, and the stored profiles are unchanged

### Requirement: A built-in profile can be edited and reset

A built-in profile row SHALL offer **Edit** and, once edited, **Reset**. **Reset** SHALL return every field to what detection finds. A built-in that is not detected in this host run but has stored edits SHALL be listed as not detected with its edits kept, and offer **Reset** only.

#### Scenario: Reset an edited built-in

- **WHEN** the user set Model `opus` on `Claude Code (built-in)` and then chooses **Reset**
- **THEN** the row shows the detected settings, and Model is unset

#### Scenario: Edited built-in not detected

- **WHEN** `Codex (built-in)` has stored edits and Codex is not detected in this host run
- **THEN** the Codex group lists `Codex (built-in)` as not detected, says the edits are kept, offers **Reset** only, and its **Start** is not offered

### Requirement: Settings follows the approved window and navigation drawing

Settings SHALL match s2 and s5 at `c1a7ab1`, with the item 588 exceptions in this spec and desktop-appearance. The menu SHALL offer Agents and Back to workbench. Gear and in-page Close SHALL use the Esc discard check; Windows window Close SHALL request quit instead. Agents SHALL use the discard check to return to the list or cancel a picker-bound add without launching.

#### Scenario: Agents overview at 1100 by 660

- **WHEN** Settings opens at Agents at the s2 size and normal text scale
- **THEN** the 210 px left column has a serif Settings heading, inset highlighted Agents with an accent line, and bottom Back to workbench with a left arrow and Esc hint
- **AND** the main pane starts with a serif Agents heading and outlined cross and Close at right, without another header across the window
- **AND** the 24 px footer groups the connection dot, Host connected and negotiated Protocol version at left when connected, without a path, host version or second gear

#### Scenario: Compact editor navigation

- **WHEN** the user edits Codex at 820 by 430
- **THEN** the sidebar is 150 px with Settings and selected Agents, the content starts with `Agents › Codex` opposite Close, and no bottom Back link or routine footer takes space
- **AND** the menu still offers Back to workbench

#### Scenario: Keep editing after a navigation attempt

- **WHEN** the user changes a field then chooses the gear, Close, Back to workbench or Agents and picks Keep editing
- **THEN** the same editor retains the changed value, the stored profile stays unchanged and the Settings caption remains

#### Scenario: Resize during editing

- **WHEN** the user resizes a dirty editor across 720 px and back, or increases text size
- **THEN** the same editor stays mounted with its edits and selection, the section menu replaces the list below 720 px, and every field, action and error stays reachable without overlapping another control

### Requirement: The permissions card explains each agent's result

The overview SHALL place a raised, rounded card above Runtime profiles. It SHALL show Permissions for all agents opposite the outlined level selector, the explanation from s2, and the outcome for each supported agent at the stored level, independent of profile overrides. Full access SHALL use the warning colour wherever Settings displays that level.

#### Scenario: All three agents accept edits

- **WHEN** the stored level is Accept edits, Codex settings are negotiated and an OMP profile overrides it with Full access
- **THEN** the card shows Accept edits for Claude Code, OMP and Codex and says `What an agent may do without asking. A profile can set its own level instead.`
- **AND** the OMP row shows Full access in the warning colour

#### Scenario: The host cannot apply the selected level to every agent

- **WHEN** the stored level is Approve for me and Codex settings were not negotiated
- **THEN** the card shows Claude Code using Approve for me, OMP using Accept edits instead and Codex using its own config

### Requirement: Runtime profiles show command and settings beside their actions

The overview SHALL match s2's divided groups with the default at right. A supported row SHALL show the name and short command above Model, Effort and Permissions, followed at right by applicable badges and actions. It SHALL distinguish inherited, explicit, substituted and unapplied settings. Shortening a command for display SHALL NOT change launch data. Only an empty supported group SHALL have a group Add link. One Add profile button SHALL follow the groups.

#### Scenario: Drawn overview with negotiated Codex

- **WHEN** s2 shows the three detected defaults, the custom `claude-opus-long` and an edited OMP default at normal scale
- **THEN** all four rows and Add profile fit without scrolling, the built-ins show `claude`, `codex` and `omp` rather than absolute paths, and the copied `claude-opus-long` row shows `claude` rather than the adapter's Node executable, with `opus`, `high` and `Ask`
- **AND** unset applied values say `Model agent default` and `Effort default`, inherited permissions say `all agents` with the effective level, and the negotiated Codex row does not claim its config decides
- **AND** default badges are amber, only edited built-ins show changed and Reset, and the custom non-default shows outlined Start followed by Set default, Edit, Copy and Remove

#### Scenario: Unsupported or missing profiles

- **WHEN** a supported group has no detected or custom profile, another kind is unsupported and an undetected built-in has retained edits
- **THEN** the empty supported group offers installation help and its Add action, a missing default is named, the unsupported group has no Start, and the retained entry explains why it cannot run and offers only Reset

#### Scenario: Long or blocked row

- **WHEN** a profile has a long name, a long model or a managed argument conflict
- **THEN** its full values and conflict reason are available, actions remain reachable, and no enabled Start bypasses the conflict

### Requirement: Profile controls line up beside their labels

All profile editors SHALL follow the s5 grid with separate labels, compact controls, a breadcrumb and Close. At 820 by 430 with normal text, the reference Codex editor SHALL show Name, Command, Model, Reasoning effort, Permissions and Arguments in that order without scrolling. The editor SHALL retain the full command, detected arguments, Environment, default choice and applicable copy, cancel and save actions. Only a changeable kind needs a selector.

#### Scenario: Negotiated Codex at the drawing size

- **WHEN** the user opens the detected Codex default at 820 by 430, with no reported models, medium effort and inherited Accept edits
- **THEN** Model accepts text, Reasoning effort shows `medium` and Permissions shows `Follow all agents (Accept edits)` beside their labels, with no inactive config note
- **AND** the full command can be edited, detected `app-server` is read-only and distinct from additional Arguments, and the user can reach Environment, the checked disabled default choice, Copy as new profile, Cancel and Save

#### Scenario: The host lacks Codex settings

- **WHEN** the user edits Codex without negotiated settings
- **THEN** the same three controls are disabled with `From your Codex config` and a reason, without disabling the editable launch fields

#### Scenario: Reported models and a refused save

- **WHEN** the user picks Other... from the reported models, enters a custom value and the host refuses the Environment field on save
- **THEN** the form retains the custom value and shows the reason beside Environment, reachable by scrolling without hiding the label or Save
