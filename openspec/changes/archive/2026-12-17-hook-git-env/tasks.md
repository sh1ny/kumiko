# Tasks

## Test map

| Requirement | Scenario | Test file | Test name | State |
|---|---|---|---|---|
| none (`skip_specs: true`) | none | none | none | n/a: real commits in both kinds of checkout, tasks 1.1 and 1.3 |

## 1. Pass the commit check in a linked worktree

- [x] 1.1 [evidence] Before the fix, commit in this linked worktree and record the failure, the variables Git exports to the hook in a linked worktree and in a main checkout, and what Flutter does with them → evidence/1.1.md
- [x] 1.2 In `.githooks/pre-commit`, add `unset $(git rev-parse --local-env-vars)` before the unchanged `exec mise run check`, with the reason (C1) in the comment above it. Verify: the same variables that break Flutter in 1.1 no longer do after the `unset` line.
- [x] 1.3 [evidence] With the fix, make a normal commit in this linked worktree and one in a main checkout (a scratch clone), both through the full hook → evidence/1.3.md

## Workflow follow-up

- Ship through `specwright-pr`. Archive on the PR branch before the PR is reported ready.
