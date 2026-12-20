# desktop-host-protocol Specification

## Purpose

Carry structured control and high-volume byte streams between the desktop and its host over one pipe pair, versioned and capability-negotiated, so control actions keep working while any data channel is saturated or stalled (ADR 0002, D6, D26).

## Requirements

### Requirement: Sessions start with a versioned hello
The first exchange SHALL be `hello`, carrying each side's protocol version range and capability set. The session SHALL use the highest common version and only capabilities both sides advertise. With no common version, the desktop SHALL show an incompatibility error naming both ranges.

#### Scenario: Compatible versions
- **WHEN** the desktop and the host advertise overlapping version ranges
- **THEN** the session uses the highest version in the overlap and the intersection of both capability sets

#### Scenario: No common version
- **WHEN** the version ranges do not overlap
- **THEN** the desktop shows an incompatibility error naming both ranges, and no other request is sent

#### Scenario: Request before hello
- **WHEN** a peer sends any request before `hello` has completed
- **THEN** the receiver answers with a protocol error and processes nothing else from that request

### Requirement: Capabilities gate methods
A peer SHALL reject a request whose method belongs to a capability that was not negotiated, with a method-not-available error. Release builds of the host SHALL not advertise test capabilities.

#### Scenario: Release host and a test method
- **WHEN** a release build of the host receives a test-unit or test-channel request
- **THEN** it answers method-not-available and starts nothing

#### Scenario: Test host advertises test capabilities
- **WHEN** a test build of the host completes `hello` with a desktop that requests test capabilities
- **THEN** the negotiated set includes them and their methods are served

### Requirement: Frames are bounded and channel-tagged
Every frame SHALL carry a length, a channel id and a kind, with a payload no larger than the maximum frame payload. Larger data SHALL be split across frames. A frame over the limit, or with an unknown kind, SHALL be a protocol violation that closes the connection with a visible error.

#### Scenario: Large output is split
- **WHEN** a sender has more data for a channel than the maximum frame payload
- **THEN** the data arrives as several frames each within the limit, and the receiver reassembles the exact bytes in order

#### Scenario: Oversized frame received
- **WHEN** a receiver reads a frame whose declared length exceeds the limit
- **THEN** it closes the connection, and the desktop shows *host lost* with a protocol-violation reason

### Requirement: Control frames are never queued behind bulk data
Each sender SHALL send a pending control frame before its next data frame, and SHALL take turns between data channels with data pending. A control message SHALL be delayed by at most one data frame per sender.

#### Scenario: Control round-trip under a saturating channel
- **WHEN** one test channel streams at full rate from the host and the desktop sends a control request
- **THEN** the response arrives within the control latency bound measured in the qualification test

#### Scenario: Control enqueued while bulk output is being written
- **WHEN** a control message is enqueued while a data frame is being written and more data frames are pending
- **THEN** at most one data frame of that sender precedes the control message's first frame on the wire

#### Scenario: Two busy data channels
- **WHEN** two test channels both have data pending
- **THEN** both receive frames, and neither waits for the other to drain

### Requirement: Data channels use per-channel credit
A sender SHALL send on a data channel no more bytes than the receiver has granted. A receiver SHALL keep reading the pipe into bounded per-channel queues. A consumer that stops reading SHALL stall only its own channel. Exceeding the granted credit SHALL be a protocol violation.

#### Scenario: One consumer stalls
- **WHEN** the desktop stops consuming one test channel while another test channel and control traffic continue
- **THEN** the stalled channel stops at its granted credit, the other channel keeps flowing, and control requests complete

#### Scenario: Stalled consumer resumes
- **WHEN** the stalled consumer starts reading again
- **THEN** the channel resumes and every byte arrives exactly once and in order

#### Scenario: Sender exceeds credit
- **WHEN** a peer sends more bytes on a channel than were granted
- **THEN** the receiver closes the connection with a protocol-violation reason

### Requirement: The host bounds memory for a slow desktop
The host SHALL cap open data channels and buffer at most the configured bound per channel and for pending control. An open beyond the cap SHALL be refused. On a data channel without credit, it SHALL stop reading its source. Pending control past its bound SHALL count as desktop lost.

#### Scenario: Desktop stops reading a channel
- **WHEN** a test channel's source produces data continuously and the desktop grants no credit
- **THEN** the host's buffered bytes for that channel stay within the per-channel bound

#### Scenario: Repeated channel opens
- **WHEN** the desktop keeps opening test channels without closing them
- **THEN** opens beyond the channel cap are refused with the reason `channel-cap`, and the host's total channel buffering stays within the cap times the per-channel bound

#### Scenario: Desktop stops reading the pipe entirely
- **WHEN** the desktop stops reading the pipe and the host's pending control exceeds its bound
- **THEN** the host terminates its units and exits, as for a lost connection

