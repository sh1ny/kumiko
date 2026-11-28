# Review

## Metadata

- Round: 75
- Prior round: Round 74, REVISE
- Reviewed: `replan-ux-direction` on `feat/replan-ux-direction`, revision `efee1e1`. Static review. The reported 214 passing smoke checks and browser checks were not rerun.

## Findings

**Round 74 follow-up**

- **Resolved.** D56, the parked Quick-open spec, and change 13 now scope file search to the selected folder row's saved path. The spec and roadmap both exclude sibling-folder matches. `openspec/changes/document-kumiko-direction/design.md:654`; `openspec/changes/document-kumiko-direction/specs/global-navigation/spec.md:46–55`; `openspec/roadmap.md:44`.
- **Resolved.** Direction B's covered chat and right panel stay inert, and the drawer and chat share a draft. `refocus` and `focusCode` skip inert controls when matching handlers, so the drawer's tool header wins over the covered copy. The smoke check exercises a repaint with that header focused. `design/ux-pass-2026-11/_src/b.html:131–138,166`; `design/ux-pass-2026-11/_src/kit.js:589–596,644–665`; `design/ux-pass-2026-11/_src/smoke.mjs:669–686`.
- **Resolved.** The tool toggle updates both copies. The smoke stub now returns a node per card, and the check requires both cards to open and both headers to report `aria-expanded="true"`. `design/ux-pass-2026-11/_src/kit.js:293–304`; `design/ux-pass-2026-11/_src/smoke.mjs:47–54,675–680`.
- **Resolved.** Direction C's agent row and board card reset `achat` to `0`. Conversation rows still select the index they name. `design/ux-pass-2026-11/_src/c.html:93,125,134–138`; `design/ux-pass-2026-11/_src/smoke.mjs:1575–1586`.
- **Resolved.** Change 13 still names branch PRs as its initial task results, GitHub issues and PRs with change 14, and local tasks in M3. Change 10 still requires an answer from Needs you to reach the asking session in a folded worktree and clear its count. `openspec/roadmap.md:23,41,44–49`.
- **Resolved.** Folder-row migration still requires a repository check that resolves to the containing checkout. A saved nested repository stays a separate project. `openspec/changes/document-kumiko-direction/design.md:649–652`; `openspec/roadmap.md:13,39`.
- **Resolved.** The answer-focus checks for B, C and Final, Final's crew and Open chat focus, the Roadmap return focus, and the milestone fallback remain in place. `design/ux-pass-2026-11/_src/smoke.mjs:627–637,660–667,1379–1395,1621–1647`.
- **Resolved.** Host loss and no answer preserve a shell's reported unresolved-cleanup result and reason. D58 distinguishes unresolved shell cleanup from unresolved agent-session cleanup. `openspec/changes/document-kumiko-direction/design.md:675–677`; `openspec/roadmap.md:22,40`.
- **Deferred to change 9 by owner decision.** D58 still requires an explicit host outcome for the launch ID. Until then, the pane remains unknown, the surface stays awake, and the pane offers no second launch. How the host retains and reports the outcome belongs to `surface-sleep`. `openspec/changes/document-kumiko-direction/design.md:671,675`; `openspec/roadmap.md:22,40`.
- **Deferred to change 9 for the remaining Scratch wording.** D58's Commit point and change 9's entry now give Scratch its own gate. The M2 exit criterion still uses checkout-only wording, as noted below. `openspec/changes/document-kumiko-direction/design.md:665,675`; `openspec/roadmap.md:22,40`.

### Critical (blocking)

None.

### Moderate

- **For change 9: the launch-gate scope still differs across the plan.** The M2 exit criterion says new chats and terminals «in that checkout» wait. Scratch has no checkout, and D58 and change 9 both give it a gate. D58 also lists only a checkout's surface and Scratch when binding a launch, although D56 gives a saved folder row its own surface. Use the launch's own surface throughout. Name Scratch and folder rows so a folder row cannot be read as using its containing checkout's gate. `openspec/roadmap.md:13,22,40`; `openspec/changes/document-kumiko-direction/design.md:649–651,665,675`.
- **Direction A's conversation rows open the wrong chat.** [INFERENCE] Choose Mori's **Weekly plan** under **Chats**. Every row passes only the agent ID, and the centre always renders `agentChat` at its default index. **Home** opens instead, and the visible chat tabs have no handlers to switch away from it. Make the rows and tabs select the conversation they name. `design/ux-pass-2026-11/_src/a.html:103–105,122`; `design/ux-pass-2026-11/_src/kit.js:589–591`.

### Suggestions

- Make Direction C's agent-row and board-card actions keyboard reachable. Both are click-only `div`s. Use a button for the row and a separate open-chat button in the card so the existing answer buttons stay independent. `design/ux-pass-2026-11/_src/c.html:93,125`; `design/ux-pass-2026-11/_src/kit.js:573`.
- Add `global-navigation` to the proposal's Impact list. It still lists six parked specs and omits the file-search requirement changed in round 84. `openspec/changes/replan-ux-direction/proposal.md:34–36`; `openspec/changes/document-kumiko-direction/specs/global-navigation/spec.md:46–55`.

## Verdict

Fix Direction A's conversation navigation. Align the launch-gate wording with the one-gate-per-surface rule in change 9. Host bookkeeping stays deferred there.

VERDICT: REVISE  
CHANGES_APPLIED: n/a