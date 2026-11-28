# Review

## Metadata

- Round: 91
- Prior round: Round 90, REVISE
- Reviewed: `replan-ux-direction` on `feat/replan-ux-direction`, revision `48ddfa2`. Static review. The reported 235 smoke checks and browser checks were not rerun.

## Findings

**Round 90 follow-up**

- **Resolved. Draft destinations are explicit.** D39 and the parked requirement and scenario name the checkout or folder row for a coding chat, or the personal agent and conversation in Agents mode for a chat outside a project. The recipient and explicit Send remain required. `openspec/changes/document-kumiko-direction/design.md:464-466`; `openspec/changes/document-kumiko-direction/specs/agent-sessions/spec.md:106-114`.
- **Resolved. Direction B's Needs you row closes the drawer.** The handler clears `peek` as well as `agent`, so the drawer no longer makes the inbox inert. The smoke check covers this path. `design/ux-pass-2026-11/_src/b.html:110-111,134,168`; `design/ux-pass-2026-11/_src/smoke.mjs:468-478`.
- **Resolved. The artifact descriptions match the change.** The proposal names all eight amended specs, including `agent-sessions`. The failure table says a missing include marker makes the build name the template and exit before writing that page, as `build.mjs` does. `openspec/changes/replan-ux-direction/proposal.md:34-36`; `openspec/changes/replan-ux-direction/design.md:232`; `design/ux-pass-2026-11/_src/build.mjs:11-17`.
- **D58 remains consistent with the roadmap; host bookkeeping is deferred to change 9 by owner decision.** An unanswered launch keeps the surface awake, and a shell without its own result stays *Unknown*. An explicit unresolved-cleanup result does not offer *Start shell*; a confirmed stop does. `openspec/changes/document-kumiko-direction/design.md:671,675-676`; `openspec/roadmap.md:22,40`.

### Critical (blocking)

None.

### Moderate

- **The legacy wording still mislabels notifications for projectless agent chats.** D17, D37 and the parked workbench spec identify notification sources by project or Personal context. D56 tells readers to substitute Scratch for projectless Personal work, but D57 puts projectless agent chats in Agents mode. Qualify D56's substitution and identify a projectless agent notification by its agent and conversation, not Scratch. `openspec/changes/document-kumiko-direction/design.md:210,443,654,665`; `openspec/changes/document-kumiko-direction/specs/workbench-layout/spec.md:51-56`.
- **Direction B leaves a newly selected plan behind the crew drawer.** [INFERENCE] In Planning, open a crew drawer and select another plan in the left pane. The row changes `plan` without clearing `peek`, so the new plan's controls remain inert until the drawer closes. Clear `peek` on plan selection, as the final mockup does. `design/ux-pass-2026-11/_src/b.html:90,115,134,168`; `design/ux-pass-2026-11/_src/final.html:313-321`.

### Suggestions

- **Name the M5 inbox correctly in task 1.3.** Needs you arrives in M2 change 10. M5 adds Needs attention and notifications. `openspec/changes/replan-ux-direction/tasks.md:16`; `openspec/roadmap.md:41,55`.

## Verdict

Correct the notification context and make Direction B's plan selection usable with the drawer open. Neither correction changes the scope of change 9, change 11's Git indicators, or M3 folder Start.

VERDICT: REVISE  
CHANGES_APPLIED: n/a