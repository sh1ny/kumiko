# Review

## Metadata

- Round: 97
- Prior round: Round 96, REVISE
- Reviewed: `replan-ux-direction` on `feat/replan-ux-direction`, revision `73acb88`. Static review under D12; smoke checks were not rerun.

## Findings

**Round 96 follow-up**

- **Open folder and folder rows: partly resolved; the missing demonstration is now out of scope under D12.** The help no longer says every folder becomes a project. The absent selectable folder row is recorded as an omission. The replacement help still misstates how Kumiko classifies folders; see Moderate. `design/ux-pass-2026-11/final.html:1258-1274`; `openspec/changes/replan-ux-direction/design.md:126,282-283`.
- **Independent left-sidebar collapse: now out of scope under D12.** The mockup does not demonstrate it. The builder note records the omission, and roadmap change 8 still requires independent collapse and reopening. `openspec/changes/replan-ux-direction/design.md:126,282-284`; `openspec/roadmap.md:39`.
- **Tab-strip `+`: resolved for the reported Projects path.** It opens a labeled menu with **New terminal** and **New agent chat** in a Git checkout. The empty-state **New terminal** stays direct. `design/ux-pass-2026-11/final.html:825-830,1411-1422`.
- **Closing tabs with running work: resolved for both reported examples.** The running Git-panel chat and the Blackgrid split running `bun run dev` now ask before closing; Cancel leaves the tab open. Other D7 close paths still disagree with the plan; see Moderate. `design/ux-pass-2026-11/final.html:561-572,790-792,1423-1429`.
- **D12 strategy scope and the parked proposal’s terminology: resolved.** D12 names `openspec/strategy.md` as part of the reviewed plan text, and the proposal marks the cross-repository planning bullet as superseded by D56 and D64. `openspec/changes/replan-ux-direction/design.md:123-126`; `openspec/changes/document-kumiko-direction/proposal.md:15`.
- **Launch and sleep bookkeeping: still deferred to change 9.** The user-visible rule remains: an unanswered launch keeps the surface awake, shows its pane as *Unknown*, and offers no second launch; after host loss, **Start shell** requires confirmation that the pane’s own shell stopped. `openspec/changes/document-kumiko-direction/design.md:674-676`; `openspec/roadmap.md:40`.
- **Earlier carryovers: still closed.** Directions A, B and C are frozen. The comparison still records the agreed Tasks scopes and that a plan can list several projects. `openspec/changes/replan-ux-direction/review.md:13-16`; `openspec/changes/replan-ux-direction/design.md:123-126`; `design/ux-pass-2026-11/index.html:447,494`.

### Critical (blocking)

None.

### Moderate

- **Open folder describes path containment and prior discovery as the classification rules.** The help says a folder inside a known checkout becomes a folder row and “any other folder becomes a project.” D56 instead uses the repository check: a subfolder of an unopened checkout brings that checkout in and becomes a row under it, while a nested repository stays a separate project even inside a known checkout. Correct the help; no folder-row demonstration is required. `design/ux-pass-2026-11/final.html:1260`; `openspec/changes/document-kumiko-direction/design.md:649-651`.
- **Closing a chat paused for approval bypasses D7’s warning.** [INFERENCE] Closing **Review PR #51 fix** removes the tab and cancels its pending request immediately. Its turn is paused for approval, not idle, but the close check only recognizes Starting, Running and Streaming. Require confirmation while the turn is waiting; Cancel should preserve both the tab and its request. `design/ux-pass-2026-11/final.html:447-449,565-568,681-687,1043-1048,1425-1428`; `openspec/changes/document-kumiko-direction/design.md:99,842-846`.
- **A mixed tab’s warning can omit terminal process loss.** [INFERENCE] Closing **Batch streamed text** while the agent is streaming warns only about the agent, then removes the whole tab, including its live PowerShell pane. D7 and the terminal spec require warning about all affected terminal sessions before confirmation. Name both consequences in the same warning. `design/ux-pass-2026-11/final.html:555-559,772-779,1043-1048,1425-1428`; `openspec/changes/document-kumiko-direction/design.md:99-101`; `openspec/changes/document-kumiko-direction/specs/terminal-sessions/spec.md:53-66`.
- **The parked plan still requires the launcher that its layout spec replaces.** The proposal and D28/D30 call for a `+` in each tab group. The layout spec explicitly replaces the per-group launcher with a single central tab strip whose `+` opens a new tab. Mark the older launcher wording as superseded so change 8 does not inherit two layout contracts. `openspec/changes/document-kumiko-direction/proposal.md:28`; `openspec/changes/document-kumiko-direction/design.md:339,363`; `openspec/changes/document-kumiko-direction/specs/workbench-layout/spec.md:409-410,440-444`.

### Suggestions

- **Describe M5 as the remaining integration work.** Its entry says “GitHub/GHES and Jira connections,” but change 11 already supplies a GitHub connection for branch PRs, change 14 reuses it, and M3 adds mention intake. D62 already makes this distinction. `openspec/roadmap.md:42,45,49,55`; `openspec/changes/document-kumiko-direction/design.md:715-717`.

## Verdict

Correct the Open folder help, cover both close-confirmation cases, and reconcile the launcher wording. The D12 omissions and change 9 bookkeeping do not affect the verdict.

VERDICT: REVISE  
CHANGES_APPLIED: n/a