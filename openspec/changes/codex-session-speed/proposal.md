# Proposal

## Why

Codex chats in Kumiko are much slower than Codex chats in Orca's chat mode (owner, 2026-12-18, Itsaplan item 539). The investigation report on item 539 measured three causes, none of them in Kumiko's event path:

- **Sandbox setup in a new folder.** The first sandboxed command in a new working folder waited 100 to 192 s. Codex's elevated Windows sandbox grants write access for a new per-folder identity on the folder and on `TEMP`, and the owner's `TEMP` (`F:\Temp`) holds about 962,000 entries. With a small `TEMP` the same first command took 1.1 s.
- **Codex hooks.** The owner's Codex hooks (Hindsight `SessionStart` and `UserPromptSubmit`) took 23 to 26 s on the first turn and about 17 s on each later turn.
- **Model and effort.** Kumiko starts every thread without a model or effort, so Codex uses the config default (`gpt-6.1-sol` at `xhigh`). That cost about 14 s on the test prompt compared with `gpt-6.3-astra` at `medium`.

Kumiko decides two of these by passing nothing and taking Codex's config defaults. On the same tiny prompt, Kumiko's defaults reached the first answer in 34.6 to 38.1 s in a folder already set up, and in 45 s plus a 100 to 190 s first command in a new worktree. Orca-like settings reached it in 29.1 s with hooks on and 4.7 s with hooks off.

This serves M2 (Daily-driver workbench, Windows). It advances the exit criterion that the author completes an ordinary development task in Kumiko: a Codex chat that stalls for minutes on its first command in a new worktree is not usable for daily work. The change is not in M2's numbered list; it is added as tracked follow-up M2-F4 (S5). Acceptance is a measured real run that the owner approves. A `[user]` task in tasks.md runs the same tiny prompt in a new worktree. It records the time to the first answer, the model, effort and sandbox, the hook durations Kumiko shows, and the measurement's start and end points. Hooks stay on (S2), so the run is compared with the report's "Orca-like settings" row with hooks on (29.1 s). The time minus the shown hook durations is reported as an estimate beside the row with hooks off (4.7 s), not as a hooks-off run. If the start is still too long, the owner decides whether the prepared-spare follow-up is built (S4). Tests never assert elapsed time; they count events and check the settings sent.

The Specwright branch gate was checked by hand: this worktree was already on `feat/codex-session-speed`, clean and at main `bbf5322`, with no archived change of this name. The gate stops only because the checkout is not on main.

Orca was studied only from the outside: its process list and arguments, and Codex's rollout files of its chats. No Orca code was read.

## What Changes

- **Explicit sandbox and approval.** Each Codex thread start passes a sandbox mode and approval policy instead of inheriting `~/.codex/config.toml`. They come from the profile's Permissions setting (ask, accept edits, approve for me, full access), which `profile-settings` adds for every agent; this change defines how Codex applies each value, through thread parameters. `codex app-server` refuses `--dangerously-bypass-approvals-and-sandbox` as an argument, so full access goes through the thread's `sandbox` and `approvalPolicy`. Full access is the default (S1).
- **A small private `TEMP` for Windows Codex sessions.** A Windows workspace-write session gets an empty `TEMP` and `TMP` in Kumiko's verified owner-only temp root. The host tries to reclaim it after settlement; inaccessible folders are logged and retried on each subsequent startup without elevation or workspace restriction. Linux and macOS keep their inherited environment. Link swaps between the check and use of the root entry or its contents are outside the guarantee (owner approval, 2026-12-20, item 583).
- **Sandbox preparation.** On Linux and macOS, eligible sandboxed starts attempt one bounded Codex command without delaying the composer. Windows omits preparation: Codex 0.179.0 rejected the output bound. Full access and Continue do not prepare.
- **Model and effort per chat from the profile.** The profile's Model and Reasoning effort (fields owned by `profile-settings`) reach Codex: the thread start sends the model and each turn sends the effort. The chat shows the model Codex reports, and the profile's effort marked as requested, or Codex's own default effort when the profile sets none. The built-in profile starts with effort `medium` and takes the model from Codex's config (S3); once the owner edits it, its edited values apply. A custom profile saved before effort existed sends none.
- **Hook timings shown, hooks left on.** The chat shows each hook Codex runs, its event and how long it took, from Codex's `hook/started` and `hook/completed` notifications. Kumiko never turns off a hook the user enabled: no `hooks.state` or `features.hooks` override and no thread config that disables hooks (S2). The owner's Hindsight hooks cost about 11 to 15 s per prompt; that is a Hindsight issue outside this change, and the shown timings make it visible.
- **No app-server started before the first prompt in this change.** A prepared spare Codex process per checkout (report technique 6) moves to its own follow-up change, built only if the acceptance run shows the start time is still too long (S4).
- **Codex applies the profile's settings.** `profile-settings` owns the Settings window, editable built-in profiles and the all-agents Permissions level. Negotiated Codex Start and Continue use the profile's Permissions override when set, otherwise the current all-agents level. `runtime/list` and Settings show the effective level and whether it is inherited or overridden. Without negotiation, the listing and Settings continue to say that Codex decides. An unset model or effort is not sent.
- **Older peers.** Everything above applies only when the desktop and host both advertise one new capability. With an older desktop or host, Codex chats behave exactly as before this change, so no session runs with full access without the chat saying so.
- **Roadmap.** M2 gains this change as tracked follow-up M2-F4, with the prepared spare listed under it as a conditional follow-up change. A Later entry records the separate decision about launching `claude.exe` directly with stream-json instead of through the Node ACP adapter (report technique 8).

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `codex-sessions`: new requirements for permissions, model and effort from the profile, the private `TEMP`, sandbox preparation, and hook runs with durations.
- `agent-runtimes`: negotiated Codex effective-level reporting, explicit provider refusals and managed-argument conflicts.
- `agent-sessions`: the verified Codex settings entry and effort labels, using the existing per-run event.
- `settings-window`: negotiated Codex profile fields and effective Permissions in the existing form, rows and picker.
The generic Model, Reasoning effort and Permissions profile fields belong to `profile-settings`; this change adds no profile field.

