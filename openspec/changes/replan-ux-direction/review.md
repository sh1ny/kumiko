# Review

## Metadata

- Round: 12
- Prior round: Round 11, APPROVE_WITH_CHANGES
- Reviewed: `replan-ux-direction` on `feat/replan-ux-direction`, supplied revision `b61e2c4`. Static review of the full change. `openspec/changes/replan-ux-direction/tasks.md:10` records 76 stub-DOM checks and an Orca browser walk. Neither was rerun.

## Findings

### Critical (blocking)

- **A newer prompt mark does not prove the shell handled the accepted input.** D58 treats prompt evidence newer than host acceptance as proof that no keystroke is still on its way. The host can accept input and hand it to an asynchronous PTY writer while output arrives independently. A prior command can return to its prompt while that write is still pending. Its mark is newer than acceptance but says nothing about the queued input. Closing then can discard accepted input or race the command it starts. Require no accepted input pending and prompt evidence that accounts for the last accepted input, not just a later timestamp. Keep the surface awake if the host cannot prove that. Add a deterministic case that holds one shell's write, delivers the newer prompt mark, and verifies that admission refuses the whole request and both shells stay live. This enforces the owner's existing rule. (`openspec/changes/document-kumiko-direction/design.md:674,678`; `openspec/roadmap.md:22,40`; `packages/host/lib/src/terminal/terminal_service.dart:458–503`; `packages/host/lib/src/terminal/terminal_io.dart:153–231`)

### Moderate

- **The non-Git sample can still create a Git worktree.** The `lattice-notes` row menu offers **New git worktree**. The `#start=lattice-notes` link also opens the Git Start dialog, whose **New worktree** action adds a worktree to the folder in sample state. D56 says the folder has one checkout and no worktrees. Gate both entry points and extend the folder smoke check to cover them. No owner decision is needed. (`openspec/changes/document-kumiko-direction/design.md:650`; `design/ux-pass-2026-11/_src/final.html:125–127,175–204,273–278,396`; `design/ux-pass-2026-11/_src/kit.js:714`; `design/ux-pass-2026-11/_src/smoke.mjs:663–670`)
- **Agents-mode Tasks starts widened without a recorded decision.** D63 says Tasks defaults to the selected project, with explicit exceptions for Planning, Scratch and non-Git folders. Agents mode instead starts with `all:true`, even when the remembered checkout has a repository. **Owner decision** if Agents is meant to have a different default. Otherwise, use the documented selected-project default and test the Projects-to-Agents transition. (`openspec/changes/document-kumiko-direction/design.md:688,724`; `openspec/roadmap.md:45`; `design/ux-pass-2026-11/_src/final.html:139,234–246,350–351`; `design/ux-pass-2026-11/_src/kit.js:539–541`)

**Round 11 moderate findings**

- **Sleep deadline recovery: resolved.** Unconfirmed panes take no input and offer no **Start shell**. Late refusal or a withdrawal that won restores live panes; late admission settles each shell by its own result. The fake-clock cases cover all three. The admission race above is separate. (`openspec/changes/document-kumiko-direction/design.md:677`; `openspec/roadmap.md:22,40`)
- **Parked tool contract: resolved.** The role requirement and scenarios now specify D62's per-action permissions and disable-or-refuse rule. D15 and D19 mark the old ban historical. The privacy boundary remains. (`openspec/changes/document-kumiko-direction/specs/agent-tool-access/spec.md:9–18,165–182`; `openspec/changes/document-kumiko-direction/design.md:187,237,714–717`)
- **Non-Git Tasks scope: resolved.** The owner's all-projects decision is recorded in the direction, roadmap and parked scenario. The final mockup opens all projects without offering a narrower scope and returns to the folder on close. The worktree finding above is separate. (`openspec/changes/document-kumiko-direction/design.md:650,688,724`; `openspec/roadmap.md:27,45`; `openspec/changes/document-kumiko-direction/specs/workbench-layout/spec.md:110–111,488–490`; `design/ux-pass-2026-11/_src/smoke.mjs:663–670`)
- **Branch PR lookup: resolved.** Change 11 and the exit criterion name the selected checkout's branch, repository and GitHub instance. Change 14 reuses that connection. (`openspec/roadmap.md:24,42,45`; `openspec/changes/replan-ux-direction/design.md:81–84`)
- **OMP work and request state: resolved for the reported paths.** Row, header and sleep label use `working(co)`. A recorded answer or cancellation makes `K.perm` ignore stale calls. Stream completion and replay update the same working state. (`design/ux-pass-2026-11/_src/kit.js:71–74,355–382,668–676`; `design/ux-pass-2026-11/_src/final.html:219–229,311–316`; `design/ux-pass-2026-11/_src/smoke.mjs:649–661`)

### Suggestions

- **Main-checkout Start: test extension resolved; window count still open.** The smoke check now closes the started chat and checks the header, row and sleep label. The window status bar still says `3 agents working` after work starts or stops. Derive that count or omit it. (`design/ux-pass-2026-11/_src/smoke.mjs:621–628`; `design/ux-pass-2026-11/_src/final.html:387`)
- **Start dialog focus: source and stub coverage remain resolved.** The tasks record mentions browser checks for focus and inertness, but does not say the browser walk included a wake repaint behind the open dialog. That specific browser suggestion is unconfirmed. (`openspec/changes/replan-ux-direction/tasks.md:10`; `design/ux-pass-2026-11/_src/smoke.mjs:629–640`)
- **Milestone assignment and earlier suggestions remain resolved.** The milestone tests exclude unassigned records. The plan-request test clicks the rendered answer and the worktree close test remains. The parked record names Codex's native App Server, marks the old role superseded and points D33 to the left-pane Tasks link. M19 requires restarting the real host in the future acceptance test; this change does not implement that test. (`design/ux-pass-2026-11/_src/smoke.mjs:569–594`; `openspec/changes/document-kumiko-direction/design.md:392,786`; `openspec/changes/document-kumiko-direction/proposal.md:69`; `openspec/roadmap.md:22,40`)
- **Carried findings remain resolved.** Shared pin, right-strip focus, empty Tasks, delegated-work refusal, tool-card repaint, saved-subfolder migration and one checkout per tab remain covered in source or acceptance text. Direction A's path suggestion remains unapplied and non-blocking; A is a historical comparison. (`design/ux-pass-2026-11/_src/smoke.mjs:490–513,521–531,540–552`; `openspec/changes/document-kumiko-direction/design.md:674,678`; `openspec/changes/document-kumiko-direction/specs/workbench-layout/spec.md:397–411,447–457`; `design/ux-pass-2026-11/_src/a.html:143`)
- **Scratch wording, contrast and Jump remain resolved.** Both Scratch descriptions distinguish project-owned Tasks from the all-projects link. The contrast test includes the selected surface, and the Jump test checks the scroll request. (`design/ux-pass-2026-11/_src/index.html:126`; `design/ux-pass-2026-11/_src/final.html:364–367`; `design/ux-pass-2026-11/_src/smoke.mjs:480–488,607–611`)

## Verdict

FULL and `skip_specs: true` remain appropriate. No milestone split change is needed. Revise the sleep admission contract before handing off `surface-sleep`: a later prompt mark alone cannot authorize unattended close. Fix the non-Git mockup entry points and do not treat Agents-mode widening as an owner decision already made.

VERDICT: REVISE  
CHANGES_APPLIED: n/a