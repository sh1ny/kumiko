# Review

## Metadata

- Round: 96
- Prior round: Round 94, REVISE
- Reviewed: `replan-ux-direction` on `feat/replan-ux-direction`, revision `006bfc1`. Static review under D12. The reported smoke checks were not rerun.

## Findings

**Round 94 follow-up**

- **Direction A’s Panel focus: resolved in round 104, now out of scope under D12.** Reopening Panel explicitly moves focus to Hide panel. `design/ux-pass-2026-11/_src/a.html:137`; `openspec/changes/replan-ux-direction/design.md:123-126`.
- **Directions B and C’s Tasks counts: resolved in round 104, now out of scope under D12.** Both counts exclude closed records and respect the widened scope. `design/ux-pass-2026-11/_src/b.html:98`; `design/ux-pass-2026-11/_src/c.html:103`; `openspec/changes/replan-ux-direction/design.md:123-126`.
- **Comparison table’s Tasks scopes: resolved.** It now names the selected plan in Planning and all projects in Agents, Scratch, and folder projects without Git. `design/ux-pass-2026-11/index.html:447`; `openspec/changes/document-kumiko-direction/design.md:725`.
- **Round 93 carryovers: still closed.** Direction C’s plan-scoped Tasks link and Direction A’s Open plan focus and Panel placement are now out of scope. The comparison table still records D64’s one-plan-per-project default and permits a plan to list several projects. `openspec/changes/replan-ux-direction/review.md:13-16`; `openspec/changes/replan-ux-direction/design.md:123-126`; `design/ux-pass-2026-11/index.html:494`.
- **Launch and sleep bookkeeping: deferred to change 9.** D58 and the roadmap retain the user-visible rule: an unanswered launch keeps the surface awake, shows the pane as Unknown, and offers no second launch. After host loss, Start shell requires confirmation that the pane’s own shell stopped. Change 9 owns how the host records and reports those outcomes. `openspec/changes/document-kumiko-direction/design.md:669-676`; `openspec/roadmap.md:22,40`.

### Critical (blocking)

None.

### Moderate

- **Final presents Open folder as always adding a project.** [INFERENCE] Its help text says Kumiko adds the folder as a project, and the list renders main checkouts and worktrees but no folder rows. D56 says that a saved subfolder that resolves to its containing checkout appears *under that checkout*, even if the checkout first has to be brought in. D57 gives the folder row its own surface. Correct the help text and show a selectable folder row with its own Files and Sessions and the containing checkout’s Changes. `design/ux-pass-2026-11/final.html:1258-1274`; `openspec/changes/document-kumiko-direction/design.md:649-651,660-662`; `openspec/changes/document-kumiko-direction/specs/workbench-layout/spec.md:16-18,524-533`.
- **Final leaves the left sidebar permanently open.** [INFERENCE] Its frame always renders the left pane and only offers a right-panel toggle. D59 explicitly preserves D28’s independent sidebar collapse, and roadmap change 8 calls for checking the frame with either sidebar or both hidden. Show that the left sidebar can collapse and reopen without switching modes or changing the work in view. `design/ux-pass-2026-11/final.html:340-348,1316,1399-1404`; `openspec/changes/document-kumiko-direction/design.md:341,686`; `openspec/roadmap.md:39`.
- **Final’s tab-strip `+` starts a terminal instead of offering the decided launcher.** [INFERENCE] In a Git checkout, clicking `+` immediately adds a PowerShell tab. The parked layout spec requires a labeled click menu for supported view types, including a terminal or chat where applicable. Keep the empty-state **New terminal** button direct and make `+` show the choices. `design/ux-pass-2026-11/final.html:815-829,1050`; `openspec/changes/document-kumiko-direction/design.md:339,363`; `openspec/changes/document-kumiko-direction/specs/workbench-layout/spec.md:440-452`.
- **Final closes tabs with running work without confirmation.** [INFERENCE] The same close action immediately removes the running Git-panel chat and the Blackgrid split with `bun run dev`. D7 requires confirmation before stopping a working agent or closing a terminal with running processes. Show the warning and allow cancellation before removing either tab. `design/ux-pass-2026-11/final.html:561-572,819,1043-1048,1218`; `openspec/changes/document-kumiko-direction/design.md:99-101`.

### Suggestions

- **Name the strategy in D12’s scope.** The owner’s round 96 scope includes `openspec/strategy.md`, but D12’s list of plan documents omits it. `openspec/changes/replan-ux-direction/design.md:123-126`.
- **Use “plan” in the parked proposal’s cross-repository planning bullet.** It still says a project spans repositories, while D56 assigns that role to a plan. Update that bullet or label it historical so readers do not need the terminology mapping to understand which record owns the work. `openspec/changes/document-kumiko-direction/proposal.md:15`; `openspec/changes/document-kumiko-direction/design.md:649,653-654`.

## Verdict

Update `final.html` to show the decided folder rows, independent sidebar collapse, labeled launcher, and close confirmations. No change to the settled launch rule, Git indicator schedule, or M3 folder Start is needed.

VERDICT: REVISE  
CHANGES_APPLIED: n/a