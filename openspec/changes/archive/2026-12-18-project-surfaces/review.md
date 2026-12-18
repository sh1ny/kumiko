# Review

## Metadata

- **Round:** 4
- **Prior round:** Rounds 1–3 returned REVISE. The coordinating agent authorized this additional review; the owner has not granted an override.
- **Reviewer:** Cross-model CLI (OpenAI Codex, OMP)
- **Reviewed:** Current proposal, design, all five spec deltas, corresponding current specs, roadmap entries 9–16, architecture, ADRs 0002/0003/0009/0011/0014/0017/0020, D56–D58, approved drawings, and the cited domain, desktop, host and protocol source ranges. Scope: the eight round-3 fixes and their consequences, plus risks of data loss, incorrect execution targets and unintended process termination. The local Git selectors were unavailable; source inspection used the supplied `git ls-files` inventory. No files were changed.

## Findings

### Critical (blocking)

**C1. D4 protects newly opened folders but not workspaces already stored before the upgrade.**

The new 512 KiB admission rule addresses round 3 M3 for subsequent opens. Version 8, however, inherits the existing workspace list unchanged.

`packages/host_protocol/lib/src/messages.dart:481-508,874-887,967-975` permits paths of up to 4,096 raw UTF-8 bytes and distinguishes those bytes from their JSON representation. The current load returns every workspace alongside the layout (`packages/host/lib/src/workbench_service.dart:70-86`).

Consider a version 7 profile with 64 POSIX paths, each containing 1,800 bytes that require six-byte JSON escapes, distributed across legal path components:

- The escaped characters alone occupy 691,200 bytes.
- With a small layout, that profile can fit the existing 1 MiB control message.
- With a subsequently saved 384 KiB snapshot, those characters and the snapshot alone occupy 1,084,416 bytes.

That exceeds `maxControlMessage` before counting any other fields. No additional folder need be opened. D4 allows the save, but a subsequent load cannot deliver it.

The new execution-workspaces scenarios cover admission, not inherited records. The upgrade therefore still permits a previously usable profile to become inaccessible.

Check the inherited list before committing version 8. The smallest safe exceptional outcome is to refuse the upgrade visibly, preserve version 7 unchanged and explain how to reduce the list using the previous build. Cover an existing, over-budget but previously loadable list. Do not truncate paths or discard workspace records.

**C2. The delayed-close rule can terminate a replacement shell that was never checked.**

The new requirement captures pane IDs across the activity check and confirmation. A pane ID identifies the view, not necessarily the process that was checked.

- `workbench_controller.dart:702-740` collects warnings asynchronously, then looks up the current panes by ID.
- `terminal_controller.dart:237-255` replaces an ended terminal's link under the same pane ID when **Start shell** is chosen.
- `terminal_controller.dart:565-607` obtains activity for particular terminal IDs.
- `terminal_controller.dart:620-643` closes whichever live terminal currently occupies the pane.

A concrete sequence:

1. Request close on A's terminal while it runs `vim`; hold the activity response.
2. That shell exits unsuccessfully, leaving its pane, as the current terminal specification requires.
3. Start another shell in that pane and switch to B.
4. Release the original activity response and confirm the warning about `vim`.

The captured pane ID still matches. The replacement shell is now the one closed, although its activity was never checked and the warning describes its predecessor.

ADR 0014 decision 7 accepts a program starting between an activity read and closing **that shell**. It does not authorize applying one shell's activity evidence to a different shell.

Keep the identity of the checked terminal link or terminal ID alongside the pane ID. If the pane acquired a replacement, abandon that close rather than applying stale confirmation to it. Add a held-response scenario asserting that the replacement survives. Apply the same rule to a replacement agent session.

### Moderate

**M1. D11's composer fix does not isolate a mismatched OMP pane from the legitimate session's child views.**

The new *Mismatched pane beside the real chat* scenario requires closing A's mismatched pane to change nothing in B's. Recomputing composer ownership addresses draft access, but another session-ID-based operation remains.

