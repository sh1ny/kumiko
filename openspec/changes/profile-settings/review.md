# Review: profile-settings

- **Round:** 3
- **Reviewer:** OpenAI Codex / GPT-6.3 Astra

## Summary

The revision addresses the central design problems from round 2. The desktop readiness barrier, immutable launch plan, explicit settings failures and OMP approval-policy amendment are the right decisions.

Two blocking contradictions remain in the normative specifications. The protocol still promises an arrival order the transport cannot guarantee, and the new OMP delta prohibits model and effort settings that the runtime delta requires.

The remaining findings concern built-in composition, failure ordering, the managed-argument report and verification. None requires reversing an owner decision.

### Round 2 disposition

| Finding | Status | Assessment |
|---|---|---|
| C1 | Partial | D11 and the agent-sessions delta establish the requested desktop barrier for every runtime. The protocol delta still requires settings delivery before ready. See C1. |
| C2 | Partial | The new OMP delta preserves one-shot decisions, declined dialogs, no synthetic requests and the sandbox warning. Its final scenario prohibits other managed settings. See C2. |
| M1 | Partial | The status budget and composed-profile byte limit are substantially corrected. Copy and argument-count limits remain incomplete, and D6 contains competing report shapes. See M1–M2. |
| M2 | Closed | D7 defines deliberate suspension under credit starvation, visible waiting, Close and recovery. The proposed credit-stall test exercises both outcomes without waiting for expiry. |
| M3 | Partial | The typed failure and desktop mapping cover refusal, mismatch and timeout. Concurrent exit handling can still bypass that mapping. See M3. |
| M4 | Closed | D8, D13 and the workbench scenarios distinguish an unqualified new Claude start from OMP version refusal, Continue and failed confirmation. |
| M5 | Closed | The previously identified lifecycle, ACP timeout, argument-validation and Continue citations and scenarios are corrected. A separate unsupported Context claim remains in M5. |
| M6 | Closed | C15 records the trusted-extension boundary with one destination. D13 and the mechanism ledger agree. |
| M7 | Closed | D15 establishes one launch capture, and the runtime delta tests an edit before attachment against both the applied settings and fingerprint. |

### Earlier `per-agent-default-profiles` round 3

The repository reader rejected both historical reads at `6e3c190`, including the alternative commit selector. I could inspect the archived disposition at `openspec/changes/archive/2026-12-19-per-agent-default-profiles/review.md:59-66`, but not the original review and design at that revision.

The following assessments are therefore provisional rather than an independent verification of every original finding.

| Finding | Assessment |
|---|---|
| C1 | Closed for editable built-ins and the proposed ADR 0012 amendment. |
| C2 | Partial. Managed settings are enforced, but the OMP delta contradicts the runtime contract. |
| C3 | Partial. Detection and per-field composition are defined; standalone copies still have uncovered limits. |
| C4 | Closed for qualification, session-specific advertisement and combined confirmation. |
| M1 | Closed for resolved-launch fingerprints. |
| M2 | Substantively fixed in the preceding change according to its archived disposition. |
| M3 | Closed for atomic save and default selection. |
| M4 | Closed for separating model reports from settings support. |
| M5 | Closed for the Claude program override and preservation of custom argv. |
| M6 | Partial. The corrected frame budget is credible, but individual profile constraints remain incomplete. |
| M7 | Closed for list generation ownership and stale-answer handling. |
| M8 | Partial. See M5. |
| M9 | Partial. See M6. |

The external Claude ACP and OMP observations are appropriately identified as provisional evidence in A1–A3. The qualification tasks must establish those claims before the corresponding support ships. I did not inspect installed third-party packages.

## Findings

### C1 Critical: The protocol still requires settings delivery before ready

`openspec/changes/profile-settings/design.md:290-299` correctly distinguishes host readiness from desktop prompt admission.

The new `specs/agent-sessions/spec.md:48-75` explicitly covers ready arriving before settings, replay exhausting credit, native sessions ready before attachment and delayed **Start anyway** warnings.

But `specs/desktop-host-protocol/spec.md:91` still requires the host to put the event on the channel after attachment and before the session becomes ready. Its scenario at `:96` still requires:

> the desktop receives the applied settings on the session's event channel before the ready state

That is incompatible with both the new scenarios and the existing transport:

- `docs/adr/0002-versioned-desktop-host-protocol.md:24-25` requires independent channel credit and continued control progress.
- `packages/host/lib/src/agent/agent_service.dart:1668-1669` publishes state through control.
- `agent_service.dart:1713-1715` makes new native sessions ready during registration, before attachment.
- `openspec/specs/desktop-host-protocol/spec.md:66` requires control to continue while a data channel stalls.

