# Review

## Metadata

- Round: 16
- Prior round: Round 15, REVISE
- Reviewed: `replan-ux-direction` on `feat/replan-ux-direction`, supplied revision `726145b`, including round 22 (`fb35306`) and round 23 (`726145b`). Static review. `openspec/changes/replan-ux-direction/tasks.md:10` records 93 stub-DOM checks and Orca browser checks. Neither was rerun.

## Findings

**Round 15 follow-up**

- **Accepted input and newer prompt marks remain resolved.** D58 requires evidence that the shell handled the accepted input. A newer prompt alone does not qualify, and the host refuses input after admission. (`openspec/changes/document-kumiko-direction/design.md:674,678`)
- **Agents-mode Tasks scope remains resolved.** The link counts across projects, and the view receives an explicit unscoped value. The smoke case verifies that the user cannot narrow it to the last selected project. (`design/ux-pass-2026-11/_src/final.html:243–258,362`; `design/ux-pass-2026-11/_src/smoke.mjs:735–742`)
- **Non-Git worktree entry points remain resolved.** The folder project's menu and Start dialog offer no worktree action. D63 and the roadmap reserve that choice for Git projects. (`design/ux-pass-2026-11/_src/final.html:183–192,283–289`; `design/ux-pass-2026-11/_src/smoke.mjs:687–698`; `openspec/changes/document-kumiko-direction/design.md:725`; `openspec/roadmap.md:45`)
- **Completed writes versus handled input remains resolved.** D58 and the roadmap require refusal without closing either shell when a partial line was fully written but the subsequent marks belong to another command. (`openspec/changes/document-kumiko-direction/design.md:674,678`; `openspec/roadmap.md:22,40`)
- **The read-only role in the collaboration contract remains resolved.** The proposal marks that role historical, personal sessions stay private regardless of permissions, and who may ask another owner's agent remains an M4 decision. (`openspec/changes/document-kumiko-direction/proposal.md:29`; `openspec/changes/document-kumiko-direction/specs/collaboration-deployment/spec.md:68–85`; `openspec/changes/document-kumiko-direction/design.md:714–718`)
- **A default plan for non-Git projects remains resolved.** D56 and D64 include folder projects. The smoke check now selects **Open plan** from the rendered `lattice-notes` menu and verifies the resulting plan. Scratch remains planless. (`openspec/changes/document-kumiko-direction/design.md:650,665,729–733`; `design/ux-pass-2026-11/_src/final.html:375–377`; `design/ux-pass-2026-11/_src/smoke.mjs:687–698`)
- **The Scratch-first landing remains resolved.** The parked specs require empty Scratch with **New terminal**, and the proposal marks Personal-first as historical. (`openspec/changes/document-kumiko-direction/specs/collaboration-deployment/spec.md:20–29`; `openspec/changes/document-kumiko-direction/specs/workbench-layout/spec.md:473–479`; `openspec/changes/document-kumiko-direction/proposal.md:11,64`)
- **Zero-shell sleep admission remains resolved.** The host still checks every named session. The acceptance cases unload an idle chat and keep its view loaded if a turn or permission request starts after the desktop's last check. (`openspec/changes/document-kumiko-direction/design.md:674,678`; `openspec/roadmap.md:40`)
- **Default plans and plan membership remain distinct.** `blackgrid-site` has its own default and still belongs to Blackgrid's plan. The smoke check verifies both. (`design/ux-pass-2026-11/_src/final.html:118–126`; `design/ux-pass-2026-11/_src/smoke.mjs:750–757`)
- **Refusal reasons, deadline recovery, and inbound input remain resolved.** A late admission preserves the reopened view, new terminal, and draft. Bytes in the host's inbound queue count as accepted even when the writer is empty. (`openspec/changes/document-kumiko-direction/design.md:674,677–678`; `openspec/roadmap.md:22,40`)
- **Sleeping icons and Tobi's duplicate remain resolved.** Only the sleeping row's icons dim. The duplicate case checks that the issue moves from Open to Closed in Tasks and from Todo to Done on the cycle board. (`design/ux-pass-2026-11/_src/final.html:50–51`; `design/ux-pass-2026-11/_src/smoke.mjs:719–733`; `openspec/changes/replan-ux-direction/tasks.md:10`)
- **Main-checkout Start and working counts remain resolved.** The checks cover work appearing after Start, clearing after chat close, and running shells keeping their checkouts awake. Round 22 also closes the agent drawer when the left-pane Tasks link opens the table. (`design/ux-pass-2026-11/_src/smoke.mjs:628–635,700–717,743–748,774–778`; `design/ux-pass-2026-11/_src/final.html:254`)
- **Start focus during a wake repaint is resolved.** The Orca record now covers a wake repaint with Start open. Focus stayed in the dialog, the page stayed inert, and Escape returned focus to the replacement Start button. (`design/ux-pass-2026-11/_src/final.html:185–199`; `design/ux-pass-2026-11/_src/smoke.mjs:636–647`; `openspec/changes/replan-ux-direction/tasks.md:10`)
- **The carried Direction A path suggestion is resolved.** The status bar uses `coPath(S.co)` and has a worktree smoke case. Round 23 also makes a newly opened Scratch terminal show the same folder as the Final status bar. (`design/ux-pass-2026-11/_src/a.html:143`; `design/ux-pass-2026-11/_src/kit.js:70,426,675`; `design/ux-pass-2026-11/_src/final.html:402`; `design/ux-pass-2026-11/_src/smoke.mjs:128–134,813–817`)
- **Start wording and the task record remain resolved.** D7 and the decision page qualify the worktree choice by Git. The proposal and task 3.2 name the collaboration spec edit. (`openspec/changes/replan-ux-direction/design.md:83`; `design/ux-pass-2026-11/_src/index.html:121`; `openspec/changes/replan-ux-direction/proposal.md:36`; `openspec/changes/replan-ux-direction/tasks.md:25`)
- **Focus after successful Start or tab close is resolved.** Start focuses the new chat tab. Closing from the strip focuses the surviving active tab or **New tab**. The smoke case covers the empty strip, and Orca records keyboard Start and close with a surviving tab. (`design/ux-pass-2026-11/_src/final.html:209–214`; `design/ux-pass-2026-11/_src/kit.js:668–673`; `design/ux-pass-2026-11/_src/smoke.mjs:779–790`; `openspec/changes/replan-ux-direction/tasks.md:10`)
- **The configured-agent launch target is resolved in the collaboration spec.** The terminal is ready in Scratch. A configured structured agent is available after the user opens or selects a folder, without an account, team connection, or plan. This matches the built launcher's checkout requirement. D41 still needs the correction below. (`openspec/changes/document-kumiko-direction/specs/collaboration-deployment/spec.md:20–29`; `openspec/specs/agent-sessions/spec.md:9–23,37–41`)
- **The non-default-plan and deep-link suggestion is resolved.** The sidebar and fragment validator use `finalPlans()`. The smoke case adds a plan that is no project's default, checks that Planning lists it, and verifies that the Final page rejects Direction B's `release` plan. (`design/ux-pass-2026-11/_src/final.html:304–307,405–410`; `design/ux-pass-2026-11/_src/smoke.mjs:798–805`)
- **The D62 test suggestion is resolved.** The test list requires both paths to be blocked or the configuration refused. It distinguishes an enforceable Never denial from an action the runtime cannot enforce. (`openspec/changes/document-kumiko-direction/design.md:715–717`)
- **The active-tab accessibility suggestion is resolved.** Checkout and agent chat strips mark the current button with `aria-current="true"`. The smoke case checks that each strip marks only the active tab. (`design/ux-pass-2026-11/_src/kit.js:440–445`; `design/ux-pass-2026-11/_src/final.html:366`; `design/ux-pass-2026-11/_src/smoke.mjs:792–796`)

