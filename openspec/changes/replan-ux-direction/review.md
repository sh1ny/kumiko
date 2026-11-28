# Review

## Metadata

- Round: 72
- Prior round: Round 71, REVISE
- Reviewed: `replan-ux-direction` on `feat/replan-ux-direction`, revision `c564802`. Static review. The 210 passing smoke checks and round 81 browser checks were reported, not rerun.

## Findings

**Round 71 follow-up**

- **Resolved. Directions B and C keep answer focus in the question block that was used.** Direction B gives the drawer a different key from the underlying chat. Direction C gives the board card a different key from the right-column chat. The regression check exercises both pairs. `design/ux-pass-2026-11/_src/b.html:131–136,152`; `design/ux-pass-2026-11/_src/c.html:125,137`; `design/ux-pass-2026-11/_src/kit.js:574,589–595`; `design/ux-pass-2026-11/_src/smoke.mjs:658–666`.
- **Resolved. The glossaries distinguish folder rows from Git checkouts.** Both describe a separate surface and pane bindings with shared Git state and Changes. `openspec/roadmap.md:13`; `openspec/changes/document-kumiko-direction/design.md:649–651`.
- **Deferred to change 9 by owner decision.** D58 and the roadmap agree that a sent launch remains outstanding until the host gives an explicit outcome for its launch ID. An unknown launch keeps the surface awake and offers no second launch. How the host retains and reports the outcome belongs to `surface-sleep`. `openspec/changes/document-kumiko-direction/design.md:671,675`; `openspec/roadmap.md:22,40`.

**Round 70 dispositions carried by round 71**

- **Resolved.** Host loss or no answer preserves an explicit unresolved-cleanup result and its reason. Only shells with no result become *Unknown*. `openspec/changes/document-kumiko-direction/design.md:676–677`; `openspec/roadmap.md:22,40`.
- **Resolved.** The Roadmap return button focuses and reveals the matching milestone card. `design/ux-pass-2026-11/_src/kit.js:623,647`; `design/ux-pass-2026-11/_src/smoke.mjs:1363–1370`.
- **Resolved.** Final's crew cards and personal-agent **Open chat** buttons focus the destination chat tab. `design/ux-pass-2026-11/_src/final.html:359–361,372`; `design/ux-pass-2026-11/_src/smoke.mjs:1612–1621`.
- **Resolved.** Final keeps focus in the answered question block, including after its last answer. `design/ux-pass-2026-11/_src/kit.js:574,582,589–595`; `design/ux-pass-2026-11/_src/final.html:339–344,372,386`; `design/ux-pass-2026-11/_src/smoke.mjs:625–636`.
- **Resolved.** Unresolved-launch copy distinguishes a shell from an agent session. `openspec/changes/document-kumiko-direction/design.md:675`.
- **Resolved.** Final's sidebar and milestone detail agree when a link names no milestone for Mythspine. `design/ux-pass-2026-11/_src/kit.js:621–623`; `design/ux-pass-2026-11/_src/final.html:313–319`; `design/ux-pass-2026-11/_src/smoke.mjs:1355–1358`.

### Critical (blocking)

None.

### Moderate

- **Direction B can discard a draft typed into the chat behind the drawer.** [INFERENCE] Open Mori's chat, open Mori's drawer, then Tab to the covered chat's composer and type. The scrim blocks pointer input but leaves the covered controls keyboard-reachable. Both composers use `agent:mori:0`, and on repaint the later drawer field overwrites the covered field's draft. Escape triggers that repaint. Make the covered centre and right panel inert, as Final does, and verify that keyboard focus cannot reach the covered composer and that a drawer draft survives closing it. `design/ux-pass-2026-11/_src/b.html:131–136,152,163–164`; `design/ux-pass-2026-11/_src/kit.js:595,653–662,729–734`; `design/ux-pass-2026-11/_src/final.html:400–406`.
- **Change 13 scopes all of Quick-open to the selected checkout.** The roadmap applies that qualifier to Quick-open, Open in, and local diff review together. D18 limits only file search to the selected checkout. Quick-open must still find accessible work objects elsewhere and open them in their own context. Separate the scopes in change 13 and include a check that finds another checkout's session without including its files in the current checkout's file results. `openspec/roadmap.md:44`; `openspec/changes/document-kumiko-direction/design.md:217–222`; `openspec/changes/document-kumiko-direction/specs/global-navigation/spec.md:9–14,35–55`.

### Suggestions

- **Qualify the folder-row glossary rule.** The glossary entries now explain what a folder row is, but imply that directory nesting is sufficient. Add the same-checkout repository check already stated in D56 and change 8, so a saved submodule or nested repository is not mistaken for a folder row. `openspec/roadmap.md:13,39`; `openspec/changes/document-kumiko-direction/design.md:649–651`; `openspec/changes/document-kumiko-direction/specs/workbench-layout/spec.md:465–473`.

## Verdict

Fix Direction B's covered-composer draft loss and clarify the Quick-open scope in change 13. Launch bookkeeping remains with change 9.

VERDICT: REVISE  
CHANGES_APPLIED: n/a