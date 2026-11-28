# Review

## Metadata

- Round: 86
- Prior round: Round 85, REVISE
- Reviewed: `replan-ux-direction` on `feat/replan-ux-direction`, revision `29c0d0c`. Static review. The reported 227 smoke checks and browser checks were not rerun.

## Findings

**Round 85 follow-up**

- **Resolved. A plan without Planning mode no longer bypasses Scratch.** Final opens empty Scratch for `#plan=blackgrid` and opens Blackgrid for `#mode=planning&plan=blackgrid`. The options-only check also covers standalone Agents fields and `#peek=null`. `openspec/changes/replan-ux-direction/design.md:59`; `design/ux-pass-2026-11/_src/kit.js:708-718`; `design/ux-pass-2026-11/_src/final.html:415-419`; `design/ux-pass-2026-11/_src/smoke.mjs:409-416`.
- **Resolved. The published Jump to latest check now tests the scroll.** It opens the published link to `kumiko-stream`, moves the stub transcript off the top, flushes the queued callback, and requires both `scrollTop === 0` and following to be off. `design/ux-pass-2026-11/index.html:365`; `design/ux-pass-2026-11/_src/smoke.mjs:418-423`.
- **Still resolved. Tasks options do not bypass Scratch.** The check distinguishes `all`, `tab` and `scroll` alone from a link that explicitly opens Tasks with the Issues tab and all-project scope. `design/ux-pass-2026-11/_src/kit.js:713-718`; `design/ux-pass-2026-11/_src/smoke.mjs:409-416`.
- **Still resolved. The Tasks wake check covers the repaint.** It checks that the query draft, focus and unfiltered row survive the wake, then checks that Enter removes the nonmatching row. `design/ux-pass-2026-11/_src/smoke.mjs:379-389`.
- **Still resolved. The roadmap and parked spec agree on first launch and main-checkout reuse.** A named destination overrides Scratch; opening a subfolder of a previously unopened worktree leaves an already-open main checkout intact. The parked spec covers both opening a folder and migrating saved panes. `openspec/roadmap.md:39`; `openspec/changes/replan-ux-direction/design.md:59`; `openspec/changes/document-kumiko-direction/specs/workbench-layout/spec.md:501-507,539-548`.
- **Deferred to change 9 by owner decision.** D58 and the roadmap agree: without an explicit host outcome for the launch ID, the pane stays *Unknown*, the surface stays awake, and no second launch is offered. Change 9 owns how the host keeps and reports those outcomes. `openspec/changes/document-kumiko-direction/design.md:670,675`; `openspec/roadmap.md:22,40`.

### Critical (blocking)

None.

### Moderate

- **A Projects link can change the first Agents landing.** [INFERENCE] Open `final.html#co=kumiko&agentTab=perms`, then use the title-bar Agents switch. The link opens Kumiko as intended, but `K.init()` also writes `agentTab:'perms'` into state. The switch restores the agent and chat selection without resetting that tab, so the first Agents visit opens Permissions instead of Needs you. Apply mode-specific fragment fields only in their named mode. Check the rendered Needs you view after switching from this link, while keeping the explicit Agents Permissions link. `openspec/changes/document-kumiko-direction/design.md:687-689`; `design/ux-pass-2026-11/_src/kit.js:704-724`; `design/ux-pass-2026-11/_src/final.html:149-156,347-353,370-372,399-403`.
- **A scroll option can move a transcript the link did not open.** [INFERENCE] Open `final.html#co=kumiko&scroll=1`, then select `stream-batching` before the queued callback runs. The callback looks up the transcript at execution time, so it can move the newly selected chat to the top and turn off following. Bind the scroll to the linked view and make it a no-op when that view has no streaming chat. The existing no-stream check flushes without navigating, so it misses this case. `design/ux-pass-2026-11/_src/kit.js:720-725`; `design/ux-pass-2026-11/_src/smoke.mjs:330-333,418-423`.

### Suggestions

- **Update the fragment boundary diagram.** Its Scratch branch still says “nothing accepted.” Accepted display options can now lead to Scratch; the branch should say “no destination.” `openspec/changes/replan-ux-direction/design.md:59,198-207`.
- **Rename the surfaces in the parked layout privacy requirement.** It still names the removed Personal working set. Name checkout and folder-row surfaces and Scratch without changing the local-only rule. `openspec/changes/document-kumiko-direction/design.md:660-665`; `openspec/changes/document-kumiko-direction/specs/workbench-layout/spec.md:566-575`.

## Verdict

Keep mode-specific link fields from changing another mode’s landing, and apply the scroll option only to the transcript the link opens.

VERDICT: REVISE  
CHANGES_APPLIED: n/a