## Impact

- **Host:** `CodexRuntimeDriver` thread, resume and turn start in `packages/host/lib/src/agent/runtime_driver.dart`; `AgentService._open` and the start path in `packages/host/lib/src/agent/agent_service.dart`; `UnitManager.launch` and reconciliation in `packages/host/lib/src/unit_manager.dart` for the private `TEMP` folders. No store step.
- **Protocol:** new hook and preparation events and Codex details in the existing `runSettings` event, behind one capability that also gates settings application and reporting. No new request or protocol version bump.
- **Domain:** none beyond the fields `profile-settings` adds.
- **Desktop:** the chat pane's session lines for permissions, model, effort, hooks and sandbox preparation; the Settings window's Codex profile controls and effective-level display.
- **Codex:** relies on Codex app-server methods present in 0.179.0: `thread/start` and `thread/resume` (`model`, `sandbox`, `approvalPolicy`, `approvalsReviewer`), `turn/start` (`effort`), `command/exec` with a sandbox policy, and `hook/started` / `hook/completed`. Codex's minimum supported version stays 0.166.0; a missing method or field is reported, never worked around (design D8).
- **Other changes in flight.**
  - `profile-settings` owns the settings form, editable built-in profiles and the generic per-agent fields (Model, Reasoning effort, Permissions); `per-agent-default-profiles` keeps default selection per agent kind. This change owns how Codex applies Model, Reasoning effort and Permissions, and the private `TEMP`. It builds after `project-frame`, `per-agent-default-profiles` and `profile-settings`.
  - `agent-transcript-structure` owns showing running tool calls, including Codex code-mode `exec` cells (report technique 7). This change depends on it for the acceptance run's tool rows but does not build it. Hook timings show in the pane's header lines, not as transcript items, so the two do not overlap.
- **Direction.** Kumiko leaves native configuration and hooks alone (D14). Its thread-level workspace-write policy disables network access even if the user's Codex config enables it; the settings entry shows that difference alongside the permissions, model and effort. The Settings window exposes profile effort for Codex (D20).

## Decision Making

DECISION_MAKING: important
- **Source:** user ("Decisions the owner must make go to me as questions before the plan is finished. At least: the default sandbox and approval mode for Codex chats ... and whether hooks stay on by default.")

## Amendment after profile-settings

The owner approved reusing the existing `runSettings` event, deferring its publication until Codex verification and successful history restoration on Continue, and making profile reporting and argument checks negotiation-aware (2026-12-20, item 583). The Codex fields reuse the existing Settings form and styling.

The owner also approved explicitly disabling network access for workspace-write without weakening verification, omitting unverified Windows preparation, and grouping root `sessionStart` hooks by event rather than by a missing turn ID (2026-12-20, item 583).

### S1: Default Permissions for Codex chats, and how Codex applies each value

