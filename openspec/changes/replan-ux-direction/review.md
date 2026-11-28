# Review

## Metadata

- Round: 78
- Prior round: Round 77, REVISE
- Reviewed: `replan-ux-direction` on `feat/replan-ux-direction`, revision `d6381e4`. Static review. The reported 218 passing smoke checks and browser checks were not rerun.

## Findings

**Round 77 follow-up**

- **Resolved.** The contextual-tools requirement now sends Changes and branch PRs to the containing checkout and Files to the selected row. The selection and right-panel requirements give the folder row its own surface and sessions, and roadmap change 11 preserves that split. `openspec/changes/document-kumiko-direction/specs/workbench-layout/spec.md:114–119,458–468,479–488`; `openspec/roadmap.md:42`.
- **Resolved.** The base `button.prow` rules in A, B and C now reset the background without overriding the hover and selected rules. `design/ux-pass-2026-11/_src/a.html:30–33`; `design/ux-pass-2026-11/_src/b.html:34–37`; `design/ux-pass-2026-11/_src/c.html:36–39`.
- **Resolved.** Direction B's smoke check clicks the Weekly plan tab and the third sidebar conversation separately, using different selectors and checking the selection after each click. `design/ux-pass-2026-11/_src/smoke.mjs:693–697`.
- **Resolved.** Direction B's **Open in Agents** opens the first chat and focuses its tab. Direction A's overview cards still open the destination agent's first chat. `design/ux-pass-2026-11/_src/b.html:138,154`; `design/ux-pass-2026-11/_src/a.html:121–122`; `design/ux-pass-2026-11/_src/smoke.mjs:699–707`.
- **Resolved.** A and B still use buttons for agent and conversation rows. C still has separate agent-row and board **Open chat** buttons. `design/ux-pass-2026-11/_src/a.html:104–105`; `design/ux-pass-2026-11/_src/b.html:109`; `design/ux-pass-2026-11/_src/c.html:93,126`.
- **Resolved.** Quick-open gains local tasks and app-owned documents in M3. The proposal still includes `global-navigation` among the seven amended specs, and its folder-row scenario excludes sibling matches. `openspec/roadmap.md:44,49`; `openspec/changes/replan-ux-direction/proposal.md:34–36`; `openspec/changes/document-kumiko-direction/specs/global-navigation/spec.md:46–55`.
- **Resolved.** D58, the M2 exit criterion and change 9 agree on one launch gate for the destination surface, including folder rows and Scratch. `openspec/changes/document-kumiko-direction/design.md:675`; `openspec/roadmap.md:22,40`.
- **Deferred to change 9 by owner decision.** D58 and the roadmap agree that a launch without an explicit host outcome stays unknown, keeps its surface awake and offers no second launch. Change 9 owns how the host retains and reports that outcome. `openspec/changes/document-kumiko-direction/design.md:671,675`; `openspec/roadmap.md:22,40`.

### Critical (blocking)

None.

### Moderate

- **The general frame still puts the containing checkout's surface in view.** D57 says the visible surface belongs to the selected checkout, and the frame requirement assigns both the centre and right panel to that checkout. A folder row is not a checkout and has its own tabs, Files and Sessions. Make the selected row the owner of the visible surface in both general rules, and reserve the containing checkout for Git context. `openspec/changes/document-kumiko-direction/design.md:649,661–662`; `openspec/changes/document-kumiko-direction/specs/workbench-layout/spec.md:9–14,458–459,479–488`.
- **The migration split rule still groups panes by checkout, not by destination surface.** D56 and roadmap change 8 say to split a mixed tab into one tab per checkout. They also say that a saved repository root and a saved subfolder in that repository become separate surfaces. For an old tab with panes bound to both, splitting by Git checkout puts the panes together even though their new surfaces differ. Specify one resulting tab per destination surface and cover a mixed tab containing both root-bound and subfolder-bound panes. `openspec/changes/document-kumiko-direction/design.md:649–651`; `openspec/roadmap.md:21,39`; `openspec/changes/document-kumiko-direction/specs/workbench-layout/spec.md:465–468`.

### Suggestions

- Include the agent in each Direction B conversation button's accessible name. The visible parent row names the agent, but the conversation buttons are siblings of that row and contain only the chat title and time. `design/ux-pass-2026-11/_src/b.html:109`.

## Verdict

The round 77 fixes are in place, and the launch rule is consistent. Align the general frame and migration split rules with the folder row's independent surface.

VERDICT: REVISE  
CHANGES_APPLIED: n/a