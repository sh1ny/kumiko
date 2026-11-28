# Review

## Metadata

- Round: 80
- Prior round: Round 79, REVISE
- Reviewed: `replan-ux-direction` on `feat/replan-ux-direction`, revision `6b8801f`. Static review. The reported 220 smoke checks and browser checks were not rerun.

## Findings

**Round 79 follow-up**

- **Resolved.** The launcher inherits the selected host. A folder row's new terminals and coding chats start in its saved folder, while Git uses the containing checkout. Scratch terminals start in Scratch's own folder. A terminal profile can override the terminal working directory. `openspec/changes/document-kumiko-direction/specs/workbench-layout/spec.md:439–456`; `openspec/changes/document-kumiko-direction/specs/execution-workspaces/spec.md:16–18`; `openspec/changes/document-kumiko-direction/design.md:654,665`; `openspec/roadmap.md:39`.
- **Resolved.** The narrow panel follows the selected row. The mixed-view scenario requires both panes to belong to one surface, and the new scenario refuses moves between a checkout and its folder row. `openspec/changes/document-kumiko-direction/specs/workbench-layout/spec.md:28–30,420–430`.
- **Resolved.** Direction B's Needs you entry is a button that clears the agent selection and returns to the inbox. The smoke check exercises it from an agent conversation. `design/ux-pass-2026-11/_src/b.html:105–110`; `design/ux-pass-2026-11/_src/smoke.mjs:715–721`.
- **Resolved.** D56 now explicitly applies the repository check to folders picked through Open folder after migration. It describes the case where the containing checkout is already open. `openspec/changes/document-kumiko-direction/design.md:651`.

The earlier launch-bookkeeping deferral stands by owner decision. D58 and roadmap change 9 agree that a sent launch without an explicit host outcome remains unknown, keeps its surface awake, and offers no second launch. Change 9 owns how the host retains and reports the outcome. `openspec/changes/document-kumiko-direction/design.md:671,675`; `openspec/roadmap.md:40`.

### Critical (blocking)

None.

### Moderate

- **Change 8 leaves the subfolder-first case undefined.** D56 classifies a saved subfolder by its containing checkout, but its Open folder rule covers only an already-open checkout. The current picker can save a subfolder without ever opening its repository root. Specify what migration and Open folder produce when only the subfolder is known, and what happens when the root is opened later. The subfolder's existing panes and session targets must stay with it. `openspec/specs/execution-workspaces/spec.md:8–17`; `openspec/changes/document-kumiko-direction/design.md:649–652`; `openspec/roadmap.md:39`.
- **Directions A and B still have click-only sidebar controls.** Direction A's Tasks and Agents links and its Planning subrows are `div`s with click handlers. Direction B's pinned Tasks entry is also a `div`, so keyboard users cannot open its Tasks tab through that entry. The smoke check's general assertion filters for `.prow`, which excludes all of these controls. Convert them to buttons and cover the named entry points. `design/ux-pass-2026-11/_src/a.html:66–72,112–115`; `design/ux-pass-2026-11/_src/b.html:95–98`; `design/ux-pass-2026-11/_src/smoke.mjs:715–721`.

### Suggestions

- Scope “its Git operations” to Kumiko's Git panel and Git tools. A terminal profile can point the shell at a different repository, and Git commands typed in that shell run in the shell's context. `openspec/changes/document-kumiko-direction/specs/workbench-layout/spec.md:447–452`; `openspec/specs/terminal-sessions/spec.md:9–10,25–26`.
- Move the empty-state and no-hover scenarios back under the launcher requirement. They now sit under the working-directory requirement and test neither launch path. `openspec/changes/document-kumiko-direction/specs/workbench-layout/spec.md:439–464`.

## Verdict

The round 79 findings are resolved. Define how change 8 handles a subfolder opened before its root, and fix the remaining click-only sidebar controls.

VERDICT: REVISE  
CHANGES_APPLIED: n/a