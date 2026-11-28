# Review

## Metadata

- Round: 98
- Prior round: Round 97, REVISE
- Reviewed: `replan-ux-direction` on `feat/replan-ux-direction`, revision `4ab7621`. Static review under D12; no smoke checks run.

## Findings

**Round 97 follow-up**

- **Open folder: resolved.** The help now says Kumiko checks Git, brings in an unopened containing checkout for a subfolder, and treats a nested repository as a separate project. The missing folder-row demonstration remains out of scope under D12. `design/ux-pass-2026-11/final.html:1260`; `openspec/changes/document-kumiko-direction/design.md:649-651`; `openspec/changes/replan-ux-direction/design.md:282-283`.
- **Closing a chat paused for approval: now out of scope under D12; the reported case was fixed.** Closing prompts before withdrawing the request. Cancel leaves the tab and request intact. `design/ux-pass-2026-11/final.html:1043-1048,1435-1442`; `openspec/changes/replan-ux-direction/design.md:287-288`.
- **Mixed-tab warning: now out of scope under D12; the reported case was addressed.** One prompt names the working agent and every terminal running a program. The PowerShell pane in **Batch streamed text** is back at its prompt, so it does not need a separate warning under the built close rule. The earlier Git-panel chat and Blackgrid dev-server confirmations remain covered. `design/ux-pass-2026-11/final.html:555-572,772-792,1218,1435-1442`; `openspec/specs/workbench-layout/spec.md:273-290`; `openspec/changes/replan-ux-direction/design.md:287-289`.
- **Per-group launcher: resolved.** The parked proposal and D28/D30 identify the per-group launcher as historical. The Projects tab strip's `+` opens the labeled menu, and the empty state's **New terminal** remains direct. `openspec/changes/document-kumiko-direction/proposal.md:28`; `openspec/changes/document-kumiko-direction/design.md:339,363`; `openspec/changes/document-kumiko-direction/specs/workbench-layout/spec.md:440-448`; `design/ux-pass-2026-11/final.html:827-830,1411-1422`.
- **M5 integration wording: resolved.** M5 names only the GitHub and GHES work left after changes 11 and 14 and M3's mention intake. `openspec/roadmap.md:42,45,49,55`.
- **Launch and sleep bookkeeping: deferred to change 9.** An unanswered launch still keeps the surface awake, shows its pane as *Unknown*, and offers no second launch. After host loss, **Start shell** still requires confirmation that the pane's own shell stopped. Change 14 now names change 9 as a prerequisite for the session gate. `openspec/changes/document-kumiko-direction/design.md:675-676`; `openspec/roadmap.md:40,45`.
- **Earlier carryovers: unchanged.** Independent left-sidebar collapse remains a change 8 requirement; its absence in the mockup is out of scope. D12 still includes the strategy and freezes directions A, B and C. The parked proposal still marks the old planning terminology as superseded, and D63/D64 retain the Tasks scopes and multi-project plans. `openspec/changes/replan-ux-direction/design.md:123-126,282-284`; `openspec/roadmap.md:39`; `openspec/changes/document-kumiko-direction/proposal.md:15`; `openspec/changes/document-kumiko-direction/design.md:725-733`.

### Critical (blocking)

None.

### Moderate

- **The parked terminal-close rule still requires a warning for an idle shell.** D7 and the parked terminal spec say to warn before terminating running processes, without excluding a shell waiting at its prompt. The built `workbench-layout` and `terminal-sessions` specs explicitly close that shell without warning and require one confirmation for busy or unknown-activity terminals. Align the parked decision, spec and proposal with the built rule so change 8 does not inherit two close contracts. This is a plan-text finding. `openspec/changes/document-kumiko-direction/design.md:99-102`; `openspec/changes/document-kumiko-direction/specs/terminal-sessions/spec.md:53-66`; `openspec/changes/document-kumiko-direction/proposal.md:31`; `openspec/specs/workbench-layout/spec.md:273-290`; `openspec/specs/terminal-sessions/spec.md:182-203`.
- **Task creation has two contracts for a plan that lists several projects.** D33 inherits the selected project and treats the title as the minimum input. The parked `work-planning` spec makes the title the only required input. D63 requires the user to pick the task's execution project at creation when its owning plan lists several projects. Amend the creation rule and scenarios to distinguish the owning plan from the execution project. Keep title-only creation for a plan with one project and require the project choice for a plan with several. `openspec/changes/document-kumiko-direction/design.md:392-395,725`; `openspec/changes/document-kumiko-direction/specs/work-planning/spec.md:35-44`.

### Suggestions

- Put the tab-close and chat-history exception in D12 itself. D12 currently uses a missing close confirmation as its example of an in-scope mockup contradiction, while the builder notes record the owner's later exclusion. Keep plan-text contradictions in scope. `openspec/changes/replan-ux-direction/design.md:123-126,287-291`.

## Verdict

Align the terminal-close and multi-project task-creation contracts before approval.

VERDICT: REVISE  
CHANGES_APPLIED: n/a