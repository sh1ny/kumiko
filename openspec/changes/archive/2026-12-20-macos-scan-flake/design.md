# Design

## Triage

| Trigger | Applies? | Evidence |
|---|---|---|
| T1 Components | Yes | E9 starts a test host, which calls the shared POSIX scan. |
| T2 State | No | The check consumes the first pass's pending entries. No new durable state, cache or state machine. |
| T3 Concurrency | Yes | A process can exit while the scan waits for a timer. |
| T4 Boundaries | Yes | One private test executable option controls the population for E9. |
| T5 Volume | Yes | Work depends on the number of processes on the machine. |
| T6 Risk | Yes | A false clean result could allow new work beside a surviving process. |

TIER: FULL

## Context

- E9 closes a real scripted agent to get a resumable session. It requires `closed`, waits for `canContinue` and then opens a shell. Only later does it corrupt Git config. It expects no new agent unit, three specific refusals both during and after the recheck, and writes from the same shell before, during and after the failure. See `packages/desktop/integration_test/project_frame_test.dart:27-83,106-146`. A close failure is not an alternative setup.
- The host publishes `agent/closeFailed` with the settlement reason on an unresolved close, `packages/host/lib/src/agent/agent_service.dart:2415-2456`. One shared scan covers the batch. Termination failures take precedence, unreadable PIDs affect every otherwise successful row and survivors affect their own marker. See `packages/host/lib/src/settler.dart:80-112,136-147,277-300`. This is also the product path. The scan for failed spawns is separate, `packages/host/lib/src/settler.dart:115-130`.
- A failed read gets an immediate exit check, and some unknown owners can be excluded. The scan keeps the rest by PID with a nullable start time, `packages/process_containment/lib/src/marker_scan.dart:197-205,215-243`. On macOS a different known start time or absence from a complete kernel listing proves exit. A failed read or an unreaped zombie alone does not. See `packages/process_containment/lib/src/posix_process_table.dart:388-412,509-526` and `packages/process_containment/lib/src/process_table.dart:63-82`.
- `_settle` samples, then waits 10 ms if work remains. It checks the elapsed time **before** the next sample. When the wait or a scheduling pause crosses the cutoff, it returns the old pending PIDs. The caller lists again without asking whether they exited in the gap. It keeps the first such PID and skips the final settle. See `packages/process_containment/lib/src/marker_scan.dart:149-179,280-294`. This is a reproducible ordering, not a claim about the identity of PID 64292.
- The earlier fixes already check during both settles. The existing first-pass cutoff protects against children created after the second listing. The final pass has a narrower, accepted limit on children it cannot see. See `openspec/specs/host-process-cleanup/spec.md:59-72` and `openspec/changes/archive/2026-11-25-fix-scan-exiting-pid/design.md:42-65`. The shutdown budget is cooperative, `openspec/architecture.md:255`.

## Decisions

### D1: Take one fresh sample before verification

- **Choice:** Let `_settle` return its remaining insertion-ordered PID to nullable start-time map instead of copying the keys to a list. After the first settle only, if that map is nonempty, synchronously call `table.confirmedExits` once with just that map. Remove only the confirmed keys. Do not include killed-only entries. Preserve unknown starts as null. Start pass two immediately after this decision, with no delay or intervening asynchronous work. Admitted periodic sweeps keep their existing bound. This is a separate, one-shot check, outside the poll budget and before the next listing. Record its cost in the architecture shutdown row during apply.
- The first-pass timeout still exits before this work. Use the reduced map for both the final-settle decision and the first remaining key. Read the second settle's first remaining key without taking another sample there. Preserve listing failure, timeout, unreadable and survivor precedence, including the per-row rules above. Never infer exit from elapsed time, `ProcessGone`, a missing snapshot or a later marker listing. Preserve the existing foreign-user exception. Keep marker matching, signals and kernel readers unchanged.
- **Rejected:** A longer timer leaves the same gap. Using the second listing as proof is too late. A process could have spawned a marked child after verification began. An extra check after the final settle would extend the accepted child race without a later listing. No third pass.
- **Reversal cost:** low
- **Important:** yes, this changes what users see when cleanup finishes.
- **Chosen by:** agent

### D2: Give only E9 a fixture population

