# Design

## Triage

| Trigger | Applies? | Evidence |
|---|---|---|
| T1 Components (new component, or 3+ with directed relationships) | no | One line and a comment in one existing shell script (`.githooks/pre-commit:1-7`) |
| T2 State (persistent state, caches, 3+ state machine) | no | The hook stores nothing |
| T3 Concurrency (background work, workers/isolates, async, retries) | no | The hook runs one command, then replaces itself with the check |
| T4 Boundaries (data format, migration, shared interface, IPC, external) | no | Git still calls the same hook and the hook still runs `mise run check` (`.githooks/pre-commit:7`) |
| T5 Volume (grows without a fixed bound) | no | Nothing accumulates |
| T6 Risk (security, money, data loss, unrecoverable user data) | no | The variables are unset in the hook's own process; the commit that called it keeps its environment |

TIER: LIGHT

## Context

Why the change is needed is in proposal.md. The hook runs `mise run check` (`.githooks/pre-commit:7`), which formats, analyzes and tests through Dart and Flutter (`mise.toml:126-132`). `evidence/1.1.md` records the variables Git exports in both kinds of checkout and what Flutter does with them.

**Branch check.** Orca created this linked worktree with `bugfix/hook-git-env` already checked out, so `specwright-branch` refused it for not being on `main` (known gap, sh1ny/specwright#258). The owner approved treating a clean branch at the tip of `main` as the branch the check would have made. Checked by hand on 2026-12-17: the tree was clean, the branch had no commits of its own, HEAD equalled `origin/main` at 75ac7cd, and no archived change had this name.

## Decisions

### D1: Ask Git which variables to drop

- **Choice:** `unset $(git rev-parse --local-env-vars)` before the unchanged `exec mise run check`. Git prints the names of all its repository-local variables, so the list follows the installed Git version.
- **Rejected:** `unset GIT_DIR` alone, because Git exports other repository-local variables too, such as `GIT_INDEX_FILE`, and they would still reach every Git command the check runs. A wrapper around Flutter, because every other tool the check starts would keep the wrong environment.
- **Reversal cost:** low
- **Important:** no
- **Chosen by:** user

### Decision summary

| # | Decision | Choice | Rejected | Reversal cost | Important | Chosen by |
|---|---|---|---|---|---|---|
| S1 | Scope | Only the hook | Cleaning the environment in the mise tasks | low | no | user |
| S2 | Specs | `skip_specs: true` | A capability for the commit check | low | no | agent |
| S3 | No automated test | Real commits, recorded as evidence | A Dart test with a stand-in for mise | low | no | agent |
| D1 | Variables to drop | The list `git rev-parse --local-env-vars` prints | `GIT_DIR` alone; a wrapper around Flutter | low | no | user |

## Assumptions

None.

## Carried constraints

- **C1:** The hook must drop Git's repository-local variables before it starts any tool that runs Git in another repository. Kind: invariant. Destination: doc comment: .githooks/pre-commit, the comment above `unset`
