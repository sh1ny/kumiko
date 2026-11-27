# Design

## Triage

This change edits planning documents only. Each trigger was checked against what the change touches: no Dart, no store schema, no protocol message and no built spec.

| Trigger | Applies? | Evidence |
|---|---|---|
| T1 Components (new component, or 3+ with directed relationships) | No | No component is added or rewired; the changes the roadmap lists triage their own components. |
| T2 State (persistent state, caches, 3+ state machine) | No | No stored state or format changes. The per-surface layout is designed by `project-surfaces`. |
| T3 Concurrency (background work, workers/isolates, async, retries) | No | No code runs. |
| T4 Boundaries (data format, migration, shared interface, IPC, external) | No | No format, protocol or built spec (`openspec/specs/`) changes; `skip_specs: true`. |
| T5 Volume (grows without a fixed bound) | No | Nothing grows. |
| T6 Risk (security, money, data loss, unrecoverable user data) | No | No behaviour changes. The plan keeps D29's local-only boundary and states it again for transcripts (direction D65). |

TIER: LIGHT

## Context

What the plan says today, and what the code does:

- The roadmap's M2 lists changes 6 to 9 as the Git panel, Files, quick-open and the read-only agent (`openspec/roadmap.md:25-28`). Its Git exit criterion says the panel follows the *selected* workspace (`openspec/roadmap.md:13`), while D5 says it follows the *focused* one (`openspec/changes/document-kumiko-direction/design.md:83`).
- D28 says clicking a project restores that project's own tabs and splits (`openspec/changes/document-kumiko-direction/design.md:340`). The built spec says selecting a workspace only moves focus and leaves the tab strip alone (`openspec/specs/workbench-layout/spec.md:19-32`), and the code does that (`packages/desktop/lib/src/workbench_controller.dart:1225-1231`). The stored layout has one tab list for all workspaces, with `sidebar.selected` naming the workspace new tabs bind to (`docs/adr/0011-workbench-tabs-contain-panes.md:21`).
- D30 keeps a Personal working set (`openspec/changes/document-kumiko-direction/design.md:360`). The owner dropped it on 27 November.
- The strategy and D6 say Codex uses ACP (`openspec/strategy.md:43`, `openspec/changes/document-kumiko-direction/design.md:91`). The architecture says Codex uses the native App Server (`openspec/architecture.md:43`, ADR 0015).
- Every agent event reaches the root: `WorkbenchController` forwards the agent controller's notifications (`packages/desktop/lib/src/workbench_controller.dart:197`), and the workbench page rebuilds from that controller (`packages/desktop/lib/src/workbench_page.dart:85-86`). That is the whole-page rebuild the streaming fix removes.
- Widgets already take colours from the Material colour scheme. One colour literal exists in `packages/desktop/lib/src` (`packages/desktop/lib/src/workbench_page.dart:401`, `Colors.transparent`), so moving to semantic tokens is a small change today and grows with every widget added before it.

The owner's decisions are recorded in the Mastermind project note and in `design/ux-pass-2026-11/index.html`, which this change brings into the repo. The proposal lists them.

## Decisions

### D1: Streaming first, then the theme foundation, then per-project surfaces

- **Choice:** After change 5: `session-streaming`, then `theme-tokens`, then `project-surfaces`. The owner ordered streaming before more UI is built. The theme foundation goes before the surfaces so the new frame (title bar, project rows, header line, right panel) is built on tokens from its first commit. Today there is one colour literal to move, so the foundation is small.
- **Rejected:** The theme with or after the surfaces, because every widget the surfaces change adds would then be restyled a second time, and that change is already the largest on the list.
- **Reversal cost:** low
- **Important:** no
- **Chosen by:** agent

### D2: Split the surfaces work into three changes

