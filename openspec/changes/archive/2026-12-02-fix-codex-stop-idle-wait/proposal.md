# Proposal

## Why

[Windows CI on PR #62](https://github.com/sh1ny/kumiko/actions/runs/46863878407/job/143400247316) received the Codex Stop result but still saw `stopping` when the test read its last state. `idle` arrives in a separate notification; a slower runner can expose the gap. This fixes Itsaplan item 257 as M2 regression maintenance without changing any milestone exit criterion.

## What Changes

- Wait for a session's post-Stop `idle` notification before asserting completion or sending another prompt. Fix the matching Codex tests and record adjacent patterns found in the host integration tests.
- For unsupported child interruption, wait for the fixture's interrupt receipt separately from `notConfirmed`.
- Keep the Stop outcome and runtime assertions. Do not change host behavior, production deadlines, or the protocol.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

None. The existing `agent-sessions` Stop requirement and `desktop-host-protocol` control messages stay unchanged.

## Impact

Host integration tests only. No product, dependency, qualification or data change.

## Decision Making

DECISION_MAKING: autonomous
- **Source:** setting

### S1: Fix the test, not the host

- **Choice:** Synchronize the Stop checks on the actual notifications and the fixture receipt. List related cases outside the fix.
- **Rejected:** Change the host to coalesce or reorder the notifications. The failure shows a test assuming both have arrived, not a defect in the host.
- **Reversal cost:** low.
- **Important:** no; no product behavior or interface change.
- **Chosen by:** user (item 257, "Build it, fix the fourth race too").
