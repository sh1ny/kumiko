# Review

## Metadata

- Round: 85
- Prior round: Round 84, REVISE
- Reviewed: `replan-ux-direction` on `feat/replan-ux-direction`, revision `4b9af98`. Static review. The reported 227 smoke checks and browser checks were not rerun.

## Findings

**Round 84 follow-up**

- **Resolved. Tasks options no longer bypass Scratch.** `all`, `tab` and `scroll` do not count as destinations. The smoke check covers those options alone and confirms that `#view=tasks&tab=issues&all=1` opens Tasks widened to all projects on the Issues tab. `design/ux-pass-2026-11/_src/kit.js:713-718`; `design/ux-pass-2026-11/_src/final.html:417-419`; `design/ux-pass-2026-11/_src/smoke.mjs:409-414`.
- **Resolved. The published Jump to latest link names the streaming checkout.** The source and published index include `co=kumiko-stream`, and the smoke check boots the published link. The check's scroll assertion is a separate suggestion below. `design/ux-pass-2026-11/_src/index.html:104`; `design/ux-pass-2026-11/index.html:365`; `design/ux-pass-2026-11/_src/smoke.mjs:415-418`.
- **Resolved. The Tasks smoke check now covers the wake repaint.** It checks that the draft, focus and unfiltered row survive the wake, then checks that Enter removes the nonmatching row. `design/ux-pass-2026-11/_src/smoke.mjs:379-389`.
- **Still resolved.** The roadmap, D4 and the parked spec agree on the first-launch exception. The parked spec keeps both main-checkout reuse scenarios under checkout selection. A right-panel option alone still opens Scratch. `openspec/roadmap.md:39`; `openspec/changes/replan-ux-direction/design.md:59,132`; `openspec/changes/document-kumiko-direction/specs/workbench-layout/spec.md:501-507,539-548`; `design/ux-pass-2026-11/_src/smoke.mjs:409-414`.
- **Deferred to change 9 by owner decision.** D58 and the roadmap agree that without an explicit host outcome for the launch ID, the pane stays *Unknown*, the surface stays awake, and no second launch is offered. Change 9 owns how the host keeps and reports those outcomes. `openspec/changes/document-kumiko-direction/design.md:670,675`; `openspec/roadmap.md:40`.

### Critical (blocking)

None.

### Moderate

- **Final can count a plan as a destination without opening it.** [INFERENCE] `final.html#plan=blackgrid` bypasses Scratch because `K.parse()` accepts `plan` and sets `dest`. `K.init()` leaves the mode as Projects, so Final renders the default streaming checkout instead of the Blackgrid plan. Resolve the destination together with its mode, or treat a mode-dependent fragment without its mode as incomplete. Cover the standalone fragment and the explicit Planning link. `openspec/changes/replan-ux-direction/design.md:59`; `design/ux-pass-2026-11/_src/kit.js:649,704-725`; `design/ux-pass-2026-11/_src/final.html:365-381,415-419`.

### Suggestions

- **Assert the scroll position in the published-link smoke check.** `boot()` queues the scroll timeout, but the check never calls `flush()`. The live chat renders the button text even while following, so the check would pass without `scroll=1`. Flush the timeout and assert that the transcript is above the bottom and no longer following. `design/ux-pass-2026-11/_src/smoke.mjs:70-82,415-418`; `design/ux-pass-2026-11/_src/kit.js:350-353,388-389,724`.

## Verdict

Make Final open the destination it accepts, or fall back to Scratch when the fragment does not name a complete destination.

VERDICT: REVISE  
CHANGES_APPLIED: n/a