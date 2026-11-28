# Review

## Metadata

- Round: 76
- Prior round: Round 75, REVISE
- Reviewed: `replan-ux-direction` on `feat/replan-ux-direction`, revision `8c84a6c`. Static review. The reported 216 passing smoke checks and browser checks were not rerun.

## Findings

**Round 75 follow-up**

- **Resolved.** D58, the M2 exit criterion and change 9 now use one launch gate per surface. All three name checkout surfaces, folder-row surfaces and Scratch. `openspec/changes/document-kumiko-direction/design.md:675`; `openspec/roadmap.md:22,40`.
- **Resolved.** Direction A's conversation rows pass the named chat index. The tabs in A and B select that index, and the agent rows reset it to the first chat. The smoke check covers Weekly plan from A's sidebar and B's tab strip. `design/ux-pass-2026-11/_src/a.html:104–105,122`; `design/ux-pass-2026-11/_src/b.html:109,154`; `design/ux-pass-2026-11/_src/smoke.mjs:688–696`.
- **Resolved.** Direction C's agent rows are buttons. Board cards have a separate **Open chat** button, so answering a question does not also open the chat. `design/ux-pass-2026-11/_src/c.html:93,125`; `design/ux-pass-2026-11/_src/smoke.mjs:698–707`.
- **Resolved.** The proposal's Impact list names all seven amended parked specs, including `global-navigation`. Its file-search requirement excludes sibling-folder results when a folder row is selected. `openspec/changes/replan-ux-direction/proposal.md:34–36`; `openspec/changes/document-kumiko-direction/specs/global-navigation/spec.md:46–55`.
- **Deferred to change 9 by owner decision.** D58 retains the explicit-outcome rule: an unanswered launch stays unknown, keeps its surface awake and offers no second launch. Change 9 owns how the host retains and reports that outcome. `openspec/changes/document-kumiko-direction/design.md:671,675`; `openspec/roadmap.md:40`.

### Critical (blocking)

None.

### Moderate

- **Direction A's overview cards and Direction B's drawer still carry a stale chat index.** [INFERENCE] In A, open Mori's **Lattice tokens**, return to **Overview**, then open Kura's card. Kura has no third chat, so no tab is selected and the composer uses `agent:kura:2`, a draft key for no listed conversation. In B, select Kura's **Toolchain bumps**, open Mori's drawer, then choose **Open in Agents**. The drawer shows Mori's **Home**, but the action opens **Weekly plan**. Both handlers leave `achat` unchanged. Reset it on A's card action and pass the drawer's chat index on B's handoff. `design/ux-pass-2026-11/_src/a.html:103,121–122`; `design/ux-pass-2026-11/_src/b.html:137–138,154`; `design/ux-pass-2026-11/_src/kit.js:82–101,589–596,653`.
- **The folder-row right-panel contract still conflates the selected surface with its Git checkout.** D56 and the roadmap give the folder row its own surface and pane bindings, with Git state and Changes shared with the containing checkout. The parked layout spec calls the folder row a checkout, then directs all three panel tabs to the selected checkout. That leaves Files and Sessions open to two readings when a folder row is selected. Name the selected row separately from its containing checkout and state which context each tab uses. `openspec/changes/document-kumiko-direction/design.md:649–651,661–662`; `openspec/changes/document-kumiko-direction/specs/workbench-layout/spec.md:458–480`; `openspec/roadmap.md:13,42–43`.

### Suggestions

- Make Direction A's conversation rows keyboard reachable. The new handlers are on `div`s, unlike the chat-tab buttons and Direction C's conversation rows. Direction B's sidebar also lists conversations as inert rows; make those rows select the named chat or style them as noninteractive labels. `design/ux-pass-2026-11/_src/a.html:104–105,122`; `design/ux-pass-2026-11/_src/b.html:109,154`; `design/ux-pass-2026-11/_src/c.html:93`.
- Name when app-owned documents join Quick-open. D18 and the parked spec include them. Change 13 lists its initial result types and says when later task results join, but neither it nor the M3 entry says when document results join. Put that handoff in M3 alongside the document store. `openspec/changes/document-kumiko-direction/design.md:217–220`; `openspec/changes/document-kumiko-direction/specs/global-navigation/spec.md:9–14`; `openspec/roadmap.md:44,49`.

## Verdict

Fix the stale chat index on the remaining agent entry points and make the folder-row panel scope explicit. The per-surface launch gate is consistent; host bookkeeping stays with change 9.

VERDICT: REVISE  
CHANGES_APPLIED: n/a