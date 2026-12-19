# Review: profile-settings

- **Round:** 5
- **Reviewer:** OpenAI Codex / GPT-6.3 Astra

## Summary

Five of the six round-4 findings are closed. M5 is partially closed: the design now distinguishes a complete settings failure from an incomplete event stream, but the new scenario requires an ordering the cited implementation does not support.

Two other concrete inconsistencies remain in built-in copying and event delivery. All three are localized corrections. None requires reversing an owner decision.

### Round 4 disposition

| Finding | Status | Assessment |
|---|---|---|
| C1 | Closed | The OMP admission, qualification and native-configuration requirements now accommodate the settings minimum and settings arguments. All three version ranges are covered. |
| M1 | Closed | D3 bounds the Copy name in UTF-8 bytes. The runtime specification exercises a multibyte character across the shortening point. |
| M2 | Closed | Conversion is defined per occurrence. Only a bare value-taking flag consumes the following token. The scenarios cover repeated valueless flags, missing values and inline values followed by positional arguments. |
| M3 | Closed | The empty-state requirement distinguishes initial list failure, failed refresh and host replacement. A failed launch-time refresh still starts nothing. |
| M4 | Closed | D11 now distinguishes Claude's host readiness ordering from that of new OMP and Codex sessions. |
| M5 | Partial | The citation and complete-failure distinction are present. The new EOF-first scenario remains inconsistent with the cited controller. See M1. |

### Earlier `per-agent-default-profiles` round 3

The repository reader rejected both historical files at `6e3c190` with `SPECWRIGHT_OMP_LOCAL_ONLY`. I could inspect the archived disposition at `openspec/changes/archive/2026-12-19-per-agent-default-profiles/review.md:59-66`, but could not independently verify every original finding against its historical wording.

The following assessments are therefore provisional:

| Finding | Assessment |
|---|---|
| C1 | Closed. Editable built-ins and the ADR 0012 amendment are specified. |
| C2 | Closed. Managed arguments are checked before launch, and OMP admission now accommodates the settings minimum. |
| C3 | Partial. Per-field composition and redetection are specified, but Copy can discard an executable override. See M2. |
| C4 | Closed. Claude qualification, runtime advertisement and combined confirmation are specified. |
| M1 | Closed. Resolved-launch fingerprints and their durable constraint are present. |
| M2 | Substantively closed according to the archived disposition and current picker scenarios. |
| M3 | Closed. Save and default selection share a transaction. |
| M4 | Closed. Model reports and settings support are separate concepts. |
| M5 | Closed. Claude's program override is distinct from its detected Node executable and custom argv. |
| M6 | Closed. The profile, argument, environment, Copy-name and control-message bounds are specified. |
| M7 | Closed. Generation ownership and failed-refresh behavior agree across the revised specifications. |
| M8 | Partial. The remaining unsupported ordering claims are identified below. |
| M9 | Closed for the identified fingerprint, launch-capture and trusted-extension constraints. |

The external Claude ACP and OMP observations are appropriately identified as provisional evidence in A1–A3. The qualification tasks must establish them before support ships. I did not inspect installed third-party packages.

The proposed deadline and credit-stall tests use controlled events and injected time, consistent with ADR 0017.

## Findings

### M1 Moderate: The new EOF-first scenario contradicts the existing failed-exit path

`openspec/changes/profile-settings/design.md:305-306` relies on the existing desktop behavior to distinguish premature EOF from a complete failed run.

The new scenario at `openspec/changes/profile-settings/specs/agent-sessions/spec.md:77-80` requires the settings failure to appear:

> whichever of the exit and the channel end arrives first

The cited implementation does not support that ordering.

In `packages/desktop/lib/src/agent/agent_controller.dart:1916-1942`, EOF is considered complete only when the exit notification is already available and the received event count reaches its final count. Otherwise the controller immediately marks the stream failed and initiates close or release.

The subsequent exit handler at `agent_controller.dart:2443-2452` deliberately preserves the stream failure rather than replacing it with the host's failure message.

