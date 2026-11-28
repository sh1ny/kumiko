# Review

## Metadata

- Round: 37
- Prior round: Round 36, REVISE
- Reviewed: `replan-ux-direction` on `feat/replan-ux-direction`, revision `96fe3dc`. Static review of the plan, parked specs, mockup sources, and built pages. The 158 passing smoke checks were reported, not rerun.

## Findings

**Round 36 follow-up**

- **Resolved: GitHub Start titles in A, B, and C.** The shared handler resolves the item key before creating the chat. The smoke check invokes a rendered issue action in each built comparison page and checks the chat title. `design/ux-pass-2026-11/_src/kit.js:566–569,691–696`; `design/ux-pass-2026-11/_src/smoke.mjs:1254–1258`.
- **Partly resolved: Start and Resume reveal the destination tab.** Final Start and shared Resume request a reveal. Passive focus restoration still uses `preventScroll`. [INFERENCE] A, B, and C still append and activate the tab without focusing or revealing it. The reveal smoke check covers Final only. `design/ux-pass-2026-11/_src/kit.js:644–647,656–665,690–696`; `design/ux-pass-2026-11/_src/final.html:209–214`; `design/ux-pass-2026-11/_src/smoke.mjs:1245–1252,1259–1266`.
- **Partly resolved: scroll keys match what the container shows.** The agent profile now keys by agent, and Tasks distinguishes the Issues and Pull requests tabs and the status and assignee filters. The regression checks the profile across a Projects panel-tab change and the Tasks tab round trip. The Tasks key still uses the selection rather than the effective scope; see below. `design/ux-pass-2026-11/_src/kit.js:642,655,663`; `design/ux-pass-2026-11/_src/smoke.mjs:1267–1276`.
- **Resolved: parked SCM scope.** The requirement now says “selected checkout” and still forbids navigation from rebinding existing agent tools. It agrees with D57 and the parked layout requirement. `openspec/changes/document-kumiko-direction/specs/source-control/spec.md:9–18`; `openspec/changes/document-kumiko-direction/design.md:658–662`; `openspec/changes/document-kumiko-direction/specs/workbench-layout/spec.md:475–480`.

### Critical (blocking)

None.

### Moderate

- **Switching between sibling checkouts loses the current Tasks scroll position.** [INFERENCE] Select `kumiko-git` while Tasks is open on `kumiko` main. The table stays open with the same project and results, but its offset is saved under one checkout and restored under another. The same key includes the selected agent for Agents Tasks, even though that view always shows all projects. Key the table by mode, effective scope, tab, and filters. Extend the existing sibling-checkout smoke check to assert the offset as well as the open view. `design/ux-pass-2026-11/_src/kit.js:539–545,642,681–685`; `design/ux-pass-2026-11/_src/final.html:243–247,365–375`; `design/ux-pass-2026-11/_src/smoke.mjs:184–187`.
- **Starting an item in A, B, or C leaves its row on Start.** [INFERENCE] Reopen Tasks after starting an issue in any comparison page and the same action creates another chat. The shared handler resolves the title but does not record the item-to-tab association that the row needs to offer Resume. Final records it. Keep the comparison pages’ main-checkout flow, but bind the item to the tab and extend the sibling smoke check to reopen Tasks and Resume it. `design/ux-pass-2026-11/_src/kit.js:566–569,691–696`; `design/ux-pass-2026-11/_src/final.html:210–212`; `design/ux-pass-2026-11/_src/smoke.mjs:1254–1258`.

### Suggestions

- Store the age on each Needs you request. Final displays the OMP card at 9 minutes and orders the current sample correctly, but it sorts personal requests by `parseInt(a.since)`. Two requests from the same agent share an age, and an hour-old label would sort ahead of a nine-minute label. Use a numeric timestamp per request and assert the order of request identities in the smoke check. `design/ux-pass-2026-11/_src/kit.js:79–99`; `design/ux-pass-2026-11/_src/final.html:357–360`; `design/ux-pass-2026-11/_src/smoke.mjs:1277–1280`.
- Update the proposal’s impact list. It calls the change “Planning documents only” and lists four parked specs, omitting `source-control`. Name the runnable mockups and the fifth parked spec. `openspec/changes/replan-ux-direction/proposal.md:34–37`; `openspec/changes/document-kumiko-direction/specs/source-control/spec.md:9–18`.

## Verdict

FULL and `skip_specs: true` remain appropriate. Fix the remaining comparison-page navigation and Tasks scroll behavior. Keep the owner’s decisions on change 11 Git indicators and M3 folder Start unchanged.

VERDICT: REVISE  
CHANGES_APPLIED: n/a