### Requirement: Each terminal has one data channel per direction
Opening a terminal SHALL give it two data channels: host-to-desktop for output and desktop-to-host for input, each under the existing per-channel credit. Both channel ids SHALL be allocated by the host and returned in the open result, so the two peers never choose the same id.

#### Scenario: Open a terminal
- **WHEN** the desktop opens a terminal and the launch succeeds
- **THEN** the result names a terminal id, an output channel id and an input channel id, each distinct from every other open channel

#### Scenario: Open several terminals at once
- **WHEN** the desktop sends several terminal open requests concurrently
- **THEN** every returned channel id is unique across all open channels, and no frame is delivered to the wrong terminal

#### Scenario: Channel limit reached
- **WHEN** a terminal open would exceed the connection's channel limit, including when only one of its two channels would fit
- **THEN** the open is refused with a channel-limit error, no shell is started, and existing channels are unaffected

### Requirement: No terminal channel traffic precedes the desktop's attach
The host SHALL send no data and no credit on a terminal's channels until the desktop has registered both channel ids and sent attach for that terminal. A terminal not attached within the attach timeout stated in the design SHALL be closed by the host, with its processes terminated.

#### Scenario: Open result and first credit arrive together
- **WHEN** the open result and the frames that follow attach arrive at the desktop in one read
- **THEN** the desktop has registered both channels before any frame for them is processed, and the connection stays open

#### Scenario: Desktop never attaches
- **WHEN** the desktop receives an open result and then sends no attach for that terminal
- **THEN** after the attach timeout the host terminates the terminal's process tree and frees its channel slots, and no process from it remains

### Requirement: Terminal control messages name the terminal
Resize, close and shell exit SHALL be control messages that name the terminal id. Resize and close requests for a terminal id that is unknown or already closed SHALL fail with an unknown-terminal error and change nothing.

#### Scenario: Resize a terminal
- **WHEN** the desktop sends resize with a terminal id, 120 columns and 40 rows
- **THEN** the host applies that size to that terminal's pseudo-terminal only

#### Scenario: Shell exits
- **WHEN** a terminal's shell prints a final line and exits with status 3
- **THEN** the desktop receives every output byte, including the final line, before an exit notification naming the terminal and status 3 that reports the output as complete, and the channels stay open until the desktop releases the terminal

#### Scenario: Output cannot be read to the end
- **WHEN** a shell exits but its pseudo-terminal does not reach end-of-output within the design's active read deadline
- **THEN** every byte already read is delivered, and the exit notification follows them and reports the output as incomplete

#### Scenario: Shell exits while the desktop grants no credit
- **WHEN** a shell exits while its output channel has no credit and output is queued in the host
- **THEN** no output is dropped, including bytes still unread in the pseudo-terminal while the host waits for credit, and the exit notification follows the last byte once credit returns and reports the output as complete

#### Scenario: Close is acknowledged before termination completes
- **WHEN** the desktop sends close for a terminal whose program ignores SIGTERM
- **THEN** the close is acknowledged within the control-latency bound, and an exit notification with reason `closed` follows once the process tree is terminated and its cleanup is confirmed within the design's overall settlement deadline, or a close-failed notification follows if cleanup cannot be confirmed by then

#### Scenario: Close an already closed terminal
- **WHEN** the desktop sends close for a terminal id whose shell has already exited and been closed
- **THEN** the request fails with unknown-terminal, and no other terminal is affected

#### Scenario: Invalid size
- **WHEN** the desktop sends resize with 0 columns or more rows than the stated maximum
- **THEN** the request fails with an invalid-size error, and the pseudo-terminal keeps its previous size

### Requirement: Terminal methods are capability-gated
Shell profile and terminal methods SHALL be available only when both peers advertise the terminal capability in `hello`. Without it they SHALL fail with `method-not-available`, and the rest of the session SHALL keep working.

#### Scenario: Both peers support terminals
- **WHEN** desktop and host both advertise the terminal capability
- **THEN** profile and terminal methods succeed

#### Scenario: Host without the capability
- **WHEN** a desktop that advertises the terminal capability connects to a host that does not
- **THEN** terminal methods fail with `method-not-available`, the Terminal launcher entry is disabled with that reason, and workbench methods keep working

### Requirement: Terminal control stays responsive under saturated output
With one terminal saturating its output channel and another terminal's consumer stalled, resize and close requests for any terminal SHALL be acknowledged within the control-latency bound stated in the design, termination SHALL complete within the overall settlement deadline, and output on other terminals SHALL keep flowing.

#### Scenario: Saturating and stalled terminals
- **WHEN** terminal A streams output continuously and terminal B's desktop consumer has stopped granting credit
- **THEN** resize and close requests for terminal C are each acknowledged within the stated bound, and output on terminal C keeps flowing

#### Scenario: Close the stalled terminal
- **WHEN** the user closes terminal B while its output channel has no credit
- **THEN** the close is acknowledged within the stated bound, B's process tree is terminated within the overall settlement deadline without waiting for credit, and A keeps streaming

