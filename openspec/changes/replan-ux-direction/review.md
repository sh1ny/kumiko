# Review

## Metadata

- Round: 31
- Prior round: Round 30, REVISE
- Reviewed: `replan-ux-direction` on `feat/replan-ux-direction`, revision `d38a77a`. Static review. The 142 passing stub-DOM smoke checks are reported evidence; I did not rerun them.

## Findings

**Round 30 follow-up**

- **Resolved. The sample M2 plan matches the roadmap order.** The shared fixture lists changes 6–14 under their current names. Changes and Milestone both read that list in order. (`openspec/roadmap.md:37–45`; `design/ux-pass-2026-11/_src/kit.js:149–159,610–625`; `design/ux-pass-2026-11/_src/smoke.mjs:1120–1125`)
- **Partly resolved. M3 Tasks identifies both sources, but the folder-only toolbar still claims a GitHub sync.** The tab says **Issues and local tasks**, the toolbar identifies plans as the local source, and Lattice Notes shows **No GitHub repository in scope** instead of `repo:lattice-notes`. The same toolbar still says **GitHub synced 1 min ago** and shows Refresh. Suppress those GitHub controls when no repository is in scope. Directions A, B and C still render GitHub-only Tasks. (`design/ux-pass-2026-11/_src/kit.js:447,539–559`; `design/ux-pass-2026-11/_src/a.html:125`; `design/ux-pass-2026-11/_src/b.html:116–120`; `design/ux-pass-2026-11/_src/c.html:114`)
- **Resolved. Git projects with no worktrees show New worktree.** The row no longer depends on the worktree count. The check distinguishes `blackgrid-site` from the folder-only `lattice-notes`. (`design/ux-pass-2026-11/_src/final.html:269–277`; `design/ux-pass-2026-11/_src/smoke.mjs:1141–1145`)
- **Resolved. The cycle-board check verifies the rendered issue ID.** It checks the Done column for `kumiko#48` and rejects `kumiko#50`, rather than matching their shared title. (`design/ux-pass-2026-11/_src/smoke.mjs:1111–1114`)
- **Resolved. The fragment diagram shows the folder fallback.** It routes Git targets to Start and drops folder or unknown targets, with bare Scratch when nothing is accepted. The smoke check compares a folder-only Start link with a bare launch. (`openspec/changes/replan-ux-direction/design.md:198–207`; `design/ux-pass-2026-11/_src/kit.js:708–718`; `design/ux-pass-2026-11/_src/smoke.mjs:1105–1109`)

### Critical (blocking)

None.

### Moderate

- **Planning Tasks uses repository membership where it needs plan ownership.** [INFERENCE] D64 gives each plan its own tasks, and the parked planning spec says plans that share a repository keep separate planning contexts. The mockup gives local tasks only a project ID and filters both sources by the selected plan's project list. Two plans sharing a project would therefore show the same local task in both default views. Specify separate scopes: use the plan's project list for GitHub records and plan ownership for local records. Keep widening and folder Start unchanged. (`openspec/changes/document-kumiko-direction/design.md:653–654,725,729–732`; `openspec/changes/document-kumiko-direction/specs/work-planning/spec.md:9–18`; `design/ux-pass-2026-11/_src/final.html:128,315,375`)
- **A background repaint still loses scroll position in the same view.** [INFERENCE] `K.paint()` restores only `scrollTop` on a fixed selector list. A horizontally scrolled cycle board loses its column position, and a scrolled personal-agent chat loses its place because `.chat-scroll` is absent. The new smoke check covers only the plan's vertical offset. Preserve both axes for the same scroll container and cover the board and a non-streaming chat. (`design/ux-pass-2026-11/_src/kit.js:595,642–664`; `design/ux-pass-2026-11/_src/kit.css:125,204,220`; `design/ux-pass-2026-11/_src/smoke.mjs:1133–1140`)

### Suggestions

- Update the final mockup's Tasks quick-link tooltip. It still says “GitHub issues and pull requests until local tasks exist,” even when its count already includes local tasks. (`design/ux-pass-2026-11/_src/final.html:248–257`)

## Verdict

FULL and `skip_specs: true` remain appropriate. Revise the local-task scope, the folder-only GitHub toolbar, and scroll restoration. Keep the owner's change 11 and M3 decisions unchanged.

VERDICT: REVISE  
CHANGES_APPLIED: n/a