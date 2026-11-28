# Review

## Metadata

- Round: 42
- Prior round: Round 41, REVISE
- Reviewed: `replan-ux-direction` on `feat/replan-ux-direction`, revision `7e24e8e`. Static review. The 168 passing smoke checks were reported, not rerun.

## Findings

**Round 41 follow-up**

- **Partially resolved. The sleep UI now branches on whether the view unloaded, but D58's commit-point rule still contradicts it.** The UI rule and roadmap now say that a queued selection opens the still-loaded surface with the confirmed shell outcomes and no wake steps if agent work starts after admission. Both call for a deterministic test of that race. D58's commit-point paragraph still says a queued selection goes through wake whenever the close goes ahead. It also says to wait for the host's answer, although admission can arrive before the final shell outcome. Make the commit-point paragraph refer to the final view outcome, not admission alone. `openspec/changes/document-kumiko-direction/design.md:674–675,678`; `openspec/roadmap.md:22,40`.
- **Partially resolved. The folded-worktree request is answerable from Needs you, but the row and inbox still have separate sources of truth.** The smoke check adds a worktree request, denies it from Needs you, and withdraws a second by closing its chat. Both paths leave the main checkout's request alone. The fixture still has to append to `REQS` **and** set `st.need`. The folded badge reads `st.need`, and `openReqs()` hides an otherwise pending record when that counter is zero. [INFERENCE] Adding a request record alone leaves it invisible in the row, bell and inbox. Derive the final mockup's checkout counts, bell and inbox from pending records, and have the smoke fixture add only a record. `design/ux-pass-2026-11/_src/kit.js:306,669–676`; `design/ux-pass-2026-11/_src/final.html:235–241,269–273,357–359`; `design/ux-pass-2026-11/_src/smoke.mjs:1311–1320`.
- **Resolved for the reported inbox-tab case.** The Agents-mode chat key no longer includes `agentTab` when an agent is selected. The smoke check changes the inbox to Permissions, reopens Mori's chat and checks that its offset is restored. `design/ux-pass-2026-11/_src/kit.js:642`; `design/ux-pass-2026-11/final.html:1016`; `design/ux-pass-2026-11/_src/smoke.mjs:1325–1329`.
- **Previously resolved findings stay resolved.** First launch makes **Connect to team server** conditional on M4. The Direction A and C smoke check still exercises the rendered answer and checks that it removes the exact request without opening the chat. `openspec/changes/document-kumiko-direction/specs/collaboration-deployment/spec.md:20–25`; `design/ux-pass-2026-11/_src/smoke.mjs:1304–1310`.

### Critical (blocking)

None.

### Moderate

None beyond the unresolved round 41 findings above.

### Suggestions

- **Keep the drawer chat's scroll position when the checkout behind it changes.** The drawer renders the same agent chat after a checkout switch, but outside Agents mode its scroll key includes the underlying checkout and active tab. [INFERENCE] Scrolling Mori's drawer and then selecting another awake checkout resets the position of the chat that stayed open. Key the drawer offset by agent and chat, with a separate drawer key if needed. `design/ux-pass-2026-11/_src/final.html:149–165,339–344`; `design/ux-pass-2026-11/_src/kit.js:595,642,681–686`.
- **Distinguish freeform work from the Tasks Start action in the parked execution spec.** The parked requirement defaults task execution to the selected checkout. D63's **Start** instead asks for the task project's main checkout or a new worktree. State that the selected-checkout default applies to work requested in an existing chat, so it cannot be read as a third option in the Tasks chooser. `openspec/changes/document-kumiko-direction/specs/execution-workspaces/spec.md:9–18`; `openspec/changes/document-kumiko-direction/design.md:72–75,722–725`.

## Verdict

Make D58's commit-point rule use the final unload outcome, and make pending request records the source for all three permission indicators. The settled change 11 Git indicators and M3 folder Start decisions remain unchanged.

VERDICT: REVISE  
CHANGES_APPLIED: n/a