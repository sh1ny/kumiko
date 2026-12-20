# agent-transcript-display Specification

## Purpose
Defines how every agent chat transcript in Kumiko is structured and shown, whatever runtime produced it: turns, the tool-call line, folded and open items, and the keys that open and fold them.

## Requirements

### Requirement: Every runtime's transcript uses one structure
A chat SHALL show each turn as the user's message followed by the agent's thinking, text, tool calls, plan and approvals in arrival order. Questions SHALL keep their place in the question area below the transcript. Claude Code, Codex and OMP chats, and OMP child views, SHALL use the same item kinds and the same look for each kind, with no per-runtime layout.

#### Scenario: Same turn from two runtimes
- **WHEN** a Claude Code chat and an OMP chat each receive a turn with thinking, one read of `lib/a.dart` that succeeds and a text reply
- **THEN** both chats show one folded thinking item, one tool-call line with verb Read and subject `lib/a.dart`, and the reply, in that order and with the same item kinds

#### Scenario: Event without normalized fields
- **WHEN** a tool event arrives without category, subject and state, as from a host that did not negotiate `agent-transcript-v1`
- **THEN** the chat shows a tool-call line with the event's title as the subject, no verb, a neutral status mark, and its content folded under it; the chat keeps rendering later events

#### Scenario: Event with some normalized fields
- **WHEN** a tool event has category run and state running but no subject
- **THEN** the line shows the Run verb, the running mark and the event's title as the subject

### Requirement: A normal turn end is not shown
The chat SHALL show no line for a turn event with stop reason `end_turn`, and one line naming the stop reason for any other turn event, from every runtime. Tool items SHALL keep the state their runtime last reported when the turn ends.

#### Scenario: Normal end from each runtime
- **WHEN** Claude Code, Codex and OMP turns each end normally
- **THEN** each turn event has stop reason `end_turn` and none of the three chats shows a turn-end line

#### Scenario: Stopped turn
- **WHEN** the user presses Stop and the turn ends with stop reason `cancelled`
- **THEN** the chat shows one line naming the stop after the turn's last item

