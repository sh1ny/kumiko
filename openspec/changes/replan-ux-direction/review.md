# Review

## Metadata

- Round: 51
- Prior round: Round 50, REVISE
- Reviewed: `replan-ux-direction` on `feat/replan-ux-direction`, revision `a93b85e`. Static review. The 183 passing smoke checks were reported, not rerun.

## Findings

**Round 50 follow-up**

- **Resolved: OMP activity after settlement.** D58 now treats an OMP state update with `hasWork` as activity even when the root stays idle. The desktop discards an unapplied idle answer or wakes the unloaded surface without selecting it. D58 and the roadmap require tests for both delivery orders. `openspec/changes/document-kumiko-direction/design.md:674,678–679`; `openspec/roadmap.md:22,40`.
- **Resolved: Open chat in A, B and C.** All three directions render request records and route to `K.openReq`, which selects the asking session's tab and focuses its pane and composer. Each direction's check starts with a document tab active. `design/ux-pass-2026-11/_src/a.html:120`; `design/ux-pass-2026-11/_src/b.html:146`; `design/ux-pass-2026-11/_src/c.html:69–80`; `design/ux-pass-2026-11/_src/kit.js:690`; `design/ux-pass-2026-11/_src/smoke.mjs:1438–1443`.
- **Resolved in Final; still partial across the alternatives: a waiting pane masks a running pane.** The split check answers one request before moving either pane and confirms one working session while the other waits. Final uses that session count for its row, header and sleep label. Direction B's header still counts tab statuses, and A's rows and C's footer still read the sample `st.run` flag. `design/ux-pass-2026-11/_src/kit.js:72–74,510–512,676`; `design/ux-pass-2026-11/_src/final.html:227–238,328–333`; `design/ux-pass-2026-11/_src/smoke.mjs:1421–1431`; `design/ux-pass-2026-11/_src/a.html:59–62`; `design/ux-pass-2026-11/_src/b.html:121–128`; `design/ux-pass-2026-11/_src/c.html:145–148`.
- **Resolved: assert request ownership by pane.** The split check verifies that each pane contains its own card and excludes the other, then verifies focus on the second pane and its composer. `design/ux-pass-2026-11/_src/smoke.mjs:1421–1427`.

### Critical (blocking)

None.

### Moderate

- **D58 still allows the host to miss delegated work between admission and settlement.** It asks whether a turn, permission request or child *started since admission*, but asks whether an OMP session *has* delegated work at settlement. [INFERENCE] If an idle root reports `nativeWork: true` and then `false` while the last shell result is held, a host following the current wording can report idle. Neither of the new desktop delivery-order tests covers work that starts and finishes before settlement. Require the host to count any `hasWork` update in the admission-to-settlement interval, and test that the shells settle without unloading the view when those updates have not reached the desktop. `openspec/changes/document-kumiko-direction/design.md:674,678`; `openspec/roadmap.md:22,40`; `packages/host/lib/src/agent/omp/omp_driver.dart:301–314`; `packages/host_protocol/lib/src/messages.dart:2367–2370`.
- **Tasks Resume still identifies a tab, not the chat working on the item.** Both GitHub and local task rows store the tab ID and use it for both liveness and navigation. [INFERENCE] If the chat moves as in the approval fixture, Resume opens the old tab while it exists. Closing that tab then offers Start even though the original chat is still open. Store the session identity and resolve its current pane for Resume, as Open chat does. Test a move that leaves the source tab open, then closes it. `openspec/changes/document-kumiko-direction/design.md:725`; `design/ux-pass-2026-11/_src/kit.js:566–569,690–694`; `design/ux-pass-2026-11/_src/final.html:128,210–212`; `design/ux-pass-2026-11/_src/smoke.mjs:1432–1435`.
- **Streaming still writes status to the tab instead of the session.** `setSess` gives panes their own statuses, but stream completion and replay still read and write `t.status`. [INFERENCE] If the streamed pane has an explicit status, the row and Sessions list can stay live after completion. If a sibling is waiting, the tab's aggregate status can prevent completion from recording Idle at all. Route both transitions through the streamed session and check completion and replay with a waiting sibling. `design/ux-pass-2026-11/_src/kit.js:73–75,355–357,381–382,510–512`.

### Suggestions

- Use `openReqs().length` for the global coding-request counts in A and B. A's overview still says “one coding-agent request” with the two records in the new fixture, and A's bell and B's badges omit requests outside Kumiko's main checkout. `design/ux-pass-2026-11/_src/a.html:120,135–140`; `design/ux-pass-2026-11/_src/b.html:85,107–108`; `design/ux-pass-2026-11/_src/smoke.mjs:1438–1443`.

## Verdict

Keep the desktop `hasWork` handling and request routing. Make host settlement count delegated activity across the full interval, and use session identity for Resume and streaming status. The change 11 Git indicators and M3 folder Start decisions remain unchanged.

VERDICT: REVISE  
CHANGES_APPLIED: n/a