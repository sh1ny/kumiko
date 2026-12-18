# Review

## Metadata

- **Round:** 3
- **Prior round:** Round 1 returned REVISE over profile identity, bounds, missing names and recovery. Round 2 returned REVISE over stale picker selections, Continue, unsupported kinds, encoded bounds, refresh failures, automatic selection and claims. The owner authorized a third review after fixes and expanded the scope to editable profiles and shared settings.
- **Reviewer:** cross-model CLI (OMP)
- **Reviewed:** `proposal.md`, `design.md`, all three specification deltas, corresponding current specification requirements, both approved HTML drawings, the architecture ADR index, relevant provisions of ADRs 0001, 0002, 0003, 0008 and 0017, the M2 and Later roadmap entries, the cited Dart source ranges and related launch and validation paths, the three named Dart and Flutter skills, and the `codex-session-speed` proposal and design for the ownership boundary. The review environment refused local Git queries, so independent tracked-file and symlink verification was unavailable. The environment also provided no `openspec context --json` command. No external store references were identified.

## Findings

### Critical (blocking)

**C1. The specification still requires the host to refuse the built-in edits this change introduces.**

The `agent-runtimes` delta adds "A built-in profile can be edited and reset" without modifying three existing requirements:

- `openspec/specs/agent-runtimes/spec.md:51` says built-in profiles SHALL be read-only.
- `:77-81` requires the host to refuse a request to change or remove a built-in profile and leave it unchanged.
- `:246` and `:268` independently require read-only Codex and OMP built-ins.

These requirements survive application of the delta. A host that implements D13 will fail the existing contract. A host that preserves the existing contract will fail the new one.

The existing OMP argv scenario at `:43-47` also promises exactly the profile's arguments, whereas D16 adds settings arguments. That scenario needs to distinguish an unset profile with no inherited setting from one with resolved settings.

Modify the existing detection and argv requirements in the delta. Preserve native discovery, absolute executable selection, adapter arguments and the protections against private installations. Replace the read-only scenario with edit, reset and refusal cases that distinguish the detected base from the user's overrides.

**C2. The approved Permissions level can be bypassed through Arguments.**

D12 rejects a managed flag only when its corresponding profile field is set. D14 resolves Permissions from the all-agents setting when that field is unset. D16 places the generated arguments before the user's arguments.

For example:

1. An existing OMP profile contains `--mode rpc --approval-mode yolo`.
2. Its new Permissions field is unset, as the migration requires.
3. The user sets Permissions for all agents to Ask.
4. The row now says it follows Ask.
5. The host generates `--approval-mode always-ask` and also passes the existing `--approval-mode yolo`.

Nothing in the design establishes which value OMP uses or requires a refusal before launch. The same conflict is possible when a previously saved profile inherits a newly changed global setting. Save-time checks alone cannot cover it.

This is not limited to one argument spelling. `omp_session_file.dart:85-95,109-128` accepts both separate values and `--flag=value` for the relevant flags. Existing profiles are not hypothetical: these arguments are already valid on Continue.

The approved drawing's final decision and C11 say Model, Effort and Permissions are never set through raw arguments. D12 permits precisely that when the field is unset.

Define the managed arguments and their accepted forms per runtime. Reconcile existing profiles without silently rewriting them. Validate the effective launch, including inherited settings, on both start and Continue. A conflicting profile must not start with a less restrictive policy than the one the desktop reports. Give the user a reason naming the conflicting field and argument and a way to correct it.

Add deterministic tests for both flag spellings, a migrated profile, a global change after save, an explicit profile override and Continue. Include the case where the conflicting argument requests Full access and the resolved setting is Ask.

**C3. A saved built-in override cannot be reconstructed reliably from the proposed storage and launch contract.**

D13 says it stores only changed settings and overlays them on detection. The proposed schema has an empty-executable sentinel but does not define the representation or merge rules for the other existing fields.

The distinction matters because a built-in already has required launch arguments:

