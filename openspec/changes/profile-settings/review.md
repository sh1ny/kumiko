# Review: profile-settings

- **Round:** 2
- **Reviewer:** OpenAI Codex / GPT-6.3 Astra

## Summary

The revision resolves the main Claude session-registration defect, defines combined settings confirmation, and substantially improves built-in composition, mutation atomicity and recovery.

Two blocking problems remain. The proposed settings event has no delivery-order guarantee relative to the ready state, and the OMP approval policy contradicts an existing specification that the change does not modify.

The owner's decisions are preserved. Neither blocker requires reversing them.

### Round 1 disposition

| Finding | Status | Assessment |
|---|---|---|
| C1 | Closed | D7 defers readiness until after attachment and confirmation, using the existing registered-session lifecycle. |
| C2 | Partial | Attachment and run identity are addressed. Delivery before ready is not guaranteed. See C1 below. |
| C3 | Closed | D7 requires final combined confirmation and includes the later-reset scenario. |
| C4 | Closed | D7 defines session-specific advertisement, qualification and failure behavior. The ADR amendments are explicit. |
| C5 | Closed | D13 puts self-contained settings tokens first. Configuration precedence is an explicit qualification assumption rather than an established fact. |
| M1 | Closed | D3 defines the shared argument projection and standalone copies, including the Claude program override. |
| M2 | Closed | D10 builds and validates the response inside the mutation transaction. |
| M3 | Closed | D10 covers reconciliation and model reports, defines equal generations and retains the shown list on failure. |
| M4 | Open | The revised status-size calculation is still incorrect, and built-in decoding remains unspecified. See M1. |
| M5 | Closed | Retained edits are separate from launchable profiles and default resolution. |
| M6 | Closed | D4 and the revised scenarios distinguish unapplied Codex settings from an effective level. |
| M7 | Closed | D5 defines resolved-launch fingerprints, including equivalent fallbacks and unapplied settings. |
| M8 | Closed | D6 defines token spans, ambiguous conversions and explicit removal. |
| M9 | Closed | D1 explicitly guards the early handler and defines loading, modal and focus behavior. |
| M10 | Partial | The request timeout and deterministic no-answer fixture are specified. The claimed stalled-consumer recovery is not established. See M2. |
| M11 | Partial | Most citations are corrected. Several remaining claims still exceed their cited evidence. See M5. |
| M12 | Partial | The principal ADR amendments and previously requested constraints are present. The OMP extension exception is missing from carried constraints. See M6. |

### Earlier `per-agent-default-profiles` round 3

The repository reader rejected both historical reads at `6e3c190`. I used the archived review's disposition at `openspec/changes/archive/2026-12-19-per-agent-default-profiles/review.md:61-64` and the current design's closure table.

The following assessments are therefore **provisional**. I could not independently compare the original wording of every historical finding.

| Finding | Assessment |
|---|---|
| C1 | Closed for the identified read-only built-in requirements and ADR amendment. |
| C2 | Partial: managed argument enforcement is defined, but the existing OMP approval requirement contradicts it. |
| C3 | Closed for detected-base preservation and per-field composition. |
| C4 | Closed for Claude qualification and confirmation. |
| M1 | Closed for launch fingerprint semantics. |
| M2 | Handled in the preceding change according to its archived disposition. |
| M3 | Closed for atomic save and default selection. |
| M4 | Closed for separating model reports from settings support. |
| M5 | Closed for the Claude program and custom argv distinction. |
| M6 | Open: the resource-bound proof remains incomplete. |
| M7 | Closed for list revision ownership. |
| M8 | Partial: remaining citation discrepancies are listed below. |
| M9 | Partial: the carried constraints omit a deliberate exception. |

The external adapter observations are appropriately identified as provisional evidence in A1–A3. The qualification tasks must establish them before the corresponding support claims ship. I did not inspect installed third-party packages.

## Findings

### C1 Critical: Enqueuing the settings event does not guarantee its delivery before ready

`openspec/changes/profile-settings/design.md:216,276-286` requires the host to enqueue the settings event and then call `ready()`.

`openspec/changes/profile-settings/specs/desktop-host-protocol/spec.md:89-96` requires the desktop to **receive** the settings before the ready state.

Those are different guarantees in the current transport:

