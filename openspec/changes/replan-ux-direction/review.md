# Review

## Metadata

- Round: 33
- Prior round: Round 32, REVISE
- Reviewed: `replan-ux-direction` on `feat/replan-ux-direction`, revision `41a4790`. Static review of the plan, mockup sources, and built pages. The 147 passing smoke checks were reported, not rerun.

## Findings

**Round 32 follow-up**

- **Resolved. The sample M2 plan follows roadmap order.** Changes and Milestone use the same ordered fixture. The smoke checks verify both views. (`openspec/roadmap.md:37–45`; `design/ux-pass-2026-11/_src/kit.js:149–159,610–625`; `design/ux-pass-2026-11/_src/smoke.mjs:1120–1125,1151–1156`)
- **Resolved for the folder-only plan.** Lattice Notes shows **Local tasks from plans** and **No GitHub repository in scope**, without a GitHub sync label or Refresh. The smoke check asserts both absences. The first-launch case is separate, below. (`design/ux-pass-2026-11/final.html:930–933`; `design/ux-pass-2026-11/_src/smoke.mjs:1126–1132`)
- **Resolved. A Git project with no worktrees shows New worktree.** The row depends on Git and fold state, not the number of worktrees. The check distinguishes `blackgrid-site` from `lattice-notes`. (`design/ux-pass-2026-11/_src/final.html:269–277`; `design/ux-pass-2026-11/_src/smoke.mjs:1164–1168`)
- **Resolved. The cycle-board check verifies the rendered issue ID.** It requires `kumiko#48` and rejects `kumiko#50` in Done. (`design/ux-pass-2026-11/_src/smoke.mjs:1111–1114`)
- **Resolved. The fragment diagram shows the folder fallback.** The parser accepts `#start` only for Git projects, and the check compares the rejected folder shortcut with a bare launch. (`openspec/changes/replan-ux-direction/design.md:198–207`; `design/ux-pass-2026-11/_src/kit.js:713–718`; `design/ux-pass-2026-11/_src/smoke.mjs:1106–1110`)
- **Resolved. Default Planning Tasks uses plan ownership for local tasks.** A second plan listing the same project shows neither the first plan's local task nor its count until widened. GitHub records remain scoped by project membership. (`openspec/changes/document-kumiko-direction/design.md:725`; `openspec/changes/document-kumiko-direction/specs/workbench-layout/spec.md:119–127`; `design/ux-pass-2026-11/_src/final.html:128,243–257,315–317,375`; `design/ux-pass-2026-11/_src/smoke.mjs:1157–1163`)
- **Resolved for the reported cycle-board, Changes, and personal-agent chat paths.** The existing checks still cover offsets on both axes across background repaints. (`design/ux-pass-2026-11/_src/kit.js:642,653–665`; `design/ux-pass-2026-11/_src/smoke.mjs:1133–1150`)
- **Resolved. The Tasks quick-link tooltip names M3's local tasks.** (`design/ux-pass-2026-11/_src/final.html:257`)
- **Resolved. Migration keeps nested repositories separate.** The parked spec requires a repository check that resolves to the containing root before creating a folder row. Its separate nested-repository scenario preserves panes, targets, and Git state. The M2 exit criterion names the outcome, and change 8 requires migration tests for both cases. (`openspec/changes/document-kumiko-direction/design.md:651`; `openspec/changes/document-kumiko-direction/specs/workbench-layout/spec.md:457–465`; `openspec/roadmap.md:21,39`)
- **Resolved. Local Start and Resume distinguish two plans' `L1` tasks.** Start emits `local:<plan>:<number>` and `startIn()` matches that key. The two-task check starts the second plan's `L1` and confirms that only it offers Resume. (`design/ux-pass-2026-11/_src/final.html:128,199–213`; `design/ux-pass-2026-11/_src/smoke.mjs:1169–1176`)
- **Resolved for the two reported scroll paths.** The timeline has a tracked container. Checkout tab changes no longer transfer centre-pane offsets to the right panel, and the left and right pane keys stay independent of the active tab. The new check covers the timeline and right panel, but does not assert the left pane's offset. (`design/ux-pass-2026-11/_src/kit.js:630–635,642,653–667`; `design/ux-pass-2026-11/_src/smoke.mjs:1177–1187`)
- **Resolved for the Blackgrid sample.** The default footer distinguishes GitHub records from plan-owned local tasks. Widening removes the two-repo claim. (`design/ux-pass-2026-11/_src/final.html:118–124,375`; `design/ux-pass-2026-11/_src/kit.js:539–540,561`)

### Critical (blocking)

None.

### Moderate

- **First-launch Tasks still claims a GitHub sync.** [INFERENCE] Open Tasks from empty Scratch before showing the sample projects. `first` suppresses the rows, but the `null` scope also leaves `gh` null, so the toolbar renders **GitHub · synced 1 min ago**, Refresh, and a GitHub query with no visible repository. Distinguish unrestricted scope from an empty set of available repositories. Extend the first-launch Tasks check to cover the toolbar. (`design/ux-pass-2026-11/_src/final.html:243–247,365–367,416`; `design/ux-pass-2026-11/_src/kit.js:539–559`; `design/ux-pass-2026-11/_src/smoke.mjs:426–431,533–538`)
- **Two other scroll containers still lose or inherit offsets.** [INFERENCE] A background repaint resets an overflowing tab strip because `.tabstrip` is absent from `SCROLLERS`. Switching directly between agent drawers can also give the second chat the first chat's offset: the drawer renders the same `.chat-scroll` class at the same occurrence and the key omits `S.peek`. Track the strip by checkout and distinguish drawer scroll by agent. (`design/ux-pass-2026-11/_src/kit.css:98,125`; `design/ux-pass-2026-11/_src/final.html:255,339–344`; `design/ux-pass-2026-11/_src/kit.js:589–595,642,653–664`)
- **A local task title containing an apostrophe breaks Start.** [INFERENCE] A title such as `Review Mori's notes` ends the single-quoted JavaScript argument in the rendered button. `esc()` handles HTML characters but does not escape that JavaScript string, so `K.startTask()` never runs. Pass the task key and look up the title from the record. Cover a title with an apostrophe in the Start check. (`design/ux-pass-2026-11/_src/kit.js:47`; `design/ux-pass-2026-11/_src/final.html:128,180–188`; `design/ux-pass-2026-11/_src/smoke.mjs:1169–1176`)

### Suggestions

- Use scope wording that works for any plan. The footer tests for more than one project but says **two repos**; a plan can list more than two projects or include a folder without Git. In the parked multi-project scenario, say **GitHub records** rather than **items**, so the repository filter does not read as a filter on plan-owned local tasks. (`design/ux-pass-2026-11/_src/final.html:375`; `openspec/changes/document-kumiko-direction/design.md:725,733`; `openspec/changes/document-kumiko-direction/specs/workbench-layout/spec.md:119–125`)

## Verdict

FULL and `skip_specs: true` remain appropriate. Revise the first-launch Tasks toolbar, scroll restoration, and local Start handling. Keep the owner’s change 11 and M3 decisions unchanged.

VERDICT: REVISE  
CHANGES_APPLIED: n/a