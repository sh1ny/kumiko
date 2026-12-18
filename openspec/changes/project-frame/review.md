# Review

## Metadata

- **Round:** 2
- **Prior round:** Round 1 returned REVISE. It had one Critical (D7 blocked removal on an unreadable layout, against ADR 0021 decision 6), six Moderates (availability had two writers, a Git environment failure was undefined, a status requirement wasn't modified, carried constraints were missing, discovery paging had no ledger row, failure scenarios were missing) and six Suggestions.
- **Reviewer:** cross-model CLI (Claude CLI, claude-opus-5-5)
- **Reviewed:**
  - **Change artifacts:** `openspec/changes/project-frame/{proposal.md, design.md, review.md, specs/execution-workspaces/spec.md, specs/workbench-layout/spec.md, specs/desktop-host-protocol/spec.md, specs/local-store/spec.md}`
  - **Approved design:** `design/ux-pass-2026-11/project-frame-states.html` (sample data, helpers and STATES table, lines 1201–1364). The `project-surfaces.html` and `final.html` drawings were checked only through the design's references to them; round 1 read them in depth.
  - **Roadmap and ADRs:** `openspec/roadmap.md` (M2 changes 9–16); `docs/adr/0021`, and `0011` (decision 5)
  - **In-force specs:**
    - `openspec/specs/execution-workspaces/spec.md` (all)
    - `openspec/specs/workbench-layout/spec.md` (lines 1–130 and 360–520)
    - `openspec/specs/desktop-host-protocol/spec.md` (lines 1–60 and the requirement index)
  - **Source:**
    - `packages/host/lib/src/store/store.dart`, `workbench_store.dart`, `workspace_service.dart` (all)
    - `packages/host/lib/src/workspace_resolver.dart` (slots and timeouts)
    - `terminal/terminal_service.dart:195-239`
    - `agent/agent_service.dart:770-814, 936-995, 1430-1494`
    - `packages/host_protocol/lib/src/messages.dart:26-32, 280-309`; `frame_codec.dart:10-20`
    - `packages/domain/lib/src/layout/bounds.dart:37-39`
    - `packages/desktop/lib/src/workbench_page.dart:108-139, 495-549`; `launcher_link.dart:290-329`
  - **Tracking check:** I had only read-only tools, so I couldn't run `git ls-files`. Instead I checked every cited path against `.gitignore`: none is ignored and none is a symlink. The change directory itself is untracked; it is the subject of the review, not a citation.

<!-- This verdict covers only the contents reviewed. Editing proposal, specs or design afterward (other than applying Required Changes, or an edit confined to the proposal's `## Release Notes` section) voids it. -->

## Findings

**Round 1 findings, re-checked:**

- **Critical 1 is fixed.**
  - D7 now refuses removal only for tabs or a pending launch, and the confirmation names the unreadable copies that will be deleted.
  - The spec scenario *Unreadable saved copy* matches ADR 0021 decision 6 and `workbench_store.dart:241-255`.
- **Moderate 1 is fixed.**
  - D6 retires `workspace/check`. It keeps `workspace/changed` as the only publication, carried through both resolution and Git.
  - State & Ownership gives availability one writer, WorkspaceService.
  - The launch gates must require a verified folder.
- **Moderate 2 is fixed.** D8 covers missing Git, ownership refusal and unsupported Git, backed by the spec scenario *Git is unavailable across restarts*.
- **Moderate 3 is fixed.** There is now a MODIFIED delta for *The sidebar shows agent status for each workspace*, with a *Hidden failure* scenario.
- **Moderate 4 is fixed.** C5–C7 were added, each with one destination.
- **Moderate 5 is fixed.** The ledger has a paging row. It checks against `maxControlMessage = 1024 * 1024` (`frame_codec.dart:10`).
- **Moderate 6 is fixed.** *Host loss or chat failure* and *Cannot verify the containing checkout* were added.
- **Suggestions 1–6 are addressed.** The cascade clause is gone, preferences load separately, D8 names the Git executable and fsmonitor rule, containment is display-only, the delta link is fixed, and the filter box is noted as not adding search.

### Critical (blocking)

None.

### Moderate

1. **Continuing a saved chat bypasses the new "verified folder" launch gate.**
   - **What the design says:** "Both host launch paths (`terminal_service.dart:217-219`, `agent_service.dart:790-791`) must require verified available at admission."
   - **What the code shows:** There is a third path, `agent/continue`.
     - `continueSession` runs `_checkContinueTarget` (`agent_service.dart:938-972`), which checks only the saved target's directory identity and its cleanup state.
     - It never reads workspace availability, and it starts an adapter process in that folder.
     - The design doesn't say whether this path is gated or deliberately left open.
   - **Consequence:** After a restart, a folder can still be checking, or its repository check can have failed (`check-failed`). Choosing Continue on a saved chat there still starts an agent. This goes against:
     - the approved `check-failed` caption ("Nothing new starts here until a check succeeds");
     - D8's fail-closed rule;
     - the roadmap's "cannot be checked stays … unavailable".

   A builder following D6 literally would gate two paths and leave this one open.

2. **The 60 s deadline on `git worktree add` kills a write that is not idempotent.**
   - **What the design says:** Resource Bounds sets "60 s per write", and D7 says "Never infer that killing Git undid its filesystem writes."
   - **Why that fails:** On Windows, checking out a large repository can take longer than 60 s.
     - Git registers the worktree metadata and creates the branch before the checkout finishes.
     - Killing it on time leaves a registered, half-populated worktree, possibly with `index.lock` held, on a branch that is now taken.
   - **Consequence:**
     - On large repositories, New worktree turns an ordinary slow success into the *wt-uncertain* path.
     - The design forbids cleaning up the partial checkout, so the user must repair it by hand with `git worktree remove --force`.
     - The 10x/100x column covers only how many processes spawn, not how long the write takes as the repository grows.

3. **The scope of D8's Git rules isn't carried forward.**
   - **What D8 says:** "Disable `core.fsmonitor` and hooks for all invocations." It also requires a host-resolved executable.
   - **What C5 covers:** Only that probes are read-only and that no decision rests on Git's human-readable output.
   - **Why it matters:** Change 13 adds SCM actions the user asks for explicitly (for example, commits), where users expect their hooks to run. As written, "all invocations" either binds change 13 to turn hooks off or will be broken without anyone noticing.
   - **What is missing:** Neither the executable rule nor the hook/fsmonitor rule is in `## Carried constraints`, and its scope (probes and the creation write) isn't stated.

### Suggestions

1. **D6's `project/forget` row is missing a parameter.** It omits the "exact acknowledged unreadable IDs" that D7 says the host checks. Add the parameter so the wire contract, rated High reversal cost, matches D7.
2. **One scenario sits under the wrong requirement.** *Preferences load separately* is under *Project mutations report their actual outcome*, but loading preferences isn't a mutation. Move it under *Project operations require a compatible host*, or give it its own requirement.
3. **It is unclear who starts the startup checks.** D6 says "the desktop requests checks after loading the saved snapshot". It also says the host's startup pipeline replaces `startLoadChecks` (`workspace_service.dart:370-384`). State which side starts the startup checks, so 64 folders aren't probed twice.
4. **D8 doesn't say how the Git executable is found.** "Resolve a trusted absolute Git executable from the host installation environment" doesn't name the lookup. When a process is started without an absolute path on Windows, the system's default search includes the application directory and the current directory. Specify the lookup: PATH entries only, and absolute paths only. Record the Git for Windows layout you rely on as an Assumption.
5. **The MODIFIED *Saved workspaces are checked again on every start* narrows a scenario.** *Directory missing at reopen* now covers only a worktree Git still lists. Keep a plain-folder scenario as well, so today's no-Git case keeps an executable check.
6. **Builder notes (mockup polish):**
   - `menu-disc` draws *New worktree from this branch…* and *Check again* on a discovered row. The design's summary lists only *Open here*.
   - `remove-blocked` shows only tab counts. A pending launch, which also blocks under D7, needs a label.
   - `remove-confirm` has no line for the unreadable saved copies that D7 requires the dialog to name.

## Verdict

VERDICT: APPROVE_WITH_CHANGES

## Required Changes

1. **Gate continued chats (Moderate 1).**
   - **In design.md D6:** Replace "Both host launch paths (`packages/host/lib/src/terminal/terminal_service.dart:217-219`, `packages/host/lib/src/agent/agent_service.dart:790-791`) must require verified available at admission, including after awaits." with: "All three host launch paths must require verified available at admission, including after awaits, whenever the target's saved workspace still exists: `terminal/open` (`packages/host/lib/src/terminal/terminal_service.dart:217-219`), `agent/start` (`packages/host/lib/src/agent/agent_service.dart:790-791`) and `agent/continue` (`packages/host/lib/src/agent/agent_service.dart:938-972`)."
   - **In `specs/execution-workspaces/spec.md`, scenario *Git fails with a shell running*:** Change the THEN to: "Check again remains available, the shell continues and neither a new chat, a continued saved chat nor a terminal starts there or in a substitute folder."
2. **Stop killing the creation write (Moderate 2).**
   - **In design.md Resource Bounds, the *Git processes* row:** Replace "60 s per write" in the Timeout column with: "60 s per write, after which the reply reports unknown with the path; Git keeps running under containment until it exits and is never killed for the deadline; discovery refreshes when it exits; the writer slot stays busy until then".
   - **In D7:** Append to the last paragraph: "A deadline ends the wait, never the write."
3. **Scope and carry D8's Git rules (Moderate 3).**
   - **In design.md D8:** Change "Disable `core.fsmonitor` and hooks for all invocations." to "Disable `core.fsmonitor` and hooks for every probe and for the creation write."
   - **Under `## Carried constraints`, add:** "**C8:** Git runs only from the host-resolved absolute executable, never one named by the desktop, with hooks and fsmonitor disabled for probes and worktree creation; a later Git action must state its own hook policy rather than inherit or silently drop this one. Kind: invariant. Destination: ADR 0022"

CHANGES_APPLIED: yes

## Rebuttals

<!-- Author: fixed (cite) or rebutted (reason) per finding. A Critical/Moderate rebuttal counts only once marked "accepted by reviewer". -->

**Round 2 recheck of the Required Changes (reviewer).** I checked only the three Required Changes, against `design.md` and `specs/execution-workspaces/spec.md`. All three are applied word for word.

- **Required Change 1 (Moderate 1) is fixed and verified.**
  - `design.md:93` (D6) now has the "All three host launch paths…" sentence as specified, naming `terminal/open`, `agent/start` and `agent/continue` (`agent_service.dart:938-972`).
  - The old "Both host launch paths" wording no longer appears anywhere in `design.md`.
  - `specs/execution-workspaces/spec.md:41-43`: the THEN of *Git fails with a shell running* now reads "neither a new chat, a continued saved chat nor a terminal starts there or in a substitute folder."
- **Required Change 2 (Moderate 2) is fixed and verified.**
  - `design.md:235`: the Timeout cell of the *Git processes* row has the specified text. Git is never killed for the deadline and the writer slot stays busy until it exits.
  - `design.md:105`: the last paragraph of D7 ends with "A deadline ends the wait, never the write."
- **Required Change 3 (Moderate 3) is fixed and verified.**
  - `design.md:109` (D8) now reads "Disable `core.fsmonitor` and hooks for every probe and for the creation write." The phrase "for all invocations" is gone.
  - `design.md:146`: C8 is under `## Carried constraints` (`design.md:137`) with the specified text, Kind: invariant and Destination: ADR 0022.

Suggestions 1–6 were outside this recheck and stay as they are.