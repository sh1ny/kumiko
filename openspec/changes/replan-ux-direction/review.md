# Review

## Metadata

- Round: 60
- Prior round: Round 59, REVISE
- Reviewed: `replan-ux-direction` on `feat/replan-ux-direction`, revision `c42c831`. Static review. The 200 passing smoke checks and the browser focus check at 2125 px were reported, not rerun.

## Findings

**Round 59 follow-up**

- **Resolved in the design: launch ID durability.** D58 requires the host to write the launch ID into the durable pending row before spawning. The planned crash test checks that reconciliation returns the ID to the pane that never received its open reply. Roadmap change 9 carries both requirements. `openspec/changes/document-kumiko-direction/design.md:675–677`; `openspec/roadmap.md:40`.
- **Resolved in the design: pin after admission.** The admitted shells still close, but an idle settlement cannot unload the view while it is pinned. The planned test pins the hidden checkout after admission and delivers settlement before the deadline. `openspec/changes/document-kumiko-direction/design.md:674,677`; `openspec/roadmap.md:40`.
- **Resolved in the mockup: Final’s Scratch panel focus.** Hide moves focus to **Panel**. Reopen finds the visible Hide control instead of the CSS-hidden strip control at desktop width. The reported browser check covers Scratch and a Git project at 2125 px. `design/ux-pass-2026-11/_src/final.html:75–88,379–390`; `design/ux-pass-2026-11/_src/kit.js:644–647`; `openspec/changes/replan-ux-direction/tasks.md:10`.
- **Resolved in the mockup: Direction C’s question control.** The question and inline answer are separate native buttons. The smoke check opens Mori’s Home chat from Weekly plan by activating the question handler. `design/ux-pass-2026-11/_src/c.html:69–80`; `design/ux-pass-2026-11/_src/smoke.mjs:1521–1525`.

### Critical (blocking)

None.

### Moderate

- **D58 does not say whether a pending selection counts as visible at settlement.** The new rule permits unload only while the checkout is hidden. The commit-point rule displays *Going to sleep* while a selection waits, and the existing test expects an idle settlement to unload a checkout selected during termination. [INFERENCE] An implementation that treats the selected row as visible will skip the unload and wake that the test expects. State whether the placeholder counts as visibility and use that definition in D58 and both roadmap descriptions. Keep the admitted shell close and the pin exception unchanged. `openspec/changes/document-kumiko-direction/design.md:674–675,678`; `openspec/roadmap.md:22,40`.
- **Direction C’s third and later Needs you items are not reachable through the inbox by keyboard.** The compact list renders only two items, and its `N more` expander is a clickable `div`. The smoke check for additional requests sets `inboxOpen` directly, so it misses that barrier. Make the expander a button and check that keyboard activation exposes the next question and its answer. `design/ux-pass-2026-11/_src/c.html:69–80`; `design/ux-pass-2026-11/_src/smoke.mjs:1496–1503`.

### Suggestions

- Check Final’s current focus handoff in a browser below 1440 px as well. The stub has no layout or `offsetParent` behavior, and the Scratch column check invokes a strip control that the browser hides with the panel. Use the visible strip control to hide, then **Panel** to reopen, and assert focus in both directions. `design/ux-pass-2026-11/_src/smoke.mjs:55–56,1083–1087,1526–1537`; `design/ux-pass-2026-11/_src/final.html:79–88`.

## Verdict

Clarify which view state controls D58 settlement when a selection is pending, and make Direction C’s inbox expander keyboard reachable. The settled change 11 Git indicators and M3 folder Start decisions remain unchanged.

VERDICT: REVISE  
CHANGES_APPLIED: n/a