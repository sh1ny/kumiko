# Design

## Triage

| Trigger | Applies? | Evidence |
|---|---|---|
| T1 Components | Yes | Desktop frame → host project service → Git and store |
| T2 State | Yes | Per-surface panel preference, window selection and fold state |
| T3 Concurrency | Yes | Checks finish after selection, removal or a later check |
| T4 Boundaries | Yes | SQLite upgrade, host protocol, Git subprocess |
| T5 Volume | Yes | Git controls worktree and local branch counts |
| T6 Risk | Yes | A wrong folder starts a different session; creation writes user files |

TIER: FULL

## Context

The host stores a workspace ID independently of its folder name (`packages/host/lib/src/store/store.dart:52-61`). Version 8 converts the old working set using only saved IDs (`packages/host/lib/src/store/store.dart:151-166`). A surface row exists only for a layout with tabs (`docs/adr/0021-one-surface-per-workspace.md:16-19`). The desktop currently shows notices, one sidebar or its collapsed strip, the central area and the status bar (`packages/desktop/lib/src/workbench_page.dart:115-134`). Removal checks a single folder for bound panes (`packages/desktop/lib/src/workbench_page.dart:499-545`). See proposal.md for the change in removal scope.

## Decisions

### D1: Keep the surface ID, derive the tree

- **Choice:** A saved directory remains the unit of execution and layout. The host resolves the directory using existing identity rules, then asks Git for the working tree root and common Git directory. Compare resolved directory identities, not labels, branch names, path prefixes or remote URLs. Match the root to Git's worktree list. Its first entry identifies the main checkout or a bare parent without a launch target. A matching root is a checkout. A directory below it is a folder row named by its relative path. A different common directory starts another project, even inside a checkout. Reuse an existing checkout before introducing an empty one. Never copy a surface from a containing folder.
- **Rejected:** Persisting a second tree of pane bindings would let stale membership redirect a launch.
- **Reversal cost:** High.
- **Important:** yes, binds future Git and file operations.
- **Chosen by:** agent

### D2: Separate migration from discovery

- **Choice:** Add frame preferences in store version 9, independent of nonempty layout rows. Use the existing host transaction and revision checks. Do not write to `surface`, `working_set`, session or draft records in this step. Read absent preferences as defaults. Git and directory checks run only after commit.
- **Rejected:** A second layout conversion would expose saved tabs to a transient Git failure.
- **Reversal cost:** High.
- **Important:** yes, binds future stored state.
- **Chosen by:** agent

| Input | Result |
|---|---|
| Fresh profile, ledger-only v1, or no layout | Existing forward steps yield empty Scratch and empty saved folders where present. |
| v2–3 format 1 | Only the historical v4 step discards this layout, as ADR 0011 decision 5 requires. No new discard rule. |
| v4–7 format 2 | Run the existing v8 converter. Each tab contributes its pruned split tree to each bound folder and unbound panes to Scratch. Preserve focus, selection, sidebar state, pane IDs and unknown kinds. A missing directory with a saved ID keeps its panes. Only an absent ID is orphaned. Keep the existing split, orphan and unreadable notices and the untouched old row. |
| v8 format 3, including Scratch, empty folders, unavailable targets and unreadable rows | No layout conversion. Keep revisions, notices, unreadable flags and all tabs. The existing conflict and oversized-load rules still apply. Never read the old personal copy to fill a gap. |
| Newer store | Refuse before opening for writes. |

Each version commits with its own step (`packages/host/lib/src/store/store.dart:267-288`). Failure or interruption leaves the last committed version, not necessarily the version at process start. Restart resumes there. A committed v9 store trips the existing older host's read-only version check (`packages/host/lib/src/store/store.dart:221-229`). Never rebuild a profile from scratch on error.

### D3: Keep discovery read-only and separate creation

