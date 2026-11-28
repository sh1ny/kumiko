# Review

## Metadata

- Round: 20
- Prior round: Round 19, REVISE
- Reviewed: `replan-ux-direction` on `feat/replan-ux-direction`, revision `2eef156`. Static review. No smoke checks or browser walks were rerun.

## Findings

**Round 19 follow-up**

- **Narrow right-panel controls during wake: resolved.** The final mockup makes the right column inert, including its icon strip, while the saved tab strip remains usable. The smoke checks cover both the strip lockout and selecting a saved terminal whose Start shell action becomes reachable only after wake. (`design/ux-pass-2026-11/_src/final.html:378–390`; `design/ux-pass-2026-11/_src/smoke.mjs:876–879,889–893`)
- **Wrong PR in the reference wake messages: resolved.** The shared wake card uses the selected checkout's status and branch. The smoke check verifies that Directions A, B and C report Mythspine's failing check on `main`, not PR #120. (`design/ux-pass-2026-11/_src/kit.js:462–464`; `design/ux-pass-2026-11/_src/smoke.mjs:881–887`)
- **Resume keyboard focus: resolved.** `openChat` selects the destination tab and focuses it after repaint. The smoke check starts on another tab and asserts focus on the resumed chat's tab. (`design/ux-pass-2026-11/_src/kit.js:690`; `design/ux-pass-2026-11/_src/smoke.mjs:177–182`)
- **Markdown settlement and final-render parity: partly resolved.** D60 now requires rebuilding any unsettled block whose rendering changes. Its tests and the M2 exit criterion still require parity with a full render. The `session-streaming` roadmap entry no longer says only the last block may rebuild, but it still states only the settled-block half of the rule. Copy D60's explicit requirement for unsettled blocks into that entry. (`openspec/changes/document-kumiko-direction/design.md:699–702`; `openspec/roadmap.md:19,37`)
- **A new shell counted as ended during sleep: resolved.** The wake bar and toast use `wakeCounts`, which excludes a terminal opened with New tab. The reference card says "None ended during sleep" when the count is zero, and a smoke check covers closing the saved terminal tabs and opening a new one during wake. (`design/ux-pass-2026-11/_src/final.html:174,335–337`; `design/ux-pass-2026-11/_src/kit.js:462–464,675`; `design/ux-pass-2026-11/_src/smoke.mjs:895–903`)
- **Reference wake copy and sleep indicators: resolved.** The card says no agent was working and the terminals were at their prompts, while the chat step says its session kept running. Directions A and B derive their sleep indicators from checkout state. (`design/ux-pass-2026-11/_src/kit.js:464–470`; `design/ux-pass-2026-11/_src/a.html:143`; `design/ux-pass-2026-11/_src/b.html:165`; `design/ux-pass-2026-11/_src/smoke.mjs:910–913`)

### Critical (blocking)

None.

### Moderate

- **The runnable reference still teaches the rejected last-block rule.** The design index says only the last block changes, and the sample chat says only the tail can miss the cache. A later link reference definition can change an earlier paragraph even after another block follows it. Align both descriptions with D60 and label the demo's blank-line split as sample behavior, not the settlement rule for production Markdown. (`design/ux-pass-2026-11/_src/index.html:237`; `design/ux-pass-2026-11/_src/kit.js:258–262,332–351`; `openspec/changes/document-kumiko-direction/design.md:699–702`)
- **Directions A and C let the Projects button bypass wake.** [INFERENCE] Open Mythspine, then click the selected Projects segment before choosing Open project. In both directions, the segment sets `view:'surface'`, so the normal terminal and right-panel controls appear while the checkout is still marked asleep. The wake timer stops on its next tick and never clears that flag. Keep the wake view when reselecting Projects and add a smoke check that clicks the rendered segment. (`design/ux-pass-2026-11/_src/a.html:126–137`; `design/ux-pass-2026-11/_src/c.html:76,130–141`; `design/ux-pass-2026-11/_src/kit.js:651,684–688`)

### Suggestions

- **Use "selected checkout" in the mock M2 Git exit criterion.** The sample milestone still says the Git panel follows the selected project. The roadmap requires checkout scope because sibling worktrees can show different branches, PRs and checks. (`design/ux-pass-2026-11/_src/kit.js:603`; `openspec/roadmap.md:24,42`)

## Verdict

FULL and `skip_specs: true` remain appropriate. Finish aligning the roadmap and mockup copy with D60, and prevent the reference Projects buttons from bypassing wake. Neither fix needs a new scope decision.

VERDICT: REVISE  
CHANGES_APPLIED: n/a