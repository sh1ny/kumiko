# Design

## Triage

| Trigger | Applies? | Evidence |
|---|---|---|
| T1 Components | No | The existing integration test, host and scripted runtime stay in place; only the test's observer changes. |
| T2 State | No | No persisted state or cache change. A test-local completion joins two observations. |
| T3 Concurrency | Yes | Idle and replay end arrive over different streams, with independent delivery. |
| T4 Boundaries | Yes | Add an optional observer to the shared test-harness attach helper. The host protocol is unchanged. |
| T5 Volume | No | The input remains 84 fixed pages of 50 items; the observer adds no history buffer. |
| T6 Risk | No | The test uses an isolated fixture profile. No production or qualification change. |

TIER: FULL

## Context

- `packages/host/test/it/codex_test.dart:1635-1660` supplies 84 pages and waits for Idle for eight seconds, then polls for replay end. Lines 1661–1672 check all 4,200 events, the loss notice and the saved row, then close the peer.
- Continue reuses the original run's session ID. The restore helper waits for the original run's `closed` exit, releases it, creates the continued peer, checks duplicate Continue, then attaches (`packages/host/test/it/codex_test.dart:1087-1112`, `packages/host/test/it/support/agent_support.dart:117-131`). `AgentPeer` records `agent/` notifications from construction and installs its data listener before the attach request, granting credit after the reply (`packages/host/test/it/support/agent_support.dart:42-45,71-85`).
- Restoration starts at attach (`packages/host/lib/src/agent/agent_service.dart:1701-1707`; ADR 0012, decision 3). The host queues replay end before publishing Idle (`packages/host/lib/src/agent/agent_service.dart:1743-1765`), but [ADR 0012, decision 2](../../../docs/adr/0012-agent-session-transport-and-qualification.md) allows control to arrive before trailing transcript data.
- A later control-stream listener sees only live notifications and can cancel independently (`packages/host_protocol/lib/src/launcher.dart:250-285`). The test registers it between release and attach, not on the original run.
- The host's existing 60-second active history deadline stays in force. It pauses while deliveries are consumed (`packages/host/lib/src/agent/runtime_driver.dart:941-967`); expiry follows the resume-unavailable path (`packages/host/lib/src/agent/runtime_driver.dart:947-950,1116-1119`; the equivalent exit is checked in `packages/host/test/it/codex_test.dart:1691-1697`).

## Decisions

### D1: Join the actual completion events

- **Choice:** For this one test, register observers before attach. Complete only after `agent/state` for the continued session reports `idle` and its event channel delivers `{kind: replay, phase: end}`. Remove both polling waits without a replacement timer. The package's existing three-minute test timeout (`packages/host/dart_test.yaml`) is the outer hang guard; the existing close path is unchanged.
- **Rejected:** Increase the existing deadline, which still treats worker speed as correctness; or use only Idle, which cannot establish that the desktop has consumed the full transcript.
- **Reversal cost:** low.
- **Important:** no; only the test's synchronization changes.
- **Chosen by:** user.

### D2: Keep the synchronization local to the paged test

- **Choice:** Provide an optional callback on `AgentPeer.attach` after each decoded event is appended. Let the local restore helper take an optional attach function, with its existing attach path as the default. The paged case owns the two-event join and its own temporary control listener. Other callers retain the existing attach behavior.
- **Rejected:** Rewrite `AgentPeer.wait` or introduce a generic event bus. This case does not need other tests to change, and the existing data subscriber can expose the decoded event without adding another decoder or buffer.
- **Reversal cost:** low.
- **Important:** no; no new production interface or shared wait policy.
- **Chosen by:** agent.

### Decision summary

| # | Decision | Choice | Rejected | Reversal cost | Important | Chosen by |
|---|---|---|---|---|---|---|
| S1 | Scope | Separate test PR from main | Add to upgrade after archive | Low | No | User |
| D1 | Completion | Idle and replay end under one hang guard | Raise deadline or wait only for Idle | Low | No | User |
| D2 | Placement | Test-local join using the existing consumers | Rewrite waits or add an event bus | Low | No | Agent |

## Assumptions

None.

## Carried constraints

- **C1:** The paged-history test still exercises the host's real 60-second active history deadline. ADR 0017's timing risk remains until that deadline can be controlled in tests. Kind: deliberate gap. Destination: `doc comment: packages/host/test/it/codex_test.dart nativeCases`.

