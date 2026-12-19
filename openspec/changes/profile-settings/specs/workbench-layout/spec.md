# Spec Delta

## MODIFIED Requirements

### Requirement: Another profile starts once from one picker

**Start with another profile...** SHALL list all launchable profiles of supported agents, grouped by agent, with each default marked; edits kept for a built-in that is not detected SHALL NOT be listed. A pick SHALL start once in a new tab; Cancel SHALL open no tab. One-off starts from either the picker or the Agents section of Settings SHALL NOT move the default. Only the picker's **Make it the default**, initially unticked here, or the Agents section's **Set default** SHALL move it. The picker SHALL offer **Add profile**, which opens Settings at a new profile form for that agent.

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

- **WHEN** the user ticks **Make it the default**, the host stores it and answers with the list, and a later profile list request fails

- **THEN** the picked profile starts, the labels show the new default from the host's answer, and the failed list leaves them in place

#### Scenario: The host is lost while making it the default

- **WHEN** the user ticks **Make it the default** and the host connection is lost before the answer

- **THEN** no session starts, host lost is shown, nothing is retried by itself, and the next successful list shows whichever default the host has

#### Scenario: Keyboard use

- **WHEN** the picker is open and the user presses Down twice, Space, then Enter

- **THEN** focus moves to the third profile, **Make it the default** is ticked, and that profile starts with the box's value applied

#### Scenario: Continue after the default is stored but the list fails

- **WHEN** Continue opens the picker for a saved Codex chat, the user picks `codex-work` with the box ticked, the host stores it and answers with the list, and a later list request fails

- **THEN** the same native thread continues once with `codex-work`, and the labels show the new default from the host's answer

#### Scenario: Continue asks for a profile

- **WHEN** the user chooses Continue on a saved Codex chat whose profile was removed and whose Codex default is missing, then picks `codex-work` with **Make it the default** ticked

- **THEN** the picker lists only Codex profiles, the same native thread continues in the same pane with `codex-work`, and `codex-work` becomes the Codex default; cancelling instead leaves the pane saved, with nothing started

### Requirement: A failed start offers another profile of the same agent

On a failed start, the pane SHALL show the reason and offer **Start with another profile...** scoped to the same agent, and **Edit profile**, which opens the profile in Settings. Only when a new Claude Code start is refused because its adapter is not qualified for settings SHALL it also offer **Start anyway**. Nothing SHALL start without a pick. The chosen profile SHALL start in the failed pane, not a new tab, and SHALL NOT move the default unless **Make it the default** is ticked.

#### Scenario: Default Codex executable is gone

- **WHEN** the Codex default's executable `C:\tools\codex-old\codex.exe` does not exist and the user chooses **Codex**

- **THEN** the new pane shows *Failed* with *executable not found* naming that path, and offers **Start with another profile...**

#### Scenario: Another profile in the same pane

- **WHEN** the user chooses **Start with another profile...** in that failed pane and picks `Codex (built-in)`

- **THEN** the session starts with `Codex (built-in)` in the same pane, no other tab opens, and the Codex default is unchanged

#### Scenario: The user cancels

- **WHEN** the user cancels the picker opened from the failed pane

- **THEN** the pane stays *Failed* with the same reason, and no process starts

#### Scenario: Unqualified Claude Code adapter

- **WHEN** a Claude Code start is refused because adapter 0.80.0 is not qualified for settings

- **THEN** the pane shows the reason naming 0.80.0 and offers **Start anyway**, **Start with another profile...** and **Edit profile**

#### Scenario: Start anyway in the same pane

- **WHEN** the user chooses **Start anyway** in that pane

- **THEN** the session starts in the same pane on the adapter's own settings, and no other tab opens

#### Scenario: Edit a built-in from a failed pane

- **WHEN** a start of `OMP (built-in)` failed because its version is below the settings minimum and the user chooses **Edit profile**

- **THEN** Settings opens with the `OMP (built-in)` form shown, and **Start anyway** is not offered

#### Scenario: Qualified adapter fails its settings

- **WHEN** a Claude Code start with a qualified adapter fails because the adapter refused the model

- **THEN** the pane names the model and offers **Start with another profile...** and **Edit profile**, without **Start anyway**

#### Scenario: Continue fails its settings

- **WHEN** Continue of a saved Claude Code chat fails because its effort was refused

- **THEN** the pane shows the failure without **Start anyway**

## REMOVED Requirements

### Requirement: Runtime profiles are grouped by agent

**Reason**: The grouped list moves into the Settings window's Agents section, and the + menu's **Runtime profiles...** is replaced by **Agent settings...**.

**Migration**: `settings-window` → Requirement: The Agents section groups runtime profiles by agent carries the same behaviour and scenarios.
