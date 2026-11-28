# Review

## Metadata

- Round: 74
- Prior round: Round 73, REVISE
- Reviewed: `replan-ux-direction` on `feat/replan-ux-direction`, revision `8ee795f`. Static review. The reported 212 passing smoke checks and Direction B browser check were not rerun.

## Findings

**Round 73 follow-up**

- **Resolved in the roadmap.** Change 13 uses the selected row's own folder as the file-search root and checks that a sibling folder's match stays out. Other result types can still open in their own context. `openspec/roadmap.md:44`.
- **Resolved.** Direction B's tool toggle updates both rendered copies, including the visible drawer card, and sets each button's `aria-expanded`. The reported browser check covered the visible card. `design/ux-pass-2026-11/_src/kit.js:293–304`; `design/ux-pass-2026-11/_src/smoke.mjs:673–680`.
- **Resolved.** Change 13 names branch pull requests as its initial task results, with GitHub issues and pull requests joining in change 14 and local tasks in M3. `openspec/roadmap.md:42–49`.
- **Resolved.** Change 10 checks that answering a coding-chat question from a folded worktree reaches the asking session and clears the folded count. `openspec/roadmap.md:23,41`.
- **Deferred to change 9 by owner decision.** D58 and the roadmap require an explicit host outcome for the launch ID. Until then, the launch stays outstanding, the surface stays awake, and no second launch is offered. How the host retains and reports that outcome remains with `surface-sleep`. `openspec/changes/document-kumiko-direction/design.md:671,675`; `openspec/roadmap.md:22,40`.

**Earlier dispositions carried by round 73**

- **Resolved.** Direction B keeps the covered chat and right panel inert and shares the draft between the drawer and the chat. Folder-row qualification still requires a repository check that resolves to the same checkout. `design/ux-pass-2026-11/_src/b.html:131–138,154–166`; `design/ux-pass-2026-11/_src/kit.js:595,653–662`; `openspec/roadmap.md:13,39`; `openspec/changes/document-kumiko-direction/design.md:649–652`.
- **Resolved.** The answer-focus fixes in B, C and Final remain in place, as do Final's crew and Open chat focus, the Roadmap return focus, and the milestone fallback. `design/ux-pass-2026-11/_src/smoke.mjs:625–636,658–666,1361–1375,1618–1627`.
- **Resolved.** Host loss and no answer preserve a shell's explicit unresolved-cleanup result and reason. The unresolved-launch message distinguishes shells from agent sessions. `openspec/changes/document-kumiko-direction/design.md:675–677`; `openspec/roadmap.md:22,40`.

### Critical (blocking)

None.

### Moderate

- **The parked Quick-open spec still points to the checkout root for a folder row.** Change 13 now names the correct root, but D56 tells readers to translate the older “execution workspace” to “checkout” and defines a folder row separately. Applied to D18 and the parked `global-navigation` spec, that mapping directs file search to the containing checkout. Add the selected-folder rule to the parked spec or give D18 an explicit exception in D56. `openspec/roadmap.md:44`; `openspec/changes/document-kumiko-direction/design.md:217–220,649–654`; `openspec/changes/document-kumiko-direction/specs/global-navigation/spec.md:46–55`.
- **Direction B can lose keyboard focus from the visible tool-card header.** [INFERENCE] Start waking Mythspine, switch to Agents while the wake is running, then open Kura's chat and drawer and focus the drawer's tool header. The wake tick repaints both copies. `refocus` matches their identical handlers and text, then tries the first copy, which is inert. Restore focus to the visible copy. `design/ux-pass-2026-11/_src/b.html:83–88,131–138,153–166`; `design/ux-pass-2026-11/_src/kit.js:644–665,681–687`.
- **Direction C carries the previous agent's chat index into the next agent.** [INFERENCE] Open Mori's **Weekly plan**, then choose Kura's board card. It opens **Toolchain bumps** rather than Kura's live audit because the card changes `agent` but leaves `achat` at `1`. Reset the chat index on agent-card and agent-row navigation; keep explicit chat-row selections intact. `design/ux-pass-2026-11/_src/c.html:93,125,134–138`; `design/ux-pass-2026-11/_src/kit.js:85,92,652`.
- **For change 9: the launch rule does not account for Scratch.** D57 applies D58 to Scratch, and the layout spec explicitly says a Scratch terminal belongs to no checkout. D58 binds every launch to its checkout, and the roadmap describes the gate the same way. State that the gate applies to the surface, including Scratch, without prescribing how the host tracks it. `openspec/changes/document-kumiko-direction/design.md:665,675`; `openspec/changes/document-kumiko-direction/specs/workbench-layout/spec.md:405–410`; `openspec/roadmap.md:22,40`.

### Suggestions

- Make the two-copy tool-card regression check each card independently. The stub returns one synthetic node whose `toggle` rewrites every matching card, and the check does not inspect `aria-expanded`. A first-match-only implementation using `querySelectorAll(...)[0]` could pass. `design/ux-pass-2026-11/_src/smoke.mjs:47–51,673–680`.

## Verdict

Align the parked Quick-open spec with change 13 and fix the mockup navigation and focus defects. Clarify Scratch's launch scope in change 9; host bookkeeping stays deferred there.

VERDICT: REVISE  
CHANGES_APPLIED: n/a