## Diagrams (FULL)

T3 — both observations are required; either may reach the test first.

```mermaid
sequenceDiagram
    participant T as Paged history test
    participant H as Host
    T->>T: Register control and transcript observers
    T->>H: Attach and grant credit
    par Transcript delivery
        H-->>T: Replay end
    and Control delivery
        H-->>T: Idle for saved session
    end
    T->>T: Check count, loss notice and saved row
```

T4 — the new callback is downstream of the existing transcript collector.

```mermaid
flowchart LR
    C[Host notifications] --> J[Test-local join]
    D[AgentPeer decoded transcript] --> B[Existing event list]
    B --> O[Optional append observer]
    O --> J
    J --> A[Existing assertions]
```

## State & Ownership (FULL)

| State | Owner | Lifetime | Invalidation / rebuild | Authoritative copy |
|---|---|---|---|---|
| Idle and replay-end observations | Paged test's completion callbacks | One restore attempt | Fresh for this peer, abandoned on teardown | Matching received messages |
| Parsed events and saved test row | Existing `AgentPeer` event collector and restore helper | One test | Existing cleanup | Event list and isolated SQLite row |

## Failure & Visibility (FULL)

| Component | Failure | Recovery | Retry safe? | Who finds out |
|---|---|---|---|---|
| Attach or control | Attach fails, matching session exits before both observations, or notification stream closes | Fail with the error or exit rather than waiting for time alone | No retry | Integration test output |
| Data observation | Marker never arrives, or Idle never arrives while streams stay open | Outer hang guard fails; teardown cancels the control listener and releases the attached peer | No retry | Integration test output |
| Assertions | Replay count, notice or stored row differs | Fail the same assertion as before | No retry | Integration test output |

## Resource Bounds (FULL)

| Resource | Bound | At the bound | Timeout | At 10x / 100x |
|---|---|---|---|---|
| Added wait state | One control subscription, one optional callback, two flags, one completion future | Complete once; ignore later matching events; cancel the temporary subscription on completion or teardown | One outer test hang guard | Constant; no added transcript storage |
| Existing transcript and fixture | Unchanged 84 pages of 50 items, one real Continue | Existing test asserts exact count; host retains its existing caps and active deadline | No production timeout change | Outside this fixed fixture; the real history limits are unchanged |

## Flow & State Gaps (FULL)

- Register the temporary control listener inside the attach function passed to `restore`, after the original run's `closed` event and release, and before `agent/attach`. This timing and the saved ID together scope the listener to the continued run. The transcript observer sees only the continued peer's channel and runs after append.
- Wait for attach itself and both observations, independently of arrival order. A matching exit or control-stream closure before convergence records a failure outcome; a callback must not produce an unhandled future error if attach also fails. Cancel the listener in `finally` and propagate an attach failure unchanged. Register the same cancellation with test teardown as a backstop; its LIFO ordering cancels this listener before the desktop's teardown closes the stream.
- No fixture restarts or replay retries. The original close, duplicate Continue check, credit grants, and the final close remain unchanged.

## Mechanism Ledger (FULL)

| Mechanism | Built? | Why | Evidence that would change the call |
|---|---|---|---|
| Two-event join | Yes | Either observation alone can let the test inspect an incomplete restoration. | A single protocol acknowledgement of both delivery and Idle, not present here. |
| Per-stage deadlines, sleep or retries | No | They hide slow workers or real hangs instead of checking protocol outcomes. | None for this correctness test. |
| Generalized waiting API or fresh history buffer | No | The existing subscriptions and event list already cover this fixture. | A separate change with several callers needing the same join. |

## Risks / Trade-offs

- Fast events are easy to miss if listeners are installed after attach. Install first and verify on the real fixture.
- The isolated test can prove it observes real messages and keeps assertions, not that it reproduced a noisy hosted runner. The required Windows CI run remains the cross-check.
- A slow runner can still exhaust the host's real history deadline. The test reports the continued peer's `agent/exited` outcome instead of waiting for the hang guard. Making the production deadline controllable in tests is outside this test-only change (C1).

## ADRs

- **In force, constraining this change:** ADR 0012 (separate control and transcript), ADR 0015 (bounded Codex recovery), ADR 0017 (events and one hang guard, no elapsed-time gates).
- **To record during apply:** none.
