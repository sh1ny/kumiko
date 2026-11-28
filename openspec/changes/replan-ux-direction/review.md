# Review

## Metadata

- Round: 92
- Prior round: Round 91, REVISE
- Reviewed: `replan-ux-direction` on `feat/replan-ux-direction`, revision `91bfa50`. Static review. The reported 239 smoke checks and browser checks were not rerun.

## Findings

**Round 91 follow-up**

- **Resolved. Projectless agent notifications and history identify the agent and conversation.** D56 limits the legacy “Personal” substitution to projectless terminals and notes. It explicitly applies the agent-and-conversation rule to D17, D37 and the parked workbench spec. `openspec/changes/document-kumiko-direction/design.md:210,443,654,665`; `openspec/changes/document-kumiko-direction/specs/workbench-layout/spec.md:51-56`.
- **Resolved. Direction B plan selection closes the crew drawer.** Each plan row clears `peek`, so the selected plan is no longer covered by an inert centre pane. `design/ux-pass-2026-11/_src/b.html:114-116,134,168`.
- **Resolved. Task 1.3 names the M5 inbox.** M2 change 10 adds Needs you. M5 adds Needs attention and notifications on top of it. `openspec/changes/replan-ux-direction/tasks.md:16`; `openspec/roadmap.md:41,55`.
- **Deferred to change 9 by owner decision.** Host launch bookkeeping remains deferred. D58 and the roadmap agree on the visible rule: an unanswered launch keeps the surface awake, leaves its pane unknown and offers no second launch. After host loss, a shell needs its own confirmed stop before it offers Start shell. `openspec/changes/document-kumiko-direction/design.md:671,675-676`; `openspec/roadmap.md:22,40`.

### Critical (blocking)

None.

### Moderate

- **Direction B still drops keyboard focus when answering a personal agent from Needs you.** [INFERENCE] Activate Mori’s **Keep here** with the keyboard. `K.answer` removes the request and repaints, leaving no matching answer button to receive focus. Unlike Allow once and Deny in the same inbox, the personal-agent answer handler does not focus the heading. Apply the same focus rule to those answers, including when the last request clears. `design/ux-pass-2026-11/_src/b.html:150-152`; `design/ux-pass-2026-11/_src/kit.js:644-646,659-665,677-679`.

### Suggestions

- **Qualify the Scratch wording in the parked proposal.** Its updated frame summary says all “projectless work lives in Scratch,” and its first-launch bullet says to read Personal as Scratch without qualification. Limit both statements to projectless terminals and notes so a reader does not route personal-agent chats there. `openspec/changes/document-kumiko-direction/proposal.md:11,27`; `openspec/changes/document-kumiko-direction/design.md:654,664-665`.
- **Make the round 101 smoke checks exercise the behavior they name.** The Allow-or-Deny check only activates Allow. The plan-row check inspects handler text without opening a drawer or selecting a plan. The widened Tasks check compares two badges without inspecting the table records. Drive both answers and the open-drawer path, and check the widened open records across both table tabs. `design/ux-pass-2026-11/_src/smoke.mjs:1586-1599`.

## Verdict

Keep keyboard focus in Direction B’s Needs you inbox after personal-agent answers. No change to the owner’s decisions on change 9, change 11’s Git indicators, or M3 folder Start is needed.

VERDICT: REVISE  
CHANGES_APPLIED: n/a