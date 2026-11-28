# Review

## Metadata

- Round: 93
- Prior round: Round 92, REVISE
- Reviewed: `replan-ux-direction` on `feat/replan-ux-direction`, revision `2f1392c`. Static review. The reported 240 smoke checks and browser checks were not rerun.

## Findings

**Round 92 follow-up**

- **Resolved. Direction B keeps focus after a personal-agent answer.** Personal-agent answers now focus the same Needs you heading as Allow once and Deny. The heading remains focusable when the inbox is empty. `design/ux-pass-2026-11/_src/b.html:150-152`.
- **Resolved. The parked proposal distinguishes Scratch from personal-agent chats.** Both the first-launch and frame summaries put projectless terminals and notes in Scratch and projectless agent chats in Agents mode. `openspec/changes/document-kumiko-direction/proposal.md:11,27`.
- **Resolved. The smoke checks exercise the reported flows.** They activate Allow once, Deny and a personal-agent answer, check focus after the inbox clears, select another plan with the crew drawer open, and compare the widened Tasks badges with the records rendered across Issues and Pull requests. `design/ux-pass-2026-11/_src/smoke.mjs:1593-1613`.
- **Deferred to change 9 by owner decision.** D58 and the roadmap agree that an unanswered launch keeps the surface awake, leaves its pane Unknown and offers no second launch. After host loss, a shell offers Start shell only after confirmation that its own unit stopped. Change 9 owns how the host keeps and reports those outcomes. `openspec/changes/document-kumiko-direction/design.md:671,675-676`; `openspec/roadmap.md:22,40`.

### Critical (blocking)

None.

### Moderate

- **Direction C's Tasks quick link switches away from the selected plan.** [INFERENCE] Open the Blackgrid plan with Kumiko as the last selected checkout, then activate Tasks at the top of the left pane. The link takes its target from the hidden Projects selection and opens Kumiko's tasks. In Planning, use the selected plan, as the comparison page describes. `design/ux-pass-2026-11/_src/c.html:79-82,115`; `design/ux-pass-2026-11/_src/index.html:184`.
- **Direction A loses keyboard focus after Open plan.** [INFERENCE] Activating Open plan from the project menu returns focus to the menu opener, then switches to Planning and removes that opener. Focus the selected plan row after the switch, as Final does. `design/ux-pass-2026-11/_src/a.html:97-105,121`; `design/ux-pass-2026-11/_src/final.html:287`.
- **Direction A's Panel button can cover New tab.** [INFERENCE] Hide the right panel, fill the tab strip and scroll to its right edge. The floating Panel button sits over the end of the strip, where New tab is rendered. Give Panel its own space outside the scrolling strip. `design/ux-pass-2026-11/_src/a.html:51,136`; `design/ux-pass-2026-11/_src/kit.css:98,109`; `design/ux-pass-2026-11/_src/kit.js:445`.

### Suggestions

- **Put the settled plan rule in the comparison table.** The recommendation still says “See the first open question,” although the page marks those questions historical. State D64's rule there: one plan per project by default, and a plan may list several projects. `design/ux-pass-2026-11/_src/index.html:232,245-246`; `openspec/changes/document-kumiko-direction/design.md:729-732`.

## Verdict

Fix the Tasks destination in Direction C and the keyboard focus and tab-strip issues in Direction A. The owner’s decisions on change 9, change 11’s Git indicators and M3 folder Start stand.

VERDICT: REVISE  
CHANGES_APPLIED: n/a