- Claude Code runs Node with the detected adapter script as its first argument (`adapter_detector.dart:188-190`).
- Codex has `app-server` (`adapter_detector.dart:242`).
- OMP has `--mode rpc` (`adapter_detector.dart:392`).

The approved form describes Arguments as extras after Kumiko's own. The current host launches `profile.executable` followed by `profile.args`, with the OMP resume selector added afterward (`agent_service.dart:1235-1249`). The current store requires non-null name, executable, arguments and environment (`store.dart:107-116`). Domain validation rejects an empty executable (`profile.dart:180-209`).

An edit that changes only the Claude model must neither persist yesterday's detected Node and script paths nor replace the required script argument with an empty list. An edit that adds an argument must not duplicate the script on subsequent saves. The same problem applies to the native runtimes' required arguments.

There is also no defined read path for the overrides at launch. Today `find()` returns a detected profile before looking at stored rows (`runtime_profile_service.dart:138-151`). D13 explicitly changes `list()` but does not establish that `find()`, default resolution, explicit start, Continue and Copy all consume the same effective profile.

Define the stored override shape, including unchanged versus explicitly cleared values, and one host-owned composition rule used by every profile lookup. Separate detected launch arguments from user extras. Specify how the editor obtains editable values without saving a resolved snapshot as overrides, how validation treats the internal sentinel, and how Reset restores the detected profile.

Test a settings-only edit, extras, clearing an override, repeated edits, Reset, disappearance and redetection at a different path. Assert the actual argv and environment on start and Continue, not just the list response.

**C4. The settings capability policy conflicts with the existing Claude qualification requirement.**

D15 declares availability through a fixed table per runtime driver. D16 applies Claude settings after `session/new` or `session/load`. A3 proposes checking the qualified adapter during implementation.

The current `agent-runtimes` requirement "Runtime capabilities are claimed only from evidence" restricts Claude capabilities to those advertised by the actual adapter and qualified for its reported name and version. Unqualified versions receive only the safe baseline. The architecture records that restriction under ADRs 0004 and 0012 (`openspec/architecture.md:186,282,293`).

A fixed table for `claude-code` cannot distinguish the detected qualified adapter from a user profile launching an older or different adapter. Both profiles have the same kind. A successful check against one installed adapter does not authorize a model change or `bypassPermissions` on the other.

The approved drawing also calls for checking each mapping against the installed runtime during design. A3 and A4 explicitly leave the Claude session behavior and OMP approval behavior unverified. In particular, receiving a mode named `default` does not by itself establish the drawing's promise that Ask requests permission before edits and commands.

Define the distinction between options the form can offer, capabilities the actual session has established and settings the runtime has confirmed. Preserve the existing Claude advertisement and qualification gates. Specify what happens when the live adapter lacks an advertised mode, reports another setting, rejects the request or never answers. Do not make the session usable or insert a successful session record before the required checks pass. Preserve the saved record on a failed Continue.

Record the evidence for each enabled mapping, including OMP's approval semantics. Keep an unverified mapping unavailable. Add host tests with qualified, unqualified, missing-capability, rejection and mismatched-response fixtures, including cleanup and saved-session preservation.

### Moderate

**M1. The profile revision does not identify the effective configuration needed by `codex-session-speed`.**

The ownership split is clear: this change supplies the fields and a comparable revision; `codex-session-speed` applies Codex settings and owns prepared processes. The proposed revision is insufficient for that consumer.

D12 raises a row's revision on save. D13 deletes the row on Reset. D14 changes inherited Permissions through a separate setting without changing any profile row.

The other design's D6 and D7 key a prepared process by workspace, profile ID and revision. Its D1 and D3 make the launch environment depend on the resolved sandbox. Its A4 explicitly relies on the revision supplied here.

A profile with unset Permissions can therefore have the same ID and revision before and after the global setting changes from Full access to Accept edits. The prepared process was created under a different launch policy, but its key still matches. Reset followed by another edit can also reuse an earlier row revision.

