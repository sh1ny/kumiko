# Review

## Metadata

- Round: 22
- Prior round: Round 21, REVISE
- Reviewed: `replan-ux-direction` on `feat/replan-ux-direction`, revision `40eafd5`. Static review. No smoke checks or browser walks were run.

## Findings

**Round 21 follow-up**

- **First-launch session start: resolved.** The requirement and D41 make a user-selected folder a prerequisite for a coding session in a checkout. The user still starts the session. Chats outside projects and personal agents need no folder. (`openspec/changes/document-kumiko-direction/specs/collaboration-deployment/spec.md:20–25`; `openspec/changes/document-kumiko-direction/design.md:485–488`)
- **Branch checks without a PR: partially resolved.** The final header and Changes panel show the failing check, the mockup smoke check covers both, and change 11 specifies the behavior. The M2 fake-GitHub exit check still does not require a branch with failing checks and no PR. Add that fixture and assert both displays so a PR-gated implementation cannot pass. (`design/ux-pass-2026-11/_src/final.html:324–333`; `design/ux-pass-2026-11/_src/kit.js:521–523`; `design/ux-pass-2026-11/_src/smoke.mjs:935–939`; `openspec/roadmap.md:24,42`)
- **Tasks bypassing wake in A and B: partially resolved.** The shared gate covers A's Tasks close and B's pinned Tasks handler. The smoke check clicks A's controls but calls `K.go` directly for B. Click B's rendered Tasks card and check that the wake card stays up and the normal right panel stays hidden. A separate deep-link bypass remains below. (`design/ux-pass-2026-11/_src/a.html:125–132`; `design/ux-pass-2026-11/_src/b.html:96,116–120,154–159`; `design/ux-pass-2026-11/_src/kit.js:652`; `design/ux-pass-2026-11/_src/smoke.mjs:940–948`)
- **Drawer close-button focus: resolved.** The button has an accessible name and returns focus to the agent's mark. The smoke check focuses and activates the close button itself. (`design/ux-pass-2026-11/_src/final.html:339–345`; `design/ux-pass-2026-11/_src/smoke.mjs:949–954`)
- **Markdown update before turn completion: resolved.** The M2 exit criterion and D60 require the paragraph to update when its later link reference definition arrives, before the turn ends. Final-render parity remains a separate assertion. (`openspec/roadmap.md:19`; `openspec/changes/document-kumiko-direction/design.md:699–702`)
- **Git status in the wake sequence: resolved.** D58 and roadmap changes 9 and 11 place the Git status step in change 11. The owner's split for the row and header indicators also holds. (`openspec/changes/document-kumiko-direction/design.md:663,679`; `openspec/roadmap.md:39–42`)

### Critical (blocking)

None.

### Moderate

- **B and C still expose a sleeping checkout through navigation.** [INFERENCE] With `#co=mythspine&view=tasks`, shared initialization preserves `view: 'tasks'` and starts a wake timer. Neither page renders a Projects Tasks overlay for that state, so both fall through to the normal checkout and right panel. B also bypasses the gate when the user selects Projects from `#mode=agents&co=mythspine`: the rail changes `mode` without passing `view`, while `K.go` gates only an explicit `view: 'surface'`. Gate the effective destination on both initialization and navigation. Keep A and the final mockup's Tasks overlays usable during wake. (`design/ux-pass-2026-11/_src/kit.js:652,703–724`; `design/ux-pass-2026-11/_src/b.html:84,154–159`; `design/ux-pass-2026-11/_src/c.html:130–140`)
- **Open in Agents drops keyboard focus.** [INFERENCE] Activating the drawer button opens the correct agent chat, but the repaint removes the button and `refocus` finds no matching control. Focus the active chat tab in Agents, as Resume does for a checkout chat. Cover the handoff from the focused drawer button. (`design/ux-pass-2026-11/_src/final.html:149–165,339–345,369–372`; `design/ux-pass-2026-11/_src/kit.js:643–647,653–666,690`)

### Suggestions

- **List change 9 as a prerequisite for change 11's wake integration.** The order already puts `surface-sleep` first, but change 11 lists only change 8 as a prerequisite even though its Git status step extends change 9's wake sequence. (`openspec/roadmap.md:40,42`)

## Verdict

FULL and `skip_specs: true` remain appropriate. Keep the owner's change 11 split. Close the remaining wake paths and focus gap, and make the no-PR check an explicit verification case. None requires a new scope decision.

VERDICT: REVISE  
CHANGES_APPLIED: n/a