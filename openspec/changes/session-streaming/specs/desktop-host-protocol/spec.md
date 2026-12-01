# Desktop-host protocol delta

## ADDED Requirements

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
