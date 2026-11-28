# Review

## Metadata

- Round: 81
- Prior round: Round 80, REVISE
- Reviewed: `replan-ux-direction` on `feat/replan-ux-direction`, revision `a3e525a`. Static review. The reported 220 smoke checks and browser checks were not rerun.

## Findings

**Round 80 follow-up**

- **Resolved for the main checkout.** Migration and Open folder now add a previously unopened main checkout with an empty surface, preserve the subfolder's own panes and session targets, and select the existing checkout when its root is opened later. The linked-worktree case is a new finding below. `openspec/changes/document-kumiko-direction/design.md:651`; `openspec/changes/document-kumiko-direction/specs/workbench-layout/spec.md:493–496`; `openspec/roadmap.md:39`.
- **Resolved.** Direction A's Tasks and Agents quick links and Planning subrows are buttons, as is Direction B's pinned Tasks entry. A's cards keep their answer buttons separate from **Open chat**. The smoke check inspects the rendered controls and rejects nested buttons. `design/ux-pass-2026-11/_src/a.html:69–73,112–116,123–124`; `design/ux-pass-2026-11/_src/b.html:95–99`; `design/ux-pass-2026-11/_src/smoke.mjs:715–725`.
- **Resolved in the working-directory requirement.** The containing checkout applies to Kumiko's Changes panel and Git tools. A terminal profile overrides the shell's starting folder without changing where coding chats start. `openspec/changes/document-kumiko-direction/specs/workbench-layout/spec.md:455–464`.
- **Resolved.** The empty-state and no-hover scenarios are back under the launcher requirement, before the working-directory requirement. `openspec/changes/document-kumiko-direction/specs/workbench-layout/spec.md:439–456`.
- **Deferred to change 9 by owner decision.** D58 and roadmap change 9 agree that a sent launch with no explicit host outcome remains *Unknown*, keeps its surface awake, and offers no second launch. Change 9 owns how the host retains and reports the outcome. `openspec/changes/document-kumiko-direction/design.md:671,675`; `openspec/roadmap.md:40`.

### Critical (blocking)

None.

### Moderate

- **A subfolder opened before its linked worktree can make that worktree the main checkout.** D56 defines a checkout as either the main folder or a linked worktree, but the new rule makes any previously unopened containing checkout root the project's main checkout. If the user first picks `docs` inside a linked worktree, the rule either promotes the worktree or puts `docs` under the wrong checkout. Specify that Kumiko adds or reuses the actual main checkout and linked worktree, puts the folder row under that worktree, and selects the worktree when its root is opened later. Cover both migration and Open folder. `openspec/changes/document-kumiko-direction/design.md:649–651`; `openspec/changes/document-kumiko-direction/specs/workbench-layout/spec.md:493–496`; `openspec/roadmap.md:39`.
- **Direction A's project menu still depends on hover for discovery.** Its menu button stays transparent even on keyboard focus, and the multi-checkout row's icon-only trigger has no accessible name. Activation appends the menu at the end of the document without moving focus into it. Use the final mockup's named, focus-visible trigger and focus transfer. Its existing menu checks boot only the final page, so they do not cover A. `design/ux-pass-2026-11/_src/a.html:42,82–84,93–99`; `design/ux-pass-2026-11/_src/final.html:270,283–296`; `design/ux-pass-2026-11/_src/smoke.mjs:893–898`.

### Suggestions

- Carry the Git wording into D56 and the execution-workspaces scenario. Both still say broadly that "Git operations use the containing checkout," and D56 puts the profile exception after both chats and terminals. Match the narrower rule in `workbench-layout` so readers do not infer that Kumiko redirects shell commands or that a terminal profile can move a chat. `openspec/changes/document-kumiko-direction/design.md:654`; `openspec/changes/document-kumiko-direction/specs/execution-workspaces/spec.md:16–18`; `openspec/changes/document-kumiko-direction/specs/workbench-layout/spec.md:455–464`.

## Verdict

Fix the checkout classification when a subfolder is opened before its linked worktree, and make Direction A's project menu usable by keyboard.

VERDICT: REVISE  
CHANGES_APPLIED: n/a