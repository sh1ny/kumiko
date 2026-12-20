# Spec Delta

## MODIFIED Requirements

### Requirement: An agent that cannot do a level uses the nearest stricter one

The levels from strictest to loosest SHALL be Ask, Accept edits, Approve for me, Full access. An agent SHALL run each level it supports as its native mode: Claude Code `default`, `acceptEdits`, `auto`, `bypassPermissions`; OMP `always-ask`, `write`, none, `yolo`. A level an agent lacks SHALL run as the nearest stricter level it supports, never a looser one, and the list SHALL report the level actually used. Negotiated Codex follows the mapping and explicit provider refusal rules in `codex-sessions` rather than retrying with other settings.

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

For non-Codex agents a token SHALL match when it equals the flag or starts with `flag=`. Only a bare flag that takes a value SHALL also take the next token when it exists and does not start with `-`. For OMP, `--approval-mode`, `--model`, `--provider`, `--thinking` and `--preset` take values; `--auto-approve` and `--plan-yolo` do not. Negotiated Codex also matches supported attached short values. For `-c` and `--config`, in separate, attached short or equals forms, only overrides of managed TOML keys match. A match SHALL span only its flag and value. Hooks and other non-managed keys SHALL NOT match. Unnegotiated Codex does not change.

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
