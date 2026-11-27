# Review

## Metadata

- **Round:** 5
- **Prior round:** Round 4, REVISE.
- **Reviewer:** Independent static review (OMP / Codex).
- **Reviewed:** Proposal, design, tasks, `.openspec.yaml`, round 4 review, roadmap, strategy, `AGENTS.md`, direction decisions and parked layout spec, six cited ADRs, built workspace, agent and terminal contracts, all nine mockup sources, relevant generated HTML and current-tree source. No scripts or browser checks were run. Task 1.1 records the PR diff check; this round did not independently inspect PR #51.

## Findings

### Critical (blocking)

**C3. Sleep reports shells ended before the host confirms termination.** Round 4 C2’s admission gap is resolved. D58 and roadmap change 9 require one all-or-none admission with current prompt evidence for every shell. D58 also tests refusal when one shell loses evidence and selection on either side of admission. The remaining gap is after admission. D58 says selecting the surface *during* close shows every shell as ended. The current host enters `closing` before asynchronous settlement, sends `terminal/exited` only after confirmed cleanup, and can instead send `terminal/closeFailed` (`packages/host/lib/src/terminal/terminal_service.dart:653–665,736–794`). If one shell settles and the other cannot be confirmed gone, the existing plan reports both ended. Keep the owner’s all-or-none admission rule. Define the post-admission closing and cleanup-unresolved states in D58 and change 9. Show a shell as ended only after host confirmation. Add a deterministic two-shell test that selects the surface while settlement is pending and then sees one shell settle and the other report unresolved cleanup.

### Moderate

- **M13. The retained chat and native history wording are fixed, but the wake instructions still promise automatic restart.** The final mockup requires **Start a new shell**, and `smoke.mjs:379–385` exercises it. The wake toast says focusing a terminal starts a new shell (`_src/final.html:162`), and the overview repeats that claim (`_src/index.html:208`). Use the explicit action in both places and name it in D58 and change 9. The built *Reopen restores terminal arrangement, not processes* contract already requires an explicit **Start shell**.
- **M14. A Projects Tasks link opens the wake view if its checkout is asleep.** `K.init` accepts `view=tasks`, then overwrites it with `wake` for any linked sleeping checkout (`_src/kit.js:673–675`). A `#co=mythspine&view=tasks` link therefore opens the checkout surface after wake, not Tasks. Preserve the requested view and add a smoke case for that combination. Round 4 M10’s Planning filter fix is resolved separately.
- **M15. The final mockup still makes personal agents an M2 exit criterion.** The roadmap moves personal agents to M3, but `_src/kit.js:129,144,574` gives M3 its old title, lists `personal-agents` among the current milestone’s changes and includes “Personal agents respect their permissions” in M2’s exit criteria. The new test at `_src/smoke.mjs:387–393` requires that obsolete criterion. Keep the test that limits the outcome to Kumiko M2, but align the milestone text and assertion with the owner’s move to M3.
- **M16. The no-sample-tasks fix covers Tasks but not Planning.** `_src/kit.js:513` hides Tasks rows on first launch, but a user can open Planning and select the current cycle without clicking **Show the sample projects**. The board still renders sample issues (`_src/final.html:264–278`, `_src/kit.js:581–593`). Apply the first-launch gate to that path and extend the smoke check beyond the default PR tab.

### Suggestions

- **Round 4 M8, M10, M11 and M12 are resolved.** The stub clears focus on repaint, so the background-wake check requires focus to be set again. Planning Tasks applies its link filters without changing Projects. D60 and change 6 preserve the channel split and the OMP native-output limit; D60 and the exit criterion distinguish acknowledgment from native completion. D56 and change 8 retain a saved subfolder as its own selectable folder row with its original panes and targets, without duplicating its worktree.
- **The round 4 task 1.1 / A1 suggestion is addressed.** Both now cite the PR’s own diff at `b537662` and limit the claim to that head. D56 and change 8 also correctly limit the format 1 discard exception to the store v4 migration. D7 marks the Codex ACP recovery path superseded.
- The overview change list has its own horizontal overflow. The 1280 px browser result is recorded in the task map; this round did not repeat it.

## Verdict

FULL and `skip_specs: true` remain appropriate. The owner’s sleep decision stands. The plan must distinguish admission from confirmed termination before it can specify a truthful wake and cleanup path.

VERDICT: REVISE

## Required Changes

Not applicable for this verdict. See the findings above.

CHANGES_APPLIED: n/a

## Rebuttals

None.