# Review

## Metadata

- Round: 89
- Prior round: Round 88, REVISE
- Reviewed: `replan-ux-direction` on `feat/replan-ux-direction`, revision `64dba29`. Static review. The reported 233 smoke checks and browser checks were not rerun.

## Findings

**Round 88 follow-up**

- **Resolved. Saved subfolders migrate as folder rows.** D56, the M2 exit criterion and change 8 now keep the root as a checkout and the saved subfolder as a folder row, each with its own surface and pane bindings. Change 8 owns storage. `openspec/changes/document-kumiko-direction/design.md:649-651`; `openspec/roadmap.md:21,39`; `openspec/changes/document-kumiko-direction/specs/workbench-layout/spec.md:488-491`.
- **Resolved. Final shows the checkout path only in Projects.** The status bar omits it in Agents and Planning, and the smoke check covers all three modes. `design/ux-pass-2026-11/_src/final.html:410`; `design/ux-pass-2026-11/_src/smoke.mjs:457-460`.
- **Resolved. Direction A's Tasks close button returns focus to the Tasks link.** The button and Escape both use `tasksBack`; the smoke checks cover both. `design/ux-pass-2026-11/_src/a.html:72,133`; `design/ux-pass-2026-11/_src/kit.js:643-646,731`; `design/ux-pass-2026-11/_src/smoke.mjs:430-432,452-453`.
- **Resolved. The smoke check covers a drawer opened after the scroll is scheduled.** It opens the drawer before flushing the callback. A separate check covers a drawer already open at launch. `design/ux-pass-2026-11/_src/kit.js:724`; `design/ux-pass-2026-11/_src/smoke.mjs:444-454`.
- **Still resolved.** Mode-specific fragment fields stay in their own mode, the fragment diagram distinguishes options from destinations, title search treats colons literally, and a background wake preserves the Tasks draft and focus. Layout restoration stays owner-local. The first-launch and checkout-reuse rules still agree. `design/ux-pass-2026-11/_src/smoke.mjs:379-389,409-422,435-439`; `openspec/changes/replan-ux-direction/design.md:198-208`; `openspec/changes/document-kumiko-direction/specs/workbench-layout/spec.md:503-509,539-548,566-575`; `openspec/roadmap.md:39`.
- **Deferred to change 9 by owner decision.** D58 and the roadmap agree on the launch rule: without an explicit host outcome for the launch ID, the pane stays *Unknown*, the surface stays awake and no second launch is offered. Change 9 owns how the host keeps and reports that outcome. `openspec/changes/document-kumiko-direction/design.md:671,675`; `openspec/roadmap.md:22,40`.

### Critical (blocking)

None.

### Moderate

- **The parked Sessions requirement still puts projectless chats in Personal.** It requires listing and reopening them through the right-side Sessions history in their Personal context. D56 tells readers to substitute Scratch for projectless Personal work, but D57 reserves Scratch for terminals and notes and puts projectless chats in Agents mode. Mark the old Personal history placement superseded. Keep checkout-bound history in Sessions and leave personal-agent history placement to M3 within Agents mode. `openspec/changes/document-kumiko-direction/specs/agent-sessions/spec.md:72-81`; `openspec/changes/document-kumiko-direction/design.md:654,665,689`.
- **Direction B can open an agent chat behind another agent's drawer.** [INFERENCE] In Agents mode, open Mori from the crew rail, then select Tobi in the left pane. The row changes the selected agent but leaves `peek` set, so Mori's drawer remains visible and Tobi's chat is inert. Clear the drawer when the user selects an agent or conversation from the left pane, as the pinned Tasks card now does. `design/ux-pass-2026-11/_src/b.html:90,111,118-121,134,168`.

### Suggestions

- **For change 9: align D58's host-loss wording with its per-pane outcome rule.** The paragraph first says a pane stays *Unknown* until the host reports its unit gone, then says an explicit unresolved-cleanup result changes it to *Could not confirm this shell stopped*. The roadmap uses the second rule. Say that an explicit outcome for that pane ends *Unknown*, and only a confirmed stop offers *Start shell*. This is a wording correction, not a launch bookkeeping decision. `openspec/changes/document-kumiko-direction/design.md:675-676`; `openspec/roadmap.md:40`.
- **Remove “kept unchanged” from the first-pass directions.** The index now distinguishes the rejected layouts from Final, but still says the earlier pages are unchanged. Their layouts were retained; their interactions were fixed. `design/ux-pass-2026-11/_src/index.html:77,133`; `design/ux-pass-2026-11/_src/a.html:133`; `design/ux-pass-2026-11/_src/b.html:118-121`.

## Verdict

Clarify where projectless chat history belongs and make Direction B's agent selection open the chat it names. Neither fix reopens the decisions on change 11's Git indicators, M3 folder Start or change 9's launch bookkeeping.

VERDICT: REVISE  
CHANGES_APPLIED: n/a