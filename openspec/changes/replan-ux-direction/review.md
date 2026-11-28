# Review

## Metadata

- Round: 27
- Prior round: Round 26, REVISE
- Reviewed: `replan-ux-direction` on `feat/replan-ux-direction`, revision `b946b33`. Static review. The 129 passing smoke checks and browser results are reported evidence, not rerun in this round.

## Findings

**Round 26 follow-up**

- **Resolved. Direction B drawer dismissal.** The close button is named and returns focus to the crew button. The Escape check now starts with focus on the drawer's close button in both Projects and Agents, so it exercises the explicit focus return. (`design/ux-pass-2026-11/_src/b.html:131–136`; `design/ux-pass-2026-11/_src/kit.js:727–732`; `design/ux-pass-2026-11/_src/smoke.mjs:994–999,1006–1011`)
- **Resolved. Direction B's first Agents entry and OMP handoff.** First entry from the rail opens Needs you. The check opens an OMP request from there and verifies that the asking chat, not the previously active Tasks tab, becomes active. (`design/ux-pass-2026-11/_src/b.html:83–89,141–152`; `design/ux-pass-2026-11/_src/smoke.mjs:1000–1005`)
- **Resolved. Direction B's selection on return to Agents.** The rail clears the agent only before the first visit. The check selects another agent, switches to Projects, then returns through the rail and verifies the selected agent. (`design/ux-pass-2026-11/_src/b.html:83–89`; `design/ux-pass-2026-11/_src/smoke.mjs:1043–1049`)
- **Resolved. Direction C's inline OMP approval and click coverage.** The handler stops propagation before answering. The automated check still inspects the handler, but the recorded browser click verified both outcomes requested in round 26: the request cleared and Blackgrid stayed selected. (`design/ux-pass-2026-11/_src/c.html:69–80`; `design/ux-pass-2026-11/_src/smoke.mjs:1012–1016`; `openspec/changes/replan-ux-direction/tasks.md:10`)
- **Resolved. Worktree fold focus.** The project-specific focus key is unchanged between Hide and Show, and the check verifies focus after both repaints. (`design/ux-pass-2026-11/_src/final.html:268–275`; `design/ux-pass-2026-11/_src/smoke.mjs:1017–1021`)
- **Resolved. Folder header and positive-state coverage.** The no-Git header retains session status and the keep-awake pin. The check now gives the folder a running chat and a waiting request, then verifies that both appear in the header. (`design/ux-pass-2026-11/_src/final.html:324–327`; `design/ux-pass-2026-11/_src/smoke.mjs:1022–1027`)
- **Resolved. Sleeping-row Git freshness acceptance case.** Change 11 requires the fake Git result to change while the checkout sleeps, the row to retain the old result, and the wake to show the new one. The row and header Git indicators and the Git wake step remain in change 11. (`openspec/roadmap.md:39–42`; `openspec/changes/document-kumiko-direction/design.md:663`)
- **Resolved. Repaint during Jump.** The repaint now keeps the old scroll offset while Jump is active, restores it on the new element, and requests a smooth scroll from there. The check replaces the scroll element and verifies both the restored offset and the new scroll target. (`design/ux-pass-2026-11/_src/kit.js:350–352,653–665`; `design/ux-pass-2026-11/_src/smoke.mjs:1028–1035`)
- **Resolved. Direction B's project-wide keep-awake state.** The header toggle sets or clears the pin on every checkout in the project. The check verifies pinning and unpinning across Kumiko main and the selected worktree. The shared wake screen still has a misleading label, noted below. (`design/ux-pass-2026-11/_src/b.html:121–129`; `design/ux-pass-2026-11/_src/kit.js:689`; `design/ux-pass-2026-11/_src/smoke.mjs:1036–1042`)

### Critical (blocking)

None.

### Moderate

- **The shared wake screen says “Keep awake” when the action will unpin.** [INFERENCE] In Direction B, open the sleeping Mythspine row and press **Keep awake**. The repaint leaves the button text unchanged, but pressing it again clears the pin. Directions A and C use the same wake screen. Make the label reflect the current pin state, as Direction B's header and the final wake bar already do. Check both labels on the wake screen. (`design/ux-pass-2026-11/_src/kit.js:462–472,689`; `design/ux-pass-2026-11/_src/a.html:126`; `design/ux-pass-2026-11/_src/b.html:121–129,154`; `design/ux-pass-2026-11/_src/c.html:130`; `design/ux-pass-2026-11/_src/final.html:335–337`)
- **Closing Tasks from inside the view drops keyboard focus.** [INFERENCE] In the final mockup, tab to the Tasks close button and activate it, or press Escape from the query field. Both paths repaint the view and remove the focused control. `K.paint()` can restore only a matching control in the new view, and neither close path targets the Tasks opener. Return focus to the opener and extend the close checks to start inside Tasks. (`design/ux-pass-2026-11/_src/final.html:248–257,365–375`; `design/ux-pass-2026-11/_src/kit.js:642–647,653–665,727–731`; `design/ux-pass-2026-11/_src/smoke.mjs:306–318`)

### Suggestions

- Add a folder Start walkthrough beside the existing Git Start link. The final page already accepts `#start=lattice-notes`, but the index links only to the Git case and the folder smoke check calls `K.startTask` directly. A link would make the no-dialog path discoverable without inventing a GitHub item for a folder that has no repository. (`design/ux-pass-2026-11/_src/index.html:98–102`; `design/ux-pass-2026-11/_src/final.html:183–187,415–420`; `design/ux-pass-2026-11/_src/smoke.mjs:687–697`)

## Verdict

FULL and `skip_specs: true` remain appropriate. Keep the owner's change 11 split. Fix the misleading wake toggle and the Tasks focus return before approval. Neither fix needs a scope decision.

VERDICT: REVISE  
CHANGES_APPLIED: n/a