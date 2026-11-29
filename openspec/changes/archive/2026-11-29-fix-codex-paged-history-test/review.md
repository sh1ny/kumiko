# Review

## Metadata

- **Round:** 2
- **Prior round:** 1 (`openspec/changes/fix-codex-paged-history-test/review.md`, VERDICT: APPROVE_WITH_CHANGES, four Required Changes)
- **Reviewer:** fresh-context Claude worker (Claude Code, Orca dispatch), independent of the authoring context and of round 1
- **Scope:** the four round-1 Required Changes only, checked against the amended `design.md` and the cited source at `689f45b`. The owner approved a test-only scope, so no implementation was reviewed. No builds or tests were run, and no project files were edited.
- **Source checked:** `packages/host/lib/src/agent/runtime_driver.dart` (935-970, 1114-1120), `packages/host/test/it/codex_test.dart` (1085-1112, 1688-1699), `packages/host/test/it/support/agent_support.dart` (40-46, 115-132), `packages/host/lib/src/agent/agent_service.dart` (1698-1710), `packages/host/dart_test.yaml`.

## Required Changes recheck

### RC1: Assumptions carries no unchecked caveat; the 60-second deadline is stated as a cited fact. **Applied.**

`## Assumptions` is now `None`. The deadline fact has moved to the last `## Context` bullet: "The host's existing 60-second active history deadline stays in force. It pauses while deliveries are consumed (`runtime_driver.dart:941-967`); expiry follows the resume-unavailable path (`runtime_driver.dart:947-950,1116-1119`; … `codex_test.dart:1691-1697`)."

The source matches. `loadSession` starts `active = Stopwatch()` and computes `const Duration(seconds: 60) - active.elapsed` for each read (941-947). When nothing is left it calls `_historyUnavailable('native history active deadline exceeded')` (948-950). `deliver` stops the stopwatch while a delivery is consumed and restarts it in `finally` (959-967). `_historyUnavailable` throws `CodexOptionalUnsupported` (1116-1119). `codex_test.dart:1691-1697` asserts `agent/exited` with `ErrorCode.resumeUnavailable`. Round 1 asked for this sentence under Assumptions. Putting it in Context with citations satisfies the intent: the claim is checked, so Assumptions stays `None`. The trailing "does not prove …" caveat has been removed.

### RC2: Carried constraint C1. **Applied.**

`## Carried constraints` now has **C1**: the paged-history test still exercises the host's real 60-second active history deadline, and ADR 0017's timing risk remains until that deadline can be controlled in tests. Kind: deliberate gap. Destination: `doc comment: packages/host/test/it/codex_test.dart nativeCases`. The kind and destination match round 1 exactly. The wording says "ADR 0017's timing risk" where round 1 said "ADR 0017 decision 2 known risk". That is acceptable: the meaning is the same, and the apply step must carry the doc comment either way.

### RC3: Risk entry for the residual deadline. **Applied.**

`## Risks / Trade-offs`, third bullet: a slow runner can still exhaust the host's real history deadline. The test then reports the continued peer's `agent/exited` outcome instead of waiting for the hang guard. Making the production deadline controllable is outside this test-only change (C1). This covers the risk, the mitigation (fail at once on exit) and the out-of-scope follow-up. "A tighter future budget" from the round-1 wording is not named, but it follows from the same sentence. Not blocking.

### RC4: Session-ID reuse, listener registration point, and AgentPeer's existing recording. **Applied.**

- **Session-ID reuse:** Context bullet 2 opens "Continue reuses the original run's session ID" and cites `codex_test.dart:1087-1112`. Source: `row['id']` is the Continue `sessionId` (1097) and the continued peer's `sessionId` (1102).
- **Registration point:** `## Flow & State Gaps` bullet 1 places the listener inside the attach function passed to `restore`, after the original run's `closed` event and release and before `agent/attach`. It states that "this timing and the saved ID together scope the listener to the continued run." Source: `restore` awaits `original.close()`, which fails unless the exit reason is `closed` (`agent_support.dart:117-131`). It then calls `agent/release` (1091), runs the duplicate-Continue check, and only then attaches (1111). An attach function injected at that point therefore runs after release.
- **Why before attach is early enough:** Context bullet 3 says "Restoration starts at attach (`agent_service.dart:1701-1707`; ADR 0012, decision 3)". Source: the post-attach microtask publishes state and only then calls `_restore(a)` when `a.mode != null` (1702-1707).
- **AgentPeer's existing recording:** Context bullet 2 says "`AgentPeer` records `agent/` notifications from construction" and cites `agent_support.dart:42-45`. Source: the constructor's `desktop.session.notifications.listen` adds every `agent/` method (42-45).

The design also adopted round 1's S1 (the three-minute package timeout, `dart_test.yaml: timeout: 3m`, is the only hang guard, with no replacement timer), S2 (`finally` cancel, no unhandled future error, LIFO teardown backstop) and S3 (ADR 0012 decision 2 cited for control arriving before trailing data). These were optional suggestions and are recorded here only.

## Residual notes (non-blocking)

- When writing the C1 doc comment, apply should name ADR 0017's no-real-budget rule explicitly, so a reader can find the rule that the residual deadline departs from.
- Context's range `runtime_driver.dart:947-950` starts one line before the check (948). This is harmless.

## Verdict

All four round-1 Required Changes are present in the amended `design.md`, and each new citation shows what it claims at `689f45b`. No new blocking issue was found within this recheck's scope.

VERDICT: APPROVE_WITH_CHANGES

CHANGES_APPLIED: yes
