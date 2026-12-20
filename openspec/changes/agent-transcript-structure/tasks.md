# Tasks

## Test map

Paths are under `packages/`. New files are marked *(new)*.

| Requirement | Scenario | Test file | Test name | State |
|---|---|---|---|---|
| agent-sessions → Replies and tool activity stream into the chat | Streamed reply | host/test/it/agent_test.dart | scripted text retains its order up to the canonical turn boundary | green |
| agent-sessions → Replies and tool activity stream into the chat | Tool call progresses | desktop/test/agent_transcript_display_test.dart *(new)* | Edit call progresses from running to success with its diff preview | green |
| agent-sessions → Replies and tool activity stream into the chat | Oversized tool output | desktop/test/agent_transcript_display_test.dart *(new)* | truncated tool content shows a cut mark when open and later events arrive | green |
| agent-sessions → Replies and tool activity stream into the chat | Unknown update kind | host/test/it/agent_test.dart | unknown update is ignored and later tool plan and text events stay ordered | green |
| agent-sessions → The host maps Claude tool calls to shared terms | Edit with one location | host/test/agent/normalizer_test.dart | ACP edit with one location maps to edit, its path and running | green |
| agent-sessions → The host maps Claude tool calls to shared terms | Several locations | host/test/agent/normalizer_test.dart | ACP read with three locations takes the first as subject and keeps all | green |
| agent-sessions → The host maps Claude tool calls to shared terms | New call without kind or input | host/test/agent/normalizer_test.dart | ACP first event without kind maps to other with the title as verb | green |
| agent-sessions → The host maps Codex items to shared terms | Command started | host/test/agent/codex_driver_test.dart | command start shows a running run line before completion | green |
| agent-sessions → The host maps Codex items to shared terms | Mixed file change | host/test/agent/codex_driver_test.dart | file change adding and updating maps to edit with both diffs | green |
| agent-sessions → The host maps Codex items to shared terms | Dynamic tool call completes | host/test/agent/codex_driver_test.dart | negotiated dynamic tool call updates one card from running to succeeded with text | green |
| agent-sessions → The host maps Codex items to shared terms | Dynamic tool call fails | host/test/agent/codex_driver_test.dart | failed dynamic tool call shows its error text | green |
| agent-sessions → The host maps Codex items to shared terms | Dynamic tool call in history | host/test/agent/codex_driver_test.dart | historical dynamic tool call with an image item is succeeded with an image note | green |
| agent-sessions → The host maps Codex items to shared terms | Item that is not a call | host/test/agent/codex_driver_test.dart | webSearch sleep and unknown items add no tool line | green |
| agent-sessions → Codex statuses map to shared states | Failing command | host/test/agent/codex_driver_test.dart | completed command with exit code 1 maps to failed with its exit code | green |
| agent-sessions → Codex statuses map to shared states | Unknown native status | host/test/agent/codex_driver_test.dart | unknown status after running sends no state | green |
| agent-sessions → Tool input becomes named entries | Non-object input | host/test/agent/transcript_fields_test.dart *(new)* | a list input becomes one entry named input | green |
| agent-sessions → Tool input becomes named entries | Subject past the input bound | host/test/agent/transcript_fields_test.dart *(new)* | OMP subject is read from the late path argument | green |
| agent-sessions → Tool input becomes named entries | Many rejected names before a valid one | host/test/agent/transcript_fields_test.dart *(new)* | conversion inspects at most 256 entries and keeps the subject | green |
| agent-sessions → Tool input becomes named entries | Every entry dropped | host/test/agent/transcript_fields_test.dart *(new)* | all entries dropped gives an empty clipped input | green |
| agent-sessions → A tool's first event may be terminal | Historical completion | host/test/agent/codex_driver_test.dart | history command first seen completed maps to succeeded | green |
| agent-sessions → A tool's first event may be terminal | Unknown first status | host/test/agent/normalizer_test.dart | ACP first event with status queued carries no state | green |
| agent-sessions → A tool's first event may be terminal | First seen declined | host/test/agent/codex_driver_test.dart | history command first seen declined maps to declined | green |
| agent-sessions → A tool's first event may be terminal | Claude update without status | host/test/agent/normalizer_test.dart | ACP call first seen through a statusless update carries no state | green |
| agent-sessions → A tool's first event may be terminal | Malformed Codex item | host/test/agent/codex_driver_test.dart | command without status is still rejected under the capability | green |
| agent-sessions → Sparse tool updates keep earlier normalized fields | Status-only update | desktop/test/agent_test.dart | status-only update keeps category and subject | green |
| agent-sessions → Sparse tool updates keep earlier normalized fields | Diff replaced by text | desktop/test/agent_test.dart | content update clears diff counts that a status-only update kept | green |
| agent-sessions → Sparse tool updates keep earlier normalized fields | Input replaced | desktop/test/agent_test.dart | complete input replaces clipped input and its mark | green |
| agent-transcript-display → Every runtime's transcript uses one structure | Same turn from two runtimes | desktop/test/agent_transcript_display_test.dart *(new)* | Claude and OMP turns render the same item kinds in order | green |
| agent-transcript-display → Every runtime's transcript uses one structure | Event without normalized fields | desktop/test/agent_transcript_display_test.dart *(new)* | tool event without normalized fields renders the fallback line | green |
| agent-transcript-display → Every runtime's transcript uses one structure | Event with some normalized fields | desktop/test/agent_transcript_display_test.dart *(new)* | run without subject shows its title as subject | green |
| agent-transcript-display → A normal turn end is not shown | Normal end from each runtime | desktop/test/agent_transcript_display_test.dart *(new)* | end_turn from each runtime shows no end line | green |
| agent-transcript-display → A normal turn end is not shown | Stopped turn | desktop/test/agent_transcript_display_test.dart *(new)* | cancelled turn shows one stop line after its last item | green |
| agent-transcript-display → Tool calls show one line | Completed command | desktop/test/agent_transcript_display_test.dart *(new)* | completed run header shows mark, verb, subject, line count and exit 0 | green |
| agent-transcript-display → Tool calls show one line | Failed command | desktop/test/agent_transcript_display_test.dart *(new)* | failed run header shows exit 1 in the failure role | green |
| agent-transcript-display → Tool calls show one line | Declined call | desktop/test/agent_transcript_display_test.dart *(new)* | declined call shows Declined and no output | green |
| agent-transcript-display → Long output starts folded with a preview | Long read folded | desktop/test/agent_transcript_display_test.dart *(new)* | folded read shows only its header with 212 lines | green |
| agent-transcript-display → Long output starts folded with a preview | Long command folded | desktop/test/agent_transcript_display_test.dart *(new)* | folded run shows last 4 lines and 42 hidden | green |
| agent-transcript-display → Long output starts folded with a preview | Failed read | desktop/test/agent_transcript_display_test.dart *(new)* | failed read shows its error lines | green |
| agent-transcript-display → Long output starts folded with a preview | Running command | desktop/test/agent_transcript_display_test.dart *(new)* | running run preview follows its last received lines | green |
| agent-transcript-display → Long output starts folded with a preview | Output cut by the host | desktop/test/agent_transcript_display_test.dart *(new)* | cut output counts received lines and shows a cut mark | green |
| agent-transcript-display → Long output starts folded with a preview | Edit finishes with unchanged content | desktop/test/agent_test.dart | status-only success switches the edit preview from tail to diff head without a rescan | green |
| agent-transcript-display → Long output starts folded with a preview | Edit without a diff | desktop/test/agent_transcript_display_test.dart *(new)* | edit with text only shows its text lines and no counts | green |
| agent-transcript-display → Long output starts folded with a preview | Multi-file diff | desktop/test/agent_transcript_display_test.dart *(new)* | two-file diff shows summed counts and one more file | green |
| agent-transcript-display → Long output starts folded with a preview | Empty or ragged output | desktop/test/agent_test.dart | empty and CRLF output count lines once | green |
| agent-transcript-display → Diff counts come from the host | Newline-heavy output | desktop/test/agent_test.dart | 20000-line output keeps a count and at most 16 offsets | green |
| agent-transcript-display → Diff counts come from the host | Output past the content bound | desktop/test/agent_transcript_display_test.dart *(new)* | output past the bound counts received lines with a cut mark | green |
| agent-transcript-display → Diff counts come from the host | Diff cut by the host | host/test/agent/transcript_fields_test.dart *(new)* | cut diff keeps counts of the whole native diff | green |
| agent-transcript-display → Diff counts come from the host | New file with plus and minus lines | host/test/agent/transcript_fields_test.dart *(new)* | new file lines starting with plus or minus count as added texts | green |
| agent-transcript-display → Diff counts come from the host | One line replaced | host/test/agent/transcript_fields_test.dart *(new)* | one replaced line counts one added and one removed | green |
| agent-transcript-display → Items open and fold one at a time | Open one item | desktop/test/agent_transcript_display_test.dart *(new)* | clicking a header opens the item and keeps the header in place | green |
| agent-transcript-display → Items open and fold one at a time | Keyboard toggle | desktop/test/agent_transcript_display_test.dart *(new)* | Enter opens and Space folds a focused header | green |
| agent-transcript-display → Items open and fold one at a time | Fold the last tall item | desktop/test/agent_transcript_display_test.dart *(new)* | folding the last tall item keeps the view at the end | green |
| agent-transcript-display → Items open and fold one at a time | Item removed while open | desktop/test/agent_fold_state_test.dart *(new)* | eviction drops an open item's state only | green |
| agent-transcript-display → Ctrl+O opens or folds the whole chat | Open all | desktop/test/agent_transcript_display_test.dart *(new)* | Ctrl+O in the composer opens every item and inserts no text | green |
| agent-transcript-display → Ctrl+O opens or folds the whole chat | Offscreen folded item | desktop/test/agent_fold_state_test.dart *(new)* | toggle-all counts offscreen folded items | green |
| agent-transcript-display → Ctrl+O opens or folds the whole chat | New items follow the chat state | desktop/test/agent_fold_state_test.dart *(new)* | new items take the last toggle-all state | green |
| agent-transcript-display → Ctrl+O keeps the reading position | Following the latest output | desktop/test/agent_transcript_display_test.dart *(new)* | Ctrl+O at the tail stays at the new end | green |
| agent-transcript-display → Ctrl+O keeps the reading position | Reading earlier output | desktop/test/agent_transcript_display_test.dart *(new)* | Ctrl+O keeps the topmost visible item in place | green |
| agent-transcript-display → Ctrl+O keeps the reading position | Inside one tall item | desktop/test/agent_transcript_display_test.dart *(new)* | Ctrl+O inside one tall item keeps its header offset clamped | green |
| agent-transcript-display → Ctrl+O keeps the reading position | Pane moved | desktop/test/agent_transcript_display_test.dart *(new)* | moving the pane keeps opened items open | green |
| agent-transcript-display → Ctrl+O keeps the reading position | Child view separate | desktop/test/agent_transcript_display_test.dart *(new)* | Ctrl+O in the root chat leaves the child view unchanged | green |
| agent-transcript-display → Fold state lives only while the chat is open | Restart | desktop/test/agent_fold_state_test.dart *(new)* | saved layout holds no fold state and reloaded items start folded | green |
| agent-transcript-display → Fold state lives only while the chat is open | Load history | desktop/test/agent_fold_state_test.dart *(new)* | history load resets toggle-all to folded | green |
| agent-transcript-display → The transcript clips at its own top edge | Scrolled transcript in a small window | desktop/test/agent_transcript_display_test.dart *(new)* | at 1266x713 a half-scrolled row paints nothing above the transcript edge | green |
| agent-transcript-display → The transcript clips at its own top edge | Header changes height | desktop/test/agent_transcript_display_test.dart | while scrolled, the tools unavailable notice appearing and disappearing, and the details wrapping onto a second line, keep rows clipped at the rule and the reading position | green |
| agent-transcript-display → An open item shows only the input its line does not | Write with path and content | desktop/test/agent_transcript_display_test.dart | open OMP Write shows content as a block and no path row | green |
| agent-transcript-display → An open item shows only the input its line does not | Read with only its path | desktop/test/agent_transcript_display_test.dart | open Read with only its subject entry shows no input part | green |
| agent-transcript-display → An open item shows only the input its line does not | Run with a working folder equal to the command | desktop/test/agent_transcript_display_test.dart | cwd equal to the command stays; the named command row goes | green |
| agent-transcript-display → An open item shows only the input its line does not | Write that empties a file | desktop/test/agent_transcript_display_test.dart | an empty content row stays | green |
| agent-transcript-display → An open item shows only the input its line does not | Subject entry changed by redaction | desktop/test/agent_transcript_display_test.dart | a named entry that differs from the subject stays | green |
| agent-transcript-display → An open item shows only the input its line does not | No subject entry named | desktop/test/agent_transcript_display_test.dart | without subjectInput every entry stays | green |
| agent-transcript-display → An open item shows only the input its line does not | Two entries with the subject entry's name | desktop/test/agent_transcript_display_test.dart | two entries named path both stay | green |
| agent-transcript-display → An open item shows only the input its line does not | Select an open subject | desktop/test/agent_transcript_display_test.dart | dragging across an open multi-line subject selects text and leaves the item open | green |
| agent-transcript-display → An open item shows only the input its line does not | Long command | desktop/test/agent_transcript_display_test.dart | the open header shows a three-line command in full | green |
| agent-transcript-display → An open item shows only the input its line does not | Clipped input with nothing else left | desktop/test/agent_transcript_display_test.dart | only the clipped note shows | green |
| agent-transcript-display → The transcript reads as a column with distinct text roles | Wide window | desktop/test/agent_transcript_display_test.dart | a 2700 px pane centres a 760 px column; prose at most 640 | green |
| agent-transcript-display → The transcript reads as a column with distinct text roles | Prose and output | desktop/test/agent_transcript_display_test.dart | prose uses the body style, Run output the mono style on the terminal surface | green |
| agent-transcript-display → The transcript reads as a column with distinct text roles | Spacing | desktop/test/agent_transcript_display_test.dart | turns 32 apart, blocks 14, tool line at least 36, user message right and at most 82% | green |
| agent-transcript-display → Session details sit in one header row | Quiet OMP session | desktop/test/agent_transcript_display_test.dart | idle OMP header shows version, tools, No subagents and No load or resume; no capability line above the composer | green |
| agent-transcript-display → Session details sit in one header row | Active subagents | desktop/test/agent_transcript_display_test.dart | two active children and one waiting show in the details line | green |
| agent-transcript-display → Session details sit in one header row | Counts and uncertainty together | desktop/test/agent_transcript_display_test.dart | zero counts with native work and unavailable visibility show counts and both warnings | green |
| agent-transcript-display → Session details sit in one header row | Incomplete with active children | desktop/test/agent_transcript_display_test.dart | an incomplete Codex root keeps its counts and adds incomplete | green |
| agent-transcript-display → Session details sit in one header row | One capability unavailable | desktop/test/agent_transcript_display_test.dart | only the unavailable capability is named | green |
| agent-transcript-display → Session details sit in one header row | Details by keyboard | desktop/test/agent_transcript_display_test.dart | Tab and Enter open the full details; Escape closes and keeps focus | green |
| agent-transcript-display → The header never cuts a status | Narrow pane with a long title | desktop/test/agent_transcript_display_test.dart | the title truncates and the warning detail wraps whole | green |
| agent-transcript-display → Session states that need action stay visible | Delegated activity incomplete | desktop/test/agent_transcript_display_test.dart | incomplete delegated activity shows a warning detail | green |
| agent-transcript-display → Session states that need action stay visible | Kumiko tools unavailable | desktop/test/agent_transcript_display_test.dart | tools unavailable shows a warning detail and a notice with the reason | green |
| agent-sessions → The event names the input entry its subject came from | Subject entry named | host/test/agent/transcript_fields_test.dart | OMP names the argument its subject came from | green |
| agent-sessions → The event names the input entry its subject came from | Claude input equal to the subject | host/test/agent/transcript_fields_test.dart | Claude names no subject entry even when one equals the subject | green |
| agent-sessions → The event names the input entry its subject came from | Input replaced without a subject entry | desktop/test/agent_test.dart | new input without a subject entry clears the earlier one (a status-only update keeps it first) | green |
| desktop-host-protocol → Normalized transcript fields require a compatible peer | (subjectInput, older peer) | host/test/it/omp_test.dart, host_protocol/test/agent_events_test.dart | without agent-transcript-v1 tool events and dynamic calls are as before; subjectInput without valid input is ignored | green |
| desktop-host-protocol → Normalized transcript fields require a compatible peer | Both peers support the capability | host/test/it/omp_test.dart | negotiated OMP tool start carries normalized fields and no Input text | green |
| desktop-host-protocol → Normalized transcript fields require a compatible peer | Older desktop | host/test/it/omp_test.dart | without agent-transcript-v1 tool events and dynamic calls are as before | green |
| desktop-host-protocol → Normalized transcript fields require a compatible peer | Older host | desktop/test/agent_transcript_display_test.dart *(new)* | events from a host without the capability render with the fallback line | green |
| desktop-host-protocol → Normalized transcript fields require a compatible peer | History replay | host/test/it/codex_test.dart | negotiated Codex history replay carries the live normalized fields | green |
| desktop-host-protocol → Normalized fields have fixed names and values | Native status kept | host_protocol/test/agent_events_test.dart | tool event keeps native status beside state | green |
| desktop-host-protocol → Normalized fields have fixed names and values | Field not known | host_protocol/test/agent_events_test.dart | absent exit code sends no exitCode key | green |
| desktop-host-protocol → Receivers ignore malformed normalized fields | Unknown enum value | host_protocol/test/agent_events_test.dart | unknown state value is treated as absent | green |
| desktop-host-protocol → Receivers ignore malformed normalized fields | Wrong field type | host_protocol/test/agent_events_test.dart | string input is ignored and the event is kept | green |
| desktop-host-protocol → Receivers ignore malformed normalized fields | Raw native data | host/test/agent/transcript_fields_test.dart *(new)* | object values become a bounded JSON-text prefix marked clipped | green |
| desktop-host-protocol → Normalized fields have fixed byte bounds | One value larger than the input bound | host/test/agent/transcript_fields_test.dart *(new)* | 10 KiB multibyte value clamps to 1 KiB at a boundary | green |
| desktop-host-protocol → Normalized fields have fixed byte bounds | Name too long | host/test/agent/transcript_fields_test.dart *(new)* | 200-byte name is dropped with inputClipped | green |
| desktop-host-protocol → Normalized fields have fixed byte bounds | Escaped characters | host_protocol/test/agent_events_test.dart | input bound counts escapes and round-trips | green |
| desktop-host-protocol → A tool event's fixed part has a bound | Output already at the event bound | host_protocol/test/agent_events_test.dart | full content yields to normalized fields within 256 KiB | green |
| desktop-host-protocol → A tool event's fixed part has a bound | Escaped title | host/test/agent/transcript_fields_test.dart *(new)* | escaped 20 KiB title clamps to 4 KiB encoded | green |
| desktop-host-protocol → A tool event's fixed part has a bound | Oversized unknown status | host/test/agent/normalizer_test.dart | 70 KiB ACP status clamps to 64 B with no state | green |
| desktop-host-protocol → A tool event's fixed part has a bound | Many long locations | host/test/agent/transcript_fields_test.dart *(new)* | 64 long locations keep 32 KiB and set locationsTruncated | green |
| desktop-host-protocol → A tool event's fixed part has a bound | Every fixed field at its bound | host_protocol/test/agent_events_test.dart | every fixed field at its bound stays within 64 KiB and 256 KiB | green |
| desktop-host-protocol → A tool call with an oversized identity is omitted visibly | Identity too long | host/test/agent/codex_driver_test.dart | 5 KiB composed identity omits the call with one notice | green |
| desktop-host-protocol → A tool call with an oversized identity is omitted visibly | Omitted call keeps updating | host/test/agent/codex_driver_test.dart | updates of omitted calls in one turn send one notice | green |
| desktop-host-protocol → New presentation strings are redacted like the old ones | Secret in OMP input | host/test/agent/omp_driver_test.dart | run secret in OMP input and subject is redacted on root, child and history | green |
| desktop-host-protocol → New presentation strings are redacted like the old ones | Secret in a Claude input key | host/test/agent/agent_session_test.dart | run secret in ACP top-level and nested keys is redacted live and in history | green |
| desktop-host-protocol → New presentation strings are redacted like the old ones | Clipped secret | host/test/agent/transcript_fields_test.dart *(new)* | value clipped inside a secret keeps no protected fragment | green |
| omp-sessions → OMP tool names map to shared terms by a fixed table | Recognized native tool | host/test/agent/omp_driver_test.dart | OMP read maps to read with its path and structured input | green |
| omp-sessions → OMP tool names map to shared terms by a fixed table | Recognized tool without its argument | host/test/agent/omp_driver_test.dart | OMP bash without command has no subject and ignores cwd | green |
| omp-sessions → OMP tool names map to shared terms by a fixed table | Argument of the wrong shape | host/test/agent/omp_driver_test.dart | OMP read with a list or elided path has no subject | green |
| omp-sessions → OMP tool names map to shared terms by a fixed table | Unrecognized tool with a path | host/test/agent/omp_driver_test.dart | OMP lsp_hover maps to other with its native verb | green |
| omp-sessions → OMP tool names map to shared terms by a fixed table | No terminal frame | host/test/agent/omp_driver_test.dart | OMP tool without a terminal frame ends incomplete | green |
| omp-sessions → An OMP card keeps its native name and input loss visible | Shared verb differs | desktop/test/agent_transcript_display_test.dart *(new)* | open OMP Run card shows the native name bash | green |
| omp-sessions → An OMP card keeps its native name and input loss visible | Native elision | host/test/agent/omp_driver_test.dart | OMP elision marker sets inputClipped | green |
| omp-sessions → An OMP card keeps its native name and input loss visible | Deeply nested argument | host/test/agent/omp_driver_test.dart | OMP argument past the nesting limit sets inputClipped and the session runs on | green |
| omp-sessions → A normal OMP turn end is reported as end of turn | Normal reply | host/test/agent/omp_driver_test.dart | OMP completed prompt result reports end_turn | green |
| omp-sessions → A normal OMP turn end is reported as end of turn | Prompt handled without the agent | host/test/agent/omp_driver_test.dart | OMP prompt without the agent reports end_turn | green |
| omp-sessions → A normal OMP turn end is reported as end of turn | Older desktop | host/test/it/omp_test.dart | desktop without the capability receives end_turn in turn event and notice | green |
| omp-sessions → A normal OMP turn end is reported as end of turn | Newer desktop, older host | desktop/test/agent_transcript_display_test.dart *(new)* | a completed stop reason shows the ordinary end line | green |
| omp-sessions → A normal OMP turn end is reported as end of turn | Subagent completes | host/test/agent/omp_children_test.dart | subagent completed during Stop settles Stop as before | green |
| omp-sessions → A normal OMP turn end is reported as end of turn | Provider error | host/test/agent/omp_driver_test.dart | OMP: Provider error | green |