The testing approach at `design.md:570` also repeats the unconditional ordering assertion.

An implementation that satisfies the new desktop barrier can still fail the protocol acceptance scenario. Making it pass by delaying control would undermine ADR 0002.

**Fix:** Make the protocol distinguish three observable facts:

1. Claude confirmation precedes host readiness, except for an explicitly waived unqualified start.
2. Every run publishes exactly one settings event after attachment, independently of control delivery order.
3. The desktop accepts no prompt until it has processed that run's settings event and received usable host readiness.

Replace the protocol's *Settings before ready* scenario with one that explicitly delivers ready first. Retain the agent-sessions scenarios already added. Correct the ordering assertion in the testing approach.

### C2 Critical: The new OMP approval scenario forbids model and effort overrides

`openspec/changes/profile-settings/specs/omp-sessions/spec.md:37` states:

> Kumiko passes only that session's `--approval-mode`, changes no other OMP setting

However, `specs/agent-runtimes/spec.md:333-345` and D13 require Kumiko to pass `--model` and `--thinking` when those fields are set.

An OMP profile with effort `high` must therefore both receive and not receive a non-approval setting.

The new delta correctly removes the previous prohibition against selecting the approval mode. Its replacement is too broad.

**Fix:** Restrict the prohibition to other **approval-policy** changes. For example:

> Kumiko selects the session's approval mode through `--approval-mode`. It makes no other approval-policy override, writes no native configuration file and creates no synthetic permission request for an operation OMP does not ask about.

Add a scenario with an explicit model and effort alongside the approval mode, confirming that native approval requests still use only the recognized one-shot choices.

### M1 Moderate: A composed built-in can still produce an invalid standalone copy

D3 at `design.md:128-135` and the resource table at `:510-511` claim that reserving 256 encoded bytes establishes that every composed built-in fits a user profile when copied.

The existing domain and decoder enforce more than an encoded byte limit:

- `packages/domain/lib/src/profile/profile.dart:16-23` limits arguments to 256 and environment entries to 128.
- `profile.dart:201-233` validates those counts.
- `packages/host_protocol/lib/src/messages.dart:1179-1197,1874-1890` applies the shared count checks when decoding a runtime profile.

Two small, reachable examples defeat the stated guarantee:

1. An OMP built-in has 255 short extra arguments. Its separate `args` fits the count and byte limits. Copy adds the two detected arguments, producing 257.
2. A Claude built-in has 128 short environment entries and a program override. Copy introduces `CLAUDE_CODE_EXECUTABLE`, producing 129 entries.

There is also an unresolved distinction between persistent environment overrides and the environment constructed for process launch. `agent_service.dart:1097-1118` prepends Node's directory to the inherited `PATH` when the profile supplies none. If D3's `launchEnv` includes that operation, Copy can persist an arbitrarily long inherited path, contradicting the claimed 32-byte increment and freezing a host-specific environment into the copy.

**Fix:** Define and validate the standalone projection against all existing user-profile constraints, not just its JSON size.

- Count detected base arguments when validating a built-in's total argument count.
- Count the synthesized Claude program entry against the environment limit.
- Distinguish stored environment overrides, including the program override, from the inherited process environment. Never persist an automatically constructed `PATH` during Copy.
- Specify the outcome when redetection makes the standalone projection invalid.
- Exercise the exact argument and environment boundaries through composition, Copy and wire decoding.

### M2 Moderate: D6 still specifies two managed-argument reports

`design.md:199` says:

> the list reports every match per profile as `{flag, field, conversion?}`

`design.md:202` instead defines:

> `[{flag, field, count, convertible}]`

The second representation is consistent with the revised resource budget and the protocol delta. The first is not.

A pre-upgrade profile containing many repeated flags can produce many records under the first interpretation, including conversion values. That invalidates the bounded-status argument even though the second interpretation fits comfortably.

**Fix:** Remove the first representation. Define the deduplicated report once, including what `convertible` means when occurrences of one flag have different values. Keep actual conversion values and token spans local to the desktop's shared argument parser.

Add a repeated-flag fixture with conflicting values and assert one reported flag, its exact count and no lossless conversion offered.

### M3 Moderate: The exit watcher can win before the typed settings failure reaches termination

D7 at `design.md:223-229` promises an adapter exit while applying settings will identify the field being applied, including during Continue.

The host already has independent failure producers:

