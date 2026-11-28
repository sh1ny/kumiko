# Review

## Metadata

- Round: 46
- Prior round: Round 45, REVISE
- Reviewed: `replan-ux-direction` on `feat/replan-ux-direction`, revision `0016282`. Static review. The 175 passing smoke checks were reported, not rerun.

## Findings

**Round 45 follow-up**

- **Resolved. The second-project Resume check activates the original chat.** The check starts the local task in Blackgrid, switches to another Blackgrid tab, then clicks Resume from Planning and verifies that the original chat is active in Projects. `design/ux-pass-2026-11/_src/smoke.mjs:1372–1379`.
- **Resolved. Runtime withdrawal clears the stale approval status.** `K.withdrawReq` leaves the chat waiting while another request is open and applies the runtime-reported status after the last withdrawal. The check uses the sample OMP chat and verifies both transitions. `design/ux-pass-2026-11/_src/kit.js:676`; `design/ux-pass-2026-11/_src/smoke.mjs:1381–1385`.
- **Resolved. The retired Personal link does not open Personal in Final.** The built page removes `personal` before validating the fragment, so `final.html#co=personal` opens empty Scratch. Direction A still accepts the historical link. `design/ux-pass-2026-11/final.html:1089,1127,1407–1409`; `design/ux-pass-2026-11/_src/smoke.mjs:1387–1389`.
- **Resolved. The M2 exit criterion names the late shell result after confirmed admission.** It calls for reopening the saved layout and editing a draft before the late result. D58 and change 9 specify that only the named shell settles. `openspec/roadmap.md:22,40`; `openspec/changes/document-kumiko-direction/design.md:677`.
- **Resolved. Branch-only and folder-only collisions are checked independently.** Both fixtures use a different checkout ID, and each asserts that the preview and created branch use the expected suffix. `design/ux-pass-2026-11/_src/smoke.mjs:1363–1370`.

### Critical (blocking)

None.

### Moderate

- **D58 does not say who decides that the view can unload after shell cleanup.** Admission checks agent activity, but the final unload rule depends on whether activity started before the last shell result arrives. The text gives no ordering guarantee between agent activity and that result. OMP output backpressure can delay the host's observation of an approval, so the absence of a delivered activity event is not proof that the chat is idle. Define what host evidence authorizes unload at settlement, keep the view loaded when that evidence is missing, and test a shell result arriving before the activity notification. This does not change which shells admission commits to close. `openspec/changes/document-kumiko-direction/design.md:674–675,678`; `openspec/roadmap.md:40`; `docs/adr/0018-omp-approvals-and-private-host-tools.md:19`.
- **Answering one approval shows `Running` while another approval still waits.** Unlike `K.withdrawReq`, `K.perm` sets `Running` without checking for another open request on the same chat. With the new two-request fixture, answering the first makes the tab and Sessions panel report live work while Needs you still shows the second approval. Keep `Waiting for approval` until the last request is resolved, and test answering the first request as well as withdrawing it. `design/ux-pass-2026-11/_src/kit.js:509–511,676`; `design/ux-pass-2026-11/_src/smoke.mjs:1381–1385`; `openspec/specs/agent-sessions/spec.md:92–93`.
- **Start misses case-only worktree folder collisions on Windows.** The chooser lowercases the proposed slug but compares it to existing folder labels with exact equality. An existing `Beta-Task` folder and a proposed `beta-task` folder resolve to the same path on a default Windows filesystem, even with distinct checkout IDs and branch names. Match folder names using the target filesystem's case rules, and cover a case-only folder collision in the preview and creation check. `design/ux-pass-2026-11/_src/final.html:183–189,203–207`; `design/ux-pass-2026-11/_src/kit.js:70`; `openspec/roadmap.md:7–9`.

### Suggestions

- Assert what the new deep links render. The Personal check would pass if Final landed on any checkout other than Personal; assert empty Scratch and **New terminal**. The R2 check reads `K.state.pms`; also assert that Direction B renders **Shared release notes**. `design/ux-pass-2026-11/_src/smoke.mjs:1387–1393`; `design/ux-pass-2026-11/_src/kit.js:173–175,621–624`.

## Verdict

Specify the evidence that permits view unload after shell cleanup. Fix the pending-approval status and Windows folder collision in the mockup. The settled change 11 Git indicators and M3 folder Start decisions remain unchanged.

VERDICT: REVISE  
CHANGES_APPLIED: n/a