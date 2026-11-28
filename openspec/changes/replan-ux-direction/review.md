# Review

## Metadata

- Round: 19
- Prior round: Round 18, REVISE
- Reviewed: `replan-ux-direction` on `feat/replan-ux-direction`, revision `1e870e9`. Static review. The smoke checks and browser walks recorded in `openspec/changes/replan-ux-direction/tasks.md:10` were not rerun.

## Findings

**Round 18 follow-up**

- **Narrow right-panel controls during wake: resolved.** The final page puts `inert` on the right column, which contains both the panel body and the narrow icon strip. The checkout tab strip stays outside it. Smoke checks cover both the strip lockout and saved-tab access. (`design/ux-pass-2026-11/_src/final.html:81–87,378–390`; `design/ux-pass-2026-11/_src/smoke.mjs:826–830,876–879`)
- **Wrong PR in the reference wake messages: resolved.** Directions A, B and C use the shared `wakeView`, which now reads the selected checkout. Mythspine's `main` no longer shows PR #120, which belongs to `add-ci-and-releases`. The smoke checks inspect the wake markup and read the rendered Changes panel for Kumiko's worktree and main checkout. (`design/ux-pass-2026-11/_src/a.html:126`; `design/ux-pass-2026-11/_src/b.html:154`; `design/ux-pass-2026-11/_src/c.html:130`; `design/ux-pass-2026-11/_src/kit.js:65,113,462–464`; `design/ux-pass-2026-11/_src/smoke.mjs:855–862,881–887`)
- **Resume keyboard focus: resolved.** `openChat` selects the chat and focuses its tab after repaint. The smoke check starts on another tab and asserts the destination is `document.activeElement`. (`design/ux-pass-2026-11/_src/kit.js:690`; `design/ux-pass-2026-11/_src/smoke.mjs:177–182`)
- **Settled Markdown definition and final-render parity: partly resolved.** D60's tests and the M2 exit criterion define settlement and require a finished message to match a full render. The implementation wording still conflicts with those tests, as noted below. (`openspec/changes/document-kumiko-direction/design.md:699–702`; `openspec/roadmap.md:19,37`)

### Critical (blocking)

None.

### Moderate

- **The streaming plan still says only the last Markdown block may rebuild.** D60's choice and the `session-streaming` roadmap entry retain that rule. A later link reference definition can change an earlier paragraph even when another block follows it. The last-block rule would prevent updating that paragraph during streaming, even though it is not settled. Use the same rule in both places: settled blocks do not rebuild; any unsettled block may update when later text changes its rendering. (`openspec/changes/document-kumiko-direction/design.md:699–702`; `openspec/roadmap.md:19,37`)
- **The final wake message counts a new shell as one that ended during sleep.** [INFERENCE] Close Mythspine's two saved terminal tabs during wake, then choose **New tab** before wake finishes. `newTab` creates a terminal with a live prompt, but `wakeCounts` counts every terminal pane. The completion toast says the new shell ended during sleep and offers **Start shell**, which the pane does not show. Count only remaining ended shells in the wake bar and toast. The new smoke check covers four saved tabs and no tabs, but misses this mixed state. (`design/ux-pass-2026-11/_src/final.html:174,335–337,378`; `design/ux-pass-2026-11/_src/kit.js:424–429,440–445,462,675`; `design/ux-pass-2026-11/_src/smoke.mjs:881–887`)

### Suggestions

- **Keep the reference wake copy consistent with the state it shows.** The shared wake card says “Nothing was running” while its chat step says the session kept running. Directions A and B also hard-code an asleep status after **Open project** clears it. Say no work was active, and derive the sleep indicator from checkout state. (`design/ux-pass-2026-11/_src/kit.js:464–472,688`; `design/ux-pass-2026-11/_src/a.html:143`; `design/ux-pass-2026-11/_src/b.html:165`)

## Verdict

FULL and `skip_specs: true` remain appropriate. Align the streaming plan with its parity criterion and correct the wake count before approval. Neither fix needs a new scope decision.

VERDICT: REVISE  
CHANGES_APPLIED: n/a