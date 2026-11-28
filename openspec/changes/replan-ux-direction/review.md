# Review

## Metadata

- Round: 54
- Prior round: Round 53, REVISE
- Reviewed: `replan-ux-direction` on `feat/replan-ux-direction`, revision `d1c4213`. Static review. The 190 passing smoke checks and the browser wake check were reported, not rerun.

## Findings

**Round 53 follow-up**

- **Resolved: shared session gate and test ownership.** D58 and the roadmap name all five outcomes that release the gate and require wake to finish if settlement unloaded the view. Change 9 owns the New chat and New terminal checks; change 14 owns the held-settlement Main checkout check. `openspec/changes/document-kumiko-direction/design.md:675,678`; `openspec/roadmap.md:22,40,45`.
- **Partly resolved: Resume focuses the composer after wake.** `K.openSess` still selects the moved chat's pane, and `finishWake` now applies pending focus once the composer is no longer inert. The smoke check covers staying on the destination and switching to another tab. Switching away and back before wake completes still applies stale focus. `design/ux-pass-2026-11/_src/kit.js:688–690`; `design/ux-pass-2026-11/_src/final.html:378`; `design/ux-pass-2026-11/_src/smoke.mjs:1444–1452,1472–1480`.
- **Resolved in rendering: alternative-direction counts and status.** A counts recorded requests, B keeps its documented single-dot priority, and C lists the starting, running and waiting chats in a split separately. The shared count smoke check still skips C's badge. `design/ux-pass-2026-11/_src/a.html:65–70,135–143`; `design/ux-pass-2026-11/_src/b.html:75–81,165`; `design/ux-pass-2026-11/_src/c.html:69–80,105–111`; `design/ux-pass-2026-11/_src/smoke.mjs:1462–1470,1481–1486`.
- **Resolved: Direction C's expanded Needs you list.** Expansion renders every request, without the nine-item cap. `design/ux-pass-2026-11/_src/c.html:69–80`.
- **Partly resolved: draft identity.** Drafts follow the session when its pane moves, and the split regression checks that the typed text survives. The state table agrees, but the mechanism ledger still says drafts are keyed by checkout, tab and pane. `design/ux-pass-2026-11/_src/kit.js:384–390`; `design/ux-pass-2026-11/_src/smoke.mjs:1444–1452`; `openspec/changes/replan-ux-direction/design.md:220,255`.

### Critical (blocking)

None.

### Moderate

- **Leaving and returning before wake completes revives stale Resume focus.** `K.tab` and `K.go` do not clear the pending focus on departure. `focusSess` checks only the state at completion. [INFERENCE] Resume into a sleeping checkout, switch tabs, then switch back before wake finishes: the composer takes focus from the tab the user just selected. Cancel pending focus when the user leaves the target checkout, tab or view. Extend the wake check to cover leaving and returning. `design/ux-pass-2026-11/_src/kit.js:653,667,688–690`; `design/ux-pass-2026-11/_src/smoke.mjs:1472–1480`.
- **Direction C's split-chat links still target the same tab.** The card reads each pane's status but drops its session identity. Both rows inherit the tab's title and runtime, and both call `K.tab`, which leaves the previously focused pane selected. Give the rows distinct labels and route each through `K.openSess`. The current smoke check verifies the status strings, not the destinations. `design/ux-pass-2026-11/_src/c.html:105–111`; `design/ux-pass-2026-11/_src/kit.js:667,690`; `design/ux-pass-2026-11/_src/smoke.mjs:1481–1486`.
- **The host-loss test promises a new chat when the host cannot start one.** D58 correctly releases the sleep gate on disconnect, but its test says the held chat opens after the host-loss path. The desktop already reports both agent and terminal launches unavailable without a host. Specify that the saved layout opens and the held action returns the normal disconnected result, without reporting a new session or automatically starting one on reconnect. `openspec/changes/document-kumiko-direction/design.md:675–678`; `packages/desktop/lib/src/workbench_controller.dart:782–790,933–942`.

### Suggestions

- Exercise C's badge and expansion with more than nine requests, including two in the same checkout. The current cross-direction test bypasses C's badge assertion and adds its request in a different checkout. `design/ux-pass-2026-11/_src/smoke.mjs:1462–1470`.
- Add a fake-clock check that the no-answer deadline releases a held session action. The existing deadline cases check saved-layout recovery and late replies; the gate cases omit that release path. `openspec/changes/document-kumiko-direction/design.md:677–678`; `openspec/roadmap.md:40`.

## Verdict

Cancel stale Resume focus on departure, make Direction C's links open the chat they describe, and separate gate release from launch success on host loss. The change 11 Git indicators and M3 folder Start decisions remain unchanged.

VERDICT: REVISE  
CHANGES_APPLIED: n/a