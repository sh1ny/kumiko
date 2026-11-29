# Design

## Triage

The planning documents (roadmap, strategy, direction record) trip no trigger: they hold no code, state or format. The change also brings in the design pass and edits it in review rounds 3 to 5, and that is runnable browser code: `design/ux-pass-2026-11/_src/kit.js` and five page scripts, inlined by `build.mjs` into five self-contained pages, plus `smoke.mjs`. Pre-ship review 5 (F10) pointed out that the first triage ignored it. Re-checked against that code, five triggers apply to the mockups, so the change is FULL. None of it ships in the Flutter app or the host.

| Trigger | Applies? | Evidence |
|---|---|---|
| T1 Components (new component, or 3+ with directed relationships) | Yes, mockups | `build.mjs` inlines `kit.css` and `kit.js` into each of five pages (`design/ux-pass-2026-11/_src/build.mjs:9-17`); `index.html` links into the others by fragment; `smoke.mjs` loads the built `final.html` (`design/ux-pass-2026-11/_src/smoke.mjs:14-16`). No component of the app is added. |
| T2 State (persistent state, caches, 3+ state machine) | Yes, mockups | The view of a checkout moves between surface, tasks and wake (`design/ux-pass-2026-11/_src/final.html:149-165`), and a checkout is asleep, waking or awake (`design/ux-pass-2026-11/_src/final.html:169-178`). Nothing persists: a reload restores the sample data. |
| T3 Concurrency (background work, workers/isolates, async, retries) | Yes, mockups | A 550 ms wake interval per checkout (`design/ux-pass-2026-11/_src/final.html:169-178`) and the 70 ms stream interval (`design/ux-pass-2026-11/_src/kit.js:378`) run while the user clicks. |
| T4 Boundaries (data format, migration, shared interface, IPC, external) | Yes, mockups | The URL fragment is an input from outside the page: links in `index.html` and any pasted link set state through `K.init` (`design/ux-pass-2026-11/_src/kit.js:704-726`). No app format, protocol or built spec changes; `skip_specs: true`. |
| T5 Volume (grows without a fixed bound) | Yes, mockups | Every click on New tab or Start adds a tab, and every rendered composer adds a draft entry (`design/ux-pass-2026-11/_src/kit.js:648-675`); nothing caps them within one page load. |
| T6 Risk (security, money, data loss, unrecoverable user data) | Yes, mockups | Review 5's F1 showed a crafted link could run script in the page. The plan itself keeps D29's local-only boundary and states it again for transcripts (direction D65). |

TIER: FULL

## Context

What the plan said on `main` before this change, and what the code does. Citations of the roadmap, the strategy and the direction record are to their `main` versions, which this change rewrites:

- The roadmap's M2 lists changes 6 to 9 as the Git panel, Files, quick-open and the read-only agent (`main:openspec/roadmap.md:25-28`). Its Git exit criterion says the panel follows the *selected* workspace (`main:openspec/roadmap.md:13`), while D5 says it follows the *focused* one (`main:openspec/changes/document-kumiko-direction/design.md:83`).
- D28 says clicking a project restores that project's own tabs and splits (`main:openspec/changes/document-kumiko-direction/design.md:340`). The built spec says selecting a workspace only moves focus and leaves the tab strip alone (`openspec/specs/workbench-layout/spec.md:19-32`), and the code does that (`packages/desktop/lib/src/workbench_controller.dart:1225-1231`). The stored layout has one tab list for all workspaces, with `sidebar.selected` naming the workspace new tabs bind to (`docs/adr/0011-workbench-tabs-contain-panes.md:21`).
- D30 keeps a Personal working set (`main:openspec/changes/document-kumiko-direction/design.md:360`). The owner dropped it on 27 November.
- The strategy and D6 say Codex uses ACP (`main:openspec/strategy.md:43`, `main:openspec/changes/document-kumiko-direction/design.md:91`). The architecture says Codex uses the native App Server (`openspec/architecture.md:43`, ADR 0015).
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