### Requirement: Each agent session has one host-to-desktop event channel
Starting or continuing an agent session SHALL give it one host-to-desktop data channel carrying its transcript events in order, under the existing per-channel credit. The host SHALL allocate the channel id and return it in the result. The host SHALL send no frame on it until the desktop has attached the session.

#### Scenario: Start a session
- **WHEN** the desktop starts an agent session and the adapter creates it
- **THEN** the result names a Kumiko session id and an event channel id distinct from every other open channel

#### Scenario: Channel limit reached
- **WHEN** a start or continue would exceed the connection's channel limit
- **THEN** it is refused with a channel-limit error, no adapter is started, and existing channels are unaffected

#### Scenario: Desktop never attaches
- **WHEN** the desktop receives a start result and sends no attach for that session within the attach timeout
- **THEN** the host terminates the session's process tree, frees the channel, and keeps the saved record

### Requirement: Agent state, requests and results travel as control messages
Turn state changes, permission requests, Stop results and session exit SHALL be control messages naming the Kumiko session id, never data on the event channel. Prompt, Stop, permission reply and close for an unknown or closed session SHALL fail with an unknown-session error and change nothing.

#### Scenario: Permission request while the event channel is stalled
- **WHEN** a session's event channel has no credit, the host's event queue for it is below its bound, and the adapter raises a permission request
- **THEN** the desktop receives the request as a control notification, and its reply reaches the adapter

#### Scenario: Event queue full when a permission request is raised
- **WHEN** a session's event channel has no credit, its host event queue has reached its bound so the host has stopped reading the adapter's output, and the adapter writes a permission request
- **THEN** the request is not shown until the desktop consumes events again and then appears as a control notification; Stop sent meanwhile reports *Stop not confirmed* after the stop deadline unless consumption resumes first, and close is acknowledged within the control-latency bound and ends the session

#### Scenario: Reply to an answered request
- **WHEN** the desktop replies to a permission request that was already answered or cancelled
- **THEN** the reply fails with an unknown-request error and the adapter receives nothing

#### Scenario: Stop an unknown session
- **WHEN** the desktop sends Stop for a session id that was closed
- **THEN** the request fails with unknown-session, and no other session is affected

### Requirement: Agent methods are capability-gated
Runtime profile and agent session methods SHALL be available only when both peers advertise the `agent` capability in `hello`. Without it they SHALL fail with `method-not-available`, and the rest of the session SHALL keep working.

#### Scenario: Both peers support agents
- **WHEN** desktop and host both advertise the `agent` capability
- **THEN** runtime profile and agent methods succeed

#### Scenario: Host without the capability
- **WHEN** a desktop that advertises `agent` connects to a host that does not
- **THEN** agent methods fail with `method-not-available`, the **Claude Code** launcher entry is disabled with that reason, and terminal and workbench methods keep working

### Requirement: Agent control stays responsive under saturated output
With one terminal saturating its output channel and another channel's consumer stalled, Stop, permission replies and close for an agent session SHALL be acknowledged within the control-latency bound, and other channels SHALL keep flowing.

#### Scenario: Stop under saturation
- **WHEN** terminal A streams output continuously, session B's event channel has no credit, and the user presses Stop in session C
- **THEN** the Stop request is acknowledged within the control-latency bound, and C's event channel keeps flowing

#### Scenario: Permission reply under saturation
- **WHEN** terminal A streams output continuously and the user answers a permission request in session C
- **THEN** the reply is acknowledged within the control-latency bound and reaches C's adapter

### Requirement: Agent control carries the Kumiko tools status
The host SHALL include each live session's Kumiko tools status, and its reason when *unavailable*, in the start and Continue results and in the session's sequenced state messages. A status change SHALL take the next number in the session's state sequence. A desktop that does not know the field SHALL keep working.

#### Scenario: Status change reaches the desktop
- **WHEN** a session's first successful tool call happens
- **THEN** the desktop receives a state message for that session with the next sequence number and tools status `connected`

#### Scenario: Stale status message
- **WHEN** the desktop receives a state message whose sequence is lower than one it has already applied for that session
- **THEN** it ignores the message, including its tools status

#### Scenario: Older desktop
- **WHEN** a desktop that predates the field receives a state message carrying a tools status
- **THEN** it applies the turn state and ignores the extra field without error

### Requirement: Tool traffic never uses the desktop connection
Kumiko tool requests and results SHALL remain between the runtime and the host. Claude and Codex use the bridge and tool endpoint. OMP uses its private runtime stdio. Stalled desktop channels SHALL NOT delay another run's calls, and tool calls SHALL NOT delay desktop control. OMP frames behind a full event queue in their own session wait for normal event backpressure. Source: ADR 0002, ADR 0005 and ADR 0016.

#### Scenario: Tool call under saturated output
- **WHEN** a terminal saturates its output channel, another session's event channel has no credit, and session C calls `kumiko_session_info`
- **THEN** C's call is answered within the control-latency bound

