# Design

## Triage

| Trigger | Applies? | Evidence |
|---|---|---|
| T1 Components | No | The real host and fixture stay in place; only the test observer changes. |
| T2 State | No | No persistent state, cache or product state-machine change. |
| T3 Concurrency | Yes | Stop acknowledgement, result, state and fixture report are separate observations. |
| T4 Boundaries | No | No RPC, production interface or shared harness change. |
| T5 Volume | No | Fixed fixture cases and a short-lived observer, with no accumulated history added by the fix. |
| T6 Risk | No | Tests only, using isolated fixtures. |

TIER: FULL

## Context

- `_settleNativeStop` publishes the result and then publishes `idle` (`packages/host/lib/src/agent/agent_session.dart:252-278`). Both travel as separate control notifications (ADR 0012, decision 2). ADR 0015, decision 6 defines the aggregate outcomes.
- The native-child, root-and-child and auth-required-root fixtures read the last state as soon as the Stop result arrives (`packages/host/test/it/codex_test.dart:367-380,430-446,4283-4291`). The native-child fixture waits for the root's turn end before stopping the child. `AgentSession._finish` can send that turn end before its `idle` publication (`packages/host/lib/src/agent/agent_session.dart:710-737`).
- For the two root-and-child fixtures, the native terminal callback can settle Stop before `_finish` publishes the root's `agent/turnEnded`. The callback runs before the driver's completion (`packages/host/lib/src/agent/runtime_driver.dart:1493-1499,1842-1846`), and `_finish` awaits transcript enqueue before clearing the active turn and publishing turn end (`packages/host/lib/src/agent/agent_session.dart:649-650,691-692,710-735`). `checkCanPrompt` rejects a new prompt while that turn is active (`packages/host/lib/src/agent/agent_session.dart:317-325`).
- `AgentPeer.wait` polls a recorded list that can contain an older event (`packages/host/test/it/support/agent_support.dart:92-107`). `AgentPeer` subscribes on construction (`packages/host/test/it/support/agent_support.dart:41-45`), so the test observer joins as a later listener and sees only live control notifications (`packages/host_protocol/lib/src/launcher.dart:250-285`). The package's existing test hang guard is three minutes (`packages/host/dart_test.yaml:1`).
- The existing test-host option `KUMIKO_TEST_AGENT_STOP_HELD=1` holds the Stop deadline (`packages/host/lib/src/test_hooks/test_hooks.dart:66-67,102-104,197,538-544`). Without it, the deadline emits `notConfirmed` if Stop has not settled (`packages/host/lib/src/agent/agent_session.dart:1367-1390`). The fixture appends and flushes a `received` report before dispatching each request, including unsupported interrupts (`packages/host/lib/src/test_hooks/codex_agent_fixture.dart:15-19,298,519-531`). The report reader skips incomplete lines (`packages/host/test/it/support/agent_support.dart:170-177`).

## Decisions

### D1: Observe the ordered Stop notifications

- **Choice:** Arm a session-scoped control listener before sending Stop. The first `stopping` state establishes the Stop sequence. Ignore state before that marker or with an older sequence, including trailing idle from the root's completed turn in the child-only fixture. Check the expected Stop result and then `idle` with a sequence above the marker. In the aggregate and auth-required fixtures, also consume the root's `agent/turnEnded` in either order relative to that pair. Check the auth error on that event. Start the follow-up prompt and its listener only after all three observations; the listener is armed before the prompt and waits for its own turn end. Use the existing held-deadline option in confirmed fixtures so a slow delivery cannot turn a fixture completion into an unconfirmed outcome.
- For an unsupported child, use the same control observer to check `notConfirmed`, `late != true` and that the newest state at or above the Stop sequence is `stopping` when the result arrives. Do not wait for idle. D3 independently observes the interrupt receipt before the target assertion.
- **Rejected:** Poll the snapshot or increase a timeout. Neither verifies the order of the two notifications; a broad search for idle can also match startup idle.
- **Reversal cost:** low.
- **Important:** no; only test synchronization changes.
- **Chosen by:** user for waiting on the event; test-local wiring by agent.

### D2: Keep other timing mechanisms out of this change

