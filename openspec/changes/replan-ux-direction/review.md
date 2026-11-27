# Review

## Metadata

- Round: 15
- Prior round: Round 14, REVISE
- Reviewed: `replan-ux-direction` on `feat/replan-ux-direction`, supplied revision `1bf9866`, including `1986470`. Static review. `openspec/changes/replan-ux-direction/tasks.md:10` records 87 stub-DOM checks and Orca browser checks. Neither was rerun.

## Findings

**Round 14 follow-up**

- **Accepted input and newer prompt marks: remains resolved.** Admission requires evidence that the shell handled accepted input, not just a newer prompt. Input that arrives after admission is refused. (`openspec/changes/document-kumiko-direction/design.md:674,678`)
- **Agents-mode Tasks scope: remains resolved.** The link counts across projects, the table receives an explicit unscoped value, and the smoke case verifies there is no narrowing control. (`design/ux-pass-2026-11/_src/final.html:243–254,361`; `design/ux-pass-2026-11/_src/kit.js:539–555`; `design/ux-pass-2026-11/_src/smoke.mjs:732–739`)
- **Non-Git worktree entry points: remains resolved.** The folder menu and Start dialog omit worktree creation, and D63 and the roadmap reserve it for Git projects. (`design/ux-pass-2026-11/_src/final.html:185–191,218,283–287`; `design/ux-pass-2026-11/_src/smoke.mjs:686–695`; `openspec/changes/document-kumiko-direction/design.md:725`; `openspec/roadmap.md:45`)
- **Completed writes versus handled input: remains resolved.** The acceptance case still requires refusing sleep without closing either shell when a partial line was fully written but the subsequent marks belong to another command. (`openspec/changes/document-kumiko-direction/design.md:674,678`; `openspec/roadmap.md:22,40`)
- **Read-only role in the collaboration contract: remains resolved.** The old role is historical, sessions stay private regardless of action permissions, and who may ask another owner's agent remains an M4 decision. (`openspec/changes/document-kumiko-direction/proposal.md:29,69`; `openspec/changes/document-kumiko-direction/specs/collaboration-deployment/spec.md:68–85`; `openspec/changes/document-kumiko-direction/design.md:714–718`)
- **Non-Git default plan: remains resolved.** D56 and D64 give folder projects a default plan. `lattice-notes` has its own plan and menu entry; Scratch has no plan. (`openspec/changes/document-kumiko-direction/design.md:650,665,729–733`; `design/ux-pass-2026-11/_src/final.html:126–131,283–287,373–376`)
- **Personal-first onboarding: resolved for the landing view.** The parked scenarios now open Scratch, and the proposal marks Personal-first as historical. Account-free local work and optional team connection remain. The configured-agent wording has a separate gap below. (`openspec/changes/document-kumiko-direction/specs/collaboration-deployment/spec.md:20–29,39–41`; `openspec/changes/document-kumiko-direction/proposal.md:10–11,64`)
- **Zero-shell sleep admission: resolved.** D58 requires the same host request with no shells and all named sessions. The acceptance cases unload an idle chat and keep it loaded if a turn or permission request starts after the desktop's last check. (`openspec/changes/document-kumiko-direction/design.md:674,678`; `openspec/roadmap.md:40`)
- **Default plan versus plan membership: resolved.** `blackgrid-site` has its own default while Blackgrid still lists it. Planning reads the plan catalog as well as the default links, excluding Direction B's sample plan. (`design/ux-pass-2026-11/_src/final.html:118–125,283–287,303–311`; `design/ux-pass-2026-11/_src/smoke.mjs:747–754`)
- **Refusal reasons, deadline recovery, and inbound input: resolved.** D58 preserves the reopened view, new terminal, and draft after late admission. It now counts input on host receipt and requires refusal when the inbound queue holds bytes even though the writer is empty. (`openspec/changes/document-kumiko-direction/design.md:674,677–678`; `openspec/roadmap.md:22,40`)
- **Sleeping icons and Tobi's duplicate: remains resolved.** The icon-only selector and recorded browser opacity check remain. The duplicate test checks both Tasks and the cycle board. (`design/ux-pass-2026-11/_src/final.html:50–51`; `design/ux-pass-2026-11/_src/smoke.mjs:716–731`; `openspec/changes/replan-ux-direction/tasks.md:10`)
- **Main-checkout Start and working count: remains resolved.** The tests cover starting and closing the chat, the status count, drawer inertness, and shells that keep their checkouts awake after chat closure. (`design/ux-pass-2026-11/_src/smoke.mjs:627–634,697–715,740–746`)
- **Start focus after a wake repaint: still open in the browser record.** The stub tests Escape after the opener is replaced. The new Orca keyboard wake does not report leaving Start open through a repaint and then pressing Escape. (`design/ux-pass-2026-11/_src/smoke.mjs:635–649`; `openspec/changes/replan-ux-direction/tasks.md:10`)
- **Carried findings: earlier resolutions stand.** Direction A's worktree-path suggestion remains open and non-blocking. Its status bar still reads the project path. (`design/ux-pass-2026-11/_src/a.html:143`)
- **Start wording and task record: resolved.** D7 and the decision page qualify Start by Git. The proposal and task 3.2 name the collaboration spec edit. (`openspec/changes/replan-ux-direction/design.md:83`; `design/ux-pass-2026-11/_src/index.html:121`; `openspec/changes/replan-ux-direction/proposal.md:36`; `openspec/changes/replan-ux-direction/tasks.md:25`)

