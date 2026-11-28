# Review

## Metadata

- Round: 45
- Prior round: Round 44, REVISE
- Reviewed: `replan-ux-direction` on `feat/replan-ux-direction`, revision `1b753aa`. Static review. The 172 passing smoke checks were reported, not rerun.

## Findings

**Round 44 follow-up**

- **Resolved: D58 protects a reopened layout after either kind of timeout.** A late admission or a late shell result after confirmed admission affects only the named shells. Neither unloads the reopened view or touches its drafts. D58 specifies the confirmed-admission, timeout, reopen, edit, and late-result test; roadmap change 9 carries the same rule. `openspec/changes/document-kumiko-direction/design.md:677`; `openspec/roadmap.md:40`.
- **Resolved: Start checks checkout IDs, branch names, and worktree folder names.** The chooser skips the existing `kumiko-git` branch and folder even though its checkout ID differs. The smoke check verifies that the preview and created branch both use `feat/workspace-git-panel-2`. `design/ux-pass-2026-11/_src/kit.js:60,70`; `design/ux-pass-2026-11/_src/final.html:183–208`; `design/ux-pass-2026-11/_src/smoke.mjs:1363–1368`.
- **Partly resolved: Start on a task assigned to a plan's second project.** The check starts the task in Blackgrid and finds a Resume button targeting the new chat. It does not click Resume or verify that the chat becomes active. Switch to another tab before clicking Resume so the check catches a failure to reactivate the chat. `design/ux-pass-2026-11/_src/smoke.mjs:1370–1377`.

### Critical (blocking)

None.

### Moderate

- **The mockup still says “Waiting for approval” after the runtime withdraws the approval.** Withdrawing the sample OMP request retires its actionable card, but `K.withdrawReq` leaves the review tab's status unchanged. The new smoke check uses a worktree tab that was already `Running`, so it misses the stale label. Exercise withdrawal on the sample OMP chat and render the resulting runtime state without assuming every withdrawal returns to `Running`. `design/ux-pass-2026-11/_src/kit.js:190,306–310,440–445,676`; `design/ux-pass-2026-11/_src/smoke.mjs:1311–1322`; `openspec/specs/agent-sessions/spec.md:92–93,143–144`.
- **The final mockup still opens the retired Personal surface through a deep link.** `final.html#co=personal` passes the shared checkout validator. It loads the old Personal tabs, including Mori's chat, under a Scratch header and routes the right panel through the generic Changes, Files, and Sessions panel instead of Scratch's Files-only panel. D57 replaces Personal with Scratch and moves projectless chats to Agents. Reject `personal` in the final page while preserving Direction A's historical link. `design/ux-pass-2026-11/_src/kit.js:66,207–211,514–518,715–723`; `design/ux-pass-2026-11/_src/final.html:324–326,385–390,411–417`; `design/ux-pass-2026-11/_src/index.html:263`; `openspec/changes/document-kumiko-direction/design.md:658–665`.

### Suggestions

- Add the confirmed-admission, late-shell-result case to the M2 exit criterion. It still names only late admission after reopening; D58 and change 9 now distinguish the two paths. `openspec/roadmap.md:22,40`; `openspec/changes/document-kumiko-direction/design.md:677`.
- Test branch-only and folder-only collisions separately. The current fixture collides on both, so the check would pass if either comparison were removed. `design/ux-pass-2026-11/_src/kit.js:60`; `design/ux-pass-2026-11/_src/final.html:185`; `design/ux-pass-2026-11/_src/smoke.mjs:1363–1368`.

## Verdict

Fix the stale approval status and remove the retired Personal route from the final mockup. The round 44 sleep rule and worktree naming findings are resolved. The settled change 11 Git indicators and M3 folder Start decisions remain unchanged.

VERDICT: REVISE  
CHANGES_APPLIED: n/a