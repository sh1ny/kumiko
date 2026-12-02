# Tasks

## Test map

No spec delta. The existing `agent-sessions` Stop requirement remains unchanged.

| Requirement | Scenario | Test file | Test name | State |
|---|---|---|---|---|
| Stop interrupts the turn and reports the actual result | Root idle with active child | `packages/host/test/it/codex_test.dart` | `Codex: Codex native interruption completes` | Existing case to verify |
| Stop interrupts the turn and reports the actual result | Stops, finishes first, or errors after Stop | `packages/host/test/it/codex_test.dart` | `Codex: root and child Stop aggregate stopped`, `finishedFirst`, `endedWithError` | `endedWithError` failed on Windows CI; all three to verify |
| Stop interrupts the turn and reports the actual result | Auth-required root error during Stop | `packages/host/test/it/codex_test.dart` | `Codex: Stop aggregation holds for an auth-required root turn` | Existing case to verify |
| Stop interrupts the turn and reports the actual result | One child interruption is unsupported | `packages/host/test/it/codex_test.dart` | `Codex: One child interruption is unsupported` | Receipt-order race found by source audit |

## 1. Wait for Stop and fixture events

- [ ] 1.1 [evidence] Use the PR #62 Windows failure as the failing baseline. Apply D1 to the Stop cases and carry C1 to `_stopAndObserve`. Apply D3 to the unsupported child's interrupt receipt. Verify all six cases with the real test host, without retries. Record the checks, Windows CI rule 2 and the host integration audit from D2 in `evidence/1.1.md`.

## Workflow follow-up

- Run Claude pre-ship review. Open and watch the PR as KintsugiBot, with the initial review request posted as sh1ny. Run the existing full host suite in CI.
- Archive on the PR branch after checks and reviews on the code head. Validate the archive and leave merging to the owner.
