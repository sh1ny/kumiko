# Review

## Metadata

- Round: 101
- Prior round: Round 100, REVISE
- Reviewed: `replan-ux-direction` on `feat/replan-ux-direction`, revision `8f73af9`. Static review under D12; no smoke checks run.

## Findings

**Round 100 follow-up**

- **Queued chat changes the user's view: resolved.** `finishWake` checks whether the target checkout's wake bar is still showing before it releases the held launches. Both Start and New agent chat add their chat to the target checkout without switching back from Tasks, another checkout, or another mode. `design/ux-pass-2026-11/final.html:1063,1162-1171,1214-1223,1438`; `openspec/changes/replan-ux-direction/design.md:195-207,256-257`.
- **Wake state table: resolved.** The table now says `finishWake` clears the sleep flag and runs the held launches. Start and the new chat and terminal actions queue instead of clearing the flag. `openspec/changes/replan-ux-direction/design.md:229`; `design/ux-pass-2026-11/final.html:1063,1162-1171,1214,1438`.
- **Carried items remain resolved.** The parked terminal rule names busy and unknown-activity terminals in one warning. The proposal lists both amended specs and the `AGENTS.md` rule. D63 and the work-planning spec require a project choice only for top-level tasks in multi-project plans. `openspec/changes/document-kumiko-direction/specs/terminal-sessions/spec.md:53-70`; `openspec/changes/replan-ux-direction/proposal.md:36`; `AGENTS.md:101-102`; `openspec/changes/document-kumiko-direction/design.md:725`; `openspec/changes/document-kumiko-direction/specs/work-planning/spec.md:35-48`.
- **Launch bookkeeping remains deferred to change 9.** D58 retains the visible rule: an unsettled launch shows *Unknown*, keeps the surface awake, and offers no second launch. Change 9 designs outcome tracking; change 14 uses its gate. `openspec/changes/document-kumiko-direction/design.md:675`; `openspec/roadmap.md:40,45`.
- **Mockup tab close and chat history remain out of scope under D12.** The exclusion does not extend to the plan text. `openspec/changes/replan-ux-direction/design.md:123-126,288-293`; `openspec/specs/workbench-layout/spec.md:273-290`.

### Critical (blocking)

None.

### Moderate

None.

### Suggestions

- In D33, qualify the project chooser with “top-level” and cite D63 directly. D33 already says a subtask inherits its parent's project, but its preceding chooser clause reads as applying to every task. D63 and the work-planning spec say explicitly that a subtask is not asked. `openspec/changes/document-kumiko-direction/design.md:395,725`; `openspec/changes/document-kumiko-direction/specs/work-planning/spec.md:35-48`.

## Verdict

The round 100 wake-navigation finding and state-table suggestion are resolved. No in-scope Critical or Moderate findings remain.

VERDICT: APPROVE  
CHANGES_APPLIED: n/a