#### Scenario: Busy tool clients do not delay Stop
- **WHEN** a client holds the per-connection maximum of in-flight tool calls and the user presses Stop in another session
- **THEN** Stop is acknowledged within the control-latency bound

#### Scenario: OMP tool request on a backpressured runtime pipe
- **WHEN** OMP sends a host tool request while the event queue of that same run is full
- **THEN** another session's Stop can be acknowledged while that queue is full. When credit resumes, OMP receives its tool result over private stdio without the tool request or result going through the desktop as tool traffic.

### Requirement: Lifecycle, activity and draft methods are capability-gated
`app/quit` and `app/previousExit` SHALL need the `lifecycle` capability, `terminal/activity` the `terminal` capability, and `agent/draftSave`, `agent/draftLoad`, `agent/draftReset` and the `agent/draftStoreReady` notification the `agent` capability, each advertised by both peers in `hello`. Without it they SHALL fail with `method-not-available` and the rest of the session SHALL keep working. Source: ADR 0002.

#### Scenario: Both peers support lifecycle
- **WHEN** desktop and host both advertise `lifecycle`
- **THEN** `app/quit` and `app/previousExit` succeed

#### Scenario: Host without lifecycle
- **WHEN** a desktop that advertises `lifecycle` connects to a host that does not
- **THEN** `app/previousExit` fails with `method-not-available`, no previous-exit notice is shown, and quitting still closes the connection and ends every unit

### Requirement: Activity and draft requests are bounded
`terminal/activity` SHALL name at most 64 terminals and be answered within the activity deadline; ids past the bound SHALL be refused `invalid-params`. A draft's encoded JSON string contents, UTF-8 and escaping counted, SHALL be at most 256 KiB, so a draft always fits a control message; a larger `agent/draftSave` SHALL be refused `draft-too-large`, and one past the total draft bound `draft-cap`. Under saturated output `terminal/activity` SHALL stay answered within the control-latency bound, and an `agent/draftSave`, whose answer waits for a durable commit, within the draft deadline. Control responsiveness under saturated output stays qualified by Stop and permission replies under "Agent control stays responsive under saturated output", which the draft deadline does not relax. Source: ADR 0002, ADR 0014, issue #25.

#### Scenario: Too many terminals
- **WHEN** the desktop sends `terminal/activity` naming 65 terminals
- **THEN** the host refuses it `invalid-params` and reads no process table

#### Scenario: Oversized draft
- **WHEN** the desktop sends `agent/draftSave` whose text encodes to one byte over 256 KiB of JSON string contents
- **THEN** the host refuses it `draft-too-large` and the stored draft is unchanged

#### Scenario: Unknown session
- **WHEN** the desktop sends `agent/draftSave` for a session id with no saved record
- **THEN** the host refuses it `unknown-session` and stores nothing

#### Scenario: Draft save under saturated output
- **WHEN** terminal A streams output continuously, session B's event channel has no credit, and the desktop saves session C's draft
- **THEN** the save is acknowledged with its revision within the draft deadline, and terminal A's output keeps arriving while it commits

### Requirement: Draft storage never delays control or cleanup
A stalled or failed draft store SHALL NOT delay reconciliation, Stop, permission replies or desktop-loss cleanup. A draft operation past the draft deadline, or arriving while the store is not responding or full, SHALL fail `draft-unavailable`. A `stale-revision` refusal SHALL carry the stored revision. The host SHALL send `agent/draftStoreReady` whenever the store becomes available again. Source: ADR 0002, D7.

#### Scenario: Draft store stalls at start
- **WHEN** the previous host was killed with a unit still running and the next host's draft store is held inside its open
- **THEN** the next host reconciles that unit and accepts launches as usual, and draft requests fail `draft-unavailable` within the draft deadline

#### Scenario: Draft commit stalls
- **WHEN** a draft save is held inside its commit and the user presses Stop in session B and answers a permission request in session C
- **THEN** both are acknowledged within the control-latency bound, and the save fails `draft-unavailable` within the draft deadline

#### Scenario: Desktop lost while a draft commit stalls
- **WHEN** a draft save is held inside its commit and the desktop is killed
- **THEN** the host ends every unit and exits within the desktop-loss bound

#### Scenario: Stale save reports the stored revision
- **WHEN** the desktop saves a draft at revision 3 and the stored revision is 500
- **THEN** the host refuses it `stale-revision` with stored revision 500 and the stored draft is unchanged

#### Scenario: Store answers again
- **WHEN** the draft store was not responding and its stuck operation returns
- **THEN** the host sends `agent/draftStoreReady`, and the next draft save is accepted

#### Scenario: Reset refused while storage works
- **WHEN** the draft store is open and working and the desktop sends `agent/draftReset`
- **THEN** the host refuses it `draft-store-in-use` and every stored draft is unchanged

