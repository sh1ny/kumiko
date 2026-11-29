# Proposal

## Why

On the archive-only head of [PR #55](https://github.com/sh1ny/kumiko/pull/55), [Windows CI](https://github.com/sh1ny/kumiko/actions/runs/46272952096/job/141377749461) failed when the Codex history test reached its eight-second wait for `agent/state` with `idle`. The same test passed on the preceding head, whose application and test code were identical. The test should check that history restoration completes correctly, not that a hosted worker can run 84 real RPC pages in eight seconds.

This supports M2's Windows CI exit criterion. It is not real Codex qualification or evidence for the owner's daily-use check, which remains at milestone close.

## What Changes

- Wait for `agent/state` with `idle` and the transcript's replay-end event before checking the result. Use one test-level hang guard, with no shorter timers for those two events.
- Keep the real fixture and the existing checks for 4,200 text events, the 4,096-key loss notice and an unchanged saved row.
- Land this test fix on its own PR from `main`. PR #55 keeps only the upgrade and archive; bringing `main` into that branch is a later owner decision.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

None. The `codex-sessions` requirement **Continue restores native history without executing it** and the shared session requirements stay unchanged.

## Impact

Host integration test and its test harness only. No production code, dependencies, SDK pins, history deadlines, or data changes.

## Decision Making

DECISION_MAKING: autonomous
- **Source:** setting

### S1: Fix the test separately

- **Choice:** One test-only PR from `main` before continuing the Flutter PR.
- **Rejected:** Add the test fix to PR #55; it would broaden the upgrade after archive.
- **Reversal cost:** low.
- **Important:** no; no product behavior or lasting interface changes.
- **Chosen by:** user (item 93: “Its own PR first, like yagura (recommended)”).
