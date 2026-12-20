# Spec Delta

## MODIFIED Requirements

### Requirement: An agent that cannot do a level uses the nearest stricter one

From strictest to loosest: Ask, Accept edits, Approve for me, Full access. Agents SHALL use native modes: Claude Code `default`, `acceptEdits`, `auto`, `bypassPermissions`; OMP `always-ask`, `write`, none, `yolo`. An unsupported level SHALL use the nearest supported stricter level, never a looser one. The list SHALL show the level used. Negotiated Codex SHALL follow the mapping and explicit refusals in `codex-sessions` without retrying with other settings.

#### Scenario: OMP asked to approve for the user

- **WHEN** an OMP profile's effective level is Approve for me
- **THEN** OMP runs with `--approval-mode=write`, and the list reports the profile's level as Accept edits, used in place of Approve for me

#### Scenario: Claude Code at Full access

- **WHEN** a Claude Code profile's effective level is Full access
- **THEN** the session's mode is set to `bypassPermissions`

#### Scenario: Codex levels not applied by Kumiko

- **WHEN** Codex settings are not negotiated and a Codex profile is listed while the all-agents level is Ask
- **THEN** the list reports the Codex profile's settings as not applied, decided by Codex's own config, with no effective level, and no Codex start sends them

#### Scenario: Negotiated Codex rejects the effective level

- **WHEN** an admitted Codex server refuses the reviewer for Approve for me
- **THEN** the run is refused with the effective level and provider reason, without attempting a different level

### Requirement: Arguments never set what Kumiko manages

For each kind the host SHALL hold a list of arguments that set model, effort or permissions. The check SHALL run on the complete launch arguments, a built-in's detected base included. A save holding one SHALL be refused, the list SHALL flag such a stored profile, and Start and Continue with it SHALL be refused before any process starts. Stored profiles SHALL NOT be rewritten. The Codex check SHALL apply only when Codex session settings are negotiated, and SHALL NOT match hook overrides.

#### Scenario: Save refused

- **WHEN** the desktop saves an OMP profile with arguments `--mode rpc --thinking=high`
- **THEN** the save is refused naming `--thinking` and the Reasoning effort field, and the stored profiles are unchanged

#### Scenario: Stored profile flagged and refused at start

- **WHEN** `omp-fast` was stored before this version with `--approval-mode yolo`, and the user starts it
- **THEN** the list flags `omp-fast` with `--approval-mode` and the Permissions field, the start fails naming both, no process starts, and `omp-fast` is stored unchanged

#### Scenario: Continue refused

- **WHEN** a saved OMP chat's profile holds `--model opus` and the user chooses Continue
- **THEN** Continue fails naming `--model` and the Model field before any process starts, and the saved record is unchanged

#### Scenario: Codex managed overrides are gated

- **WHEN** a Codex profile holds a model, effort or permissions argument and a hook override, and Settings, listing, Start or Continue handles it
- **THEN** with negotiation, only the managed argument is flagged and the host refuses save or launch without rewriting anything; without negotiation, the new rule neither flags nor refuses it

### Requirement: A managed argument is matched with the value it takes

For non-Codex agents, match `flag` or `flag=value`. Only a bare value-taking flag consumes the next token if present and not prefixed by `-`. OMP values: `--approval-mode`, `--model`, `--provider`, `--thinking`, `--preset`; no values: `--auto-approve`, `--plan-yolo`. Negotiated Codex adds supported attached short values. `-c` and `--config` (separate, attached short or equals) SHALL match only managed TOML keys, not hooks. Matches SHALL span only flag and value. Unnegotiated Codex is unchanged.

#### Scenario: Flag without a value

- **WHEN** the desktop saves an OMP profile whose last argument is `--approval-mode`, or that holds `--auto-approve`
- **THEN** the save is refused naming that flag and the Permissions field

#### Scenario: Inline value before a positional argument

- **WHEN** a stored OMP profile's arguments are `--thinking=high notes.md`
- **THEN** the match for `--thinking` spans only `--thinking=high`, and `notes.md` is never part of it

#### Scenario: Codex hook override is not managed

- **WHEN** negotiated Codex arguments contain `-c features.hooks=false`
- **THEN** there is no managed-argument match for the hook override

#### Scenario: Codex model override is managed

- **WHEN** negotiated Codex arguments contain `-c model=x`, `--config=model=x`, `-cmodel=x` or `-mx`
- **THEN** each spelling is marked as a Model match without consuming an unrelated token