#### Scenario: Second reset during a reset
- **WHEN** drafts are disabled, a first `agent/draftReset` is held while the host replaces the draft worker, and a second `agent/draftReset` arrives
- **THEN** the second is refused `draft-store-in-use`, exactly one new draft worker serves draft requests, and a draft save acknowledged after `agent/draftStoreReady` is still stored after a host restart

### Requirement: Native Codex additions require a compatible peer

Codex start and Continue SHALL require `agent` and `codex` from both peers. Steering, structured questions and attributed child events SHALL additionally require `agent-extensions-v1` from both peers. Without it Codex start/Continue SHALL be refused before spawn, while Claude and terminals remain usable. Source: ADR 0002 additive capability rule.

#### Scenario: Compatible peers

- **WHEN** both peers advertise agent, codex and agent-extensions-v1

- **THEN** Codex methods and attributed events are available subject to runtime claims

#### Scenario: Older desktop

- **WHEN** a desktop lacks agent-extensions-v1

- **THEN** Codex is disabled with the missing capability named and no native requests are hidden or automatically answered

### Requirement: Extended control is sequenced and scoped to the native run

Steering and question answers SHALL identify the Kumiko run and originating native turn or request. Questions and resolutions SHALL travel on priority control, carrying the root and child identity where applicable. Late replies and stale runs SHALL be refused without native writes. Text and options SHALL obey encoded control bounds.

#### Scenario: Answer the current question

- **WHEN** the desktop answers a current question in run R and turn T

- **THEN** exactly its native request receives the answer and sequenced resolution retires its controls

#### Scenario: Prior run sends a late answer

- **WHEN** an answer arrives after Continue has created a replacement run

- **THEN** it is refused as stale and the replacement run receives nothing

### Requirement: Child events retain attribution under bounded delivery

The event channel SHALL support additive root and child identities, a direct parent identity when known, and child lifecycle events. Child tools SHALL be keyed by child and native item identity, with order preserved per native stream. A root summary SHALL remain visible. OMP can open a read-only viewer; the Codex viewer remains deferred. Attribution overflow SHALL be reported as unavailable or incomplete, never silently reassigned.

#### Scenario: Two children use the same tool identifier

- **WHEN** children A and B both report native tool item X
- **THEN** their normalized identities remain distinct and each update changes only its own event

#### Scenario: Attribution capacity is exceeded

- **WHEN** more child identities arrive than the tracked-child bound
- **THEN** the root shows incomplete delegated activity, later control remains serviceable and no extra unbounded child map is retained

#### Scenario: OMP does not supply the direct parent

- **WHEN** the private OMP run supplies a child's identity but not its immediate parent's identity
- **THEN** child-aware peers carry the owning root and child identities, omit the unknown direct parent and do not infer a relationship from text or tool names; the parent chat shows only lifecycle rows for that child

### Requirement: Codex control keeps the shared responsiveness contract

Stop, approval replies, question answers and close SHALL use priority control and stay within the existing control acknowledgement bound under saturated terminal output or a stalled transcript consumer. Native operation completion SHALL remain separately observable and SHALL NOT be equated with control acknowledgement.

#### Scenario: Stop while Codex output is stalled

- **WHEN** the Codex transcript consumer has no credit and the user presses Stop

- **THEN** the control acknowledgement arrives within the existing bound and native completion or timeout is reported separately

#### Scenario: Stalled native input

- **WHEN** Codex stdin cannot admit an answer or Stop sequence

- **THEN** control returns busy without reporting the native operation as performed

### Requirement: Active native turn identity reaches the desktop

The host SHALL include the current run and native turn identity in sequenced Codex Running state before offering Steer. Missing or stale identity SHALL disable steering; the desktop SHALL NOT infer it from transcript text.

#### Scenario: Running turn identity published

- **WHEN** a Codex turn is admitted and its identity is known

- **THEN** the sequenced state exposes that run and turn for explicit steering

#### Scenario: Delayed prior-turn state

- **WHEN** the desktop receives a stale Running state for an earlier turn

- **THEN** it ignores that state and cannot steer the completed turn

### Requirement: Delegated activity is reported in sequenced state
The host SHALL publish a bounded delegated-activity summary in sequenced agent state, including active child count, waiting child requests and an incomplete flag. Close, quit and Stop availability SHALL use that control state, independent of transcript credit. An incomplete registry SHALL NOT imply that no child work exists.

#### Scenario: Child starts
- **WHEN** a known child starts work
- **THEN** sequenced state reports active delegated work and the root's close and exit predicates include it

#### Scenario: Child starts with no transcript credit
- **WHEN** the event channel has no credit and a child of an Idle root starts
- **THEN** sequenced state reports active delegated work and closing the pane asks for confirmation

### Requirement: OMP sessions require a compatible peer

