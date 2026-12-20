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

Editing a profile or the all-agents level SHALL NOT send updated settings to a running session or change its chat line. The next start or Continue SHALL capture and apply the settings at that moment.

#### Scenario: Level changed while a chat runs

- **WHEN** a Claude Code chat runs at Full access and the user sets the all-agents level to Ask
- **THEN** that chat still runs at Full access, its line is unchanged, and a new Claude Code chat starts at Ask

#### Scenario: Profile removed while a chat runs

- **WHEN** the user removes the profile a running chat started with
- **THEN** the chat keeps running with its settings and its line is unchanged

### Requirement: A chat accepts prompts only after showing its settings

A chat SHALL accept a prompt only after both host readiness and the desktop processing that run's settings event (C16). This applies to every runtime, new start, Continue and **Start anyway**. Until then the composer SHALL be disabled and say it is waiting for the session's settings. If the event channel fails before the settings arrive, the chat SHALL never accept a prompt for that run and SHALL show the stream failure with Close.

#### Scenario: Ready arrives before the settings

- **WHEN** the desktop receives the ready state for a new Claude Code session before that run's settings event
- **THEN** the composer stays disabled until the settings line is shown, then accepts a prompt

#### Scenario: Continue replay fills the channel

- **WHEN** Continue's replay uses all the event channel's credit and the ready state arrives first
- **THEN** the composer stays disabled until the replay and the settings line have been shown

#### Scenario: OMP and Codex sessions

- **WHEN** a new OMP or Codex session is ready on the host before the desktop attaches
- **THEN** the chat accepts a prompt only after showing that run's settings line

#### Scenario: Start anyway warning comes late

- **WHEN** a Claude Code session started with **Start anyway** is ready and its settings event is delayed
- **THEN** the composer stays disabled until the not-applied warning is shown

#### Scenario: Event channel fails first

- **WHEN** the run's event channel ends before its settings event arrives and before all the run's events were delivered
- **THEN** the chat never accepts a prompt for that run, shows the stream failure, and offers Close

#### Scenario: Settings failure is not a stream failure

- **WHEN** a Claude Code run fails while applying its settings and its event channel has not ended early
- **THEN** the chat shows the settings failure naming the field, not a stream failure, whether the exit or the run's last event arrives first, and also when the run had no events
