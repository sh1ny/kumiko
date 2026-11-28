# Review

## Metadata

- Round: 94
- Prior round: Round 93, REVISE
- Reviewed: `replan-ux-direction` on `feat/replan-ux-direction`, revision `4ddfdbc`. Static review. The reported 244 smoke checks and browser checks were not rerun.

## Findings

**Round 93 follow-up**

- **Resolved. Direction C's Tasks quick link opens the selected plan.** In Planning, the link takes its target from the selected plan rather than the last Projects checkout. The Tasks view uses that plan's listed repositories. `design/ux-pass-2026-11/_src/c.html:82-83,116`.
- **Resolved. Direction A's Open plan focuses the plan row.** The menu action switches to Planning, then explicitly focuses the selected plan's row. `design/ux-pass-2026-11/_src/a.html:97,121`; `design/ux-pass-2026-11/_src/smoke.mjs:1022-1027`.
- **Resolved. Direction A's Panel button no longer covers New tab.** Panel is a nonshrinking sibling of the scrolling tab strip, not an overlay. `design/ux-pass-2026-11/_src/a.html:51,136`.
- **Resolved. The comparison table states D64's plan rule.** One plan per project by default, and a plan may list several projects. `design/ux-pass-2026-11/_src/index.html:232`; `openspec/changes/document-kumiko-direction/design.md:729-732`.
- **Deferred to change 9 by owner decision.** D58 and the roadmap agree that an unanswered launch keeps the surface awake, leaves the pane Unknown and offers no second launch. After host loss, a shell with no result of its own offers Start shell only after confirmation that its own unit stopped. Change 9 owns how the host keeps and reports those outcomes. `openspec/changes/document-kumiko-direction/design.md:669-676`; `openspec/roadmap.md:22,40`.

Round 103 also adds a no-PR checks assertion for Direction B, opens its crew drawer through a crew mark before switching plans, and checks that widened Planning Tasks includes open GitHub records outside the plan and excludes closed records in both tabs. `design/ux-pass-2026-11/_src/b.html:123-130`; `design/ux-pass-2026-11/_src/smoke.mjs:1032-1035,1620-1635`.

### Critical (blocking)

None.

### Moderate

- **Direction A loses keyboard focus when reopening the right panel.** [INFERENCE] Hide panel transfers focus to Panel. Activating Panel removes that button, and the repaint cannot restore focus because no remaining control has its handler. Move focus to Hide panel after reopening, as Final does. `design/ux-pass-2026-11/_src/a.html:136`; `design/ux-pass-2026-11/_src/kit.js:534,644-647,654-665`; `design/ux-pass-2026-11/_src/final.html:381`.
- **Directions B and C show Tasks counts that disagree with the lists they open.** [INFERENCE] Blackgrid shows three items on B's pinned card and C's plan Tasks row, but the default Open view has two across Issues and Pull requests. Both counts include closed issue #141. Widening the list also leaves both counts scoped to Blackgrid. Count open records using the scope the list will open with, as Final does. `design/ux-pass-2026-11/_src/b.html:95-98`; `design/ux-pass-2026-11/_src/c.html:98-102,116`; `design/ux-pass-2026-11/_src/kit.js:112,124-128,539-543`; `design/ux-pass-2026-11/_src/final.html:243-251,314-315`.

### Suggestions

- **State the settled Tasks scopes in the comparison table.** Its recommendation retains “the selected project by default” without naming the exceptions. D63 defaults Planning to the selected plan and opens all projects directly from Agents, Scratch and folder projects without Git. `design/ux-pass-2026-11/_src/index.html:185`; `openspec/changes/document-kumiko-direction/design.md:723-725`.

## Verdict

Fix Direction A's panel focus and the Tasks counts in Directions B and C. The settled decisions on change 9, change 11's Git indicators and M3 folder Start stand.

VERDICT: REVISE  
CHANGES_APPLIED: n/a