### Requirement: Tool calls show one line
Each tool call SHALL show one header line: a status mark, a verb from the shared set (Read, Edit, Write, Run, Search, Fetch, Agent, `server.tool` for MCP, or the tool's own name outside the set), the subject, and a short summary such as a line count, added and removed lines, extra files, or an exit code. The raw status history SHALL not be shown. A folded item's header SHALL be one line; an open item's header MAY wrap to show the whole subject.

#### Scenario: Completed command
- **WHEN** a Run of `mise run test:fast` completes with exit code 0 and 46 output lines
- **THEN** its header shows a success mark, Run, `mise run test:fast` and a summary with 46 lines and exit 0, and no "in_progress → completed" text

#### Scenario: Failed command
- **WHEN** a Run fails with exit code 1
- **THEN** its header shows a failure mark and exit 1 in the failure colour

#### Scenario: Declined call
- **WHEN** a tool event reports state declined
- **THEN** its header shows a declined mark and the word Declined, and no output

### Requirement: Long output starts folded with a preview
Tool output and thinking SHALL start folded with a preview chosen in this order: a failed or running call shows its last 4 received lines; Read and Search show no lines; Edit and Write show up to 12 diff lines, or their last 4 text lines without a diff; other calls show their last 4 lines; thinking shows its first line. Lines SHALL be counted over all received text and diff items, after host truncation. A folded item with hidden lines SHALL say how many.

#### Scenario: Long read folded
- **WHEN** a Read of a 212-line file completes
- **THEN** the item shows only its header with 212 lines in the summary, and no file lines

#### Scenario: Long command folded
- **WHEN** a Run completes with 46 output lines
- **THEN** the folded item shows the last 4 lines and a bar saying 42 more lines are hidden

#### Scenario: Failed read
- **WHEN** a Read fails with a 3-line error
- **THEN** the folded item shows those 3 lines under a failure mark

#### Scenario: Running command
- **WHEN** a Run is in progress and has streamed 30 lines
- **THEN** the item shows a running mark and its last 4 received lines, and the preview moves as new lines arrive

#### Scenario: Output cut by the host
- **WHEN** an item's content was truncated by the host bound
- **THEN** the item shows the kept content and a mark saying output was cut, counts only received lines, and a running item's preview shows the last received lines, not lines the host dropped

#### Scenario: Edit finishes with unchanged content
- **WHEN** a running edit's folded card shows the last 4 lines of its 100-line diff and a status-only update reports success
- **THEN** the folded card shows the first 12 diff lines; had the update reported failure, it would keep the last 4 lines

#### Scenario: Edit without a diff
- **WHEN** an OMP edit completes with 2 lines of text output and no diff item
- **THEN** the folded item shows those 2 lines and its summary has no added or removed counts

#### Scenario: Multi-file diff
- **WHEN** a Codex file change carries diffs for `lib/a.dart` (3 added, 1 removed) and `lib/b.dart` (2 added)
- **THEN** the summary shows 5 added, 1 removed and one more file, and the preview shows the first 12 diff lines in order

#### Scenario: Empty or ragged output
- **WHEN** a Run completes with no output, or with CRLF line ends and no final newline
- **THEN** the empty item shows only its header with 0 lines, and the CRLF output counts each line once with no blank extra line

### Requirement: Diff counts come from the host
The host SHALL send `linesAdded`, `linesRemoved` and `diffFormat` (unified or texts) for diff content, counted over the whole native diff: old and new text count lines outside their common leading and trailing lines, new text without old text counts as a new file, unified text counts `+` and `-` lines outside headers. A diff missing its new text SHALL get no counts. The desktop SHALL show counts only from these fields.

#### Scenario: Newline-heavy output
- **WHEN** a Run's received output is one text item of 20,000 one-character ASCII lines, within the 64 KiB encoded item bound
- **THEN** the item's summary shows 20,000 lines and the retained preview data holds no more than the last 4 lines and the count

#### Scenario: Output past the content bound
- **WHEN** a Run's output is cut by the host bound
- **THEN** the summary counts the received lines only and the item shows that output was cut

#### Scenario: Diff cut by the host
- **WHEN** a Claude edit's diff has 900 changed lines and the host cuts its content at the item bound
- **THEN** the summary shows the counts of the whole native diff, the preview shows received lines only, and the item shows that output was cut

#### Scenario: New file with plus and minus lines
- **WHEN** a Claude write creates a file whose 3 lines start with `+`, `-` and `-`
- **THEN** the summary shows 3 added and 0 removed, and the lines are not coloured as a patch

#### Scenario: One line replaced
- **WHEN** a Claude edit replaces one line of a file with another
- **THEN** the summary shows 1 added and 1 removed

### Requirement: A diff with old and new text previews its changed region
A diff with old and new text SHALL be counted and previewed over its changed region only: the lines it removes, then the lines it adds, without the lines both texts share at their start and at their end. An empty line in the changed region SHALL count and show as a line. Every preview rule and line count SHALL read such a diff as this sequence, removed lines then added lines, for running, failed and completed calls alike; text items and unified diffs keep their received lines.

#### Scenario: A replacement inside a long file
- **WHEN** a Claude edit replaces one line between 20 unchanged lines
- **THEN** the folded preview shows the removed line, then the added line, and none of the unchanged lines

#### Scenario: A running edit's last lines
- **WHEN** a running Claude edit replaces 2 lines with 3 lines between 20 unchanged lines
- **THEN** its folded preview shows the last 4 lines of the changed region (the last removed line, then the 3 added lines) and none of the unchanged lines

#### Scenario: A trailing blank line removed
- **WHEN** a Claude edit removes the blank last line of a file
- **THEN** the folded preview shows that one empty line as removed

### Requirement: Diff lines are coloured by their diff format
The desktop SHALL colour a unified diff's lines by their first character only inside the hunks its `@@` headers count, and read those headers only in unified diffs, so file headers and a header it cannot read stay uncoloured. It SHALL colour a diff with old and new text with its removed lines as removed and its added lines as added, and colour no other line, so a new file is never coloured as a patch.

#### Scenario: File headers between hunks
- **WHEN** a unified diff's counted hunk has lines starting with `---` and `+++`, followed by the next file's headers
- **THEN** the hunk lines are coloured as removed and added, and the file headers are not coloured

#### Scenario: A hunk header with a huge count
- **WHEN** a unified diff's `@@` header has a count of 40 digits
- **THEN** the item shows and no line after it is treated as inside a hunk

### Requirement: Items open and fold one at a time
Clicking an item's header, or pressing Enter or Space while the header has focus, SHALL open a folded item or fold an open one. An open tool item SHALL show all of its received output and the input entries that add to its line, as the next requirement sets out. Opening or folding SHALL keep the toggled header at the same screen position when the scroll range allows; a chat following the latest output SHALL keep following it.

#### Scenario: Open one item
- **WHEN** the user clicks the header of a folded Run in the middle of the view
- **THEN** that item shows all its output lines and its `cwd` input, other items keep their state, and the header stays at the same screen position

#### Scenario: Keyboard toggle
- **WHEN** a tool header has focus and the user presses Enter
- **THEN** the item opens; pressing Space then folds it

#### Scenario: Fold the last tall item
- **WHEN** the user folds an open item at the bottom of a chat scrolled to its end
- **THEN** the view stays at the new end of the list, and the header is as close to its old position as the shorter list allows

#### Scenario: Item removed while open
- **WHEN** an open item is evicted from the transcript by the entry bound
- **THEN** its state is dropped with it and no other item opens or folds

### Requirement: An open item shows only the input its line does not
An open tool item SHALL leave out the input entry named by `subjectInput` when exactly one entry has that name and its value equals the item's subject, and no other entry. Its header SHALL show the whole subject, wrapped and selectable. It SHALL show an entry without a line break as its name and value on one row, and an entry with a line break as its name above the value in its own block. With no entry left it SHALL show no input part, except the *clipped* note when the input was clipped.

#### Scenario: Write with path and content
- **WHEN** the user opens a completed OMP Write with subject `omp-readme.txt`, `subjectInput` `path`, and input `path` `omp-readme.txt` and a six-line `content`
- **THEN** the item shows its result, then `content` above the six lines in their own block, and no `path` row

#### Scenario: Read with only its path
- **WHEN** the user opens a Read whose only input entry is named by `subjectInput` and whose retained value equals the subject
- **THEN** the item shows its output and no input part

#### Scenario: Run with a working folder equal to the command
- **WHEN** the user opens a Codex Run with subject `pwd`, `subjectInput` `command`, and input `command` `pwd` and `cwd` `pwd`
- **THEN** the item shows `cwd` and `pwd` on one row and no `command` row

#### Scenario: Write that empties a file
- **WHEN** the user opens an OMP Write with `subjectInput` `path` and input `path` equal to the subject and an empty `content`
- **THEN** the item shows a `content` row with an empty value

#### Scenario: Subject entry changed by redaction
- **WHEN** the entry named by `subjectInput` holds a value that differs from the subject
- **THEN** the item shows that entry

#### Scenario: No subject entry named
- **WHEN** the user opens an item without `subjectInput` whose input holds an entry equal to its subject
- **THEN** the item shows every entry

#### Scenario: Two entries with the subject entry's name
- **WHEN** redaction left two input entries named `path`, both equal to the subject, and `subjectInput` is `path`
- **THEN** the item shows both entries

#### Scenario: Select an open subject
- **WHEN** the user drags across part of an open Run's three-line subject
- **THEN** that text is selected and the item stays open

#### Scenario: Long command
- **WHEN** the user opens a Run whose subject is a three-line command wider than the pane, with `subjectInput` `command` and exactly one `command` entry equal to that subject
- **THEN** the header shows all three lines in full and no `command` row

#### Scenario: Clipped input with nothing else left
- **WHEN** the user opens an item whose only input entry is the subject entry and whose input is marked clipped
- **THEN** the item shows the *clipped* note and no input rows

### Requirement: The transcript reads as a column with distinct text roles
The transcript and the composer SHALL share one column at most 760 logical pixels wide, centred in the pane. Agent prose SHALL be at most 640 logical pixels wide. The user's message, agent prose, tool lines, tool output and thinking SHALL each use their own theme text style, and the monospace font SHALL be used only for code, paths, commands, tool output and input values. Turns SHALL be 32 logical pixels apart and the blocks of a turn 14, and a tool line SHALL be at least 36 logical pixels tall.

#### Scenario: Wide window
- **WHEN** a chat pane is 2,700 logical pixels wide
- **THEN** the transcript column and the composer are 760 logical pixels wide and centred, and agent prose is at most 640 wide

#### Scenario: Prose and output
- **WHEN** a turn holds agent prose and an open Run
- **THEN** the prose uses the theme's body style and the Run's output uses the theme's monospace style on the terminal surface

#### Scenario: Spacing
- **WHEN** a chat holds two turns, each with a user message, prose and one tool line
- **THEN** the turns are 32 logical pixels apart, the blocks of a turn 14 apart, the tool line is at least 36 tall, and the user message is right-aligned and at most 82% of the column

### Requirement: Session details sit in one header row
The pane header SHALL hold the session title, its state, a details line and a details button. The details line SHALL show the adapter version, the Kumiko tools status, the delegated summary whenever the session has delegated state, and each of load and resume that is unavailable, with the version named. The details button SHALL show the full session status, as its scenario lists, on hover, on focus and when activated, and close on Escape. No capability line SHALL sit above the composer.

#### Scenario: Quiet OMP session
- **WHEN** an OMP 19.8.6 session is idle, has not used Kumiko tools, has delegated state with no children, no waiting requests and no flags, and has neither load nor resume
- **THEN** the header shows the title, Idle, `omp-rpc 19.8.6`, *Tools not yet used*, *No subagents* and *No load or resume in 19.8.6*, no other status line shows above the transcript, and no capability line shows above the composer

#### Scenario: Active subagents
- **WHEN** an idle OMP root has two active children and one waiting request
- **THEN** the details line shows *2 subagents working · 1 waiting*

#### Scenario: Counts and uncertainty together
- **WHEN** an OMP root's delegated state has zero active children, native work outstanding and child visibility unavailable
- **THEN** the details line shows *0 subagents working · 0 waiting · OMP may still be working · subagent activity unavailable*, the last two in the warning colour

#### Scenario: Incomplete with active children
- **WHEN** a Codex root's delegated state is incomplete with one active child
- **THEN** the details line shows *1 subagent working · 0 waiting · incomplete*, the last in the warning colour

#### Scenario: One capability unavailable
- **WHEN** a session supports load but not resume in version 1.2.0
- **THEN** the details line shows *No resume in 1.2.0* and nothing about load

#### Scenario: Details by keyboard
- **WHEN** the user moves focus to the details button with Tab and presses Enter
- **THEN** it shows the full Kumiko tools status, the delegated activity line as the pane shows it today, the load and resume line as the pane shows it today, and for OMP the explanation that OMP settings decide when tools ask and that Kumiko does not sandbox OMP; Escape closes it and focus stays on the button

### Requirement: The header never cuts a status
The header SHALL truncate the title before any status is cut, keep the state and the details button whole, and wrap the details onto further lines rather than cut them.

#### Scenario: Narrow pane with a long title
- **WHEN** a pane is too narrow for a long title, the state, the details and a warning on one line
- **THEN** the title is truncated, the state and the details button stay whole, and the details wrap below the title with the warning shown in full

### Requirement: Session states that need action stay visible
Kumiko tools *unavailable*, incomplete or unavailable delegated activity, and unavailable subagent activity SHALL show in the header's details line in the warning colour. Kumiko tools *unavailable* SHALL also show a notice under the header with its full status text and reason.

#### Scenario: Delegated activity incomplete
- **WHEN** a Codex session's delegated state becomes incomplete, before or without a transcript notice
- **THEN** the details line shows *incomplete* in the warning colour; when the host sends its transcript notice, the reason shows there

#### Scenario: Kumiko tools unavailable
- **WHEN** a Claude Code session reports Kumiko tools unavailable with a reason
- **THEN** the details line shows *Tools unavailable* in the warning colour and a notice under the header shows the full text with that reason

### Requirement: Ctrl+O opens or folds the whole chat
Pressing Ctrl+O (Cmd+O on macOS) while focus is in a chat, including its composer, SHALL open every retained tool and thinking item in that chat, offscreen ones included, when any is folded, and fold every one otherwise. Items that arrive later SHALL take the chat's last Ctrl+O state. Ctrl+O SHALL not change other chats or an OMP child view's own state, and SHALL not insert text into the composer.

#### Scenario: Open all
- **WHEN** a chat has three folded tool items and one folded thinking item and the user presses Ctrl+O in its composer
- **THEN** all four items open, the composer text is unchanged, and the other chats keep their state

#### Scenario: Offscreen folded item
- **WHEN** every visible item is open, one item scrolled out of view is folded, and the user presses Ctrl+O
- **THEN** every item opens, including the offscreen one

#### Scenario: New items follow the chat state
- **WHEN** the user has pressed Ctrl+O to open everything and the agent then starts a new tool call
- **THEN** the new item appears open

### Requirement: Ctrl+O keeps the reading position
After Ctrl+O, a chat following the latest output SHALL keep following it. Otherwise the topmost item whose top is visible, of any kind, SHALL keep its screen position as far as the scroll range allows; when no item top is visible, the item under the top edge SHALL keep its top at the same offset above the edge, clamped to the range.

#### Scenario: Following the latest output
- **WHEN** the chat is scrolled to its end and the user presses Ctrl+O to open everything
- **THEN** the view stays at the new end of the list

#### Scenario: Reading earlier output
- **WHEN** the user has scrolled up so a reply's first line is the topmost visible item top and presses Ctrl+O
- **THEN** that reply line stays at the same screen position while items above and below it open

#### Scenario: Inside one tall item
- **WHEN** the view shows only the middle of one tall open item and the user presses Ctrl+O to fold everything
- **THEN** that item's header is placed at the same offset above the top edge as before, clamped to the scroll range

#### Scenario: Pane moved
- **WHEN** the user opens items with Ctrl+O and then moves the chat's pane to another group
- **THEN** the remounted chat shows the same items open

#### Scenario: Child view separate
- **WHEN** the user presses Ctrl+O in a root chat while its OMP child view is open in another pane
- **THEN** the child view's items keep their state

### Requirement: Fold state lives only while the chat is open
Each chat SHALL open with every item folded. Fold state SHALL not be stored in the layout, the session record or the local store, and SHALL stay with the chat while its pane moves.

#### Scenario: Restart
- **WHEN** the user opens items in a chat, quits Kumiko, reopens it and loads that chat's history
- **THEN** every loaded item starts folded and the saved layout holds no fold state

#### Scenario: Load history
- **WHEN** the user loads an earlier session's history into a chat whose last Ctrl+O opened everything
- **THEN** the loaded items start folded

### Requirement: The transcript clips at its own top edge
The transcript SHALL start below the pane's header row and any notice under it, separated by a fixed gap and a visible edge. A row scrolled partly out of view SHALL be cut at that edge and never drawn over or against the header, at any window size.

#### Scenario: Scrolled transcript in a small window
- **WHEN** the window is 1266 by 713 logical pixels and the transcript is scrolled so a reply line is half out of view at the top
- **THEN** no part of the cut line is drawn above the transcript's top edge, and the gap and edge between the header and the transcript stay visible

#### Scenario: Header changes height
- **WHEN** the Kumiko tools unavailable notice appears or disappears under the header, or the details wrap onto another line, while the transcript is scrolled
- **THEN** the transcript's top edge moves with the header and no row is drawn above it
