# Spec Delta

## MODIFIED Requirements

### Requirement: A chat shows the settings it started with

When ready, a chat SHALL show one settings line per run, from that run's settings event. It SHALL identify Permissions, model and effort as confirmed, passed on the command line or agent-owned. For negotiated Codex it SHALL show verified Permissions, the reported model and effort labelled requested or Codex default, omitting effort if neither is known. When Kumiko's settings were not applied, it SHALL say so and give the reason instead of showing values.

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

#### Scenario: Negotiated Codex chat

- **WHEN** a negotiated Codex run becomes ready with verified settings
- **THEN** its line reports the verified level and reported model, says network is off for workspace-write, and labels effort as requested or Codex default rather than as passed on the command line

#### Scenario: Continue shows the settings of this run

- **WHEN** a saved Claude Code chat is continued after its profile's level changed from Ask to Full access
- **THEN** the chat shows a line with Full access for this run
