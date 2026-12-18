# Review

## Metadata

- **Round:** 3
- **Prior round:** Round 2 returned APPROVE_WITH_CHANGES with three Moderates: gate `agent/continue`, stop killing the creation write at its deadline, and scope and carry D8's Git rules as C8. All three Required Changes were applied and verified word for word (CHANGES_APPLIED: yes). Its six Suggestions were not required and are outside this round.
- **Scope:** This round covers only the approved amendment at `design.md:56` (owner item 536, 2026-12-18: "Yes, pin the checked commit"). The amendment keeps full revalidation of the local source ref. It then passes the verified commit ID, not `refs/heads/<base>`, to `git worktree add -b`. The code is intentionally unchanged so far.
- **Reviewer:** cross-model CLI (Claude CLI, claude-opus-5-5)
- **Reviewed:**
  - **Change artifacts:** `openspec/changes/project-frame/{proposal.md, design.md, review.md, tasks.md, specs/execution-workspaces/spec.md}`. I searched `specs/desktop-host-protocol/spec.md` for creation and base wording.
  - **ADRs:** `docs/adr/0022-derived-projects-and-frame-preferences.md` (creation paragraph, Git verification)
  - **Source:**
    - `packages/host/lib/src/git_reader.dart` (all; `addWorktree` at 63-100, `localBranches` at 332-351, `localCommit` at 359-368)
    - `packages/host/lib/src/git_worktree_writer.dart` (all; `create` at 108-138)
    - `packages/host/lib/src/workspace_service.dart:764-887` (create flow, post-write verification)
    - `packages/host/lib/src/project_probe.dart:15-55, 120-180`
  - **Tests:**
    - `packages/host/test/git_worktree_writer_test.dart` (all)
    - `packages/host/test/it/project_create_test.dart:180-350` (`_HeldWriter`, E26/E27 cases)
  - **Tracking check:** I had only read-only tools, so I could not run `git diff` or `git ls-files`. The amendment text is the current `design.md:56`, which the status snapshot shows as the only modified file.

