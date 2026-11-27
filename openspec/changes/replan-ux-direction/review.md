# Review

## Metadata

- **Round:** 8
- **Prior round:** Round 7, APPROVE_WITH_CHANGES
- **Reviewed:** `replan-ux-direction` at `894cac0`, including the proposal, design, tasks, roadmap, direction record, parked layout spec, relevant host contracts, and mockups. Static review only. The 57 smoke checks and Orca browser check are recorded in `openspec/changes/replan-ux-direction/tasks.md:10`; neither was rerun.

## Findings

### Critical (blocking)

None. The disconnect policy preserves uncertainty rather than treating host loss as proof that a shell ended. M19 still leaves one disconnect sequence that cannot reconcile as specified.

### Moderate

- **M19 is partially resolved. The pane pairing arrives in the reply that can be lost.** D58, roadmap change 9, and the M2 exit criterion now require each pane's own containment result and name the disconnect reason. But the desktop learns the containment ID only from the admission answer. If the host admits the request and disconnects before that answer arrives, neither pane can match a result from the next host. The current terminal-open result has no containment ID, and startup cleanup deletes settled rows and publishes aggregate state. Require the pane-to-unit pairing to be available before the sleep request can take effect, and require a positive result for that unit. In the two-shell test, admit the request, drop the reply, then reconcile one unit as gone and leave the other unresolved. Only the first pane may show *ended*. (`openspec/changes/document-kumiko-direction/design.md:674–677`; `openspec/roadmap.md:22,40`; `packages/host_protocol/lib/src/messages.dart:1313–1338`; `packages/host/lib/src/cleanup_service.dart:56–86`; `packages/host/lib/src/settler.dart:270–283`)
- **F2: The project menu still reads the old pin field.** The header and rows read `PINS`, but the menu reads `CHECKOUTS[co].pinned`. Pin from a worktree and the main project's menu still offers **Keep awake**; choosing it unpins the project. Use `pinned(co)` for the menu label and cover pinning from the worktree and unpinning from the menu. (`design/ux-pass-2026-11/_src/final.html:166–168,201–215,260–264`; `_src/smoke.mjs:493–501`)
- **F4: Focus restoration uses the action as the control's identity.** Below 1440 px, activating the **Files** icon changes its handler from opening Files to hiding the panel. `K.paint()` searches for the old handler, so the same icon loses keyboard focus. Use a stable control identity and test a focused control whose action changes on repaint. The Tasks-button test covers only an unchanged handler. (`design/ux-pass-2026-11/_src/final.html:78–85,357`; `_src/kit.js:627–637`; `_src/smoke.mjs:485–492`)
- **F5: Blackgrid loses Kumiko's activity but still omits its own pending request.** Tobi's sample asks about Blackgrid #212. The Blackgrid plan has no `needs` value, so its overview renders **Needs you: Nothing**. The smoke check only excludes Kumiko's content. Include Blackgrid's own request and assert that it appears. (`design/ux-pass-2026-11/_src/kit.js:89–92,144–146,595–596`; `_src/smoke.mjs:502–507`)

### Suggestions

- **M16 resolved.** The first-launch Planning link no longer reads the sample plan label, and the centre shows **No plans yet**. Tighten the smoke check to assert that empty state directly: its current search for a Tasks container can return `-1`, leaving the assertion inspecting only the last character. (`design/ux-pass-2026-11/_src/final.html:221–234,335–336`; `_src/smoke.mjs:512–517`)
- **M18 resolved.** The owner-approved admission rule and both deterministic cases cover an idle root with an active child and uncertain OMP delegated work. Each case refuses the whole request without closing a shell. (`openspec/changes/document-kumiko-direction/design.md:671,674,677`; `openspec/roadmap.md:22,40`)
- **M20 resolved for the reported tab-switch case.** `OPEN_TOOLS` restores expanded cards before `K.paint()` restores the offset. The recorded Orca check compared visible transcript text; the stub checks expansion and offset separately. (`design/ux-pass-2026-11/_src/kit.js:278–289,632–636`; `openspec/changes/replan-ux-direction/tasks.md:10`)
- **Direction A suggestion not applied.** Its status bar still uses the main project path. Leave it non-blocking: the index identifies A as a historical comparison, and the final mockup uses `coPath(S.co)`. (`design/ux-pass-2026-11/_src/a.html:143`; `_src/index.html:132`; `design/ux-pass-2026-11/final.html:1330`)
- **F1 resolved.** The parked layout spec now gives a migrated subfolder its own row, panes, and session targets, while sharing the containing checkout's Git state. This matches D56 and roadmap change 8. (`openspec/changes/document-kumiko-direction/specs/workbench-layout/spec.md:442–452`; `openspec/changes/document-kumiko-direction/design.md:651`; `openspec/roadmap.md:39`)
- **Owner decision if the Scratch mockup is to define shipped behavior.** F6 removes the toggle, but the quick link still opens All projects from Scratch. D57 says Scratch has no Tasks; the parked spec says it has no *project* task list. Keep the distinction explicit. If the global entry from Scratch is meant to become an M2 requirement, record the owner's decision rather than inferring it from the mockup. (`openspec/changes/document-kumiko-direction/design.md:665,687`; `openspec/changes/document-kumiko-direction/specs/workbench-layout/spec.md:476–478`; `design/ux-pass-2026-11/_src/final.html:221–234,335`; `_src/kit.js:521–537`)

## Verdict

FULL and `skip_specs: true` remain appropriate. Keep the owner-approved scope. Close the lost-admission-reply gap in M19 and fix the three final-mockup discrepancies above.

VERDICT: APPROVE_WITH_CHANGES  
CHANGES_APPLIED: no