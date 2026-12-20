# Review

## Metadata

- **Round:** 1
- **Prior round:** none
- **Reviewer:** cross-model CLI (claude)
- **Reviewed:** `openspec/changes/macos-scan-flake/{proposal.md,design.md,specs/host-process-cleanup/spec.md}`; `openspec/specs/host-process-cleanup/spec.md:50-79`; `openspec/changes/archive/2026-11-25-fix-scan-exiting-pid/design.md:38-67`; `openspec/architecture.md:255,276-278`; `docs/adr/0008-sqlite-binding-for-the-local-store.md`, `docs/adr/0017-tests-never-gate-on-elapsed-time.md`; `packages/process_containment/lib/src/{marker_scan.dart,process_table.dart,posix_process_table.dart:370-540,posix_unit.dart:140-210,247-360}`; `packages/host/lib/src/{settler.dart,host.dart:60-320,unit_manager.dart:260-529,agent/agent_service.dart:2410-2460,terminal/terminal_service.dart:690-714}`; `packages/host/lib/src/test_hooks/{test_hooks.dart,acp_agent_fixture.dart:360-400}` plus a scan of `test_hooks/` for process spawns; `tool/audit_dependencies.dart:295-354`; `packages/desktop/integration_test/project_frame_test.dart:1-160,500-700`; `packages/process_containment/test/spawn_test.dart:115-152`; `packages/host/test/it/terminal_close_test.dart:132-157`; `packages/host/test/it/reconcile_test.dart:100-150`. TIER line read first: `TIER: FULL`. No referenced stores; no unresolved references.

## Findings

### Critical (blocking)

None.

### Moderate

None.

**Claims re-check.** Every citation in design.md is a tracked regular file, and each one supports its claim.
- **The stale-decision ordering exists in the code.** `marker_scan.dart:285-294` samples, then delays 10 ms. It re-checks `elapsed()` before the next sample and returns `waiting.keys` without sampling again. `marker_scan.dart:149-172` then calls `pass()` immediately, and a nonempty `unconfirmed` suppresses the second settle.
- **Precedence, row scope and the product path match.** Precedence in `settler.dart:111,136-147` matches "termination failures take precedence, unreadable affects every row, survivors only their marker". `agent_service.dart:2418-2450` publishes `agent/closeFailed` with `outcome.reason`.
- **macOS evidence rules match.** `posix_process_table.dart:393-404,512-524` and `process_table.dart:64-79` match the evidence rules: a different known start time, or absence from a complete listing, counts as exit; an errno or a zombie does not.
- **The E9 leader is the agent process.** `posix_unit.dart:156-197` waits on `process.exitCode`, which resolves only once the leader has been reaped. The shim `execve`s, per `posix_unit.dart:247-250`, so the recorded leader is the fixture process itself.
- **The live handle survives settlement.** `unit_manager.dart:296-308,494-516` keeps `live[id]` through `settler.settle`.
- **The release host cannot reach the option.** `audit_dependencies.dart:335-347` forbids reaching `test_hooks/` from `bin/kumiko_host.dart`. ADR 0008 item 4 is respected: selection happens through the test entry point, not a define.
- **The E9 flow matches the test.** The close assertions are at `project_frame_test.dart:46-57`, the refusals at 78-82 and 127-132, the `GIT_*`-stripped parent-environment copy at 529-537, and host launch at 604-624. `endShell` waits only for `ended` (672-680), which supports the instruction to reject `terminal/closeFailed` explicitly.
- **The architecture claim holds.** `architecture.md:255` describes the shutdown deadline as cooperative: clocks are checked between synchronous steps, and a sweep can finish after the clock.

**Carried constraints.** C1–C4 each have exactly one destination. The rejected "check after the final settle" is carried by C2, and the deliberate descendant gap by C3.

### Suggestions

These are nonblocking follow-ups.

1. **Say that the E9 scan is structurally empty, and compare D2 against the simplest alternative.**
   - The eligibility rule ("only after successful native termination") means the recorded leader has already been reaped (`posix_unit.dart:157-158,186-197`). So the scoped `listPids` normally returns either nothing or a reused PID. With the factory on, E9's scan cannot find any marked process. It checks only listing-failure propagation and the PID-reuse path.
   - The design is honest about the descendant gap (C3, Risks). Even so, the Mechanism Ledger row "E9-only table" should state this outright. It should also say why a scoped table is better than the simpler option of not scanning an eligible row: listing errors still propagate, and the replacement-identity handling still runs. That keeps a future reader from treating E9 as scan coverage.
2. **Name the test files the Test map leaves open.**
   - "Pair the unavailable-evidence case with the host's ledger and gate assertions" and "Test fixture isolation with the same two identities under scoped and default tables" do not say which file each goes in.
   - Name the host-side file (for example a `packages/host/test/...` settler or unit test using an injected `ProcessTable`), following the project skill `dart-add-unit-test` (`.claude/skills/dart-add-unit-test/SKILL.md`).
   - E9 changes should follow `flutter-add-integration-test` (`.claude/skills/flutter-add-integration-test/SKILL.md`).
3. **Put a reminder at the harness opt-in point.**
   - C3's only destination is the `TestHostExtension.fromEnvironment` doc comment. Two rules are enforced in `project_frame_test.dart` (`_Projects` / `_environment`) instead: opting in only E9, and stripping case variants of `KUMIKO_TEST_PROJECT_FRAME_LEADERS` from the copied parent environment.
   - A later edit there would not show C3 to its author. Consider a separate C5, with one destination at the `_Projects` opt-in: "only childless, builtin-only fixtures opt in; the inherited variable is always stripped".
4. **Make the spec delta read as an amendment.**
   - The existing requirement "Stopping a unit confirms its processes are gone" (`openspec/specs/host-process-cleanup/spec.md:60`) already defines the window for clearing a first-pass read: "before the scan lists the processes again".
   - The ADDED requirement is consistent with it. Still, a cross-reference to that requirement, or a MODIFIED delta, would keep the archived spec from stating the first-pass rule in two places.

## Verdict

D1 closes a gap that can be shown in `marker_scan.dart:285-294`. It does not weaken exit evidence, keeps reason precedence, and confines the extra kernel work to one synchronous batch before the second listing. D2 is opt-in for E9 only, stays out of the release entry point by the existing audit rule, and falls back to the native table for any row that is missing evidence or uncertain. No contradicted claims, missing carried constraints or unassertable THENs were found.

VERDICT: APPROVE

## Required Changes

None.

CHANGES_APPLIED: n/a

## Rebuttals