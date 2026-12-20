# Spec Delta

## ADDED Requirements

### Requirement: Normalized transcript fields require a compatible peer
The host SHALL add normalized tool fields to agent events, and send tool events for the newly mapped Codex `dynamicToolCall` items, only when both peers negotiated capability `agent-transcript-v1` in `hello`. The fields SHALL be optional and additive on the existing tool events and channel, on live, history-load and OMP child-history routes alike. The desktop SHALL render a tool event that carries any subset of the fields. Without the capability each side SHALL send and expect the tool events it did before. The protocol version SHALL not change.

#### Scenario: Both peers support the capability
- **WHEN** the desktop and host both offer `agent-transcript-v1` and an OMP tool starts
- **THEN** the tool event carries category, subject, input and state, and its content has no "Input:" text block

#### Scenario: Older desktop
- **WHEN** the desktop does not offer `agent-transcript-v1`
- **THEN** the host sends tool events without the new fields, OMP input stays a text block, and no `dynamicToolCall` item becomes a tool event

#### Scenario: Older host
- **WHEN** the host does not offer `agent-transcript-v1`
- **THEN** the desktop renders the events it receives with the fallback tool line and shows no error

#### Scenario: History replay
- **WHEN** both peers negotiated the capability and the desktop loads a Codex session's history
- **THEN** the replayed tool events carry the same normalized fields as live events would

