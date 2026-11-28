# Review

## Metadata

- Round: 32
- Prior round: Round 31, REVISE
- Reviewed: `replan-ux-direction` on `feat/replan-ux-direction`, revision `8fd1303`. Static review of the plan, mockup sources, and built pages. The 145 passing stub-DOM smoke checks were reported, not rerun.

## Findings

**Round 31 follow-up**

- **Resolved. The sample M2 plan matches the roadmap order.** Changes and Milestone use the same ordered fixture. The new milestone check verifies changes 6–14 appear in order on the milestone page. (`openspec/roadmap.md:37–45`; `design/ux-pass-2026-11/_src/kit.js:149–159,610–625`; `design/ux-pass-2026-11/_src/smoke.mjs:1120–1125,1151–1156`)
- **Still partly resolved. Folder-only Planning Tasks still claims a GitHub sync.** The Lattice Notes plan shows **No GitHub repository in scope**, but the toolbar still says **GitHub synced 1 min ago** and renders Refresh. The smoke check asserts the no-repository message, not the absence of the sync label or Refresh. Hide both when no GitHub repository is in scope; keep the local-task label. (`design/ux-pass-2026-11/_src/kit.js:548–559`; `design/ux-pass-2026-11/final.html:930–933`; `design/ux-pass-2026-11/_src/smoke.mjs:1126–1132`)
- **Resolved. Git projects with no worktrees show New worktree.** The row depends on Git and fold state, not the worktree count. The smoke check distinguishes `blackgrid-site` from `lattice-notes`. (`design/ux-pass-2026-11/_src/final.html:269–277`; `design/ux-pass-2026-11/_src/smoke.mjs:1164–1168`)
- **Resolved. The cycle-board check verifies the rendered issue ID.** It requires `kumiko#48` and rejects `kumiko#50` in Done. (`design/ux-pass-2026-11/_src/smoke.mjs:1111–1114`)
- **Resolved. The fragment diagram shows the folder fallback.** The parser accepts `#start` only for Git projects, and the smoke check compares the folder-only shortcut with a bare launch. (`openspec/changes/replan-ux-direction/design.md:198–207`; `design/ux-pass-2026-11/_src/kit.js:713–718`; `design/ux-pass-2026-11/_src/smoke.mjs:1106–1110`)
- **Resolved for listing and counts. Planning Tasks uses plan ownership.** D63 and the parked scenario distinguish repository membership for GitHub records from plan ownership for local tasks. The mockup applies ownership to the default list, plan count, and quick link. The smoke check confirms that a second plan listing the same project does not see the first plan’s task until widened. The Start/Resume identity gap is separate, below. (`openspec/changes/document-kumiko-direction/design.md:725`; `openspec/changes/document-kumiko-direction/specs/workbench-layout/spec.md:110–127`; `design/ux-pass-2026-11/_src/final.html:128,243–257,315–317,375`; `design/ux-pass-2026-11/_src/smoke.mjs:1157–1163`)
- **Partly resolved. The reported cycle-board and personal-chat cases are covered.** `K.paint()` now restores both axes for its selected containers. The smoke checks cover the cycle board, Changes list, and personal-agent chat. The restoration still omits some containers and matches the rest by position, not identity. (`design/ux-pass-2026-11/_src/kit.js:642,653–665`; `design/ux-pass-2026-11/_src/smoke.mjs:1133–1150`)
- **Resolved. The Tasks quick-link tooltip names M3’s local tasks.** (`design/ux-pass-2026-11/_src/final.html:257`)

### Critical (blocking)

None.

### Moderate

- **The parked migration scenario still folds a nested repository into its parent.** Its precondition requires only a saved repository root and a saved folder inside it. A saved submodule satisfies that precondition, but the scenario requires a folder row that shares the parent’s Git state. D56 now requires the repository check to resolve to the containing checkout, and explicitly keeps nested repositories separate. Put that condition and a separate nested-repository scenario in the parked spec, and carry both into roadmap change 8 and its migration checks. (`openspec/changes/document-kumiko-direction/specs/workbench-layout/spec.md:450–460`; `openspec/changes/document-kumiko-direction/design.md:651`; `openspec/roadmap.md:21,39`)
- **Local Start/Resume keys omit the owning plan.** The list distinguishes plans, but Start emits `project:local:number` and `startIn()` updates the first matching record. [INFERENCE] If two plans listing `lattice-notes` each have an `L1`, starting the second task from widened Tasks makes the first task offer Resume for the second task’s chat. The current two-plan smoke fixture adds a second plan but no second task. Key the action by unique local-task identity and check both rows after starting one. (`design/ux-pass-2026-11/_src/final.html:128,199–213`; `design/ux-pass-2026-11/_src/smoke.mjs:1157–1163`)
- **Scroll restoration still loses offsets or gives them to a different pane.** The Roadmap timeline scrolls inside an `overflow:auto` card that `SCROLLERS` omits. The tracked containers are restored by DOM order, and the view key omits the active checkout tab. [INFERENCE] At a narrow width, a wake finishing behind Roadmap resets the timeline’s horizontal offset. Switching `kumiko-stream` from its two-pane chat to `design.md` can also give the right panel the old terminal’s offset instead of keeping its own. Restore by container identity and cover both paths. (`design/ux-pass-2026-11/_src/kit.js:179–184,452–458,630–635,642,653–667`)

### Suggestions

- Make the Blackgrid Tasks footer reflect the effective scope. It still says tasks come from the plan’s two repos after widening to all projects, and it does not distinguish GitHub repository membership from local-task ownership. (`design/ux-pass-2026-11/_src/final.html:124,375`; `design/ux-pass-2026-11/_src/kit.js:539–548`)

## Verdict

FULL and `skip_specs: true` remain appropriate. Revise the migration contract and the remaining Tasks and scroll behavior. Keep the owner’s change 11 and M3 decisions unchanged.

VERDICT: REVISE  
CHANGES_APPLIED: n/a