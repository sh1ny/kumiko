# Review

## Metadata

- Round: 41
- Prior round: Round 40, REVISE
- Reviewed: `replan-ux-direction` on `feat/replan-ux-direction`, revision `3ce5fff`. Static review of the plan, parked specs, mockup sources, and built pages. The 166 passing smoke checks were reported, not rerun.

## Findings

**Round 40 follow-up**

- **Partially resolved. Folded worktrees now have a separate request badge.** The final mockup keeps the hidden-worktree count separate from the main checkout's count, and the M2 exit criterion calls for a folded-worktree case. The smoke check sets and clears `st.need` directly. It proves that the badge follows the count, but not that answering or withdrawing the request clears it. `openspec/roadmap.md:23`; `design/ux-pass-2026-11/_src/final.html:235–239,269–273`; `design/ux-pass-2026-11/final.html:1261–1265`; `design/ux-pass-2026-11/_src/smoke.mjs:1311–1315`.
- **Resolved for the reported sleep race.** D58 now separates the admitted shell close from unloading the view. If a named session starts a turn, permission request, or child agent before the last shell result, the shells still close and the view stays loaded. Change 9 calls for a deterministic test that holds the last shell result while a turn starts. The remaining conflict in the UI rules is below. `openspec/changes/document-kumiko-direction/design.md:674,678`; `openspec/roadmap.md:22,40`.
- **Resolved. First launch no longer requires an M4 control in M2.** Both the parked requirement and its configured-agent scenario make **Connect to team server** conditional on team support shipping. `openspec/changes/document-kumiko-direction/specs/collaboration-deployment/spec.md:20–25`; `openspec/roadmap.md:39,54`.
- **Resolved. The A/C smoke check exercises the answer.** It runs a rendered Tobi answer, models the parent card click if propagation is not stopped, and checks that the exact request disappears without opening the chat. `design/ux-pass-2026-11/_src/a.html:121`; `design/ux-pass-2026-11/_src/c.html:125`; `design/ux-pass-2026-11/_src/smoke.mjs:1304–1310`.

### Critical (blocking)

None.

### Moderate

- **The sleep UI still specifies two outcomes for the same admitted close.** D58 says post-admission agent work keeps the view loaded and awake. Its UI rule still says that once every shell has answered, the row dims with a moon and a queued selection runs the wake steps. [INFERENCE] If the user selects the checkout during termination and a named turn starts before the last result, one rule opens an awake surface and the other sends it through wake. Define one final unload outcome, and make the row and queued selection follow it. Test that selecting during this race opens the still-loaded surface with the confirmed shell outcomes and no wake sequence. `openspec/changes/document-kumiko-direction/design.md:674–675,678`; `openspec/roadmap.md:22,40`.
- **The final mockup can report a folded-worktree request that Needs you cannot show or answer.** The project row sums requests across its hidden worktrees, but the global count and project-chat inbox card read only `CHECKOUTS.kumiko.st.need`. `K.perm` also clears only that main-checkout request. [INFERENCE] With only the worktree request from the new fixture pending, the project row shows one request while the bell and inbox omit it. Give the mockup a worktree request backed by the same record in the row, bell, and inbox. Exercise an answer and a withdrawal, and check that neither clears a separate main-checkout request. `design/ux-pass-2026-11/_src/final.html:241,269–273,357–359`; `design/ux-pass-2026-11/_src/kit.js:676`; `design/ux-pass-2026-11/_src/smoke.mjs:1311–1315`.

### Suggestions

- **Keep agent-chat scroll independent of the inbox tab.** The chat scroll key includes `S.agentTab`, although opening the same chat from the left pane does not change or display that inbox tab. [INFERENCE] Scroll a Mori chat, visit Needs you → Permissions, then reopen the same chat. It uses a different key and loses its position. Key the chat by agent and chat, and use the inbox tab only for the inbox. `design/ux-pass-2026-11/_src/kit.js:642`; `design/ux-pass-2026-11/_src/final.html:302–305,346–348,370–374`.

## Verdict

Make the sleep UI agree with the post-admission rule, and make the folded-worktree badge count a request the user can answer from Needs you. The settled change 11 Git indicators and M3 folder Start decisions remain unchanged.

VERDICT: REVISE  
CHANGES_APPLIED: n/a