- **Choice:** Full access is the initial all-agents level: sandbox `danger-full-access`, approval `never`. A Codex profile can override it; otherwise Codex follows the current all-agents level. The owner approved this amendment after `profile-settings` merged (2026-12-20, item 583). The four levels map as follows:
  - ask: sandbox `read-only`, approval `on-request`, reviewer `user`. Every write and every command outside the read sandbox asks.
  - accept edits: sandbox `workspace-write`, approval `on-request`, reviewer `user`, network access off, with private `TEMP` and preparation only on Linux/macOS. Edits inside the checkout go through; escalations ask. Item 539 measured 1.1 s for a first command with a small `TEMP`; Kumiko's own Windows measurement is recorded separately during verification.
  - approve for me: as accept edits, with reviewer `auto_review`, so Codex's own reviewer answers escalations. Kumiko does not show those decisions in this change: Codex reports them through `item/autoApprovalReview/*` notifications, which the 0.179.0 schema marks unstable.
  - full access: no Windows sandbox setup at all.
- **Rejected:** Accept edits as the default (the agent's recommendation), which keeps the sandbox but adds the preparation step and approval prompts to every new chat.
- **Reversal cost:** low (a default; a profile can choose another value)
- **Important:** yes, it changes behaviour and settings users see
- **Chosen by:** user (owner answer relayed in msg_edebb496878d; the mapping was proposed by the agent and accepted)

### S2: Codex hooks stay on

- **Choice:** Kumiko never turns off a Codex hook the user enabled. It passes no `hooks.state` or `features.hooks` override and no thread config that disables hooks. The chat shows each hook's event and duration. The owner's Hindsight hooks cost about 11 to 15 s per prompt (`reflect_ok` 10.5 to 10.9 s and `session_start` 4.2 to 5.7 s in `~/.hindsight/coding-agents-logs/diag.jsonl` for Codex on 2026-12-18); that is a Hindsight issue outside this change.
- **Rejected:** A per-profile hooks switch, off by default (4.7 s against 29.1 s to first answer in the report), which drops the user's hook context; the same switch on by default, which still lets Kumiko override native hooks (D14).
- **Reversal cost:** low
- **Important:** yes, it changes behaviour users see
- **Chosen by:** user (owner decision relayed in msg_b6a466e51770)

### S3: Model and effort of the built-in Codex profile

- **Choice:** The built-in Codex profile sends effort `medium` and takes the model from Codex's config. The chat shows both.
- **Rejected:** Codex config defaults for both (today `xhigh`); a fixed Orca-like `gpt-6.3-astra` at `medium`, which ties Kumiko to a model name that will change.
- **Reversal cost:** low
- **Important:** yes, it changes behaviour users see
- **Chosen by:** user (msg_edebb496878d)

### S4: App-server started before the first prompt is a follow-up

- **Choice:** This change starts no Codex process before the user starts a chat. The prepared spare per checkout, which the owner chose as the shape (msg_edebb496878d), moves to its own follow-up change under M2-F4. That change is planned and built only if the acceptance run shows the start time is still too long. The report's 4.7 s row came from full access, medium effort and hooks off; a spare only saves Kumiko's version probe and initialization, which the acceptance run records.
- **Rejected:** Building the spare here. Two design reviews found that its takeover, crash cleanup, capacity at the unit cap and stale starts need their own lifecycle design. Also rejected: one shared app-server per project serving every chat's thread, as Orca keeps one per window, because closing one chat would no longer end its own process tree (ADR 0001/0015).
- **Reversal cost:** low
- **Important:** yes, binds future changes (scope of M2-F4)
- **Chosen by:** user (split chosen in msg_200c78495cd8)

### S5: Place on the roadmap

- **Choice:** An M2 tracked follow-up, M2-F4, as `agent-transcript-structure` took M2-F3.
- **Rejected:** A numbered M2 change, which would reorder the agreed list.
- **Reversal cost:** low
- **Important:** no
- **Chosen by:** user (msg_edebb496878d)

### S6: Running tool calls and direct `claude.exe` launch are out of scope

- **Choice:** Report technique 7 stays in `agent-transcript-structure`, named here as a dependency. Technique 8 becomes a Later roadmap entry.
- **Rejected:** Building either here.
- **Reversal cost:** low
- **Important:** no
- **Chosen by:** user (task brief)

### S7: Field ownership and build order

- **Choice:** `profile-settings` owns the settings form, editable built-in profiles and the generic per-agent fields (Model, Reasoning effort, Permissions), and so where the full-access default and the built-in effort live; `per-agent-default-profiles` keeps default selection per agent kind. This change owns how Codex applies Model, Reasoning effort and Permissions (mapping Permissions to sandbox and approval), and the private `TEMP`. This change depends on `profile-settings` and builds after `project-frame`, `per-agent-default-profiles` and `profile-settings`.
- **Rejected:** Codex-only sandbox, approval, model and effort fields owned here, which the owner replaced with one per-agent form (item 540).
- **Reversal cost:** low
- **Important:** yes, binds future changes (stored profile format)
- **Chosen by:** user (owner feedback on item 540, relayed in msg_13d6d8a4b6d9; the split into `profile-settings` relayed in msg_d3eadeb3e0c1)
