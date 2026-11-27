# Review

## Metadata

- **Round:** 4
- **Prior round:** Round 3, REVISE.
- **Reviewer:** Independent static review (OMP / Codex)
- **Reviewed:** Proposal, design, tasks, `.openspec.yaml`, round 3 review, roadmap, strategy, `AGENTS.md`, direction decisions and status notes, parked specs, all nine mockup source files, relevant generated HTML, cited current-tree source and ADRs. Historical `main:` citations were not independently accessible. No scripts or browser checks were run in this round.

## Findings

### Critical (blocking)

**C2. Per-terminal refusal does not define when the surface commits to sleep.** Round 3 C1’s single-shell gap is addressed: D58 and roadmap change 9 require host-side proof at close admission and a deterministic test that invalidates the proof after the desktop check. The remaining gap is at the surface level. With two shells, A can be admitted and start terminating before B is refused; the surface stays awake, but A is already gone. The user can also reselect or pin the surface after the last desktop check and before the first host admission. D58 does not say which operation wins. The existing host pattern makes admission irreversible: `TerminalService._beginClose` enters `closing` and starts asynchronous termination (`packages/host/lib/src/terminal/terminal_service.dart:736–767`). Define the commit point and what refusal or cancellation means before and after it. Add deterministic cases for two shells with one late refusal and for a surface reselected before admission. No shell may close without current proof, and a partial close must not be reported as an aborted transition that stopped nothing.

### Moderate

- **M8 / pre-ship 6 F12: The query value is covered; focus restoration is not.** `kit.js:612–618` saves and restores the query value and explicitly refocuses the replacement field. But the stub retains the old `document.activeElement` when `innerHTML` is replaced (`smoke.mjs:27–43`). The assertion at line 356 compares draft keys, so it passes even if the call to `.focus()` is removed. Clear focus when the stub replaces the DOM and assert that the replacement field receives focus. `tasks.md` records a separate browser check; this round did not repeat it.
- **M10. Accepted Tasks deep links lose their filters outside Projects.** `K.init` applies parsed filters to the initial Projects tasks object (`kit.js:655–670`), then `final.html:132,350` replaces it with the destination mode’s defaults. A Planning Tasks link with `all=1` still shows only the plan’s repositories; the hidden write also changes Projects’ filter. Apply the fragment to the destination mode and check both the displayed scope and Projects’ unchanged scope.
- **M11. The streaming handoff overstates what priority control can bypass.** D60 and roadmap change 6 say permission requests and turn-end control never wait for transcript drain. ADR 0018 decision 4 allows an **unread** OMP approval to wait behind native output when that run’s host queue is full. The built zero-credit scenario explicitly leaves room in that queue (`openspec/specs/agent-sessions/spec.md:110–113`) and distinguishes local acknowledgement from native completion. Carry both limits into the roadmap and D60 so the change does not accidentally require a new native transport.
- **M12. Migration does not account for a saved folder below a worktree root.** The built `execution-workspaces` spec accepts a local directory and deduplicates by directory identity, not Git root (lines 7–30). D56 says every saved folder becomes its own checkout, but defines checkout as the main folder or a worktree. A saved repo root and a separately opened subdirectory can therefore map to the same Git checkout while retaining distinct execution targets. Define how the subdirectory remains selectable without rebinding its panes or duplicating a worktree row, and include it in the migration evidence.
- **M13. The approved mockup still contradicts the sleep and transcript decisions.** D58 and roadmap change 9 resolve round 3 M7 in the plan: the same live session survives, and the exit test covers an idle chat without native resume. The mockup’s decision list still says only “Idle shells end” (`_src/index.html:118`), the awakened Mythspine chat is labelled `Saved` (`_src/kit.js:187`), and Sessions says transcripts are saved locally (`_src/kit.js:502`), though D65 defers Kumiko transcript storage. Show the retained chat as live and idle, distinguish native saved history from Kumiko storage, and state the prompt-proof requirement in the decision list.

### Suggestions

- **Round 3 M3, M6 and M9 are resolved.** Rejected-only fragments open empty Scratch and `scroll` accepts only `1`; D7 marks Codex ACP recovery superseded and the index records Scratch as decided; the Agents segment restores the selected chat, while the bell and quick link explicitly open Needs you. The relevant smoke cases are at lines 293–320.
- **Pre-ship 6 F11 is resolved.** The page counter supplies distinct tab IDs, and draft isolation is exercised with `Date.now()` frozen (`kit.js:605`, `smoke.mjs:25–26,169–179`).
- Correct the evidence in task 1.1: a diff against `origin/main` cannot establish what an open PR changed. Keep A1 unverified unless the PR diff itself was inspected.

## Verdict

FULL and `skip_specs: true` are appropriate. The owner’s two sleep decisions stand. The blocking issue is how those decisions apply when one surface has multiple terminals or becomes visible during close admission.

VERDICT: REVISE

## Required Changes

Not applicable for this verdict. See the findings above.

CHANGES_APPLIED: n/a

## Rebuttals

None.