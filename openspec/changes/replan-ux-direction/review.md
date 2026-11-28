# Review

## Metadata

- Round: 50
- Prior round: Round 49, REVISE
- Reviewed: `replan-ux-direction` on `feat/replan-ux-direction`, revision `2a3f19a`. Static review. The 180 passing smoke checks were reported, not rerun.

## Findings

**Round 49 follow-up**

- **Resolved for turns, permission requests and child starts.** D58 gives each named session a position in the settlement answer. The desktop discards an idle answer if newer activity reached it first, or wakes the surface without selecting it if the answer already unloaded the view. The roadmap calls for tests of both delivery orders. OMP delegated activity still has a gap, noted below. `openspec/changes/document-kumiko-direction/design.md:674,678–679`; `openspec/roadmap.md:22,40`.
- **Resolved in Final.** The shared transcript renderer matches by checkout and session, not tab. Final's **Open chat** finds the asking session's current tab, and closing a tab cancels the open requests of its chats. The new smoke check moves a chat and answers its request in the destination tab. Directions A, B and C still bypass the session lookup. `design/ux-pass-2026-11/_src/kit.js:305,383–385,667–669,689`; `design/ux-pass-2026-11/_src/final.html:358`; `design/ux-pass-2026-11/_src/smoke.mjs:1421–1429`.
- **Resolved.** D41, D57 and the roadmap put chats outside projects in M3, with personal agents. Claude Code, Codex and OMP coding chats still run in a folder. The replan does not schedule folderless coding sessions. `openspec/changes/document-kumiko-direction/design.md:488,665`; `openspec/roadmap.md:49`.
- **Same-title fixture replaced.** The new test uses two real chat panes and two pending requests with the same displayed chat name. It no longer relies on a denied record pointing to a terminal tab. The split assertion can still be more precise, as noted below. `design/ux-pass-2026-11/_src/kit.js:305`; `design/ux-pass-2026-11/_src/smoke.mjs:1421–1429`.

### Critical (blocking)

None.

### Moderate

- **D58 can miss OMP delegated activity after idle settlement.** The host checks uncertain delegated work at admission and settlement, but the desktop's stale-answer and wake rules name only turns, permission requests and child starts. OMP can publish a sequenced state update with `incomplete` or `nativeWork` even when the root stays idle and no child start is visible. The plan does not require that update to invalidate an idle answer or wake a sleeping surface. Use the same activity conditions at settlement and on the desktop. Test an idle root whose only later update reports delegated work, in both delivery orders. `openspec/changes/document-kumiko-direction/design.md:674,679`; `openspec/roadmap.md:22,40`; `packages/host/lib/src/agent/omp/omp_driver.dart:112–119,301–314,800–814`; `packages/host/lib/src/agent/agent_session.dart:192–201,233–237`; `packages/host_protocol/lib/src/messages.dart:2367–2370`.
- **Direction C can open a document instead of the asking chat.** With `roadmap.md` active in `kumiko`, clicking the OMP request calls `K.select('kumiko')`, which leaves that document active. A and B select a hard-coded tab, so they would also miss a moved chat. Render the request records in all three directions and route their links through `K.openReq`. `design/ux-pass-2026-11/_src/c.html:69–80`; `design/ux-pass-2026-11/_src/a.html:120`; `design/ux-pass-2026-11/_src/b.html:146`; `design/ux-pass-2026-11/_src/kit.js:189–192,679–689`.
- **A waiting chat masks a running chat in the same split.** Answering one session's request does not mark that session running if its sibling still has an open request. `K.perm` updates only the tab, and `working` counts tabs. The checkout therefore shows no working agent even though one session resumed. Keep activity per session and derive the checkout's indicators from those sessions. Extend the split check to answer one request before moving either pane. `design/ux-pass-2026-11/_src/kit.js:72–73,675`; `design/ux-pass-2026-11/_src/final.html:224–238,318–325,402–408`; `design/ux-pass-2026-11/_src/smoke.mjs:1421–1429`.

### Suggestions

- Assert which pane contains each request before the move. Counting each card once across the whole tab still passes if the cards are swapped or both appear in one pane. `design/ux-pass-2026-11/_src/smoke.mjs:1421–1427`.

## Verdict

Keep the M3 chat scope and the session-based request routing in Final. Apply the same sleep eligibility rule to later OMP activity, and finish the mockup's session-based routing and status. The change 11 Git indicators and M3 folder Start decisions remain unchanged.

VERDICT: REVISE  
CHANGES_APPLIED: n/a