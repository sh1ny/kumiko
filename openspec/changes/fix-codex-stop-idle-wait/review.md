The pin checks out: `mise.toml:5` uses Flutter 3.50.1, which bundles Dart 3.14.0. Here is the replacement review.

```markdown
# Review

## Metadata

- **Round:** 4, recheck of the Required Changes.
- **Prior round:** Round 3 approved with changes and had one Required Change to § ADRs. The first pass of round 4 was a full re-review, because D3 was added and D1, the diagram, the tables, the ledger and § ADRs were edited. It ended with two Required Changes. This recheck covers only how they were handled:
  - Required Change 2 was applied.
  - Required Change 1 was rebutted with a pinned-SDK source citation in D3, under "Registration on macOS".
- **Owner direction:** "Build it, fix the fourth race too" (proposal S1). D3 is in scope.
- **Reviewer:** independent fresh-context review (Claude Agent SDK, claude-opus-5-5). Read-only; no builds or tests were run.
- **Reviewed in this recheck:**
  - `openspec/changes/fix-codex-stop-idle-wait/design.md` (all) and `review.md` (round 4).
  - Skill: `.claude/skills/dart-add-unit-test/SKILL.md`.
  - SDK pin: `mise.toml:5` (Flutter 3.50.1, "Bundles Dart 3.14.0") and the `sdk: ^3.13.0` constraints in `pubspec.yaml:6` and `packages/host/pubspec.yaml:7`.
  - CI: `.github/workflows/ci.yml` gets its toolchain from `mise.toml` (lines 41-53).
  - The first round-4 pass covered the host source, the test code, ADR 0017 and the round-3 artifacts. Its findings under "Confirmed cases still hold" and "D3 mechanics checked against the source" are unchanged and carried forward below.
- **SDK source facts:** I did not open the Dart SDK sources. They are outside the worktree, and this review was told not to fetch external sources. The facts below were supplied by the owner from tag `3.14.0`. D3 links to each one at that tag, so they can be checked. The SDK version matches the repository pin.
  - `sdk/lib/_internal/vm/bin/file_patch.dart:345-373`: inside the `Stream.multi` listener callback, `_watcher._startWatching` runs on the same stack before the listener is added, with no `await`.
  - `file_patch.dart:514-524`: this path passes synchronously through `_watchPath`.
  - `file_patch.dart:589-599`: the macOS FSEvents watcher uses this implementation and sets its port handler synchronously.
  - `runtime/bin/file_system_watcher.cc`: `FileSystemWatcher_WatchPath` calls `WatchPath`, then returns the path ID.
  - `runtime/bin/file_system_watcher_macos.cc:104-110,124-143,160-168`: `Node::Watch` allocates a `Node`, and the `Node` constructor calls `Start`. `Start` calls `FSEventStreamSetDispatchQueue`, `FSEventStreamStart` and `FSEventStreamFlushSync` before it returns. The dispatch queue delivers events; it does not register the watch.
  - `sdk/lib/async/stream_impl.dart:1063-1084`: the first `StreamIterator.moveNext` calls `listen` before it returns to the caller.

<!-- This verdict covers only the contents reviewed. Editing proposal, specs or design afterward (other than applying Required Changes, or an edit confined to the proposal's `## Release Notes` section) voids it. -->

## Findings

### Confirmed cases still hold (carried from the round-4 full pass)

1. **Native child, confirmed Stop.** The root's turn end and its trailing `idle` are published before Stop (`agent_session.dart:710,736`). `stopping` gets a higher `seq` (`:201,1367`), and D1's marker filter excludes the old `idle`. The held deadline keeps a slow fixture from producing `notConfirmed`.
2. **Root-and-child aggregates and auth-required root.** The result is published before `idle` (`:259-272`). The root's `turnEnded` can come before, between or after that pair (`runtime_driver.dart:1496-1498,1843-1845`; `agent_session.dart:649-650,692,710,736`). Arming the follow-up only after all three observations satisfies `checkCanPrompt` (`:320`). Arming before Stop is required because the observer sees only live notifications (`launcher.dart:250-285`).
3. **Unsupported child, Stop outcome.** Only the live deadline produces `notConfirmed` (`agent_session.dart:1368-1390`). It does not cancel the interrupt write (`:1352,1391-1392`). The checks for `notConfirmed`, `late != true` and the newest state at or above the marker being `stopping` are correct.

