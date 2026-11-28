# Review

## Metadata

- Round: 25
- Prior round: Round 24, REVISE
- Reviewed: `replan-ux-direction` on `feat/replan-ux-direction`, revision `e7b2d40`. Static review. No smoke checks or browser walks run.

## Findings

**Round 24 follow-up**

- **Resolved. First-launch session start.** Scratch opens empty. A coding session in a checkout still requires a folder the user opens or selects, and the user starts the session. Chats outside projects and personal agents need no folder. (`openspec/changes/document-kumiko-direction/specs/collaboration-deployment/spec.md:20–25`; `openspec/changes/document-kumiko-direction/design.md:485–488`)
- **Resolved. Branch checks without a PR.** The M2 exit criterion covers the failing branch in Changes, on its row and in the header. Change 11 makes checks independent of PR presence. (`openspec/roadmap.md:24,42`)
- **Resolved. Tasks during wake and Direction B's wake check.** A opens Tasks and closes back to the wake. B's check requires the right column and Tasks table to be absent during wake, verifies **Open project** is disabled and then enabled before activation, and requires the Tasks table afterward. (`design/ux-pass-2026-11/_src/a.html:125–132`; `design/ux-pass-2026-11/_src/b.html:116–120,154–164`; `design/ux-pass-2026-11/_src/smoke.mjs:940–951`)
- **Resolved. Final drawer close-button focus.** The named close button returns focus to the agent's mark. The check starts with focus on the close button. (`design/ux-pass-2026-11/_src/final.html:339–345`; `design/ux-pass-2026-11/_src/smoke.mjs:952–958`)
- **Resolved. Markdown updates before turn completion.** D60 and the M2 exit criterion require the paragraph to re-render during the turn when its link reference definition arrives. Final-render parity remains a separate assertion. (`openspec/changes/document-kumiko-direction/design.md:699–702`; `openspec/roadmap.md:19`)
- **Resolved. Git status in the wake sequence.** Change 9 owns wake. Change 11 owns the Git indicators and the Git status step, with change 9 as the prerequisite for that step. (`openspec/changes/document-kumiko-direction/design.md:663,679`; `openspec/roadmap.md:39–42`)
- **Resolved. Direction B and C navigation bypasses.** Projects Tasks fragments targeting a sleeping checkout enter wake in B and C. B's rail action also enters wake. The check covers both paths and preserves A's Tasks overlay. (`design/ux-pass-2026-11/_src/kit.js:652,720–724`; `design/ux-pass-2026-11/_src/smoke.mjs:959–965`)
- **Resolved. Open in Agents focus.** The final drawer action opens the agent's first chat and focuses its tab. The check starts with focus on **Open in Agents**. (`design/ux-pass-2026-11/_src/final.html:157,339–345,369–372`; `design/ux-pass-2026-11/_src/smoke.mjs:966–971`)
- **Resolved. Sleeping-row Git status and push coverage.** The final row reads its existing status snapshot. Mythspine now has one commit to push, and the check requires `↑1` alongside `±1`, the failing-check dot and the sleep duration. (`design/ux-pass-2026-11/_src/kit.js:65`; `design/ux-pass-2026-11/_src/final.html:235–239`; `design/ux-pass-2026-11/_src/smoke.mjs:977–980`)
- **Resolved. Sleeping-row freshness rule.** Change 11 says to keep the last known indicators while asleep and refresh them at the Git status step on wake. (`openspec/roadmap.md:42`)
- **Resolved. Escape order in the final mockup.** The first Escape closes the drawer and restores focus to the mark. The second closes Tasks. (`design/ux-pass-2026-11/_src/kit.js:727–732`; `design/ux-pass-2026-11/_src/smoke.mjs:981–985`)
- **Resolved. Reviewing behavior and fixture.** Issue #57 has the label outside `Review`; #26 is in `Review` without the label. PR #148 requests the viewer outside merge state `Review`; #31 is in that state without requesting the viewer. The check verifies both query strings and the inclusion and exclusion cases. (`design/ux-pass-2026-11/_src/kit.js:108–125,539–559`; `design/ux-pass-2026-11/_src/smoke.mjs:986–993`)
- **Resolved in behavior. Direction B's Escape handling.** `K.drawerInAgents` lets Escape close the drawer in Agents as well as Projects, and the shared handler restores focus by `mark-<id>`. The new check does not isolate that focus restoration. See Moderate. (`design/ux-pass-2026-11/_src/b.html:84–89,131–136,163–164`; `design/ux-pass-2026-11/_src/kit.js:727–732`; `design/ux-pass-2026-11/_src/smoke.mjs:994–999`)

