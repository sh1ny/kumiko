# Review

## Metadata

- Round: 44
- Prior round: Round 43, REVISE
- Reviewed: `replan-ux-direction` on `feat/replan-ux-direction`, revision `7f94c77`. Static review. The 170 passing smoke checks were reported, not rerun.

## Findings

**Round 43 follow-up**

- **Resolved: D58 follows the view’s outcome after admission.** A selection queued during shell close runs the wake steps only if the view unloaded. If agent work kept it loaded, the selection opens that view with the confirmed shell outcomes. `openspec/changes/document-kumiko-direction/design.md:673–674,678`; `openspec/roadmap.md:40`.
- **Still resolved: pending request records drive the folded badge, bell and inbox.** Adding a worktree request record updates all three. Answering it or closing its chat retires that record without clearing the main checkout’s request. `design/ux-pass-2026-11/_src/kit.js:306,668–676`; `design/ux-pass-2026-11/_src/final.html:241,269–273,357–359,406`; `design/ux-pass-2026-11/_src/smoke.mjs:1311–1322`.
- **Still resolved: agent chat scroll, M4 onboarding and inline answers.** An open agent chat’s scroll key ignores the inbox tab; **Connect to team server** remains gated on M4; and the A/C check answers the exact rendered request without opening the chat. `design/ux-pass-2026-11/_src/kit.js:642`; `design/ux-pass-2026-11/_src/smoke.mjs:1304–1310,1332–1337`; `openspec/changes/document-kumiko-direction/specs/collaboration-deployment/spec.md:20–25`.
- **Resolved: the drawer’s scroll key no longer depends on the covered checkout.** The key uses the drawer agent and chat identity, not the covered view or active tab. The revised check switches between checkouts with different active tabs. `design/ux-pass-2026-11/_src/kit.js:589–595,642,663`; `design/ux-pass-2026-11/_src/smoke.mjs:1326–1331`.
- **Still resolved: existing-chat execution and Tasks Start are separate.** The parked spec gives existing chats their own execution default and excludes the selected checkout as a third Git chooser option. The proposal lists `execution-workspaces` among the amended parked specs. `openspec/changes/document-kumiko-direction/specs/execution-workspaces/spec.md:9–18`; `openspec/changes/replan-ux-direction/proposal.md:36`.
- **Resolved: folder-task Start bypasses the Git chooser.** The parked spec now limits the chooser to Git projects and adds a direct-open scenario for M3 folder tasks. The smoke check also verifies that Start opens the folder chat without a dialog. `openspec/changes/document-kumiko-direction/specs/execution-workspaces/spec.md:9–18`; `design/ux-pass-2026-11/_src/smoke.mjs:1086–1097`.
- **Resolved: a multi-project plan’s local task names its execution project.** D63 assigns the plan’s sole project or requires the user to pick a listed project at task creation. Start uses that assignment, and change 14 cites it. `openspec/changes/document-kumiko-direction/design.md:722–725`; `openspec/roadmap.md:45`.
- **Resolved: the smoke check reads the rendered bell badge.** It checks the increment on arrival and the return to baseline after an answer and after cancellation by chat close. `design/ux-pass-2026-11/_src/smoke.mjs:1311–1322`.

### Critical (blocking)

None.

### Moderate

- **D58 does not protect a reopened view when admission was confirmed but a shell result timed out.** The no-answer path lets the user reopen the saved layout. It explicitly keeps that view loaded when *admission* arrives late, but not when admission was already confirmed and only the last *shell result* arrives late. [INFERENCE] The normal admission rule can still unload the reopened view in the latter case, after the user has resumed editing. Apply the same rule to both paths: once the user reopens the layout after the deadline, late results settle only the named shell panes. Test confirmed admission → result timeout → reopen and edit → late result. `openspec/changes/document-kumiko-direction/design.md:673–678`; `openspec/roadmap.md:40`.
- **The Start chooser checks checkout IDs, not branch or folder names, for collisions.** The repeat-Start check passes because both new checkout IDs come from the same slug. The existing `kumiko-git` fixture uses a different ID from its branch and folder slug, `workspace-git-panel`. [INFERENCE] Starting a Kumiko task titled “Workspace Git panel” would preview `feat/workspace-git-panel` and create a second mock surface with the existing branch and folder path. Pick an unused branch and folder name within the target project, and test a collision with a pre-existing checkout whose ID does not match its slug. `design/ux-pass-2026-11/_src/kit.js:58–70`; `design/ux-pass-2026-11/_src/final.html:183–210`; `design/ux-pass-2026-11/_src/smoke.mjs:1354–1361`.

### Suggestions

- Add a Start fixture for a local task assigned to the **second** project in a multi-project plan. Check that Start targets the assigned project and that Resume returns to the resulting chat. The current folder and Git local-task checks use single-project plans. `openspec/changes/document-kumiko-direction/design.md:725`; `design/ux-pass-2026-11/_src/smoke.mjs:1086–1097,1213–1223`.

## Verdict

Specify what a late shell result can change after the user reopens a timed-out surface, and make the Start preview account for existing branches and worktree folders. The settled change 11 Git indicators and M3 folder Start decisions remain unchanged.

VERDICT: REVISE  
CHANGES_APPLIED: n/a