# Spec Delta

## ADDED Requirements

### Requirement: OMP tool names map to shared terms by a fixed table
For a peer that negotiated `agent-transcript-v1`, the host SHALL derive a category and subject only for native tool names in its verified table, and the subject only from the one argument the table names for that tool when that argument is a non-empty string without an elision marker. Any other tool SHALL have category other and its native name as verb. Statuses `in_progress`, `completed`, `failed` and `incomplete` SHALL map to running, succeeded, failed and incomplete.

#### Scenario: Recognized native tool
- **WHEN** OMP starts tool `read` with argument `path` set to `skills/unslop/SKILL.md`
- **THEN** the card has category read, subject `skills/unslop/SKILL.md` and state running, its title is `read`, its input is the name `path` with that value, and its output holds no "Input:" text

#### Scenario: Recognized tool without its argument
- **WHEN** OMP starts tool `bash` with no `command` argument and a `cwd` argument
- **THEN** the card has category run and no subject, and `cwd` is not used as the subject

#### Scenario: Argument of the wrong shape
- **WHEN** OMP starts tool `read` with `path` set to a list, or to a string with an elision marker
- **THEN** the card has category read and no subject, and the input shows the value as clamped text

#### Scenario: Unrecognized tool with a path
- **WHEN** OMP starts tool `lsp_hover` with argument `path` set to `lib/a.dart`
- **THEN** the card has category other, verb `lsp_hover` and no subject

#### Scenario: No terminal frame
- **WHEN** an OMP tool starts and the run ends without its terminal frame
- **THEN** the card shows incomplete, never succeeded or failed

### Requirement: An OMP card keeps its native name and input loss visible
An open OMP card SHALL show the native tool name whenever the shown verb differs from it. Input SHALL be built with the existing bounded conversion, without first building the whole argument text, and SHALL set `inputClipped` when a native elision marker, too-deep nesting, a serialization failure or a byte bound cut any value.

#### Scenario: Shared verb differs
- **WHEN** the user opens the card of an OMP `bash` call shown as Run
- **THEN** the open card shows the native name `bash`

#### Scenario: Native elision
- **WHEN** an OMP argument value of 200 bytes contains OMP's elision marker
- **THEN** the input shows that value and a *clipped* mark

#### Scenario: Deeply nested argument
- **WHEN** an OMP argument nests deeper than the conversion allows
- **THEN** the card is shown with a *clipped* input mark and the session keeps running

### Requirement: A normal OMP turn end is reported as end of turn
The host SHALL report an OMP root prompt result `completed`, and a prompt OMP handled without invoking the agent, with stop reason `end_turn` in both the turn event and the turn-ended notice, for every desktop, as it does for Codex. Other OMP outcomes and subagent results SHALL keep their current stop reasons and error messages.

#### Scenario: Normal reply
- **WHEN** an OMP turn ends with prompt result `completed`
- **THEN** the turn event has stop reason `end_turn` and the chat shows no turn-end line

#### Scenario: Prompt handled without the agent
- **WHEN** OMP admits a prompt with `agentInvoked` false
- **THEN** the turn event has stop reason `end_turn`

#### Scenario: Older desktop
- **WHEN** a desktop without `agent-transcript-v1` runs an OMP turn that ends `completed`
- **THEN** it receives stop reason `end_turn` and shows no turn-end line

#### Scenario: Newer desktop, older host
- **WHEN** a desktop with `agent-transcript-v1` talks to a host that still reports OMP's normal end as `completed`
- **THEN** the chat shows the ordinary end line naming `completed`, with no runtime-specific case

#### Scenario: Subagent completes
- **WHEN** an OMP subagent ends `completed` while the user is stopping the root turn
- **THEN** Stop settles as it does today

#### Scenario: Provider error
- **WHEN** OMP's prompt result reports status error with message "401 invalid api key"
- **THEN** the turn event keeps stop reason `error` and the chat shows the error as it does today