There is an important distinction between **the last event arriving before the exit** and **the event channel closing before the exit**. The first is ordinary independent delivery. The second is premature EOF under the current lifecycle.

ADR 0012 decision 3 and `packages/host/lib/src/agent/agent_service.dart:2145-2150,2506-2513` establish that release frees the exited session's channel.

**Consequence:** An implementation using the existing controller cannot pass the new scenario as written. Attempting to satisfy it by waiting indefinitely for an exit after unexpected EOF would also weaken existing stream-failure recovery.

**Fix:** Preserve the existing channel lifecycle. Replace the scenario's final clause with:

> regardless of whether the exit notification or the last event arrives first, provided the channel has not ended prematurely.

Exercise both delivery orders, including a complete failed run with zero events. Keep a separate premature-EOF case that produces the stream failure and retains Close.

### M2 Moderate: Copy can silently discard an edited built-in executable

D3 explicitly permits stored executable overrides for Codex and OMP:

`openspec/changes/profile-settings/design.md:128`

D9 confirms that Command is the executable for profiles other than the Claude built-in:

`design.md:266`

However, D3's Copy rule at `design.md:134` says the new user profile receives **the detected executable**, rather than the composed executable.

The runtime specification at `specs/agent-runtimes/spec.md:383` also describes the composition in terms of the detected executable, while the Copy requirement at `:436-451` promises the complete launch.

Consider an OMP built-in detected at `C:\tools\omp.exe` whose Command the user changes to `D:\runtimes\omp.exe`.

Following D3 literally, the built-in launches the edited executable, but its Copy launches the detected executable. The two profiles can consequently run different OMP versions and receive different admission results.

This also contradicts the builder note at `design.md:625` that the copy runs the same adapter as the built-in.

**Fix:** Specify that Copy uses the **composed profile's executable**, `launchArgs` and `launchEnv`. Detection supplies the executable only when no executable override exists.

Add a runtime scenario that edits an OMP or Codex built-in's Command, copies it, and verifies that the copy retains the edited executable. Resetting the built-in must not change the copy.

### M3 Moderate: Available event credit does not guarantee delivery before ready

D11 at `openspec/changes/profile-settings/design.md:307` states:

> The host still enqueues the event before `ready()` for Claude, so a desktop with credit sees it first. The barrier covers the case where it has no credit.

The first part describes host enqueue order correctly. The delivery inference is unsupported.

ADR 0002 decision 5, `docs/adr/0002-versioned-desktop-host-protocol.md:22-25`, prioritizes pending control frames over data frames. Credit permits sending data; it does not reserve the next write or establish ordering across channels.

ADR 0012 decision 2 likewise distinguishes enqueue order from delivery order.

The existing code publishes state through control at `packages/host/lib/src/agent/agent_service.dart:1668-1669`. Consequently, a ready notification can overtake an already-enqueued settings event even when the event channel has sufficient credit.

**Consequence:** A builder relying on this statement could implement or test the readiness barrier only for depleted credit. Such an implementation could enable the composer before the warning or settings line appears during ordinary operation.

The revised protocol and agent-session requirements already specify the stronger, correct behavior. This is a remaining design claim error, not a reason to change those requirements.

**Fix:** Replace the sentence with:

> Claude enqueues its settings event before calling `ready()`. Because control and event delivery are independent, ready may arrive first even with available event credit. The desktop always waits for both.

Exercise ready-first delivery with credit available as well as with credit withheld, using controlled completions rather than timing.

## Required Changes

1. Correct the settings-failure scenario to distinguish final-event ordering from premature channel EOF. Retain the existing release lifecycle.
2. Make Copy preserve the composed executable, and add an edited-executable Copy scenario.
3. Remove D11's unsupported credit-based delivery guarantee and cover ready-first delivery with available credit.

VERDICT: APPROVE_WITH_CHANGES  
CHANGES_APPLIED: yes