`packages/desktop/lib/src/agent/agent_controller.dart:1004-1012` calls `_endChildren(link)` whenever a chat link disappears. At `:1613-1621`, that method ends every live child view whose `rootSessionId` matches the link's session ID. It does not require the removed link to own the live root or its run.

Restore mismatched OMP pane A and legitimate pane B, continue B, open a live child from B, then close A. The existing removal path can mark B's child view ended. Subsequent child events no longer reach it because `_ompChildEvent` excludes ended views (`:1599-1609`).

Make a mismatched link ineligible for session-scoped child teardown as well as composer ownership. Extend the existing two-pane scenario with a live OMP child and verify that it continues displaying updates after A closes.

**M2. D11 changes the saved-record response without bounding its encoded size.**

The workspace-list budget applies to `workbench/load`. Chat restoration uses a separate control message.

`agent_controller.dart:1044-1055` batches up to `maxAgentRecordIds`, currently 128 (`messages.dart:1799`). `AgentRecord.toJson` includes `targetPath`, and `AgentRecordsResult.toJson` serializes every returned record independently (`messages.dart:2281-2328`).

A single admitted workspace with 1,900 six-byte-escaped path characters requires only about 11.4 KiB of the workspace-list budget. But restoring 96 distinct saved sessions from that workspace repeats those characters 96 times: 1,094,400 bytes before any other record fields. The 64-unit cap does not prevent this; these are saved sessions, not simultaneously running units.

The response cannot fit the control channel. The new ownership check then cannot complete for that batch, including legitimate chats.

Bound record retrieval by encoded response size, or use a smaller batch justified against the maximum encoded record. Preserve the authoritative path. Test multiple saved sessions sharing one heavily escaped path, with a matching pane and a mismatched pane in the restore set.

**M3. The current agent specification still requires Continue after host restart for the records D11 excludes.**

The unchanged requirement *Host loss marks sessions stopped or unknown* in `openspec/specs/agent-sessions/spec.md` says:

> After the host restarts, the panes SHALL show *Saved, not running* with Continue for sessions that have a record.

A record with no workspace, or a record belonging to another workspace, is still a record. D11 explicitly prohibits Continue for both.

This matters on the actual restart path: `workbench_controller.dart:397-408` preserves the live layout and invokes `agents.restore()` again. A builder following the unchanged restart requirement would reintroduce the unsafe action after reconnect.

Qualify the restart requirement and scenario to require a matching, otherwise continuable record. Add a restart case for a mismatched record that stays without a composer or Continue.

**M4. The new close warning can disappear when its originating tab leaves the strip.**

The fix specifies the warning's contents and retained pane IDs, but not the lifetime of the confirmation callback.

`workbench_page.dart:644-651` returns `false` without displaying a warning when the originating context is unmounted. Both tab-close entry points pass the tab chip's context (`:1007-1011`, `:1040-1044`). D7 keeps tab **bodies** mounted, while the new surface requirement shows only the selected surface's tab strip.

Close a busy tab in A and switch to an empty B while the activity answer is outstanding. A's chip is removed. The current callback silently abandons the request when the answer arrives.

This is safe for the process, but contradicts the new delayed-warning behaviour. D8 already solves the equivalent lifetime problem for launch pickers. Use the workbench page's context for close confirmation too, and exercise the tab-close action with an empty destination surface.

**M5. Two new cross-cutting invariants still lack carried destinations.**

C10 and C11 correctly capture the two persistence invariants requested in round 3. The new fixes introduce two further constraints that their existing destinations do not preserve:

- C9 prohibits continuing a mismatched conversation, but does not state that a mismatched pane cannot own or mutate the session's draft or interfere with its legitimate owner. A later composer-order change could satisfy C9 while breaking the new duplicate-pane scenario. Extend C9 at its existing `agent-sessions` destination.
- The 512 KiB workspace reservation and 384 KiB snapshot form one load-message budget. The execution-workspaces requirement refers to a reserved part without defining it, and C10 records snapshot completeness rather than the shared wire limit. Record the combined encoded-response invariant at one destination, preferably ADR 0021 alongside the snapshot contract.

