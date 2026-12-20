# Proposal

## Why

Closing an agent failed with `scan-unreadable:64292` before E9 reached its Git fault in [macOS run 50614851073](https://github.com/sh1ny/kumiko/actions/runs/50614851073), [issue #75](https://github.com/sh1ny/kumiko/issues/75), item 585. This M1 host cleanup regression affects the ADR 0001 exit criterion that a unit must be confirmed gone or block new work in its workspace. The same scan can block a user's workspace on stale evidence. Automated checks cover that decision, not daily-use qualification of macOS.

## What Changes

- On POSIX, ask the kernel once more about unreadable processes still pending just before the second marker listing. A process may have exited during the last wait. Keep a failure for any process whose exit or replacement the kernel still cannot confirm.
- Keep E9's real agent close and shell, but limit the test host's scan of those fixtures to their recorded leaders. E9 tests Git failure, not the state of other processes on the runner. Keep native cleanup tests unfiltered.
- Preserve the two passes, the final pass's existing exit cutoff, the workspace gate and the order of failure reasons. No new waiting period, automatic cleanup retry or weaker exit evidence.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `host-process-cleanup`: require a fresh decision on outstanding first-pass reads before verification starts.

## Impact

`process_containment` owns the check. The host already uses the result for close, failed spawn and reconciliation. The test executable supplies the E9 fixture scope. No desktop product change, new dependency, protocol change or stored data change. Windows keeps its job path.

Manual branch gate, 2026-12-20. The coordinator approved resuming the clean Orca branch `bugfix/macos-scan-flake` at `c2b578f`, the fetched `origin/main` tip. Neither main archive contained this change name.

## Decision Making

DECISION_MAKING: autonomous
- **Source:** setting

### S1: Fix the stale decision in the product

- **Choice:** Close the gap between the last first-pass exit check and the second listing. [#40](https://github.com/sh1ny/kumiko/issues/40) and [#42](https://github.com/sh1ny/kumiko/issues/42) already cover exits confirmed during the checks. Neither the PID in #75 nor a failed read proves that a particular process exited.
- **Rejected:** A test-only change leaves real workspaces at risk. Accepting a disappearance after verification starts could miss a marked child. Keep the existing final-pass limit.
- **Reversal cost:** low
- **Important:** yes, users can see a successful close instead of unresolved cleanup.
- **Chosen by:** agent

### S2: Control E9's process population

- **Choice:** Give only E9's isolated test host a bounded fixture population for normal POSIX close. Still require confirmed termination and the expected close events. Exercise missing evidence separately with a scripted table.
- **Rejected:** Depending on a clean machine still fails for legitimately unreadable processes. Accepting `agent/closeFailed` leaves the workspace blocked before the Git assertions. Clearing the ledger, confirming cleanup or retrying would hide a failure.
- **Reversal cost:** low
- **Important:** yes, this defines a test-only boundary.
- **Chosen by:** agent