- `docs/adr/0012-agent-session-transport-and-qualification.md:16` puts transcript events on the data channel and state updates on channel 0.
- `docs/adr/0002-versioned-desktop-host-protocol.md:21-25` requires independent credit and control progress.
- `packages/host/lib/src/agent/agent_service.dart:1668-1669` publishes state through a control notification.
- `packages/host/lib/src/agent/agent_session.dart:287-293` changes the state to idle immediately upon `ready()`.
- `openspec/specs/desktop-host-protocol/spec.md:46-66` requires control to progress even when a data channel stalls.

A Continue can fill its event channel during replay. The host can enqueue the settings record while that channel has no remaining credit, then publish idle through control. The desktop can enable the composer before showing the level or the **Start anyway** warning.

There is a second problem for native starts. Registration currently calls `ready()` for **every** new session (`agent_service.dart:1713-1715`). D7 explicitly changes that for Claude, but D11 also requires OMP and Codex to deliver their settings after attachment and before ready.

**Fix:** Define a readiness barrier for every runtime and every start or Continue. Keep priority control independent of transcript delivery, but require the desktop to withhold usable readiness until it has processed the settings record for that run. Alternatively, define an equivalent delivery guarantee that preserves ADR 0002.

Specify the failure behavior when the event channel closes before the barrier is satisfied.

Add deterministic scenarios for:

1. Ready control arriving before settings data.
2. Continue replay exhausting channel credit.
3. New OMP and Codex sessions attaching after registration.
4. A waived Claude start with delayed settings delivery.
5. The event channel failing before the settings record arrives.

### C2 Critical: The existing OMP specification forbids the approval override this change requires

D13 (`design.md:301-314`) and the runtime delta (`specs/agent-runtimes/spec.md:333-345`) require Kumiko to supply `--approval-mode` on every admitted OMP launch.

The existing `openspec/specs/omp-sessions/spec.md:170-172` requires preservation of the native approval policy. Its *Native policy remains in force* scenario at `:200-203` explicitly states:

> Kumiko adds no approval-mode override

The proposal does not list `omp-sessions` as a modified capability. No delta changes that requirement.

Amending ADR 0018 during implementation does not remove a contradictory normative specification. An implementation following D13 necessarily violates the existing scenario, while an implementation following that scenario cannot enforce the owner's chosen level.

**Fix:** Add an `omp-sessions` delta modifying the approval-policy requirement and its affected scenarios. Distinguish choosing the per-session native approval mode from handling native approval requests. Preserve one-shot decisions, refusal of unsupported dialogs, the absence of synthetic prompts and the warning that Kumiko is not a sandbox.

Include `omp-sessions` in the proposal's modified capabilities and reconcile the corresponding ADR 0018 consequences.

### M1 Moderate: The revised control-message calculation still does not establish its bound

`design.md:473-474` claims a maximum of 768 bytes per status.

The allowances in that same row add up to:

| Component | Bytes |
|---|---:|
| Level and substitution | 40 |
| Escaped model | 512 |
| Effort | 10 |
| Application source | 16 |
| Seven managed flags with fields and conversions | 350 |
| Built-in flags | 20 |
| Fingerprint | 64 |
| Keys and punctuation | 200 |
| **Total** | **1,212** |

That is 444 bytes above the claimed allowance, before accounting for repeat counts.

D6 also says the list reports every match, while the resource table deduplicates matches by flag and adds a count. The wire representation is not consistent between those sections.

Built-ins have a separate unresolved limit. D3 allows encoded edits of 8 KiB plus detected paths. The resource table budgets up to 24 KiB for a built-in. The current decoder rejects any encoded runtime profile above 12 KiB (`packages/host_protocol/lib/src/messages.dart:1885-1890`).

A snapshot can therefore fit the overall control frame while containing an individual profile the peer rejects. The host's precommit frame-size check would not establish that the answer is usable.

The largest-list scenario at `specs/desktop-host-protocol/spec.md:65-68` also combines conditions that cannot all occur under D6: newly saved profiles with managed conflicts are refused, and not every runtime kind has managed flags.

**Fix:** Specify the exact encoded status representation, including deduplication, counts and conversion metadata. Recalculate a conservative bound from that representation.

Define separate validation rules for composed built-ins and stored user profiles, including what happens when copying an oversized composed built-in into a user profile. Cover both encoding and decoding in the boundary test, using reachable maximum states and pre-upgrade fixtures for managed conflicts.

### M2 Moderate: A stalled notification consumer can suspend the settings deadline indefinitely

