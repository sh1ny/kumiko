# Review

## Metadata

- Round: 40
- Prior round: Round 39, REVISE
- Reviewed: `replan-ux-direction` on `feat/replan-ux-direction`, revision `6d9a7c2`. Static review of the plan, parked specs, mockup sources, and built pages. The 162 passing smoke checks and browser click checks were reported, not rerun.

## Findings

**Round 39 follow-up**

- **Resolved. M3 owns GitHub mention intake.** The roadmap assigns intake to M3 over the connection built in M2. D62 checks the sender before waking the agent and tests that an unauthorized sender cannot wake it even under Allow. Other GitHub and GHES integrations stay in M5. `openspec/roadmap.md:42,45,49,55`; `openspec/changes/document-kumiko-direction/design.md:714–717`.
- **Resolved. A and C answer inside agent cards without opening the chat.** The shared answer button stops propagation to the card's navigation handler in both pages. The test map records browser clicks that cleared the request and left the overview open. `design/ux-pass-2026-11/_src/kit.js:574`; `design/ux-pass-2026-11/_src/a.html:121`; `design/ux-pass-2026-11/_src/c.html:125`; `openspec/changes/replan-ux-direction/tasks.md:10`.
- **Resolved. Widened Planning Tasks keeps its offset across plan changes.** Only the narrowed table key includes the plan. The smoke case checks that changing plans preserves the widened offset and narrowing does not reuse it. `design/ux-pass-2026-11/_src/kit.js:642`; `design/ux-pass-2026-11/_src/smoke.mjs:1298–1303`.
- **Resolved. Local-task rows name their owning plan outside that plan's narrowed view.** The smoke fixture gives two plans an `L1` with the same title and project and checks that the widened view names both plans. `design/ux-pass-2026-11/_src/final.html:128,367,375`; `design/ux-pass-2026-11/_src/smoke.mjs:1171–1178`.
- **Resolved. Direction B offers Deny.** The OMP card exposes both Allow once and Deny, and the smoke case checks for both controls. `design/ux-pass-2026-11/_src/b.html:145–148`; `design/ux-pass-2026-11/_src/smoke.mjs:1308–1312`.

### Critical (blocking)

None.

### Moderate

- **Folding worktrees can hide the project's only Needs you indicator.** [INFERENCE] The parent row shows the main checkout's request count. When its worktrees are folded, the fold summary reports hidden worktrees and whether any agent is working, but not whether a request is waiting. A worktree can therefore need an answer without any cue on the project row, contrary to the M2 exit criterion. Show the folded worktrees' pending count separately from the main checkout's count, and test that answering or withdrawing the request clears it. `openspec/roadmap.md:23`; `design/ux-pass-2026-11/_src/final.html:235–239,269–276`.
- **Sleep does not specify what happens when agent work starts after admission.** D58 forbids sleep while an agent works or a permission waits, but checks agent activity only through admission. It then commits the surface to sleep once shell results arrive. [INFERENCE] If a valid turn or permission starts while those results are pending, the current rules can mark the checkout asleep with active work. Specify what prevents that transition or what keeps the view loaded, without undoing the admitted shell close. Add a deterministic case that holds the final shell result while agent activity starts. `openspec/roadmap.md:22,40`; `openspec/changes/document-kumiko-direction/design.md:672–678`.
- **The parked first-launch scenario does not distinguish M2 from M4.** M2 introduces Scratch-first launch; M4 introduces the team server and onboarding. The parked scenario requires **Connect to team server** alongside **New terminal** on first launch without qualifying when that control exists. Make the connection control conditional on team support shipping so the M2 acceptance scenario requires neither a disabled control nor M4 work. `openspec/roadmap.md:39,54`; `openspec/changes/document-kumiko-direction/specs/collaboration-deployment/spec.md:20–25`.

### Suggestions

- **Make the A/C smoke case check behavior rather than handler text.** It currently checks for a `stopPropagation()` suffix without answering a request. The neighboring Direction C case already models the parent click. Use that pattern to check that the selected request disappears and the overview stays open. `design/ux-pass-2026-11/_src/smoke.mjs:1014–1021,1304–1307`.

## Verdict

Round 39's findings are resolved. Fix the folded-worktree request indicator and clarify the sleep and first-launch contracts. The settled change 11 Git indicators and M3 folder Start decisions remain unchanged.

VERDICT: REVISE  
CHANGES_APPLIED: n/a