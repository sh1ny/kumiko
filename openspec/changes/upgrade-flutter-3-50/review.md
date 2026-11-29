# Review

## Metadata

- **Round:** 3
- **Prior round:** 2 (VERDICT: APPROVE_WITH_CHANGES, CHANGES_APPLIED: yes; both round 1 required changes confirmed in proposal.md)
- **Reviewer:** fresh-context subagent (Claude Code, Opus 5.5), dispatched by Orca as task task_3e828985f339; route `claude` from the select output `20261129T131105000399Z.selection.json`
- **Reviewed:** openspec/changes/upgrade-flutter-3-50/{proposal.md, design.md, review.md, tasks.md}; `git diff 2fa6ba9c32 -- openspec docs`; openspec/schemas/specwright/schema.yaml (design Carried constraints rule lines 309-325, review rules 430-545, tasks CARRIED CONSTRAINTS rule 653-662) and templates/review.md and templates/design.md; the four cited sources `docs/adr/0008-sqlite-binding-for-the-local-store.md:19-26`, `docs/adr/0010-terminal-engine.md:50`, `docs/adr/0017-tests-never-gate-on-elapsed-time.md:21-41`, `openspec/specs/product-telemetry/spec.md:9-18`. Project skills dart-run-static-analysis and dart-resolve-package-conflicts were not needed: this round reviews no code and runs no analysis or Pub resolution. No builds, tests or implementation review.

This verdict covers only the contents reviewed. Editing proposal, specs or design afterward (other than applying Required Changes, or an edit confined to the proposal's `## Release Notes` section) voids it.

## Scope of the clarification

Against 2fa6ba9c32 the planning edit is:

- design.md: one new Context paragraph naming the four preserved rules with their citations; `## Carried constraints` changes from C1-C4 to `None` with a one-line reason.
- tasks.md: the Test map says "ADR 0017" instead of "C3"; task 1.2 says "Check the terminal adapter boundary against ADR 0010" instead of "Check C2 against ADR 0010 …"; task 1.3 names the four checks (host entry points and bundle layout, terminal search and rendering, existing assertions and test rules, dependency audit) instead of C1-C4, and keeps "the corresponding ADRs and product-telemetry spec stay unchanged".
- proposal.md, review.md, every ADR under docs/adr/ and every spec under openspec/specs/ are byte-identical to 2fa6ba9c32 (`git diff --quiet` passes).

The other diffs (the ticks on tasks 1.1 and 1.2, `openspec/config.yaml` context line, the evidence folder and the code changes) are apply work under tasks 1.1 and 1.2. They are outside this design review and were not reviewed.

## Verification

1. **Citations match their claims.**
   - ADR 0008:19-26 gives the release entry (`bin/kumiko_host.dart`, line 21), the separate test entry (`tool/kumiko_host_test.dart`, line 22), the `bundle/` → `host/` layout (line 24) and test-only code selected by entry point (line 26). This covers old C1.
   - ADR 0010:50 is the `TerminalSurface` boundary and "nothing outside the adapter imports the engine package". This covers old C2.
   - ADR 0017:21-41 is the Decision section: no elapsed-time assertions, fake or explicit deadlines, real time only as a hang guard, performance measured not gated, plus a pointer to the ten AGENTS.md rules, which include no retries to get green. This covers old C3, including "do not weaken tests to pass on slow runners".
   - product-telemetry spec:9-18 is the requirement "Shipped dependencies exclude telemetry and reporting packages" with its clean-set and added-package scenarios. Old C4 named that requirement as its destination.
2. **`None` is the right Carried constraints value.** The schema (lines 309-325) asks for facts that outlive the change, each with one destination where a task will write it, and adds a task per entry (653-662). C1-C4 named destinations that already held the fact, so the old entries would have meant tasks to write text that is already there. This change creates no new enduring fact: S1-S3 and D1-D3 are version and procedure choices that end with the change. The four existing rules are still visible to the implementer through Context, the `## ADRs` "in force" line (0008, 0010, 0017, unchanged) and task 1.3's checks. The review rule (529-534) flags a constraint a future change could break that has no home; these four do have homes, so there is no gap.
3. **No new requirement or policy.** The new Context paragraph restates only what the cited sources say, and adds "this change does not amend them". No ADR or spec text changed. The tasks still require the same four verifications and still forbid editing those ADRs and the spec.
4. **Decisions and scope unchanged.** Triage (T1, T4, T6 apply; TIER: FULL), Decisions D1-D3, the Decision summary (S1-S3, D1-D3), Assumptions A1-A3 and every FULL section (Diagrams, State & Ownership, Failure & Visibility, Resource Bounds, Flow & State Gaps, Mechanism Ledger, Risks, ADRs) match 2fa6ba9c32 exactly. The proposal's What Changes, Capabilities (none modified, no spec delta), Impact, dependency vetting and S1-S3 are unchanged. Task 1.3 keeps the gaming gate, the owner stop on non-mechanical regressions, the S3 procedure and the `p1`/`risk:high` removal issue.

## Findings

### Critical (blocking)

None.

### Moderate

None.

### Suggestions

1. The Context paragraph says the change "preserves" the four rules. Context is meant for grounded facts, and this is the change's obligation, which task 1.3 checks. "must preserve" would say that more exactly. Optional.
2. The product-telemetry citation stops at line 18, so it leaves out the "Audit cannot read the resolved dependencies" scenario (lines 20-22). That scenario matters to an enforced-lockfile change. Widening the range to `:9-22` would cover the whole requirement. Optional.

## Verdict

VERDICT: APPROVE

## Required Changes

None.

CHANGES_APPLIED: n/a

## Rebuttals

None.