- **Choice:** Run Git directly in the host, with explicit arguments, no shell, no prompts, no inherited repository overrides and no optional locks. Read `rev-parse` root and common directory separately and `worktree list --porcelain -z` as records, preserving spaces and embedded newlines. Use local branch refs only. Distinguish a confirmed non-repository from lack of Git, access failure, damaged metadata and timeout. On uncertainty keep the saved row unavailable with a reason and retry; never fall back to a parent launch. Publish only the latest check for a still-present identity. A failed refresh never kills a shell or detaches a chat.
- **Rejected:** Parsing human status output could turn a translated error into a false plain-folder result.
- **Reversal cost:** Medium.
- **Important:** yes, binds future checkout discovery.
- **Chosen by:** agent

Only an explicit Create and open may write. Revalidate the source repository, the full local source ref against the selected commit, branch syntax, destination and collisions. Pass that verified commit ID to `git worktree add -b`, not the moving ref, so a later branch update cannot change the starting point (owner item 536, 2026-12-18: “Yes, pin the checked commit”). Never force, prune, overwrite or silently choose another path. Refuse an existing destination, including an empty directory. Verify the resulting checkout, branch and common directory before opening. If the result is uncertain, refresh and report what exists; do not retry the write or delete a partial checkout. Never start a shell or chat as a side effect.

### D4: Keep status separate from transcript text

- **Choice:** Derive row and header summaries from existing chat lifecycle, delegated work and outstanding request identities. Count each live request once on its own surface. Sum hidden descendants separately without double-counting intermediate totals. Selecting a Sessions entry focuses its existing tab and pane by ID, never by title or runtime. If it has closed, refresh the list. Streamed text alone invalidates none of these summaries.
- **Rejected:** Rebuilding from each transcript delta violates D60 and risks counting withdrawn requests.
- **Reversal cost:** Medium.
- **Important:** yes, binds the later cross-project request view.
- **Chosen by:** agent

### D5: Open discovered checkouts on demand

- **Choice:** Use a host-owned, temporary directory of check results. Each repository has a generation and entries addressed by opaque handles valid only for that generation and connection. Build the tree from the union of saved IDs and verified discoveries, replacing a matching discovery with its saved row. Suppress a Git-listed missing path already represented by a standalone saved row; this path comparison never establishes membership. A bare main is only a parent. Do not materialize discovered rows as workspaces, preference keys, session targets or blank layouts.
- **Rejected:** Saving a workspace for every result would exhaust the open limit (`packages/host/lib/src/workspace_service.dart:316-326`).
- **Reversal cost:** Medium.
- **Important:** yes, binds future project operations.
- **Chosen by:** agent

Opening a discovered row checks the handle, path, directory and repository again, then uses the same identity-first open as the picker (`packages/host/lib/src/workspace_service.dart:261-285`). Resolve aliases before testing capacity. Do not select or enable a launch until the host supplies a saved ID. A changed target invalidates the discovery. A missing discovered-only row offers a check, not a launch. A newly picked real directory whose Git probe fails stays saved, standalone and unavailable. A failed directory resolution adds nothing.

### D6: Change the wire contract, not the layout codec

- **Choice:** Replace the v2-only range (`packages/host_protocol/lib/src/messages.dart:293-296`) with the version and capability in the protocol delta. Require them for workbench use, including both bundled peers. Replace single-row removal with group removal. Keep discovery out of workbench load. The desktop requests checks after loading the saved snapshot and treats pending folders as unchecked. Host launch checks enforce the same rule for new agents and shells, including Start shell; Scratch keeps its separate launch path.
- **Rejected:** Letting a v2 client save a snapshot without frame state or forget a single row would bypass the group contract.
- **Reversal cost:** High.
- **Important:** yes, binds future clients.
- **Chosen by:** agent

| Request | Input → result |
|---|---|
| `project/check` | Saved ID → current check generation, availability or reason, repository and checkout handles, row kind, relative path and branch, detached commit or unborn branch. A check of a project refreshes its saved members and discoveries. |
| `project/list` | Repository handle, generation, kind (worktrees or local branches), cursor → ordered page and next cursor or end. Include path, branch or commit, main/bare flag and saved ID if matched. |
| `project/open` | Discovery handle and generation → verified saved folder or refusal. Picker opens still take a path. |
| `project/create` | Repository generation, local base handle, new branch and confirmed destination preview → opened ID, refused before write, created but not opened, or unknown with path and reason. |
| `project/forget` | Current group handle, generation, exact saved ID set and persisted revision → removed IDs, selection and next revision, or refusal. A standalone folder has a one-member handle. |
| `project/preferences`, `workbench/save` | Read `hiddenPanels` at the loaded revision and save the unique saved IDs with Sessions hidden beside the complete format 3 snapshot. Default empty; Scratch has no panel. Reject unknown IDs. |