- **Choice:** `project-surfaces` (rename to projects, worktrees under projects, one surface per checkout, selection restores it, row session status, header line with branch and session status, Scratch; the rows' and header's Git indicators come with Git in `project-git-and-session-history`, owner decision 2026-11-28), `surface-sleep` (sleep, pin, wake), and `mode-switch-and-needs-you` (title bar switch, quick links, Agents mode's Needs you list).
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

- **Choice:** Terminals and notes outside any project live in Scratch, listed under "Outside projects". Scratch is a surface like a checkout, with no Git, no plan and no project Tasks; its Tasks link opens Tasks for all projects (owner decision), and it follows the same sleep rules. A first launch opens Scratch, empty, with **New terminal**, so D41's "work without creating anything" still holds. A deep link that names a destination opens that destination instead; a link that sets only display options, such as a hidden right panel or a Tasks filter, still opens Scratch, and an Agents or Planning field names a destination only together with its mode. Agent chats outside a project live in Agents mode.
- **Rejected:** A terminal and notes tab inside Agents mode, and opening the home folder as an ordinary project (the other two options in the design pass). The first mixes terminals into the agents' view; the second puts Git and Tasks on a folder that is not a repo.
- **Reversal cost:** medium (the first-launch behaviour and the stored layout follow from it)
- **Important:** yes (changes what users see)
- **Chosen by:** user (owner decisions on Itsaplan item 106: "Yes, Scratch" and, for the first launch, "Scratch, empty, with New terminal (as designed)").

### D5: "Project" means a repo; the planning container is a "plan"

- **Choice:** A project is one repo with its checkouts, or one folder without a repository with its single checkout (the built `execution-workspaces` spec keeps such folders openable). A checkout is the project's main folder or one of its git worktrees (jj workspaces later). A plan is the planning container of M3 and M4: one per project by default, able to list several projects. The older direction text uses "workspace" for a checkout and "project" for a plan. D56 records the mapping, and the old text is not rewritten.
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

- **Choice:** `tasks-view` comes after quick-open. It lists GitHub issues and PRs for the selected project, can be widened to all projects, and opens over the project. In a Git project, Start asks each time whether to create a new worktree or use the main checkout, then opens a chat there. Start in a folder with no repository comes with M3's local tasks, because a folder has no GitHub items (owner decision, 2026-11-28, Itsaplan item 106). It reads GitHub through the same connection the Git panel uses for branch PRs (roadmap change 11 names that lookup), and the change's own design chooses that connection. From Scratch, from a folder project with no repository and in Agents mode it lists all projects (owner decisions).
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

- **Choice:** In the parked `specs/workbench-layout/spec.md`, also point the Tasks entry at the left pane's quick link and add the per-mode Tasks scope (pre-ship review 5). Rewrite "Direct project navigation restores its personal working set", "Direct workspace navigation activates its parent context" and "Personal work does not require a project" for per-checkout surfaces and Scratch, and rewrite the frame in "The workbench separates navigation working views and contextual tools" for D59, and "Contextual tools preserve their project and workspace scopes" for the selected checkout (added after pre-ship review rounds 1 and 2). The Scratch requirement makes Scratch normative, with the first launch the owner chose (D4). In `specs/discussion-authority/spec.md`, put a superseded note at the top of the Purpose, pointing to D62. The personal agents change writes that capability again.
- **Rejected:** Rewriting `discussion-authority` now, because the permissions model of personal agents has no design yet, and a rewrite would fix one before the owner has seen it.
- **Reversal cost:** low
- **Important:** no
- **Chosen by:** agent

### D11: The mockups stay a runnable reference, checked by a smoke script run by hand

- **Choice:** The design pass stays in the repository as clickable pages. Review rounds fix the flows the reviews name, validate every deep-link field, and add a check to `design/ux-pass-2026-11/_src/smoke.mjs` for each fix, which clicks the rendered controls in a stub DOM. The script runs by hand and is listed in the test map; `mise run check` does not run it.
- **Rejected:** Adding the script to `mise run check`, because the gate would then need Node for pages that the changes in the roadmap replace with the real UI; and dropping the pages from the repository, because each M2 UI change quotes them.
- **Reversal cost:** low
- **Important:** no
- **Chosen by:** agent
- **Narrowed by D12:** from round 105, this change's fix rounds target the plan text and places where `final.html` contradicts a decision.

### D12: Freeze directions A, B and C; review the plan and the final mockup only

- **Status:** Owner decision, 2026-11-29 (Itsaplan item 106): "Freeze A/B/C, review plan and final only".
- **Choice:** Directions A, B and C are earlier options, kept for history and not maintained. Each page shows a banner saying so, `index.html` says so above the comparison, and `smoke.mjs` skips every check that boots one of them. From round 105 this change's own fix rounds changed the plan text (roadmap, strategy, proposal, the design decisions in both OpenSpec changes, the specs and the `AGENTS.md` rule) and places where `final.html` contradicts a decision: it shows something happening that the plan rules out, or shows the opposite of what the plan decides. By owner decision (2026-11-29, Itsaplan item 106: "Yes, then stop at a clean round"), the mockups' tab closing, close warnings and chat history were left to change 8, where D7 and the built `workbench-layout` close rule decide them; plan text about them was still corrected here. A decision `final.html` does not demonstrate counts as an omission, not a contradiction (coordinator's ruling, 2026-11-29): the plan text is the authority for it. The rounds did not set out to fix directions A, B and C, keyboard focus, drawer and repaint polish in the mockups, the smoke harness's rigour, sample-data consistency, or the host internals deferred to change 9; what they found there is recorded in *Notes for change 8's builder* below. This decides what this change maintains. It is not an instruction to any reviewer, who may report any defect.
- **Rejected:** Fixing every mockup flow a review names (D11 as first written), because 104 rounds kept finding new polish in the three superseded directions while the plan text had settled.
- **Reversal cost:** low
- **Important:** yes
- **Chosen by:** owner

### Decision summary

| # | Decision | Choice | Rejected | Reversal cost | Important | Chosen by |
|---|---|---|---|---|---|---|
| S1 | Change shape | Planning-only OpenSpec change, manual gate check | Plain `docs/` roadmap commit | low | no | agent |
| S2 | Fixing stale text | Amend the parked change (D56-D66, superseded notes), fix strategy in place | New ADR now | low | yes | agent |
| S3 | Personal agents milestone | Move to M3 | Keep as last M2 change | low | yes | agent |
| D1 | Order after change 5 | Streaming, theme tokens, surfaces | Theme with or after surfaces | low | no | agent |
| D2 | Surfaces split | Three changes | One change | low | no | agent |
| D3 | Mode switch in M2 | Projects and Agents (Needs you); no empty modes | All three segments now; no switch until M3 | low | yes | agent |
| D4 | Work outside projects | Scratch under "Outside projects"; first launch opens it empty, with New terminal, unless a deep link names a destination | Agents-mode tab; home folder as project | medium | yes | user |
| D5 | Naming | Project = repo, checkout = folder or worktree, plan = planning container | Keep old words; rewrite all D-entries | medium | yes | user, agent |
| D6 | M3 | Personal agents, then Planning mode; Next as a paragraph | Separate milestone, renumbering | low | yes | agent |
| D7 | Tasks view | Last M2 change, GitHub via the PR connection | Move to M5 | low | no | user, agent |
| D8 | jj and transcripts | Later lines | jj in M2 surfaces | low | no | user, agent |
| D9 | Screenshot rule | Roadmap rule, per-entry line, exit criterion, and `AGENTS.md` | Only `AGENTS.md` | low | no | user, agent |
| D10 | Parked specs | Reword three workbench-layout requirements; superseded note on discussion-authority | Rewrite discussion-authority now | low | no | agent |
| D11 | Mockup checks | Fix each flow a review names, with a smoke check run by hand (narrowed by D12) | `smoke.mjs` in `mise run check`; drop the pages | low | no | agent |
| D12 | Review scope | Freeze A, B and C; review the plan text and whether `final.html` shows the decisions | Keep fixing every mockup flow a review names | low | yes | owner |

## Assumptions

- **A1:** Change 5 (`omp-rpc-qualification`, PR #51) will not edit the roadmap's M2 Changes list or exit criteria. Checked on 2026-11-27 against the PR's own diff at head `b537662`: it does not touch `openspec/roadmap.md`. The PR is still open and can change before it merges. Depends on it: task 1.1. If it does, the two roadmap edits are merged by hand at whichever PR lands second.

## Carried constraints

Every fact this change settles is written by its own tasks into the roadmap, the strategy or the direction record, where later changes read it. These constraints from accepted ADRs bind the changes it plans:

- ADR 0009 decision 2: a stored layout format changes only through a store migration with a schema version bump, in one transaction, and the store refuses a newer version, so older builds cannot overwrite it. Binds `project-surfaces` (direction D56).
- ADR 0011 decision 7: its amendment to ADR 0009 decision 2 allowed discarding layouts only for format 1 in the store v4 migration. The exception does not carry forward: `project-surfaces` converts every layout under ADR 0009, and every other part of decision 2 holds.
- ADR 0012 decision 2: transcript data and priority control travel on separate channels, and control never waits behind data. ADR 0018 decision 4 limits this for OMP: an approval not yet read from OMP's native output can wait behind that run's output when its host queue is full. Binds `session-streaming` (direction D60).
- ADR 0018 decision 1: OMP cards offer only OMP's one-shot choices, and Kumiko never sends a remembered approval, from a visible control or in an outgoing reply. Binds `mode-switch-and-needs-you`.
- ADR 0014 decision 7: the read-to-close race it accepts covers only a close the user asked for. Binds `surface-sleep`, which ends shells only through one host request that the host admits for all of a surface's shells or none, each with current prompt evidence and no running job and with no agent turn, permission, child agent or unfinished OMP delegated work active, shows a shell as ended only once the host confirms it stopped, and treats host loss as its own outcome, matching each pane to its own containment unit after reconnect through a pairing the desktop records before it sends the request (direction D58, owner decisions).

## Diagrams (FULL)

T1, how the mockup files relate:

```mermaid
flowchart LR
  css[kit.css] --> build[build.mjs]
  kit[kit.js] --> build
  src["a.html, b.html, c.html, final.html, index.html"] --> build
  build --> pages["five built pages"]
  index[index.html] -- "fragment links" --> pages
  smoke[smoke.mjs] -- "loads and clicks" --> final[built final.html]
```

T2, a checkout's sleep state and its view in `final.html`:

```mermaid
stateDiagram-v2
  [*] --> Awake
  Awake --> Asleep: sample data only (the mockup has no sleep timer)
  Asleep --> Waking: select, deep link, or a mode change back to Projects
  Waking --> Awake: fourth step
  state Waking {
    [*] --> WakeBar: selected, shown with the thin bar
    WakeBar --> Elsewhere: Tasks, another mode or checkout
    Elsewhere --> WakeBar: back to the checkout
  }
```

T3, a wake overlapping other clicks:

```mermaid
sequenceDiagram
  participant U as User
  participant G as K.go
  participant W as wake interval (550 ms)
  U->>G: select a sleeping checkout
  G->>W: start, unless one already runs for it
  U->>G: open Tasks
  W->>W: step; paints only while its wake bar shows
  W->>G: fourth step: finishWake, then the view changes only if the wake bar shows
```

T4, the fragment boundary:

```mermaid
flowchart LR
  frag["#k=v&..."] --> init[K.init]
  init -- "field in FRAGMENT and value accepted" --> state[K.state]
  init -- "anything else" --> drop[ignored]
  frag -- "start: a Git project's id" --> start[K.startTask]
  frag -- "start: a folder project or an unknown id" --> drop
  init -- "an Agents or Planning field without its mode" --> drop
  init -- "no destination: nothing accepted, or only options such as rpHidden, a Tasks filter or scroll" --> bare["bare launch: empty Scratch"]
```

## State & Ownership (FULL)

All state is in memory and lasts one page load. A reload rebuilds it from the sample data.

| State | Owner (sole writer) | Lifetime | Invalidation / rebuild | Authoritative copy |
|---|---|---|---|---|
| `K.state` (mode, checkout, view, panels) | `K.go`, and `K.init` once at load (`design/ux-pass-2026-11/_src/final.html:149-165`, `design/ux-pass-2026-11/_src/kit.js:708-726`) | page load | every `K.go` repaints | itself |
| `CHECKOUTS[co].asleep` | sample data sets it; `finishWake` clears it (`design/ux-pass-2026-11/_src/kit.js:688`). In `final.html`, Start, a new chat and a new terminal for a sleeping checkout queue their launch in `HELD` and start the wake, and `finishWake` runs the queue (`design/ux-pass-2026-11/_src/final.html`, `held`) | until woken | the wake interval stops on its next tick once cleared (`design/ux-pass-2026-11/_src/final.html:172`) | itself |
| `WAKE[co]` (wake progress) | the wake interval for that checkout (`design/ux-pass-2026-11/_src/final.html:169-178`) | while waking | deleted when the wake ends or the checkout is woken another way | itself |
| `SURF[co]` (tabs, active tab) | `K.tab`, `closeTab`, `newTab`, `openChat`, `startIn` | page load | none needed | itself |
| `DRAFTS` (composer text by checkout and chat session for a chat, so a draft follows a moved chat, and by checkout, tab and pane otherwise) | `K.paint`, which saves before and restores after each repaint (`design/ux-pass-2026-11/_src/kit.js:653-666`) | page load | a draft key names its chat session or pane, so a new chat or pane starts empty | the textarea while shown |
| `SCROLL_MEM` (scroll offsets) | `K.paint`, which saves the offsets of the view it replaces and restores those of the view it draws (`design/ux-pass-2026-11/_src/kit.js:642,655,663`) | page load | none needed: a key names what its container shows (the tab strip and right panel by checkout, agent or plan and panel tab; the left pane by mode; the centre by its view), so a view never reads another's offset | the scroll containers in the page |
| `RPS`, `TASKS_BY` (right panel per checkout, Tasks scope per mode) | the `K.go` override and `K.tasks` (`design/ux-pass-2026-11/_src/final.html:143-144`) | page load | none needed | itself |

## Failure & Visibility (FULL)

| Component | Fails / dies mid-operation → | Recovery | Retry safe? | Who finds out |
|---|---|---|---|---|
| A page script | An exception in a render leaves the page blank or stale | Reload | Yes, nothing persists | The person clicking; `smoke.mjs` reports the failing step |
| The wake interval | The checkout is woken another way, or every tab is closed | It stops on its next tick; finishing needs no tab | Yes | `smoke.mjs` checks both |
| `K.init` | An unknown or inherited field, or a value it does not accept | Ignored; the page opens as if the field were absent | Yes | `smoke.mjs` checks a crafted fragment and inherited names |
| `build.mjs` | A template lacks an include marker | The build names the template and marker and exits before writing that page; fix the source and rebuild | Yes | `build.mjs`'s marker check, then `node --check` on the page scripts and `smoke.mjs` |

## Resource Bounds (FULL)

| Queue / buffer / cache / transfer | Bound | At the bound | Timeout | At 10x / 100x |
|---|---|---|---|---|
| Tabs from New tab and Start | None within a page load | Each repaint renders every tab of the shown checkout | none | 100 tabs make one long strip; a reload resets it |
| `DRAFTS` | One entry per composer rendered | Entries are short strings | none | Negligible |
| Wake intervals | One per sleeping checkout; the sample data has one, tests add two | Each ends after four steps | four steps of 550 ms | n/a |
| Stream interval | One (`design/ux-pass-2026-11/_src/kit.js:378`) | Ends when the sample reply is done | sample length | n/a |

## Flow & State Gaps (FULL)

- **Out of order:** a wake that finishes while another view shows repaints it and keeps typed text and focus. Opening Tasks, another checkout or another mode while a checkout wakes leaves the wake running; coming back shows the wake bar again and does not restart it. Two checkouts wake at the same time, each with its own progress.
- **Partial completion:** closing every tab during a wake still finishes it. Start, a new chat or a new terminal in a sleeping checkout starts its wake and waits for the wake steps, then opens in the loaded view (D58).
- **Stale actions:** Resume shows only while the item's chat is open, in whichever tab it now is, and focuses that chat's pane; after the chat closes, the item offers Start again. Closing the chat behind a permission request retires the request from Needs you, and its count.
- **Restart mid-operation:** a reload drops every change and opens the first launch, or the deep link's view. The mockup does not model the stored layout; `project-surfaces` and `surface-sleep` design that.

## Mechanism Ledger (FULL)

| Mechanism | Built? | Why (harm nobody catches / expensive later) | Evidence that would change the call |
|---|---|---|---|
| Fragment whitelist in `K.init` | Yes | A shared link could run script in the page (review 5, F1) | none |
| Own-key checks on every fragment lookup | Yes | An inherited name such as `constructor` passed the whitelist and broke the page (design review, round 2) | none |
| Draft keys by checkout and chat session for a chat, and by checkout, tab and pane otherwise | Yes | A draft showed up in another started chat (review 5, F2) | none |
| Tab ids from a page counter | Yes | Two tabs made in one clock tick shared an id and a draft (review 6, F11) | none |
| The Tasks query kept as a draft with its focus | Yes | A background wake's repaint cleared what was typed (review 6, F12) | none |
| One wake interval per checkout, progress per checkout | Yes | A second select restarted or mixed the wakes | none |
| `smoke.mjs` clicking rendered controls | Yes | Calling handlers directly missed buttons that were not rendered (review 4, F12) | none |
| `smoke.mjs` in `mise run check` | No (D11) | The mockups change only in this change's review rounds | A later change edits the mockups |
| Stored mockup state | No | Sample data; a reload is the reset | none |

## Notes for change 8's builder

Review findings that D12 puts out of scope for this change. They describe the mockups, not the plan: change 8 and the later M2 changes build the real behaviour and decide each one there.

- The mockups restore keyboard focus after a repaint by matching a control's handler text or its `data-fk` key. The product needs its own focus model; the mockup's behaviour shows intent, not a design.
- A Start held while a sleeping checkout wakes closes an agent drawer opened meanwhile when the chat opens (pre-ship review 105); the product leaves the drawer open and opens the chat in the restored checkout, as it already does for Tasks and another mode.
- A project menu dismissed with Escape leaves its outside-click listener behind, so the opening click of the tab strip's + menu closes that menu at once (pre-ship review 112, P2). The + menu already closes only on clicks meant for itself; the product dismisses every menu the same way.
- Final's Tasks title search filters GitHub rows only; a local task that does not match stays listed (pre-ship review 104). The product applies one query to both sources.
- The sample data (projects, pull requests, issues, agents, saved chats) is illustrative. Counts and names need not agree across pages, and the product reads them from GitHub, the host and the runtimes.
- Directions A, B and C keep flows that were never finished, such as focus after some menu actions and per-checkout right panel state. Read `final.html` for the decided behaviour.
- `final.html` does not demonstrate every decision; the plan text is the authority for what it leaves out. Design review 96 and pre-ship review 99 named four, which the coordinator ruled are omissions rather than contradictions (2026-11-29):
  - A saved subfolder shown as a folder row under its checkout, with its own tabs, Files and Sessions and the checkout's Changes (D56 *Words* and *Saved subfolders*, D57).
  - Collapsing and reopening the left sidebar on its own, without switching modes or changing the work in view (D28, kept by D59; roadmap change 8).
  - A question from a coding chat answered in place from Needs you, including from a folded worktree, with the answer routed to that session (D3; roadmap change 10).
  - An Unavailable state in the permissions matrix for an action the runtime cannot enforce, shown apart from Never, which the owner forbids (D62).
- Closing tabs and keeping chat history are decided by D7 and the built `workbench-layout` close rule, not by the mockup. Design review 97 and pre-ship reviews 100 to 102 found the mockup wrong in the cases below, which the owner put in these notes (2026-11-29, Itsaplan item 106: "Yes, then stop at a clean round"). `final.html` was fixed for the first four in rounds 108 and 109, so change 8 can compare against it:
  - A chat paused for approval counts as a working agent, so closing its tab asks first, and Cancel keeps both the tab and its request.
  - One confirmation names every view in the tab that warns: the working agent and each terminal running a program. A shell at its prompt and an ended terminal close without asking.
  - Every chat a closed tab held stays in Sessions, idle or stopped, and a chat resumed from Sessions returns to its place.
  - Resume reopens the same saved conversation and session through its own runtime, never a fresh task.
  - Closing the active tab selects its right neighbour, or its left one when it was last, as the built `workbench-layout` spec says. `final.html` selects the first remaining tab instead (pre-ship review 102); this one is not fixed in the mockup.

## Risks / Trade-offs

- [Each review round reads further into the mockups and finds another flow] → D12 limits this change's fixes to the plan text and to places where `final.html` contradicts a decision; other findings are recorded in the notes for change 8's builder. Every earlier fix kept its smoke check, and the M2 changes build and test the real behaviour.
- [The mockups and the plan text drift apart] → The plan text is the authority; where the reviews found a difference, both were brought in line, and the M2 changes quote the plan text.

## ADRs

- **In force, constraining this change:** none for the mockups. ADR 0011 stays in force until `project-surfaces` records the ADR that supersedes its decision 3 (direction D57).
- **To record during apply:** none.
