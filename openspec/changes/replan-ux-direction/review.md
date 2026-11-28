# Review

## Metadata

- Round: 43
- Prior round: Round 42, REVISE
- Reviewed: `replan-ux-direction` on `feat/replan-ux-direction`, revision `7017bc4`. Static review. The 169 passing smoke checks were reported, not rerun.

## Findings

**Round 42 follow-up**

- **Resolved. D58 follows the view's outcome after admission.** A queued selection waits for the last shell result or the host-loss or no-answer path. It runs the wake steps only if the view unloaded. If agent work kept the view loaded, it opens that view with the confirmed shell outcomes. `openspec/changes/document-kumiko-direction/design.md:674–678`; `openspec/roadmap.md:22,40`.
- **Resolved. Pending request records drive the folded badge, bell and inbox.** The fixture adds only a `REQS` record. Answering it or closing its chat retires that request without clearing the main checkout's request. The smoke check exercises the rendered row and inbox, but reads the bell's count helper rather than the rendered badge. `design/ux-pass-2026-11/_src/kit.js:306,668–676`; `design/ux-pass-2026-11/_src/final.html:241,269–273,357–359,406`; `design/ux-pass-2026-11/_src/smoke.mjs:1311–1320`.
- **Still resolved.** The Agents-mode chat key ignores the inbox tab while an agent is selected. First launch still makes **Connect to team server** conditional on M4. The Direction A and C check still exercises the rendered answer and checks that it removes the exact request without opening the chat. `design/ux-pass-2026-11/_src/kit.js:642`; `design/ux-pass-2026-11/_src/smoke.mjs:1304–1310,1331–1335`; `openspec/changes/document-kumiko-direction/specs/collaboration-deployment/spec.md:20–25`.
- **Partially resolved. The drawer key still depends on the tab behind it.** The key now includes the agent and chat, but the Projects branch still appends `S.view` and `at`, the underlying checkout's active tab. The smoke check switches between two checkouts whose active tab is `t1`. [INFERENCE] Select Kumiko's `roadmap.md` tab, open Mori's drawer, scroll, then select Blackgrid. The drawer stays open but its key changes from `t2` to `t1`. Key drawer scroll independently of the covered view, and test the switch with different active tabs. `design/ux-pass-2026-11/_src/kit.js:189–195,589–595,642,663`; `design/ux-pass-2026-11/_src/final.html:339–344,400–407`; `design/ux-pass-2026-11/_src/smoke.mjs:1326–1330`.
- **Resolved for the reported ambiguity.** The parked execution spec separates requests made in an existing chat from Tasks **Start** and rules out the selected checkout as a third chooser option. The proposal lists `execution-workspaces` among the six amended parked specs. `openspec/changes/document-kumiko-direction/specs/execution-workspaces/spec.md:9–18`; `openspec/changes/replan-ux-direction/proposal.md:36`.

### Critical (blocking)

None.

### Moderate

- **The parked execution spec applies the Git chooser to folder tasks.** It says **Start** on a Tasks item asks for a main checkout or a new worktree, without limiting that rule to Git projects. D63 and the M3 roadmap require **Start** on a folder project's local task to open the chat directly. State both cases in the requirement so the parked spec preserves the settled M3 behavior. `openspec/changes/document-kumiko-direction/specs/execution-workspaces/spec.md:9–14`; `openspec/changes/document-kumiko-direction/design.md:722–725`; `openspec/roadmap.md:45,49`.
- **D63 does not say how a local task in a multi-project plan gets its execution project.** A task belongs to a plan, and a plan can list several projects. The mockup assumes each local task already has a project in `r.p` and passes it directly to **Start**, where it determines which main checkout and worktree choices appear. Specify whether the task has an explicit execution project or **Start** asks for one when the plan does not identify a unique project. `openspec/changes/document-kumiko-direction/design.md:725,729–732`; `design/ux-pass-2026-11/_src/final.html:129–130,183–191`.

### Suggestions

- Assert the rendered bell badge when a request arrives, is answered and is withdrawn. The current helper assertion would still pass if the bell displayed the wrong value. `design/ux-pass-2026-11/_src/smoke.mjs:1311–1320`; `design/ux-pass-2026-11/_src/final.html:395–406`.

## Verdict

Finish isolating the drawer's scroll key, limit the parked chooser requirement to Git projects, and define how **Start** finds the execution project for a local task in a multi-project plan. The settled change 11 Git indicators and M3 folder Start decisions remain unchanged.

VERDICT: REVISE  
CHANGES_APPLIED: n/a