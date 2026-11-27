# Review

## Metadata

- Round: 11
- Prior round: Round 10, APPROVE_WITH_CHANGES
- Reviewed: `replan-ux-direction` on `feat/replan-ux-direction` at the supplied revision `6d5b775`. Static review of the full change. `openspec/changes/replan-ux-direction/tasks.md:10` records 71 stub-DOM checks and an Orca browser walk; neither was rerun.

## Findings

### Critical (blocking)

None.

### Moderate

- **Define what a reopened terminal can do after the sleep deadline.** D58 now opens the saved layout while the connection is still live and the host may already have admitted the close. It describes late per-shell results, but not a late refusal or a withdrawal that won. Without that distinction, a healthy connection could leave a shell *Unknown* until restart even after the host confirms nothing stopped. Keep unconfirmed panes noninteractive while the close can still complete, and define when a late reply restores a live pane. Add those cases to the fake-clock acceptance test. (`openspec/changes/document-kumiko-direction/design.md:674–678`; `openspec/roadmap.md:22,40`)
- **Round 10, parked tool contract: partially resolved.** The spec now distinguishes preserving saved setup from activating it, adds a per-action scenario, and keeps team privacy intact. But the role requirement and mutation scenario still state the blanket ban as active, and direction D15 and D19 repeat it without a supersession note. Mark those clauses historical and point directly to D62’s disable-or-refuse rule. No owner decision is needed. (`openspec/changes/document-kumiko-direction/specs/agent-tool-access/spec.md:9–18,165–182`; `openspec/changes/document-kumiko-direction/design.md:187,237,712–719`)
- **Round 10, Tasks from a non-Git project: unresolved; owner decision.** D56 says the folder has no Tasks; D59 keeps the quick link in every mode; D63 defaults it to the selected project. Scratch’s all-projects ruling does not settle the folder case. Record the owner’s decision before `tasks-view` implements it. (`openspec/changes/document-kumiko-direction/design.md:650,665,685–690,721–724`; `openspec/roadmap.md:45`)
- **Restore branch PR lookup to the M2 roadmap entry that supplies it.** Replan D7 says Tasks reuses the Git panel’s GitHub connection for branch PRs. Change 14 depends on change 11, but change 11 and its exit criterion omit branch PR lookup. Name it there and check that it targets the selected checkout’s branch, repository and instance. This restores an existing requirement, not new scope. (`openspec/changes/replan-ux-direction/design.md:81–84`; `openspec/roadmap.md:24,42,45`; `openspec/changes/document-kumiko-direction/specs/source-control/spec.md:68–78`)
- **The mockup still gives conflicting OMP work and request state.** Answering the OMP card sets its tab to `Running` without updating the row or sleep label. A stale invocation can also overwrite a recorded denial or cancellation because `K.perm()` never checks whether the request is still pending. The stable-ID fix covers personal-agent questions, not this card. Apply the same pending-request rule to the OMP card and derive the row, header and sleep label from the same active state. (`design/ux-pass-2026-11/_src/kit.js:661–670`; `design/ux-pass-2026-11/_src/final.html:211–222,300–308,333–334`; `design/ux-pass-2026-11/_src/smoke.mjs:209–216,355–359,606–614`)

### Suggestions

- **Round 10, Start in the main checkout: resolved for the reported path.** Start marks the checkout active, the header counts `Starting`, and the close path clears the indicator when the last active chat closes. Extend the new main-checkout check through close and assert the rendered row and sleep label. The separate window status count is still hard-coded to three. (`design/ux-pass-2026-11/_src/final.html:187–203,211–222,303–308,379`; `design/ux-pass-2026-11/_src/kit.js:661–666`; `design/ux-pass-2026-11/_src/smoke.mjs:615–620`)
- **Round 10, Start dialog focus: resolved in source and stub coverage.** Cancel and Escape share the close path, which finds the replacement opener after repaint. Existing and newly created toasts are inert while the dialog is open. The new overlap check exercises Escape in the stub; a real-browser pass through the same wake overlap would verify keyboard behavior. (`design/ux-pass-2026-11/_src/final.html:171–187`; `design/ux-pass-2026-11/_src/kit.js:689,720–724`; `design/ux-pass-2026-11/_src/smoke.mjs:621–631`)
- **Round 10, milestone assignment: resolved.** The filter matches explicit milestone IDs, Blackgrid’s landing page belongs to M3, and the check verifies that an unassigned record stays off all three milestone pages. (`design/ux-pass-2026-11/_src/final.html:116–120`; `design/ux-pass-2026-11/_src/kit.js:153–156,599–617`; `design/ux-pass-2026-11/_src/smoke.mjs:577–590`)
- **Round 10, prior suggestions:** The plan-request check now clicks the rendered answer; the newly started worktree close remains covered. The parked summaries still identify Codex’s native App Server and the superseded read-only role; D33 now explicitly points to the left-pane Tasks link. M19’s acceptance criterion now requires restarting the real host, resolving the test-design suggestion, not implementing the future test. (`design/ux-pass-2026-11/_src/smoke.mjs:563–576`; `openspec/changes/document-kumiko-direction/proposal.md:29,69`; `openspec/changes/document-kumiko-direction/design.md:392,674–677,764–786,819–825`; `openspec/roadmap.md:22,40`)
- **Round 10, carried findings:** F2 (shared pin), F4 (right-strip focus), M16 (empty Tasks), M18 (delegated-work refusals), M20 (tool card after repaint), parked-layout F1 (saved subfolder), and pre-ship 12 F1 (one checkout per tab) remain resolved. The Direction A path suggestion remains unapplied and non-blocking; A is a historical comparison. (`design/ux-pass-2026-11/_src/smoke.mjs:484–491,519–525,534–547`; `design/ux-pass-2026-11/_src/a.html:143`; `design/ux-pass-2026-11/_src/index.html:132`; `openspec/changes/document-kumiko-direction/design.md:674–678`; `openspec/changes/document-kumiko-direction/specs/workbench-layout/spec.md:397–411,447–457`)
- **Round 10, Scratch wording and border contrast: resolved.** Both Scratch descriptions distinguish project-owned Tasks from the all-projects link. The contrast assertion now includes the selected surface, and the Jump check asserts the scroll request. (`design/ux-pass-2026-11/_src/index.html:126`; `design/ux-pass-2026-11/_src/final.html:356–359`; `design/ux-pass-2026-11/_src/kit.css:7–14`; `design/ux-pass-2026-11/_src/smoke.mjs:474–483,599–604`)

## Verdict

FULL and `skip_specs: true` remain appropriate. Resolve the timeout recovery and permission-contract gaps, restore branch PR lookup to the roadmap, and record the owner’s non-Git Tasks decision. No change to the milestone split is needed.

VERDICT: APPROVE_WITH_CHANGES  
CHANGES_APPLIED: no