<!-- This verdict covers only the contents reviewed. Editing proposal, specs or design afterward (other than applying Required Changes, or an edit confined to the proposal's `## Release Notes` section) voids it. -->

## Findings

**Prior decisions, re-checked against the amendment:**

- **D3 (local branch refs only) still holds, and is stronger.**
  - The pinned ID can only come from a host-listed local branch. `localBranches` reads `for-each-ref refs/heads/` and accepts only an object ID matching `objectId` (`git_reader.dart:332-351, 370`).
  - The desktop sends an opaque base handle (`project_probe.dart:37-43`), never a ref or an ID.
  - The write no longer names a ref. Git can't resolve the base at write time to a tag, a remote-tracking ref or any other ref through DWIM.
- **The full revalidation is kept.**
  - `create` still checks the branch syntax with Git, branch collisions, that the listed tip equals the selected commit, and that `rev-parse --verify refs/heads/<base>^{commit}` gives the same commit (`git_worktree_writer.dart:119-131`).
  - It then checks the destination preview again (`:132-135`) and admission in `beforeWrite` (`workspace_service.dart:798-812`).
  - Only the write's starting point changes. `create` already receives `commit` (`git_worktree_writer.dart:111`), so the change is confined to the `addWorktree` argument (`git_reader.dart:78`).
- **The race is closed, as the amendment claims.**
  - Today a base updated after revalidation but before Git resolves the ref creates the branch at the new tip.
  - Post-write verification would then reject it (`workspace_service.dart:823-833`), leaving a real checkout reported as `unknown`. That is C6's "never retry, never delete" outcome, caused by a race.
  - A pinned object ID is immutable. The branch starts at the verified commit, so post-write verification compares against the same value it pinned.
- **Consistency with the rest of the design:**
  - Flow & State Gaps (`design.md:245`, "Resolve the base to its verified local commit at confirmation") and Risks (`design.md:274`) now agree with D3 instead of implying it.
  - The spec scenario *Successful creation* ("the new branch starts at the selected local tip") now holds exactly.
  - *Cancel or reject before writing* still holds at revalidation. If the base is deleted after revalidation, creation now succeeds from the pinned commit. Before, Git would fail after `outcome = unknown` was set and report an uncertain write that never happened. This is an improvement.
- **C6, C8 and the deadline rule are unaffected.** Hooks and fsmonitor stay disabled through `GitInstallation.options`, and the internal `git branch` child inherits the same `-c` settings. The writer slot, the 60 s reply deadline and the no-kill rule don't depend on the argument.
- **The wire contract is unchanged.** `project/create` still carries a local base handle (D6 table, `design.md:89`). No protocol or desktop change is needed. Accepting a full-length hex object ID needs no ambiguity guard: Git treats a full ID as an object name even if a ref with that name exists.
- **Edge cases fail closed.**
  - A branch pointing at an annotated tag object lists a tag ID that differs from the peeled commit, so it is refused before the write.
  - An unreachable pinned commit stays in the reflog for the length of any realistic dialog. If it were pruned, Git would fail before writing.

### Critical (blocking)

None.

### Moderate

1. **Nothing plans or tests the amendment, and existing tests encode the old behavior.**
   - **What the artifacts say:**
     - Every task in `tasks.md` is checked, including 7.1–7.2 and the 9.x verification.
     - No task or test-map row covers the pinned start.
     - `git_worktree_writer_test.dart:103` is named "E25 creates from the full local ref without running hooks".
     - `_HeldWriter` in `project_create_test.dart:298-306` hard-codes `'refs/heads/$base'` as the write argument.
   - **Consequence:**
     - The change could ship without a test that fails before it and passes after. The old ref-based write passes every existing test.
     - The held integration path would keep exercising the racy argument while production uses a different one.
     - The writer test's name would describe behavior the design no longer has.
   - **What is missing:** A test that moves the base after revalidation, for example inside `beforeWrite`, which runs after every check and before Git starts (`git_worktree_writer.dart:136-137`). It should assert two things:
     - the new branch and checkout `HEAD` equal the verified commit;
     - the moved base keeps its new tip and is never rewritten.

### Suggestions

1. **State the upstream outcome.**
   - Creating from an object ID ignores `branch.autoSetupMerge=always` or `inherit` in the user's global config, which the host environment does read through `HOME` and `XDG_CONFIG_HOME`. A ref start point would honor them.
   - The new branch therefore never gets an upstream. That is deterministic and fits S3, but nothing records it.
   - Add "The new branch has no upstream" to D3, or to ADR 0022's creation paragraph, and assert it with `git config --get branch.<new>.merge` returning nothing in E25.
2. **Name the commit in the post-write verification.** D3 says "Verify the resulting checkout, branch and common directory". The code also checks the commit (`workspace_service.dart:824, 826-829`). Add "and starting commit" so the verification visibly matches the pin.
3. **Mirror the pin in ADR 0022 during apply.** The ADR's creation paragraph (`docs/adr/0022-derived-projects-and-frame-preferences.md:26`) says only "Check the base branch and destination before confirming". Add one sentence: the write starts from the checked commit, not the branch name. Future Git actions (C8) can then cite it.
4. **Optional spec scenario.** *Successful creation* covers the pin loosely. A scenario such as "Base moves after confirmation" would map one-to-one onto the test in Moderate 1. It isn't required, because the existing THEN already says "starts at the selected local tip".

## Verdict

VERDICT: APPROVE_WITH_CHANGES

## Required Changes

1. **Plan and test the pinned start (Moderate 1).**
   - **In `tasks.md` under `## 7. Create a worktree`, add:**
     - "- [ ] 7.3 Write a failing race test for owner item 536: move the base inside `beforeWrite` and assert that the new branch and checkout HEAD equal the verified commit, the moved base keeps its new tip, and the outcome is opened. Make `_HeldWriter` in `project_create_test.dart` write from `commit` rather than `refs/heads/$base`. Rename the writer test 'E25 creates from the full local ref without running hooks' to 'E25 creates from the verified commit without running hooks'."
     - "- [ ] 7.4 Pass the verified commit ID to `git worktree add -b` in `GitInstallation.addWorktree`, keeping all revalidation in `GitWorktreeWriter.create`. Verify 7.3 and E25–E27 green, then rerun task 9.1's checks."
   - **In the Test map:** Keep E25 mapped to *Successful creation*. Record the new race test name under that row's test file, or add a row for it.

CHANGES_APPLIED: yes

## Rebuttals

Moderate 1 fixed in tasks 7.3 and 7.4. The E25 integration test moves the base at the final write barrier. Before the fix it returned `unknown` instead of opening the checkout.