The [protocol delta](specs/desktop-host-protocol/spec.md) replaces `workspace/check` with `project/check`. Retain `workspace/changed` as the sole publication of folder state, enriched with generation and membership. Extend WorkspaceService's sequence (`packages/host/lib/src/workspace_service.dart:172-211`) through both resolution and Git. Startup, picker and retry use this same pipeline. Replace directory-only startup publication (`packages/host/lib/src/workspace_service.dart:370-384`): mark checking synchronously, stage identity and path changes until final publication, then apply only the current result. The Git reader returns data, never writes workspace state. All three host launch paths must require verified available at admission, including after awaits, whenever the target's saved workspace still exists: `terminal/open` (`packages/host/lib/src/terminal/terminal_service.dart:217-219`), `agent/start` (`packages/host/lib/src/agent/agent_service.dart:790-791`) and `agent/continue` (`packages/host/lib/src/agent/agent_service.dart:938-972`). A stale ID, identity or generation refuses the launch.

Use `frame_preference(workspace_id TEXT PRIMARY KEY)` for this set. Replace it in the same transaction as the guarded snapshot (`packages/host/lib/src/workbench_store.dart:203-238`). Budget the set separately from the existing snapshot so a full old snapshot still saves. Carry preferences separately in `project/preferences` on load, keyed by snapshot revision; discard and reload on revision mismatch. Do not reduce the existing load answer budget or mark another layout unreadable (`packages/host/lib/src/workbench_store.dart:138-163`). Delete preferences explicitly on forget. Treat folding as a view operation, initially expanded. Keep the existing persisted sidebar collapse. Use logical window width, not monitor resolution; a narrow strip opens Sessions temporarily without writing a wide preference. Keep all pane subtrees keyed and mounted across width changes. Preserve connection, cleanup, draft and save notices and the exit path. No custom Windows caption.

### D7: Serialize destructive decisions, not ordinary navigation

- **Choice:** Refuse while any member has a tab or pending launch. The confirmation explicitly names any unreadable saved copies that forgetting will delete (ADR 0021 decision 6). Recheck on confirmation. Reserve the affected IDs before awaiting a removal flush. Disable new launches and layout mutations until the reply. Drain prior saves and stop on failure. The host checks membership, generation, revision, exact acknowledged unreadable IDs and absence of readable stored surfaces together, deletes the exact saved set including acknowledged unreadable rows and preferences in one transaction, clears selection only if removed and advances the revision once. Invalidate outstanding checks. Resume saving from the reply revision. On a lost reply reconcile before allowing another save.
- **Rejected:** Looping over individual removes can forget half the group or delete an unreadable layout (`packages/host/lib/src/workbench_store.dart:243-260`).
- **Reversal cost:** Medium.
- **Important:** yes, changes what users see.
- **Chosen by:** agent

For creation reserve one available open slot before the write; ordinary opens honor the reservation. Run at most one mutation per project. Bind it to the originating project, not the current selection after an await. If the user navigated away, make success reachable without stealing focus. On completion release the slot in all outcomes. Never infer that killing Git undid its filesystem writes. A deadline ends the wait, never the write.

### D8: Fail closed when Git cannot verify a folder

- **Choice:** Resolve a trusted absolute Git executable from the host installation environment, never the current directory or a desktop argument. Disable `core.fsmonitor` and hooks for every probe and for the creation write. Without Git, saved folders including plain folders stay unavailable because proof of no repository requires a successful probe of the environment. Scratch still works. Show the actionable cause and Check again. Unsupported worktree output or ownership refusal blocks affected repositories; never change trust settings. Use machine output and exit status, not localized error text, for decisions.
- **Rejected:** Calling an inaccessible repository a plain folder could start work under a false identity.
- **Reversal cost:** Medium.
- **Important:** yes, changes what users see under the roadmap's unchecked-folder rule.
- **Chosen by:** agent