### Critical (blocking)

None.

### Moderate

- **Direction B's Escape check can pass without restoring focus from inside the drawer.** [INFERENCE] The check focuses the crew button before pressing Escape. Ordinary repaint already restores that button by its stable key, so removing the Escape handler's explicit `refocus` would still pass. Start with focus inside the rendered drawer. B's unnamed close button also lacks the focus return that the final mockup provides; give it a name and use the same dismissal behavior. (`design/ux-pass-2026-11/_src/smoke.mjs:994–999`; `design/ux-pass-2026-11/_src/kit.js:644–647,653–665,727–732`; `design/ux-pass-2026-11/_src/b.html:131–136`)
- **Direction B opens Mori's chat on first entry to Agents, not Needs you.** [INFERENCE] The rail changes the mode without changing `agent`, which defaults to `mori`. The OMP **Open chat** handler now targets `kumiko/t1` correctly, but its check bypasses the landing bug by clearing `agent` directly. Make first entry match the documented Needs you landing, and exercise the handoff through the rail and the rendered request. (`design/ux-pass-2026-11/_src/b.html:84–89,144–152`; `design/ux-pass-2026-11/_src/kit.js:649–652`; `design/ux-pass-2026-11/_src/index.html:219`; `design/ux-pass-2026-11/_src/smoke.mjs:1000–1005`)
- **Direction C's inline OMP approval also navigates away.** [INFERENCE] **Allow** calls `K.perm` without stopping propagation. The enclosing card then selects Kumiko main, even if the user answered from another checkout or mode. The other inline answers stop propagation. Do the same for OMP and check that the request clears without changing the current view. (`design/ux-pass-2026-11/_src/c.html:69–80`; `design/ux-pass-2026-11/_src/kit.js:676,680–686`)
- **Folding worktrees loses keyboard focus in the final mockup.** [INFERENCE] The fold button has no stable focus key, and its handler changes when it flips between Show and Hide. Repaint replaces the button, so focus lookup by the old handler cannot find it. Give the toggle a project-specific focus key and check that keyboard activation keeps focus through both transitions. (`design/ux-pass-2026-11/_src/final.html:268–275`; `design/ux-pass-2026-11/_src/kit.js:644–647,653–665`)
- **The final mockup drops session status from the no-Git project header.** The folder-specific branch returns before rendering the working-agent and needs-you indicators or the keep-awake control. D57 separates session status from Git indicators, and change 8 includes folder projects. Omit the Git fields, not the shared header controls. (`design/ux-pass-2026-11/_src/final.html:324–333`; `openspec/changes/document-kumiko-direction/design.md:650,663`; `openspec/roadmap.md:39–40`)

### Suggestions

- Add a change 11 acceptance case that changes the fake Git result while a checkout sleeps, verifies the row still shows the old result, then verifies wake publishes the new result. The current mockup check proves only that the sleeping row renders its snapshot. (`openspec/roadmap.md:24,42`; `design/ux-pass-2026-11/_src/smoke.mjs:977–980`)

## Verdict

FULL and `skip_specs: true` remain appropriate. Keep the owner's change 11 split. The remaining findings concern the runnable reference and its checks; none needs a scope decision.

VERDICT: REVISE  
CHANGES_APPLIED: n/a