OMP start SHALL require the `agent` and `omp` capabilities from both peers. Without them OMP start SHALL be refused before spawn with the missing capability named, while Claude, Codex and terminals remain usable. OMP Continue and child chat views SHALL require the additional `omp-history` capability from both peers. Source: ADR 0002 additive capability rule.

#### Scenario: Compatible peers

- **WHEN** both peers advertise agent and omp and the user starts an OMP profile
- **THEN** the start proceeds subject to the OMP runtime gates, and its state, events and results arrive through the shared agent channel and control messages

#### Scenario: Older desktop

- **WHEN** a desktop that lacks the omp capability asks the host to start an OMP profile
- **THEN** the start is refused before any OMP process or probe runs, naming the missing capability, and Claude and Codex starts on that connection are unaffected

#### Scenario: Older host

- **WHEN** the host does not advertise the omp capability
- **THEN** the desktop shows OMP launch disabled with the missing capability named and sends no OMP start

#### Scenario: A peer lacks the OMP history capability

- **WHEN** both peers advertise agent and omp but one does not advertise omp-history
- **THEN** OMP start and ordinary root controls remain usable, Continue and child chat viewing report unavailable on a desktop that supports them, and the host sends no OMP child event that the older peer cannot decode
- **AND** the host still reports known active child counts or incomplete activity through the existing delegated summary, so the older peer can warn about closing or quitting
- **AND** the host omits the OMP `historyUnconfirmed` field from `agent/records`, `agent/exited` and `agent/closeFailed`; containment results are unchanged.

### Requirement: Child history uses a run-scoped read and the parent event channel

The desktop SHALL request OMP child history by an opaque child reference bound to its parent run, never by a native path. History SHALL travel as bounded attributed events on the parent event channel, not as a control payload. The control result SHALL not claim that the history has arrived at the desktop.

#### Scenario: Read one child's history

- **WHEN** the user opens the view for a child on a compatible live root
- **THEN** the host sends the child-specific history or its unavailable reason without including an OMP path in any desktop message

#### Scenario: Request refers to another run

- **WHEN** a child history request is stale, belongs to a different root, or names a child never offered by the host
- **THEN** the host refuses the request without sending a native read or revealing another child's history

#### Scenario: Child transcript has no credit

- **WHEN** the parent event channel has no transcript credit during a child's history read
- **THEN** history waits on the bounded event channel, and the host continues handling control without calling the read delivered or completed on the desktop

### Requirement: Host text batches preserve ordered transcript boundaries

The host SHALL batch adjacent compatible streaming text deltas into existing transcript records, preserving text and attribution. Pending text SHALL count against the existing relay bound before native consumption advances. A tool, permission or turn event SHALL first flush earlier batched text into the ordered queue. Transcript delivery SHALL continue to use existing channel credit. Source: D60 and ADR 0012 decision 2.

#### Scenario: An ordered boundary flushes pending text

- **WHEN** successive compatible text deltas arrive before the scheduled flush is fired, followed by a tool, permission or turn boundary
- **THEN** the host enqueues a combined record with that exact text before the boundary; text after the boundary is not included in that record

#### Scenario: A batch reaches a limit or changes attribution

- **WHEN** adding a delta would exceed an encoded record or queue bound, or change the text kind or owning thread
- **THEN** the host does not combine incompatible text or exceed the existing bound, and the transcript retains admitted events in order with their original attribution and loss markers

#### Scenario: The run exits with pending admitted text

- **WHEN** the adapter exits unexpectedly after text was admitted but before its scheduled flush
- **THEN** the admitted text is included in the ordered drain, and the final record count names records the desktop can actually receive

### Requirement: Permission notifications can identify their ordered transcript position

When both peers negotiate `agent-stream-order`, `agent/permissionRequested` SHALL carry `afterEventCount`, the number of ordered data records admitted for that channel before the request. The position SHALL count toward the existing notification size limit and SHALL NOT gate receipt or response. Without mutual negotiation it SHALL be omitted without affecting permission control. Source: ADR 0002, D60 and owner decision on Itsaplan item 223 (`e6060`).

#### Scenario: Both peers negotiate permission positions

- **WHEN** a permission request is read after earlier text was admitted on a channel with `agent-stream-order` negotiated
- **THEN** its priority notification states the accepted record count after the batch is enqueued, and does not wait for those records to be delivered

#### Scenario: One peer does not support permission positions

- **WHEN** just one peer advertises `agent-stream-order` and the runtime asks permission
- **THEN** no position is sent, the request and its answer still use priority control, and starting or continuing the session does not require the extension

#### Scenario: Negotiated placement data is invalid

- **WHEN** a negotiated permission position is missing, malformed, negative, behind an earlier reported position on the attachment, or beyond the run's final event count
- **THEN** the desktop reports a transcript-order failure for that session without removing any still-valid permission from priority control; if the position cannot arrive before the channel is released, it retains the card once after the received text within the existing transcript limits

### Requirement: OMP approval and Stop progress without transcript credit

