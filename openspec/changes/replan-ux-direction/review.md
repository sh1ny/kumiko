# Review

## Metadata

- Round: 79
- Prior round: Round 78, REVISE
- Reviewed: `replan-ux-direction` on `feat/replan-ux-direction`, revision `a658119`. Static review. The reported 219 smoke checks and browser checks were not rerun.

## Findings

**Round 78 follow-up**

- **Resolved.** The general frame and D57 now give the centre and right panel to the selected row. The new folder-row scenario keeps Files and Sessions on that row and uses the containing checkout for Changes. D57 also assigns branch PRs to the containing checkout. `openspec/changes/document-kumiko-direction/specs/workbench-layout/spec.md:9–18,487–496`; `openspec/changes/document-kumiko-direction/design.md:661–662`.
- **Resolved.** D56 and roadmap change 8 split mixed tabs by destination surface, not by Git checkout. The migration scenario and D56's test cover a single tab containing both root-bound and saved-subfolder-bound panes. `openspec/changes/document-kumiko-direction/design.md:650–651`; `openspec/roadmap.md:21,39`; `openspec/changes/document-kumiko-direction/specs/workbench-layout/spec.md:409–410,474–476`.
- **Resolved.** Direction B's conversation buttons include the agent and conversation title in their accessible names. `design/ux-pass-2026-11/_src/b.html:110`.
- **Deferred to change 9 by owner decision.** D58 and the roadmap agree that a sent launch with no explicit host outcome remains unknown, keeps its surface awake and offers no second launch. Change 9 owns how the host retains and reports that outcome. `openspec/changes/document-kumiko-direction/design.md:671,675`; `openspec/roadmap.md:22,40`.

The pre-ship drawer fix also keys Direction B's drawer scroll offset independently of the conversation behind it. The smoke check covers switching the background conversation and opening the same conversation in both places. `design/ux-pass-2026-11/_src/kit.js:595,642`; `design/ux-pass-2026-11/_src/smoke.mjs:1272–1279`.

### Critical (blocking)

None.

### Moderate

- **The launcher does not specify the working directory for a folder row.** The launcher inherits the selected workspace, but D56 tells readers to interpret *workspace* as *checkout*, with an exception only for file search. The execution requirement also defaults to the checkout. A new terminal or coding chat could appear on the folder row while starting in the repository root. In change 8's contract, distinguish the row's saved path and host for execution from the containing checkout for Git. `openspec/changes/document-kumiko-direction/design.md:654,661–662`; `openspec/changes/document-kumiko-direction/specs/workbench-layout/spec.md:436–441`; `openspec/changes/document-kumiko-direction/specs/execution-workspaces/spec.md:9–14`; `openspec/specs/agent-sessions/spec.md:9–17`.
- **Two sets of layout scenarios still use checkout identity where row identity matters.** The narrow-window scenario opens the icon's panel for the selected checkout, which can give a folder row the root's Files or Sessions. The split scenarios allow panes of the same checkout and test refusal only across checkouts, although the requirement forbids mixing surfaces. Make the narrow panel follow the selected row and cover refusal between a root and its folder row. `openspec/changes/document-kumiko-direction/specs/workbench-layout/spec.md:28–30,409–427,487–496`.
- **Direction B's keyboard users cannot return to Needs you from a conversation.** The sidebar entry is a click-only `div`. Once Agents mode has been visited, the rail button preserves the selected agent instead of reopening the inbox. Make the sidebar entry a button, as the conversation rows already are. `design/ux-pass-2026-11/_src/b.html:84–86,107–110`.

### Suggestions

- State whether **Open folder** applies the same folder-row classification to a newly picked subfolder after migration. D56 describes migration, while the built picker accepts arbitrary directories and binds new tabs to the selected directory. `openspec/changes/document-kumiko-direction/design.md:649–651`; `openspec/specs/execution-workspaces/spec.md:8–17`.

## Verdict

The round 78 fixes are in place, and the launch rule is consistent. Define the folder row's launch target, align the remaining layout scenarios with row ownership, and make Direction B's Needs you entry keyboard-accessible.

VERDICT: REVISE  
CHANGES_APPLIED: n/a