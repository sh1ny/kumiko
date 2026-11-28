# Review

## Metadata

- Round: 49
- Prior round: Round 48, REVISE
- Reviewed: `replan-ux-direction` on `feat/replan-ux-direction`, revision `d478344`. Static review. The 179 passing smoke checks were reported, not rerun.

## Findings

**Round 48 follow-up**

- **Resolved.** Admission no longer unloads a chat-only surface. The host sends settlement immediately when there are no shell results to wait for, and the view stays loaded until that answer arrives. An unresolved cleanup changes only the shell's status. D58 and the roadmap specify tests that withhold chat-only settlement and follow unresolved cleanup with both an idle settlement and one reporting a turn. `openspec/changes/document-kumiko-direction/design.md:674,678`; `openspec/roadmap.md:22,40`.
- **Resolved for requests on different checkouts or tabs.** `chatPane` matches the request's checkout and tab instead of its display title. The smoke check follows **Open chat**, denies the worktree request in its transcript, and verifies that the main checkout's request stays pending and the same-title record stays out of the main transcript. `design/ux-pass-2026-11/_src/kit.js:383–387`; `design/ux-pass-2026-11/_src/final.html:358`; `design/ux-pass-2026-11/_src/smoke.mjs:1311–1324`.

### Critical (blocking)

None.

### Moderate

- **D58 leaves work that starts after settlement undefined.** The host's idle answer covers work only through settlement, but the desktop unloads when it receives the answer. If a new turn or permission arrives first, applying the older answer can put an active surface to sleep. If it arrives afterward, D58 describes waking only on selection. Keep settlement as the sole authorization to unload, but define how newer activity invalidates an unapplied idle answer or wakes a surface that already unloaded. Test both delivery orders. `openspec/changes/document-kumiko-direction/design.md:672,674,678–679`; `openspec/roadmap.md:22,40`.
- **Two chats in one split tab would both show the same approval.** The split renderer supplies distinct pane keys, but `chatPane` discards the pane part. Needs you also opens only the tab. This would display a request in the wrong transcript, and a tab-owned request would not follow its chat if the pane moved. The built spec already requires pending requests to follow a moved pane. Bind the request to the asking session and resolve its current pane when opening it. Cover two chats sharing one tab. `design/ux-pass-2026-11/_src/kit.js:383–387,452–457,689`; `design/ux-pass-2026-11/_src/final.html:358`; `openspec/specs/agent-sessions/spec.md:92–102`.
- **Projectless chats have a destination but no delivery milestone.** D41 says they need no folder, and D57 puts them in Agents mode. M2 change 10 lists only the inbox for project chats, while M3 names chats for personal agents. The built Claude Code and Codex contract still requires a selected workspace. Say whether D57 means only M3 personal-agent chats or also folderless coding sessions, and assign the latter to a change if they are intended. `openspec/changes/document-kumiko-direction/design.md:488,665,688–689`; `openspec/roadmap.md:41,49`; `openspec/specs/agent-sessions/spec.md:9–11`.

### Suggestions

- Make the same-title smoke fixture an open request on an actual second chat. `twin` is already denied and points to `kumiko-git:t2`, a terminal tab, so the check proves that the record stays out of the main transcript but not that two same-title chats each show only their own request. `design/ux-pass-2026-11/_src/kit.js:184–188`; `design/ux-pass-2026-11/_src/smoke.mjs:1316–1319`.

## Verdict

Keep the round 48 fixes. Define what happens when agent work follows settlement, route requests to the asking chat rather than its tab, and assign projectless chats to a milestone. The change 11 Git indicators and M3 folder Start decisions remain unchanged.

VERDICT: REVISE  
CHANGES_APPLIED: n/a