# Review

## Metadata

- Round: 34
- Prior round: Round 33, REVISE
- Reviewed: `replan-ux-direction` on `feat/replan-ux-direction`, revision `5b90329`. Static review of the plan, parked specs, mockup sources, and built pages. The 150 passing smoke checks were reported, not rerun.

## Findings

**Round 33 follow-up**

- **Resolved: first-launch Tasks.** Empty Scratch shows **No GitHub repositories yet**, with no sync status, Refresh button, or GitHub query field. The smoke check covers both Issues and Pull requests. (`design/ux-pass-2026-11/final.html:922–933`; `design/ux-pass-2026-11/_src/smoke.mjs:426–431`)
- **Partly resolved: scroll restoration.** The tab strip is now tracked on same-view repaints, and drawer chats have agent-and-chat-specific keys, so switching directly between drawers no longer copies the first chat's offset into the second. The strip still loses its position when a user leaves a checkout and returns. (`design/ux-pass-2026-11/_src/kit.js:589–595,642,653–667`; `design/ux-pass-2026-11/_src/smoke.mjs:1197–1204`)
- **Resolved for the reported folder Start flow.** Start passes the plan-qualified task key and reads the title from the record. The smoke check confirms that `Review Mori's notes` is preserved in the chat tab and that the task offers Resume. The Git checkout chooser still has a separate title-handling defect. (`design/ux-pass-2026-11/_src/final.html:128,183–189,200–213`; `design/ux-pass-2026-11/_src/smoke.mjs:1189–1195`)
- **Resolved: multi-project wording.** The footer says **several projects**, and the parked scenario refers to **GitHub records**. The adjacent scenario states that local tasks belong to the selected plan, even when two plans list the same project. (`design/ux-pass-2026-11/_src/final.html:375`; `openspec/changes/document-kumiko-direction/specs/workbench-layout/spec.md:125–131`)

### Critical (blocking)

None.

### Moderate

- **The mockup does not restore each checkout's tab-strip position.** [INFERENCE] Scroll an overflowing strip, select another checkout, then return. `K.paint()` discards the old offsets when the view key changes and keeps no per-checkout copy. Conversely, switching the right panel from Changes to Files can copy the Changes offset into Files because both use `.rp-body` and the key omits the panel tab. Store offsets by checkout and control, and test the round trip and the panel-tab switch separately. (`openspec/changes/document-kumiko-direction/design.md:660`; `design/ux-pass-2026-11/_src/kit.js:534,642,653–663`; `design/ux-pass-2026-11/_src/smoke.mjs:1178–1187,1197–1204`)
- **Git Start changes the task title after the user chooses a checkout.** [INFERENCE] A local task titled `Review Mori's notes` reaches the Git chooser intact, but both chooser buttons strip the apostrophe before calling `startIn()`. The new chat is titled `Review Moris notes`. Keep the original title in dialog state and pass only the checkout choice from the buttons. The regression check uses a non-Git folder and never takes this path. (`design/ux-pass-2026-11/_src/final.html:128,183–192,200–211`; `design/ux-pass-2026-11/_src/smoke.mjs:1189–1195`)

### Suggestions

- **Carry left-sidebar collapse into change 8's acceptance checks.** D59 preserves independent collapse, and the built spec also requires the left sidebar's collapsed state to survive reopening. The final mockup only exposes right-panel collapse. Make the carry-forward explicit in `project-surfaces` so the replacement frame is checked with both sidebars hidden. (`openspec/changes/document-kumiko-direction/design.md:686`; `openspec/changes/document-kumiko-direction/specs/workbench-layout/spec.md:565–574`; `openspec/specs/workbench-layout/spec.md:45–54`; `openspec/roadmap.md:39`; `design/ux-pass-2026-11/_src/final.html:379–408`)

## Verdict

FULL and `skip_specs: true` remain appropriate. Revise scroll restoration and Git Start title handling. Keep the owner's change 11 and M3 decisions unchanged.

VERDICT: REVISE  
CHANGES_APPLIED: n/a