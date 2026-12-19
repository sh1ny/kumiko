# Review

## Metadata

- **Change:** `agent-transcript-structure`
- **Round:** 8
- **Tier:** FULL
- **Scope:** The round 7 fixes: C1, C2 and M1–M4.
- **Reviewer:** OpenAI Codex

## Findings

### Critical (blocking)

**C1. A draining run can lose protection for its own secret.**

`packages/host/lib/src/agent/agent_service.dart:497` constructs `DesktopIds` with `_secretsFor(null)`. Unlike the session's redaction callbacks at lines 1692–1693, the mapper does not retain access to the originating run's own grant.

This matters because:

1. `_revoke` removes the grant from the live set and puts its secret in a bounded queue (lines 526–530).
2. On native exit, the host revokes the grant **before** buffered transcript updates finish draining (lines 2402–2416).
3. Other runs can revoke enough grants to evict the draining run's secret.
4. `_redactKeeping` deliberately preserves native identities. When the remaining records reach `DesktopIds`, the mapper no longer recognizes that secret and can send it unchanged.

This violates the requirement that a run secret never reach the desktop. It can also give earlier and later events for the same native identity different desktop identities.

The new Codex integration test covers a recently revoked secret, but not eviction while the originating run still has records to deliver.

**C2. Mapping after event encoding can exceed the wire-size limit.**

`packages/host/lib/src/agent/desktop_ids.dart:117-127` decodes an already bounded `TranscriptLine`, substitutes identities and encodes it again without reapplying the event bound.

A native ID of `redacted-x` occupies 10 ASCII bytes. Its stand-in occupies 41. An otherwise valid event that initially fills the 256 KiB limit therefore grows by 31 bytes.

`packages/host_protocol/lib/src/agent_events.dart:621-644` performs content selection against the original identity. The desktop decoder rejects the enlarged record at lines 724–725.

The namespace fix introduces this expansion even when no secret is present. D3's fixed-part headroom does not prevent it: content selection can consume the remaining event budget.

The native identity admission check must remain before substitution, but final wire-size selection must account for the mapped identity.

### Moderate

**M1. The reverse mapping expires while desktop requests can still be valid.**

`desktop_ids.dart:43-53` evicts the oldest stand-in once the shared map exceeds 4096 entries. An evicted stand-in then passes through unchanged.

The protocol promises that a desktop request naming a stand-in the host sent reaches the runtime with its native ID. The implementation and its eviction test explicitly permit the opposite.

For example, a pending question with a mapped native `turnId` can remain unanswered while other transcript activity produces 4096 distinct stand-ins. Its eventual answer fails the native turn comparison in `agent_session.dart:1088-1097`.

The namespace separation itself is correct: native IDs beginning with `redacted-` are remapped, and the collision test covers that case. The remaining problem is the lifetime of the reverse mapping.

The inspected native permission path uses host-generated choice tokens, and OMP child history uses host-generated `$runId:child:$ordinal` keys. Those paths do not depend on reversing native option or child identities. Preserve that distinction.

**M2. One outgoing agent notification still bypasses the choke point.**

`agent_service.dart:2053` sends `Method.agentDraftStoreReady` directly through `connection.notify`, bypassing `DesktopIds`.

Its payload is empty, so this is not a present secret disclosure. It does mean D10's claim that every agent message crosses the mapper is false.

`desktop_ids_test.dart` also omits this notification. Its manually assembled message collection tests mapping in isolation, not whether every production sender uses the mapper. The synthetic RPC result likewise does not establish coverage of the actual RPC result types.

**M3. The general folded-preview requirement still needs the changed-region exception.**

The new display requirement correctly defines changed-region counting and colouring. However, `specs/agent-transcript-display/spec.md:51` still requires counting all received lines and showing the last four received lines for failed or running calls.

For a replacement surrounded by unchanged context, D6 and `AgentToolPreview.scan` instead select the last four **changed** lines from that diff.

Define the line sequence used by the general preview requirement explicitly: ordinary text and unified diffs contribute their received lines; texts diffs carrying old text contribute their removed lines followed by their added lines, excluding shared context.

The former unified-only colouring contradiction is resolved.

### Suggestions

- Keep the reserved `redacted-` namespace and its collision test. The distinction between native and generated identities is sound, subject to the documented digest-collision assumption.
- Keep the revised `changedTextRegion` implementation. It preserves trailing blank lines in both directions and blank lines between shared lines.
- Keep the in-place `UnifiedHunks` parser. It reads headers only for unified diff items, rejects excessive numeric values without throwing, and copies no candidate header text. The folded preview retains at most 12 head offsets and four tail offsets, with no copied line text.
- D3 and the new native-identity protocol requirement now express the intended admission order. Cross-reference the exception in the general fixed-part requirement when addressing the final wire-size issue.

## Verdict

VERDICT: REVISE

## Required Changes

1. Keep each originating run's own secret available to identity mapping until all of that run's outbound records and notifications have been processed. Test revoked-secret eviction during a backpressured drain.
2. Apply desktop identity substitution before final event-size selection, while retaining native identity admission checks. Test an event at the 256 KiB boundary with a short `redacted-` native ID.
3. Preserve reverse mappings for identities that outstanding desktop interactions can still reference. Test a valid pending answer after more than 4096 unrelated stand-ins.
4. Route `agentDraftStoreReady` through the common notification boundary and extend coverage to detect production senders that bypass it.
5. Amend the general folded-preview requirement to define changed-region line selection for running and failed texts diffs as well as completed ones.

CHANGES_APPLIED: n/a