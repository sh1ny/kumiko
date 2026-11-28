# Review

## Metadata

- Round: 56
- Prior round: Round 55, REVISE
- Reviewed: `replan-ux-direction` on `feat/replan-ux-direction`, revision `cabb613`. Static review. The 193 passing smoke checks and browser observations were reported, not rerun.

## Findings

**Round 55 follow-up**

- **Resolved: New tab cancels pending Resume focus.** `K.newTab` clears the pending focus before switching tabs. The smoke check clicks the rendered **New tab** control, returns to the original tab, and verifies that wake completion leaves focus off the composer. `design/ux-pass-2026-11/_src/kit.js:675`; `design/ux-pass-2026-11/_src/smoke.mjs:1472–1483`.
- **Resolved: host loss does not start a held launch.** The M2 exit criterion now distinguishes opening the saved layout from starting a session. The held launch returns disconnected, and no session starts then or on reconnect. The refusal, withdrawal, settlement and no-answer paths agree with D58 and change 9. `openspec/roadmap.md:22,40`; `openspec/changes/document-kumiko-direction/design.md:675–678`.
- **Resolved for the profile-list race: an earlier launch delays sleep.** D58 and change 9 require the request to wait for that launch and name its new shell. The planned fake-clock test holds the profile list across the sleep deadline. The later host-open boundary remains unspecified; see below. `openspec/changes/document-kumiko-direction/design.md:675,678`; `openspec/roadmap.md:40`.
- **Resolved in markup: Direction C's project-card chat rows are buttons.** Both split-chat rows have distinct session targets. The smoke check verifies both button elements and activates the waiting chat's row. The browser notes report focusability, not keyboard activation of both rows. `design/ux-pass-2026-11/_src/c.html:105–111`; `design/ux-pass-2026-11/_src/smoke.mjs:1485–1494`; `openspec/changes/replan-ux-direction/tasks.md:10`.
- **Resolved in the test plan: real worktree collisions.** Change 14 calls for Git and filesystem checks and names both fixtures: a branch with no worktree and a destination directory Kumiko has never opened. The mockup checks still cover registered checkouts only. `openspec/roadmap.md:45`; `design/ux-pass-2026-11/_src/smoke.mjs:1365–1373`.

### Critical (blocking)

None.

### Moderate

- **The sleep gate must wait for the host's launch result, not just pane creation.** D58 requires the sleep request to name host-issued IDs. Today the desktop commits the terminal pane and calls `terminals.start` without awaiting it. The terminal controller then waits for its first size and the host's open reply before it has a terminal ID. Agent start also receives its session ID asynchronously. [INFERENCE] A gate released at pane creation or start dispatch can still omit a session that the host is opening. Bind the launch to its intended checkout before the first await, hold sleep until the host IDs are known or the launch fails, and cover starts in existing panes such as **Start shell**. Hold the terminal-open reply, not just the profile list, in the regression test. `openspec/changes/document-kumiko-direction/design.md:674–675,678`; `packages/desktop/lib/src/workbench_controller.dart:1052,1097,1102–1123,1136–1167`; `packages/desktop/lib/src/terminal/terminal_controller.dart:269–284,312–316`; `packages/desktop/lib/src/agent/agent_controller.dart:1028–1040`.
- **The sleep snapshot and the launch gate leave a gap before send.** D58 records the shell pairings before sending the request, but holds new launches only once the request is in flight. [INFERENCE] If recording the pairings yields, a launch can start and finish after the snapshot but before send. No launch is pending at send time, yet the recorded request omits the new session. Make the snapshot and gate one transition, or revalidate the snapshot and sleep eligibility immediately before sending. Add a test that starts a session while the sleep record write is held. `openspec/changes/document-kumiko-direction/design.md:673–675`; `openspec/roadmap.md:40`.

### Suggestions

- **Direction C's personal-agent chat rows still open the first conversation.** These are separate from the fixed project-card rows. Each row passes only the agent ID, and the right panel always uses `a.chats[0]` and the default chat index. [INFERENCE] Clicking Mori's **Weekly plan** opens **Home**. Pass and render the selected chat index, and check the transcript after activating the second row. `design/ux-pass-2026-11/_src/c.html:93,133–137`; `design/ux-pass-2026-11/_src/kit.js:85,589–595`.

## Verdict

Define when an in-progress launch stops blocking sleep and close the gap between taking the sleep snapshot and sending it. The change 11 Git indicators and M3 folder Start decisions remain unchanged.

VERDICT: REVISE  
CHANGES_APPLIED: n/a