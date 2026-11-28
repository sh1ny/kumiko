# Review

## Metadata

- Round: 29
- Prior round: Round 28, REVISE
- Reviewed: `replan-ux-direction` on `feat/replan-ux-direction`, revision `c4c12f6`. Static review. The 136 passing smoke checks and the Scratch browser checks are reported evidence; no checks were rerun.

## Findings

**Round 28 follow-up**

- **Resolved. Widening Planning Tasks includes local tasks.** `tasksView` passes the same effective scope to both sources. The smoke check widens Blackgrid's Tasks to reveal the Lattice Notes task, then narrows the view to hide it again. (`design/ux-pass-2026-11/_src/final.html:128,375`; `design/ux-pass-2026-11/_src/kit.js:540–548`; `design/ux-pass-2026-11/_src/smoke.mjs:1093–1098`)
- **Resolved. Scratch's Files header stacks above the list.** Scratch now uses the shared vertical `.rp` wrapper. The smoke checks cover the wrapper and hide/reopen controls. The reported browser checks covered both at 2125 px and 1196 px. (`design/ux-pass-2026-11/_src/final.html:381–388`; `design/ux-pass-2026-11/_src/kit.css:171–175`; `design/ux-pass-2026-11/_src/smoke.mjs:1076–1082,1099–1102`)
- **Partially resolved. The generic `#start` shortcut no longer starts a folder chat.** The smoke check verifies that the Git link opens the dialog and the folder link opens neither a dialog nor a chat. The parser still accepts the folder link as valid navigation, as noted below. The M3 local-task walkthrough remains intact. (`design/ux-pass-2026-11/_src/kit.js:716–718`; `design/ux-pass-2026-11/_src/final.html:415–420`; `design/ux-pass-2026-11/_src/smoke.mjs:1083–1092,1103–1107`)
- **Resolved. Change 12 names change 9 as a prerequisite.** The roadmap assigns the editor's recovery-save integration to change 12 and names change 9 as its prerequisite. (`openspec/roadmap.md:40,43`; `openspec/changes/document-kumiko-direction/design.md:672–673`)

### Critical (blocking)

None.

### Moderate

- **The M3 mockup drops local tasks outside Planning.** [INFERENCE] Open Lattice Notes' Planning Tasks and see **Index the lattice notes**. Then switch to Agents and open Tasks. The view says **All projects**, but that task disappears. Projects has the same omission when widened or opened from Scratch. Only Planning passes `localRows`, although D63 and the M3 roadmap say local tasks join the Tasks view. Use the shared scope for local rows in every mode once M3 is present. The current smoke check treats Projects as M2 even though the same page already exposes M3 Planning. (`openspec/roadmap.md:45,49`; `openspec/changes/document-kumiko-direction/design.md:725`; `design/ux-pass-2026-11/_src/final.html:242–247,365–375`; `design/ux-pass-2026-11/_src/smoke.mjs:1083–1092`)
- **A folder-only `#start` link bypasses first launch.** [INFERENCE] `final.html#start=lattice-notes` opens the default sample checkout instead of empty Scratch. `K.parse` counts the folder ID in `any`, so first-launch setup does not run; the later Git check suppresses only the dialog. Reject non-Git Start targets in the parser and extend the smoke check to verify that a rejected-only link opens like a bare launch. (`design/ux-pass-2026-11/_src/kit.js:649,716–718`; `design/ux-pass-2026-11/_src/final.html:411–420`; `design/ux-pass-2026-11/_src/smoke.mjs:330–334,1103–1107`)

### Suggestions

- Count local tasks in the Planning navigation. [INFERENCE] Lattice Notes shows zero on both Tasks links while its table contains one local task. Both counts read only GitHub fixtures. Include local rows in each count's existing scope. (`design/ux-pass-2026-11/_src/final.html:128,248–257,315–318,375`)

## Verdict

FULL and `skip_specs: true` remain appropriate. Align the M3 Tasks view across modes and reject folder Start shortcuts at the fragment boundary. Keep the owner's change 11 and M3 decisions unchanged.

VERDICT: REVISE  
CHANGES_APPLIED: n/a