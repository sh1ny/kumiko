# Proposal

## Why

The pre-commit hook fails in every linked worktree, so nobody can commit there without a workaround. Git exports `GIT_DIR` to a hook that runs in a linked worktree. Flutter's own Git commands inherit it and read Kumiko's repository instead of the SDK's. Flutter then reports version 0.0.0-unknown and refuses to resolve the packages.

This change serves no milestone exit criterion. It repairs the repository's own commit check.

## What Changes

- `.githooks/pre-commit` unsets Git's repository-local variables before it runs the unchanged `exec mise run check`.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

None. The change touches repository tooling, not product behaviour, so `.openspec.yaml` sets `skip_specs: true`.

## Impact

`.githooks/pre-commit` only. It affects contributors on Windows, Linux and macOS who enabled the hook. The check itself, CI and the product do not change.

## Decision Making

DECISION_MAKING: autonomous
- **Source:** setting

### S1: Scope

- **Choice:** Only the hook. The checks it runs, the mise tasks and the documentation stay as they are.
- **Rejected:** Cleaning the environment in the mise tasks as well, because the variables come from Git running the hook, not from running a task.
- **Reversal cost:** low
- **Important:** no
- **Chosen by:** user

### S2: Specs

- **Choice:** `skip_specs: true`.
- **Rejected:** A new capability for the commit check, because the specs describe the product and no product behaviour changes.
- **Reversal cost:** low
- **Important:** no
- **Chosen by:** agent

### S3: No automated test

- **Choice:** Prove the fix with real commits in a linked worktree and in a main checkout, recorded in `evidence/`.
- **Rejected:** A Dart test that builds a linked worktree and runs the hook, because it would need a stand-in for mise and would mostly test Git's documented variable list.
- **Reversal cost:** low
- **Important:** no
- **Chosen by:** agent
