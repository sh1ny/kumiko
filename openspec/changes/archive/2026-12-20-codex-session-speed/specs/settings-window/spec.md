# Spec Delta

## MODIFIED Requirements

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
