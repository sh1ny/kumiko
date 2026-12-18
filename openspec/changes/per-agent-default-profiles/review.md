# Review

## Metadata

- **Round:** 4
- **Prior round:** Rounds 1–3 returned REVISE. Round 1 identified identity, bounds, naming and recovery issues. Round 2 identified stale selections, Continue, unsupported kinds, encoded bounds and refresh failures. Round 3 identified picker inconsistencies and blocking issues in the expanded settings scope. The owner split that scope into `profile-settings` and authorized this confirming review.
- **Reviewer:** cross-model CLI (OMP)
- **Reviewed:** `proposal.md`, `design.md`, all three specification deltas, corresponding current specification requirements, the approved `design/per-agent-default-profiles/index.html`, the architecture ADR index, relevant provisions of ADRs 0001, 0002, 0003, 0008 and 0017, the M2 and Later roadmap entries, the cited Dart source ranges, and the three named Dart and Flutter skills. The review environment refused local Git queries, so independent tracked-file and symlink verification was unavailable. It also provided no `openspec context --json` command. No external store references were identified. The separate `profile-settings` design and drawing were excluded.

## Findings

### Critical (blocking)

None.

### Moderate

**M1. D8 still assigns Edit and Remove to built-in profiles.**

The split removed the editable-built-in design and specification requirements, but D8 still describes the section as having “Set default, Start, Copy, Edit and Remove per row.”

The current `agent-runtimes` specification requires read-only built-ins at lines 51, 77–81, 246 and 268. The approved drawing distinguishes the actions: built-ins offer Copy, while user profiles offer Edit and Remove (`index.html:169-175`). The existing dialog makes that distinction too (`runtime_profiles_dialog.dart:383-404`).

Following D8 literally would expose actions that the host must refuse. State the supported row actions separately for built-in and user profiles. Keep the unsupported-kind exception already specified in D8. Editable built-ins belong to `profile-settings`.

**M2. The missing-default sequence diagram still continues after an invalid selection.**

D7 and the new specification scenarios correctly distinguish a rejected selection from a failed write for a valid selection. The diagram now carries the selected kind, but its response still says `ok (or error shown, start continues)` and unconditionally proceeds to `agent/start`.

That contradicts the new invalid-selection and host-loss scenarios. A desktop following the diagram would issue a start after the host had rejected the selection or after the write outcome became unknown.

The decision summary also says “three setDefault outcomes,” while D7 defines four.

Make the diagram distinguish the four outcomes or explicitly restrict it to the successful-write path. Correct the summary count.

### Suggestions

**S1. Keep the rename fixture in the implementation tasks.**

Use a default whose generated ID differs from both its original and edited names. Rename it, remove it, restart the host and assert that the latest name survives. The current missing-name scenario covers removal and restart but not updating an existing default's stored name. Built-in reset coverage belongs to the separate settings change.

**S2. Keep the architecture ownership update in the implementation tasks.**

`openspec/architecture.md:63` still describes `default_runtime` as live state. Update it when implementing the migration to identify `runtime_default` as authoritative and the old setting as historical. Retain the current read-only, memory-only built-in description until the separate settings change alters it.

## Verdict

VERDICT: APPROVE_WITH_CHANGES

## Required Changes

1. Amend D8 to state that supported built-ins offer Start, Copy and Set default when not already selected; supported user profiles offer Start, Edit, Remove and Set default when not already selected. Preserve the existing unsupported-kind exception. Make the D8 summary consistent with the distinction.
2. Amend the missing-default sequence diagram so an invalid selection or lost connection cannot reach `agent/start`. Either show D7's four outcomes explicitly or label the diagram as the successful-write path and remove the unconditional error continuation. Change D7's decision-summary entry from three outcomes to four.

CHANGES_APPLIED: yes

## Rebuttals

Round 3 disposition:

- **C1–C4:** The editable-profile, permission-enforcement, built-in composition and runtime-qualification decisions moved to `profile-settings`. They are outside this verdict. The remaining built-in action inconsistency is recorded as M1 above.
- **M1, M3–M7, M9:** The settings-specific findings moved with the split. D7 now specifies the remaining missing-default Add path's save order, same-ID retry, partial success and unknown outcome.
- **M2:** Substantively fixed. D7 retains the original ID, kind and checkbox state; D4 validates the pair atomically; the specification distinguishes invalid selections from write failures and covers removal after a successful write and Continue after a failed refresh. The diagram and decision summary still need the correction in M2 above.
- **M8:** Fixed for the retained scope. The removed-default scenario separates identity from the reason, the picker excludes unsupported kinds, and the proposal states the automatic-selection rule. The other cited discrepancies moved with the settings scope.
- **S1–S2:** Accepted for implementation tasks, with the narrower scope described above.
- **S3:** Moved to `profile-settings`, where runtime qualification and behavioral coverage belong.

The remaining required changes reconcile the design with decisions already approved by the owner. Neither reverses a user decision.