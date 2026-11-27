# Tasks

## Test map

The change sets `skip_specs: true` and has no scenarios to map. Each task names the check that verifies it.

| Requirement | Scenario | Test file | Test name | State |
|---|---|---|---|---|
| none (`skip_specs: true`) | none | n/a | `openspec validate replan-ux-direction --strict` and `openspec validate document-kumiko-direction` | n/a |
| none (mockup behaviour, added after pre-ship rounds 3 to 12) | first launch in Scratch; deep links, and a crafted fragment that sets nothing; per-checkout Files (worktree trees), Sessions and Changes; Resume, Start, and Resume after its chat closes; Tasks kept across sibling checkouts; separate drafts for started chats; Needs you answers, Deny in place with only OMP's one-shot choices, and the bell; each agent chat; the drawer draft; Scratch Tasks; waking behind Tasks, across a mode change, two at once and with every tab closed; a plan's own Done records; closing Planning and Projects Tasks by button and Escape; inherited names and a scroll link without the streaming chat ignored; a link of rejected fields opening like a bare launch; Agents mode restoring its chat; a linked right panel kept per checkout; New worktree twice; Resume on PR #51; a closed chat retiring its request; the Tasks query and focus surviving a background wake; new terminals in their own folder; tab ids with a clock that never moves; Planning Tasks link filters kept out of Projects; the woken chat shown as a running idle session; ended terminals offering Start shell in their folder; milestone outcomes only where the sample has them; no sample tasks, agents, requests or plans on first launch; a Tasks link to a sleeping checkout staying on Tasks; an unpinned streaming chat keeping its place across a repaint and a tab switch; the wake bar's terminal step naming Start shell; no sample activity in the first-launch title and status bars; one folder path per worktree in its terminals and the status bar; Escape closing the Start dialog before Tasks; any scroll up pausing the streaming chat, and Jump's smooth scroll not undoing the jump; a tool card opening on its click and staying open across a tab switch; keyboard focus on a Tasks button, and on a right-strip icon whose action changes, surviving a repaint; the Tasks query's caret and selection surviving a background wake; a replayed stream still following; Keep awake covering a project's main checkout and worktrees, with the project menu reading the same pin; closing the only running or just-started chat clearing its checkout's working state; an answered request leaving only its own plan's Needs you; a milestone page listing only its own changes; the Start dialog taking focus, making the page behind inert and returning focus on Escape; the strong border meeting 3:1 against the base, raised and sunken surfaces; other plans' overviews showing their own agents and requests, Blackgrid's included, and no Kumiko activity; Scratch Tasks listing all projects with no scope toggle; no sample plan in the first-launch Planning Tasks link and its empty Tasks view | `design/ux-pass-2026-11/_src/smoke.mjs` | `node design/ux-pass-2026-11/_src/smoke.mjs` (67 checks in a stub DOM, not a browser: each clicks a control the page rendered, sends Escape to its keydown listener, or dispatches a scroll event on the streaming chat; a repaint clears the stub's focus and makes a new streaming scroll element, so the focus checks fail without `.focus()` and the reading-place check fails without its restore; the Files checks read only the right panel, up to the status bar; a removed dialog is gone from the stub; CSS and layout are not checked; the background-wake query path, the change list's sideways scroll at 1280 px, and the same transcript text at the top of the streaming chat before and after a tab switch with tool cards open, following kept through a replay that shortens the transcript, and the Start dialog's focus and inert page were also checked once in Orca's browser) | passing |

## 1. Roadmap

- [x] 1.1 Verify A1: `gh pr diff 51 --name-only` at head `b537662` does not list `openspec/roadmap.md`, so change 5 does not edit the roadmap as of 2026-11-27. (A diff against `origin/main` could not show this, because the PR is not merged.) A later push to PR #51 can still change it.
- [x] 1.2 Rewrite the M2 section of `openspec/roadmap.md`: changes 1 to 5 unchanged; changes 6 to 14 in the order of design D1, D2, D3 and D7, each with its prerequisites and a "UI evidence" line for UI changes; the screenshot rule (D9); exit criteria that each name how they are checked. Verify by reading the section against design D1 to D3, D7 and D9.
- [x] 1.3 Rewrite Next (M3, personal agents and planning, D6) as a paragraph with the intended order and no `Split agreed` line, and Later with jj workspaces and the transcript journal (D8), plans in M4 (D5) and Needs you in M5. Verify that each link in the file resolves to a tracked path.

## 2. Strategy

- [x] 2.1 Fix `openspec/strategy.md`: Codex through the native App Server (ADR 0015) and OMP through native RPC (ADR 0016); personal agents in the agent track; "project" and "plan" as in design D5; first use opens Scratch. Verify with `grep -n "Codex (ACP)\|read-only chat role" openspec/strategy.md`, which must print nothing.

## 3. Direction record

- [x] 3.1 Add decisions D56 to D66 to `openspec/changes/document-kumiko-direction/design.md`: naming, per-checkout surfaces, sleep, the frame, streaming, themes, personal agents, the Tasks view, plans, transcripts and jj workspaces. Update the status lines of D5, D6, D8, D28, D30, D41 and D54 to name what supersedes them. Verify that every superseded note names an existing D-entry or ADR.
- [x] 3.2 Rewrite the parked `specs/workbench-layout/spec.md` as design D10 names: the frame and Tasks scope, the right panel's scope, the Tasks entry point, and the three requirements renamed for per-checkout surfaces and Scratch, and put the superseded note in the Purpose of `specs/discussion-authority/spec.md`. Verify with `openspec validate document-kumiko-direction`.

## 4. Checks

- [x] 4.1 Run `ce-noslop` in `mode:edit` on the rewritten roadmap and strategy sections and on D56 to D66, keeping every fact, name and link. Verify with `openspec validate replan-ux-direction --strict` and `openspec validate document-kumiko-direction`.

## Workflow follow-up

- Pre-ship review of `main...feat/replan-ux-direction`.
- Stop for the owner's review before any push, PR or archive.
