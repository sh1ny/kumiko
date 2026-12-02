# Agent sessions delta

## ADDED Requirements

### Requirement: Text updates are local to the streaming chat

A text delta SHALL update only its owning visible chat pane. It SHALL NOT rebuild the sidebar, tab strip, another pane, or hidden chat. Desktop ingestion, record counting and credit SHALL NOT depend on pane visibility, mounting or frame callbacks. A hidden or minimized chat SHALL drain its channel like a visible one and show its current retained transcript when shown again. Actual status changes SHALL still update existing status displays. Source: D60.

#### Scenario: Three sessions stream at once

- **WHEN** three sessions are open and interleaved text deltas reach two visible chats and a hidden chat, with no change of status or layout
- **THEN** each visible chat's text batch rebuilds only its own pane, with no rebuild of the sidebar, tab strip, sibling pane on behalf of another session, or hidden chat

#### Scenario: Return to a chat that streamed while hidden

- **WHEN** the user shows a chat after text and ordered transcript events arrived while it was hidden
- **THEN** the pane shows its latest retained transcript in order, without replaying intermediate frames or starting another session

#### Scenario: Runtime status changes during streaming

- **WHEN** a streaming session reports Waiting for approval or Idle between text batches
- **THEN** the workbench receives the status change and the tab shows the new status, while the text batches alone rebuild neither the tab strip nor the sidebar

### Requirement: Desktop chat batches text in transcript order

The desktop SHALL apply successive compatible text deltas in batches. A tool, permission or turn boundary SHALL flush prior text into its transcript position before applying that boundary. A permission request SHALL remain actionable on control before its ordered transcript position arrives. A terminal control notification SHALL NOT finalize a message ahead of trailing transcript text. Source: D60 and ADR 0012 decision 2.

#### Scenario: Mixed events in one display cycle

- **WHEN** a chat receives a burst of text, a tool event, more text, a permission boundary, more text and a turn boundary before the next display update
- **THEN** each contiguous run of compatible text is applied as a batch and the chat retains every fragment in order around those boundaries; the last admitted batch is applied before the desktop releases a drained channel

#### Scenario: Control overtakes trailing data

- **WHEN** both peers support ordered permission positions and a permission request or turn-end control message arrives before earlier transcript data
- **THEN** the permission is actionable immediately, earlier text appears before the ordered permission position, and trailing turn text is displayed before the ordered turn boundary

### Requirement: Agent replies render as Markdown blocks

Agent replies SHALL render as Markdown blocks. Appending text SHALL NOT rebuild a settled block. Later text that changes an unsettled block SHALL update it before the turn ends. A completed message SHALL match rendering its retained text in one pass. Rendering SHALL NOT execute HTML, load remote or local resources, or make a link perform an action; raw HTML and images render as inert text. Source: D60.

#### Scenario: A completed message matches a full render

- **WHEN** a reply containing paragraphs, headings, lists, and fenced code completes after several text batches
- **THEN** the completed message matches the full render of the same text and each settled block has retained its rendering across subsequent text batches

#### Scenario: A paragraph changes when a later link definition arrives

- **WHEN** a paragraph contains a reference link whose definition arrives in a later batch, while the turn is still running
- **THEN** the paragraph renders the resolved link before the turn ends, without rerendering unchanged settled blocks

#### Scenario: A later line changes the preceding block

- **WHEN** a text batch ends with a paragraph-like line and the next batch turns it into a setext heading, or finishes a partial fence or list
- **THEN** the changed block matches the full render of the current text and settled blocks are not rebuilt

#### Scenario: Permission separates two assistant replies

- **WHEN** assistant text is followed by a permission row and then more text from the same assistant identity
- **THEN** the permission row closes the earlier display reply and later text renders separately; a link definition after the row cannot change the earlier reply, whether placement is ordered or based on arrival with an older peer

#### Scenario: Reply markup cannot cause actions

- **WHEN** a reply contains an HTML block, inline HTML, an image with a remote URL and links targeting `javascript:` and `file:` URLs
- **THEN** HTML and image alt text appear as inert text, links cannot be activated, and rendering makes no network or file request

### Requirement: The chat follows latest output until the user scrolls away

A chat at the latest output SHALL follow new output. Scrolling away SHALL preserve the reading position and show **Jump to latest** with the number of new lines when nonzero. Activating the control SHALL return to the newest output, return focus to the transcript, clear the count and resume following. Source: D60 and the approved November mockup.

#### Scenario: Follow the stream and jump back to it

- **WHEN** output arrives at the bottom, the user scrolls up, more lines arrive, and the user activates **Jump to latest**
- **THEN** the view follows only until the user scrolls up, then preserves the reading position and shows the new-line count, and on activation returns to the bottom, clears the count and follows later output

#### Scenario: Return to the bottom without using Jump to latest

- **WHEN** the reader has scrolled away and scrolls back to the bottom manually
- **THEN** the control and count clear, and later output is followed again