### Critical (blocking)

None.

### Moderate

- **Keyboard focus is lost when Start succeeds or a tab closes.** Round 21 makes the new worktree visible and makes the tab controls keyboard reachable. On Start confirmation, `closeDlg()` restores focus to the Tasks opener, then `K.go()` removes it. On tab close, the focused close button is itself removed. `refocus()` only looks for the old control and has no fallback in either case. Focus the new checkout or chat after Start, and a surviving tab or **New tab** after close. Verify those transitions with the keyboard in the browser. The new smoke cases check the selected row and button markup, not where focus lands. (`design/ux-pass-2026-11/_src/final.html:159,198–214`; `design/ux-pass-2026-11/_src/kit.js:440–445,644–672`; `design/ux-pass-2026-11/_src/smoke.mjs:755–769`; `openspec/changes/replan-ux-direction/tasks.md:10`)
- **The configured-agent onboarding scenario leaves the launch target ambiguous.** The parked collaboration spec says Scratch is ready for an already configured agent and requires agent entry points on first launch. D57 puts projectless chats in Agents, M2 Agents ships with Needs you, and the built structured launcher requires a selected checkout even when the runtime is configured. State what the first-launch entry point does: opening or selecting a folder for a structured session is distinct from requiring an account, a team connection, or a plan. Name any later projectless agent entry point separately. (`openspec/changes/document-kumiko-direction/specs/collaboration-deployment/spec.md:20–29`; `openspec/changes/document-kumiko-direction/design.md:665`; `openspec/changes/replan-ux-direction/design.md:49–56`; `openspec/specs/agent-sessions/spec.md:9–23,37–41`)

### Suggestions

- **Test a final plan that is not anyone's default.** The new smoke case would pass if Planning went back to listing only default links. Also use the same final-plan catalog for navigation and deep links: `#mode=planning&plan=release` currently opens the Direction B plan in the center with no corresponding sidebar row. (`design/ux-pass-2026-11/_src/smoke.mjs:747–754`; `design/ux-pass-2026-11/_src/final.html:303–311,368–370`; `design/ux-pass-2026-11/_src/kit.js:173–175,704–722`)
- **Carry the two-path permission case into D62's test list.** M3 now requires blocking both paths or refusing the configuration. D62 states the same enforcement rule but lists only single-path failures and the enforceable Allow and Ask cases. Add the two-path case there and include an enforceable Never case so denial is tested separately from runtime incapability. (`openspec/roadmap.md:49`; `openspec/changes/document-kumiko-direction/design.md:715–717`)
- **Expose the active tab to assistive technology.** Checkout and agent chat tabs now use buttons, but only the visual `on` class identifies the active one. Give each strip a programmatically readable current selection. (`design/ux-pass-2026-11/_src/kit.js:440–445`; `design/ux-pass-2026-11/_src/final.html:363–366`)

## Verdict

FULL and `skip_specs: true` remain appropriate. Round 20 resolves the three blocking-to-approval findings from Round 14. Before approval, clarify the configured-agent first-launch contract and preserve keyboard focus after Start and tab close.

VERDICT: REVISE  
CHANGES_APPLIED: n/a