# Review

## Metadata

- **Change:** `agent-transcript-structure`
- **Round:** 9
- **Tier:** FULL
- **Scope:** The round 8 fixes: C1, C2 and M1–M3.
- **Reviewer:** OpenAI Codex

## Findings

### Critical (blocking)

**C1. Re-encoding mapped records can reject valid OMP child events.**

`packages/host/lib/src/agent/desktop_ids.dart:123-134` calls `AgentEvent.fromJson` twice without `allowOmpChildEvents: true`: first when decoding a candidate `TranscriptLine`, then when rebuilding the mapped event.

`packages/host_protocol/lib/src/agent_events.dart:155-192` defaults that argument to `false`. A valid OMP child event can omit `parentThreadId` and carry a `viewToken`. The default decoder rejects both cases.

The first decode happens before the mapper establishes whether an identity actually needs substitution. Consequently, even an OMP child-history record containing ordinary text such as `redacted-example` can trigger the failure: `_mayHoldId` finds the reserved prefix anywhere in the encoded record.

The existing OMP presentation-redaction path correctly enables child decoding at `omp_driver.dart:871`. The new identity-mapping path must preserve the same event semantics.

The event-kind test in `desktop_ids_test.dart` does not exercise this case. It supplies all three thread identities and no view token.

### Moderate

**M1. The boundary test does not verify the required loss markers.**

`packages/host/test/agent/desktop_ids_test.dart`, in `a short redacted- id at the bound stays within it`, checks the final size, successful decoding and mapped identity.

The amended protocol also requires content cuts to retain their loss markers. The test would pass if the mapper silently discarded content without reporting the omission.

The production encoder appears to preserve those markers through its existing selection logic in `agent_events.dart:605-642`. Assert the observable result in the new boundary test.

**M2. Notification coverage still does not establish that production senders use the common path.**

The production change is correct: `agent_service.dart:512-513` contains the common notification sender, `_notify` delegates to it, and `agentDraftStoreReady` now uses `_send` at line 2070. I found no remaining direct agent notification bypass.

However, `desktop_ids_test.dart` still omits `agentDraftStoreReady` from its manually assembled notification collection. More importantly, that collection exercises `DesktopIds.json` directly rather than the production sending boundary. Reintroducing the bypass would leave these tests green.

This is a remaining verification gap from round 8, not a current disclosure.

### Suggestions

- **Round 8 C1 is resolved for the originating run.** The mapper captures the run's grant at `agent_service.dart:1676`, before registration and relay wiring. `_secretsFor(grant)` retains its own secret independently of the revoked-secret queue. The new drain test uses zero retained revoked secrets and withholds desktop credit until native exit.
- **Round 8 C2 is resolved for ordinary tool events.** `TranscriptRecord.project` reapplies the encoder's selection against the mapped event. Native identity admission remains separate and precedes substitution. Preserve this approach when fixing OMP decoding.
- **Round 8 M1 is resolved.** Per-run reverse mappings have no eviction cap, while transcript-only stand-ins are not retained. The 5000-stand-in test covers the previous eviction failure. The Codex integration test separately exercises a real question answer.
- **Round 8 M3 is resolved.** The amended changed-region requirement explicitly governs every preview rule and line count, including running and failed calls. The running-edit test verifies both the selected four lines and the five-line changed-region count. The amended display and protocol requirements agree with D10 on the reviewed points.

## Verdict

VERDICT: REVISE

## Required Changes

1. Preserve valid OMP child-event semantics in both decoding steps of `DesktopIds.record`. Test a child-history event with a view token, no parent identity, and a reserved-prefix occurrence in presentation text, as well as a child event requiring identity substitution.
2. Extend the event-bound test to assert content loss, `contentTruncated`, `truncated` and the correct omitted-item count.
3. Cover `agentDraftStoreReady` and exercise the production notification boundary so a future bypass is detectable.

CHANGES_APPLIED: n/a