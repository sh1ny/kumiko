# Tasks

## Test map

| Requirement | Scenario | File | Test | State |
|---|---|---|---|---|
| `codex-sessions`: Continue restores native history without executing it (unchanged) | Continue a saved thread with paged history that exceeds the dedup window | `packages/host/test/it/codex_test.dart` | `Codex: paged history exceeds the dedup window with visible loss` | Windows CI red at the old idle wait ([job](https://github.com/sh1ny/kumiko/actions/runs/46272952096/job/141377749461)); no spec delta |

## 1. Wait for Codex history by event

- [ ] 1.1 [evidence] Use D1 and D2 to replace only this test's idle and replay-end polling. Register the scoped control listener before attach and observe the actual appended replay-end event; keep the existing package hang guard with no new waits measured in seconds. Verify with the named real fixture on Windows; retain all 84 pages, the duplicate Continue refusal, the 4,200-event and loss-notice assertions, the unchanged saved-row assertion and final close. Run the relevant callers' tests and the repo pre-commit gate. Run the gaming check before heavy work; if gaming, leave the equivalent heavy checks to hosted CI. Record commands, observed results and how the old wait broke Windows CI test rules 1, 2 and 4 → evidence/1.1.md.
- [ ] 1.2 Record C1 in the doc comment on `nativeCases`: the test still depends on the production 60-second active history deadline, a residual risk under ADR 0017. Check that the doc comment describes that gap and no production deadline or test time number changed.

## Workflow follow-up

- Run the independent pre-ship review, open a separate PR as KintsugiBot from this branch to `main`, and request the configured review.
- Let hosted CI run the full host suite and verify the standalone PR on all three platforms. Archive on its PR branch once checks and reviews settle; watch the archive head. Do not merge.
- After the owner merges the test-only PR, ask before bringing that `main` into PR #55. Do not add a test-fix commit directly to the Flutter upgrade branch or merge either PR.
