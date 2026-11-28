# Review

## Metadata

- Round: 77
- Prior round: Round 76, REVISE
- Reviewed: `replan-ux-direction` on `feat/replan-ux-direction`, revision `3d2700b`. Static review. The reported 217 passing smoke checks and browser checks were not rerun.

## Findings

**Round 76 follow-up**

- **Resolved.** Direction A's overview cards and Direction B's **Open in Agents** both select the destination agent's first chat. The smoke check starts from a different chat index in each direction. `design/ux-pass-2026-11/_src/a.html:121`; `design/ux-pass-2026-11/_src/b.html:137–138`; `design/ux-pass-2026-11/_src/smoke.mjs:698–706`.
- **Resolved.** The right-panel requirement and its new folder-row scenario distinguish the containing checkout's Git state, the row's saved folder and the row's own session bindings. A separate requirement still needs the same distinction, as noted below. `openspec/changes/document-kumiko-direction/specs/workbench-layout/spec.md:479–488`.
- **Resolved.** The agent and conversation rows in A and B are buttons. Conversation rows and chat tabs select the named conversation. Direction C's smoke check separately requires an agent row button and the board's **Open chat** button. `design/ux-pass-2026-11/_src/a.html:104–105,122`; `design/ux-pass-2026-11/_src/b.html:109,154`; `design/ux-pass-2026-11/_src/c.html:93,125`; `design/ux-pass-2026-11/_src/smoke.mjs:707–710`.
- **Resolved.** Change 13 and the M3 entry both say Quick-open gains local tasks and app-owned documents in M3, consistent with D18. `openspec/roadmap.md:44,49`; `openspec/changes/document-kumiko-direction/design.md:217–220`.
- **Resolved.** The proposal still lists `global-navigation` among the seven amended parked specs. Its file-search scenario excludes sibling-folder matches when a folder row is selected. `openspec/changes/replan-ux-direction/proposal.md:34–36`; `openspec/changes/document-kumiko-direction/specs/global-navigation/spec.md:46–55`.
- **Resolved.** D58, the M2 exit criterion and change 9 all use one launch gate for the destination surface, whether it belongs to a checkout, a folder row or Scratch. `openspec/changes/document-kumiko-direction/design.md:675`; `openspec/roadmap.md:22,40`.
- **Deferred to change 9 by owner decision.** D58 and the roadmap agree that a launch without an explicit host outcome stays unknown, keeps its surface awake and offers no second launch. Change 9 owns how the host retains and reports that outcome. `openspec/changes/document-kumiko-direction/design.md:671,675`; `openspec/roadmap.md:22,40`.

### Critical (blocking)

None.

### Moderate

- **The general contextual-tools requirement still points Files at the checkout.** It says Changes, Files and branch PRs all follow the selected checkout. The new right-panel scenario says Files follows the folder row's saved path, and D56 defines that row separately from the checkout. The selection requirement in the same spec still calls the folder row a checkout. Distinguish the selected row from its containing checkout and have the general requirement refer to the tab-specific rule. Keep Changes and branch PRs on the containing checkout. `openspec/changes/document-kumiko-direction/specs/workbench-layout/spec.md:114–119,458–459,479–488`; `openspec/changes/document-kumiko-direction/design.md:649–651`; `openspec/roadmap.md:13,42`.
- **The agent and conversation buttons lose their selected background.** [INFERENCE] The inline `background:none` overrides both `.prow:hover` and `.prow.on` in A, B and C. In B and C, that removes the sidebar's selected-row highlight entirely. Move the background reset into the base row rule so the state rules can override it, and check the selected row in a browser. `design/ux-pass-2026-11/_src/a.html:30–33,104–105`; `design/ux-pass-2026-11/_src/b.html:34–38,109`; `design/ux-pass-2026-11/_src/c.html:36–38,93`.

### Suggestions

- Make the Direction B smoke check click the tab and sidebar row separately. Both use `K.go({achat:1})`, and the click helper takes the first match. The sidebar renders first, so the step named `Weekly plan tab` now clicks the sidebar row and would miss a broken tab handler. `design/ux-pass-2026-11/_src/smoke.mjs:115–119,688–706`; `design/ux-pass-2026-11/_src/b.html:109,154,166`.
- Move keyboard focus to the opened chat tab after Direction B's **Open in Agents**. [INFERENCE] The repaint removes the focused drawer button, and the generic focus restore cannot find it. Final already focuses the destination tab explicitly. `design/ux-pass-2026-11/_src/b.html:137,154`; `design/ux-pass-2026-11/_src/kit.js:644–665`; `design/ux-pass-2026-11/_src/final.html:343`.

## Verdict

Align the general panel requirement with the folder-row scenario and restore the mockups' selected-row styling. The launch rule is consistent and host bookkeeping stays with change 9.

VERDICT: REVISE  
CHANGES_APPLIED: n/a