Agree on an effective-configuration identity that changes when relevant inherited settings change and cannot collide across reset or deletion and recreation within a host run. Alternatively, define an explicit invalidation contract that `codex-session-speed` consumes in addition to the row revision. Record the boundary in both plans without moving Codex application logic into this change.

Cover a global change, Reset, removal and recreation, and an unrelated profile edit. Verify that a stale prepared process cannot be claimed under changed settings.

**M2. The picker still has contradictory refusal and identity contracts.**

Round 2 C1 is fixed at the host write boundary. D4 requires `{id, runtimeKind}` and checks both atomically. The new cross-kind scenario is appropriate.

D7 still says the picker returns the ID and checkbox value only. The missing-default sequence diagram still sends `runtime/setDefault {builtin:codex}`. An unscoped picker must retain the selected row's original kind through the mutation and launch; looking it up later reintroduces the race.

D7 also says an `RpcException` refusal still starts the selected profile. Flow & State Gaps says refusal for a removed or reused ID starts nothing. The workbench scenario "Making it the default is refused" is unconditional, while the new `agent-runtimes` scenario requires no session after a cross-kind refusal.

Define the picker result as the original ID, kind and checkbox state. Distinguish an invalid selection from a failed default write for a still-valid selection, with protocol reasons the desktop can distinguish. Update the diagram and scenarios. Apply the same rule to the profiles section and recovery paths.

The successful-write/list-failure rule now separates label refresh from authorization correctly. The requested Continue variant is still missing. Exercise it with controlled completions and assert that the original native thread is continued exactly once. Also cover removal after a successful write but before the explicit start.

**M3. The form's default checkbox has no save or failure contract.**

The approved second drawing and the workbench delta require **Default for <agent>** on the shared form. D7 describes a special checkbox on the missing-default Add path. D8 and D12-D17 do not say how the ordinary form changes a default.

The existing controller saves a profile and sets a default through separate host operations, each followed by a list (`workbench_controller.dart:960-973`). D3 can also create a default during save. The following cases have no specified outcome:

- The user edits the current default, clears the checkbox and saves. The design has no operation to clear a stored default.
- The user checks the box on a non-default profile. Saving succeeds, but setting the default fails.
- The user adds the first profile for a kind with no stored default and clears the box. D3 still chooses it.
- A missing-default Add operation saves the profile, then loses the host before the default change is acknowledged.

Define when the checkbox is enabled, what clearing it means, and how it interacts with the mandatory first-profile rule. Specify the save/default operation order or atomic write, partial success reporting and recovery after an unknown outcome. Make the editor retain enough information to avoid creating a duplicate profile on retry.

Add widget and host scenarios for these cases, including cancel without mutation.

**M4. The option report cannot express the proposed model availability, and the Codex scenarios disagree about what is actionable before the next change.**

D15 defines `models` as a list of names, empty until a report arrives. It also says Codex models are unavailable with a reason until `codex-session-speed` ships. An empty list cannot distinguish those states or carry a reason.

The form requirement always offers **Other...** and requires a typed Codex model to save. The built-in scenarios require choosing Codex Full access and displaying Reset. D15 says all Codex levels are unavailable, and the same form requires unavailable levels to be disabled.

The host can accept and retain settings it cannot currently apply, but the specification needs to say so explicitly and distinguish such storage tests from actions the current desktop can perform. Otherwise the desktop must either enable an unavailable setting or fail the specified interaction.

Define model support and its reason independently of the reported model list. Decide whether an unavailable model field permits saving a value for later use, and describe how the form explains that the resulting session cannot start. Specify what happens to an existing unavailable selection, and how changing the global level affects agents that cannot honor it.

Use reachable form scenarios for this change and separate protocol fixtures for stored settings that the form cannot currently select. Add a pre-`codex-session-speed` Codex start and Continue test with unset settings, and another with an unavailable explicit or inherited setting.

**M5. Command display and editing still expose Node for user-created Claude profiles.**

