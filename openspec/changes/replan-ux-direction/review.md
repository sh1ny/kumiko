# Review

## Metadata

- Round: 73
- Prior round: Round 72, REVISE
- Reviewed: `replan-ux-direction` on `feat/replan-ux-direction`, revision `9d26173`. Static review. The reported 211 passing smoke checks and Direction B browser check were not rerun.

## Findings

**Round 72 follow-up**

- **Resolved. Direction B no longer exposes the covered composer.** The drawer makes the centre and right side inert in Agents and Projects. Both views of the same chat retain one draft key, so the drawer draft returns to the chat on close. The reported browser check covered keyboard reachability and draft handoff. `design/ux-pass-2026-11/_src/b.html:131–138,154,165–166`; `design/ux-pass-2026-11/_src/kit.js:595,653–662`; `design/ux-pass-2026-11/_src/smoke.mjs:667–672`.
- **Resolved. Change 13 limits only file search to the selected checkout.** Other results can come from accessible contexts and open in their own context. The planned check finds another checkout's session without returning its files. `openspec/roadmap.md:44`; `openspec/changes/document-kumiko-direction/design.md:217–222`.
- **Resolved. The glossaries require a same-checkout repository check for folder rows.** Path nesting alone does not qualify. A saved submodule or other nested repository remains a separate project. `openspec/roadmap.md:13,39`; `openspec/changes/document-kumiko-direction/design.md:649–652`; `openspec/changes/document-kumiko-direction/specs/workbench-layout/spec.md:465–473`.
- **Deferred to change 9 by owner decision.** D58 and the roadmap agree that a sent launch stays outstanding until an explicit host outcome for its launch ID. An unknown launch keeps the surface awake and offers no second launch. How the host retains and reports those outcomes belongs to `surface-sleep`. `openspec/changes/document-kumiko-direction/design.md:671,675`; `openspec/roadmap.md:22,40`.

**Earlier dispositions carried by round 72**

- **Resolved.** Directions B and C keep answer focus in the question block used. `design/ux-pass-2026-11/_src/b.html:133–138,154`; `design/ux-pass-2026-11/_src/c.html:125,137`; `design/ux-pass-2026-11/_src/smoke.mjs:658–666`.
- **Resolved.** Host loss and no answer preserve a shell's explicit unresolved-cleanup result and reason. Only shells without their own result become *Unknown*. `openspec/changes/document-kumiko-direction/design.md:676–677`; `openspec/roadmap.md:22,40`.
- **Resolved.** The Roadmap return button focuses and reveals the matching milestone card. `design/ux-pass-2026-11/_src/kit.js:623,647`; `design/ux-pass-2026-11/_src/smoke.mjs:1369–1375`.
- **Resolved.** Final's crew cards and personal-agent **Open chat** buttons focus the destination chat tab. `design/ux-pass-2026-11/_src/final.html:359–361,372`; `design/ux-pass-2026-11/_src/smoke.mjs:1618–1627`.
- **Resolved.** Final keeps focus in the answered question block after its last answer. `design/ux-pass-2026-11/_src/kit.js:574,582,589–595`; `design/ux-pass-2026-11/_src/smoke.mjs:625–636`.
- **Resolved.** Unresolved-launch copy distinguishes a shell from an agent session. `openspec/changes/document-kumiko-direction/design.md:675`.
- **Resolved.** Final's sidebar and milestone detail agree when a Mythspine link omits the milestone. `design/ux-pass-2026-11/_src/final.html:313–319`; `design/ux-pass-2026-11/_src/kit.js:621–623`; `design/ux-pass-2026-11/_src/smoke.mjs:1361–1364`.

### Critical (blocking)

None.

### Moderate

- **Change 13 does not specify the file-search root for a folder row.** The roadmap defines a checkout as the main folder or a worktree, then limits file search to the selected checkout. The layout spec also calls a folder row a checkout, and D56 preserves that row's own saved path while sharing Git state and Changes. Reading change 13 literally could widen file results from the selected subfolder to the entire repository. Name the selected row's saved folder as the file-search root and test that a match in a sibling folder is excluded. `openspec/roadmap.md:13,44`; `openspec/changes/document-kumiko-direction/design.md:217–222,649–651`; `openspec/changes/document-kumiko-direction/specs/workbench-layout/spec.md:459,465–468`.
- **Direction B's drawer tool card toggles the covered chat instead.** [INFERENCE] Open Kura's chat in Agents, open Kura's drawer from the crew rail, then click the drawer's audit tool card. Both copies have the same `data-tool` value. `toolToggle` uses the first document-wide match, which is in the inert centre, so the visible card stays collapsed until a repaint. Update the clicked card and test the two-copy case. `design/ux-pass-2026-11/_src/b.html:88,133–138,154,166`; `design/ux-pass-2026-11/_src/kit.js:294–304,589–595`.

### Suggestions

- **Name the task records available when Quick-open ships.** Change 13 promises task results before change 14 adds the GitHub issue and PR list, and before M3 adds local tasks. State which records change 13 can find at its own gate and when the remaining task types join it. `openspec/roadmap.md:42–49`.
- **Exercise a coding-chat question in the Needs you check.** Final shows project permissions and personal-agent questions, but neither demonstrates answering a question from a coding chat in a folded worktree. Add that case to change 10's acceptance check and verify that the answer reaches the asking session and clears the folded row's count. `openspec/roadmap.md:23,41`; `design/ux-pass-2026-11/_src/final.html:357–363`.

## Verdict

Specify the file-search root for folder rows and fix the Direction B tool-card target. D58 and the roadmap agree on the launch rule; launch bookkeeping remains with change 9.

VERDICT: REVISE  
CHANGES_APPLIED: n/a