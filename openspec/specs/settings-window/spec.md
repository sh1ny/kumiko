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

Settings SHALL cover the whole window except the status bar, over the workbench. The workbench SHALL stay running underneath: terminals, chats and saves SHALL go on as before. Closing Settings SHALL show the same tab, panes and focus as before it opened.

#### Scenario: Terminal output while Settings is open

- **WHEN** a terminal is printing output and the user opens Settings, waits for the output to finish, then closes Settings
- **THEN** the terminal shows all of that output, and the tab and pane that were active before are active again

#### Scenario: Host lost while Settings is open

- **WHEN** Settings is open with an edited profile form and the host connection is lost
- **THEN** Settings stays open, the form keeps the edits, Save is disabled with the reason that the host is not connected, and the workbench shows host lost as it does today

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
