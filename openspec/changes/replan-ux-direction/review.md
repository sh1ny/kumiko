# Review

## Metadata

- Round: 23
- Prior round: Round 22, REVISE
- Reviewed: `replan-ux-direction` on `feat/replan-ux-direction`, revision `9d5b89d`. Static review. No smoke checks or browser walks were run.

## Findings

**Round 22 follow-up**

- **First-launch session start remains resolved.** A coding session in a checkout requires a folder the user opened or selected, and the user starts the session. Chats outside a project and personal agents need no folder. (`openspec/changes/document-kumiko-direction/specs/collaboration-deployment/spec.md:20–25`; `openspec/changes/document-kumiko-direction/design.md:485–488`)
- **Branch checks without a PR are partially resolved.** The M2 exit criterion now names a fake-GitHub fixture with failing checks and no PR. It places that assertion under the row and header checks, without explicitly requiring the Changes panel to show the failure for the same fixture. Name all three displays so a PR-gated Changes panel cannot pass. The mockup smoke check already asserts the header and Changes panel. (`openspec/roadmap.md:24,42`; `design/ux-pass-2026-11/_src/smoke.mjs:935–939`)
- **The A and B Tasks wake paths are fixed; smoke coverage is partial.** A's Tasks overlay remains usable and closes back to the wake. The smoke check now clicks B's rendered Tasks card, but it checks for the absence of **Start shell**, not the absence of the normal right panel. It then calls `K.finishWake` directly and checks the active tab ID, not the rendered Tasks view. Advance the fake clock, click **Open project**, and assert that the right panel was absent during wake and that the Tasks table appears afterward. (`design/ux-pass-2026-11/_src/a.html:125–132`; `design/ux-pass-2026-11/_src/b.html:96,116–120,154–164`; `design/ux-pass-2026-11/_src/kit.js:472`; `design/ux-pass-2026-11/_src/smoke.mjs:940–949`)
- **Drawer close-button focus remains resolved.** The named button returns focus to the agent's mark, and the smoke check activates that button from focus. (`design/ux-pass-2026-11/_src/final.html:339–345`; `design/ux-pass-2026-11/_src/smoke.mjs:950–956`)
- **Markdown update before turn completion remains resolved.** D60 and the M2 exit criterion require the paragraph to update when its link reference definition arrives during the turn. Final-render parity is a separate assertion. (`openspec/changes/document-kumiko-direction/design.md:699–702`; `openspec/roadmap.md:19`)
- **Git status in the wake sequence remains resolved.** Change 9 owns wake; change 11 adds its Git status step and ships the row and header Git indicators. Change 11 now explicitly names change 9 as a prerequisite for that step. (`openspec/changes/document-kumiko-direction/design.md:663,679`; `openspec/roadmap.md:39–42`)
- **The B and C navigation bypasses are resolved.** Shared initialization puts a sleeping checkout into wake for a Projects Tasks fragment on B and C. Shared navigation checks the effective destination when B's rail changes only the mode. The smoke check covers those paths and preserves A's Tasks overlay. (`design/ux-pass-2026-11/_src/kit.js:652,720–724`; `design/ux-pass-2026-11/_src/b.html:84,163`; `design/ux-pass-2026-11/_src/c.html:142`; `design/ux-pass-2026-11/_src/smoke.mjs:957–963`)
- **Open in Agents focus is resolved in the final mockup.** The drawer action selects the agent's first chat and focuses its tab. The smoke check starts with focus on **Open in Agents** and asserts the handoff. (`design/ux-pass-2026-11/_src/final.html:157,339–345,369–372`; `design/ux-pass-2026-11/_src/smoke.mjs:964–969`)

### Critical (blocking)

None.

### Moderate

- **The final mockup hides failing checks on sleeping rows.** [INFERENCE] `mythspine` starts asleep with a failing check, but `statusInline` returns only the moon and sleep duration. D57 and the M2 exit criterion put the failing-check indicator on each checkout's row so it is visible without opening the checkout. Keep the existing check indicator on the dimmed row; this does not require refreshing Git during sleep. (`design/ux-pass-2026-11/_src/kit.js:65`; `design/ux-pass-2026-11/_src/final.html:235–239`; `openspec/changes/document-kumiko-direction/design.md:663,679`; `openspec/roadmap.md:24,42`)
- **Escape closes Tasks behind the open agent drawer.** [INFERENCE] In Projects, open Tasks and then use an agent mark to open its drawer. The drawer makes Tasks inert, but the Escape handler closes Tasks and leaves the drawer open. Close the drawer first, return focus to its mark, and leave Tasks open. (`design/ux-pass-2026-11/_src/final.html:253–258,339–345,400–407`; `design/ux-pass-2026-11/_src/kit.js:727–732`)

### Suggestions

- **Make Reviewing match its displayed query.** [INFERENCE] Issue `#26` appears under Reviewing because its state is `Review`, even though it lacks the `review` label named in the query. The PR filter likewise uses merge state rather than whether the viewer was asked to review. Use sample data that matches the displayed predicates, as Mine now does for issues. (`design/ux-pass-2026-11/_src/kit.js:115,121,539–559`; `design/ux-pass-2026-11/_src/smoke.mjs:970–974`)

## Verdict

FULL and `skip_specs: true` remain appropriate. Keep the owner's change 11 split. Correct the final mockup's sleeping-row status and Escape behavior, and make the no-PR and Direction B wake assertions explicit. None requires a new scope decision.

VERDICT: REVISE  
CHANGES_APPLIED: n/a