### Decision summary

| # | Decision | Choice | Rejected | Reversal cost | Important | Chosen by |
|---|---|---|---|---|---|---|
| S1 | Delivery | One PR | Split panel | Low | yes | user |
| S2 | Remove | Whole tabless project | Individual checkout | Medium | yes | user |
| S3 | Create | New local branch and sibling | General checkout editor | Low | yes | user |
| S4 | Status | Numeric, hidden separate | Hand alone | Low | yes | user |
| S5 | Capacity | Opened folders only | Save discoveries | Medium | yes | user |
| D1 | Identity | Derived tree | Rebind panes | High | yes | agent |
| D2 | Upgrade | Preferences only | Reconvert | High | yes | agent |
| D3 | Git | Separate probe and write | Parse status prose | Medium | yes | agent |
| D4 | Summaries | Lifecycle events | Text deltas | Medium | yes | agent |
| D5 | Discovery | Temporary handles | Durable rows | Medium | yes | agent |
| D6 | IPC | New version | Mixed client semantics | High | yes | agent |
| D7 | Mutations | Guarded group commit | Per-row deletes | Medium | yes | agent |
| D8 | Git unavailable | Refuse unchecked launches | Guess plain folder | Medium | yes | agent |

## Assumptions

- **A1:** The supported Git installation understands NUL-delimited worktree porcelain. Planning has not qualified a minimum Git version. D3 treats unsupported output as an unsuccessful check; verify with a real temporary repository on Windows.

## Carried constraints

- **C1:** Membership never changes an execution binding. Kind: invariant. Destination: spec: specs/execution-workspaces/spec.md → Requirement: Projects group verified folders without moving panes
- **C2:** Discovery consumes no saved slot. Kind: invariant. Destination: spec: specs/execution-workspaces/spec.md → Requirement: Discovery is not an open
- **C3:** The frame adds state beside format 3, not to its tabs. Kind: invariant. Destination: ADR 0022
- **C4:** Sessions lists open panes only until runtime history ships. Kind: deliberate gap. Destination: spec: specs/workbench-layout/spec.md → Requirement: Each folder remembers its Sessions panel
- **C5:** Probes are read-only, without optional locks or decisions based on human Git output. Kind: invariant. Destination: ADR 0022
- **C6:** Never retry or roll back an uncertain Git write automatically. Kind: invariant. Destination: spec: specs/execution-workspaces/spec.md → Requirement: New worktree creates and opens one checkout
- **C7:** Failure does not imply a plain folder or authorize a parent launch. Kind: invariant. Destination: spec: specs/execution-workspaces/spec.md → Requirement: Saved workspaces are checked again on every start
- **C8:** Git runs only from the host-resolved absolute executable, never one named by the desktop, with hooks and fsmonitor disabled for probes and worktree creation; a later Git action must state its own hook policy rather than inherit or silently drop this one. Kind: invariant. Destination: ADR 0022

## Diagrams

### T1: Components

```mermaid
flowchart LR
  Frame --> Controller
  Controller --> Protocol
  Protocol --> Projects
  Projects --> Resolver
  Projects --> Git
  Projects --> Store
  Controller --> Chats
```

### T2: Row lifetime

```mermaid
stateDiagram-v2
  [*] --> Discovered: Git lists
  Discovered --> Saved: verified open
  [*] --> Saved: pick or restore
  Saved --> Checking: refresh
  Checking --> Grouped: verified
  Checking --> Standalone: failed
  Standalone --> Checking: retry
  Grouped --> Checking: refresh
  Grouped --> [*]: forget group
  Standalone --> [*]: forget folder
```

### T3: Late result

```mermaid
sequenceDiagram
  Desktop->>Host: Check folder
  Host->>Git: Probe A
  Desktop->>Host: Check again
  Host->>Git: Probe B
  Git-->>Host: B verified
  Host-->>Desktop: Publish B
  Git-->>Host: A failed
  Host->>Host: Discard superseded A
```