### Requirement: Normalized fields have fixed names and values
Tool events SHALL carry, when known, `category` (read, edit, write, run, search, fetch, agent, mcp, other), `verb`, `subject`, `state` (running, succeeded, failed, declined, incomplete), `exitCode`, `linesAdded` and `linesRemoved` (integers), `diffFormat` (unified, texts), `input` (a list of `{name, value}` strings), `inputClipped` (boolean) and `subjectInput` (the name of the input entry the subject came from, one of the fixed argument names of the host's mapping tables, sent only with `input`). The existing `status` SHALL keep its native meaning.

#### Scenario: Native status kept
- **WHEN** an OMP tool completes
- **THEN** its event carries `status` `completed` as before and `state` succeeded

#### Scenario: Field not known
- **WHEN** a Codex command completes without an exit code
- **THEN** the event carries no `exitCode` key

### Requirement: Receivers ignore malformed normalized fields
A receiver SHALL ignore a normalized field with a wrong type or an unknown value and keep the rest of the event.

#### Scenario: Unknown enum value
- **WHEN** the desktop receives a tool event with `state` `paused`
- **THEN** it treats the state as absent and shows the rest of the event

#### Scenario: Wrong field type
- **WHEN** the desktop receives a tool event whose `input` is a string
- **THEN** it ignores `input`, shows the event's other fields, and the transcript keeps accepting events

#### Scenario: Raw native data
- **WHEN** a native argument value is an object or a list
- **THEN** the host sends a bounded display prefix of its JSON text as the value, marked clipped when cut and not promised to be complete JSON, never a nested value or a whole native frame

### Requirement: Normalized fields have fixed byte bounds
The host SHALL clamp `verb` to 128 bytes and `subject` to 1 KiB at a UTF-8 boundary. Input names SHALL be at most 64 bytes, values at most 1 KiB, and the encoded input list at most 4 KiB, measured on the encoded JSON with escapes. Input SHALL be cut in this order: clamp long values, drop entries with long names, then drop entries from the end; any cut sets `inputClipped`.

#### Scenario: One value larger than the input bound
- **WHEN** a single input value is 10 KiB of multibyte text
- **THEN** it is clamped to 1 KiB at a UTF-8 boundary, `inputClipped` is set, and the encoded input list is within 4 KiB

#### Scenario: Name too long
- **WHEN** an input entry's name is 200 bytes
- **THEN** that entry is dropped, `inputClipped` is set, and the other entries are kept

#### Scenario: Escaped characters
- **WHEN** an input value has quotes, backslashes and control characters
- **THEN** the 4 KiB bound is measured on the encoded JSON, including escapes, and the event decodes to the same text the host clamped

### Requirement: A tool event's fixed part has a bound
Under `agent-transcript-v1`, the host SHALL bound each non-content field of a tool event after redaction, a string by its encoded contents without quotes and a list or the whole part by its full JSON: identity, each thread attribution and title 4 KiB, `status` and `toolKind` 64 B, each path 4 KiB and all locations 32 KiB, plus the normalized fields' bounds. Locations past the bound SHALL be dropped from the end with `locationsTruncated` set. The non-content part SHALL be at most 64 KiB encoded.

#### Scenario: Output already at the event bound
- **WHEN** a tool event's content alone fills the 256 KiB event bound and the host adds 4 KiB of input
- **THEN** the event keeps its identity and every normalized field, its content is cut by the existing truncation with its loss markers, and the event is within 256 KiB

#### Scenario: Escaped title
- **WHEN** the Claude adapter reports a 20 KiB tool title made of characters that each encode as a six-byte JSON escape
- **THEN** the title is clamped to 4 KiB of encoded JSON at a character boundary and the event is sent

#### Scenario: Oversized unknown status
- **WHEN** the Claude adapter reports a tool call whose `status` is a 70 KiB string
- **THEN** the event's `status` is clamped to 64 B, it carries no `state`, and it is sent

#### Scenario: Many long locations
- **WHEN** a Claude tool reports 64 locations with 4 KiB paths
- **THEN** the event keeps the locations that fit in 32 KiB encoded, sets `locationsTruncated`, and is sent with its content

#### Scenario: Every fixed field at its bound
- **WHEN** a tool event has every fixed field and every normalized field at its bound, with escapes
- **THEN** its encoded non-content part is at most 64 KiB and the whole event at most 256 KiB

### Requirement: Runtime identities are bounded as native ids
The host SHALL not redact a runtime-supplied identity or thread attribution as text. Its 4 KiB bound SHALL apply to the native id, before the host maps the id for the desktop. Host-generated ids SHALL be bounded as they are sent.

#### Scenario: A secret-bearing identity under its bound
- **WHEN** a tool call's native identity holds a run secret and is within 4 KiB
- **THEN** the tool event is sent, and its identity reaches the desktop as a stand-in

### Requirement: A tool call with an oversized identity is omitted visibly
The host SHALL never cut a tool call's identity. A tool call whose emitted identity, after the adapter composes it from valid native values, exceeds 4 KiB encoded SHALL not be sent as a tool event. The host SHALL send at most one notice that tool activity was omitted per host turn, and per history load, keeping only a flag and no identities. A native identity that is itself invalid SHALL be handled as the adapter does today.

#### Scenario: Identity too long
- **WHEN** a Codex tool call's identity, composed from its native values, is 5 KiB
- **THEN** no tool event is sent for it, one notice says tool activity was omitted, and later tool events are shown

#### Scenario: Omitted call keeps updating
- **WHEN** a Codex command with an oversized composed identity starts, streams three output updates and completes, in the same turn as a second oversized call
- **THEN** that turn shows one omission notice, and a valid tool in the same turn is shown

### Requirement: New presentation strings are redacted like the old ones
Every route that redacts run secrets from a tool event's title and content today SHALL redact each mapped presentation string, meaning input names, input values including object keys inside serialized values, `subject` and `verb`, after the mapping builds it and before its byte bound is applied, on live, child and history routes. Redaction of native JSON before mapping SHALL not count, since it keeps object keys. Host-generated identities SHALL not be redacted.

#### Scenario: Secret in OMP input
- **WHEN** an OMP tool's `command` argument contains a run secret known to the host, and its input carries an entry whose name contains it
- **THEN** the encoded root, child and history events contain no raw secret and no protected fragment of it in `subject`, `input` names or `input` values

#### Scenario: Secret in a Claude input key
- **WHEN** a Claude tool's raw input has a top-level key equal to a known run secret, and another argument holds an object whose nested key is that secret
- **THEN** the encoded live and history events contain the secret in no input name and no input value

#### Scenario: Clipped secret
- **WHEN** an input value is clipped at 1 KiB in the middle of a run secret
- **THEN** the event carries no protected boundary fragment of that secret, as the existing clipped-secret handling defines

### Requirement: Runtime ids that hold a run secret reach the desktop as stand-ins
A runtime-supplied id that holds a run secret, or that starts with `redacted-`, SHALL reach the desktop only as its stand-in, in every agent message the host sends: `redacted-` and the first 32 hex digits of the SHA-256 of the whole native id. Every other id SHALL be sent as it is.

#### Scenario: Secret in a runtime id
- **WHEN** a Codex run's native item ids hold a run secret known to the host, and the desktop answers that run's question
- **THEN** no agent notification, result or transcript record the desktop receives contains the secret, the tool events carry stand-ins, and the runtime receives its answer under its own native ids

#### Scenario: A native id that looks like a stand-in
- **WHEN** a runtime names an item with another item's stand-in, or with any id starting with `redacted-`
- **THEN** the desktop receives a different stand-in for it, never the native id, and the two items stay apart

### Requirement: Stand-ins hold for the whole run
A desktop request that names a stand-in the host sent in a notification or result of a run SHALL reach the runtime with the native id while the run lasts. A run's own secret SHALL be mapped for the run's whole life, after its grant is revoked too. A mapped event SHALL stay within the event bounds.

#### Scenario: Records drain after native exit
- **WHEN** a Codex run's native process exits while a record whose id holds the run's own secret waits for desktop credit, and no revoked secret is kept
- **THEN** the record reaches the desktop with a stand-in and the secret reaches no desktop message

#### Scenario: A pending answer after many stand-ins
- **WHEN** a run sends a stand-in in a question's turn id, then 5000 other stand-ins, and the desktop then answers the question
- **THEN** the answer reaches the runtime with the native turn id

#### Scenario: A short native id at the event bound
- **WHEN** a tool event at the 256 KiB bound has the native id `redacted-x`
- **THEN** the event reaches the desktop with a stand-in, within 256 KiB, its content cut with its loss markers if needed
