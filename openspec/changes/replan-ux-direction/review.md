# Review

## Metadata

- Round: 21
- Prior round: Round 20, REVISE
- Reviewed: `replan-ux-direction` on `feat/replan-ux-direction`, revision `156e52f`. Static review. No smoke checks or browser walks were run.

## Findings

**Round 20 follow-up**

- **Right-panel controls during wake: resolved.** The final mockup makes the full right column inert while leaving the saved tab strip usable. The smoke checks cover the icon strip and verify that Start shell becomes available only after wake. (`design/ux-pass-2026-11/_src/final.html:378–390`; `design/ux-pass-2026-11/_src/smoke.mjs:876–879,889–893`)
- **Wrong PR in the reference wake messages: resolved.** The shared wake card uses the selected checkout's branch and check status. The smoke check expects Mythspine's failing check on `main`, not PR #120, in all three directions. (`design/ux-pass-2026-11/_src/kit.js:462–464`; `design/ux-pass-2026-11/_src/smoke.mjs:881–887`)
- **Resume keyboard focus: resolved.** `openChat` focuses the destination tab after selecting the checkout. The smoke check starts on a different tab and verifies focus on the resumed chat's tab. (`design/ux-pass-2026-11/_src/kit.js:690`; `design/ux-pass-2026-11/_src/smoke.mjs:177–182`)
- **Markdown settlement and final-render parity: resolved.** The `session-streaming` entry now requires rebuilding an unsettled block when later text changes its rendering. D60 and the M2 exit criterion still require parity with a full render. (`openspec/roadmap.md:19,37`; `openspec/changes/document-kumiko-direction/design.md:699–702`)
- **A new shell counted as ended during sleep: resolved.** The wake bar and toast count only panes marked ended during sleep. The smoke check closes the saved terminals, opens a new one during wake, and verifies that neither the toast nor the reference card counts it as ended. (`design/ux-pass-2026-11/_src/final.html:174,335–337`; `design/ux-pass-2026-11/_src/kit.js:462–464,675`; `design/ux-pass-2026-11/_src/smoke.mjs:895–903`)
- **Reference wake copy and sleep indicators: resolved.** The wake card distinguishes idle shells that ended from chat sessions that kept running. A and B derive their sleep indicators from checkout state. (`design/ux-pass-2026-11/_src/kit.js:464–470`; `design/ux-pass-2026-11/_src/a.html:143`; `design/ux-pass-2026-11/_src/b.html:165`; `design/ux-pass-2026-11/_src/smoke.mjs:910–913`)
- **The reference taught the last-block rule: resolved.** The index labels the blank-line split as sample behavior. The sample chat says later text can change an unsettled block and gives link reference definitions as an example. (`design/ux-pass-2026-11/_src/index.html:237`; `design/ux-pass-2026-11/_src/kit.js:258–262,332–351`)
- **Reselecting Projects bypassed wake in A and C: resolved.** Both segments call `K.modeTo`, which keeps a sleeping checkout on its wake view. The smoke check clicks the rendered segment in both directions. (`design/ux-pass-2026-11/_src/a.html:137`; `design/ux-pass-2026-11/_src/c.html:76`; `design/ux-pass-2026-11/_src/kit.js:687`; `design/ux-pass-2026-11/_src/smoke.mjs:921–925`)
- **The sample M2 Git criterion used project scope: resolved.** It now says the Git panel follows the selected checkout. (`design/ux-pass-2026-11/_src/kit.js:603`; `openspec/roadmap.md:24,42`)

### Critical (blocking)

None.

### Moderate

- **The first-launch requirement reads as an automatic coding-session start.** It says a session "starts once the user opens or selects a folder." Its own scenario says the session becomes available, and the built contract requires an explicit launch. State that a selected folder is a prerequisite for starting a coding session in a checkout. Keep the folderless chat and personal-agent exception. (`openspec/changes/document-kumiko-direction/specs/collaboration-deployment/spec.md:20–25`; `openspec/specs/agent-sessions/spec.md:9–17,33–37`)
- **The final mockup hides branch checks when there is no PR.** Mythspine's `main` has a failing check and no PR. [INFERENCE] After wake, the row can flag the failure, but the header and Changes panel omit it because both render checks inside the PR condition. Show the selected branch's checks independently of whether it has a PR, and add that case to change 11's verification. The split between changes 8 and 11 does not need to change. (`design/ux-pass-2026-11/_src/kit.js:65,514–536`; `design/ux-pass-2026-11/_src/final.html:235–238,324–333`; `openspec/roadmap.md:24,39,42`)
- **Tasks still bypasses wake in A and B.** [INFERENCE] In A, open Tasks during Mythspine's wake and close it. In B, click the pinned Tasks card during wake. Both paths reach `surface` without clearing `asleep` or finishing wake, and the normal right panel becomes usable. Keep the wake gate on those paths and exercise both with the rendered controls. (`design/ux-pass-2026-11/_src/a.html:64–70,125–132`; `design/ux-pass-2026-11/_src/b.html:96,116–120,170–180`; `design/ux-pass-2026-11/_src/kit.js:687–688`)
- **The drawer's own close button drops keyboard focus.** The mark toggle now keeps focus. [INFERENCE] If focus moves into the drawer and the user activates its close button, the repaint removes that button and `refocus` has no surviving target. The smoke check calls `K.go` while focus is still on the mark, so it does not cover this path. Give the icon button an accessible name and return focus to the opening mark when it closes the drawer. (`design/ux-pass-2026-11/_src/final.html:255–258,339–345`; `design/ux-pass-2026-11/_src/kit.js:643–647,653–666`; `design/ux-pass-2026-11/_src/smoke.mjs:927–934`)

### Suggestions

- **Make the M2 streaming exit criterion check an update before the turn ends.** Final-render parity alone can pass if an earlier paragraph stays stale until completion. Use D60's late link reference example to check that the paragraph updates when the definition arrives. (`openspec/roadmap.md:19,37`; `openspec/changes/document-kumiko-direction/design.md:699–702`)
- **Name when Git status joins the wake sequence.** D58 lists Git status as a wake step, but change 9 precedes the Git reads in change 11. State that the Git step joins the wake sequence with change 11, so change 9 does not duplicate that work. (`openspec/changes/document-kumiko-direction/design.md:663,679`; `openspec/roadmap.md:40,42`)

## Verdict

FULL and `skip_specs: true` remain appropriate. Keep the owner's change 11 split. Correct the first-launch wording and fix the mockup paths that hide a failing check, bypass wake, or lose keyboard focus. None requires a new scope decision.

VERDICT: REVISE  
CHANGES_APPLIED: n/a