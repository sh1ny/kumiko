# Review

## Metadata

- Round: 61
- Prior round: Round 60, REVISE
- Reviewed: `replan-ux-direction` on `feat/replan-ux-direction`, revision `2336aad`. Static review. The 201 passing smoke checks and Direction C browser check were reported, not rerun.

## Findings

**Round 60 follow-up**

- **Resolved: D58 pending selection.** A selection waiting on *Going to sleep* does not count as showing the surface. An idle settlement unloads the view, then the selection runs the wake steps. A pin set after admission keeps the view loaded without stopping the admitted shell close. D58, the M2 exit criterion and change 9 agree. `openspec/changes/document-kumiko-direction/design.md:674–675,678`; `openspec/roadmap.md:22,40`.
- **Resolved: Direction C's inbox expander is keyboard reachable.** The expander is a native button, and the new smoke check activates its rendered handler instead of setting `inboxOpen` directly. The reported browser check covered focus on the default third question. A separate focus bug remains below. `design/ux-pass-2026-11/_src/c.html:69–80`; `design/ux-pass-2026-11/_src/smoke.mjs:1537–1543`.
- **Open, non-blocking: Final's narrow-width focus check.** The current hide and reopen checks exercise the handlers, but the stub does not model `offsetParent` or CSS visibility. Below 1440 px, verify that hiding from the visible strip moves focus to **Panel** and reopening moves it back to the visible strip control, in Scratch and a Git checkout. `design/ux-pass-2026-11/_src/final.html:75–88,379–390`; `design/ux-pass-2026-11/_src/kit.js:644–647`; `design/ux-pass-2026-11/_src/smoke.mjs:55–56,1526–1536`.

### Critical (blocking)

None.

### Moderate

- **The M2 exit criterion promises a launch that unresolved cleanup can block.** D58 allows an idle settlement to unload the view even when a shell's cleanup is unresolved. The roadmap then says a held chat or terminal opens after the wake. ADR 0001 and `UnitManager.launch` instead require the host to refuse new execution in that checkout. Separate releasing the gate and restoring the view from successfully starting a session, as the criterion already does for host loss. Add a change 9 case with a held launch, an idle settlement and one unresolved shell. The launch should report `cleanupUnresolved` and create no session. `openspec/changes/document-kumiko-direction/design.md:675,678`; `openspec/roadmap.md:22,40`; `docs/adr/0001-desktop-and-child-execution-host.md:36–38`; `packages/host/lib/src/unit_manager.dart:179–185`.
- **Direction C can focus an already-visible question after expanding the inbox.** With the OMP request still open, answer Mori's question. Tobi's first question is then visible and Tobi's second is the first one hidden. Both buttons have the same chat-opening handler, so `focusCode` selects the first Tobi button rather than the one just revealed. The smoke check compares handlers and cannot distinguish those buttons. Focus by request ID and assert the focused question in this case. `design/ux-pass-2026-11/_src/kit.js:98–102,644–647`; `design/ux-pass-2026-11/_src/c.html:69–80`; `design/ux-pass-2026-11/_src/smoke.mjs:1537–1543`.

### Suggestions

- Make Direction C's **Needs you** heading a button too. It opens the Agents board on click, but the heading itself is not reachable by Tab. `design/ux-pass-2026-11/_src/c.html:80`.

## Verdict

State what happens to a held launch when settlement leaves cleanup unresolved, and make Direction C focus the exact question it reveals. The settled change 11 Git indicators and M3 folder Start decisions remain unchanged.

VERDICT: REVISE  
CHANGES_APPLIED: n/a