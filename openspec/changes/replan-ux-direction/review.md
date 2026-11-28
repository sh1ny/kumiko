# Review

## Metadata

- Round: 28
- Prior round: Round 27, REVISE
- Reviewed: `replan-ux-direction` on `feat/replan-ux-direction`, revision `af1384f`. Static review. The 133 passing smoke checks are reported evidence; no checks were rerun.

## Findings

**Round 27 follow-up**

- **Resolved. Shared wake pin label.** The button reads **Keep awake** when unpinned and **Let it sleep** when pinned. The smoke check clicks the rendered button and verifies the label change in all three directions. (`design/ux-pass-2026-11/_src/kit.js:462–472,689`; `design/ux-pass-2026-11/_src/smoke.mjs:1070–1075`)
- **Resolved. Tasks focus return.** The close button and Escape return focus to the Tasks quick link in Projects and Planning. The smoke checks cover both close paths and assert focus on the Projects button and Escape paths and the Planning Escape path. (`design/ux-pass-2026-11/_src/final.html:253–257,366–375`; `design/ux-pass-2026-11/_src/kit.js:727–731`; `design/ux-pass-2026-11/_src/smoke.mjs:306–313,1059–1069`)
- **Resolved. Folder Start walkthrough.** The index links to Lattice Notes' Planning Tasks. The smoke check clicks the rendered M3 local task, verifies that it opens a chat in the folder without a dialog, and checks that the row then offers **Resume**. The M2 and M3 roadmap entries, D63 and replan D7 agree on the split. (`design/ux-pass-2026-11/_src/index.html:98–102`; `design/ux-pass-2026-11/_src/smoke.mjs:1083–1092`; `openspec/roadmap.md:27,45,49`; `openspec/changes/document-kumiko-direction/design.md:725`; `openspec/changes/replan-ux-direction/design.md:83`)

### Critical (blocking)

None.

### Moderate

- **Widening Planning Tasks omits local tasks outside the selected plan.** [INFERENCE] Open Blackgrid's Planning Tasks and choose **Widen to all projects**. GitHub rows widen, but Lattice Notes' local task stays absent. `tasksView` computes the widened scope after `final.html` has already filtered the local rows to Blackgrid's projects. Apply the same effective scope to both sources. Check that widening reveals the local task and narrowing hides it again. (`design/ux-pass-2026-11/_src/final.html:128,375`; `design/ux-pass-2026-11/_src/kit.js:539–555`; `openspec/roadmap.md:49`; `openspec/changes/document-kumiko-direction/specs/workbench-layout/spec.md:121–127`)
- **Scratch's Files header sits beside the file list at desktop width.** [INFERENCE] At 1440 px and above, Scratch renders the Files tabs and file list as siblings in the horizontal `.right` flex container. Other checkouts wrap them in the vertical `.rp` container. Use the same wrapper for Scratch and check hide and reopen on both sides of the breakpoint. The smoke check verifies markup and handlers, not layout. (`design/ux-pass-2026-11/_src/final.html:59–61,74–87,381–388`; `design/ux-pass-2026-11/_src/kit.css:171–174`; `design/ux-pass-2026-11/_src/smoke.mjs:1–7,1076–1082`)

### Suggestions

- Restrict the generic `#start` shortcut to Git projects. It still accepts `#start=lattice-notes` and starts a chat titled **Right panel follows the selected project**, unrelated to the M3 local task. The index already links to the real folder walkthrough. (`design/ux-pass-2026-11/_src/kit.js:716`; `design/ux-pass-2026-11/_src/final.html:183–187,420`; `design/ux-pass-2026-11/_src/index.html:100–101`)
- List change 9 as a prerequisite for change 12's sleep integration. Change 12 currently names only change 8, but its editor recovery requirement extends the sleep transition built in change 9. (`openspec/roadmap.md:40,43`; `openspec/changes/document-kumiko-direction/design.md:672`)

## Verdict

FULL and `skip_specs: true` remain appropriate. Keep the owner's change 11 and M3 decisions. Fix the widened Tasks scope and Scratch's wide Files layout before approval.

VERDICT: REVISE  
CHANGES_APPLIED: n/a