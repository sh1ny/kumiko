# Spec Delta

## MODIFIED Requirements

### Requirement: Replies and tool activity stream into the chat
A session's chat SHALL show the user's prompts, the streamed reply, thinking marked as such and its plan. Each tool call SHALL show as one tool-call line with a normalized state, a verb, a subject and folded output, as *agent-transcript-display* defines, built from what the runtime reported without inventing a location or diff. Updates SHALL change the corresponding item. Oversized content SHALL be marked truncated. Unknown update kinds SHALL be ignored.

#### Scenario: Streamed reply
- **WHEN** the user sends "explain main.dart" and the adapter streams the reply in 40 chunks
- **THEN** the reply grows in the chat as chunks arrive, in order, and the final text equals the concatenated chunks

#### Scenario: Tool call progresses
- **WHEN** the agent reports a tool call `Edit lib/a.dart` as pending, then in progress, then completed with a diff
- **THEN** one item shows verb Edit and subject `lib/a.dart`, its status mark changes from running to success, and its folded preview shows the diff of `lib/a.dart`

#### Scenario: Oversized tool output
- **WHEN** a tool call's text content is larger than the display bound
- **THEN** the item shows the content up to the bound with a *truncated* mark when open, and later updates and messages still arrive

#### Scenario: Unknown update kind
- **WHEN** the adapter sends a session update of a kind the session model does not define
- **THEN** it is not shown, the session keeps running, and later known updates are shown

## ADDED Requirements

### Requirement: The host maps Claude tool calls to shared terms
For a peer that negotiated `agent-transcript-v1`, the host SHALL map ACP kinds `read`, `edit`, `delete`, `move`, `search`, `execute` and `fetch` to categories read, edit, edit, edit, search, run and fetch, and statuses `pending`, `in_progress`, `completed` and `failed` to states running, running, succeeded and failed. The subject SHALL be the first location's path. Input SHALL come from the call's raw input when the adapter sends one.

#### Scenario: Edit with one location
- **WHEN** the Claude adapter reports a new tool call of kind `edit` with location `lib/a.dart` and status `pending`
- **THEN** the event carries category edit, subject `lib/a.dart` and state running

#### Scenario: Several locations
- **WHEN** a Claude `read` reports locations `lib/a.dart`, `lib/b.dart` and `lib/c.dart`
- **THEN** the subject is `lib/a.dart` and the event's locations keep all three, so the line can show two more files

#### Scenario: New call without kind or input
- **WHEN** a new Claude tool call has no `kind`, no locations and no raw input
- **THEN** the event carries category other, the title as verb, no subject and no input

### Requirement: The host maps Codex items to shared terms
For a peer that negotiated `agent-transcript-v1`, the host SHALL map Codex `commandExecution` to run (subject the command), `fileChange` to write when every change adds a file and to edit otherwise (subject the first path), `mcpToolCall` to mcp (verb `server.tool`) and `dynamicToolCall` to other (verb its tool name). Other Codex item types SHALL not become tool lines.

#### Scenario: Command started
- **WHEN** Codex sends `item/started` for a command execution and sends no output or completion yet
- **THEN** the chat shows a running Run line for that command until `item/completed` arrives

#### Scenario: Mixed file change
- **WHEN** a Codex `fileChange` adds `lib/new.dart` and updates `lib/old.dart`
- **THEN** the event carries category edit and subject `lib/new.dart`, and its content keeps both diffs

#### Scenario: Item that is not a call
- **WHEN** Codex sends `item/started` for a `webSearch`, `sleep` or unknown item type
- **THEN** no tool line appears for it

### Requirement: Codex statuses map to shared states
For a peer that negotiated `agent-transcript-v1`, the host SHALL map Codex statuses `inProgress`, `completed`, `failed` and `declined` to running, succeeded, failed and declined, carry a command's `exitCode` when reported, and mark a command with a non-zero exit code failed.

#### Scenario: Failing command
- **WHEN** Codex completes a `commandExecution` for `dart test` with status `completed` and exit code 1
- **THEN** the event carries category run, subject `dart test`, state failed and exit code 1

#### Scenario: Unknown native status
- **WHEN** a Codex item that showed running reports a status the host does not map
- **THEN** the event carries no state and the item keeps its running mark

### Requirement: Sparse tool updates keep earlier normalized fields
The host SHALL send a category, verb or subject on an update only when that update states its source, and SHALL apply defaults such as category other only to a call's first event. The desktop SHALL keep a field's earlier value when an update omits it or sends it malformed. An update that carries `input` SHALL replace both `input` and `inputClipped`, an absent `inputClipped` meaning not clipped.

#### Scenario: Status-only update
- **WHEN** a Claude Read starts with kind `read` and a later update carries only status `completed`
- **THEN** the item still shows Read with its subject, now with a success mark

#### Scenario: Input replaced
- **WHEN** a call's first event carries clipped input and a later update carries complete input
- **THEN** the item shows the complete input and no *clipped* mark
