# Review

## Metadata

- Round: 30
- Prior round: Round 29, REVISE
- Reviewed: `replan-ux-direction` on `feat/replan-ux-direction`, revision `c40757a`. Static review. The 138 passing smoke checks are reported evidence; no checks were rerun.

## Findings

**Round 29 follow-up**

- **Resolved. M3 local tasks appear in every mode.** Projects, Agents and Planning pass local rows to the shared Tasks view, which applies the same effective project scope to both sources. The smoke checks cover Agents, Scratch, the folder project, and widening and narrowing a plan. (`design/ux-pass-2026-11/_src/final.html:242–247,365–375`; `design/ux-pass-2026-11/_src/kit.js:539–548`; `design/ux-pass-2026-11/_src/smoke.mjs:1083–1100`)
- **Resolved. A folder-only `#start` link opens empty Scratch.** The parser rejects the folder target before computing `any`. Final then takes the bare-launch path. The smoke check compares both launches and still checks that a Git target opens the dialog. (`design/ux-pass-2026-11/_src/kit.js:716–718`; `design/ux-pass-2026-11/_src/final.html:411–420`; `design/ux-pass-2026-11/_src/smoke.mjs:1105–1109`)
- **Resolved. Both Tasks counts include local tasks.** The quick link includes open local tasks in its effective scope. Each plan row includes local tasks belonging to its listed projects. (`design/ux-pass-2026-11/_src/final.html:248–257,310–318`)
- **Still resolved. Scratch's Files header stacks above the list.** The panel uses the shared vertical `.rp` wrapper. Smoke checks cover the wrapper and hide/reopen. (`design/ux-pass-2026-11/_src/final.html:381–388`; `design/ux-pass-2026-11/_src/kit.css:170–175`; `design/ux-pass-2026-11/_src/smoke.mjs:1076–1082,1101–1104`)
- **Still resolved. Change 12 depends on change 9.** The roadmap names the dependency, and D58 assigns editor recovery saves and the keep-awake case to change 12. (`openspec/roadmap.md:40,43`; `openspec/changes/document-kumiko-direction/design.md:672–673`)

Round 39 also puts issue #48, not PR #50, in Kumiko's Done column. Direction A's overview now shows the OMP request its bell counts, with Allow and Open chat. (`design/ux-pass-2026-11/_src/kit.js:113,127,600–615`; `design/ux-pass-2026-11/_src/a.html:120,135–141`)

### Critical (blocking)

None.

### Moderate

- **The final mockup's M2 plan still shows the superseded sequence.** [INFERENCE] The index says the Kumiko plan uses names from the real roadmap, but the Changes and Milestone views render `stream-batching` and `workspace-git-and-session-history`, with no theme, surfaces, sleep, mode-switch or Tasks entries. Update the final plan fixture to show changes 6–14 in roadmap order, or label it as a historical sample rather than the current plan. Sample progress need not match the roadmap. (`design/ux-pass-2026-11/_src/index.html:228`; `design/ux-pass-2026-11/_src/kit.js:141–159,611–625`; `openspec/roadmap.md:37–45`)
- **The M3 Tasks toolbar still describes a GitHub-only view.** [INFERENCE] Lattice Notes' Planning Tasks shows a local task, but the selected tab says **Issues**, the toolbar says **GitHub · synced 1 min ago**, and the query reads `is:issue is:open repo:lattice-notes` even though Lattice Notes has no repository. Label the mixed task list and make clear that the GitHub sync and query apply only to GitHub records. Keep the M2 presentation GitHub-only. (`design/ux-pass-2026-11/_src/final.html:126–131,375`; `design/ux-pass-2026-11/_src/kit.js:541–559`; `openspec/changes/document-kumiko-direction/design.md:725`)

### Suggestions

- Show the **New worktree** row for Git projects with no worktrees. [INFERENCE] `blackgrid-site` can use its project menu, but the row D57 describes is absent until the project has a child. Keep it absent for folders without Git. (`design/ux-pass-2026-11/_src/final.html:120–122,269–287`; `openspec/changes/document-kumiko-direction/design.md:663`)
- Make the cycle-board smoke check assert that the rendered Done column contains `kumiko#48` and excludes `kumiko#50`. The two fixtures share a title, and the current fixture check does not prove which ID the board rendered. (`design/ux-pass-2026-11/_src/kit.js:113,127`; `design/ux-pass-2026-11/_src/smoke.mjs:1110–1113`)
- Update the fragment diagram to show that `K.parse` accepts Start targets only for Git projects. It still says any known project ID goes to `K.startTask`. (`openspec/changes/replan-ux-direction/design.md:198–205`; `design/ux-pass-2026-11/_src/kit.js:708–718`)

## Verdict

FULL and `skip_specs: true` remain appropriate. Round 29's findings are resolved. Revise the final mockup's M2 plan and M3 Tasks labels. Keep the owner's change 11 and M3 decisions unchanged.

VERDICT: REVISE  
CHANGES_APPLIED: n/a