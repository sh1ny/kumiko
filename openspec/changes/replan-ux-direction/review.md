# Review

## Metadata

- Round: 90
- Prior round: Round 89, REVISE
- Reviewed: `replan-ux-direction` on `feat/replan-ux-direction`, revision `8e281b0`. Static review. The reported 234 smoke checks and browser checks were not rerun.

## Findings

**Round 89 follow-up**

- **Resolved. Sessions history is scoped to the original checkout or folder row.** The parked requirement excludes projectless chats from Sessions and places their history in Agents mode with M3. `openspec/changes/document-kumiko-direction/specs/agent-sessions/spec.md:72-81`; `openspec/roadmap.md:42,49`.
- **Resolved. Direction B's agent and conversation rows close the drawer.** Both handlers clear `peek`. The smoke check covers selecting another agent with the drawer open. `design/ux-pass-2026-11/_src/b.html:111`; `design/ux-pass-2026-11/_src/smoke.mjs:461-466`.
- **Resolved. D58's host-loss outcomes agree with the roadmap.** A pane stays *Unknown* without its own result. An explicit unresolved-cleanup result changes the pane's status without offering *Start shell*; a confirmed stop offers it. How the host retains and reports outcomes remains **deferred to change 9 by owner decision**. `openspec/changes/document-kumiko-direction/design.md:671,675-676`; `openspec/roadmap.md:22,40`.
- **Resolved. The index distinguishes retained layouts from interaction fixes.** It no longer describes the first-pass directions as unchanged. `design/ux-pass-2026-11/_src/index.html:77,133`.

### Critical (blocking)

None.

### Moderate

- **The parked draft-attachment requirement still puts a projectless chat in Personal.** D39 and *Ask agent prepares a destination-bound draft* require the composer to identify a project/workspace or Personal context. D56 tells readers to substitute Scratch for projectless Personal work, but D57 excludes chats from Scratch. Name the checkout or folder row for a coding chat and the personal agent and conversation in Agents mode for a projectless chat. Keep the explicit recipient and Send requirements. `openspec/changes/document-kumiko-direction/design.md:464-465,654,665`; `openspec/changes/document-kumiko-direction/specs/agent-sessions/spec.md:106-111`.
- **Direction B's Needs you row still opens the inbox behind the drawer.** [INFERENCE] In Agents mode, select a chat, open a crew drawer, then select **Needs you** in the left pane. The handler clears `agent` but leaves `peek` set, so the inbox renders inert and its answer buttons are unreachable until the drawer closes. Clear `peek` on that row too. `design/ux-pass-2026-11/_src/b.html:110-111,134-136,148-153,168`; `design/ux-pass-2026-11/_src/kit.js:652`.

### Suggestions

- **Update the change's own artifact descriptions.** The proposal's impact list omits the amended `agent-sessions` spec. The design's failure table still says a missing kit marker leaves a page without the kit, but `build.mjs` now reports the template and marker and exits before writing that page. `openspec/changes/replan-ux-direction/proposal.md:34-36`; `openspec/changes/replan-ux-direction/design.md:232`; `design/ux-pass-2026-11/_src/build.mjs:11-17`.

## Verdict

Correct the projectless draft destination and make Direction B's Needs you inbox usable on selection. Neither fix changes the scope of change 9, change 11's Git indicators, or M3 folder Start.

VERDICT: REVISE  
CHANGES_APPLIED: n/a