# Review

## Metadata

- **Round:** 2
- **Prior round:** REVISE — three Critical findings on profile identity, resource bounds and missing names; seven Moderate findings on selection, recovery, refresh, claims and carried constraints; two suggestions.
- **Reviewer:** cross-model CLI (OMP)
- **Reviewed:** `proposal.md`, `design.md`, all three specification deltas, corresponding current specification sections, the approved HTML mockup, architecture ADR index, relevant provisions of ADRs 0001, 0002, 0003, 0008 and 0017, M2 and Later roadmap entries, all cited Dart source ranges, related validation and recovery paths, and the three named Dart and Flutter skills. The review environment refused local Git queries, so independent tracked-file and symlink verification was unavailable. No external store references were identified.

## Findings

### Critical (blocking)

**C1. The picker can change another agent's default when a selected ID is reused.**

Round 1 C1 is only partially resolved. D11 protects an existing profile against an in-place kind change and makes default availability depend on both ID and kind. It explicitly permits an ID to be reused by another kind after removal. D4 nevertheless retains `runtime/setDefault {id}`, and D7 returns only the picked ID and checkbox value.

Consider this sequence:

1. The missing-default picker displays the Codex profile `work`, with the checkbox ticked.
2. That profile is removed and an OMP profile is saved with ID `work`.
3. The user picks the displayed Codex row.
4. D7 calls `runtime/setDefault` before re-listing. D4 derives the kind from the current profile, so the host changes the OMP default.
5. The subsequent compatible-profile check rejects the Codex launch, but the unrelated default has already changed.

The current host resolves `setDefault` by ID alone (`runtime_profile_service.dart:230-243`). The existing desktop revalidation in `agent_controller.dart:1425-1445,1527-1533` occurs after the picker returns. It cannot protect a mutation performed before that revalidation. An unscoped picker also needs to retain the selected row's original kind rather than infer it from a later lookup.

Carry the selected kind through the picker result and require the host to compare the expected kind and ID atomically before setting a default, or adopt an equally effective identity rule. Apply it to the profiles section as well. A stale selection must change no default and must not launch a replacement profile. Add deterministic scenarios for removal and cross-kind ID reuse while the picker is open, including a ticked checkbox.

### Moderate

**M1. Continue still does not specify how to resolve a saved profile ID reused by another kind.**

D11 addresses default availability, but D5 describes Continue's fallback only when the saved profile is gone. The existing host looks up the saved ID, falls back only on a null result, and checks kind afterward (`agent_service.dart:1020-1038`).

A saved Codex session whose original ID now belongs to OMP will therefore ask the user to select a profile even when an available Codex default exists. Fresh recovery already filters by kind before deciding whether the original profile survives (`agent_controller.dart:1479-1490,1513-1518`).

Define an incompatible saved-profile lookup as unavailable for automatic recovery. Continue should use the compatible default in that case, while an incompatible explicitly supplied selection should be refused without substitution. Add a Codex Continue scenario with a reused ID and an available Codex default, preserving the original native thread.

**M2. The new unsupported-kind policy contradicts the profiles section and picker requirements.**

D4 deliberately withholds unsupported kinds' defaults and refuses to set them. D11 refuses saves of unsupported kinds. The `agent-runtimes` delta preserves previously stored unsupported profiles and their defaults.

The workbench delta nevertheless requires every group, including those named by legacy stored profiles, to show its default or report it missing, offer **Set default** on every other row, and offer **Start** on every row. The picker similarly requires every agent's default to be marked. The desktop cannot distinguish an unsupported kind's stored default from an absent default using D4's response.

This is a reachable upgrade state, not a hypothetical future extension. Current validation accepts arbitrary nonempty kinds (`profile.dart:154-168`), and the current editor already distinguishes unsupported kinds (`runtime_profiles_dialog.dart:450-476,519`).

Specify a read-only unsupported group that identifies the unsupported kind without asserting its hidden default is missing. Define which actions remain available, including removal and copying to a supported kind, and exclude or disable unsupported launch choices. Add an upgrade/widget scenario that proves the stored default remains untouched and the UI does not offer actions the host necessarily refuses.

**M3. D4's encoded-size calculation is incorrect.**

Round 1 C2's unbounded historical-key problem is resolved by restricting admission and reporting to supported kinds. The revised byte estimate is not.

`profile.dart:13-14,180-200` limits the UTF-8 bytes of a raw ID and name, not their JSON-encoded contents. Validation permits control characters that JSON represents using six bytes each. A valid name containing 255 instances of U+0001 and one printable character occupies 256 raw UTF-8 bytes but 1,531 encoded content bytes. That name alone exceeds the Resource Bounds table's claimed 1 KiB per default. Three such names exceed D4's claimed 4 KiB total before IDs, reasons or structural fields are counted.

The existing whole-profile validation does count JSON encoding (`profile.dart:241-245`), so there is a basis for a conservative complete-response calculation. State an enforceable bound for the reason as well, account for repeated IDs or names in it, and calculate the complete response against the 1 MiB control limit. Include maximum-size escaped strings and the maximum profile count in a protocol boundary test.

