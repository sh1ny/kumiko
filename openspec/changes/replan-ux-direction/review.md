# Review

## Metadata

- Round: 53
- Prior round: Round 52, REVISE
- Reviewed: `replan-ux-direction` on `feat/replan-ux-direction`, revision `6260d0a`. Static review. The 188 passing smoke checks were reported, not rerun.

## Findings

**Round 52 follow-up**

- **Resolved in D58: Start waits for in-flight sleep.** Start, New chat and New terminal wait for the outcome before creating a session. If settlement unloads the view, they wait for wake too. D58 specifies a deterministic test that holds settlement while Main checkout is chosen from Tasks. The roadmap carries the rule, but assigns the Tasks test to a change that precedes Tasks. See Moderate. `openspec/changes/document-kumiko-direction/design.md:675,678`; `openspec/roadmap.md:22,40,45`.
- **Resolved for the reported split case: Resume focuses the task's chat.** GitHub and local rows call `K.openSess`, which finds the session's current tab, selects its pane and focuses its composer. The GitHub regression moves the chat into the second pane beside another chat, closes the original tab and checks the destination and focus. The separate wake path still has a focus gap. `design/ux-pass-2026-11/_src/kit.js:566–569,690`; `design/ux-pass-2026-11/_src/final.html:128`; `design/ux-pass-2026-11/_src/smoke.mjs:1444–1452`.
- **Partly resolved: alternative directions' counts and status.** A's Agents link, segment and bell count recorded coding requests, and A and B derive their working footers from session status. B still gives its single row dot to Needs you first, consistent with its documented priority. C's project card still reads aggregate tab status, so a waiting pane can hide a running sibling. The smoke check still skips C's request badge and puts the extra request in a different checkout. `design/ux-pass-2026-11/_src/a.html:65–70,135–143`; `design/ux-pass-2026-11/_src/b.html:75–81,165`; `design/ux-pass-2026-11/_src/c.html:105–111`; `design/ux-pass-2026-11/_src/index.html:202–203`; `design/ux-pass-2026-11/_src/smoke.mjs:1462–1470`.
- **Resolved in behavior: drafts follow moved chats.** The composer key uses checkout and session, and the split regression checks that typed text survives the move. The state table and Resume description agree. The mechanism ledger still says drafts are keyed by tab and pane. `design/ux-pass-2026-11/_src/kit.js:384–390,653–666`; `design/ux-pass-2026-11/_src/smoke.mjs:1447–1452`; `openspec/changes/replan-ux-direction/design.md:220,246,255`.

### Critical (blocking)

None.

### Moderate

- **The roadmap puts the Tasks regression before Tasks exists and gives Start the wrong wait condition.** Change 9 says Start waits for settlement and assigns itself the Main checkout test. Change 14 introduces that control. D58 also releases the wait on a refusal or successful withdrawal, host loss, or the no-answer path, none of which requires a settlement. [INFERENCE] A caller that waits only for settlement can remain pending after a refusal. Have change 9 implement and test the shared gate with the existing session-opening actions. Have change 14 use it and own the held-settlement Tasks regression. Name all outcomes that release the wait. `openspec/roadmap.md:22,40,45`; `openspec/changes/document-kumiko-direction/design.md:674–678`.
- **Resume loses composer focus when the destination has to wake.** `K.openSess` tries to focus the composer immediately after selecting the checkout. The final mockup renders that composer inside an `inert` container during wake, and `finishWake` does not retry the focus. [INFERENCE] In a browser, Resume reaches the right pane but leaves focus on the tab button after wake. Apply the composer focus once the view is usable, only if the user has not navigated away. Check Resume from widened Tasks into a sleeping checkout in a browser; the stub's `.focus()` does not enforce `inert`. `design/ux-pass-2026-11/_src/kit.js:681–690`; `design/ux-pass-2026-11/_src/final.html:169–178,378`; `design/ux-pass-2026-11/_src/smoke.mjs:53–61,1444–1452`.

### Suggestions

- Direction C counts every request in its badge but renders at most nine entries after expansion. Its Board lists only personal agents, so it offers no route to a coding request beyond the ninth entry. Remove the expanded cap or provide a way to reach the remaining requests. `design/ux-pass-2026-11/_src/c.html:69–80,125–126`.

## Verdict

Assign the Tasks regression to change 14, align the roadmap's wait condition with D58, and preserve composer focus through wake. The change 11 Git indicators and M3 folder Start decisions remain unchanged.

VERDICT: REVISE  
CHANGES_APPLIED: n/a