- **Choice:** E9 uses a fresh host and profile. Opt in at `_Projects` construction for E9 alone. Strip `KUMIKO_TEST_PROJECT_FRAME_LEADERS` from the copied parent environment, including case variants, then set it to `1` only in that host launch on POSIX. Do not set global environment. Exclude shell startup overrides such as `ENV` and `BASH_ENV` for this fixture. Use only shell builtins for its writes. The scripted agent must not spawn a tree, tools or pipe holders. Do not extend this mode to tests of descendant cleanup.
- Parse that exact opt-in only in `TestHostExtension.fromEnvironment`. Pass a nullable test table factory through `HostOptions` and the `Host` constructor call to `Settler`. The factory takes the native table and one recorded leader identity. Its implementation and variable name live under `test_hooks`, never in the release entry point. The default is null. See the existing options path in `packages/host/lib/src/test_hooks/test_hooks.dart:87-112,145-171`, `packages/host/lib/src/host.dart:62-69,277-282` and the import check in `tool/audit_dependencies.dart:302-307,337-347`.
- Apply the factory locally to a single running row with a matching live handle, PID and known positive start time, only after successful native termination. Otherwise retain the unfiltered table. Never replace the shared table, change Windows jobs, mask a fault, or scope a failed spawn, earlier row, unresolved retry or multi-row batch. The live handle persists through settlement, `packages/host/lib/src/unit_manager.dart:280-303,494-516`. The POSIX termination path waits for the real exit event, not just a successful signal, `packages/process_containment/lib/src/posix_unit.dart:156-197`.
- The test table limits `listPids` to the recorded PID if present in the native listing. Propagate listing errors. Exclude a positively identified replacement before reading its environment. A null, denied or unknown identity is not proof of replacement. Delegate exit and ownership evidence to the native table. Do not signal a different identity. Keep the existing kill-fault wrapper outermost. No invented clean result, ledger edit, or suppressed close failure. Real exit and the ledger outcome are still required. Reject terminal close failure explicitly instead of waiting only for `ended`, `packages/desktop/integration_test/project_frame_test.dart:672-680` and `packages/host/lib/src/terminal/terminal_service.dart:700-710`.
- E9 uses only the scripted capabilities and launch report, `packages/desktop/integration_test/project_frame_test.dart:578-600`. The fixture's tree and pipe-holder actions are explicit, `packages/host/lib/src/test_hooks/acp_agent_fixture.dart:376-388`. The harness copies the environment into the host launch, `packages/desktop/integration_test/project_frame_test.dart:529-539,604-626`. Keep real escaped-child coverage in `packages/process_containment/test/spawn_test.dart:120-148` and `packages/host/test/it/terminal_close_test.dart:137-154`. The crash test also keeps the unfiltered scan, `packages/host/test/it/reconcile_test.dart:106-145`.
- **Rejected:** Fabricating a saved chat would lose the release event and still leave a shell to close. A machine-wide retry, `Confirm` or accepting a failed close would hide the original result. Filtering the production table by ancestry would miss escaped descendants.
- **Reversal cost:** low
- **Important:** yes, this introduces a private test configuration key.
- **Chosen by:** agent

### Decision summary

| # | Decision | Choice | Rejected | Reversal cost | Important | Chosen by |
|---|---|---|---|---|---|---|
| S1 | Product scope | Fresh first-pass exit proof | Test-only fix or late disappearance | Low | Yes | agent |
| S2 | E9 scope | Control only its fixture population | Accept or retry failure | Low | Yes | agent |
| D1 | Ordering | One batch before the second listing | More waiting or later evidence | Low | Yes | agent |
| D2 | Isolation | Opt-in test factory for one known live unit | Seed chat or filter production by ancestry | Low | Yes | agent |

## Assumptions

