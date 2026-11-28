# Review

## Metadata

- Round: 24
- Prior round: Round 23, REVISE
- Reviewed: `replan-ux-direction` on `feat/replan-ux-direction`, revision `b462e27`. Static review. No smoke checks or browser walks run.

## Findings

**Round 23 follow-up**

- **Resolved: first-launch session start.** A coding session in a checkout still requires a folder the user opened or selected, and the user starts the session. Chats outside a project and personal agents need no folder. (`openspec/changes/document-kumiko-direction/specs/collaboration-deployment/spec.md:20–25`; `openspec/changes/document-kumiko-direction/design.md:485–488`)
- **Resolved: branch checks without a PR.** The M2 fake-GitHub exit criterion now requires the same failing branch with no PR to show its checks in Changes, on its row and in the header line. Change 11 also states that branch checks do not depend on a PR. (`openspec/roadmap.md:24,42`)
- **Partially resolved: Direction A and B Tasks during wake.** A still opens Tasks and closes back to the wake. B now advances the clock, invokes the rendered **Open project** control and requires a rendered Tasks table afterward. The smoke check still substitutes a commit field for the right panel and can invoke a disabled control. See Moderate. (`design/ux-pass-2026-11/_src/a.html:125–132`; `design/ux-pass-2026-11/_src/b.html:116–120,154–164`; `design/ux-pass-2026-11/_src/smoke.mjs:940–949`)
- **Resolved: drawer close-button focus.** The named close button returns focus to the agent's mark, and the smoke check starts with focus on that button. (`design/ux-pass-2026-11/_src/final.html:339–345`; `design/ux-pass-2026-11/_src/smoke.mjs:950–956`)
- **Resolved: Markdown update before turn completion.** D60 and the M2 exit criterion require a paragraph to update when its link reference definition arrives during the turn. Final-render parity remains a separate assertion. (`openspec/changes/document-kumiko-direction/design.md:699–702`; `openspec/roadmap.md:19`)
- **Resolved: Git status in the wake sequence.** Change 9 owns wake. Change 11 owns the Git indicators and the wake's Git status step, and names change 9 as the prerequisite for that step. (`openspec/changes/document-kumiko-direction/design.md:663,679`; `openspec/roadmap.md:39–42`)
- **Resolved: Direction B and C navigation bypasses.** A Projects Tasks fragment targeting a sleeping checkout enters wake in B and C. The shared navigation also gates B's mode-only Projects action. The smoke check covers those paths and preserves A's Tasks overlay. (`design/ux-pass-2026-11/_src/kit.js:652,720–724`; `design/ux-pass-2026-11/_src/b.html:84,163`; `design/ux-pass-2026-11/_src/c.html:142`; `design/ux-pass-2026-11/_src/smoke.mjs:957–963`)
- **Resolved: Open in Agents focus.** The final drawer action selects the agent's first chat and focuses its tab. The smoke check starts with focus on **Open in Agents**. (`design/ux-pass-2026-11/_src/final.html:157,339–345,369–372`; `design/ux-pass-2026-11/_src/smoke.mjs:964–969`)
- **Resolved: sleeping-row Git status.** The final mockup renders the checkout's existing changed-file count, push count and failing-check dot beside the sleep status. Rendering the row only reads the existing status snapshot. (`design/ux-pass-2026-11/_src/final.html:235–239,260–263`; `design/ux-pass-2026-11/_src/smoke.mjs:975–978`)
- **Resolved: Escape order in the final mockup.** The shared handler closes the drawer before Tasks and returns focus to the agent's mark. The smoke check requires a second Escape to close Tasks. (`design/ux-pass-2026-11/_src/kit.js:727–732`; `design/ux-pass-2026-11/_src/smoke.mjs:979–983`)
- **Resolved: Reviewing behavior.** Issues match `label:review` and PRs match the viewer's review-request flag, independent of issue state or PR merge state. The fixture still needs to distinguish those predicates. (`design/ux-pass-2026-11/_src/kit.js:108–125,539–559`; `design/ux-pass-2026-11/_src/smoke.mjs:984–991`)

### Critical (blocking)

None.

### Moderate

- **The Direction B smoke check can pass without a usable wake handoff.** [INFERENCE] The stub's `click` runs `onclick` even on a disabled button, so advancing the clock does not prove **Open project** became enabled. The absence of a commit field also does not prove the right column or its icon strip stayed hidden. Assert that `.rside` is absent during wake and that **Open project** changes from disabled to enabled before activation. (`design/ux-pass-2026-11/_src/smoke.mjs:77–105,945–948`; `design/ux-pass-2026-11/_src/kit.js:465–472`; `design/ux-pass-2026-11/_src/b.html:157–161`)
- **Escape assumes every agent drawer is the final mockup's drawer.** [INFERENCE] Direction B renders its drawer in Agents mode, where the shared handler skips drawer dismissal. In Projects, the handler dismisses it but looks for the final mockup's mark handler, which B's crew buttons do not use. Close the drawer wherever B renders it and return focus to its crew button. (`design/ux-pass-2026-11/_src/b.html:84–89,131–136,163–164`; `design/ux-pass-2026-11/_src/kit.js:644–647,727–732`)
- **The Reviewing smoke fixture would still pass with state-based filters.** [INFERENCE] The only open issue with the `review` label is also the only one in `Review`. The only PR requesting the viewer's review is also the only one with merge state `Review`. Give each table a case where the query predicate and the state disagree, and assert the issue query text before switching to PRs. (`design/ux-pass-2026-11/_src/kit.js:108–125`; `design/ux-pass-2026-11/_src/smoke.mjs:984–991`)

### Suggestions

- Give the sleeping fixture a nonzero push count and assert it on the rendered row. Mythspine has `ahead:0`, so the current check would pass if the sleeping branch stopped rendering commits to push. (`design/ux-pass-2026-11/_src/kit.js:65`; `design/ux-pass-2026-11/_src/final.html:235–239`; `design/ux-pass-2026-11/_src/smoke.mjs:975–978`)
- Record the sleeping-row freshness rule in change 11: show the last known Git indicators while asleep and refresh on wake. The plan assigns the indicators and the wake refresh to change 11 but does not say what the row shows between them. (`openspec/roadmap.md:42`; `openspec/changes/document-kumiko-direction/design.md:663,679`)

## Verdict

FULL and `skip_specs: true` remain appropriate. Keep the owner's change 11 split. Fix Direction B's drawer dismissal and make the wake and Reviewing checks fail on the regressions they are meant to catch. None requires a scope decision.

VERDICT: REVISE  
CHANGES_APPLIED: n/a