An OMP approval read with room in the host event queue SHALL be delivered on priority control; its answer and Stop SHALL NOT wait for transcript delivery. Control acknowledgements SHALL remain distinct from native outcomes. An unread native approval behind a full queue is subject to that run's backpressure. Source: ADR 0012 decision 2, ADR 0018 decision 4 and D60.

#### Scenario: No credit with room in the event queue

- **WHEN** OMP sends batched text followed by a supported approval with transcript credit withheld and host queue room, and the user answers and presses Stop
- **THEN** the approval arrives and its answer and Stop are acknowledged on control before any credit is granted, while the Stop outcome remains unreported until native evidence arrives; granting credit later delivers the earlier text in order

#### Scenario: Full queue before the native approval is read

- **WHEN** OMP has written an approval behind earlier output on its native stream and the host has stopped reading that stream at the event queue bound
- **THEN** no approval for the unread frame is invented; it can reach desktop control after that run can be read again; while the queue remains full and no credit is granted, Stop for that run is acknowledged on control and another session's control messages are still delivered

### Requirement: Project operations require a compatible host
The desktop and host SHALL negotiate protocol 5 only and require `projectFrame` for project operations. Discovery and local branch listing SHALL be read-only and paged within the control limit. Replies SHALL identify their check generation. The host SHALL accept only a current verified target, never arbitrary Git options or an executable supplied by the desktop. Source: D56, ADR 0002.

#### Scenario: Discovery spans replies
- **WHEN** 300 worktree records with 4 KiB paths exceed one control reply
- **THEN** the desktop can read every row of the same generation across bounded replies while unrelated control requests still complete

#### Scenario: Stale or incompatible peer
- **WHEN** the peer speaks only version 4, lacks the capability or presents a stale discovery handle
- **THEN** negotiation or the operation fails explicitly before any project mutation and a stale page cannot alter the current tree

### Requirement: Project mutations report their actual outcome
Open, create and forget SHALL be distinct requests. A refusal SHALL identify its cause. Creation SHALL distinguish a verified open from an uncertain write or a checkout created but not opened. Forget SHALL compare the expected membership and saved revision before deleting anything. Source: ADR 0003, ADR 0021.

#### Scenario: Preferences load separately
- **WHEN** a full workbench reply leaves no space for panel preferences
- **THEN** a separate revision-matched preference read restores them without holding back another layout, and a mismatched revision forces a fresh load before saving

#### Scenario: Verified open
- **WHEN** the host verifies and saves a new worktree
- **THEN** the reply identifies its saved folder and checkout, not just a successful subprocess exit

#### Scenario: Stale removal
- **WHEN** another saved folder has joined the project or the saved revision changed since the removal decision
- **THEN** the host refuses the stale request and retains all rows

#### Scenario: Lost creation result
- **WHEN** the connection breaks after creation was requested but before a reply
- **THEN** the desktop reports an unknown result and does not resend creation on reconnect

### Requirement: Panel widths travel beside the workbench save
`workbench/save` SHALL accept an optional `panelWidths` object with optional `sidebar` and `sessions` numbers, and `project/preferences` SHALL return them. Each number MUST be finite and above 0, with no other keys; else the save is refused as invalid parameters. The field SHALL count against neither the workbench snapshot bound nor the 16 KiB hidden-panel allowance. The protocol stays at 3; a peer without `panelWidths` keeps working, without saved widths. Source: ADR 0022, ADR 0024.

#### Scenario: Widths round trip
- **WHEN** the desktop saves with `panelWidths` `{"sidebar": 360, "sessions": 420}` and then reads preferences for the new revision
- **THEN** the preference result carries the same two widths

#### Scenario: Widths beside a full hidden-panel list
- **WHEN** a `workbench/save` request carries a hidden-panel list of exactly 16 KiB and `panelWidths` with both widths at the largest finite value
- **THEN** the request decodes, both widths are kept, and the hidden-panel list is not refused for its size

#### Scenario: Malformed widths
- **WHEN** a save carries `panelWidths` with a string, a negative number or an unknown key
- **THEN** the host answers invalid parameters and stores nothing from that save

#### Scenario: Older desktop
- **WHEN** a desktop built before this change saves without `panelWidths` and reads preferences
- **THEN** the save succeeds, the stored widths are unchanged, and the desktop ignores the field in the preference result

### Requirement: Runtime profile changes answer with the current list

Saving, removing, resetting a profile, setting a default and setting the all-agents level SHALL each run as one store transaction. It SHALL make the change, build the full runtime list from its own reads, check that it fits one control message, and only then commit. The answer SHALL be that list. A refusal SHALL mean that nothing was committed. A retried save SHALL keep the form's profile id.

#### Scenario: Save answers with the list

- **WHEN** the desktop saves `claude-long`
- **THEN** the answer holds the list with `claude-long` in it and a generation greater than the list before

#### Scenario: Refused change

