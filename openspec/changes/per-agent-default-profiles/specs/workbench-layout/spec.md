# Spec Delta

## RENAMED Requirements

- FROM: `### Requirement: The launcher opens Claude Code sessions`
- TO: `### Requirement: The launcher starts each agent with its default profile`

## MODIFIED Requirements

### Requirement: The launcher starts each agent with its default profile

The + menu SHALL offer one entry per supported agent (Claude Code, Codex, OMP, and any kind added later). Each entry SHALL name the profile it will start, and choosing it SHALL open a new tab with one chat pane bound to the selected workspace and start a new session with that agent's default profile, with no prompt. Every launch SHALL start a new session; it SHALL NOT focus an existing one. Source: owner, Itsaplan item 540.

#### Scenario: Open Claude Code from the launcher

- **WHEN** workspace A is selected and the user chooses **Claude Code** from the + menu

- **THEN** a new tab opens, active and focused, holding one chat pane bound to A showing *Starting*

#### Scenario: Codex starts its own default in one click

- **WHEN** workspace A is selected, the Claude Code default is `Claude Code (built-in)`, the Codex default is `codex-work`, and the user chooses **Codex**

- **THEN** no dialog opens, and a new tab starts a Codex session with `codex-work`

#### Scenario: The entry names the default

- **WHEN** the user opens the + menu and the Codex default is `codex-work`

- **THEN** the **Codex** entry shows `codex-work` as the profile it will start

#### Scenario: Second session in the same workspace

- **WHEN** a session already runs in A and the user chooses **Claude Code** again

- **THEN** a second tab with a new session opens, and the first session is unchanged

#### Scenario: No runtime profile

- **WHEN** no OMP profile exists and the user chooses **OMP**

- **THEN** no tab opens, and the user is asked to add an OMP profile, naming how to install OMP; **Add OMP profile** opens the profile editor with runtime kind OMP

#### Scenario: Default names a missing profile

- **WHEN** the Codex default `codex-nightly` no longer exists, `Codex (built-in)` is detected, and the user chooses **Codex**

- **THEN** the entry has shown the default as missing, no tab opens yet, and a picker lists only Codex profiles with a message naming `codex-nightly`, and with **Make it the default for Codex** ticked; picking one starts it and, with the box left ticked, makes it the Codex default

#### Scenario: Missing default and no other profile of that agent

- **WHEN** the OMP default `omp-dev` was removed, no other OMP profile exists, and the user chooses **OMP**

- **THEN** no tab opens, and the user is told that `omp-dev` no longer exists and asked to add an OMP profile; the editor opens with kind OMP and **Make it the default for OMP** ticked, and a profile saved with the box cleared does not become the OMP default

## ADDED Requirements

### Requirement: Another profile starts once from one picker

The + menu SHALL offer **Start with another profile...**, which lists every runtime profile grouped by agent with each agent's default marked. Picking a profile SHALL start it once in a new tab. The agent's default SHALL change only when the user ticks **Make it the default**, which SHALL start unticked here. Cancel SHALL open no tab.

#### Scenario: Start a non-default profile once

- **WHEN** the Codex default is `codex-work` and the user picks `codex-personal` with the box unticked

- **THEN** a Codex session starts with `codex-personal` in a new tab, and the Codex default is still `codex-work`

#### Scenario: Pick and make default

- **WHEN** the user picks `claude-opus-long` and ticks **Make it the default**

- **THEN** the session starts with `claude-opus-long` and it becomes the Claude Code default; the other agents' defaults are unchanged

#### Scenario: The picked profile was removed meanwhile

- **WHEN** the picker is open and `codex-personal` is removed before the user picks it

- **THEN** no session starts with another profile, and the user is told that `codex-personal` no longer exists

#### Scenario: Making it the default is refused

- **WHEN** the user ticks **Make it the default** and the host refuses to store the default

- **THEN** the session still starts with the picked profile, the default is unchanged, and the refusal is shown with its reason

#### Scenario: Default stored but the list after it fails

- **WHEN** the user ticks **Make it the default**, the host stores it, and the following profile list fails

- **THEN** the picked profile still starts, because the host checked it when storing the default; the labels show the new default after the next successful list

#### Scenario: The host is lost while making it the default

- **WHEN** the user ticks **Make it the default** and the host connection is lost before the answer

- **THEN** no session starts, host lost is shown, nothing is retried by itself, and the next successful list shows whichever default the host has

#### Scenario: Keyboard use

- **WHEN** the picker is open and the user presses Down twice, Space, then Enter

- **THEN** focus moves to the third profile, **Make it the default** is ticked, and that profile starts with the box's value applied

#### Scenario: Continue asks for a profile

- **WHEN** the user chooses Continue on a saved Codex chat whose profile was removed and whose Codex default is missing, then picks `codex-work` with **Make it the default** ticked

- **THEN** the picker lists only Codex profiles, the same native thread continues in the same pane with `codex-work`, and `codex-work` becomes the Codex default; cancelling instead leaves the pane saved, with nothing started

### Requirement: An empty folder offers each agent's start button

When a folder's surface has no tab, the empty state SHALL show one button per supported agent beside **New terminal**. Each button SHALL name the agent's default profile, as last listed by the host, and start it as the + menu's agent entry does. Before the first list, or when listing failed, a button SHALL show no profile name and still work. An agent without a profile SHALL still show its button, which leads to adding a profile.

#### Scenario: Start Codex from an empty folder

- **WHEN** folder A has no tab, the Codex default is `codex-work`, and the user clicks **Codex**

- **THEN** a new tab in A starts a Codex session with `codex-work`

#### Scenario: Agent with no profile

