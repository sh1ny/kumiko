# Review

## Metadata

- Round: 48
- Prior round: Round 47, REVISE
- Reviewed: `replan-ux-direction` on `feat/replan-ux-direction`, revision `b265ac4`. Static review. The 179 passing smoke checks were reported, not rerun.

## Findings

**Round 47 follow-up**

- **Resolved for a pending selection after shell close.** D58 now holds the selection until settlement, host loss or the answer deadline. The specified fake-clock test withholds settlement after every shell reports, lets the pending selection open the saved layout, edits a draft, then delivers a positive settlement that must leave the view and draft intact. The roadmap uses the same boundary. `openspec/changes/document-kumiko-direction/design.md:674–677`; `openspec/roadmap.md:22,40`.
- **Resolved for the reported second OMP approval.** The smoke check answers the first card, follows **Open chat** from Needs you and answers the second card in the transcript. Both fixtures share the same display title, so the check does not catch the request-routing gap below. `design/ux-pass-2026-11/_src/kit.js:265–270`; `design/ux-pass-2026-11/_src/smoke.mjs:1400–1406`.
- **Resolved.** Start lowercases the fallback slug before checking for collisions. The `設定` fixture checks that an existing `Solo-L6` folder makes the chooser preview and create `feat/solo-l6-2`. `design/ux-pass-2026-11/_src/final.html:183–185`; `design/ux-pass-2026-11/_src/smoke.mjs:1408–1414`.
- **Resolved.** Final's project menu no longer offers **Put to sleep now**. The smoke check verifies that **Keep the project awake** is still offered. `design/ux-pass-2026-11/_src/final.html:283–288`; `design/ux-pass-2026-11/_src/smoke.mjs:1416–1419`.

### Critical (blocking)

None.

### Moderate

- **D58 still permits unloading on admission in two cases.** The no-shell clause and its test say an idle chat-only surface unloads when the host admits the request. The unresolved-cleanup clause also says the surface sleeps because admission committed it. Both conflict with the settlement-only rule. Specify how settlement works with zero shell results, and say that unresolved cleanup affects the shell's status, not the decision to unload. Test admission with settlement withheld on a chat-only surface, and unresolved shell cleanup followed by settlement reporting agent work. `openspec/changes/document-kumiko-direction/design.md:674,678`; `openspec/roadmap.md:22,40`.
- **The mockup routes permission cards by display title, not by the chat that owns them.** Needs you opens the recorded checkout and tab, but only `chatStatic('review')` renders permission cards, and it selects them by `r.chat`. The existing worktree fixture therefore opens `kumiko-git:t1` with no card to answer. A request on another checkout with the same title would instead appear in the main checkout's transcript. Render cards using the recorded checkout and tab, and extend the worktree check to follow **Open chat**, answer there and verify the main checkout's request stays pending. `design/ux-pass-2026-11/_src/kit.js:184–190,265–270,306,447–458`; `design/ux-pass-2026-11/_src/final.html:358`; `design/ux-pass-2026-11/_src/smoke.mjs:1311–1322`.

### Suggestions

None.

## Verdict

Use settlement as the sole unload decision in every D58 path. Bind transcript cards to the same request owner that Needs you opens. The settled change 11 Git indicators and M3 folder Start decisions remain unchanged.

VERDICT: REVISE  
CHANGES_APPLIED: n/a