- **WHEN** the host refuses a save because an argument sets Permissions
- **THEN** the error names the argument and field, and the next list has the same generation and content as before

#### Scenario: List cannot be built after the change

- **WHEN** a save would make the encoded list exceed one control message
- **THEN** the save is refused, the profile is not stored, and the generation is unchanged

#### Scenario: Retried save keeps the profile identity

- **WHEN** the connection is lost after a save was sent, and the user saves the same form again after reconnecting
- **THEN** one profile with the form's id is stored, holding the form's values

### Requirement: Every runtime list carries a generation

Every runtime list SHALL carry a generation that the host raises with every committed change to the list in this host run, including a list request that writes a default and a change in reported models. The desktop SHALL show a list only when its generation is at least the shown one, and a failed list request SHALL leave the shown list in place.

#### Scenario: Older list arrives late

- **WHEN** the desktop has shown the list of generation 8 and then receives the answer to an earlier list request with generation 7
- **THEN** the desktop keeps showing generation 8

#### Scenario: Failed list request keeps the shown list

- **WHEN** the desktop shows generation 8 and a later list request fails
- **THEN** the desktop still shows generation 8, with the error beside it

#### Scenario: Model report raises the generation

- **WHEN** a Claude Code session reports a model list different from the one held, and the desktop then lists
- **THEN** the list carries the new models and a generation greater than the one before the report

### Requirement: The runtime list reports what each profile will run with

The list SHALL report each profile's effective level, any level it replaces, model, effort and how they are applied. If Kumiko does not apply settings, it SHALL report why, with no level. It SHALL report managed arguments once per flag with field and count, tell whether each built-in is edited, and report edits kept for undetected built-ins separately. The whole list SHALL fit one control message, including every per-entry field.

#### Scenario: Largest list

- **WHEN** 64 user profiles of the maximum encoded size with strings that need escaping, stored before this version with every OMP managed argument, three built-ins at their composed size limit with 4 KiB detected paths, and the largest model lists are listed
- **THEN** the encoded list is within the 1 MiB control message limit, and the desktop decodes every profile in it

#### Scenario: One flag repeated with different values

- **WHEN** an OMP profile stored before this version holds `--approval-mode=never` and later `--approval-mode=always-ask`
- **THEN** the list reports `--approval-mode` once, with a count of two and no lossless conversion

### Requirement: Each profile carries a fingerprint of its launch

Each listed profile SHALL carry a fingerprint of its resolved launch inputs: executable, complete arguments, environment and, when Kumiko applies settings, the native settings it passes. Unapplied settings, the requested level when it resolves to an equivalent native mode, and the stored profile revision SHALL NOT change the fingerprint. A **Start anyway** run SHALL fingerprint the launch without Kumiko's settings.

#### Scenario: Inherited level changes the fingerprint

- **WHEN** an OMP profile follows the all-agents level and the level changes from Full access to Ask
- **THEN** the profile's fingerprint in the next list differs from the one before, while a profile that sets its own level keeps its fingerprint

#### Scenario: Same native mode keeps the fingerprint

- **WHEN** an OMP profile follows the all-agents level and the level changes from Accept edits to Approve for me
- **THEN** its fingerprint is unchanged, and the list reports Accept edits used in place of Approve for me

#### Scenario: Codex fingerprint ignores the level

- **WHEN** the all-agents level changes and Kumiko does not apply Codex settings
- **THEN** the Codex built-in's fingerprint is unchanged, and the list reports its settings as not applied

#### Scenario: Start anyway fingerprints the launch without settings

- **WHEN** a Claude Code session starts with **Start anyway** on an adapter not qualified for settings
- **THEN** its settings event reports Kumiko's settings as not applied, with a fingerprint over the executable, arguments and environment only

### Requirement: Each run reports its applied settings once on its event channel

For each start and Continue, the host SHALL put exactly one settings event on that run's event channel after the desktop attaches: level, model and effort, each with how it is applied, and the run's fingerprint; or that Kumiko's settings were not applied and why. Its delivery SHALL NOT hold back control messages, so the ready state may arrive first. A session that fails while applying settings SHALL report the failure in place of the settings.

#### Scenario: Ready arrives first

- **WHEN** a Claude Code session's settings are confirmed, and the desktop receives the ready state while the settings event still waits for event-channel credit
- **THEN** the desktop accepts no prompt until it has processed that settings event, and then accepts one

#### Scenario: Desktop attaches late

- **WHEN** the desktop attaches to a new Claude Code session only after receiving the start answer
- **THEN** the settings are applied after the attach, and the chat shows the applied settings exactly once

#### Scenario: Failure while applying

- **WHEN** the adapter refuses the effort during a start
- **THEN** the desktop receives the failure naming the effort, and no applied settings or ready state for that session

#### Scenario: Two runs of one saved chat

- **WHEN** a saved chat is continued, stopped and continued again
- **THEN** each run's chat line comes from that run's own event channel, and the first run's settings are never shown for the second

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
