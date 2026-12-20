# Review

## Metadata

- **Round:** 6
- **Prior round:** 5 (REVISE)
- **Reviewer:** cross-model CLI (omp, openai-codex/gpt-6.3-astra)
- **Reviewed:** `codex-session-speed` proposal, design, `codex-sessions` delta and round 5 review; current `codex-sessions` and `agent-runtimes` requirements; `openspec/architecture.md`; relevant decisions in ADRs 0001, 0002, 0003, 0012, 0015, 0017 and 0021; design-cited source ranges in `agent_service.dart`, `runtime_driver.dart`, `adapter_detector.dart`, `unit_manager.dart`, `codex_client.dart`, `store.dart`, `messages.dart`, `profile.dart` and `agent_controller.dart`; adjacent Continue and history-validation code.

## Findings

### Critical (blocking)

None.

### Moderate

None.

### Suggestions

None.

## Verdict

Original design verdict: APPROVE (round 6; before `profile-settings` merged).

## Required Changes

None.

Original design changes applied: n/a

## Rebuttals

**Round 5 disposition**

| Finding | Status | Round 6 assessment |
|---|---|---|
| C1 — Continue settings delivery | Resolved | D5 preserves the existing Continue result and attachment sequence. Verified settings travel in the first sequenced ready state after successful restoration and subsequent state snapshots for that run. Send requires the current run's settings. D9, C2, the ownership table and the revised scenarios agree. |
| M1 — Preparation admission | Resolved | The delta now requires one attempt under ordinary admission, explicitly covers skipped-busy preparation, and permits busy refusal of Send and Stop while preparation occupies a native request slot. This matches the correlation and serialized-writer admission paths in `codex_client.dart:160-224,253-264` without weakening atomic Stop. |
| M2 — Thread working directory | Resolved | D1 requires exact comparison of the reported `cwd` against the requested directory for every sandbox mode, on Start and Continue. A8 records the resume schema dependency. The mismatch scenario covers matching permissions and an empty writable-root list, closing the specific authorization gap. |

The revision introduces no new concrete defect within the requested scope. The external measurements and schema facts were treated as stated inputs. Earlier settled decisions were not reopened.

This was a static planning review, not runtime qualification. The local Git-status reader refused access, so tracking status could not be independently verified.

## Owner-approved amendment review

Owner approval: 2026-12-20, item 583. Route: Specwright Claude CLI (`claude-opus-5-5`, Claude Code 2.1.353); read-only tools Read, Grep and Glob; Windows Job containment. Actual thinking level was not reported.

| Amendment round | Verdict | Disposition |
|---|---|---|
| 1 | REVISE | Reused `runSettings` rather than adding a second channel; gated capture, reporting and managed arguments per connection; added cross-spec deltas and upgrade-order tests to the plan. |
| 2 | APPROVE_WITH_CHANGES | Specified bounded display text for reported effort, updated managed-argument matching requirements and aligned the test map. |
| 3 | APPROVE_WITH_CHANGES | No critical findings. Added the `agent-sessions` delta and corrected the older-host test to keep the legacy Codex-owned settings entry. |

### Native-assumption amendment

Owner approval: 2026-12-20, item 583. Reviewed twice by Specwright Claude CLI (`claude-opus-5-5`, Claude Code 2.1.353); Read, Grep and Glob; Windows Job containment. Actual thinking level was not reported. Both rounds returned APPROVE_WITH_CHANGES with no critical findings.

Round 1 clarified always sending the workspace network key, handling `sessionStart` regardless of turn ID, omitting Windows preparation and showing network off. Round 2 confirmed those rules and requested an Accept edits measurement, explicit derivation of the network label, documented older-version refusal, executable checking and malformed-hook handling. These are reflected in design, specs and tasks; the future Windows measurement is not a test threshold.

VERDICT: APPROVE_WITH_CHANGES

CHANGES_APPLIED: yes