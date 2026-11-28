# Review

## Metadata

- Round: 38
- Prior round: Round 37, REVISE
- Reviewed: `replan-ux-direction` on `feat/replan-ux-direction`, revision `0f0373e`. Static review of the plan, parked specs, mockup sources, and built pages. The 158 passing smoke checks were reported, not rerun.

## Findings

**Round 37 follow-up**

- **Resolved: GitHub Start titles in A, B, and C.** The shared handler resolves the item key to its title, and the smoke check checks the new chat title in all three built pages. `design/ux-pass-2026-11/_src/kit.js:691–695`; `design/ux-pass-2026-11/_src/smoke.mjs:1255–1262`.
- **Partly resolved: Start and Resume reveal their destination.** Final Start and shared Resume request a reveal. Closing a tab from the focused strip now reveals the tab shown next. Comparison-page Start still lacks the reveal call. `design/ux-pass-2026-11/_src/final.html:209–214`; `design/ux-pass-2026-11/_src/kit.js:668–673,690–697`; `design/ux-pass-2026-11/_src/smoke.mjs:781–793,1263–1270`.
- **Partly resolved: scroll keys match what each container shows.** The agent profile stays keyed by agent, and the Tasks key no longer depends on the selected checkout or agent. It still includes the Planning section in every mode. See Moderate. `design/ux-pass-2026-11/_src/kit.js:642`; `design/ux-pass-2026-11/_src/smoke.mjs:1271–1280`.
- **Resolved: parked SCM scope.** Changes follows the selected checkout, and navigation does not rebind existing agent tools. `openspec/changes/document-kumiko-direction/specs/source-control/spec.md:9–18`; `openspec/changes/document-kumiko-direction/design.md:661–662`; `openspec/changes/document-kumiko-direction/specs/workbench-layout/spec.md:475–480`.
- **Resolved: sibling worktrees retain the Tasks offset.** The key uses project scope, and the smoke check asserts that Tasks stays open at the same offset after selecting a sibling worktree. `design/ux-pass-2026-11/_src/kit.js:642,681–685`; `design/ux-pass-2026-11/_src/final.html:243–247`; `design/ux-pass-2026-11/_src/smoke.mjs:184–188`.
- **Resolved: a started item offers Resume in A, B, and C.** Shared Start records `act`, `co`, and `tab`. The smoke check reopens Tasks and checks the Resume destination in each comparison page, but does not activate it. `design/ux-pass-2026-11/_src/kit.js:566–570,691–695`; `design/ux-pass-2026-11/_src/smoke.mjs:1255–1262`.
- **Resolved in Final: Needs you sorts individual requests by age.** The inbox uses `min` for personal requests, and the smoke check asserts request identities in order. Direction B and the request detail cards still use the agent's age. See Suggestions. `design/ux-pass-2026-11/_src/kit.js:79–99,574`; `design/ux-pass-2026-11/_src/final.html:356–360`; `design/ux-pass-2026-11/_src/smoke.mjs:1281–1285`.
- **Resolved: proposal impact list.** It names the runnable mockups and all five amended parked specs, including `source-control`. `openspec/changes/replan-ux-direction/proposal.md:34–37`.

### Critical (blocking)

None.

### Moderate

- **Start can leave its new tab out of view in A, B, and C.** [INFERENCE] With an overflowing strip, shared Start appends and activates the chat but leaves the strip at its saved offset and does not focus the tab. Shared Resume and Final Start already call `focusCode` with reveal enabled. Use the same call after shared Start, and extend the comparison-page check to assert the reveal and activate Resume. `design/ux-pass-2026-11/_src/kit.css:97–104`; `design/ux-pass-2026-11/_src/kit.js:663,690–697`; `design/ux-pass-2026-11/_src/final.html:209–214`; `design/ux-pass-2026-11/_src/smoke.mjs:1255–1270`.
- **Changing the Planning section loses the offset of an unchanged Projects or Agents Tasks table.** [INFERENCE] Scroll Projects Tasks, switch to Planning, open Cycle, then return and reopen Projects Tasks. The rows and filters are unchanged, but `scrollKeys` includes `S.psec`, which the mode switch leaves set to `cycle`. Remove the unrelated view fields from the Tasks key and add a cross-mode round-trip check. `design/ux-pass-2026-11/_src/kit.js:642,655,663`; `design/ux-pass-2026-11/_src/final.html:149–165,362–375`.

### Suggestions

- **Use the request age wherever the request is shown.** Direction B claims newest-first order but renders in agent order. Both B and the shared detail cards label Tobi's 12-minute request as 31 minutes old. Render `n.min` in both places and sort B's inbox by request age. `design/ux-pass-2026-11/_src/b.html:145–148`; `design/ux-pass-2026-11/_src/kit.js:97–99,574`.
- **Name the plan boundary in the parked tool-authority requirement.** D56 says the team server shares plans, while the tool spec still says a repository can participate in multiple Kumiko projects. Say explicitly that several plans can list the same repo without merging their access scopes. Keep local checkout execution grants separate. `openspec/changes/document-kumiko-direction/design.md:649,653–654`; `openspec/changes/document-kumiko-direction/specs/agent-tool-access/spec.md:139–148`.

## Verdict

FULL and `skip_specs: true` remain appropriate. Fix comparison-page Start reveal and remove Planning state from unrelated Tasks scroll keys. Keep the owner’s decisions on change 11 Git indicators and M3 folder Start unchanged.

VERDICT: REVISE  
CHANGES_APPLIED: n/a