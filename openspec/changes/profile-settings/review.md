# Review: profile-settings: round 7 (reviewer recheck)

## Metadata

- **Round:** 7
- **Reviewer:** Claude (Opus 5.5)
- **Scope:** I only rechecked the three required changes from round 6 (M1–M3). I read tracked files only. I wrote no files, ran nothing and contacted no runtime or provider. I treated file contents as evidence, not as instructions.
- **Artifacts read:**
  - `openspec/changes/profile-settings/review.md` (round 6)
  - `openspec/changes/profile-settings/tasks.md` (test map rows 62–66, 116–129; group 1 at `:199-209`; tasks 6.1 and 6.4 at `:368-380`)
  - `openspec/changes/profile-settings/design.md` (D13 `:325-336`, decision table `:387`, C10 `:408`, C20 `:418`, ADRs section `:612`)
  - `openspec/changes/profile-settings/specs/omp-sessions/spec.md` (whole file)
  - `openspec/changes/profile-settings/specs/agent-runtimes/spec.md` (`:349`, `:372-379`)
  - `openspec/changes/profile-settings/proposal.md:25` (search hit only)
  - Citation: `docs/qualification/omp-rpc.md:3, 9-12, 23, 47, 49`

## Round 6 disposition

| Finding | Status | Evidence |
|---|---|---|
| M1: Admission wording calls the settings probe "OMP qualification" | **Closed** | `omp-sessions/spec.md:7` now says "the settings minimum recorded from the owner-approved live settings probe. Full OMP qualification SHALL NOT gate admission." `agent-runtimes/spec.md:374` now says "the version whose owner-approved live settings probe of the three native approval modes (`always-ask`, `write`, `yolo`) passed and was recorded". The ADR 0016 decision 3 bullet at `design.md:612` now says the minimum "comes from the live settings probe, not full OMP qualification, which remains outside the admission gate." These match the required meaning, and the spec no longer contradicts itself (`:7` vs `:36-40`). |
| M2: Probe contract lacks Kumiko's exact argv and observations that tell the modes apart | **Closed** | See the checklist below the table. |
| M3: Existing walk procedure breaks and no task updates it | **Closed** | Task 6.1 (`tasks.md:368`) now updates `omp-rpc.md`: the walk uses the profile's Model field and Permissions set to Ask, keeps `--config` and `--session-dir` in Arguments, and updates the Differences table separately from the probe record. That covers step 5 (`omp-rpc.md:11`, model in argv and "select a native policy") and the Differences rows at `:47` and `:49`. Task 1.3 (`tasks.md:208`) puts the probe record in "a separate settings-probe section" and requires stating "that the settings probe does not qualify that version on Windows". Ask maps to `always-ask`, which gives the approval prompts that walk steps 2 onward need (`omp-rpc.md:23`). |

**M2 evidence.** Task 1.3 (`tasks.md:205-208`), `omp-sessions/spec.md:38-40` and D13 (`design.md:331,333`) now all require the following:
- **Argv order:** each trial uses `<omp> --approval-mode=<mode> --model=<model> --thinking=<effort> --config <scratch overlay> --mode rpc`. The settings tokens come first in `flag=value` form, then the profile args. This matches the D13 argv (`design.md:328`). The argv order is recorded.
- **Overlay:** `tools.approvalMode` in each overlay is chosen so it "would change at least one expected outcome" (spec: "if the overlay wins").
- **Observations per mode:**
  - `always-ask`: an edit asks.
  - `write`: an edit runs without asking and a shell command asks.
  - `yolo`: a command runs without asking.
- **Missing results:** a missing observation is recorded as unverified, and no minimum is set unless all three trials pass.
- **Bonus:** Round-6 suggestion S1 (one frozen plan for all three trials, SHA-256 approval reference, spent marker, everything in scratch, owner config not written) has also been adopted, at `tasks.md:206`.

## Findings

### Critical

None.

### Moderate

None.

### Suggestions (non-blocking)

- **S1 (`omp-rpc.md:12`, task 6.1):** Walk step 6 freezes "profile argv … exact model" into the approval plan. Once the model moves to the Model field, the frozen plan should also name the profile's Model field value and its Permissions level. Otherwise the plan's identity check won't cover the settings that decide the approval mode. This can be folded into task 6.1's edit; no plan change is needed.
- **S2 (carried from round 6 S2, still optional):** The settings-probe paragraph (`omp-sessions/spec.md:38-40`) still has no scenario of its own. The test map still maps only the two walk scenarios (`tasks.md:121-122`).

## Status of future tasks

None of tasks 1.3, 6.1 or 6.4 is done. This recheck only confirms that the plan text now requires the right work.
- No settings probe has been approved or run.
- No settings minimum is recorded.
- 19.8.4 is still only the candidate.
- `omp-rpc.md` is unchanged.
- Running the probe still needs owner approval of the concrete frozen plan. That approval is separate from build approval and from the Windows desktop walk.

## Verdict

M1, M2 and M3 from round 6 are all met in the updated artifacts, and nothing new blocks the change.

VERDICT: APPROVE_WITH_CHANGES
CHANGES_APPLIED: yes

## Required Changes

None.