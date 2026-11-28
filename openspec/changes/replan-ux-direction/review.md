# Review

## Metadata

- Round: 26
- Prior round: Round 25, REVISE
- Reviewed: `replan-ux-direction` on `feat/replan-ux-direction`, revision `9f12fd4`. Static review. No smoke checks or browser walks run.

## Findings

**Round 25 follow-up**

- **Partially resolved. Direction B drawer dismissal.** The close button has an accessible name and returns focus to the crew button. Its check starts with focus inside the drawer. The Escape check still starts on the crew button, so ordinary repaint would preserve focus even without Escape's explicit `refocus`. Start the Escape check on the drawer's close button in both modes. (`design/ux-pass-2026-11/_src/b.html:131–136`; `design/ux-pass-2026-11/_src/kit.js:644–647,653–665,727–732`; `design/ux-pass-2026-11/_src/smoke.mjs:994–999,1006–1011`)
- **Resolved. Direction B's first Agents entry and OMP handoff.** The rail opens Needs you. The check enters through the rail and uses the rendered request to open the asking chat rather than the previously active Tasks tab. See Moderate for what happens on return to Agents. (`design/ux-pass-2026-11/_src/b.html:83–89,141–152`; `design/ux-pass-2026-11/_src/smoke.mjs:1000–1005`)
- **Resolved in behavior. Direction C's inline OMP approval.** **Allow** stops propagation before answering, so the enclosing card does not select Kumiko. The new check inspects the handler text without activating the button. See Suggestions. (`design/ux-pass-2026-11/_src/c.html:69–80`; `design/ux-pass-2026-11/_src/smoke.mjs:1012–1016`)
- **Resolved. Worktree fold focus.** The project-specific focus key survives both Hide and Show, and the check verifies focus after each repaint. (`design/ux-pass-2026-11/_src/final.html:268–275`; `design/ux-pass-2026-11/_src/smoke.mjs:1017–1021`)
- **Resolved. Folder project header.** The no-Git branch renders working-agent status, the needs-you count when nonzero, and the keep-awake control without rendering Git fields. (`design/ux-pass-2026-11/_src/final.html:324–333`)
- **Resolved. Sleeping-row Git freshness acceptance case.** Change 11 now requires changing the fake Git result while the checkout sleeps, retaining the old result on the row, and showing the new result on wake. The Git indicators and Git wake step remain in change 11. (`openspec/roadmap.md:39–42`)

### Critical (blocking)

None.

### Moderate

- **A repaint during Jump loses the reader's scroll position.** [INFERENCE] Jump sets `pinned` before the animation lands. A repaint, including the one at turn completion, then discards the current offset and replaces the scroll element. The new element starts a smooth scroll from the top rather than continuing from the reader's position. Preserve the current offset across a repaint while Jump is in flight. The new check exercises one tick on the original element and misses the remount. (`design/ux-pass-2026-11/_src/kit.js:350–356,365–380,660–665`; `design/ux-pass-2026-11/_src/smoke.mjs:1026–1030`)
- **Direction B forgets the selected agent on return to Agents.** The rail passes `agent:null` on every activation, not only on first entry. Open Kura, switch to Projects, and return to Agents: Needs you replaces Kura's chat. The index says each mode remembers its selection, and the final mockup already distinguishes first entry from return. Apply that distinction in B. (`design/ux-pass-2026-11/_src/b.html:83–89,102–106`; `design/ux-pass-2026-11/_src/index.html:166`; `design/ux-pass-2026-11/_src/final.html:143–157`)
- **Direction B's keep-awake pin applies to one checkout and cannot be unset.** The toast now names the project, but the handler sets `pinned` only on the selected checkout and never clears it. Pinning `kumiko-stream` leaves Kumiko main unpinned, and clicking again cannot unpin it. Use the project-wide toggle specified by D58 and check both directions across main and a worktree. (`design/ux-pass-2026-11/_src/b.html:121–129`; `design/ux-pass-2026-11/_src/kit.js:689`; `design/ux-pass-2026-11/_src/final.html:178–180,219–223`; `design/ux-pass-2026-11/_src/smoke.mjs:1032–1036`; `openspec/changes/document-kumiko-direction/design.md:672`)

### Suggestions

- Exercise Direction C's **Allow** with click propagation in a browser or a propagation-aware check. Verify that the request disappears and Blackgrid stays selected. A handler-prefix assertion cannot prove either outcome. (`design/ux-pass-2026-11/_src/c.html:69–80`; `design/ux-pass-2026-11/_src/smoke.mjs:1012–1016`)
- Give the folder-header check an active chat and a pending request. Its idle fixture would still pass if the positive working-agent and needs-you indicators were removed. (`design/ux-pass-2026-11/_src/final.html:129–131,324–327`; `design/ux-pass-2026-11/_src/smoke.mjs:1022–1025`)

## Verdict

FULL and `skip_specs: true` remain appropriate. Keep the owner's change 11 split. The remaining fixes concern the runnable reference and its checks. None needs a scope decision.

VERDICT: REVISE  
CHANGES_APPLIED: n/a