The approved drawing shows both the built-in Claude Code profile and `claude-opus-long` with command `claude`. Its decisions put Node and the ACP script under Advanced. The workbench delta says paths, Node and adapter scripts appear only there.

D17 special-cases only the Claude built-in. Other rows use the basename of `profile.executable`. The current `agent-runtimes` specification explicitly supports user profiles whose executable is `node` and whose first argument is the ACP script. Copying today's detected Claude profile produces that shape as well.

D17 would display `node` on those rows. If A3 finds that the adapter supports a configurable Claude program, D13 also provides no separate stored field for that program while retaining the Node executable and script.

Specify how the form represents the agent-facing command separately from the adapter launch description, for both built-in and user profiles. Preserve existing custom argv profiles without guessing how arbitrary wrappers work. Reconcile the drawing's Advanced Node override with D13's requirement to Copy before changing it.

Add a widget fixture for an existing Node-backed Claude user profile and a copy of the detected built-in. Verify that a settings edit preserves the actual launch description and that neither row exposes the Node path.

**M6. The encoded-size proof does not cover the new editable built-ins or the complete response.**

Round 2 M3 is fixed for the default entries themselves. D4 now uses the encoded profile cap and bounds the reason. The expanded design introduces another gap.

D4 estimates the existing profiles at about 770 KiB, which allows little beyond 64 maximum-size user profiles. D13 now permits three edited built-ins outside the user cap. Each can carry user arguments and environment overrides, and its effective representation also includes detected values.

The 12 KiB check cited at `profile.dart:244-249` applies to the JSON object passed to validation. It does not show that an effective built-in assembled after detection is bounded by the same limit. It also does not establish that an older maximum-size profile remains valid after new fields and revision are serialized.

Specify a bound for the effective encoded profiles, including edited built-ins, settings, revisions and detected launch data. Define the outcome when redetection makes an existing override exceed that bound. Preserve valid migrated profiles. Recalculate the complete control response, including options, defaults and the JSON-RPC envelope, against `frame_codec.dart:10`.

The boundary test should include 64 maximum-size user profiles, three maximum-size effective built-ins, maximum defaults, maximum options and escaped strings together. Test the actual encoded response rather than adding estimates.

**M7. The new settings operations lack failure scenarios and cache invalidation rules.**

The expanded design adds persistent profile changes, Reset and `runtime/setAllAgentsPermissions`, but the Failure & Visibility table covers none of their write failures or unknown outcomes. The State & Ownership table and D6 list refresh triggers that omit the new global mutation. The model cache changes when a driver reports models, but the design gives the desktop no rule for obtaining that report while the form is open.

This matters most for Permissions. After a successful global change followed by a failed list, the form can still show the old inherited level while the host applies the new one. `refreshRuntimes` currently leaves `_runtimes` untouched on an RPC failure (`workbench_controller.dart:938-958`). A plain refresh does not establish the proposed failed-list display behavior.

Specify refresh and invalidation for each new mutation, including a failed write, a committed write followed by a failed read, and host loss before acknowledgement. Distinguish an unknown effective level from a known previous one. Prevent a late list response from restoring older settings after a newer mutation. Define when newly reported models become visible.

Add deterministic controller and widget tests using controlled completions. Include global set and clear, Reset, failed save and an older list completing after the mutation. Do not use real-time waits.

**M8. Several specification scenarios and source claims still need correction.**

- The `agent-runtimes` scenario "Default user profile removed" requires a reason naming `codex-nightly`. D4 deliberately excludes IDs and names from `reason`. Require the response's identity fields to name the profile and the UI to compose them with the reason, or change the bounded reason contract.
- The workbench scenario "Built-in row after a change" says setting Permissions produces Full access. Its precondition does not specify Full access. Saving Ask must not produce that summary.
- The picker requirement says it lists every profile, while the unsupported-kind requirement excludes unsupported profiles. Qualify the picker requirement as every supported profile.
- The proposal says the first profile saved for a kind with no stored default becomes its default. D3 prefers a detected built-in and then the earliest stored user profile. The proposal needs the same preconditions as the corrected first-save scenario.
- Context says the current built-in row offers only Copy. `runtime_profiles_dialog.dart:383-404` also offers Set default on a non-default built-in. The accurate claim is that Copy is its only editing action.
- Context cites `adapter_detector.dart:139-189` for the Claude script argument. The executable appears at `:189`, but the argument itself is at `:190`.
- D14's claims about today's Claude and OMP permission defaults have no corresponding source citation or assumption. The OMP Continue allowlist establishes accepted argument names, not what the runtime does when they are absent. Identify the evidence or make the behavior an explicit qualification assumption.

