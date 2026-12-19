# Spec Delta

## ADDED Requirements

### Requirement: A chat shows the settings it started with

When a session becomes ready, its chat SHALL show one line with the Permissions level, model and effort it runs with. Each value SHALL be marked by how it is known: confirmed by the agent, passed on its command line, or the agent's own choice. When Kumiko's settings were not applied, the line SHALL say so and give the reason, in place of the values. The line SHALL be shown once per run, from that run's own settings event.

#### Scenario: Claude Code confirmed

- **WHEN** a Claude Code session starts and the adapter confirms Accept edits, `opus` and `high`
- **THEN** the chat shows *Started with Accept edits · model opus · effort high, confirmed by Claude Code*

#### Scenario: OMP with a stricter level

- **WHEN** an OMP session starts at Approve for me with no model or effort set
- **THEN** the chat shows that it started with Accept edits in place of Approve for me, on OMP's command line, with OMP's own model and effort

#### Scenario: Start anyway

- **WHEN** a Claude Code session started with **Start anyway** on adapter 0.80.0 becomes ready
- **THEN** the chat says it started on the adapter's own settings and that Kumiko's level, model and effort are not applied, naming 0.80.0

#### Scenario: Codex chat

- **WHEN** a Codex session becomes ready while Kumiko does not apply Codex settings
- **THEN** the chat says that Codex's own config decides its permissions, model and effort, and shows no Kumiko level

#### Scenario: Continue shows the settings of this run

- **WHEN** a saved Claude Code chat is continued after its profile's level changed from Ask to Full access
- **THEN** the chat shows a line with Full access for this run

### Requirement: A running chat keeps the settings it started with

Editing a profile or the all-agents level SHALL NOT change a running session or its chat line. The next start or Continue SHALL use the settings at that moment.

#### Scenario: Level changed while a chat runs

- **WHEN** a Claude Code chat runs at Full access and the user sets the all-agents level to Ask
- **THEN** that chat still runs at Full access, its line is unchanged, and a new Claude Code chat starts at Ask

#### Scenario: Profile removed while a chat runs

- **WHEN** the user removes the profile a running chat started with
- **THEN** the chat keeps running with its settings and its line is unchanged
