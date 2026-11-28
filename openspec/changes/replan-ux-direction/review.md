# Review

## Metadata

- Round: 71
- Prior round: Round 70, REVISE
- Reviewed: `replan-ux-direction` on `feat/replan-ux-direction`, revision `ca9cf7f`. Static review. The 209 passing smoke checks and round 80 browser walk were reported, not rerun.

## Findings

**Round 70 follow-up**

- **Resolved. A missing settlement preserves known shell results.** Host loss and no answer leave an explicit unresolved-cleanup result and its reason intact. Only shells with no result become *Unknown*. D58 and the roadmap agree. `openspec/changes/document-kumiko-direction/design.md:676–677`; `openspec/roadmap.md:22,40`.
- **Resolved. Roadmap reveals the card it focuses.** The return handler focuses the matching milestone card and scrolls it into view. The smoke check asserts both. `design/ux-pass-2026-11/_src/kit.js:623,647`; `design/ux-pass-2026-11/_src/smoke.mjs:1354–1361`.
- **Resolved. Final's crew cards and personal-agent Open chat buttons focus the destination tab.** Both handlers select the agent and focus its first conversation tab. `design/ux-pass-2026-11/_src/final.html:359–361,372`; `design/ux-pass-2026-11/_src/smoke.mjs:1603–1611`.
- **Deferred to change 9 by owner decision.** A sent launch stays outstanding until the host reports an explicit outcome for its launch ID. How the host retains and reports that outcome across reply loss, no answer or restart belongs to `surface-sleep`. `openspec/changes/document-kumiko-direction/design.md:671,675`; `openspec/roadmap.md:22,40`.
- **Resolved in Final. Answering a personal-agent question keeps focus in its block.** The answer handler focuses the replacement block, which reads *No questions waiting* after the last answer. Final renders the drawer separately from the Agents chat and gives the profile its own focus key. The shared fix introduces a collision in Directions B and C, noted below. `design/ux-pass-2026-11/_src/kit.js:574,582,589–595`; `design/ux-pass-2026-11/_src/final.html:339–344,372,386`; `design/ux-pass-2026-11/_src/smoke.mjs:625–636`.
- **Resolved. Unresolved-launch copy names what launched.** D58 distinguishes *Could not confirm this shell stopped* from *Could not confirm this agent session stopped*. `openspec/changes/document-kumiko-direction/design.md:675`.
- **Resolved. Final selects the milestone shown in the detail.** The sidebar and detail both fall back to the plan's current milestone. The smoke check covers the Mythspine link with no milestone named. `design/ux-pass-2026-11/_src/kit.js:621–623`; `design/ux-pass-2026-11/_src/final.html:313–319`; `design/ux-pass-2026-11/_src/smoke.mjs:1346–1349`.

### Critical (blocking)

None.

### Moderate

- **Directions B and C can move focus out of the question block that was answered.** [INFERENCE] In Direction C, open Tobi's chat and answer a question in the right column. The board card and the chat both use `nb-chat-tobi`, so `document.querySelector` focuses the board card's block first. In Direction B, open Mori's crew drawer while Mori's chat is already selected. Answering in the drawer similarly focuses the underlying chat. Give each simultaneously rendered block its own focus key and check focus from the right-column chat and the drawer. `design/ux-pass-2026-11/_src/kit.js:574,589–595`; `design/ux-pass-2026-11/_src/c.html:125–126,137,147`; `design/ux-pass-2026-11/_src/b.html:131–136,152,164`.

### Suggestions

- **Include saved folder rows in the checkout definition.** The roadmap glossary and D56's *Words* bullet list only main folders and worktrees. D56's migration rule and the parked layout spec also give a saved subfolder its own checkout record and surface, with Git state shared from the containing checkout. Make that distinction in the glossary so readers do not mistake a separate surface for a separate Git checkout. `openspec/roadmap.md:13,39`; `openspec/changes/document-kumiko-direction/design.md:649–651`; `openspec/changes/document-kumiko-direction/specs/workbench-layout/spec.md:458–469`.

## Verdict

Fix the shared focus-key collision in Directions B and C. Final's round 70 issues are resolved. Launch bookkeeping remains deferred to change 9.

VERDICT: REVISE  
CHANGES_APPLIED: n/a