# Review

## Metadata

- Round: 100
- Prior round: Round 99, REVISE
- Reviewed: `replan-ux-direction` on `feat/replan-ux-direction`, revision `4f7a96e`. Static review under D12; no smoke checks run.

## Findings

**Round 99 follow-up**

- **Unknown terminal activity: resolved.** The parked requirement names every busy or unknown-activity terminal in one warning. The mixed-tab scenario warns about the busy and unknown terminals and ends all three live shells on confirmation. `openspec/changes/document-kumiko-direction/specs/terminal-sessions/spec.md:53-70`; `openspec/changes/document-kumiko-direction/design.md:101`.
- **Launch before wake completes: resolved.** Start, New agent chat, and New terminal now queue until wake finishes. The flow text no longer grants Start an immediate-wake exception. The new finding below concerns where the user lands after wake, not when the launch runs. `design/ux-pass-2026-11/final.html:1160-1178,1204-1222,1436`; `openspec/changes/replan-ux-direction/design.md:257`.
- **Proposal Impact list: resolved.** It names both parked specs and the `AGENTS.md` rule. `openspec/changes/replan-ux-direction/proposal.md:36`; `AGENTS.md:101-102`.
- **Multi-project task creation: remains resolved.** Only a top-level task in a multi-project plan needs a project choice. A subtask inherits its parent's project. `openspec/changes/document-kumiko-direction/design.md:725`; `openspec/changes/document-kumiko-direction/specs/work-planning/spec.md:35-48`.
- **Launch bookkeeping: remains deferred to change 9.** D58 retains the visible rule for an unanswered launch: its pane shows *Unknown*, the surface stays awake, and no second launch is offered. The roadmap assigns outcome tracking to change 9 and makes change 14 depend on its gate. `openspec/changes/document-kumiko-direction/design.md:675`; `openspec/roadmap.md:40,45`.
- **Mockup tab close and chat history: out of scope under D12.** The plan text remains in scope. D7 and the built close rule govern change 8. `openspec/changes/replan-ux-direction/design.md:123-126,287-292`; `openspec/changes/document-kumiko-direction/design.md:96-102`; `openspec/specs/workbench-layout/spec.md:273-290`.

### Critical (blocking)

None.

### Moderate

- **A queued chat takes the user out of the view they chose during wake.** Start Mythspine PR #120 in **Main checkout**, then reopen Tasks or switch to Planning before wake finishes. The base wake handler leaves that view open, but the queued `launchIn` immediately switches back to Mythspine in Projects. A queued **New agent chat** does the same. The replan's wake sequence explicitly says completion changes the view only if the wake bar is still showing, and its flow notes say wake continues behind Tasks, another checkout, or another mode. Open the chat in the restored checkout without replacing the user's later view. `openspec/changes/replan-ux-direction/design.md:195-207,256-257`; `design/ux-pass-2026-11/final.html:1063,1162-1168,1178,1213-1222,1436`.

### Suggestions

- Update the wake state table. It still says `startTask` and `startIn` clear `CHECKOUTS[co].asleep`; in the final mockup they queue the launch, and `finishWake` clears the flag. `openspec/changes/replan-ux-direction/design.md:229-230`; `design/ux-pass-2026-11/final.html:1063,1162-1168,1204-1214`.

## Verdict

Keep the user's selected view open when a queued chat launches after a background wake.

VERDICT: REVISE  
CHANGES_APPLIED: n/a