## 1. Settle the assumptions

- [x] 1.1 Verify A1: read one recorded Codex `commandExecution` completion (host fixtures or the owner's 0.179.0 rollouts) and confirm `exitCode` is an optional integer. Record the frame and the result in design.md A1.
- [x] 1.2 Verify A2: run the Claude ACP fixture with a tool call and confirm whether `rawInput` arrives as an object on `tool_call` or a later update. Record the result in design.md A2.
- [x] 1.3 Verify A3: read OMP's built-in tool schemas for `read`, `edit`, `write`, `bash`, `grep`, `find`, `glob`, `fetch`, `web_search` and `task` and confirm the argument names in D8. Correct the table in design.md D8 where they differ.
- [x] 1.4 Verify A5: search `packages/` for `'completed'` stop-reason comparisons outside OMP tests and confirm none reads OMP's root stop reason. Record the search in design.md A5.
- [x] 1.5 Verify A6: read recorded Codex `mcpToolCall` and `dynamicToolCall` items (or the 0.179.0 schema examples) and confirm `arguments` is a JSON value the conversion can walk. Record it in design.md A6.
- [x] 1.6 Verify A7: read recorded Codex `fileChange` items of kind `add`, `update` and `delete` from the owner's sessions and confirm whether each `diff` is unified. Record the result in design.md A7 and adjust D6's per-kind rule if needed.

## 2. Protocol fields and bounds

- [x] 2.1 Write failing tests in `host_protocol/test/agent_events_test.dart` and `agent_messages_test.dart` for the capability constant and the protocol rows of the test map (*Native status kept*, *Field not known*, *Unknown enum value*, *Wrong field type*, *Escaped characters*, *Output already at the event bound*, *Every fixed field at its bound*); verify they fail for the missing fields.
- [x] 2.2 Add `agent-transcript-v1` to the capability constants (`messages.dart`), the normalized field names and enum values, per-field receive validation that keeps an earlier value on malformed input, and the encoded-size accounting of the fixed part in `agent_events.dart`; verify the 2.1 tests pass and flip their rows green.
- [x] 2.3 C1: write in the protocol spec delta (already present) and in the `AgentEvent` doc comment that normalized fields are optional and sent only under `agent-transcript-v1`; verify the doc comment is in `agent_events.dart`.
- [x] 2.4 Run `mise run test:host_protocol` and `mise run analyze`; both pass.

## 3. Host mapping module and redaction

- [x] 3.1 Write failing tests in `host/test/agent/transcript_fields_test.dart` *(new)* for the `transcript_fields.dart` rows: input conversion, byte bounds, fixed-part bounds, diff counts and the clipped-secret case; verify they fail.
- [x] 3.2 Implement `host/lib/src/agent/transcript_fields.dart`: the shared vocabulary, the input conversion (at most 256 inspected entries, no dropped value built, subject read from the native argument), the encoded bounds in D3's order, the diff counts and `diffFormat` of D6, and `redactMappedFields` applying run-secret redaction after mapping and before bounds (D10); verify the 3.1 tests pass and flip their rows green.
- [x] 3.3 C6: write the redaction-before-bounds invariant in the doc comment of `redactMappedFields`; verify it is there.

## 4. Host adapters

- [x] 4.1 Write failing ACP tests in `host/test/agent/normalizer_test.dart` and `agent_session_test.dart` for the Claude rows (mapping table, sparse defaults, unknown and missing status, oversized status, secret keys live and in history); verify they fail.
- [x] 4.2 Map ACP tool updates through `transcript_fields.dart` in `normalizer.dart` under the capability, including the projection at `normalizer.dart:75`, with defaults only on a call's first event and `redactMappedFields` on the session route; verify the 4.1 tests pass and flip their rows green.
- [x] 4.3 Write failing Codex tests in `host/test/agent/codex_driver_test.dart` for the Codex rows (commands, file changes, dynamic tool calls live, failed and in history, non-call items, statuses, exit codes, malformed items, first-seen states, oversized identities and their single notice per turn); verify they fail.
- [x] 4.4 Map Codex items in `runtime_driver.dart` under the capability: shared fields for commands, file changes and MCP calls; `dynamicToolCall` as D11 defines, admitted only when negotiated; native admission unchanged; one omission flag per host turn and history load; verify the 4.3 tests pass and flip their rows green.
- [x] 4.5 C5: write in the doc comment of `codexItemFields` that a Codex item type becomes a tool line only when the schema says it is a call; verify it is there.
- [x] 4.6 Write failing OMP tests in `host/test/agent/omp_driver_test.dart` and `omp_children_test.dart` for the OMP rows (tool table, native name, input loss, incomplete, redaction on root, child and history, normal end as `end_turn`, admission without the agent, subagent Stop settlement unchanged); verify they fail.
- [x] 4.7 Map OMP tool frames in `omp_tool_activity.dart` through the table of D8 under the capability, replacing the "Input:" text block with structured input; add `input`, `subject` and `verb` to `_visibleEvent`'s redaction in `omp_driver.dart` on the live, child and history routes (`:268`, `:422`, `:504-518`, `:811-840`); report root `completed` and admission without the agent as `end_turn`; verify the 4.6 tests pass and flip their rows green.
- [x] 4.8 C2: write in the doc comment of `ompToolFields` that a subject comes only from the argument the table names for that tool; verify it is there.
- [x] 4.9 Gate the normalized fields on every projection route that bypasses `AgentSession._project`, including `transcript_record.dart:25`, and write the integration tests in `host/test/it/omp_test.dart` and `codex_test.dart` for *Both peers support the capability*, *Older desktop* (protocol and OMP rows) and *History replay*; verify they pass and flip their rows green.
- [x] 4.10 Run the gaming check, then `mise run test:host`; it passes.

## 5. Desktop transcript model and fold state

- [x] 5.1 Write failing tests in `desktop/test/agent_test.dart` and `desktop/test/agent_fold_state_test.dart` *(new)* for sparse merges, content replacement of diff fields, preview offsets (at most 16, no rescan on a status-only update), line counting, and fold state (toggle-all, offscreen items, new items, eviction, history load, restart); verify they fail.
- [x] 5.2 Extend `agent_transcript.dart` with the normalized fields, their merge rules and the preview offsets of D6; add `agent_fold_state.dart` with `AgentFoldState` held on the chat's link (D4); verify the 5.1 tests pass and flip their rows green.
- [x] 5.3 C3: write in the doc comment of `AgentFoldState` that fold state is view state held per chat and never stored; verify it is there.

## 6. Desktop rendering

- [x] 6.1 Write failing widget tests in `desktop/test/agent_transcript_display_test.dart` *(new)* for the rendering rows: shared structure and fallbacks, turn-end lines, the tool line, previews, per-item toggles with anchoring, Ctrl+O (inside the real shell, per A4) with tail pinning and reading position, child view separation, pane moves, the OMP native name, the top edge at 1266x713 and on header height change; verify they fail. Assert positions after explicit pumps, never elapsed time.
- [x] 6.2 Replace `_readOnlyEntry` and `_toolContent` in `agent_pane_view.dart` with shared tool, thinking and turn-end blocks using ADR 0020 theme roles; verify the structure, tool-line and preview tests pass and flip their rows green.
- [x] 6.3 Add focusable headers with Enter and Space, the pane-level Ctrl+O (Cmd+O on macOS) shortcut over the list and the composer, and anchoring per D5 in `agent_transcript_list.dart`; verify the toggle, Ctrl+O and anchoring tests pass and flip their rows green.
- [x] 6.4 Give the transcript a fixed `spacing.sm` gap and a one-pixel divider-role rule outside the scrolled area, with horizontal and bottom padding only inside the list (D7); verify the top-edge tests pass and flip their rows green.
- [x] 6.5 C4: write in the doc comment of `AgentTranscriptList` that its top padding sits outside the scrolled area so rows clip at the rule; verify it is there.
- [x] 6.6 Run `mise run test:desktop`; it passes.

## 7. Integration and evidence

- [x] 7.1 Rebase onto main after `project-frame` merges and resolve any overlap in `agent_pane_view.dart`; verify `mise run check` and `mise run test:host` pass on the rebased branch.
- [x] 7.2 Run the desktop integration tests that open agent chats, one file per `flutter test` with `--dart-define=KUMIKO_HOST=<host bundle>` as in `.github/workflows/ci.yml`; verify they pass.
- [x] 7.3 [evidence] Capture screenshots of a Claude Code, a Codex and an OMP chat with folded and opened tool items, after Ctrl+O, and of the transcript top edge at 1266x713, and post them to Itsaplan item 538 → evidence/transcript-structure-screenshots.md
- [x] 7.4 [user] On Windows, run one turn each in Claude Code, Codex and OMP that reads a file, runs a command and edits a file. Check that each chat shows the same tool lines, that long output starts folded, that Ctrl+O opens and folds the whole chat, that OMP ends with no "Turn ended: completed" line, and that no transcript line is cut under the header lines. This checks M2 exit criterion 1 and the daily-use criterion for this change.
- [x] 7.5 Update the M2-F3 entry in `openspec/roadmap.md` with the change's status; verify the entry names the PR.

## 8. Visual redesign (amendment, 2026-12-20)

- [x] 8.1 Write failing tests for `subjectInput`: in `host_protocol/test/agent_events_test.dart` (the field round-trips, malformed values ignored), and in `host/test/agent/omp_driver_test.dart`, `host/test/agent/codex_driver_test.dart` and `host/test/agent/normalizer_test.dart` (OMP table argument, Codex `command`, none for Claude even when an entry equals the subject, none for other calls, sent only with `input`), in `host/test/agent/agent_session_test.dart` (left out without `agent-transcript-v1`), and in `desktop/test/agent_transcript_test.dart` (an `input` update without the field, or with a malformed one, clears it; a status-only update keeps it); verify they fail.
- [x] 8.2 Add `subjectInput` to the tool event in `host_protocol` and set it in the OMP and Codex mappings per D13, clear it with `input` in the desktop merge (`agent_transcript.dart`), under `agent-transcript-v1` only; verify the 8.1 tests pass, run `mise run test:host`, and flip their rows green.
- [x] 8.3 Write failing widget tests in `desktop/test/agent_transcript_display_test.dart` for the amended display rows: open-item input (subject entry left out only when named once and equal, two same-named entries kept, empty and equal values kept, the whole subject in the open header, selectable without folding and copied as its text, clipped note), the 760 px column and 640 px prose in a wide pane, spacing and tool-line height, text styles, the header row (delegated summary with counts and each flag, absent without delegated state, load and resume each, details by keyboard with Escape, staying closed after pointer movement while focused, narrow pane with a long title), the warning states (incomplete before any transcript notice), the tools-unavailable notice appearing and disappearing while scrolled, no capability line above the composer, and a failed Continue still showing its own error; verify they fail. Assert geometry, resolved styles, semantics and focus after explicit pumps, never elapsed time or real hover delays.
- [x] 8.4 Filter open-item input and show the whole subject in the open header per D13 in `agent_transcript_blocks.dart`; restyle the transcript blocks per D12 in `agent_transcript_blocks.dart`, `agent_pane_view.dart` and `agent_transcript_list.dart` with theme roles added to `kumiko_theme.dart` (no raw typography outside `lib/src/theme`); verify the input, column, spacing and style tests pass, the earlier preview, folding, Ctrl+O, anchoring and top-edge tests still pass, and flip the new rows green.
- [x] 8.5 Replace the header lines and the Load/Resume line in `agent_pane_view.dart` and `agent_controller.dart` with the header row, details button and tools-unavailable notice of D14; verify the header, warning and top-edge tests pass and flip their rows green.
- [x] 8.6 Run `mise run test:desktop`; it passes.
- [x] 8.7 [evidence] Capture screenshots of a Claude Code, a Codex and an OMP chat in the new look at 1266x713 and in a 3440x1369 window, with an open Write and an open Run, the details panel open, a pane with a warning, and a scrolled transcript before and after the tools notice appears, and post them to Itsaplan item 538 → evidence/transcript-redesign-screenshots.md
- [x] 8.8 [user] On Windows, open one chat each in Claude Code, Codex and OMP and run a turn that reads, writes and runs a command. Check that the open OMP Write shows its content once and no `path` row, that prose, tool lines and output read as different text, that the header is one row with details behind its button, that no capability line sits above the composer, and that folding, Ctrl+O and the top edge still work as before.