- **Choice:** `project-surfaces` (rename to projects, worktrees under projects, one surface per checkout, selection restores it, row status, header line, Scratch), `surface-sleep` (sleep, pin, wake), and `mode-switch-and-needs-you` (title bar switch, quick links, Agents mode's Needs you list).
- **Rejected:** One change for the whole frame, because the Codex change grew to about 40k lines and needed more than 15 pre-ship rounds, and the owner asked for changes of about one PR.
- **Reversal cost:** low
- **Important:** no
- **Chosen by:** agent

### D3: In M2, the switch shows only modes that have content

- **Choice:** The switch ships in M2 with Projects and Agents. Agents mode lands on Needs you: every waiting permission request and question from any project's chats, answerable in place. The personal agents in M3 add the crew, the drawer and the permissions matrix. The Planning segment appears with Planning mode in M3, and the Tasks quick link with the Tasks view. No segment or link is shown disabled or as "coming soon", which D30 already rules out for the launcher.
- **Rejected:** All three segments in M2 with empty Agents and Planning modes, because a mode that leads nowhere is the clutter D30 rejects. Also rejected: no switch until M3, because with one surface per project the user needs one place to see what waits in hidden projects.
- **Reversal cost:** low
- **Important:** yes (changes what users see)
- **Chosen by:** agent

### D4: Scratch replaces Personal

- **Choice:** Terminals and notes outside any project live in Scratch, listed under "Outside projects". Scratch is a surface like a checkout, with no Git, no plan and no Tasks, and it follows the same sleep rules. D41's "work without creating anything" still holds; what the first launch shows (the design pass opens Scratch with **New terminal**) is an open question. Agent chats outside a project live in Agents mode.
- **Rejected:** A terminal and notes tab inside Agents mode, and opening the home folder as an ordinary project (the other two options in the design pass). The first mixes terminals into the agents' view; the second puts Git and Tasks on a folder that is not a repo.
- **Reversal cost:** medium (the first-launch behaviour and the stored layout follow from it)
- **Important:** yes (changes what users see)
- **Chosen by:** user (owner confirmation on Itsaplan item 106: "Yes, Scratch"). What the first launch shows is still open.

### D5: "Project" means a repo; the planning container is a "plan"

- **Choice:** A project is one repo with its checkouts. A checkout is the project's main folder or one of its git worktrees (jj workspaces later). A plan is the planning container of M3 and M4: one per project by default, able to list several projects. The older direction text uses "workspace" for a checkout and "project" for a plan. D56 records the mapping, and the old text is not rewritten.
- **Rejected:** Keeping "project" for the planning container and calling repos "workspaces", because the owner renamed workspaces to projects. Also rejected: rewriting every D-entry in the parked record, because that touches about 40 decisions for a wording change and makes the record's history harder to follow.
- **Reversal cost:** medium (later changes, the UI and the M4 sharing model use these words)
- **Important:** yes (binds future changes)
- **Chosen by:** user (the rename, 2026-11-27), agent (the word "plan" and the mapping note)

### D6: Personal agents and Planning mode form M3

- **Choice:** M3 becomes "Personal agents and planning". Personal agents come first, since Agents mode and the agent drawer build on M2's Needs you list, and Planning mode follows it. Planning mode is the UI for the old M3 scope: plans, tasks with subtasks, views, milestones, roadmap and documents (D31 to D36, D11, D49 to D52). The local tasks it adds then appear in the Tasks view beside GitHub issues. Next stays a paragraph, with the intended order written in prose and no `Split agreed` line.
- **Rejected:** A separate milestone for personal agents with every later milestone renumbered, because the owner's decisions and the design pass refer to the team server as M4.
- **Reversal cost:** low
- **Important:** yes (changes what users see)
- **Chosen by:** agent

### D7: The Tasks view is the last M2 change

- **Choice:** `tasks-view` comes after quick-open. It lists GitHub issues and PRs for the selected project, can be widened to all projects, and opens over the project. Start asks each time whether to create a new worktree or use the main checkout, then opens a chat there. It reads GitHub through the same connection the Git panel uses for branch PRs, and the change's own design chooses that connection.
- **Rejected:** Moving it to M5 with the GitHub/GHES integration, because the owner wants Tasks in the frame now, as Orca has, and D5 already brings GitHub PR reads into M2.
- **Reversal cost:** low
- **Important:** no
- **Chosen by:** user (order), agent (milestone)

### D8: jj workspaces and a transcript journal go to Later

- **Choice:** jj workspaces are a Later line: they appear as checkout rows beside git worktrees and need D5's per-backend SCM. A local transcript journal is a Later line too, only if adopted: it would reverse "transcripts are never stored", and D65 says it would stay on the user's PC.
- **Rejected:** Putting jj into M2's surfaces, because D5 deferred jj SCM and the surfaces change only has to leave room for another checkout kind.
- **Reversal cost:** low
- **Important:** no
- **Chosen by:** user (jj later, local-only transcripts), agent (placement)

### D9: The screenshot rule is a roadmap rule, repeated in each UI entry and in an exit criterion

- **Choice:** The roadmap states the owner's rule once, above the M2 changes. Each UI change entry ends with "UI evidence", and an M2 exit criterion checks that every UI change posted screenshots or a clip to its Itsaplan issue before it was called ready.
- **Also:** the owner asked for the rule in `AGENTS.md` too (Itsaplan item 106: "Yes, AGENTS.md too"), so every agent reads it.
- **Rejected:** Only a note in `AGENTS.md`, because the roadmap is what each change's proposal reads and quotes.
- **Reversal cost:** low
- **Important:** no
- **Chosen by:** user (the rule), agent (where it is written)

### D10: Reword the contradicting direction requirements; mark the read-only spec superseded

- **Choice:** In the parked `specs/workbench-layout/spec.md`, rewrite "Direct project navigation restores its personal working set", "Direct workspace navigation activates its parent context" and "Personal work does not require a project" for per-checkout surfaces and Scratch, and rewrite the frame in "The workbench separates navigation working views and contextual tools" for D59, and "Contextual tools preserve their project and workspace scopes" for the selected checkout (added after pre-ship review rounds 1 and 2). The Scratch requirement keeps the projectless guarantee normative and leaves Scratch itself as a proposal until the owner confirms it. In `specs/discussion-authority/spec.md`, put a superseded note at the top of the Purpose, pointing to D62. The personal agents change writes that capability again.
- **Rejected:** Rewriting `discussion-authority` now, because the permissions model of personal agents has no design yet, and a rewrite would fix one before the owner has seen it.
- **Reversal cost:** low
- **Important:** no
- **Chosen by:** agent

### Decision summary

| # | Decision | Choice | Rejected | Reversal cost | Important | Chosen by |
|---|---|---|---|---|---|---|
| S1 | Change shape | Planning-only OpenSpec change, manual gate check | Plain `docs/` roadmap commit | low | no | agent |
| S2 | Fixing stale text | Amend the parked change (D56-D66, superseded notes), fix strategy in place | New ADR now | low | yes | agent |
| S3 | Personal agents milestone | Move to M3 | Keep as last M2 change | low | yes | agent |
| D1 | Order after change 5 | Streaming, theme tokens, surfaces | Theme with or after surfaces | low | no | agent |
| D2 | Surfaces split | Three changes | One change | low | no | agent |
| D3 | Mode switch in M2 | Projects and Agents (Needs you); no empty modes | All three segments now; no switch until M3 | low | yes | agent |
| D4 | Work outside projects | Scratch under "Outside projects"; first-launch view open | Agents-mode tab; home folder as project | medium | yes | user |
| D5 | Naming | Project = repo, checkout = folder or worktree, plan = planning container | Keep old words; rewrite all D-entries | medium | yes | user, agent |
| D6 | M3 | Personal agents, then Planning mode; Next as a paragraph | Separate milestone, renumbering | low | yes | agent |
| D7 | Tasks view | Last M2 change, GitHub via the PR connection | Move to M5 | low | no | user, agent |
| D8 | jj and transcripts | Later lines | jj in M2 surfaces | low | no | user, agent |
| D9 | Screenshot rule | Roadmap rule, per-entry line, exit criterion, and `AGENTS.md` | Only `AGENTS.md` | low | no | user, agent |
| D10 | Parked specs | Reword three workbench-layout requirements; superseded note on discussion-authority | Rewrite discussion-authority now | low | no | agent |

## Assumptions

- **A1:** Change 5 (`omp-rpc-qualification`, PR #51) will not edit the roadmap's M2 Changes list or exit criteria. Not checked because it is on another branch and still open. Depends on it: task 1.1. If it does, the two roadmap edits are merged by hand at whichever PR lands second.

## Carried constraints

None. Every fact this change settles is written by its own tasks into the roadmap, the strategy or the direction record, where later changes read it.
