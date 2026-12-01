# Review

## Metadata

- **Round:** 2
- **Prior round:** Round 1 (same reviewer) gave APPROVE_WITH_CHANGES with 7 Moderate findings: batch clocks, inert Markdown in the spec, the named dialect, permission splitting a reply, unconsumed and invalid positions, status and full-queue scenarios, and carried constraint C9.
- **Reviewer:** fresh-context subagent (Claude Code harness, Opus 5.5 `claude-opus-5-5`, dispatched as an Orca worker; read-only recheck of round 1's Required Changes; no builds or tests run)
- **Reviewed:** `openspec/changes/session-streaming/review.md` (round-1 Required Changes); amended `design.md`, `specs/agent-sessions/spec.md` and `specs/desktop-host-protocol/spec.md`. Directly affected tracked code: `packages/desktop/lib/src/workbench_page.dart:652-660,850-930` (the tab-strip status comes from `linkOf(pane.id)?.statusLabel`; the sidebar shows workspace rows and no session-status chip) and `packages/desktop/lib/src/agent/agent_controller.dart:334-349` (`statusLabel` comes from control `state`, `streamFailed`, `hostLost` and `saved`). The attached transcript control path (`agent_controller.dart:705-736,1508-1535`) is unchanged since round 1. To check the dialect claim, I read the locally cached `package:markdown` 7.3.1 source as library reference data (`lib/src/extension_set.dart:36-41`, `lib/src/block_parser.dart:65-77`). It is not a repository citation.
- **Limits:** No source or proposal changes since round 1, as the dispatch states. The proposal was not re-read. This is a recheck of the seven items and of the points the dispatch named, not a broad new audit. Itsaplan was not opened.

<!-- This verdict covers only the contents reviewed. Editing proposal, specs or design afterward (other than applying Required Changes, or an edit confined to the proposal's `## Release Notes` section) voids it. -->

## Findings

### Critical (blocking)

None.

### Moderate

None open. Round-1 dispositions:

1. **Batch deadlines on an injected clock: fixed.** Resource Bounds rows "Host live text batch" and "Desktop pending text" run on an injected scheduler that tests fire explicitly (ADR 0017). The new Risks item "Batch counts must not depend on the runner" limits batch counts to unit and widget tests and has integration tests assert order and outcomes only. The protocol scenario now reads "before the scheduled flush is fired".
2. **Inert rendering of untrusted Markdown: fixed.** The agent-sessions requirement "Agent replies render as Markdown blocks" adds the no-HTML, no-resource, no-action sentence and the scenario "Reply markup cannot cause actions". C7 now points to that spec requirement.
3. **Named dialect and constructs: fixed.** D5 selects `ExtensionSet.commonMark` with `encodeHtml: false`, lists the supported constructs, leaves out GFM tables, strikethrough, bare-URL autolinks and footnotes, and renders other nodes as literal text. In the cached 7.3.1 source, `commonMark` adds only `FencedCodeBlockSyntax` and `InlineHtmlSyntax`. The standard block syntaxes include `LinkReferenceDefinitionSyntax` and no footnote syntax. Link reference definitions are therefore the only late document-wide definitions, as Risks now says. Raw HTML stays literal text with `encodeHtml: false`, which suits a widget renderer that never interprets HTML.
4. **Permission row inside a reply: fixed.** D5 and Flow & State Gaps ("Storage slicing is not a Markdown boundary") say that an inserted permission row ends the earlier display reply at its ordered position, or at its arrival position with a non-negotiated peer. A pending control card and a priority turn-end are not boundaries. The new scenario "Permission separates two assistant replies" fixes the expected render for both paths.
5. **Unconsumed and invalid positions: fixed.** Flow & State Gaps ("Authority before placement") appends each retained deferred card once at the transcript end, in request order and in its resolved or unavailable state, when close, release, host loss or run replacement makes its position unreachable. A recorded answer is no longer lost. "Exact control fence" and the Failure & Visibility row "Desktop ingress" make bad placement a visible transcript-order failure for that attachment. It stops watermark use there, keeps a valid live request actionable, and neither closes the run nor disables Stop. This is separate from `streamFailed`, which would turn the tab status to Failed (`agent_controller.dart:337`). The spec scenario "Negotiated placement data is invalid" covers it.
6. **Status and full-queue scenarios: fixed.** The scenario "Runtime status changes during streaming" asserts that the tab shows the new status (the tab strip's `statusLabel`, `workbench_page.dart:850-930`). It asserts that text batches alone rebuild neither the tab strip nor the sidebar, and it adds no status surface to the sidebar's workspace rows. The full-queue THEN now asserts a Stop acknowledgement on control and delivery of another session's control while the queue stays full and no credit is granted.
7. **Visibility-independent ingestion: fixed.** C9 has been added with one spec destination, and the requirement "Text updates are local to the streaming chat" now states that ingestion, record counting and credit do not depend on visibility, mounting or frame callbacks.

### Suggestions

Round-1 suggestions 1-4 are addressed in the amended D5, D6 and Flow & State Gaps: thinking text stays literal; partial lines and non-text rows add zero to the count; nested and delimiter-heavy input and an injected parse failure are tested; retained source shows while a first worker render is in flight. Nothing new.

## Verdict

VERDICT: APPROVE_WITH_CHANGES

## Required Changes

Round-1 Required Changes 1-7 are all applied and rechecked (dispositions under Findings). No further changes.

CHANGES_APPLIED: yes

## Rebuttals

None needed; every round-1 finding is fixed.
