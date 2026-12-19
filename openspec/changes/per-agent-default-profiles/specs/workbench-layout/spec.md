# Spec Delta

## RENAMED Requirements

- FROM: `### Requirement: The launcher opens Claude Code sessions`
- TO: `### Requirement: The launcher starts each agent with its default profile`

## MODIFIED Requirements

### Requirement: The launcher starts each agent with its default profile

There is one default profile per agent that has been configured, not a default agent for the workbench.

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

**Start with another profile...** SHALL list all profiles of supported agents, grouped by agent, with each default marked. A pick SHALL start once in a new tab; Cancel SHALL open no tab. One-off starts from either the picker or Runtime profiles SHALL NOT move the default. Only the picker's **Make it the default**, initially unticked here, or the section's **Set default** SHALL move it.

#### Scenario: Start a non-default profile once

- **WHEN** the Codex default is `codex-work` and the user picks `codex-personal` with the box unticked

- **THEN** a Codex session starts with `codex-personal` in a new tab, and the Codex default is still `codex-work`

#### Scenario: Pick and make default

- **WHEN** the user picks `claude-opus-long` and ticks **Make it the default**

- **THEN** the session starts with `claude-opus-long` and it becomes the Claude Code default; the other agents' defaults are unchanged

#### Scenario: The picked profile was removed meanwhile

- **WHEN** the picker is open and `codex-personal` is removed before the user picks it

- **THEN** no session starts with another profile, and the user is told that `codex-personal` no longer exists

#### Scenario: Storing the default fails for a valid pick

- **WHEN** the user picks the Codex profile `codex-personal` with **Make it the default** ticked, `codex-personal` still exists, and the host fails to store the default

- **THEN** the session still starts with `codex-personal`, the default is unchanged, and the failure is shown with its reason

#### Scenario: The pick is no longer valid when setting the default

- **WHEN** the user picks the Codex row `work` with **Make it the default** ticked, and `work` has since been removed or now belongs to another agent

- **THEN** the default is refused, no default changes, no session starts, the user is told `work` is no longer a Codex profile, and the profiles are listed again

#### Scenario: Removed after the default is stored, before the start

- **WHEN** the user picks `codex-personal` with the box ticked, the host stores it as the Codex default, and `codex-personal` is removed before the start request

- **THEN** the start is refused because the profile no longer exists, no other profile starts, and the Codex default is reported missing

#### Scenario: Default stored but the list after it fails

- **WHEN** the user ticks **Make it the default**, the host stores it, and the following profile list fails

- **THEN** the picked profile still starts, because the host checked it when storing the default; the labels show the new default after the next successful list

#### Scenario: The host is lost while making it the default

- **WHEN** the user ticks **Make it the default** and the host connection is lost before the answer

- **THEN** no session starts, host lost is shown, nothing is retried by itself, and the next successful list shows whichever default the host has

#### Scenario: Keyboard use

- **WHEN** the picker is open and the user presses Down twice, Space, then Enter

- **THEN** focus moves to the third profile, **Make it the default** is ticked, and that profile starts with the box's value applied

#### Scenario: Continue after the default is stored but the list fails

- **WHEN** Continue opens the picker for a saved Codex chat, the user picks `codex-work` with the box ticked, the host stores it, and the following list fails

- **THEN** the same native thread continues once with `codex-work`, and the labels show the new default after the next successful list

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

### Requirement: Profiles of an unsupported kind are read-only

A group for a kind this version does not support SHALL say it cannot run that kind and offer only **Copy as new profile** and **Remove**. It SHALL NOT claim a default or offer **Start** or **Set default**, and the picker and launcher SHALL NOT list its profiles.

#### Scenario: Profile of an unsupported kind

- **WHEN** a profile `agy-old` of kind `agy`, stored by an earlier version and stored as the `agy` default, is listed by a host that supports only `claude-code`, `codex` and `omp`

- **THEN** an `agy` group shows `agy-old` with **Copy as new profile** and **Remove** only, says this version cannot run `agy`, and the stored `agy` default is unchanged

### Requirement: A failed start offers another profile of the same agent

On a failed start, the pane SHALL show the reason and offer **Start with another profile...** scoped to the same agent, and **Edit profile** for a user profile. Nothing SHALL start without a pick. The chosen profile SHALL start in the failed pane, not a new tab, and SHALL NOT move the default unless **Make it the default** is ticked.

#### Scenario: Default Codex executable is gone

- **WHEN** the Codex default's executable `C:\tools\codex-old\codex.exe` does not exist and the user chooses **Codex**

- **THEN** the new pane shows *Failed* with *executable not found* naming that path, and offers **Start with another profile...**

#### Scenario: Another profile in the same pane

- **WHEN** the user chooses **Start with another profile...** in that failed pane and picks `Codex (built-in)`

- **THEN** the session starts with `Codex (built-in)` in the same pane, no other tab opens, and the Codex default is unchanged

#### Scenario: The user cancels

- **WHEN** the user cancels the picker opened from the failed pane

- **THEN** the pane stays *Failed* with the same reason, and no process starts