- **WHEN** no OMP profile exists and the user clicks **OMP** in the empty state

- **THEN** no tab opens, and the user is asked to add an OMP profile

#### Scenario: Labels before the first list

- **WHEN** the host has just connected, the desktop has not yet received a profile list, and folder A has no tab

- **THEN** each agent button shows its agent name without a profile name, a list is requested, and the buttons show the default names once it arrives, without any user action

#### Scenario: Listing fails

- **WHEN** the profile list request fails

- **THEN** the buttons show no profile name, clicking **Codex** lists again and starts the Codex default, and a failure of that list is shown as *Could not list runtime profiles* with nothing started

#### Scenario: Scratch shows no agent buttons

- **WHEN** Scratch is selected and has no tab

- **THEN** the empty state shows **New terminal** and no agent button

### Requirement: Runtime profiles are grouped by agent

**Runtime profiles...** SHALL list profiles grouped by agent: every supported agent, then one read-only group per unsupported kind that a stored profile names. Each supported group SHALL show its default, or that it is missing, and offer **Set default** on each other row and **Start** on every row. An agent with no profile SHALL show how to install it and an **Add <agent> profile** action.

#### Scenario: Set the OMP default

- **WHEN** the user chooses **Set default** on `omp-dev` in the OMP group

- **THEN** the OMP group marks `omp-dev` as its default and the Claude Code and Codex groups are unchanged

#### Scenario: Start from the list

- **WHEN** workspace A is selected and the user chooses **Start** on `claude-opus-long`

- **THEN** a Claude Code session starts with `claude-opus-long` in a new tab in A, and the Claude Code default is unchanged

#### Scenario: Start with no workspace selected

- **WHEN** Scratch is selected and the user opens **Runtime profiles...**

- **THEN** every **Start** is disabled with the reason that a project folder is needed

#### Scenario: Missing default shown on its group

- **WHEN** the Codex default `codex-nightly` no longer exists

- **THEN** the Codex group shows that its default `codex-nightly` is missing until the user sets another

### Requirement: Each profile row shows its command and settings

Each row of a supported agent's group SHALL show the profile name, its command as the user would type it, and a summary of Model, Reasoning effort and Permissions, and SHALL offer **Edit**. A built-in row SHALL offer **Reset** instead of **Remove**, and only after the user has changed it. Paths, Node and adapter scripts SHALL appear only in the form's Advanced section. Source: owner, item 540.

#### Scenario: Claude Code row

- **WHEN** the built-in Claude Code profile runs the ACP adapter with `node.exe`

- **THEN** its row shows `claude` as its command, not the `node.exe` path, and offers **Edit**

#### Scenario: Built-in row after a change

- **WHEN** the user has set Permissions on `Codex (built-in)`

- **THEN** its row summary shows Full access in the warning colour and offers **Reset**, and offers no **Remove**

### Requirement: One profile form for every agent

**Edit**, **Add <agent> profile** and **Copy as new profile** SHALL open one form with Name, Command, Model, Reasoning effort, Permissions, Arguments, Environment, an Advanced section and **Default for <agent>**. Model SHALL offer Agent default, the runtime's reported models and **Other...**. Effort and Permissions SHALL offer their default first, and any level the runtime cannot honour disabled with its reason. The kind SHALL be fixed once saved. Source: owner, item 540.

#### Scenario: Disabled level

- **WHEN** the user opens Permissions on an OMP profile and OMP cannot honour Approve for me

- **THEN** Approve for me is listed, disabled, with the reason, and cannot be chosen

#### Scenario: A model the runtime did not report

- **WHEN** the user chooses **Other...** on the Codex form and types `gpt-6.3-astra-preview`

- **THEN** the profile saves with that model

#### Scenario: Permissions for all agents

- **WHEN** the user sets **Permissions for all agents** to Accept edits at the top of Runtime profiles

- **THEN** every row with unset Permissions shows "same as all agents (accept edits)"

### Requirement: Profiles of an unsupported kind are read-only

A group for a kind this version does not support SHALL say it cannot run that kind and offer only **Copy as new profile** and **Remove**. It SHALL NOT claim a default or offer **Start** or **Set default**, and the picker and launcher SHALL NOT list its profiles.

#### Scenario: Profile of an unsupported kind

- **WHEN** a profile `agy-old` of kind `agy`, stored by an earlier version and stored as the `agy` default, is listed by a host that supports only `claude-code`, `codex` and `omp`

- **THEN** an `agy` group shows `agy-old` with **Copy as new profile** and **Remove** only, says this version cannot run `agy`, and the stored `agy` default is unchanged

### Requirement: A failed start offers another profile of the same agent

When a new session fails to start (for example, the profile's executable is missing or refused), its pane SHALL show the reason and offer **Start with another profile...**, listing only that agent's profiles, and **Edit profile** when the failed profile is a user profile. The chosen profile SHALL start in the same pane. Nothing SHALL start without the user's choice, and the agent's default SHALL not change unless the user ticks **Make it the default**.

#### Scenario: Default Codex executable is gone

- **WHEN** the Codex default's executable `C:\tools\codex-old\codex.exe` does not exist and the user chooses **Codex**

- **THEN** the new pane shows *Failed* with *executable not found* naming that path, and offers **Start with another profile...**

#### Scenario: Another profile in the same pane

- **WHEN** the user chooses **Start with another profile...** in that failed pane and picks `Codex (built-in)`

- **THEN** the session starts with `Codex (built-in)` in the same pane, no other tab opens, and the Codex default is unchanged

#### Scenario: The user cancels

- **WHEN** the user cancels the picker opened from the failed pane

- **THEN** the pane stays *Failed* with the same reason, and no process starts