### T4: Persistence boundary

```mermaid
flowchart LR
  Old[Format 2] --> V8[Existing split]
  V8 --> Layout[Format 3]
  Layout --> Load
  V9[Frame preferences] --> Load
  Load --> Desktop
  Desktop --> Save[One revision]
  Save --> Layout
  Save --> V9
```

## State & Ownership

| State | Owner (sole writer) | Lifetime | Invalidation / rebuild | Authoritative copy |
|---|---|---|---|---|
| Repository, refs, checkouts | Git | External | Recheck at load, user refresh, open and after creation | Local Git metadata |
| Folder IDs, preferences and stored snapshot | Host store | Profile | Successful save or forget | SQLite |
| Availability, identity, generation and membership | WorkspaceService | Folder registration | Latest combined check or forget | Host folder state, durable identity |
| Handles and reservations | Host project service | Connection | Refresh, removal, mutation completion or disconnect | Current host generation |
| Live layout, selection and panel visibility | Desktop controller | Window | Restore on load; reconcile a committed removal | In-memory document |
| Fold and narrow panel state | Frame | Window | Width or row change | View state |
| Chat counts | Desktop chat controller | Open sessions | Recompute affected rows on lifecycle events | Live requests and work state |

## Failure & Visibility

| Component | Fails / dies mid-operation → | Recovery | Retry safe? | Who finds out |
|---|---|---|---|---|
| Store | Roll back step or whole save | Reopen or save again after resolving error | Yes | Startup or save error |
| Directory or Git probe | Standalone, reason, no new launch | Check again | Yes | Row and header |
| Discovery page | Reject stale cursor, do not mix generations | Refresh list | Read only | Project notice |
| Creation | Files may exist | Inspect path and refresh | No automatic retry | Dialog or host-loss notice |
| Forget | No partial group | Reload stored revision after lost reply | Only after reconciliation | User sees refusal or disconnected state |
| Desktop | No implicit session restart | Existing exit, cleanup and restore rules | No automatic writes to Git | Reopen notices |

## Resource Bounds

| Queue / buffer / cache / transfer | Bound | At the bound | Timeout | At 10x / 100x |
|---|---|---|---|---|
| Saved checks | One pending check per saved ID; four concurrent Git readers per host | Latest replaces pending, stale replies ignored | 5 s per running probe | Same pool drains more batches |
| Git processes | One writer per host in addition to readers, no waiting writes | Refuse busy; contain and reap children before reuse | 60 s per write, after which the reply reports unknown with the path; Git keeps running under containment until it exits and is never killed for the deadline; discovery refreshes when it exits; the writer slot stays busy until then | No spawn backlog |
| Git output | Stream records, 64 KiB per record and 16 KiB diagnostic tail; current generation up to 64 MiB per host | Fail check visibly rather than publish a truncated tree | Probe deadline | Virtual rows, one shared list per repository, explicit error on excess |
| Page transfer | 128 entries or 256 KiB encoded, whichever first; one outstanding page per expanded list | Next cursor; discard stale pages | 5 s per page | Fetch visible pages on demand, retain current and adjacent pages only |
| Preferences | Saved IDs only, 16 KiB encoded beside snapshot | Reject malformed or oversize set before save | Existing saver deadlines | Fixed by saved-folder limit |
| Status | One contribution per open chat and outstanding request | Retire on close or withdrawal | Event driven | No transcript copies or text-triggered notifications |

## Flow & State Gaps

- Resolve repository identity from the canonical common directory, not `.git` text or containment. Confirm plain folders by absence of repository markers through accessible ancestors and a normal no-repository Git result. An unreadable ancestor, broken marker or ambiguous result is a failed check. Never downgrade a failed probe to a plain folder.
- For each explicit refresh, invalidate previous results before publishing any replacements. Commit a repository list only once complete. Resolve saved folders independently, so a failed sibling cannot hide verified work. Ignore replies for forgotten IDs. Never treat a missing main as permission to use a linked checkout as main.
- Use the preview `<main-name>-wt/<last branch component>` beside the main folder. Reject invalid local branch names, path separators in the leaf, reserved names, escapes, redirected parents and existing destinations. Resolve the base to its verified local commit at confirmation. Run Git with hooks disabled, no lazy fetch or recursive submodule initialization. Use the host's contained process lifecycle, drain both pipes and report a bounded reason. On restart rediscover disk state rather than replaying writes.
- On failed launch verification, show the problem on the original row. Existing pane close, Stop, quit, approval and draft operations still address the original session. Never interpret a filtered tree as a list of panes to close.

