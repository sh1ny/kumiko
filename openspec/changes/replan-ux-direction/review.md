# Review

## Metadata

- Round: 83
- Prior round: Round 82, REVISE
- Reviewed: `replan-ux-direction` on `feat/replan-ux-direction`, revision `24e9e6b`. Static review. The reported 224 smoke checks and 420 px browser check were not rerun.

## Findings

**Round 82 follow-up**

- **Resolved: reuse of the main checkout.** D56 and roadmap change 8 cover both migration and Open folder. They preserve an already-open main checkout and start only newly added checkouts empty. The new Open folder scenario checks that the main checkout keeps its surface, tabs and panes. `openspec/changes/document-kumiko-direction/design.md:651`; `openspec/roadmap.md:39`; `openspec/changes/document-kumiko-direction/specs/workbench-layout/spec.md:542–544`.
- **Resolved: project menus extending below the window.** Direction A and Final measure the rendered popup and move it upward when it would overflow the bottom edge. `design/ux-pass-2026-11/_src/a.html:93–98`; `design/ux-pass-2026-11/_src/final.html:283–289`.
- **Resolved: Open in for a folder row.** D56 and roadmap change 13 both name the row's saved folder as the target, rather than the containing checkout's root. `openspec/changes/document-kumiko-direction/design.md:654`; `openspec/roadmap.md:44`.
- **Deferred to change 9 by owner decision: launch bookkeeping.** D58 and roadmap change 9 agree that without an explicit host outcome for the launch ID, the pane stays *Unknown*, the surface stays awake, and the pane does not offer another launch. Change 9 owns how the host keeps and reports those outcomes. `openspec/changes/document-kumiko-direction/design.md:667,675`; `openspec/roadmap.md:40`.

### Critical (blocking)

None.

### Moderate

- **Roadmap change 8 still omits the first-launch deep-link exception.** The workbench and collaboration requirements now agree with D57, and the workbench scenario checks that the named destination opens instead of Scratch. Change 8 and the replan's D4 still say first launch opens Scratch unconditionally. Carry the exception into both so the implementation brief matches the acceptance scenario. `openspec/roadmap.md:39`; `openspec/changes/replan-ux-direction/design.md:59,132`; `openspec/changes/document-kumiko-direction/design.md:665`; `openspec/changes/document-kumiko-direction/specs/workbench-layout/spec.md:531–540`; `openspec/changes/document-kumiko-direction/specs/collaboration-deployment/spec.md:20–25`.
- **The Tasks query applies on unrelated repaints.** The input says Enter applies the query, but every `K.paint()` copies the current draft into `DRAFTS`, and the table filters against that draft. [INFERENCE] If a checkout finishes waking behind Tasks while the user is typing, the rows change before Enter. Keep the applied query separate from the draft. The new smoke check calls `K.paint()` directly; replace that step with a check that a wake repaint preserves the draft without applying it, then press Enter and check the rows. `design/ux-pass-2026-11/_src/kit.js:548,565,653–662,688`; `design/ux-pass-2026-11/_src/smoke.mjs:379–402`.

### Suggestions

- **Put the main-checkout reuse scenario with the checkout scenarios.** It currently sits under the Scratch requirement and covers only Open folder. Move it beside the unopened-worktree scenario and add the migration case with panes saved in both the main checkout and the worktree subfolder. `openspec/changes/document-kumiko-direction/specs/workbench-layout/spec.md:487–501,531–544`.
- **Distinguish link options from destinations in Final.** `K.parse()` treats any accepted option as sufficient to skip Scratch. [INFERENCE] A fragment such as `#rpHidden=true` opens the default sample checkout despite naming no destination. Test an options-only fragment alongside the existing destination-link cases. `design/ux-pass-2026-11/_src/kit.js:704–718`; `design/ux-pass-2026-11/_src/final.html:415–416`; `design/ux-pass-2026-11/_src/smoke.mjs:132–147`.

## Verdict

Carry D57's deep-link exception into change 8's brief and make Enter, not a background repaint, apply the Tasks query.

VERDICT: REVISE  
CHANGES_APPLIED: n/a