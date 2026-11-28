# Review

## Metadata

- Round: 18
- Prior round: Round 17, REVISE
- Reviewed: `replan-ux-direction` on `feat/replan-ux-direction`, revision `a6c90a6`. Static review. The 102 stub-DOM checks and Orca browser walks are recorded in `openspec/changes/replan-ux-direction/tasks.md:10`; neither was rerun.

## Findings

**Round 17 follow-up**

- **Start item identity: resolved.** The key includes repository, kind and number. The All projects smoke check starts Blackgrid issue #55 and verifies that Kumiko issue #55 still offers Start. (`design/ux-pass-2026-11/_src/kit.js:566–569`; `design/ux-pass-2026-11/_src/final.html:209–213`; `design/ux-pass-2026-11/_src/smoke.mjs:839–846`)
- **Empty worktree name: resolved.** If the title produces no slug, Start uses the item kind and number, or `task` when there is no item key. The smoke check chooses New worktree and checks that it creates `feat/issue-55`. (`design/ux-pass-2026-11/_src/final.html:183–191,200–210`; `design/ux-pass-2026-11/_src/smoke.mjs:847–854`)
- **Project menu focus exit: resolved.** The menu handles focus leaving and checks the focus destination after Tab. The Orca walk records both Tab directions closing the menu without moving focus back to the opener. (`design/ux-pass-2026-11/_src/final.html:283–296`; `openspec/changes/replan-ux-direction/tasks.md:10`)
- **Editable Changes during wake: resolved for the reported commit field.** The Changes body is inert while waking, and the checkout tab strip remains usable. The narrow-window panel controls are a separate gap below. (`design/ux-pass-2026-11/_src/final.html:378–391`; `design/ux-pass-2026-11/_src/smoke.mjs:826–830,874–878`)
- **Strategy first-launch wording: resolved.** The strategy says Scratch opens empty and the user chooses New terminal, consistent with the collaboration spec. (`openspec/strategy.md:11`; `openspec/changes/document-kumiko-direction/specs/collaboration-deployment/spec.md:20–29`)

### Critical (blocking)

None.

### Moderate

- **The narrow layout still exposes right-panel controls during wake.** `rightCol` makes `.rp` inert but leaves `.rstrip` interactive. Below 1440 px, that strip replaces the panel tabs. [INFERENCE] On a 1280 px wake of Mythspine, the user can still switch or hide the right panel before Git status is ready. Make the whole right column inert during wake and keep the checkout tab strip usable. (`design/ux-pass-2026-11/_src/final.html:81–87,378–391`; `design/ux-pass-2026-11/_src/smoke.mjs:874–878`)
- **The reference directions still report the wrong PR during wake.** Directions A, B and C use `wakeView`, which hard-codes a failing check on #120 for Mythspine. The checkout is on `main`, and PR #120 belongs to `add-ci-and-releases`. Render wake details from the selected checkout and check the displayed result. The new smoke check only validates stored `st.pr` values, so it misses this text. (`design/ux-pass-2026-11/_src/a.html:126`; `design/ux-pass-2026-11/_src/b.html:154`; `design/ux-pass-2026-11/_src/c.html:130`; `design/ux-pass-2026-11/_src/kit.js:65,114,462–471`; `design/ux-pass-2026-11/_src/smoke.mjs:855–858`)
- **Resume selects the chat but drops keyboard focus.** [INFERENCE] Pressing Enter on Resume removes the focused Tasks button. The repaint tries to find that button again, and `openChat` never focuses the destination tab. The smoke check named “Resume focuses the item chat” checks selection, not focus. Focus the resumed tab as Start does, and assert the focus destination. (`design/ux-pass-2026-11/_src/kit.js:566–569,653–665,690`; `design/ux-pass-2026-11/_src/final.html:213–214`; `design/ux-pass-2026-11/_src/smoke.mjs:177–183`)

### Suggestions

- **Define when a streamed Markdown block is settled.** A later link reference definition can change how an earlier paragraph renders. Add a final-render parity case for supported Markdown so the rebuild-count criterion does not reward leaving earlier text incorrect. (`openspec/roadmap.md:19,39`; `openspec/changes/document-kumiko-direction/design.md:699–702`)

## Verdict

FULL and `skip_specs: true` remain appropriate. Fix the wake controls, stale PR text and Resume focus before approval. None requires a new scope decision.

VERDICT: REVISE  
CHANGES_APPLIED: n/a