### D3 mechanics (carried, plus the recheck)

- The report directory, the single flushed append per record, the reader skipping incomplete lines, re-reading on each wakeup, and cancelling before close and in teardown were all verified in the round-4 full pass. They are unchanged.
- **Registration ordering.** This replaces round-4 Moderate 1.
  - Round-4 Moderate 1 claimed that the VM starts the FSEvents stream asynchronously on a run-loop thread after `listen()`. That claim came from memory, not from a file citation. The pinned 3.14.0 call chain above contradicts it: `FSEventStreamStart` and `FSEventStreamFlushSync` complete inside `listen()`, on the same stack, before control returns to the test.
  - Linux and Windows were already accepted as synchronous.
  - On the pinned SDK, "subscribe, then do the initial read" is therefore race-free on all three CI OSes. A record written before `listen()` returns is found by the initial read. A record written after it produces an FSEvents event.
  - The rebuttal's second point also holds. A sentinel adds no ordering when registration is synchronous. If registration were asynchronous, a one-shot sentinel event could itself be missed before the watch was armed, and the test would wait for it until the hang guard fired.
  - **Finding withdrawn.**
  - D3 now cites the pinned call chain and states the ordering rule: keep the listener before the initial report read and Stop. That rule can be checked if the SDK pin changes.
- **ADR 0017 decision-2 gap.** This was round-4 Moderate 2, addressed by Required Change 2.
  - § ADRs now says that the unsupported branch keeps the host's live 10-second Stop deadline because the test host can hold it but cannot fire it explicitly. It also directs that this gap be recorded in `evidence/1.1.md` under the #28 timing audit.
  - § Risks says to list "this branch and the other late-outcome tests in the audit".
  - The wording differs from the text I proposed, but it covers all of its content. **Resolved.**

### Critical (blocking)

None.

### Moderate

None.

### Suggestions

1. **State the auth-required expected outcome.** D1 still says "Check the expected Stop result". A 401 root plus an interrupted child gives `endedWithError` (`agent_session.dart:257-263`; ADR 0015 decision 6), and the auth error is checked on `turnEnded`. Saying so saves the apply step from working it out.
2. **Merge the held-deadline variable into `turnSignal`.** The auth-required fixture passes `turnSignal` as its `env` (`codex_test.dart:4282`). `KUMIKO_TEST_AGENT_STOP_HELD=1` must be merged into that map, not passed alongside it.
3. **Add D3's ordering rule to `_stopAndObserve`'s doc comment.** C1 covers only D1. Add one line: the receipt watch is subscribed before the initial report read and before Stop, and an event is only a wakeup. That keeps a later edit from moving the read before `listen()`.
4. **If the receipt loop uses `StreamIterator`, call `moveNext()` before the initial read.** `StreamIterator` subscribes on the first `moveNext()` (`stream_impl.dart:1063-1084`), not when it is constructed. Calling `moveNext()` first, keeping its future, and then doing the initial read preserves D3's order. Using `listen()` directly avoids the issue.
5. **Skill fit.** `package:test` with `addTearDown` and `expect` fits `dart-add-unit-test`. The skill's "Feedback Loop" step must not turn into retrying until the test passes. Task 1.1's "without retries" already rules that out.

## Verdict

VERDICT: APPROVE_WITH_CHANGES

## Required Changes

None remaining. Round-4 Required Change 2 was applied. Required Change 1 was withdrawn after the rebuttal: the pinned Dart 3.14.0 call chain cited in D3 shows that macOS watch registration is synchronous.

CHANGES_APPLIED: yes

## Rebuttals

1. **Round-4 Required Change 1 (macOS watch readiness sentinel). Accepted.** The rebuttal cites the call chain at the pinned 3.14.0 tag: `file_patch.dart:345-373,514-524,589-599`, `file_system_watcher.cc` `FileSystemWatcher_WatchPath`, and `file_system_watcher_macos.cc:104-110,124-143,160-168`. It shows that the FSEvents stream is started and flushed synchronously inside `listen()`. The reviewer's contrary claim had no file citation. The SDK version is confirmed by `mise.toml:5`. Local PR CI runs the suite on all three OSes, which tests the behaviour as well.
```