**M4. The post-write list failure path conflicts with mandatory picker revalidation.**

D7 says a successful `setDefault` followed by a failed list still starts the selected profile. Flow & State Gaps says the desktop lists again before starting and rejects a removed selection. The existing launch path returns failure on a null list (`workbench_controller.dart:1020-1023`), and Continue and fresh recovery explicitly await a new compatible list (`agent_controller.dart:1425-1445,1527-1533`).

The design does not establish whether the failed list is merely a label refresh or the required selection revalidation. An implementation following the existing controller paths can therefore commit a default but fail to start the requested chat, contrary to D7. An implementation that skips validation indiscriminately can admit a stale selection.

Distinguish cache refresh from launch authorization. Specify how a successful mutation establishes the selected profile's identity, how the subsequent explicit start or Continue rechecks it, and how the failure is surfaced without substituting another profile. Add the missing committed-write/list-failure scenario for launch and Continue, using controlled completions. Preserve the existing no-retry rule for host loss.

**M5. Two automatic-selection scenarios still allow contradictory preconditions.**

The revised “Kind with no profile” scenario correctly excludes an existing default. The “First Codex profile saved” scenario does not: it requires the newly saved profile to become the default whenever no Codex profile is detected or stored. Those conditions also hold after the only Codex default was removed. D3 and the missing-default requirements prohibit replacing that row automatically.

Likewise, “Codex added beside existing Claude default” requires a newly detected Codex built-in to become the Codex default without excluding an existing stored Codex default. This contradicts “Later detection does not replace a default.”

Require no stored Codex default in both scenarios and qualify the proposal's corresponding first-save statement. Include a host scenario where the only default is removed and another profile is saved without an explicit default change; the original row must remain missing.

**M6. Some existing-behavior claims remain unsupported or overstated.**

The new citations resolve most of round 1 M5. Three claims still need correction under the review's claims rule:

- Context cites `runtime_profiles_dialog.dart:270-276` for the editable kind field's `onChanged`. Those lines initialize the editor and preserve the ID; `:450-473` contains the editable field and callback.
- D5 says an absent `runtimeKind` means Claude Code “as it did before other kinds existed.” The current start path selects the global default and checks its kind only when `params.runtimeKind` is non-null (`agent_service.dart:818-835`). An omitted kind can therefore select Codex or OMP today. Describe the Claude fallback as the new compatibility rule and specify its test, rather than implying unchanged behavior.
- The mechanism ledger cites D9 for the existing missing-executable diagnostic. D9 is a proposed recovery decision, not evidence of the diagnostic. Cite `packages/host/lib/src/agent/executable_resolver.dart:160-161` or the existing `agent-runtimes` requirement “An unusable adapter executable is reported, never substituted.”

### Suggestions

**S1. Make the last-known-name update rule observable in a rename fixture.**

D1 now supplies the missing name and describes rename and deletion correctly. The new scenario proves deletion and restart, but not a rename before removal. Rename a default whose ID differs from both display names, remove it, restart, and assert that the most recent name survives.

**S2. Keep the architecture ownership table current during implementation.**

`openspec/architecture.md` still identifies `default_runtime` in `setting` as live state owned by `RuntimeProfileService`. Once the migration ships, that row becomes historical and the new table becomes authoritative. Update the ownership entry and runtime-profile bounds alongside the implementation.

## Verdict

VERDICT: REVISE

## Required Changes

CHANGES_APPLIED: n/a

## Rebuttals

Round 1 disposition:

- **C1:** Partially fixed. D11 resolves in-place kind changes and default availability. Cross-kind ID reuse during selection and Continue remains open in round 2 C1 and M1.
- **C2:** Historical growth fixed. The encoded-size claim remains open in round 2 M3, and the unsupported-kind UI contract needs reconciliation in M2.
- **C3:** Fixed by D1, D4 and the missing-name and migration scenarios.
- **M1:** Fixed by D3's common selection rule and the pre-list edit scenario.
- **M2:** Partially fixed. The zero-profile launcher and retained-default cases are covered, but two automatic-selection scenarios still need the same qualification; see round 2 M5.
- **M3:** Fixed by D6 and the cold-open and failed-list scenarios.
- **M4:** Partially fixed. Refusal and unknown outcomes are distinguished; the committed-write/list-failure path remains inconsistent with revalidation. See round 2 M4.
- **M5:** Partially fixed. The start-call, refresh and failed-state citations were corrected. Remaining claim issues are listed in round 2 M6.
- **M6:** Fixed for keyboard behavior, cancellation and preserving the native thread. The shared mutation and revalidation issues are covered separately above.
- **M7:** Fixed by C5–C8 and the revised C1.
- **S1:** Fixed by D2, D3 and the ordering entry in Flow & State Gaps.
- **S2:** Fixed by D10.

This is the second consecutive REVISE round. Stop and escalate the open findings to the user before proceeding.