D7 (`design.md:220`) correctly states that the ACP timeout measures active time. It then asserts that existing consumer and attachment rules handle a stalled desktop.

The cited code does not establish that recovery:

- `packages/host/lib/src/agent/acp/acp_client.dart:352-368` pauses pending timers while consuming notifications and resumes them only after consumption completes.
- `acp_client.dart:551-590` implements the remaining active-time budget.
- `agent_service.dart:1720-1733` makes the attachment timer ineffective once the session is attached.
- `agent_service.dart:2379-2391` explicitly recognizes that draining output may wait indefinitely on desktop credit.
- `openspec/specs/desktop-host-protocol/spec.md:61-80` allows one channel to stop while control and other channels remain operational.

A desktop that stays connected but stops granting credit can leave an attached session in *Starting* indefinitely while an ACP notification blocks consumption. The zero-timeout fixture at `design.md:517` exercises a different case: a peer that sends no answer.

**Fix:** Define the intended behavior under sustained notification backpressure. If a deliberately paused deadline is acceptable, specify the visible waiting state, explicit Close behavior and recovery when credit returns. Otherwise provide a separate bounded startup policy that does not depend on active ACP time.

Test that behavior by withholding credit at a known event boundary, then explicitly restoring credit, closing the session or firing an injected deadline. Do not rely on a real-time expiry.

### M3 Moderate: The existing failure path does not preserve the promised settings failure details

D7 (`design.md:217-220`) sends settings failures through `_finishFailure`. The failure table promises that the pane identifies the field, value and reason.

The current implementation distinguishes restoration failures from ordinary failures:

- `packages/host/lib/src/agent/agent_service.dart:2402-2409` captures `a.restoring`.
- `:2441-2479` preserves a protocol message for selected protocol exception types. For a new session, other failures are reported as `adapter-exited`, with no message.
- `packages/desktop/lib/src/agent/agent_controller.dart:2448-2451` constructs the visible failure from the received error, resume reason and message.

A refused ACP request or `TimeoutException` during a new start can consequently reach the pane as an unexplained adapter exit. A Continue failure can instead be classified as generic resume unavailability.

This matters because `specs/agent-runtimes/spec.md:275-307` requires distinguishable settings failures, including the unanswered request and the field rejected by the adapter.

**Fix:** Specify the settings failure representation and its mapping through termination and desktop presentation. Preserve a bounded, redacted reason, the relevant field and the distinction between settings refusal, timeout and process exit. Define the mapping for both new starts and Continue without weakening existing cleanup handling.

Test the actual desktop-visible error, not merely that the host invokes `_finishFailure`.

### M4 Moderate: The unqualified-start action covers OMP in the workbench contract

`specs/workbench-layout/spec.md:75-77` requires **Start anyway** whenever the adapter is not qualified for settings.

D13 (`design.md:309-313`) also uses `settings-unqualified` for an OMP version below the settings minimum. But D8 permits the waiver only for a new Claude start.

A desktop implementation using the specified failure code to select the action can offer **Start anyway** for an old OMP installation. The action cannot succeed under D13 and would be unsafe if interpreted as permission to bypass OMP admission.

The runtime delta has a related wording problem at `specs/agent-runtimes/spec.md:333-335`: it says old OMP is refused before *the process* starts, although the existing version probe itself launches a process (`agent_service.dart:1155-1170`).

**Fix:** Restrict the workbench action to an unqualified **new Claude ACP start**. Define an unambiguous discriminator in the failure contract, whether by runtime kind and reason or separate error codes.

Add negative scenarios for OMP below the settings minimum, Claude Continue and a qualified Claude adapter that fails settings confirmation. Clarify that the OMP refusal precedes the session process, not the version probe.

### M5 Moderate: Several existing-behavior claims still exceed their citations

The revision corrected most round-1 references. The remaining discrepancies affect implementation or verification.