- `packages/host/lib/src/agent/agent_service.dart:1732` starts `_watchExit`.
- `agent_service.dart:2359-2385` sends client termination directly to `_finishFailure`.
- `agent_service.dart:2399` starts failure settlement from another error path.
- `agent_service.dart:2402-2406` returns immediately when another path has claimed termination.

The proposed `_applySettings` exception is therefore not guaranteed to be the error that wins settlement.

If the adapter exits while effort is pending, `_watchExit` can claim termination with `AcpClosedException` before `_applySettings` converts the failed request into `SettingsFailure`. Continue can then report generic resume unavailability, and a new start can lose the field name.

**Fix:** Make the registered run own the current settings phase and field. Establish that state before submitting a request. Have the single winning termination path classify an exit using that state, regardless of which failure producer arrived first.

Keep existing cleanup ownership and explicit Close semantics.

Use controlled completions to exercise both orderings: exit watcher first and request failure first. Assert the same visible field-specific exit and exactly one containment settlement for both new starts and Continue.

### M4 Moderate: The timeout test still uses a real timer as its expected outcome

`design.md:564` proposes setting `options.settingsTimeout` to zero and waiting for the real ACP request timer to expire.

`packages/host/lib/src/agent/acp/acp_client.dart:551-590` implements that deadline with a `Stopwatch` and `Timer`. Injecting a zero duration does not replace the clock or explicitly fire the deadline.

`docs/adr/0017-tests-never-gate-on-elapsed-time.md:26-33,57-58` requires an injected or fake clock, or an explicitly fired deadline after the relevant stage is reached. Real timer expiry is not an expected test outcome.

The proposed fixture also cannot establish that the timeout occurred after the adapter received the mode request. A zero-duration timer may fire before that observation.

**Fix:** Wait for the fixture's acknowledgement of `session/set_config_option`, then explicitly fire the pending settings deadline through an injected timer or test hook. Assert the visible timeout, rejected prompt admission and containment cleanup.

Use the same clock control to establish that credit starvation suspends the deadline and that returning credit resumes the remaining budget.

### M5 Moderate: The native-title-bar claim cites evidence that does not establish it

`design.md:62` infers native title-bar use from the absence of a window-chrome package in `packages/desktop/pubspec.yaml`.

The manifest establishes dependencies, not how the platform runner creates or styles its window. Native runner code can customize window chrome without a Dart dependency.

The claim is used again at `design.md:609` to justify moving the gear from the drawing's title bar to the status bar.

There is already stronger repository evidence: `docs/adr/0020-desktop-semantic-theme.md:17` explicitly preserves the existing native Windows window and caption buttons.

**Fix:** Cite ADR 0020 for the Windows constraint and the relevant platform runner code for any broader cross-platform claim. Alternatively, state the status-bar placement as a deliberate implementation choice without asserting that the manifest proves native chrome.

The gear placement itself does not need reconsideration.

### M6 Moderate: The carried constraints omit resolved-launch fingerprint semantics

D5 at `design.md:166-177` deliberately rejects hashing requested settings and storing profile revision counters. The distinction matters to `codex-session-speed` and `chat-permission-modes`, which will compare the list fingerprint with the run fingerprint.

The protocol scenarios already establish important consequences:

- `specs/desktop-host-protocol/spec.md:75-82` distinguishes inherited changes from equivalent native modes.
- `:84-87` excludes unapplied Codex settings.

C17 preserves single launch capture, but none of C1–C18 preserves what the fingerprint represents.

A future implementation could retain one immutable plan while hashing requested levels or profile revisions. It would satisfy C17 yet incorrectly mark unchanged launches as different, or miss a changed executable.

**Fix:** Add one carried constraint with one destination:

> **C19:** The fingerprint represents resolved launch inputs, not requested settings or a stored profile revision. Equivalent native modes have the same fingerprint, unapplied settings are excluded, and a waived start fingerprints the launch without Kumiko's settings. Kind: invariant. Destination: spec: `specs/desktop-host-protocol/spec.md` → Requirement: Each profile carries a fingerprint of its launch.

Add the waived-start case to that requirement's scenarios.

## Required Changes

1. Reconcile protocol ordering and the testing approach with the desktop readiness barrier.
2. Narrow the OMP delta's prohibition to other approval-policy changes.
3. Validate complete built-in projections against argument, environment and encoded-size limits; exclude inherited process environment from Copy.
4. Remove the competing managed-argument report shape.
5. Preserve settings-phase failure information regardless of which termination path wins.
6. Drive settings deadlines through explicit timer control in tests.
7. Replace the unsupported native-title-bar citation.
8. Carry resolved-launch fingerprint semantics into one durable destination.

VERDICT: REVISE  
CHANGES_APPLIED: n/a