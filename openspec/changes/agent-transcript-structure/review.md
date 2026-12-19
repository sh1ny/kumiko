# Review

## Metadata

- **Change:** `agent-transcript-structure`
- **Round:** 10
- **Tier:** FULL
- **Scope:** The round 9 fixes (C1, M1 and M2), including the drain-test amendment.
- **Reviewer:** OpenAI Codex

## Findings

### Critical (blocking)

None.

### Moderate

**M1. The drain test still depends on available pipe capacity.**

`packages/host/test/it/codex_test.dart:3928-3954` replaces twenty large filler records with 1,100 smaller ones, but the relevant quantity is the total output remaining when the relay stops reading, not the size of each record.

The relay admits 1 MiB, and the channel writer can queue another 256 KiB without desktop credit. Neither limit establishes how much native output remains unread when admission blocks.

`packages/host/lib/src/agent/native_io.dart` awaits consumption before continuing to read. The fixture at `codex_agent_fixture.dart:232-235,278-287` awaits each stdout flush before reaching its exit action. On Windows, `windows_unit.dart:238-241` creates stdout with the system-default pipe capacity.

Consequently, the fixture can block writing the remaining records while the test waits for native exit before granting credit. Smaller records reduce the risk but do not establish the required ordering independently of buffering.

The revised stand-in assertion is sound: the fixture expands `$ownSecret` from its native configuration, and the native command identity incorporates that value. With zero retained revoked secrets, a post-revocation substitution exercises the originating run's mapper. The remaining problem is establishing that ordering reliably.

### Suggestions

- **Round 9 C1 is resolved.** The fallback accepts exactly the union of the two protocol readings. It does not combine their validation rules. Both readings construct the same event from accepted fields. Mapping preserves identity presence and equality relationships under D10's existing stand-in collision assumption. The two new tests exercise both unchanged and substituted OMP child-history records.
- **Round 9 M1 is resolved.** The boundary test now checks the removal of one whole content item, both truncation markers and the exact omitted count. Reprojection through `encodeAgentEvent` preserves the event-size bound.
- **Round 9 M2 is resolved.** `AgentService` no longer holds a raw `Connection`. `ConnectionOutbound.notify` applies the supplied mapper, and both run notifications and draft-store readiness use that interface. The service-level tests cover draft-store readiness with and without the negotiated capability. I found no remaining direct agent-notification bypass.
- **D10's decoder amendment is justified.** Enabling OMP child decoding unconditionally would reject legitimate Codex child events without ordinals. The ordered fallback avoids that regression without adding a third interpretation.

## Verdict

VERDICT: APPROVE_WITH_CHANGES

## Required Changes

1. Make the drain regression test establish post-revocation mapping without depending on unspecified pipe capacity. Use a deterministic admission barrier or an equivalent controlled fixture arrangement that allows native exit while the secret-bearing record remains pending. Preserve zero revoked-secret retention and the stand-in assertion.

CHANGES_APPLIED: no