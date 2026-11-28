# Review

## Metadata

- Round: 47
- Prior round: Round 46, REVISE
- Reviewed: `replan-ux-direction` on `feat/replan-ux-direction`, revision `b13f564`. Static review. The 176 passing smoke checks were reported, not rerun.

## Findings

**Round 46 follow-up**

- **Resolved in D58 and change 9. The host decides whether the view can unload.** The host sends a settlement answer after the last shell result. Missing or uncertain evidence keeps the view loaded. The planned test holds the turn notification past the last shell result. The M2 exit criterion and the pending-selection path still use the old boundary, as noted below. `openspec/changes/document-kumiko-direction/design.md:674,678`; `openspec/roadmap.md:22,40`.
- **Resolved. Answering one of two approvals no longer marks the chat Running.** `K.perm` leaves the chat waiting until its last request is answered. The two-request check asserts both status and count. `design/ux-pass-2026-11/_src/kit.js:676`; `design/ux-pass-2026-11/_src/smoke.mjs:1395–1399`.
- **Partly resolved. Start catches the reported case-only folder collision.** The `Gamma-Task` fixture checks the preview and creation. The fix lowercases existing names but still assumes the proposed slug is lowercase. The item-key fallback can violate that assumption. `design/ux-pass-2026-11/_src/final.html:184–185`; `design/ux-pass-2026-11/_src/smoke.mjs:1363–1371`.
- **Resolved. The deep-link checks assert what renders.** The retired Personal link must open empty Scratch with **New terminal**. Direction B's R2 link must render **Shared release notes**, not R1's **Signed Windows builds**. `design/ux-pass-2026-11/_src/smoke.mjs:1388–1393`.

### Critical (blocking)

None.

### Moderate

- **The last shell result can still release a pending selection before settlement.** D58's *Commit point* ends the selection wait at the last shell result, but the host decides whether to unload only afterward. The *No answer* test cases cover admission, withdrawal and shell results, not a missing settlement answer after all shells report. The M2 exit criterion still uses the last shell result as the activity cutoff. Align all three with the settlement rule. Test a pending selection with all shells reported and settlement withheld past the deadline, then verify a late positive settlement cannot unload the reopened view or discard its draft. `openspec/changes/document-kumiko-direction/design.md:674–678`; `openspec/roadmap.md:22,40`.
- **A second approval is still invisible in its own chat.** The new fixture puts `second` on the OMP chat, but the transcript renders only the hard-coded `review` card. After the first answer, Needs you can still show the second request while **Open chat** leads to a waiting chat with no control for it. Render cards from the chat's request records and test answering the remaining request from the chat. `design/ux-pass-2026-11/_src/kit.js:265–270,306–313,384–386`; `design/ux-pass-2026-11/_src/final.html:358–359`; `design/ux-pass-2026-11/_src/smoke.mjs:1395–1399`.
- **Start's fallback slug can still collide on Windows.** A Git-backed local task titled `設定` with key `local:duo:L5` falls back to `duo-L5`. An existing folder `Duo-L5` under a different checkout ID passes the collision check because only the existing label is lowercased. Normalize the proposed slug before checking and creating it, and cover the fallback in the chooser test. `design/ux-pass-2026-11/_src/final.html:127,183–205`; `design/ux-pass-2026-11/_src/smoke.mjs:1373–1376`.

### Suggestions

- Remove **Put to sleep now** from Final's project menu or mark it unavailable. Its handler only closes the menu, and the mockup design limits sleep to sample data. `design/ux-pass-2026-11/_src/final.html:283–288`; `openspec/changes/replan-ux-direction/design.md:169–176`.

## Verdict

Make settlement the same boundary for unload, selection and timeout. Fix the two remaining mockup gaps. The settled change 11 Git indicators and M3 folder Start decisions remain unchanged.

VERDICT: REVISE  
CHANGES_APPLIED: n/a