## Mechanism Ledger

| Mechanism | Built? | Why (harm nobody catches / expensive later) | Evidence that would change the call |
|---|---|---|---|
| Generation checks and identity validation | Yes | A late result could launch in a replaced directory | A single atomic OS/Git operation |
| Paged generation with opaque handles and adjacent page cache | Yes | 300 paths of 4 KiB exceed a 1 MiB control reply before JSON overhead; limiting discoveries to saved slots violates S5 | A streaming project channel with bounded replay |
| Independent preferences | Yes | Empty layouts have no row | Layout format changes |
| Slot reservation and group transaction | Yes | A concurrent open could strand a new checkout or lose saved rows | Atomic creation with storage |
| Polling and persistent Git index | No | Load and explicit refresh suffice | Measured need for live branch updates |
| Automatic Git rollback | No | Could delete files created by the user | No safe ownership proof today |

## Approved frame states

The owner approved [the additional drawings](../../../design/ux-pass-2026-11/project-frame-states.html) on 2026-12-18. They take precedence over the earlier examples. The fragment names below identify the acceptance views.

- `missing`, `checking`, `check-failed`: a missing discovery stays under its project without tabs. A saved missing folder appears once on its own. During recheck keep the row in place with a spinner, explain why launches are disabled, and leave the live shell interactive. Failure clears the stale branch.
- `head-plain`, `head-dup`, `head-detached`, `head-unborn`: show path and no repository, disambiguating parents and nested path, verified commit, or branch with no commits respectively. Hide creation without a starting commit.
  Nested path containment is display-only, never membership. The decorative filter field does not add project search.
- `folded`: mark the ancestor of a hidden selection. Show the row's filled count and hidden outlined count separately, with working status. Keep **N waiting** in the header.
- `narrow`, `tiny`, `sessions`: the strip replaces the tab row. At 1024 × 640 keep status intact and the header within two lines; reveal clipped names on hover. List open chats in tab then pane order with runtime, tab and status, mark focus, retain ended panes and explain unavailable runtimes.
- `wt-base` through `wt-recover`: default to the invoking checkout's local branch when available. List local tips, preview the folder and validate as the user types. Lock fields during creation. Report Git's error and path, allow explicit correction, and recover uncertain writes through verified discovery only.
- `menu-child`, `menu-disc`, `remove-blocked`, `remove-confirm`, `limit`: a saved worktree offers creation and refresh, a discovery offers Open here. Name blocking rows and unfold on navigation. Confirm once with the exact saved folders and what stays on disk. A capacity refusal shows a transient not-opened view and how to free space, never a saved selection or tab.
- `notices`, `launch`, `launch-off`: keep global notices above the frame, host and cleanup links below. Retain the launcher and its unavailable reasons. Empty project surfaces offer New terminal and New agent chat using the existing launch choices, disabled with the reason where work cannot start.

## Risks / Trade-offs

- A repository may change immediately after verification. Recheck before acting and refuse a mismatch; never move a running process.
- A lost create reply can leave a real checkout. Show the path and refresh before any further user action.
- The [approved frame](../../../design/ux-pass-2026-11/project-surfaces.html) and [longer-term design](../../../design/ux-pass-2026-11/final.html) differ. Use the frame for this release, subject to the owner choices in the proposal. Keep the current native caption, global controls and warnings. Omit unbuilt actions rather than disabling them.

## ADRs

- **In force, constraining this change:** 0001–0004, 0009 and 0011 as amended by 0021, 0014, 0020, 0021.
- **To record during apply:** ADR 0022, derived projects and durable frame preferences, extending ADR 0021. Update the architecture index, protocol and resource bounds with it.