### Suggestions

- **Distinguish Scratch from a workspace literally named `Scratch`.** The duplicate-name rule currently mentions two workspaces. Include the projectless surface in the ambiguity check for both close and exit warnings.
- **Complete the D4 citations.** Cite `messages.dart:481-508,874-887,927-935,967-975` beside the encoded-list calculation. The newly added saved-chat and missing-folder citations support their claims.
- **Qualify the second successful Continue assertion too.** The new duplicate-pane scenario says B can be continued without establishing that its native record is otherwise resumable. Use the same qualification added to *Pane and session name the same workspace*.
- **Keep the three-destination migration fixture.** Revised upgrade rule 4 now handles every surviving split copy. A fixture with A, B and C in both branches would exercise that correction and C11 together.
- **Correct the recovery wording for an unassigned saved session.** The failure table suggests opening the right folder, which cannot repair a record without a workspace. Showing the saved path and explaining that continuation is unavailable is sufficient.

No testable scenario is explicitly assigned solely to a user task in the reviewed proposal. The Windows assessment of how switching feels is appropriately human-facing.

## Verdict

VERDICT: USER_OVERRIDE

The reviewer returned REVISE: the two blocking cases were open, and the consecutive-REVISE escalation threshold had been reached.

Rounds 1-4 returned REVISE, and each was escalated to the owner through Ormy. Rounds 3 and 4 ran on the coordinator's go-ahead, not the owner's. After round 4 the owner was asked whether to apply its fixes and write the tasks without a fifth review. The owner's words, through Ormy on Itsaplan item 507, 2026-12-18: "Fix all, then write the tasks". The owner also kept the two visible additions of S3: "Yes, both".

Open findings: every round 4 finding is addressed in the proposal, design and specs (see Rebuttals), but those revisions were not reviewed again. Each one has its own test in the tasks.

## Required Changes

Not applicable to this verdict. Blocking revisions are listed under Critical.

CHANGES_APPLIED: n/a

## Rebuttals

- **Round 4 Critical 1 — Resolved, by another rule than suggested.** The open-time 512 KiB rule is gone. The host measures each load answer and holds back stored surfaces, last in load order first, until it fits; a held-back surface is kept and marked like any unreadable one (D4, C12, workbench-layout *A workbench too large to load holds folders back*). This also covers a list inherited from version 7, and the upgrade is not refused. A list too large to fit with every surface held back is a limit of the current release too, recorded in *Notes for the builder*.
- **Round 4 Critical 2 — Resolved as raised.** A confirmed close acts on each pane only while it holds the shell or chat it checked; a replacement stays open (C13, workbench-layout *A close ends only the shell or chat it checked*, with a terminal and a chat scenario).
- **Round 4 Moderate 1 — Resolved as raised.** Closing a mismatched pane ends none of the session's delegated-work views (D11, C9, scenario *Mismatched pane closed beside a live child view*).
- **Round 4 Moderate 2 — Resolved.** The host answers a saved-session request with the records that fit one control message and names the rest, which the desktop asks for again (D10, D11, scenario *Many saved chats in a folder with a long path*).
- **Round 4 Moderate 3 — Resolved as raised.** *Host loss marks sessions stopped or unknown* is modified to offer Continue only for a matching, otherwise continuable record, with scenario *Mismatched chat after a host restart*.
- **Round 4 Moderate 4 — Resolved as raised.** The close warning is shown from the workbench page (Flow & State Gaps), with scenario *Busy tab closed, then an empty folder selected*.
- **Round 4 Moderate 5 — Resolved.** C9 now covers the composer, the draft and the delegated-work views; C12 records the load-answer budget at ADR 0021.
- **Round 4 Suggestions — Applied.** Scratch counts in the same-name rule of the close warning and the exit dialog (scenario *A workspace named Scratch*); D4 cites the four message ranges; the duplicate-pane scenario qualifies Continue; scenario *A split that survives in three surfaces* keeps the three-destination fixture; the failure table no longer offers opening a folder for a record with none.