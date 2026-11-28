# Review

## Metadata

- Round: 39
- Prior round: Round 38, REVISE
- Reviewed: `replan-ux-direction` on `feat/replan-ux-direction`, revision `44aca03`. Static review of the plan, parked specs, mockup sources, and built pages. The 159 passing smoke checks were reported, not rerun.

## Findings

**Round 38 follow-up**

- **Resolved: Start titles, focus, reveal, and Resume in A, B, and C.** Shared Start resolves the item title, records the new chat as its Resume destination, and focuses and reveals the tab. The comparison smoke check now activates Resume and checks its destination. The footer identifies the main checkout as the mockup's Start destination. `design/ux-pass-2026-11/_src/kit.js:561,566–570,690–697`; `design/ux-pass-2026-11/_src/smoke.mjs:1255–1264`.
- **Resolved: Projects and Agents Tasks no longer depend on the Planning section.** The key includes `psec` only in Planning. A new smoke check covers Projects Tasks → Planning Cycle → Projects Tasks. Sibling worktrees still share the Projects Tasks offset, and the agent-profile key still follows the agent. A separate Planning key issue remains below. `design/ux-pass-2026-11/_src/kit.js:642,681–685`; `design/ux-pass-2026-11/_src/smoke.mjs:184–188,1273–1282,1291–1296`.
- **Resolved: individual request ages.** Final remains newest first. Direction B now sorts by each request's `min`, and the shared detail cards display that value. The smoke check compares request order in Final and B and checks both of Tobi's ages. `design/ux-pass-2026-11/_src/final.html:356–360`; `design/ux-pass-2026-11/_src/b.html:145–148`; `design/ux-pass-2026-11/_src/kit.js:97–99,574`; `design/ux-pass-2026-11/_src/smoke.mjs:1283–1290`.
- **Resolved: parked SCM scope.** Changes follows the selected checkout without rebinding existing agent tools. `openspec/changes/document-kumiko-direction/specs/source-control/spec.md:9–18`; `openspec/changes/document-kumiko-direction/specs/workbench-layout/spec.md:475–480`.
- **Resolved: parked plan authority.** Several plans can list one repository without sharing access grants. Checkout execution grants stay with the owning local project, and the denial scenario covers another plan listing the same repository. `openspec/changes/document-kumiko-direction/specs/agent-tool-access/spec.md:139–148`.
- **Resolved: proposal impact list.** It names the runnable mockups and all five amended parked specs, including `source-control`. `openspec/changes/replan-ux-direction/proposal.md:34–37`.

### Critical (blocking)

None.

### Moderate

- **M3 promises GitHub mention triggers without assigning the connection work.** M2 defines branch PR and Tasks reads, M3 lets GitHub mentions wake personal agents, and M5 still lists GitHub/GHES connections. D62 defines who may ask and tests what an agent may do, but does not say which milestone supplies the mention event and verifies its caller. Name the minimum connection work M3 needs and test that an unauthorized sender cannot wake the agent even when the requested action is set to Allow. This keeps the agreed M3 trigger and leaves broader integrations in M5. `openspec/roadmap.md:42,45,49,54–55`; `openspec/changes/document-kumiko-direction/design.md:714–718`.
- **Answering a request in A or C also opens the agent chat.** [INFERENCE] The shared answer buttons sit inside clickable agent cards and do not stop propagation. A browser click answers the request, then bubbles to the card's navigation handler even though the answer repainted the page. The smoke helper evaluates only the selected control's handler, so it cannot catch the second action. Keep answers in place and verify with a browser click. `design/ux-pass-2026-11/_src/a.html:120–121`; `design/ux-pass-2026-11/_src/c.html:124–126`; `design/ux-pass-2026-11/_src/kit.js:574,677–679`; `design/ux-pass-2026-11/_src/smoke.mjs:102–106`.
- **Widened Planning Tasks loses its offset when the selected plan changes.** [INFERENCE] Widen Tasks to all projects, scroll, select another plan, and reopen Tasks. GitHub rows, local rows, and filters are unchanged, but `scrollKeys` still includes `S.plan`. Use the plan in the key only for the narrowed view, where it controls local-task membership. `design/ux-pass-2026-11/_src/kit.js:539–545,642`; `design/ux-pass-2026-11/_src/final.html:128,315–318,375`.

### Suggestions

- **Show the owning plan on local-task rows in all-projects views.** The row action identifies the plan, but the row shows only the task number, title, and project. Two plans can each have an `L1` with the same title in the same project. The existing smoke fixture checks distinct actions with distinct titles, so it does not cover that ambiguity. `openspec/changes/document-kumiko-direction/design.md:725`; `design/ux-pass-2026-11/_src/final.html:128`; `design/ux-pass-2026-11/_src/smoke.mjs:1171–1178`.
- **Show Deny in Direction B's Needs you example.** B is the reference for the chosen inbox, but its OMP card offers only Allow once and Open chat. Final already demonstrates both one-shot choices in place. `design/ux-pass-2026-11/_src/index.html:115`; `design/ux-pass-2026-11/_src/b.html:145–148`; `design/ux-pass-2026-11/_src/final.html:358`.

## Verdict

Round 38's specific findings are resolved. Assign the M3 mention connection work and fix the in-place answer and widened Tasks behaviors. Keep the settled change 11 Git indicators and M3 folder Start decisions unchanged.

VERDICT: REVISE  
CHANGES_APPLIED: n/a