### Critical (blocking)

None.

### Moderate

- **The project menu button is keyboard-visible, but opening the menu leaves focus behind.** Pressing Enter on the named button appends the menu at the end of `body` without moving focus. The next Tab goes to another page control instead of a menu action. Escape does not close the menu and can close the Tasks view behind it. Move focus into the menu, handle Escape before Tasks, and return focus to the opener on dismissal. The current checks cover button visibility and a separate click on **Open plan**, not the keyboard sequence through the menu. (`design/ux-pass-2026-11/_src/final.html:52,270,283–290`; `design/ux-pass-2026-11/_src/kit.js:727–732`; `design/ux-pass-2026-11/_src/smoke.mjs:687–698,807–812`; `openspec/changes/replan-ux-direction/tasks.md:10`)
- **D41 still gives the superseded first-launch instruction.** Its status points to Scratch, but the next bullet still says to open directly in Personal for an already configured agent. The qualification table also still calls for a Personal-first launch. Mark the old instruction historical and update the qualification row to match the revised collaboration spec: terminal in Scratch first, structured agent launch after folder selection. (`openspec/changes/document-kumiko-direction/design.md:487–488,799`; `openspec/changes/document-kumiko-direction/specs/collaboration-deployment/spec.md:20–29`)

### Suggestions

- **Exercise the browser's last-tab fallback.** The Orca record covers closing a chat with a surviving tab. The stub covers the empty strip. Extend the keyboard walk through closing the last tab and activating the focused **New tab** button. (`design/ux-pass-2026-11/_src/smoke.mjs:779–790`; `openspec/changes/replan-ux-direction/tasks.md:10`)

## Verdict

FULL and `skip_specs: true` remain appropriate. The round 15 fixes are present in the mockup and the revised collaboration spec. Before approval, finish keyboard navigation through the project menu and align D41 with the first-launch contract. Neither fix requires a new scope decision.

VERDICT: REVISE  
CHANGES_APPLIED: n/a