- **Choice:** Keep the new observer local to `codex_test.dart`. Record the host integration audit in `evidence/1.1.md`: cases that wait, cases whose fixture cannot settle, and races left outside this change, including the root-close test that reads `idle` after a turn-end event.
- **Rejected:** Rewrite the shared `AgentPeer.wait`, or change how Stop deadlines are driven across all fixtures. Those changes affect unrelated tests and need independent scope.
- **Reversal cost:** low.
- **Important:** no; no shared API change.
- **Chosen by:** agent.

### D3: Wait for the unsupported interrupt receipt

- **Choice:** Before sending unsupported Stop, subscribe to changes in the fixture report's directory, then check for a complete `turn/interrupt` report record. If it is not present, check again only on filesystem events. The initial check covers a receipt that already exists. The event is a wakeup, not evidence by itself: find the actual record before asserting the target. Join the receipt with the independently observed Stop result. Use [Dart's directory watch](https://api.dart.dev/dart-io/FileSystemEntity/watch.html) on all platforms, since Windows only supports directory watches and macOS can coalesce or reorder events. Cancel the subscription before closing the session and in teardown. Use the existing package hang guard, not a shorter wait for `notConfirmed` or for the file.
- **Rejected:** Wait for the host's broadly worded interruption notice. The native acknowledgement timer can expire before receipt (`packages/host/lib/src/agent/codex/codex_client.dart:225-247,257-269`), and its timeout produces the same notice prefix as a native refusal (`packages/host/lib/src/agent/runtime_driver.dart:2234-2245`, `packages/host/lib/src/agent/agent_session.dart:1268-1279`). Waiting for the exact refusal still depends on the reply reaching the host before that timer expires.
- **Registration on macOS:** In the pinned Dart 3.14.0 SDK, the [listener callback](https://github.com/dart-lang/sdk/blob/3.14.0/sdk/lib/_internal/vm/bin/file_patch.dart#L345-L373) calls [`_startWatching`](https://github.com/dart-lang/sdk/blob/3.14.0/sdk/lib/_internal/vm/bin/file_patch.dart#L514-L524) on the same stack. The [native entry point](https://github.com/dart-lang/sdk/blob/3.14.0/runtime/bin/file_system_watcher.cc#L32-L45) calls `WatchPath` before returning, and the [macOS implementation](https://github.com/dart-lang/sdk/blob/3.14.0/runtime/bin/file_system_watcher_macos.cc#L124-L143) starts the FSEvents stream and flushes it synchronously. Event dispatch is asynchronous; registration is not. Keep the listener before the initial report read and Stop. No sentinel or delay is needed.
- **Reversal cost:** low.
- **Important:** no; test synchronization only.
- **Chosen by:** agent. The owner asked to fix the receipt race in item 257.

### Decision summary

| # | Decision | Choice | Rejected | Reversal cost | Important | Chosen by |
|---|---|---|---|---|---|---|
| S1 | Scope | Test-only fix | Change host notifications | Low | No | User |
| D1 | Completion | Observe ordered, session-scoped notifications | Poll a snapshot or raise a deadline | Low | No | User |
| D2 | Placement | Codex tests only, list adjacent cases | Rewrite the shared harness or deadline fixtures | Low | No | Agent |
| D3 | Unsupported interrupt receipt | Observe the fixture report under a directory watch | Treat a host notice or deadline as receipt | Low | No | Agent |

## Assumptions

None.

## Carried constraints

- **C1:** A Stop result and post-Stop `idle` are separate control messages. Arm before Stop and require `idle` with a sequence above Stop's `stopping` state. When Stop addresses the root, observe its turn end as well before sending another prompt. Kind: invariant. Destination: `doc comment: packages/host/test/it/codex_test.dart _stopAndObserve`.

## Diagrams (FULL)

```mermaid
sequenceDiagram
    participant T as Integration test
    participant H as Execution host
    T->>T: Start live observation after first-turn readiness
    opt Unsupported child
        T->>T: Start directory watch, then look for interrupt receipt
    end
    T->>H: Request Stop
    H-->>T: Stopping with sequence
    alt Confirmed Stop
        par Stop completion
            H-->>T: Stop result
            H-->>T: Idle with newer sequence
        and When the root was active
            H-->>T: Root turn end
        end
        opt Follow-up prompt
            T->>H: Send prompt to the same session
            H-->>T: Follow-up turn end
        end
    else Unsupported child
        par Stop outcome
            H-->>T: notConfirmed while stopping
        and Fixture receipt
            T->>T: Confirm complete receipt on a filesystem event
        end
        T->>T: Assert the interrupt target
    end
```

## State & Ownership (FULL)

| State | Owner | Lifetime | Invalidation / rebuild | Authoritative copy |
|---|---|---|---|---|
| Stop observation | Test-local control listener | One Stop | Cancel on completion and teardown | Notifications for the fixture's session ID |
| Follow-up completion | Test-local control listener | One prompt | Cancel on completion and teardown | Next turn end for that session |
| Interrupt receipt | Codex fixture writes the report; the unsupported test observes it | One unsupported Stop | Cancel directory watch when the record is found and on teardown | Complete `received` record in the report |

## Failure & Visibility (FULL)

| Component | Failure | Recovery | Retry safe? | Who finds out |
|---|---|---|---|---|
| RPC or event observer | RPC failure, a result before `stopping`, a second result during observation, post-Stop `idle` before the result, wrong outcome, `agent/exited`, `agent/closeFailed`, or a closed stream | Fail with the RPC error or notification and cancel the listener | No retry | Test runner |
| Event observer | Expected event never arrives while the stream stays open | Existing package hang guard fails the test; teardown cancels | No retry | Test runner |
| Directory watcher | Watch fails or closes before the report record arrives | Fail with the watch error or missing-receipt message | No retry | Test runner |

## Resource Bounds (FULL)

| Resource | Bound | At the bound | Timeout | At 10x / 100x |
|---|---|---|---|---|
| Matching notifications | Retain the Stop marker, one result and, when needed, one root turn end. The follow-up retains one turn end. | Cancel when the required events arrive | Existing package hang guard | Allow repeated `stopping`, cancellation notifications and the first turn end. Ignore unrelated notifications without retaining them. |
| Receipt watch | One subscription to the isolated fixture directory; no retained event list | Check the complete report on each wakeup; cancel after receipt | Existing package hang guard | Coalesced changes still cause a fresh report read |

## Flow & State Gaps (FULL)

- A result before the Stop acknowledgement returns is still observed. The result precedes the post-Stop `idle`, but the root turn end in either root-and-child fixture can arrive before, between, or after them.
- Consume the root's first turn end before arming the follow-up listener so it cannot count as the second turn's end. Keep the fixture assertions for interrupt targets and session reuse.
- The unsupported Stop result does not order the fixture report. Read it once after subscribing and again on filesystem events so receipt can precede or follow the result.

## Mechanism Ledger (FULL)

| Mechanism | Built? | Why | Evidence that would change the call |
|---|---|---|---|
| Short-lived, session-filtered listener | Yes | The CI failure shows that a result notification does not make the idle event visible yet | None within this test-only change |
| Directory watcher for the unsupported receipt | Yes | Neither Stop result nor host notice proves that the native fixture recorded the interrupt | An explicit fixture receipt signal would replace it |
| New clock, production protocol change, or shared buffering | No | Not needed to observe delivered events; existing product behavior is correct | A separate defect in the Stop contract or broader test-harness change |

## Risks / Trade-offs

- The unsupported branch still exercises the host's existing live `notConfirmed` deadline. The report assertion does not depend on that deadline covering fixture I/O. List this branch and the other late-outcome tests in the audit without changing their timers.

## ADRs

- **In force, constraining this change:** ADR 0012 decision 2 (separate control notifications), ADR 0015 decision 6 (Codex Stop aggregation), ADR 0017 decisions 1–3 (event ordering, injected deadlines and hang guards). The unsupported branch removes its 14-second observer limit and no longer relies on deadline expiry to prove report receipt. It retains the host's live 10-second Stop deadline because the test host can hold but cannot explicitly fire it. Record this remaining decision-2 gap in `evidence/1.1.md` under the ADR's #28 timing audit.
- **To record during apply:** none.
