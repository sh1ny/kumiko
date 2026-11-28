# Review

## Metadata

- Round: 36
- Prior round: Round 35, REVISE
- Reviewed: `replan-ux-direction` on `feat/replan-ux-direction`, revision `d1c4405`. Static review of the plan, parked specs, mockup sources, and built pages. The 154 passing smoke checks were reported, not rerun.

## Findings

**Round 35 follow-up**

- **Resolved: Agents no longer overwrites checkout scroll offsets.** The tab-strip key separates Projects checkouts from Agents chats, and the profile key separates agents. The smoke check covers a Projects → Agents → Projects round trip and switching between two profiles. A separate profile-key issue remains below. `design/ux-pass-2026-11/_src/kit.js:642,655,663`; `design/ux-pass-2026-11/_src/smoke.mjs:1233–1243`.
- **Resolved: restoring focus after a repaint no longer scrolls the view.** Both draft fields and replacement controls use `focus({preventScroll:true})`. The stub records the option, and the regression asserts it after a background wake. `design/ux-pass-2026-11/_src/kit.js:644–647,656–665`; `design/ux-pass-2026-11/_src/smoke.mjs:26–29,1245–1250`.
- **Resolved in Final: a trailing backslash in a GitHub title no longer breaks Start.** The row passes the item key, and Final looks up the title before opening the chooser. The smoke check verifies the handler shape; it does not start an item with a literal trailing backslash. The shared-handler regression in A, B and C is below. `design/ux-pass-2026-11/_src/kit.js:566–569`; `design/ux-pass-2026-11/_src/final.html:183–191,200–212`; `design/ux-pass-2026-11/_src/smoke.mjs:1245–1252`.
- **Resolved: the design records `SCROLL_MEM` ownership.** The table names `K.paint` as the writer, gives the page-load lifetime, and describes the key scopes. `openspec/changes/replan-ux-direction/design.md:210–222`.

### Critical (blocking)

None.

### Moderate

- **GitHub Start opens an untitled chat in directions A, B and C.** [INFERENCE] The shared row now passes an empty title and an item key, but only Final resolves the key. The shared `K.startTask(p, title)` ignores the third argument and gives the new chat the empty title. Resolve the item key in the shared handler too, and check a rendered Start action in the sibling pages. `design/ux-pass-2026-11/_src/kit.js:566–569,691–697`; `design/ux-pass-2026-11/a-titlebar-switch.html:884,1006–1012`; `design/ux-pass-2026-11/b-left-rail.html:899,1021–1027`; `design/ux-pass-2026-11/c-pane-switch.html:892,1014–1020`.
- **Start and Resume can focus a tab that remains off-screen.** [INFERENCE] `focusCode()` now suppresses scrolling for explicit navigation as well as passive focus restoration. With an overflowing strip scrolled left, Start in the main checkout appends and focuses a tab without bringing it into view. Resume has the same problem when its target tab is already off-screen. Keep passive restoration scroll-free, but reveal the destination tab after Start or Resume. `design/ux-pass-2026-11/_src/kit.css:98–109`; `design/ux-pass-2026-11/_src/kit.js:647,663–665,690`; `design/ux-pass-2026-11/_src/final.html:210–214`.
- **Some scroll keys still do not match what the container shows.** [INFERENCE] An agent profile key includes `S.rp`, even though the profile has no panel tabs. Scroll Mori's profile, return to Projects, switch Changes to Files, then return to Mori: the same profile reads a different key. Conversely, the Tasks table key ignores the Issues/Pull requests tab and scope, so different result sets reuse the same offset. Key the profile by agent alone and distinguish Tasks result sets. `design/ux-pass-2026-11/_src/kit.js:539–545,553–560,642,655,663,680`; `design/ux-pass-2026-11/_src/final.html:149–164,385–386`.

### Suggestions

- Align the parked SCM requirement with D57. It still says "focused workspace," while D57 and the parked layout spec say "selected checkout." Use the same term in both specs and retain the rule that navigation never retargets an agent's SCM tools. `openspec/changes/document-kumiko-direction/specs/source-control/spec.md:9–18`; `openspec/changes/document-kumiko-direction/specs/workbench-layout/spec.md:475–480`; `openspec/changes/document-kumiko-direction/design.md:658–662`.

## Verdict

FULL and `skip_specs: true` remain appropriate. Revise the shared Start handler, destination-tab focus, and scroll keys. Keep the owner's change 11 and M3 decisions unchanged.

VERDICT: REVISE  
CHANGES_APPLIED: n/a