| Claim | Evidence and consequence |
|---|---|
| `design.md:32` — `runtime_profile_service.dart:294` returns the empty result | The return is at `:293`; `:294` closes the method. Cite `:292-294`. |
| `design.md:41` — Continue returns the session id and event channel like Start | `agent_service.dart:1065-1078` returns `AgentContinueResult` with the event channel, adapter, capabilities, mode and tools. The saved session id is already known. The distinction matters for run identity. |
| `design.md:42` — the new session is bound and inserted at `agent_service.dart:1347-1365` | That range establishes record construction and insertion. Grant binding is separately established at `:1631-1634`. Distinguish these lifecycle steps. |
| `design.md:47` — the cited ACP ranges establish the load timeout and notification pause | The load timeout is at `acp_client.dart:273-281`. The notification pause and resume are at `:352-368`. The cited pending-timer implementation alone does not establish when consumption pauses it. |
| `design.md:308` — generated settings arguments pass the Continue allowlist | `omp_session_file.dart:85-125` rejects values starting with `-` or `@`, and blank values. The proposed Model validator permits such strings. The design also says the check runs on `launchArgs`, which excludes generated settings. |
| `design.md:512` — ADR 0018's consequences establish the extension trust exception | `docs/adr/0018-omp-approvals-and-private-host-tools.md:22-24` discusses runtime configuration, provider setup and native approvals. It does not establish extension behavior or the `-e` trust boundary. |

The OMP discrepancy is particularly important because the proposed Continue scenario at `specs/agent-runtimes/spec.md:347-350` refers to “that profile” immediately after a profile ending in `--append-system-prompt`. The existing Continue allowlist rejects that flag, and the current `omp-sessions` specification requires refusal for unknown flags (`openspec/specs/omp-sessions/spec.md:300-303`).

**Fix:** Correct the references and distinguish verified existing behavior from proposed policy. Specify whether the Continue check applies only to profile arguments or also to generated settings. Give the successful Continue scenario an explicit compatible profile, and retain a separate refusal scenario for incompatible arguments.

### M6 Moderate: The extension exception is a deliberate gap without a carried constraint

D13 (`design.md:313`) explicitly allows user-trusted OMP extensions to change approvals. The mechanism ledger at `:512` deliberately declines to police them.

The carried constraints at `design.md:361-376` do not record this exception. C1 instead states an unconditional guarantee that no argument, environment variable or adapter default may silently override a managed setting.

A future change could reasonably read C1 as requiring Kumiko to enforce policy against extension code, or extend the set of permitted configuration inputs without preserving the qualification boundary.

**Fix:** Add one carried constraint describing the trusted-extension boundary, with one destination, preferably ADR 0023. Qualify C1 so it distinguishes Kumiko's responsibility for selecting and applying the native mode from enforcing the runtime's behavior against arbitrary user-installed code.

### M7 Moderate: The launch settings can be assembled from different revisions

`design.md:139-157` defines one resolver. `:487` says the level is resolved when settings are applied.

For Claude, applying settings happens after attachment. The profile used to select the executable, arguments and environment has already been read and launched before that point (`packages/host/lib/src/agent/agent_service.dart:863-874,1269-1273`).

Consider this ordering:

1. A Claude start resolves profile P, which follows the all-agents level.
2. The adapter starts and creates a session.
3. Before attachment, the user saves P with an explicit Ask override and changes the all-agents level.
4. The session attaches and applies settings.

The design does not say whether application uses the old profile, the new profile or the old profile combined with the newly read all-agents level. It also does not specify which revision the run fingerprint represents.

That distinction can change the permissions applied to the first turn. D5's fingerprint is supposed to describe the actual launch, not an unrelated combination of old and new inputs.

**Fix:** Define one point at which the host captures an immutable resolved launch configuration for each start or Continue. Use that configuration for executable selection, arguments, environment, settings application, confirmation and the run fingerprint. State how an edit after that point affects the current startup and the next launch.

Add an ordering scenario that holds attachment, changes both the profile override and the inherited level, then releases attachment and checks the applied settings and fingerprint.

## Required Changes

1. Establish a cross-channel readiness barrier for all runtimes, including delayed and failed settings delivery.
2. Amend the existing `omp-sessions` approval requirement and reconcile it with the proposed runtime policy.
3. Correct the encoded-size proof and specify built-in decoding and oversized-copy behavior.
4. Define startup behavior under sustained notification backpressure.
5. Preserve actionable settings failures through host termination and desktop presentation.
6. Restrict **Start anyway** to eligible new Claude starts and distinguish OMP admission failures.
7. Correct the remaining source claims and the incompatible OMP Continue scenario.
8. Carry the trusted-extension exception into an explicit durable destination.
9. Define when a launch captures its settings and fingerprint inputs.

VERDICT: REVISE  
CHANGES_APPLIED: n/a