- A1. [#75](https://github.com/sh1ny/kumiko/issues/75) reports a PID, not the failed read, pass, owner, or exit time. The last wait is one possible cause. A still-live denied process or an unreaped zombie could yield the same answer. No decision or test depends on identifying that PID. D1 addresses the provable stale interval, D2 also handles unrelated processes that never become readable.
- A2. The controlled POSIX shell runs the E9 commands without leaving background descendants. Shell startup varies by machine. D2 depends on using a clean fixture environment and no external or background command. A fixture that needs descendants must use the native scan.

## Carried constraints

- C1. Only fresh full exit or PID reuse evidence before verification can clear a still-pending first-pass read. Kind: invariant. Destination: spec: specs/host-process-cleanup/spec.md → Requirement: First-pass failures reflect fresh exit evidence
- C2. The closing sample is separate from timed sweeps, only for remaining first-pass reads. Never repeat it after the last pass. Kind: invariant. Destination: doc comment: packages/process_containment/lib/src/marker_scan.dart runMarkerScan
- C3. The E9 table is for known childless fixtures only. It cannot prove the absence of escaped descendants. Kind: deliberate gap. Destination: doc comment: packages/host/lib/src/test_hooks/test_hooks.dart TestHostExtension.fromEnvironment
- C4. A scoped table belongs to one settlement. Missing or uncertain eligibility keeps the native table. Kind: invariant. Destination: doc comment: packages/host/lib/src/settler.dart Settler.settle

## Diagrams (FULL)

T1. The release host has no extension.

```mermaid
flowchart LR
  E9 --> TestHostExtension --> HostOptions --> Host
  Host --> Settler --> Scan --> ProcessTable
  ProcessTable --> Kernel
```

T3. The new evidence precedes verification.

```mermaid
sequenceDiagram
  participant S as Scan
  participant K as Kernel
  S->>K: First pass and periodic exit checks
  K-->>S: Unconfirmed
  Note over S,K: Process exits during last wait
  opt Pending reads remain
    S->>K: One batch of remaining identities
    K-->>S: Confirmed subset
  end
  S->>K: Second marker listing and verification
  S->>S: Settle final reads only if eligible
```

T4. The table choice lasts for one scan.

```mermaid
flowchart TD
  A[POSIX settlement] --> B{E9 factory and eligible row?}
  B -->|Yes| C[Recorded leader only]
  B -->|No| D[Native population]
  C --> E[Same marker scan and failure rules]
  D --> E
```

## State & Ownership (FULL)

| State | Owner | Lifetime | Invalidation | Authority |
|---|---|---|---|---|
| Remaining ordered identities | Scan, after settle hands over its map | One scan | Remove confirmed keys, discard at return | Kernel evidence at the allowed check |
| Fixture selection | Test extension | One host | Rebuilt at launch, absent by default | Explicit E9 launch option |
| Scoped view | One settlement | One scan | Discard on completion or error | Recorded leader and live handle, native process table |
| Cleanup outcome | Settler | One batch | Apply or reconcile on restart | Ledger under the profile lock |

## Failure & Visibility (FULL)

| Component | Failure | Recovery | Retry safe? | Who finds out |
|---|---|---|---|---|
| Kernel reader | No proof for a PID | Keep it pending. Preserve unexpected exception propagation | Existing explicit cleanup retry only | User sees unresolved reason for reported failure, caller sees exception |
| Verification | Listing fails, times out or finds survivors | Apply existing priority and ledger rules | Existing user retry | Desktop and host log |
| Host | Dies during a check | Next lock holder reconciles outstanding rows with full table | Yes, by identity | Desktop reports host loss |
| E9 | Termination, listing or close fails | Fail with actual reason. Dispose host before removing fixture files | No test retry | Test runner |

## Resource Bounds (FULL)

| Resource | Bound | At bound | Timeout | At 10x or 100x |
|---|---|---|---|---|
| Extra kernel work | One batch of remaining first-pass entries, at most one listing's population | No further batch or wait | Synchronous. Can overrun the polling budget by one batch | Linear in pending entries plus one macOS listing. Reuse the ordered map |
| Scan | Two marker passes. Each clock starts after listing and allows 10 s. Each settle stops admitting periodic sweeps at 1 s | Pass timeout fails. D1 handles outstanding reads before verification | Existing cooperative shutdown deadline remains. A running sweep and delay can overrun, then D1 adds its batch | No extra per-PID listing in D1. No work on the clean fast path |
| E9 view | One native listing per requested list, at most one selected PID | No queued work or retained snapshot | Same native bounds. Keep the outer minutes-scale test guard | Linear listing, constant selected population |

## Flow & State Gaps (FULL)

- A process reaped or replaced during the last wait can now clear. A child already present at verification still counts. A missing PID in the second pass never clears a first-pass failure.
- Partial confirmations keep the first remaining PID in original order. If none remain, even a survivor does not prevent the final settle for other units. The final pass never kills. Its existing post-listing child limit remains.
- Concurrent settlements never share a filtered view. A restart loses the view. Earlier rows get full reconciliation. Closing the agent must finish before the shell starts. A failure cannot be turned into the Git refusal under test.

## Mechanism Ledger (FULL)

| Mechanism | Build? | Consequence without it | Evidence to reconsider |
|---|---|---|---|
| Pre-verification sample | Yes | Stale failure after the final delay | A kernel primitive that proves the same fact before verification |
| E9-only table | Yes | A legitimate unreadable bystander can block the Git scenario before it starts | A dedicated test OS process namespace |
| Third pass, longer wait, weaker proof | No | Cannot establish the absence of all future children | Stronger OS containment, not another timer |

## Risks / Trade-offs

- Some processes remain unreadable. Keep the workspace blocked rather than claim they are gone. Do not present D1 as proof that the CI PID had exited.
- A test fixture that creates descendants could hide a leak under D2. Restrict its inputs and keep the independent real containment tests. The Git test is not evidence for descendant cleanup.

## ADRs

- In force: ADR 0001, host ownership and unresolved gate. ADR 0008, separate test entry point. ADR 0017, event-based tests. Direction D7 separates saved history from live processes.
- To record during apply: none. Update the existing shutdown cost description, not an accepted ADR.

## Test map

All scenarios are automated. Script the five delta scenarios in `packages/process_containment/test/marker_scan_test.dart` with fake pass and settle clocks. Check order, partial proof, survivors, skipped work and reason priority. Pair the unavailable-evidence case with the host's ledger and gate assertions. Test fixture isolation with the same two identities under scoped and default tables, then run E9 without weakening its close or Git assertions. Keep native containment and release import checks.
