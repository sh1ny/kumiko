# Spec Delta

## MODIFIED Requirements

### Requirement: Continue restores native history without executing it

Reopen SHALL start no Codex process. Explicit Continue SHALL validate the original target, runtime kind and native thread, resume only that thread and restore available history through the bounded event channel. It SHALL NOT replay prompts as new work, alter saved identity or silently create a replacement thread. Source: direction D7, D29-D30.

#### Scenario: Continue a saved thread

- **WHEN** the user continues a compatible saved Codex conversation

- **THEN** its available native history appears once, the session becomes Idle and no model turn or tool is initiated by restoration

#### Scenario: Missing native history

- **WHEN** the saved thread no longer exists in Codex history

- **THEN** Continue reports resume unavailable, retains the saved record and offers an explicit New session separately

#### Scenario: Empty native thread has no resumable history

- **WHEN** a saved thread created without a prompt has no native history on Continue

- **THEN** resume unavailable is shown and its saved record is retained

#### Scenario: Interactive capacity reached

- **WHEN** a new native interaction exceeds the pending request bound

- **THEN** it is refused or cancelled visibly without granting permission and accepted requests remain answerable

#### Scenario: Untracked child asks permission

- **WHEN** a child beyond the tracked identity bound sends an approval

- **THEN** it is refused visibly as untracked delegated work, never attributed to the root author or auto-approved

#### Scenario: Saved profile id now belongs to another kind

- **WHEN** a saved Codex chat used `work`, `work` was removed, an OMP profile now has the id `work`, and the Codex default `codex-main` is available, and the user chooses Continue

- **THEN** `work` is treated as missing, Continue resumes the same native thread with `codex-main`, and the OMP profile is never used

#### Scenario: Saved Codex profile removed, Codex default available

- **WHEN** the saved Codex profile is removed, the Codex default `codex-work` is available, and the Claude Code default is available too

- **THEN** Continue resumes that native thread with `codex-work` and never launches Claude

#### Scenario: Another runtime profile is the default

- **WHEN** the saved Codex profile is removed and the Codex default is missing or unset

- **THEN** Continue requires an explicit Codex profile selection and never launches Claude for that native thread
