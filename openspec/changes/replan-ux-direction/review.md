# Review

## Metadata

- Round: 57
- Prior round: Round 56, REVISE
- Reviewed: `replan-ux-direction` on `feat/replan-ux-direction`, revision `411306e`. Static review. The 196 passing smoke checks were reported, not rerun.

## Findings

**Round 56 follow-up**

- **Resolved in the plan. The launch gate waits for host IDs.** D58 binds new tabs, splits, **Start shell** and agent starts to their checkout before the first await. A launch stays outstanding until the host returns its IDs or the launch fails. The test plan holds the terminal-open reply after pane creation, repeats the case for **Start shell**, and holds the agent session ID. `openspec/changes/document-kumiko-direction/design.md:675,678`; `openspec/roadmap.md:22,40`.
- **Resolved in the plan. No launch can slip between the sleep snapshot and send.** D58 checks for outstanding launches and closes the gate synchronously, keeps it closed through the record write and send, and rechecks the commit conditions before sending. The planned held-write test verifies that a new chat waits and does not appear in the request. `openspec/changes/document-kumiko-direction/design.md:673–675,678`; `openspec/roadmap.md:22,40`.
- **Partially resolved. Direction C honors chat links, but its chat rows still open the wrong conversation.** The right panel now uses `S.achat`, and the smoke check opens a URL for Mori's **Weekly plan**. The sidebar row still sends only the agent ID. Clicking **Weekly plan** from the normal Agents view opens **Home**; after following a deep link, clicking another row can retain the old index. Pass the index from each row and test the row click against the resulting transcript. `design/ux-pass-2026-11/_src/c.html:93,135–137`; `design/ux-pass-2026-11/_src/smoke.mjs:1514–1517`.

### Critical (blocking)

None.

### Moderate

- **D58 does not say what releases the gate if the sleep-record write fails.** The gate closes before the write, but the listed release paths cover changed conditions and host outcomes. A rejected or stalled write produces neither. Sending anyway would lose the durable pane-to-containment pairing that host-loss recovery requires. Specify that a failed or timed-out write cancels sleep, sends nothing, keeps the surface loaded and releases queued launches. Test it with a launch already waiting behind the write. `openspec/changes/document-kumiko-direction/design.md:674–678`; `openspec/roadmap.md:40`.
- **A failed launch does not prove that no process remains.** D58 treats a failed launch as adding nothing to the sleep snapshot. The host can spawn a terminal, fail to start its I/O isolates, attempt cleanup and return an open error even if cleanup remains unresolved. The desktop sets the failed pane to `ended`. [INFERENCE] A sleep transition could then omit that unit and close the checkout's other shells. Distinguish a failed launch with confirmed cleanup from one with unresolved cleanup, and keep the surface awake in the latter case. `openspec/changes/document-kumiko-direction/design.md:672,674–675`; `packages/host/lib/src/terminal/terminal_service.dart:265–294,318–330`; `packages/desktop/lib/src/terminal/terminal_controller.dart:277–297`.
- **Recovery has no path for a shell whose cleanup succeeded before its result was lost.** D58 requires per-unit proof and correctly forbids inferring termination from an absent ledger row. The current cleanup path deletes a cleaned unit's row before reporting its result, and the next host reconciles only rows that remain. [INFERENCE] If the host drops in that interval, the pane can stay *Unknown* with no path back to **Start shell**. Specify how the host retains confirmed per-unit results long enough for recovery, and test disconnect after cleanup is recorded but before the desktop receives the result. `openspec/changes/document-kumiko-direction/design.md:676–678`; `packages/host/lib/src/unit_manager.dart:461–470`; `packages/host/lib/src/settler.dart:271–283`; `packages/host/lib/src/cleanup_service.dart:56–67`.

### Suggestions

- **Put Direction C's Panel button in the workbench and move focus when the toggle changes.** The button is absolutely positioned at `top:8px; right:8px`, but none of its ancestors sets a positioning context, so it overlays the title-bar controls. Each toggle also removes the focused button without focusing its replacement. The smoke check verifies the markup change, not placement or keyboard focus. `design/ux-pass-2026-11/_src/c.html:14–23,45,131`; `design/ux-pass-2026-11/_src/kit.js:643–666`; `design/ux-pass-2026-11/_src/smoke.mjs:1508–1513`.

## Verdict

The round 56 sleep-gate races are resolved in the plan. Revise D58 to cover sleep-record write failure, launch failure with unresolved cleanup, and lost results for shells already confirmed stopped. Finish Direction C's chat-row routing. The settled change 11 Git indicators and M3 folder Start decisions remain unchanged.

VERDICT: REVISE  
CHANGES_APPLIED: n/a