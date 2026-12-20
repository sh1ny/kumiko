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
For a peer that negotiated `agent-transcript-v1`, the host SHALL map ACP kinds `read`, `edit`, `delete`, `move`, `search`, `execute` and `fetch` to categories read, edit, edit, edit, search, run and fetch, and statuses `pending`, `in_progress`, `completed` and `failed` to states running, running, succeeded and failed. The subject SHALL be the first location's path. Input SHALL come from the call's raw input when the adapter sends one, converted as *Tool input becomes named entries* defines.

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
For a peer that negotiated `agent-transcript-v1`, the host SHALL map Codex `commandExecution` to run (subject the command), `fileChange` to write when every change adds a file and to edit otherwise (subject the first path), `mcpToolCall` to mcp (verb `server.tool`) and `dynamicToolCall` to other (verb its tool name), with input from the item's `arguments` when present, a command's input from its `command` and `cwd`, and output from its `inputText` content items as bounded text. Other Codex item types SHALL not become tool lines.

#### Scenario: Command started
- **WHEN** Codex sends `item/started` for a command execution and sends no output or completion yet
- **THEN** the chat shows a running Run line for that command until `item/completed` arrives

#### Scenario: Command too wide for the pane
- **WHEN** Codex starts a command in working folder `/repo` whose text is wider than the header but fits within 1 KiB of encoded JSON string contents and contains no run secret
- **THEN** the event's input holds `command` with the whole command and `cwd` `/repo`, and the folded header cuts the command off while the open item's header shows all of it

#### Scenario: Mixed file change
- **WHEN** a Codex `fileChange` adds `lib/new.dart` and updates `lib/old.dart`
- **THEN** the event carries category edit and subject `lib/new.dart`, and its content keeps both diffs

#### Scenario: Dynamic tool call completes
- **WHEN** both peers negotiated `agent-transcript-v1` and Codex starts a `dynamicToolCall` `lookup` and later completes it with one `inputText` content item
- **THEN** one card shows verb `lookup`, first running, then succeeded with that text as its output

#### Scenario: Dynamic tool call fails
- **WHEN** a negotiated Codex `dynamicToolCall` completes with status `failed`, `success` false and one `inputText` item holding an error
- **THEN** the card shows failed with the error text as its output

#### Scenario: Dynamic tool call in history
- **WHEN** the desktop loads Codex history with a `dynamicToolCall` first seen `completed` with an `inputImage` item only
- **THEN** the card shows succeeded with no output and a note that image output is not shown, and was never shown running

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

### Requirement: Tool input becomes named entries
The host SHALL convert native input with bounded work: an object becomes one entry per top-level key in native order, any other value one entry named `input`. Strings are sent as text, other values as a bounded prefix of their JSON text. At most 256 top-level entries SHALL be inspected, no dropped value built, and the rest marked clipped. Entries that existed but were all dropped give an empty `input` with `inputClipped`. A subject SHALL come from the native argument, not the bounded input.

#### Scenario: Non-object input
- **WHEN** a Claude tool's raw input is the list `["a", "b"]`
- **THEN** the input has one entry named `input` whose value is `["a","b"]`

#### Scenario: Subject past the input bound
- **WHEN** an OMP `read` has nine 1 KiB arguments before its `path` argument
- **THEN** the subject is that path, and the input is cut with `inputClipped` set

#### Scenario: Many rejected names before a valid one
- **WHEN** an OMP `read` has 300 arguments with names over 64 bytes, then `path`
- **THEN** the conversion inspects 256 entries, the input is empty with `inputClipped` set, and the subject is still that path

#### Scenario: Every entry dropped
- **WHEN** every input entry has a name longer than 64 bytes
- **THEN** the event carries an empty input with `inputClipped` set, and the open item shows that input was clipped

### Requirement: The event names the input entry its subject came from
When the subject came from a named native argument, the host SHALL name that argument in `subjectInput`, on the same event as the `input` it refers to: the OMP table's argument, and `command` for a Codex command. Claude Code subjects come from locations or the title, not from a named argument, so Claude events and every other event SHALL carry no `subjectInput`.

#### Scenario: Subject entry named
- **WHEN** an OMP `write` has arguments `path` `a.txt` and `content` `a.txt`
- **THEN** the event carries subject `a.txt` and `subjectInput` `path`

#### Scenario: Claude input equal to the subject
- **WHEN** a Claude edit has location `lib/a.dart` and raw input `file_path` `lib/a.dart` and `old_string` `lib/a.dart`
- **THEN** the event carries no `subjectInput`, and the open item shows both entries

#### Scenario: Input replaced without a subject entry
- **WHEN** a call's first event carries `subjectInput` `path` and a later update carries `input` without `subjectInput`
- **THEN** the desktop drops the earlier `subjectInput` with the earlier input and leaves out no entry

### Requirement: A tool's first event may be terminal
The host SHALL map a first event's reported status like any other, so a call first seen completed, failed, declined or incomplete, as in history, shows that state with no running step. A first admitted event with an unknown status, or without a status where the runtime allows none, SHALL carry no state and show a neutral mark; a completion envelope SHALL never mean success by itself. Native events the adapter rejects today, such as a Codex command without a status, SHALL stay rejected.

#### Scenario: Historical completion
- **WHEN** the desktop loads Codex history with a command item whose status is `completed` and exit code 0
- **THEN** the item shows a success mark and was never shown running

#### Scenario: Unknown first status
- **WHEN** a new Claude tool call's first event has status `queued`
- **THEN** the item shows a neutral mark

#### Scenario: First seen declined
- **WHEN** Codex history holds a command item with status `declined`
- **THEN** the item shows a declined mark and was never shown running

#### Scenario: Claude update without status
- **WHEN** a Claude tool call is first seen through an update that carries no status
- **THEN** the item shows a neutral mark until a status arrives

#### Scenario: Malformed Codex item
- **WHEN** Codex sends a `commandExecution` item without a status
- **THEN** the host rejects it as it does today, and the new mapping adds no tool line for it

### Requirement: Sparse tool updates keep earlier normalized fields
The host SHALL send a category, verb or subject on an update only when that update states its source, and SHALL apply defaults such as category other only to a call's first event. The desktop SHALL keep a field's earlier value when an update omits it or sends it malformed. An update with `input` SHALL replace `input`, `inputClipped` and `subjectInput` together (absent means not clipped and no subject entry). An update with content SHALL replace `linesAdded`, `linesRemoved` and `diffFormat` together, clearing those it omits.

#### Scenario: Status-only update
- **WHEN** a Claude Read starts with kind `read` and a later update carries only status `completed`
- **THEN** the item still shows Read with its subject, now with a success mark

#### Scenario: Diff replaced by text
- **WHEN** a call's update with a diff carried 8 added and 2 removed, and a later update replaces the content with text and no diff fields
- **THEN** the item shows the text and no added or removed counts, while a status-only update in between kept the counts

#### Scenario: Input replaced
- **WHEN** a call's first event carries clipped input and a later update carries complete input
- **THEN** the item shows the complete input and no *clipped* mark