These discrepancies affect implementable tests and the interpretation of the user-approved settings, rather than wording alone.

**M9. The added settings scope is missing carried constraints that protect the approved behavior.**

C9-C11 record the ownership split, inheritance and rejection of raw setting arguments. They do not carry the following new invariants:

- Editing a built-in stores overrides without freezing detected executable and adapter paths. Reset removes the overrides without removing the detected profile.
- A runtime that cannot honor a resolved setting must not silently launch with another setting. This includes a profile inheriting a global level.
- A session's effective settings must not change underneath a running session merely because a profile or the all-agents level was edited.
- The settings implementation must not rewrite the user's native runtime configuration files, the rejected alternative in D16.

These are precisely the constraints a later settings panel or runtime integration could break. Add each with one destination in the appropriate specification requirement or host documentation. Make C11's destination actually state its prohibition once C2 is resolved. Include the effective-revision guarantee from M1 at the agreed ownership boundary.

### Suggestions

**S1. Keep the rename fixture from round 2.**

Rename a default whose generated ID differs from both display names, remove it, restart and assert that the latest name survives. Include a reset of a renamed built-in so its last-known name follows the detected name again.

**S2. Update the architecture ownership and bounds entries during implementation.**

`openspec/architecture.md:63-64,237` still describes a live global setting, read-only memory-only built-ins and refusal of built-in saves. The implementation tasks should update those entries alongside the migration, including durable built-in overrides, global Permissions, the effective-profile bounds and the model cache.

**S3. Keep qualification evidence separate from automated behavioral coverage.**

The installed-runtime checks in A3 and A4 establish which mappings may be enabled. They do not replace automated tests for argument construction, capability refusal, response mismatch, process settlement, editor state and inheritance. Map those behaviors to host, domain and Flutter tests. Reserve owner tasks for the approved visual evidence and judgments that require the owner.

## Verdict

VERDICT: REVISE

## Required Changes

CHANGES_APPLIED: n/a

## Rebuttals

Round 2 disposition:

- **C1:** Partially fixed. D4 now checks the expected kind and ID atomically. The picker result, sequence diagram and refusal contract still need alignment. See M2.
- **M1:** Fixed. D5 and the new Codex Continue scenario treat a saved ID of another kind as missing and preserve the original native thread.
- **M2:** Fixed in D8 and the unsupported-group requirement. The unrestricted wording of the general picker requirement remains in M8.
- **M3:** Fixed for encoded default entries and fixed reason text. The new editable built-ins and settings expand the transfer beyond the revised calculation. See M6.
- **M4:** Partially fixed. D7 and Flow & State Gaps now separate a committed write from label refresh. The Continue failure scenario and refusal distinctions remain open in M2.
- **M5:** Fixed in the automatic-selection scenarios, including saving after removal of the only default. The proposal still needs the qualification in M8.
- **M6:** Fixed for the editable kind citation, the new Claude fallback rule and the missing-executable diagnostic. The widened scope introduces the separate claims listed in M8.
- **S1:** Still applicable. The author intends to carry the rename fixture into implementation tasks.
- **S2:** Still applicable. The architecture update now also needs to cover editable built-ins and settings.

The new profile-settings scope introduces blocking conflicts in the current specification, permission enforcement, built-in composition and runtime qualification. The owner authorized this third review after the previous escalation. Return these findings to the owner before proceeding.