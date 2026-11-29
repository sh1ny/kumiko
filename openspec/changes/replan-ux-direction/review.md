# Review

## Metadata

- Round: 99
- Prior round: Round 98, REVISE
- Reviewed: `replan-ux-direction` on `feat/replan-ux-direction`, revision `277e489`. Static review under D12; no smoke checks run.

## Findings

**Round 98 follow-up**

- **Terminal close: resolved for idle and ended terminals.** D7, the parked proposal and the parked terminal spec now agree that a shell at its prompt and an ended terminal close without warning. D7 and the proposal also cover unknown activity, but the parked spec still does not. See Moderate. `openspec/changes/document-kumiko-direction/design.md:101`; `openspec/changes/document-kumiko-direction/proposal.md:31`; `openspec/changes/document-kumiko-direction/specs/terminal-sessions/spec.md:53-70`.
- **Multi-project task creation: resolved.** D33 and the parked spec distinguish the owning plan from the execution project. A title suffices for a single-project plan; otherwise the user also picks the project. Add subtask inherits its parent’s project. `openspec/changes/document-kumiko-direction/design.md:394-395,725`; `openspec/changes/document-kumiko-direction/specs/work-planning/spec.md:35-48`.
- **Review-scope wording: resolved.** D12 explicitly excludes mockup tab-close and chat-history behavior while retaining plan-text contradictions. The active-tab successor is recorded in the builder notes. `openspec/changes/replan-ux-direction/design.md:123-126,287-292`.
- **Launch bookkeeping: remains deferred to change 9.** The plan retains the visible rule: an unanswered launch keeps the surface awake, shows its pane as *Unknown* and offers no second launch. Change 14 still depends on change 9’s session gate. `openspec/changes/document-kumiko-direction/design.md:675-676`; `openspec/roadmap.md:40,45`.

### Critical (blocking)

None.

### Moderate

- **The parked terminal spec still leaves unknown activity outside the explicit warning rule.** It requires a warning before terminating running processes, and its multi-terminal scenario covers only running terminals. Neither tells the builder what to do when the host cannot tell whether a terminal is busy. D7 and both built specs require one confirmation naming every busy or unknown-activity terminal. State that trigger in the parked requirement and cover a tab with busy, unknown, prompt-idle and ended terminals. This is a plan-text finding. `openspec/changes/document-kumiko-direction/specs/terminal-sessions/spec.md:53-70`; `openspec/changes/document-kumiko-direction/design.md:101`; `openspec/specs/terminal-sessions/spec.md:182-203`; `openspec/specs/workbench-layout/spec.md:273-290`.
- **The final mockup can launch work before a sleeping checkout finishes waking.** Start on Mythspine PR #120 and choose **Main checkout**. `startIn` clears the sleep flag and adds a chat in *Starting* state before navigation can run the wake steps. The wake view also leaves the tab-strip `+` active, so **New terminal** and **New agent chat** add tabs while the wake bar still runs. D58 puts the wake steps before a held launch runs in the restored view, and change 14 applies that order to **Main checkout**. Show that order in the mockup and remove the “wakes it at once” exception from the replan design. This concerns visible launch order, not host bookkeeping. `design/ux-pass-2026-11/final.html:440,489,1153,1183,1193-1207,1372,1415-1422,1050`; `openspec/changes/document-kumiko-direction/design.md:675,679`; `openspec/roadmap.md:45`; `openspec/changes/replan-ux-direction/design.md:187,257`.

### Suggestions

- Update the replan proposal’s Impact list to include `AGENTS.md` and the parked `terminal-sessions` and `work-planning` specs. It still names only the earlier eight specs. `openspec/changes/replan-ux-direction/proposal.md:36`; `AGENTS.md:101-102`.

## Verdict

Make the unknown-activity warning explicit in the parked terminal spec and align the mockup’s launch order with D58.

VERDICT: REVISE  
CHANGES_APPLIED: n/a